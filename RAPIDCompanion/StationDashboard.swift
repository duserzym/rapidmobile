import AVFoundation
import SwiftUI
import VisionKit

struct StationDashboard: View {
    private struct Confirmation {
        let action: WorkflowCommand
        let revision: Int
    }

    @Environment(\.colorScheme) private var colorScheme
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

    private var tokens: RapidTokens { RapidTheme.tokens(for: colorScheme) }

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
            .background { RapidBackdrop() }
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
            RapidStatusChip(
                status: linkStatus(session.link),
                detail: session.link.title,
                systemImage: session.link == .live ? "dot.radiowaves.left.and.right" : nil
            )
            .accessibilityIdentifier("stationLink")
            Text(station.isEmpty ? "RAPID station" : station)
                .font(.largeTitle.bold())
                .foregroundStyle(tokens.isDark ? tokens.ink : tokens.maroon)
                .accessibilityAddTraits(.isHeader)
            RoundedRectangle(cornerRadius: 2)
                .fill(tokens.gold)
                .frame(width: 44, height: 3)
                .accessibilityHidden(true)
            if let snapshot = session.snapshot {
                Text(snapshot.mode == "simulation" ? "No-Comm simulation" : "Hardware mode")
                    .foregroundStyle(tokens.muted)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var offlineCard: some View {
        card {
            Label("Station status", systemImage: "waveform.path")
                .font(.headline)
                .foregroundStyle(tokens.isDark ? tokens.ink : tokens.maroon)
            if session.link == .connecting {
                ProgressView("Waiting for live station data")
                    .tint(tokens.tint)
                    .foregroundStyle(tokens.ink)
            } else {
                if let issue = session.issue {
                    RapidStatusChip(status: .error, detail: issue)
                } else {
                    Text("Connect to the desktop to view workflow and instrument status.")
                        .foregroundStyle(tokens.muted)
                }
                HStack(spacing: 12) {
                    Button("Connect Station") { showingConnection = true }
                        .buttonStyle(RapidPrimaryButtonStyle())
                    Button("Demo Mode") { session.startDemo() }
                        .buttonStyle(RapidGlassButtonStyle())
                        .accessibilityIdentifier("startDemo")
                }
            }
            if let notice = session.notice {
                RapidStatusChip(
                    status: notice.isError ? .warning : .ready,
                    detail: notice.text
                )
            }
        }
    }

    private func runCard(_ snapshot: StationSnapshot) -> some View {
        let status = workflowPhaseStatus(snapshot.phase)
        return card {
            HStack {
                Label("Workflow", systemImage: "waveform.path")
                    .font(.headline)
                    .foregroundStyle(tokens.muted)
                Spacer()
                RapidStatusChip(status: status)
            }
            Text(snapshot.phase.replacingOccurrences(of: "_", with: " ").capitalized)
                .font(.system(.largeTitle, design: .rounded, weight: .semibold))
                .foregroundStyle(tokens.statusStyle(status).foreground)
                .accessibilityIdentifier("workflowPhase")
            if let detail = phaseDetail(snapshot.phase) {
                Text(detail)
                    .font(.subheadline)
                    .foregroundStyle(tokens.muted)
            }
            Divider().overlay(tokens.outline)
            Grid(alignment: .leading, horizontalSpacing: 18, verticalSpacing: 12) {
                valueRow("Sample", snapshot.sample)
                valueRow("Step", snapshot.step)
                valueRow("Treatment", snapshot.treatment)
                valueRow("Elapsed", snapshot.elapsed)
            }
            if session.link == .live, let receivedAt = session.receivedAt {
                Text("Updated \(receivedAt.formatted(date: .omitted, time: .standard))")
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(tokens.muted)
            }
        }
    }

    private func valueRow(_ label: String, _ value: String) -> some View {
        GridRow {
            Text(label).foregroundStyle(tokens.muted)
            Text(value.isEmpty ? "—" : value)
                .fontWeight(.medium)
                .monospacedDigit()
                .foregroundStyle(tokens.ink)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private func instruments(_ snapshot: StationSnapshot) -> some View {
        card {
            Label("Instrument status", systemImage: "gauge.with.dots.needle.33percent")
                .font(.headline)
                .foregroundStyle(tokens.isDark ? tokens.ink : tokens.maroon)
                .accessibilityAddTraits(.isHeader)
            if snapshot.diagnostics.isEmpty {
                Text("Waiting for the desktop diagnostic refresh.")
                    .foregroundStyle(tokens.muted)
            }
            ForEach(snapshot.diagnostics) { instrument in
                ViewThatFits(in: .horizontal) {
                    HStack(alignment: .center) {
                        Text(instrument.name)
                            .foregroundStyle(tokens.ink)
                            .fixedSize(horizontal: true, vertical: false)
                        Spacer(minLength: 8)
                        instrumentState(instrument)
                            .fixedSize(horizontal: true, vertical: false)
                    }
                    VStack(alignment: .leading, spacing: 6) {
                        Text(instrument.name)
                            .foregroundStyle(tokens.ink)
                        instrumentState(instrument)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                .accessibilityElement(children: .combine)
            }
        }
    }

    private func instrumentState(_ instrument: StationSnapshot.Instrument) -> some View {
        RapidStatusChip(
            status: diagnosticStateStatus(instrument.state),
            detail: instrument.state.capitalized
        )
    }

    private func liveInstrument(_ telemetry: InstrumentTelemetry, _ snapshot: StationSnapshot) -> some View {
        card {
            Label("Instrument mirror", systemImage: "waveform.path")
                .font(.headline)
                .foregroundStyle(tokens.isDark ? tokens.ink : tokens.maroon)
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
            Divider().overlay(tokens.outline)
            squidReadout(telemetry.squid)
            baseline(telemetry.baseline, snapshot)
            if let calibration = telemetry.afCalibration {
                Divider().overlay(tokens.outline)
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
        Label("SQUID", systemImage: "waveform")
            .font(.subheadline.bold())
            .foregroundStyle(tokens.ink)
        if let squid {
            Grid(alignment: .leading, horizontalSpacing: 10, verticalSpacing: 5) {
                GridRow {
                    Text("Axis")
                    Text("DVM V")
                    Text("Moment emu")
                }
                .foregroundStyle(tokens.muted)
                ForEach(0..<3) { axis in
                    GridRow {
                        Text(["X", "Y", "Z"][axis]).bold()
                        Text(number(squid.volts, axis))
                        Text(number(squid.momentEmu, axis))
                    }
                    .foregroundStyle(tokens.ink)
                }
            }
            .font(.caption.monospacedDigit())
            let chipStatus: RapidStatus = squid.stale ? .warning : (squid.simulated ? .simulated : .ready)
            let chipDetail = [squid.stale ? "Last reading" : nil,
                              squid.source.isEmpty ? nil : squid.source.capitalized]
                .compactMap { $0 }.joined(separator: " · ")
            RapidStatusChip(status: chipStatus, detail: chipDetail.isEmpty ? nil : chipDetail)
        } else {
            Text("Waiting for SQUID readings")
                .font(.caption)
                .foregroundStyle(tokens.muted)
        }
    }

    @ViewBuilder private func baseline(_ baseline: InstrumentTelemetry.Baseline, _ snapshot: StationSnapshot) -> some View {
        let statusText = switch baseline.state {
        case "recording": "Recording · \(baseline.samples) samples"
        case "stopping": "Finishing the baseline CSV"
        case "saved": "Saved \(baseline.samples) samples on the station"
        case "error": "Baseline logging failed. Check the desktop."
        default: "Baseline idle"
        }
        RapidStatusChip(status: baselineStateStatus(baseline.state), detail: statusText)
        if let action = snapshot.allowedCommands.first(where: \.isBaseline) {
            Button {
                session.request(action, at: snapshot.revision)
            } label: {
                Label(action.title, systemImage: action.icon)
                    .frame(minHeight: 24)
            }
            .buttonStyle(RapidGlassButtonStyle())
            .disabled(session.commandPending)
            .accessibilityIdentifier(action.rawValue)
        }
        if session.baselinePending {
            ProgressView("Waiting for station")
                .tint(tokens.tint)
                .foregroundStyle(tokens.muted)
        }
        if let notice = session.notice, notice.baseline {
            RapidStatusChip(
                status: notice.isError ? .error : .ready,
                detail: notice.text
            )
        }
    }

    @ViewBuilder private func afCalibration(_ calibration: InstrumentTelemetry.AFCalibration) -> some View {
        let coil = calibration.coil == "axial" ? "Axial (Z)" : "Transverse"
        let statusText = switch calibration.state {
        case "sweeping": "Point \(calibration.point) of \(calibration.total)"
        case "stopping": "Stopping and verifying field cutoff"
        case "recovering": "Verifying field cutoff"
        case "verified": "Safe state verified"
        case "review": "Curve ready for review at the station"
        case "error": "Check calibration at the station"
        default: "Setting up at the station"
        }
        Label("AF calibration · \(coil)", systemImage: "scope")
            .font(.subheadline.bold())
            .foregroundStyle(tokens.ink)
        RapidStatusChip(
            status: calibrationStateStatus(calibration.state, simulated: calibration.simulated),
            detail: statusText
        )
        if calibration.state == "sweeping", calibration.total > 0 {
            ProgressView(value: Double(calibration.point), total: Double(calibration.total))
                .tint(tokens.tint)
        }
        if !calibration.points.isEmpty {
            Grid(alignment: .leading, horizontalSpacing: 10, verticalSpacing: 5) {
                GridRow {
                    Text("Drive V")
                    Text("Monitor V")
                    Text("Field mT")
                }
                .foregroundStyle(tokens.muted)
                ForEach(calibration.points.indices, id: \.self) { index in
                    GridRow {
                        Text(number(calibration.points[index], 0))
                        Text(number(calibration.points[index], 1))
                        Text(number(calibration.points[index], 2))
                    }
                    .foregroundStyle(tokens.ink)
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
                .foregroundStyle(tokens.isDark ? tokens.ink : tokens.maroon)
                .accessibilityAddTraits(.isHeader)
            if !snapshot.controlEnabled {
                Text("Enable remote workflow control on the desktop to operate here.")
                    .foregroundStyle(tokens.muted)
            } else if actions.isEmpty {
                Text("There are currently no available workflow commands.")
                    .foregroundStyle(tokens.muted)
            } else {
                ForEach(actions) { action in
                    workflowActionButton(action, revision: snapshot.revision)
                }
            }
            if session.commandPending && !session.baselinePending {
                ProgressView("Waiting for desktop acknowledgment")
                    .tint(tokens.tint)
                    .foregroundStyle(tokens.muted)
            }
            if let notice = session.notice, !notice.baseline {
                RapidStatusChip(
                    status: notice.isError ? .error : .ready,
                    detail: notice.text
                )
            }
        }
    }

    @ViewBuilder
    private func workflowActionButton(_ action: WorkflowCommand, revision: Int) -> some View {
        let button = Button {
            confirmation = Confirmation(action: action, revision: revision)
            confirming = true
        } label: {
            Label(action.title, systemImage: action.icon)
                .frame(maxWidth: .infinity, minHeight: 24)
        }
        .disabled(session.commandPending)
        .accessibilityIdentifier("workflow-\(action.rawValue)")

        if action == .halt {
            button.buttonStyle(RapidDangerButtonStyle())
        } else if action == .resume {
            button.buttonStyle(RapidPrimaryButtonStyle())
        } else {
            button.buttonStyle(RapidGlassButtonStyle())
        }
    }

    private func card<Content: View>(@ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 14, content: content)
            .padding(20)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(tokens.surface, in: RoundedRectangle(cornerRadius: 20))
            .overlay {
                RoundedRectangle(cornerRadius: 19)
                    .strokeBorder(tokens.border, lineWidth: 1)
                    .padding(1)
                    .allowsHitTesting(false)
            }
            .overlay {
                RoundedRectangle(cornerRadius: 20)
                    .strokeBorder(tokens.outline, lineWidth: 1)
                    .allowsHitTesting(false)
            }
            .shadow(color: tokens.cardShadow, radius: 14, x: 0, y: 6)
    }

    private func linkStatus(_ link: CompanionSession.Link) -> RapidStatus {
        switch link {
        case .live: .ready
        case .demo: .simulated
        case .connecting: .active
        case .offline: .unavailable
        }
    }

    private func workflowPhaseStatus(_ phase: String) -> RapidStatus {
        switch phase.lowercased() {
        case "idle", "complete", "ready": .ready
        case "paused", "halted", "stopping", "recovering": .warning
        case "error", "fault": .error
        case "unavailable", "offline", "disconnected": .unavailable
        case "simulated": .simulated
        default: .active
        }
    }

    private func diagnosticStateStatus(_ state: String) -> RapidStatus {
        switch state.lowercased() {
        case "connected", "ready", "ok", "idle", "verified": .ready
        case "active", "running", "busy", "recording", "sweeping", "measuring": .active
        case "warning", "degraded", "stale", "paused": .warning
        case "fault", "error", "failed": .error
        case "simulated", "demo": .simulated
        default: .unavailable
        }
    }

    private func baselineStateStatus(_ state: String) -> RapidStatus {
        switch state.lowercased() {
        case "recording", "stopping": .active
        case "saved", "idle": .ready
        case "error": .error
        default: .unavailable
        }
    }

    private func calibrationStateStatus(_ state: String, simulated: Bool) -> RapidStatus {
        switch state.lowercased() {
        case "error": .error
        case "stopping", "recovering": .warning
        case "verified", "review": simulated ? .simulated : .ready
        default: simulated ? .simulated : .active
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
    @Environment(\.colorScheme) private var colorScheme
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
        let tokens = RapidTheme.tokens(for: colorScheme)
        let stageX = motion.trayXy?.first ?? 0
        let stageY = motion.trayXy?.dropFirst().first ?? 0
        let squidActive = phase == "measuring"
        GeometryReader { geometry in
            let top = 21.0
            let travel = Double(geometry.size.height) - top - 12
            let width = geometry.size.width
            ZStack {
                Capsule().fill(tokens.ink.opacity(0.10)).frame(width: 16, height: travel + 8)
                    .position(x: 32, y: top + travel / 2)
                RoundedRectangle(cornerRadius: 3).fill(tokens.diagramTray.opacity(0.75)).frame(width: 52, height: 8)
                    .position(x: 32 + stageX * 6, y: top + travel * 0.12 + stageY * 2)
                RoundedRectangle(cornerRadius: 2).strokeBorder(tokens.statusReady.opacity(0.75), lineWidth: 2)
                    .frame(width: 34, height: 8).position(x: 32, y: top + travel * 0.38)
                RoundedRectangle(cornerRadius: 3).strokeBorder(tokens.statusWarning.opacity(afActive ? 1 : 0.45), lineWidth: 3)
                    .frame(width: 43, height: 11).position(x: 32, y: top + travel * 0.62)
                HStack(spacing: 3) {
                    ForEach(0..<3) { _ in
                        Ellipse().strokeBorder(tokens.tint.opacity(squidActive ? 1 : 0.45), lineWidth: 1.5)
                            .frame(width: 11, height: 7)
                    }
                }
                .position(x: 32, y: top + travel * 0.88)
                if let specimen {
                    let distance = top - 12 + travel * specimen
                    Rectangle().fill(tokens.gold.opacity(0.9)).frame(width: 2, height: distance)
                        .position(x: 32, y: 12 + distance / 2)
                    RoundedRectangle(cornerRadius: 1.5)
                        .fill(tokens.gold)
                        .overlay {
                            RoundedRectangle(cornerRadius: 1.5)
                                .strokeBorder(tokens.maroonDark.opacity(0.7), lineWidth: 0.75)
                        }
                        .frame(width: 8, height: 6)
                        .position(x: 32, y: top + travel * specimen)
                }
                ZStack {
                    RoundedRectangle(cornerRadius: 4).fill(tokens.ink.opacity(0.14))
                    Circle().strokeBorder(tokens.ink.opacity(0.75), lineWidth: 1).frame(width: 10, height: 10)
                    if let degrees = motion.turnDegrees {
                        Rectangle().fill(tokens.tint).frame(width: 1.2, height: 4).offset(y: -2)
                            .rotationEffect(.degrees(degrees))
                    }
                }
                .frame(width: 20, height: 15).position(x: 32, y: 12)
                Group {
                    caption("Turn motor", 12, width, tokens.muted)
                    caption(motion.trayMode == "xy" ? "XY tray" : "Sample chain", top + travel * 0.12, width, tokens.muted)
                    caption("Susceptibility coil", top + travel * 0.38, width, tokens.muted)
                    caption("AF coils", top + travel * 0.62, width, afActive ? tokens.statusWarning : tokens.muted)
                    caption("SQUID X / Y / Z", top + travel * 0.88, width, squidActive ? tokens.tint : tokens.muted)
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

    private func caption(_ label: String, _ y: Double, _ width: CGFloat, _ tint: Color) -> some View {
        Text(label).font(.caption2).foregroundStyle(tint).lineLimit(1).minimumScaleFactor(0.8)
            .frame(maxWidth: .infinity, alignment: .leading).padding(.leading, 62)
            .position(x: width / 2, y: y)
    }
}

private struct CupInset: View {
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var pulse = false
    let cup: SourceCup?
    let phase: String
    let xy: Bool
    let clearance: Int

    var body: some View {
        let tokens = RapidTheme.tokens(for: colorScheme)
        VStack(spacing: 5) {
            Text(cup.map { "Cup \($0.number)" } ?? "Cup —")
                .font(.caption.bold()).lineLimit(1).minimumScaleFactor(0.75)
                .foregroundStyle(cup == nil ? tokens.muted : tokens.tint)
            GeometryReader { geometry in
                let size = geometry.size
                Canvas { context, _ in
                    if xy {
                        for slot in 1...100 {
                            let point = center(slot, size)
                            let ring = Path(ellipseIn: CGRect(x: point.x - 1.45, y: point.y - 1.45, width: 2.9, height: 2.9))
                            if slot == clearance {
                                context.stroke(ring, with: .color(tokens.muted), lineWidth: 0.7)
                            } else {
                                context.fill(ring, with: .color(tokens.ink.opacity(0.28)))
                            }
                        }
                    } else {
                        let mid = size.height / 2
                        var track = Path()
                        track.move(to: CGPoint(x: 8, y: mid))
                        track.addLine(to: CGPoint(x: size.width - 8, y: mid))
                        context.stroke(track, with: .color(tokens.muted), lineWidth: 1)
                        for link in 0..<5 {
                            let x = 8 + (size.width - 16) * CGFloat(link) / 4
                            context.fill(Path(ellipseIn: CGRect(x: x - 2.5, y: mid - 2.5, width: 5, height: 5)),
                                         with: .color(tokens.ink.opacity(0.35)))
                        }
                    }
                }
                if let cup, !xy || (1...100).contains(cup.number) {
                    let point = xy ? center(cup.number, size) : CGPoint(x: size.width / 2, y: size.height / 2)
                    Circle()
                        .fill(tokens.gold)
                        .overlay { Circle().strokeBorder(tokens.maroonDark, lineWidth: 0.8) }
                        .frame(width: 6, height: 6)
                        .position(point)
                    Circle().strokeBorder(tokens.tint, lineWidth: 1.2)
                        .frame(width: 10, height: 10).scaleEffect(pulse ? 1.65 : 1)
                        .opacity(pulse ? 0 : 0.85).position(point)
                }
            }
            .frame(height: 70)
        }
        .padding(.vertical, 8)
        .padding(.horizontal, 4)
        .background(tokens.surfaceStrong, in: RoundedRectangle(cornerRadius: 10))
        .overlay {
            RoundedRectangle(cornerRadius: 10)
                .strokeBorder(tokens.outline, lineWidth: 1)
                .allowsHitTesting(false)
        }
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
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.dismiss) private var dismiss
    let session: CompanionSession
    @Binding var address: String
    @Binding var pairingKey: String
    @Binding var pairingIssue: String?
    @State private var scanning = false
    @State private var cameraIssue: String?

    var body: some View {
        let tokens = RapidTheme.tokens(for: colorScheme)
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
                            RapidStatusChip(status: .warning, detail: cameraIssue)
                        }
                    }
                    .listRowBackground(tokens.surfaceStrong)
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
                .listRowBackground(tokens.surfaceStrong)
                Section {
                    if session.link == .connecting {
                        ProgressView("Connecting")
                            .tint(tokens.tint)
                    } else {
                        Button {
                            pairingIssue = nil
                            session.connect(address: address, token: pairingKey)
                        } label: {
                            Text("Connect")
                                .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(RapidPrimaryButtonStyle())
                        .accessibilityIdentifier("connectStation")
                        .disabled(address.isEmpty || pairingKey.isEmpty)
                    }
                    if session.link != .offline {
                        Button("Disconnect", role: .destructive) { session.disconnect() }
                    }
                    if let issue = pairingIssue ?? session.issue {
                        RapidStatusChip(status: .error, detail: issue)
                    }
                    Button("Demo Mode") {
                        session.startDemo()
                        dismiss()
                    }
                }
                .listRowBackground(tokens.surfaceStrong)
            }
            .scrollContentBackground(.hidden)
            .background(tokens.canvas)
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
        .tint(RapidTheme.tint)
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
        .tint(RapidTheme.tint)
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
