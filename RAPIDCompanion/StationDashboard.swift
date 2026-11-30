import AVFoundation
import SwiftUI
import VisionKit

struct StationDashboard: View {
    private struct Confirmation {
        let action: WorkflowCommand
        let revision: Int
    }

    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.horizontalSizeClass) private var widthClass
    @Environment(\.dynamicTypeSize) private var textSize
    @State private var session = CompanionSession()
    @State private var showingConnection = false
    @State private var confirming = false
    @State private var confirmation: Confirmation?
    @AppStorage("stationAddress") private var stationAddress = ""
    @State private var pairingKey = ""
    @State private var pairingIssue: String?

    private let ink = Color(red: 0.06, green: 0.10, blue: 0.17)
    private let mint = Color(red: 0.45, green: 0.95, blue: 0.72)

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 22) {
                    masthead
                    if let snapshot = session.snapshot {
                        runCard(snapshot)
                        if widthClass == .regular && !textSize.isAccessibilitySize {
                            HStack(alignment: .top, spacing: 18) {
                                VStack(spacing: 18) {
                                    if let telemetry = snapshot.instrument { liveInstrument(telemetry, snapshot) }
                                    instruments(snapshot)
                                }
                                controls(snapshot)
                            }
                        } else {
                            controls(snapshot)
                            if let telemetry = snapshot.instrument { liveInstrument(telemetry, snapshot) }
                            instruments(snapshot)
                        }
                    } else {
                        offlineCard
                    }
                }
                .frame(maxWidth: 1000)
                .padding(.horizontal, widthClass == .regular ? 32 : 18)
                .padding(.vertical, 22)
                .frame(maxWidth: .infinity)
            }
            .background {
                LinearGradient(
                    colors: [Color(red: 0.08, green: 0.15, blue: 0.26), ink, .black],
                    startPoint: .topLeading, endPoint: .bottomTrailing
                )
                .ignoresSafeArea()
            }
            .navigationTitle("RAPID Companion")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button { showingConnection = true } label: {
                        Label("Station connection", systemImage: "network")
                    }
                    .accessibilityIdentifier("stationConnection")
                }
            }
            .sheet(isPresented: $showingConnection) {
                ConnectionSheet(
                    session: session, address: $stationAddress,
                    pairingKey: $pairingKey, pairingIssue: $pairingIssue
                )
            }
            .confirmationDialog(
                confirmation.map { "\($0.action.title) workflow?" } ?? "Confirm workflow command",
                isPresented: $confirming, titleVisibility: .visible, presenting: confirmation
            ) { request in
                Button(request.action.title, role: request.action == .halt ? .destructive : nil) {
                    session.request(request.action, at: request.revision)
                }
                Button("Cancel", role: .cancel) {}
            } message: { request in
                Text(request.action == .halt
                    ? "RAPID will request an orderly halt of the active workflow."
                    : "This will request \(request.action.rawValue) for the current workflow.")
            }
        }
        .onOpenURL { url in openPairingLink(url) }
        .onChange(of: scenePhase) { _, phase in
            if phase == .background { session.suspendForBackground() }
            if phase == .active { session.resumeForeground() }
        }
        #if DEBUG
        .task {
            let arguments = ProcessInfo.processInfo.arguments
            if arguments.contains("--demo-screenshot"), session.link == .offline {
                session.startDemo()
            }
            // CI cannot tap the system's "Open in RAPID?" prompt, so it hands the link over directly.
            if let index = arguments.firstIndex(of: "--pairing-link"), index + 1 < arguments.count,
               let url = URL(string: arguments[index + 1]) {
                openPairingLink(url)
            }
        }
        #endif
        .task(id: session.link == .demo && scenePhase == .active) {
            guard session.link == .demo, scenePhase == .active else { return }
            while !Task.isCancelled {
                do { try await Task.sleep(for: .seconds(1)) } catch { return }
                session.tickDemo()
            }
        }
    }

    /// A pairing link from the Camera app only fills in the form; Connect stays explicit.
    private func openPairingLink(_ url: URL) {
        do {
            let link = try PairingLink(url)
            stationAddress = link.endpoint.absoluteString
            pairingKey = link.key
            pairingIssue = nil
        } catch {
            pairingIssue = error.localizedDescription
        }
        showingConnection = true
    }

    private var masthead: some View {
        let station = session.snapshot?.station ?? ""
        return VStack(alignment: .leading, spacing: 9) {
            Label(session.link.title, systemImage: session.link == .live ? "dot.radiowaves.left.and.right" : "circle")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(session.link == .live || session.link == .demo ? mint : .secondary)
                .accessibilityIdentifier("stationLink")
            Text(station.isEmpty ? "RAPID station" : station)
                .font(.largeTitle.bold())
                .accessibilityAddTraits(.isHeader)
            if let snapshot = session.snapshot {
                Text(snapshot.mode == "simulation" ? "No-Comm simulation" : "Hardware mode")
                    .foregroundStyle(.secondary)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var offlineCard: some View {
        card {
            Label("Station status", systemImage: "waveform.path")
                .font(.headline)
            if session.link == .connecting {
                ProgressView("Waiting for live station data")
            } else {
                Text(session.issue ?? "Connect to the desktop to view workflow and instrument status.")
                    .foregroundStyle(.secondary)
                Button("Connect Station") { showingConnection = true }
                    .buttonStyle(.borderedProminent)
                Button("Demo Mode") { session.startDemo() }
                    .buttonStyle(.bordered)
                    .accessibilityIdentifier("startDemo")
            }
            if let notice = session.notice {
                Text(notice.text).foregroundStyle(.orange)
            }
        }
    }

    private func runCard(_ snapshot: StationSnapshot) -> some View {
        card {
            Label("Workflow", systemImage: "waveform.path")
                .font(.headline)
                .foregroundStyle(.secondary)
            Text(snapshot.phase.replacingOccurrences(of: "_", with: " ").capitalized)
                .font(.system(.largeTitle, design: .rounded, weight: .semibold))
                .foregroundStyle(phaseColor(snapshot.phase))
                .accessibilityIdentifier("workflowPhase")
            if let detail = phaseDetail(snapshot.phase) {
                Text(detail)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
            Divider()
            Grid(alignment: .leading, horizontalSpacing: 18, verticalSpacing: 12) {
                valueRow("Sample", snapshot.sample)
                valueRow("Step", snapshot.step)
                valueRow("Treatment", snapshot.treatment)
                valueRow("Elapsed", snapshot.elapsed)
            }
            if session.link == .live, let receivedAt = session.receivedAt {
                Text("Updated \(receivedAt.formatted(date: .omitted, time: .standard))")
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(.secondary)
            }
        }
    }

    private func valueRow(_ label: String, _ value: String) -> some View {
        GridRow {
            Text(label).foregroundStyle(.secondary)
            Text(value.isEmpty ? "—" : value)
                .fontWeight(.medium)
                .monospacedDigit()
                .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private func instruments(_ snapshot: StationSnapshot) -> some View {
        card {
            Label("Instrument status", systemImage: "gauge.with.dots.needle.33percent")
                .font(.headline)
                .accessibilityAddTraits(.isHeader)
            if snapshot.diagnostics.isEmpty {
                Text("Waiting for the desktop diagnostic refresh.").foregroundStyle(.secondary)
            }
            ForEach(snapshot.diagnostics) { instrument in
                ViewThatFits(in: .horizontal) {
                    HStack(alignment: .firstTextBaseline) {
                        Text(instrument.name).fixedSize(horizontal: true, vertical: false)
                        Spacer(minLength: 8)
                        instrumentState(instrument)
                            .fixedSize(horizontal: true, vertical: false)
                    }
                    VStack(alignment: .leading, spacing: 4) {
                        Text(instrument.name)
                        instrumentState(instrument)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                .accessibilityElement(children: .combine)
            }
        }
    }

    private func instrumentState(_ instrument: StationSnapshot.Instrument) -> some View {
        Label(instrument.state.capitalized, systemImage: instrument.state == "fault" ? "exclamationmark.circle" : "circle.fill")
            .font(.subheadline)
            .foregroundStyle(instrument.state == "connected" ? mint : instrument.state == "fault" ? .orange : .secondary)
    }

    private func liveInstrument(_ telemetry: InstrumentTelemetry, _ snapshot: StationSnapshot) -> some View {
        card {
            Label("Instrument mirror", systemImage: "waveform.path")
                .font(.headline)
                .accessibilityAddTraits(.isHeader)
            ViewThatFits(in: .horizontal) {
                HStack(alignment: .top, spacing: 8) {
                    cutaway(telemetry, snapshot).frame(minWidth: 148)
                    cupInset(telemetry, snapshot).frame(width: 90)
                }
                VStack {
                    cutaway(telemetry, snapshot)
                    cupInset(telemetry, snapshot).frame(width: 100)
                }
            }
            Divider()
            squidReadout(telemetry.squid)
            baseline(telemetry.baseline, snapshot)
            if let calibration = telemetry.afCalibration {
                Divider()
                afCalibration(calibration)
            }
        }
    }

    private func cutaway(_ telemetry: InstrumentTelemetry, _ snapshot: StationSnapshot) -> some View {
        InstrumentCutaway(motion: telemetry.motion, phase: snapshot.phase, treatment: snapshot.treatment,
                          simulated: snapshot.mode == "simulation", calibration: telemetry.afCalibration)
    }

    private func cupInset(_ telemetry: InstrumentTelemetry, _ snapshot: StationSnapshot) -> some View {
        CupInset(cup: snapshot.sourceCup, phase: snapshot.phase, xy: telemetry.motion.trayMode == "xy",
                 clearance: telemetry.motion.clearanceSlot)
    }

    private func number(_ values: [Double]?, _ index: Int) -> String {
        guard let values, values.indices.contains(index), values[index].isFinite else { return "—" }
        return String(format: "%.4g", values[index])
    }

    @ViewBuilder private func squidReadout(_ squid: InstrumentTelemetry.Squid?) -> some View {
        Label("SQUID", systemImage: "waveform").font(.subheadline.bold())
        if let squid {
            Grid(alignment: .leading, horizontalSpacing: 10, verticalSpacing: 5) {
                GridRow {
                    Text("Axis")
                    Text("DVM V")
                    Text("Moment emu")
                }
                .foregroundStyle(.secondary)
                ForEach(0..<3) { axis in
                    GridRow {
                        Text(["X", "Y", "Z"][axis]).bold()
                        Text(number(squid.volts, axis))
                        Text(number(squid.momentEmu, axis))
                    }
                }
            }
            .font(.caption.monospacedDigit())
            Text([squid.stale ? "Last reading" : nil, squid.simulated ? "Simulated" : nil, squid.source.capitalized]
                .compactMap { $0 }.joined(separator: " · "))
                .font(.caption)
                .foregroundStyle(squid.stale ? Color.orange : Color.secondary)
        } else {
            Text("Waiting for SQUID readings").font(.caption).foregroundStyle(.secondary)
        }
    }

    @ViewBuilder private func baseline(_ baseline: InstrumentTelemetry.Baseline, _ snapshot: StationSnapshot) -> some View {
        let status = switch baseline.state {
        case "recording": "Recording · \(baseline.samples) samples"
        case "stopping": "Finishing the baseline CSV"
        case "saved": "Saved \(baseline.samples) samples on the station"
        case "error": "Baseline logging failed. Check the desktop."
        default: "Baseline idle"
        }
        Text(status).font(.caption).foregroundStyle(baseline.state == "error" ? Color.orange : Color.secondary)
        if let action = snapshot.allowedCommands.first(where: \.isBaseline) {
            Button {
                session.request(action, at: snapshot.revision)
            } label: {
                Label(action.title, systemImage: action.icon)
                    .frame(minHeight: 32)
            }
            .buttonStyle(.bordered)
            .disabled(session.commandPending)
            .accessibilityIdentifier(action.rawValue)
        }
        if session.baselinePending { ProgressView("Waiting for station") }
        if let notice = session.notice, notice.baseline {
            Text(notice.text).font(.caption).foregroundStyle(notice.isError ? .orange : mint)
        }
    }

    @ViewBuilder private func afCalibration(_ calibration: InstrumentTelemetry.AFCalibration) -> some View {
        let coil = calibration.coil == "axial" ? "Axial (Z)" : "Transverse"
        let status = switch calibration.state {
        case "sweeping": "Point \(calibration.point) of \(calibration.total)"
        case "stopping": "Stopping and verifying field cutoff"
        case "recovering": "Verifying field cutoff"
        case "verified": "Safe state verified"
        case "review": "Curve ready for review at the station"
        case "error": "Check calibration at the station"
        default: "Setting up at the station"
        }
        Label("AF calibration · \(coil)", systemImage: "scope").font(.subheadline.bold())
        Text(calibration.simulated ? "Simulated · \(status)" : status)
            .font(.caption).foregroundStyle(.secondary)
        if calibration.state == "sweeping", calibration.total > 0 {
            ProgressView(value: Double(calibration.point), total: Double(calibration.total))
        }
        if !calibration.points.isEmpty {
            Grid(alignment: .leading, horizontalSpacing: 10, verticalSpacing: 5) {
                GridRow {
                    Text("Drive V")
                    Text("Monitor V")
                    Text("Field mT")
                }
                .foregroundStyle(.secondary)
                ForEach(calibration.points.indices, id: \.self) { index in
                    GridRow {
                        Text(number(calibration.points[index], 0))
                        Text(number(calibration.points[index], 1))
                        Text(number(calibration.points[index], 2))
                    }
                }
            }
            .font(.caption.monospacedDigit())
        }
    }

    private func controls(_ snapshot: StationSnapshot) -> some View {
        let actions = snapshot.allowedCommands.filter { !$0.isBaseline }
        return card {
            Label("Workflow controls", systemImage: "slider.horizontal.3")
                .font(.headline)
                .accessibilityAddTraits(.isHeader)
            if !snapshot.controlEnabled {
                Text("Enable remote workflow control on the desktop to operate here.")
                    .foregroundStyle(.secondary)
            } else if actions.isEmpty {
                Text("There are currently no available workflow commands.")
                    .foregroundStyle(.secondary)
            } else {
                ForEach(actions) { action in
                    Button {
                        confirmation = Confirmation(action: action, revision: snapshot.revision)
                        confirming = true
                    } label: {
                        Label(action.title, systemImage: action.icon)
                            .frame(maxWidth: .infinity, minHeight: 32)
                    }
                    .buttonStyle(.bordered)
                    .tint(action == .halt ? .orange : mint)
                    .disabled(session.commandPending)
                    .accessibilityIdentifier("workflow-\(action.rawValue)")
                }
            }
            if session.commandPending && !session.baselinePending {
                ProgressView("Waiting for desktop acknowledgment")
            }
            if let notice = session.notice, !notice.baseline {
                Text(notice.text).foregroundStyle(notice.isError ? .orange : mint)
            }
        }
    }

    private func card<Content: View>(@ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 14, content: content)
            .padding(20)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(.white.opacity(0.065), in: RoundedRectangle(cornerRadius: 22))
            .overlay {
                RoundedRectangle(cornerRadius: 22).strokeBorder(.white.opacity(0.12))
                    .allowsHitTesting(false)
            }
    }

    private func phaseColor(_ phase: String) -> Color {
        switch phase {
        case "error", "halted", "paused": .orange
        case "idle": .primary
        default: mint
        }
    }

    private func phaseDetail(_ phase: String) -> String? {
        switch phase {
        case "returning": "RAPID is returning the station to its safe state."
        case "saving": "RAPID is writing the measurement record."
        case "error": "Check the RAPID desktop for the error and recovery status."
        default: nil
        }
    }
}

private struct InstrumentCutaway: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let motion: InstrumentTelemetry.Motion
    let phase: String
    let treatment: String
    let simulated: Bool
    let calibration: InstrumentTelemetry.AFCalibration?

    private var specimen: Double? {
        if let observed = motion.liftFraction { return min(1, max(0, observed)) }
        if simulated {
            return ["loading": 0.12, "positioning": 0.74, "treating": 0.62,
                    "measuring": 0.88, "returning": 0.12][phase]
        }
        return nil
    }

    private var afActive: Bool {
        calibration?.state == "sweeping" || (phase == "treating" &&
            ["AF", "ARM", "ATAF", "UAF", "RR"].contains { treatment.uppercased().hasPrefix($0) })
    }

    var body: some View {
        let stageX = motion.trayXy?.first ?? 0
        let stageY = motion.trayXy?.dropFirst().first ?? 0
        let squidActive = phase == "measuring"
        GeometryReader { geometry in
            let top = 21.0
            let travel = Double(geometry.size.height) - top - 12
            let width = geometry.size.width
            ZStack {
                Capsule().fill(.white.opacity(0.095)).frame(width: 16, height: travel + 8)
                    .position(x: 32, y: top + travel / 2)
                RoundedRectangle(cornerRadius: 3).fill(.blue.opacity(0.53)).frame(width: 52, height: 8)
                    .position(x: 32 + stageX * 6, y: top + travel * 0.12 + stageY * 2)
                RoundedRectangle(cornerRadius: 2).strokeBorder(.green.opacity(0.6), lineWidth: 2)
                    .frame(width: 34, height: 8).position(x: 32, y: top + travel * 0.38)
                RoundedRectangle(cornerRadius: 3).strokeBorder(.orange.opacity(afActive ? 1 : 0.5), lineWidth: 3)
                    .frame(width: 43, height: 11).position(x: 32, y: top + travel * 0.62)
                HStack(spacing: 3) {
                    ForEach(0..<3) { _ in
                        Ellipse().strokeBorder(.mint.opacity(squidActive ? 1 : 0.6), lineWidth: 1.5)
                            .frame(width: 11, height: 7)
                    }
                }
                .position(x: 32, y: top + travel * 0.88)
                if let specimen {
                    let distance = top - 12 + travel * specimen
                    Rectangle().fill(.yellow.opacity(0.85)).frame(width: 2, height: distance)
                        .position(x: 32, y: 12 + distance / 2)
                    RoundedRectangle(cornerRadius: 1.5).fill(.yellow).frame(width: 8, height: 6)
                        .position(x: 32, y: top + travel * specimen)
                }
                ZStack {
                    RoundedRectangle(cornerRadius: 4).fill(.white.opacity(0.18))
                    Circle().strokeBorder(.white.opacity(0.8), lineWidth: 1).frame(width: 10, height: 10)
                    if let degrees = motion.turnDegrees {
                        Rectangle().fill(.white).frame(width: 1, height: 4).offset(y: -2)
                            .rotationEffect(.degrees(degrees))
                    }
                }
                .frame(width: 20, height: 15).position(x: 32, y: 12)
                Group {
                    caption("Turn motor", 12, width)
                    caption(motion.trayMode == "xy" ? "XY tray" : "Sample chain", top + travel * 0.12, width)
                    caption("Susceptibility coil", top + travel * 0.38, width)
                    caption("AF coils", top + travel * 0.62, width, afActive ? .orange : .secondary)
                    caption("SQUID X / Y / Z", top + travel * 0.88, width, squidActive ? .mint : .secondary)
                }
            }
            .animation(reduceMotion ? nil : .easeInOut(duration: 0.24), value: specimen)
            .animation(reduceMotion ? nil : .easeInOut(duration: 0.24), value: stageX)
            .animation(reduceMotion ? nil : .easeInOut(duration: 0.24), value: stageY)
        }
        .frame(height: 128)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Instrument cutaway. Turn motor, sample tray, susceptibility coil, AF coils, SQUID sensors")
        .accessibilityValue(phase.capitalized)
    }

    private func caption(_ label: String, _ y: Double, _ width: CGFloat, _ tint: Color = .secondary) -> some View {
        Text(label).font(.caption2).foregroundStyle(tint).lineLimit(1).minimumScaleFactor(0.8)
            .frame(maxWidth: .infinity, alignment: .leading).padding(.leading, 62)
            .position(x: width / 2, y: y)
    }
}

private struct CupInset: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var pulse = false
    let cup: SourceCup?
    let phase: String
    let xy: Bool
    let clearance: Int

    var body: some View {
        VStack(spacing: 5) {
            Text(cup.map { "Cup \($0.number)" } ?? "Cup —")
                .font(.caption.bold()).lineLimit(1).minimumScaleFactor(0.75)
                .foregroundStyle(cup == nil ? Color.secondary : .yellow)
            GeometryReader { geometry in
                let size = geometry.size
                Canvas { context, _ in
                    if xy {
                        for slot in 1...100 {
                            let point = center(slot, size)
                            let ring = Path(ellipseIn: CGRect(x: point.x - 1.45, y: point.y - 1.45, width: 2.9, height: 2.9))
                            if slot == clearance {
                                context.stroke(ring, with: .color(.secondary), lineWidth: 0.7)
                            } else {
                                context.fill(ring, with: .color(.white.opacity(0.38)))
                            }
                        }
                    } else {
                        let mid = size.height / 2
                        var track = Path()
                        track.move(to: CGPoint(x: 8, y: mid))
                        track.addLine(to: CGPoint(x: size.width - 8, y: mid))
                        context.stroke(track, with: .color(.secondary), lineWidth: 1)
                        for link in 0..<5 {
                            let x = 8 + (size.width - 16) * CGFloat(link) / 4
                            context.fill(Path(ellipseIn: CGRect(x: x - 2.5, y: mid - 2.5, width: 5, height: 5)),
                                         with: .color(.white.opacity(0.5)))
                        }
                    }
                }
                if let cup, !xy || (1...100).contains(cup.number) {
                    let point = xy ? center(cup.number, size) : CGPoint(x: size.width / 2, y: size.height / 2)
                    Circle().fill(.yellow).frame(width: 5, height: 5).position(point)
                    Circle().strokeBorder(.yellow, lineWidth: 1)
                        .frame(width: 9, height: 9).scaleEffect(pulse ? 1.65 : 1)
                        .opacity(pulse ? 0 : 0.8).position(point)
                }
            }
            .frame(height: 70)
        }
        .padding(.vertical, 8)
        .padding(.horizontal, 4)
        .background(.white.opacity(0.07), in: RoundedRectangle(cornerRadius: 9))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(cup.map { "Source cup \($0.number), \($0.specimen)" } ?? "No active queue cup")
        .task(id: "\(cup?.number ?? 0)-\(phase == "measuring")") {
            pulse = false
            guard cup != nil, !reduceMotion else { return }
            try? await Task.sleep(for: .milliseconds(40))
            guard !Task.isCancelled else { return }
            withAnimation(.easeOut(duration: 0.65)) { pulse = true }
        }
    }

    private func center(_ slot: Int, _ size: CGSize) -> CGPoint {
        let row = (slot - 1) / 10
        let column = (slot - 1) % 10
        return CGPoint(x: (CGFloat(column) + 0.5 + (row.isMultiple(of: 2) ? 0 : 0.5)) * size.width / 10.5,
                       y: (CGFloat(row) + 0.5) * size.height / 10)
    }
}

private struct ConnectionSheet: View {
    @Environment(\.dismiss) private var dismiss
    let session: CompanionSession
    @Binding var address: String
    @Binding var pairingKey: String
    @Binding var pairingIssue: String?
    @State private var scanning = false
    @State private var cameraIssue: String?

    var body: some View {
        NavigationStack {
            Form {
                if PairingScanner.isSupported {
                    Section {
                        Button {
                            Task { await scanPairingCode() }
                        } label: {
                            Label("Scan Pairing Code", systemImage: "qrcode.viewfinder")
                        }
                        .accessibilityIdentifier("scanPairingCode")
                        if let cameraIssue {
                            Text(cameraIssue).foregroundStyle(.orange)
                        }
                    }
                }
                Section {
                    TextField("wss://station.example.org/rapid/v1", text: $address)
                        .textContentType(.URL)
                        .keyboardType(.URL)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .accessibilityLabel("Station WebSocket address")
                    SecureField("Pairing key", text: $pairingKey)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                } header: {
                    Text("Station")
                } footer: {
                    Text("Scan the code or copy the key from File → Mobile Companion → Start sharing / Pair device on the RAPID desktop.")
                }
                Section {
                    if session.link == .connecting {
                        ProgressView("Connecting")
                    } else {
                        Button("Connect") {
                            pairingIssue = nil
                            session.connect(address: address, token: pairingKey)
                        }
                        .accessibilityIdentifier("connectStation")
                            .disabled(address.isEmpty || pairingKey.isEmpty)
                    }
                    if session.link != .offline {
                        Button("Disconnect", role: .destructive) { session.disconnect() }
                    }
                    if let issue = pairingIssue ?? session.issue {
                        Text(issue).foregroundStyle(.orange)
                    }
                    Button("Demo Mode") {
                        session.startDemo()
                        dismiss()
                    }
                }
            }
            .navigationTitle("Station Connection")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
            .onChange(of: session.link) { _, link in
                if link == .live {
                    pairingKey = ""
                    dismiss()
                }
            }
            .fullScreenCover(isPresented: $scanning) {
                PairingScannerScreen { link in
                    address = link.endpoint.absoluteString
                    pairingKey = link.key
                    pairingIssue = nil
                    scanning = false
                }
            }
        }
    }

    private func scanPairingCode() async {
        cameraIssue = nil
        switch AVCaptureDevice.authorizationStatus(for: .video) {
        case .authorized:
            scanning = true
        case .notDetermined:
            if await AVCaptureDevice.requestAccess(for: .video) {
                scanning = true
            } else {
                cameraIssue = "Camera access is off. Enter the address and pairing key instead."
            }
        default:
            cameraIssue = "Allow camera access for RAPID in Settings to scan pairing codes, or enter the address and key."
        }
    }
}

private struct PairingScannerScreen: View {
    @Environment(\.dismiss) private var dismiss
    let onLink: (PairingLink) -> Void
    @State private var hint = "Point the camera at the pairing code on the RAPID desktop."

    var body: some View {
        NavigationStack {
            Group {
                if DataScannerViewController.isAvailable {
                    PairingScanner { text in
                        do {
                            onLink(try PairingLink(scanned: text))
                            return true
                        } catch {
                            hint = error.localizedDescription
                            return false
                        }
                    }
                    .ignoresSafeArea()
                } else {
                    ContentUnavailableView(
                        "Camera unavailable", systemImage: "camera",
                        description: Text("Enter the station address and pairing key instead.")
                    )
                }
            }
            .safeAreaInset(edge: .bottom) {
                Text(hint)
                    .font(.callout)
                    .multilineTextAlignment(.center)
                    .padding()
                    .frame(maxWidth: .infinity)
                    .background(.ultraThinMaterial)
            }
            .navigationTitle("Scan Pairing Code")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
            }
        }
    }
}

/// VisionKit QR scanner. `onCode` returns true once a code is accepted, which stops scanning.
private struct PairingScanner: UIViewControllerRepresentable {
    @MainActor static var isSupported: Bool { DataScannerViewController.isSupported }

    let onCode: (String) -> Bool

    func makeCoordinator() -> Coordinator { Coordinator(onCode: onCode) }

    func makeUIViewController(context: Context) -> DataScannerViewController {
        let scanner = DataScannerViewController(
            recognizedDataTypes: [.barcode(symbologies: [.qr])],
            qualityLevel: .balanced,
            recognizesMultipleItems: false,
            isHighFrameRateTrackingEnabled: false,
            isHighlightingEnabled: true
        )
        scanner.delegate = context.coordinator
        return scanner
    }

    func updateUIViewController(_ scanner: DataScannerViewController, context: Context) {
        context.coordinator.onCode = onCode
        if !scanner.isScanning, !context.coordinator.accepted {
            try? scanner.startScanning()
        }
    }

    static func dismantleUIViewController(_ scanner: DataScannerViewController, coordinator: Coordinator) {
        scanner.stopScanning()
    }

    @MainActor
    final class Coordinator: NSObject, DataScannerViewControllerDelegate {
        var onCode: (String) -> Bool
        var accepted = false

        init(onCode: @escaping (String) -> Bool) {
            self.onCode = onCode
        }

        func dataScanner(_ dataScanner: DataScannerViewController, didAdd addedItems: [RecognizedItem],
                         allItems: [RecognizedItem]) {
            guard !accepted else { return }
            for item in addedItems {
                if case .barcode(let code) = item, let text = code.payloadStringValue, onCode(text) {
                    accepted = true
                    dataScanner.stopScanning()
                    return
                }
            }
        }
    }
}
