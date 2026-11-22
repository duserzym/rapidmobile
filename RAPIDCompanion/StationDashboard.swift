import SwiftUI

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
                ConnectionSheet(session: session, address: $stationAddress)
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
        .onChange(of: scenePhase) { _, phase in
            if phase == .background { session.suspendForBackground() }
            if phase == .active { session.resumeForeground() }
        }
        #if DEBUG
        .task {
            if ProcessInfo.processInfo.arguments.contains("--demo-screenshot"), session.link == .offline {
                session.startDemo()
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
    @State private var pairingKey = ""

    var body: some View {
        NavigationStack {
            Form {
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
                    Text("Find the pairing key in File → Mobile Companion on the RAPID desktop.")
                }
                Section {
                    if session.link == .connecting {
                        ProgressView("Connecting")
                    } else {
                        Button("Connect") { session.connect(address: address, token: pairingKey) }
                            .disabled(address.isEmpty || pairingKey.isEmpty)
                    }
                    if session.link != .offline {
                        Button("Disconnect", role: .destructive) { session.disconnect() }
                    }
                    if let issue = session.issue {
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
        }
    }
}
