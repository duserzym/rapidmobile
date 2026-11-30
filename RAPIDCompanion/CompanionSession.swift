import Foundation
import Observation

@MainActor @Observable
final class CompanionSession {
    enum Link {
        case offline, connecting, live, demo

        var title: String {
            switch self {
            case .offline: "Offline"
            case .connecting: "Connecting"
            case .live: "Live"
            case .demo: "Demo"
            }
        }
    }

    struct Notice {
        let text: String
        let isError: Bool
        var baseline = false
    }

    private struct PendingCommand {
        let id: UUID
        let sentAt: ContinuousClock.Instant
        let action: WorkflowCommand
    }

    private(set) var link: Link = .offline
    private(set) var snapshot: StationSnapshot?
    private(set) var receivedAt: Date?
    private(set) var notice: Notice?
    private(set) var issue: String?
    var commandPending: Bool { pending != nil }
    var baselinePending: Bool { pending?.action.isBaseline == true }

    private var pending: PendingCommand?
    private var demoSeconds = 0
    private var demoLogging = false
    private var demoBaselineSamples = 0
    private var credentials: (url: URL, token: String)?
    private var generation = UUID()
    private var connectionTask: Task<Void, Never>?
    private var socket: URLSessionWebSocketTask?
    private var lastFrame = ContinuousClock.now
    private let network = URLSession(configuration: .ephemeral, delegate: StationRedirectDelegate(), delegateQueue: nil)

    func connect(address: String, token: String) {
        do {
            let endpoint = try stationEndpoint(address)
            let key = token.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !key.isEmpty else {
                issue = "Enter the pairing key currently shown on the RAPID desktop."
                return
            }
            disconnect()
            credentials = (endpoint, key)
            resumeForeground()
        } catch {
            issue = error.localizedDescription
        }
    }

    func disconnect() {
        credentials = nil
        suspendConnection()
        notice = nil
        issue = nil
    }

    func suspendForBackground() {
        if link != .demo {
            suspendConnection()
        }
    }

    func resumeForeground() {
        guard let credentials, connectionTask == nil else { return }
        let sessionID = generation
        link = .connecting
        issue = nil
        connectionTask = Task { [weak self] in
            guard let self else { return }
            await self.runConnection(url: credentials.url, token: credentials.token, sessionID: sessionID)
        }
    }

    private func suspendConnection() {
        generation = UUID()
        connectionTask?.cancel()
        connectionTask = nil
        socket?.cancel(with: .goingAway, reason: nil)
        socket = nil
        clearLiveState()
        link = .offline
    }

    private func clearLiveState() {
        if let pending {
            notice = Notice(text: "Command outcome is unknown. Review the station state before retrying.",
                            isError: true, baseline: pending.action.isBaseline)
        }
        pending = nil
        snapshot = nil
        receivedAt = nil
    }

    private func runConnection(url: URL, token: String, sessionID: UUID) async {
        var hasConnected = false
        var failures = 0
        defer {
            if generation == sessionID {
                connectionTask = nil
            }
        }

        while !Task.isCancelled, generation == sessionID {
            let connection = network.webSocketTask(with: url)
            connection.maximumMessageSize = 32_768
            socket = connection
            lastFrame = .now
            connection.resume()
            let watchdog = Task { [weak self] in
                while !Task.isCancelled {
                    do { try await Task.sleep(for: .seconds(1)) } catch { return }
                    guard let self, self.socket === connection else { return }
                    if self.lastFrame.duration(to: .now) > .seconds(6) {
                        self.clearLiveState()
                        self.link = .connecting
                        connection.cancel(with: .goingAway, reason: nil)
                        return
                    }
                    if let pending = self.pending, pending.sentAt.duration(to: .now) > .seconds(6) {
                        self.notice = Notice(text: "The station did not acknowledge this request. Review its current state.",
                                             isError: true, baseline: pending.action.isBaseline)
                        self.pending = nil
                    }
                }
            }
            var incompatible = false
            do {
                try await send(ClientMessage(type: "hello", token: token), on: connection)
                while !Task.isCancelled {
                    let frame = try await connection.receive()
                    guard generation == sessionID else { break }
                    guard case .string(let text) = frame else { throw SessionError.incompatible }
                    let message = try StationMessage.decode(Data(text.utf8))
                    guard snapshot != nil || message.type == .snapshot else { throw SessionError.incompatible }
                    lastFrame = .now
                    accept(message)
                    hasConnected = true
                    failures = 0
                }
            } catch is DecodingError {
                incompatible = true
            } catch SessionError.incompatible {
                incompatible = true
            } catch {
                // A lost transport is eligible for reconnect after the first valid snapshot.
            }
            watchdog.cancel()
            connection.cancel(with: .goingAway, reason: nil)
            guard generation == sessionID, !Task.isCancelled else { return }
            socket = nil
            clearLiveState()
            if incompatible || !hasConnected || failures >= 3 {
                credentials = nil
                link = .offline
                issue = incompatible ? SessionError.incompatible.localizedDescription :
                    "Could not reach the station. Check the network, secure address, and current pairing key."
                return
            }
            link = .connecting
            do { try await Task.sleep(for: .seconds(1 << failures)) } catch { return }
            failures += 1
        }
    }

    private func accept(_ message: StationMessage) {
        if snapshot.map({ message.snapshot.revision >= $0.revision }) ?? true {
            snapshot = message.snapshot
            receivedAt = Date()
            link = .live
            issue = nil
        }
        if message.type == .ack, let pending, message.id == pending.id,
           let text = message.message, let accepted = message.accepted {
            self.pending = nil
            notice = Notice(text: text, isError: !accepted, baseline: pending.action.isBaseline)
        }
    }

    func request(_ action: WorkflowCommand, at revision: Int) {
        guard let snapshot, snapshot.revision == revision,
              snapshot.allowedCommands.contains(action), pending == nil else {
            notice = Notice(text: "Workflow changed. Review the current status before issuing a command.",
                            isError: true, baseline: action.isBaseline)
            return
        }
        if link == .demo {
            if action.isBaseline {
                demoLogging = action == .startBaseline
                if demoLogging { demoBaselineSamples = 0 }
                updateDemo(phase: snapshot.phase, revision: revision + 1)
                notice = Notice(text: demoLogging ? "Demo baseline logging started." : "Demo baseline logging stopped.",
                                isError: false, baseline: true)
                return
            }
            let phase = switch action {
            case .pause: "paused"
            case .resume: "measuring"
            case .halt: "halted"
            default: snapshot.phase
            }
            updateDemo(phase: phase, revision: revision + 1)
            notice = Notice(text: "Demo workflow \(phase).", isError: false)
            return
        }
        guard link == .live, let socket else { return }
        let id = UUID()
        notice = nil
        pending = PendingCommand(id: id, sentAt: .now, action: action)
        let command = ClientMessage(type: "command", id: id, action: action, revision: revision)
        Task { [weak self] in
            guard let self, self.socket === socket, self.pending?.id == id else { return }
            do {
                try await self.send(command, on: socket)
            } catch {
                guard self.socket === socket, self.pending?.id == id else { return }
                self.clearLiveState()
                self.link = .connecting
                socket.cancel(with: .goingAway, reason: nil)
            }
        }
    }

    private func send(_ message: ClientMessage, on socket: URLSessionWebSocketTask) async throws {
        let data = try JSONEncoder().encode(message)
        try await socket.send(.string(String(decoding: data, as: UTF8.self)))
    }

    func startDemo() {
        disconnect()
        link = .demo
        demoSeconds = 83
        demoLogging = false
        demoBaselineSamples = 0
        updateDemo(phase: "measuring", revision: 1)
    }

    func tickDemo() {
        guard link == .demo, let snapshot else { return }
        if snapshot.phase == "measuring" { demoSeconds += 1 }
        if demoLogging { demoBaselineSamples += 1 }
        updateDemo(phase: snapshot.phase, revision: snapshot.revision)
    }

    private func updateDemo(phase: String, revision: Int) {
        let actions: [WorkflowCommand] = switch phase {
        case "paused": [.resume, .halt]
        case "halted": []
        default: [.pause, .halt]
        }
        snapshot = StationSnapshot(
            revision: revision, station: "Demo Station", mode: "simulation", phase: phase,
            sample: "DEMO-01A", step: "Step 3 of 8", treatment: "AF 20 mT",
            elapsed: String(format: "%02d:%02d:%02d", demoSeconds / 3600, demoSeconds / 60 % 60, demoSeconds % 60),
            controlEnabled: true, allowedCommands: actions + [demoLogging ? .stopBaseline : .startBaseline],
            diagnostics: ["SQUID", "Vacuum", "AF Demag", "DC Motors"].map {
                StationSnapshot.Instrument(name: $0, state: "simulated")
            },
            sourceCup: phase == "halted" ? nil : SourceCup(number: 12, specimen: "DEMO-01A"),
            instrument: InstrumentTelemetry(
                motion: .init(liftFraction: phase == "halted" ? 0.12 : 0.88,
                              turnDegrees: Double(demoSeconds % 4 * 90), trayMode: "xy", trayXy: nil, clearanceSlot: 46),
                squid: .init(timestamp: "", source: "Measurement", simulated: true,
                             volts: [0.00387, -0.00175, 0.000194], momentEmu: [1.23e-6, -7.51e-7, 3.4e-7], stale: false),
                baseline: .init(state: demoLogging ? "recording" : "idle", samples: demoBaselineSamples), afCalibration: nil
            )
        )
        receivedAt = Date()
    }
}

private final class StationRedirectDelegate: NSObject, URLSessionTaskDelegate {
    func urlSession(
        _ session: URLSession, task: URLSessionTask, willPerformHTTPRedirection response: HTTPURLResponse,
        newRequest request: URLRequest, completionHandler: @escaping (URLRequest?) -> Void
    ) {
        completionHandler(nil)
    }
}
