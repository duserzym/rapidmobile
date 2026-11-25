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
                                instruments(snapshot)
                                controls(snapshot)
                            }
                        } else {
                            controls(snapshot)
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

    private func controls(_ snapshot: StationSnapshot) -> some View {
        card {
            Label("Workflow controls", systemImage: "slider.horizontal.3")
                .font(.headline)
                .accessibilityAddTraits(.isHeader)
            if !snapshot.controlEnabled {
                Text("Enable remote workflow control on the desktop to operate here.")
                    .foregroundStyle(.secondary)
            } else if snapshot.allowedCommands.isEmpty {
                Text("There are currently no available workflow commands.")
                    .foregroundStyle(.secondary)
            } else {
                ForEach(snapshot.allowedCommands) { action in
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
            if session.commandPending {
                ProgressView("Waiting for desktop acknowledgment")
            }
            if let notice = session.notice {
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
