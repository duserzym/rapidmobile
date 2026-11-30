import XCTest
@testable import RapidCompanionCore

/// Fixtures are verbatim messages from the RAPID desktop bridge, recorded with
/// `tools/export_companion_fixtures.py` in the RAPID repository.
final class ProtocolContractTests: XCTestCase {
    private func fixture(_ name: String) throws -> Data {
        let url = try XCTUnwrap(
            Bundle.module.url(forResource: name, withExtension: "json", subdirectory: "Fixtures"),
            "Missing fixture \(name).json"
        )
        return try Data(contentsOf: url)
    }

    private func replacing(_ data: Data, _ old: String, with new: String) throws -> Data {
        let text = String(decoding: data, as: UTF8.self)
        XCTAssertTrue(text.contains(old), "Fixture no longer contains \(old)")
        return Data(text.replacingOccurrences(of: old, with: new).utf8)
    }

    private func assertIncompatible(_ data: Data, file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertThrowsError(try StationMessage.decode(data), file: file, line: line) { error in
            if case SessionError.incompatible = error { return }
            if error is DecodingError { return }
            XCTFail("Unexpected error \(error)", file: file, line: line)
        }
    }

    func testReadOnlySnapshotFromDesktop() throws {
        let message = try StationMessage.decode(fixture("snapshot-read-only"))
        XCTAssertEqual(message.type, .snapshot)
        XCTAssertNil(message.id)
        let snapshot = message.snapshot
        XCTAssertEqual(snapshot.revision, 1)
        XCTAssertEqual(snapshot.station, "IRM RAPID")
        XCTAssertEqual(snapshot.mode, "hardware")
        XCTAssertEqual(snapshot.phase, "measuring")
        XCTAssertEqual(snapshot.sample, "BC-12A")
        XCTAssertEqual(snapshot.treatment, "AF 20 mT")
        XCTAssertEqual(snapshot.elapsed, "00:01:23")
        XCTAssertFalse(snapshot.controlEnabled)
        XCTAssertEqual(snapshot.allowedCommands, [])
        XCTAssertEqual(snapshot.diagnostics.map(\.name), ["SQUID", "Vacuum", "AF Demag", "DC Motors"])
        XCTAssertEqual(snapshot.diagnostics.map(\.state), ["connected", "connected", "fault", "disconnected"])
        XCTAssertNil(snapshot.sourceCup)
        XCTAssertNil(snapshot.instrument)
    }

    func testControlSnapshotOffersDesktopCommands() throws {
        let snapshot = try StationMessage.decode(fixture("snapshot-control")).snapshot
        XCTAssertTrue(snapshot.controlEnabled)
        XCTAssertEqual(snapshot.allowedCommands, [.pause, .halt])
        XCTAssertEqual(snapshot.revision, 2)
    }

    func testAcceptedAndRejectedAcknowledgments() throws {
        let accepted = try StationMessage.decode(fixture("ack-accepted"))
        XCTAssertEqual(accepted.type, .ack)
        XCTAssertNotNil(accepted.id)
        XCTAssertEqual(accepted.accepted, true)
        XCTAssertEqual(accepted.message, "Pause requested.")
        XCTAssertEqual(accepted.snapshot.phase, "paused")
        XCTAssertEqual(accepted.snapshot.allowedCommands, [.resume, .halt])

        let stale = try StationMessage.decode(fixture("ack-stale-revision"))
        XCTAssertEqual(stale.accepted, false)
        XCTAssertEqual(stale.message, "Workflow changed. Review current status and try again.")
        XCTAssertGreaterThanOrEqual(stale.snapshot.revision, accepted.snapshot.revision)
    }

    func testUnknownCommandsAndFieldsFromNewerDesktopAreIgnored() throws {
        var data = try replacing(fixture("snapshot-control"), #""allowed_commands":["pause","halt"]"#,
                                 with: #""allowed_commands":["pause","recalibrate","halt"]"#)
        data = try replacing(data, #""revision":2"#, with: #""revision":2,"queue_eta":"00:40:00""#)
        let snapshot = try StationMessage.decode(data).snapshot
        XCTAssertEqual(snapshot.allowedCommands, [.pause, .halt])
    }

    func testInstrumentAndCalibrationSnapshotsFromDesktop() throws {
        let snapshot = try StationMessage.decode(fixture("snapshot-instrument")).snapshot
        XCTAssertEqual(snapshot.sourceCup, SourceCup(number: 12, specimen: "BC-12A"))
        let telemetry = try XCTUnwrap(snapshot.instrument)
        XCTAssertEqual(telemetry.motion.liftFraction, 0.88)
        XCTAssertEqual(telemetry.motion.trayXy, [0.2, -0.3])
        XCTAssertEqual(telemetry.squid?.volts, [0.1, -0.2, 0.3])
        XCTAssertEqual(telemetry.squid?.momentEmu, [1e-6, -2e-6, 3e-6])
        XCTAssertEqual(telemetry.baseline.state, "idle")
        XCTAssertTrue(snapshot.allowedCommands.contains(.startBaseline))

        let ack = try StationMessage.decode(fixture("ack-baseline"))
        XCTAssertEqual(ack.accepted, true)
        XCTAssertEqual(ack.snapshot.instrument?.baseline.state, "recording")
        XCTAssertTrue(ack.snapshot.allowedCommands.contains(.stopBaseline))

        let review = try StationMessage.decode(fixture("snapshot-calibration")).snapshot
        let calibration = try XCTUnwrap(review.instrument?.afCalibration)
        XCTAssertNil(review.sourceCup)
        XCTAssertTrue(review.allowedCommands.isEmpty)
        XCTAssertEqual(calibration.coil, "transverse")
        XCTAssertEqual(calibration.state, "review")
        XCTAssertEqual(calibration.points.last, [0.3, 0.6, 6.0])
    }

    func testIncompatibleMessagesAreRejected() throws {
        assertIncompatible(try replacing(fixture("snapshot-control"), #""v":1"#, with: #""v":2"#))
        assertIncompatible(try replacing(fixture("ack-accepted"), #","message":"Pause requested.""#, with: ""))
        assertIncompatible(try replacing(fixture("ack-accepted"), #""accepted":true,"#, with: ""))
        assertIncompatible(try replacing(fixture("snapshot-control"), #""type":"snapshot""#, with: #""type":"telemetry""#))
        assertIncompatible(try replacing(fixture("snapshot-control"), #""revision":2"#, with: #""revision":"2""#))
    }

    func testClientMessagesMatchDesktopExpectations() throws {
        let hello = try JSONSerialization.jsonObject(
            with: JSONEncoder().encode(ClientMessage(type: "hello", token: "pairing-key"))
        ) as? [String: Any]
        XCTAssertEqual(hello?["v"] as? Int, 1)
        XCTAssertEqual(hello?["type"] as? String, "hello")
        XCTAssertEqual(hello?["token"] as? String, "pairing-key")
        XCTAssertNil(hello?["id"])
        XCTAssertNil(hello?["action"])

        let id = UUID()
        let command = try JSONSerialization.jsonObject(
            with: JSONEncoder().encode(ClientMessage(type: "command", id: id, action: .halt, revision: 7))
        ) as? [String: Any]
        XCTAssertEqual(command?["type"] as? String, "command")
        XCTAssertEqual(command?["id"] as? String, id.uuidString)
        XCTAssertEqual(command?["action"] as? String, "halt")
        XCTAssertEqual(command?["revision"] as? Int, 7)
    }
}

final class StationEndpointTests: XCTestCase {
    func testSecureStationAddressesAreNormalized() throws {
        XCTAssertEqual(try stationEndpoint("wss://station.example.org").absoluteString,
                       "wss://station.example.org/rapid/v1")
        let trimmed = try stationEndpoint("  WSS://station.example.org:8443/rapid/v1\n")
        XCTAssertEqual(trimmed.host, "station.example.org")
        XCTAssertEqual(trimmed.port, 8443)
        XCTAssertEqual(trimmed.path, "/rapid/v1")
        XCTAssertEqual(try stationEndpoint("wss://station.example.org/").path, "/rapid/v1")
    }

    func testUnsafeOrAmbiguousAddressesAreRefused() {
        for address in [
            "", "station.example.org", "ws://station.example.org/rapid/v1",
            "https://station.example.org/rapid/v1", "wss:///rapid/v1",
            "wss://user:secret@station.example.org/rapid/v1", "wss://station.example.org/rapid/v1?key=1",
            "wss://station.example.org/rapid/v1#frag", "wss://station.example.org/other",
            "wss://station.example.org:0/rapid/v1",
        ] {
            XCTAssertThrowsError(try stationEndpoint(address), "Accepted \(address)")
        }
    }
}

final class PairingLinkTests: XCTestCase {
    private func desktopLink() throws -> String {
        let url = try XCTUnwrap(Bundle.module.url(forResource: "pairing-link", withExtension: "txt",
                                                  subdirectory: "Fixtures"))
        return try String(contentsOf: url, encoding: .utf8)
    }

    func testDesktopQRCodeFillsAddressAndKey() throws {
        let link = try PairingLink(scanned: desktopLink())
        XCTAssertEqual(link.endpoint.absoluteString, "wss://rapid-station.example.org:8443/rapid/v1")
        XCTAssertEqual(link.key.count, 32)
        XCTAssertTrue(link.key.allSatisfy { $0.isLetter || $0.isNumber || $0 == "-" || $0 == "_" })
        let opened = try PairingLink(try XCTUnwrap(URL(string: desktopLink().trimmingCharacters(in: .newlines))))
        XCTAssertEqual(opened, link)
    }

    func testOtherCodesAndUnsafeLinksAreRefused() throws {
        let good = try desktopLink().trimmingCharacters(in: .whitespacesAndNewlines)
        let station = "wss%3A%2F%2Fstation.example.org%2Frapid%2Fv1"
        for text in [
            "", "https://example.org", "hello world",
            good.replacingOccurrences(of: "rapid-companion://", with: "rapid://"),
            good.replacingOccurrences(of: "://pair?", with: "://connect?"),
            good.replacingOccurrences(of: "v=1", with: "v=2"),
            "rapid-companion://pair?v=1&url=\(station)",
            "rapid-companion://pair?v=1&url=\(station)&key=",
            "rapid-companion://pair?v=1&url=\(station)&key=a&key=b",
            "rapid-companion://pair?v=1&url=ws%3A%2F%2Fstation.example.org&key=abc",
            "rapid-companion://pair?v=1&url=wss%3A%2F%2Fuser%40station.example.org&key=abc",
            "rapid-companion://pair?v=1&url=\(station)&key=has%20space",
            "rapid-companion://pair?v=1&url=\(station)&key=abc#fragment",
            "rapid-companion://pair?v=1&url=\(station)&key=\(String(repeating: "k", count: 257))",
        ] {
            XCTAssertThrowsError(try PairingLink(scanned: text), "Accepted \(text)") { error in
                guard case SessionError.invalidPairingCode = error else {
                    return XCTFail("Unexpected error \(error) for \(text)")
                }
            }
        }
    }

    func testNewerDesktopsMayAddLinkParameters() throws {
        let link = try PairingLink(scanned: "rapid-companion://pair?v=1&url=wss%3A%2F%2Fstation.example.org&key=abc&label=IRM")
        XCTAssertEqual(link.endpoint.absoluteString, "wss://station.example.org/rapid/v1")
        XCTAssertEqual(link.key, "abc")
    }
}

@MainActor
final class DemoSessionTests: XCTestCase {
    func testDemoCommandsFollowRevisionRules() throws {
        let session = CompanionSession()
        session.startDemo()
        XCTAssertEqual(session.link, .demo)
        let start = try XCTUnwrap(session.snapshot)
        XCTAssertEqual(start.phase, "measuring")
        XCTAssertEqual(start.allowedCommands, [.pause, .halt, .startBaseline])

        session.request(.pause, at: start.revision)
        let paused = try XCTUnwrap(session.snapshot)
        XCTAssertEqual(paused.phase, "paused")
        XCTAssertEqual(paused.revision, start.revision + 1)
        XCTAssertEqual(paused.allowedCommands, [.resume, .halt, .startBaseline])

        session.request(.halt, at: start.revision)
        XCTAssertEqual(session.snapshot?.phase, "paused", "A stale revision must not act")
        XCTAssertEqual(session.notice?.isError, true)

        session.request(.halt, at: paused.revision)
        XCTAssertEqual(session.snapshot?.phase, "halted")
        XCTAssertEqual(session.snapshot?.allowedCommands, [.startBaseline])
    }

    func testDemoClockOnlyAdvancesWhileMeasuring() throws {
        let session = CompanionSession()
        session.startDemo()
        let before = try XCTUnwrap(session.snapshot?.elapsed)
        session.tickDemo()
        XCTAssertNotEqual(session.snapshot?.elapsed, before)

        session.request(.pause, at: try XCTUnwrap(session.snapshot?.revision))
        let paused = session.snapshot?.elapsed
        session.tickDemo()
        XCTAssertEqual(session.snapshot?.elapsed, paused)
    }
}
