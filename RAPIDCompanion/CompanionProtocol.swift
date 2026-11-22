import Foundation

enum WorkflowCommand: String, Codable, CaseIterable, Identifiable {
    case pause, resume, halt

    var id: String { rawValue }
    var title: String { rawValue.capitalized }

    var icon: String {
        switch self {
        case .pause: "pause.fill"
        case .resume: "play.fill"
        case .halt: "stop.fill"
        }
    }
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
    case invalidEndpoint, incompatible

    var errorDescription: String? {
        switch self {
        case .invalidEndpoint: "Enter a secure station URL such as wss://station.example.org/rapid/v1."
        case .incompatible: "This station returned an incompatible RAPID protocol message."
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
