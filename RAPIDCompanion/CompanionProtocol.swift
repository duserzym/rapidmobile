import Foundation

enum WorkflowCommand: String, Codable, CaseIterable, Identifiable {
    case pause, resume, halt
    case startBaseline = "start_baseline"
    case stopBaseline = "stop_baseline"

    var id: String { rawValue }
    var title: String {
        switch self {
        case .startBaseline: "Log baseline"
        case .stopBaseline: "Stop logging"
        default: rawValue.capitalized
        }
    }

    var isBaseline: Bool { self == .startBaseline || self == .stopBaseline }

    var icon: String {
        switch self {
        case .pause: "pause.fill"
        case .resume: "play.fill"
        case .halt: "stop.fill"
        case .startBaseline: "record.circle"
        case .stopBaseline: "stop.circle"
        }
    }
}

struct SourceCup: Decodable, Equatable {
    let number: Int
    let specimen: String
}

struct InstrumentTelemetry: Decodable {
    struct Motion: Decodable {
        let liftFraction: Double?
        let turnDegrees: Double?
        let trayMode: String
        let trayXy: [Double]?
        let clearanceSlot: Int
    }

    struct Squid: Decodable {
        let timestamp: String
        let source: String
        let simulated: Bool
        let volts: [Double]?
        let momentEmu: [Double]?
        let stale: Bool
    }

    struct Baseline: Decodable {
        let state: String
        let samples: Int
    }

    struct AFCalibration: Decodable {
        let coil: String
        let state: String
        let simulated: Bool
        let point: Int
        let total: Int
        let points: [[Double]]
    }

    let motion: Motion
    let squid: Squid?
    let baseline: Baseline
    let afCalibration: AFCalibration?
}

struct StationSnapshot: Decodable {
    struct Instrument: Decodable, Identifiable {
        let name: String
        let state: String
        var id: String { name }
    }

    let revision: Int
    let station: String
    let mode: String
    let phase: String
    let sample: String
    let step: String
    let treatment: String
    let elapsed: String
    let controlEnabled: Bool
    let allowedCommands: [WorkflowCommand]
    let diagnostics: [Instrument]
    let sourceCup: SourceCup?
    let instrument: InstrumentTelemetry?
}

extension StationSnapshot {
    private enum CodingKeys: String, CodingKey {
        case revision, station, mode, phase, sample, step, treatment, elapsed
        case controlEnabled, allowedCommands, diagnostics, sourceCup, instrument
    }

    /// Commands this app does not know are dropped instead of rejecting the whole
    /// snapshot, so a newer desktop can offer additional actions to newer clients.
    init(from decoder: Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        self.init(
            revision: try values.decode(Int.self, forKey: .revision),
            station: try values.decode(String.self, forKey: .station),
            mode: try values.decode(String.self, forKey: .mode),
            phase: try values.decode(String.self, forKey: .phase),
            sample: try values.decode(String.self, forKey: .sample),
            step: try values.decode(String.self, forKey: .step),
            treatment: try values.decode(String.self, forKey: .treatment),
            elapsed: try values.decode(String.self, forKey: .elapsed),
            controlEnabled: try values.decode(Bool.self, forKey: .controlEnabled),
            allowedCommands: try values.decode([String].self, forKey: .allowedCommands)
                .compactMap(WorkflowCommand.init(rawValue:)),
            diagnostics: try values.decode([Instrument].self, forKey: .diagnostics),
            sourceCup: try? values.decode(SourceCup.self, forKey: .sourceCup),
            instrument: try? values.decode(InstrumentTelemetry.self, forKey: .instrument)
        )
    }
}

struct ClientMessage: Encodable {
    let v = 1
    let type: String
    var token: String? = nil
    var id: UUID? = nil
    var action: WorkflowCommand? = nil
    var revision: Int? = nil
}

struct StationMessage: Decodable {
    enum Kind: String, Decodable {
        case snapshot, ack
    }

    let v: Int
    let type: Kind
    let snapshot: StationSnapshot
    let id: UUID?
    let accepted: Bool?
    let message: String?

    static func decode(_ data: Data) throws -> Self {
        let decoder = JSONDecoder()
        decoder.keyDecodingStrategy = .convertFromSnakeCase
        let message = try decoder.decode(Self.self, from: data)
        guard message.v == 1 else {
            throw SessionError.incompatible
        }
        if message.type == .ack, message.id == nil || message.accepted == nil || message.message == nil {
            throw SessionError.incompatible
        }
        return message
    }
}

enum SessionError: LocalizedError {
    case invalidEndpoint, incompatible, invalidPairingCode

    var errorDescription: String? {
        switch self {
        case .invalidEndpoint: "Enter a secure station URL such as wss://station.example.org/rapid/v1."
        case .incompatible: "This station returned an incompatible RAPID protocol message."
        case .invalidPairingCode: "This is not a current RAPID pairing code. Show the code from File → Mobile Companion on the desktop."
        }
    }
}

func stationEndpoint(_ address: String) throws -> URL {
    let trimmed = address.trimmingCharacters(in: .whitespacesAndNewlines)
    guard var components = URLComponents(string: trimmed),
          components.scheme?.lowercased() == "wss",
          let host = components.host, !host.isEmpty,
          components.user == nil, components.password == nil,
          components.fragment == nil, components.query == nil,
          components.port.map({ (1...65_535).contains($0) }) ?? true,
          ["", "/", "/rapid/v1"].contains(components.percentEncodedPath) else {
        throw SessionError.invalidEndpoint
    }
    components.path = "/rapid/v1"
    guard let url = components.url else { throw SessionError.invalidEndpoint }
    return url
}

/// The station address and pairing key carried by the desktop's QR code:
/// `rapid-companion://pair?v=1&url=<wss address>&key=<pairing key>`.
/// A link only fills in the connection form; the operator still confirms Connect.
struct PairingLink: Equatable {
    static let scheme = "rapid-companion"

    let endpoint: URL
    let key: String

    init(_ url: URL) throws {
        guard let components = URLComponents(url: url, resolvingAgainstBaseURL: false),
              components.scheme?.lowercased() == Self.scheme,
              components.host?.lowercased() == "pair",
              components.percentEncodedPath.isEmpty || components.percentEncodedPath == "/",
              components.user == nil, components.password == nil, components.fragment == nil,
              let items = components.queryItems else {
            throw SessionError.invalidPairingCode
        }
        func single(_ name: String) throws -> String {
            let values = items.filter { $0.name == name }
            guard values.count == 1, let value = values[0].value, !value.isEmpty else {
                throw SessionError.invalidPairingCode
            }
            return value
        }
        guard try single("v") == "1" else { throw SessionError.invalidPairingCode }
        let key = try single("key")
        guard key.count <= 256, key.unicodeScalars.allSatisfy({ $0.isASCII && $0.value > 32 && $0.value < 127 }) else {
            throw SessionError.invalidPairingCode
        }
        guard let endpoint = try? stationEndpoint(try single("url")) else { throw SessionError.invalidPairingCode }
        self.endpoint = endpoint
        self.key = key
    }

    init(scanned text: String) throws {
        guard let url = URL(string: text.trimmingCharacters(in: .whitespacesAndNewlines)) else {
            throw SessionError.invalidPairingCode
        }
        try self.init(url)
    }
}
