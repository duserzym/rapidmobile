package edu.umn.irm.rapidcompanion

import edu.umn.irm.rapidcompanion.protocol.ClientMessage
import edu.umn.irm.rapidcompanion.protocol.PairingLink
import edu.umn.irm.rapidcompanion.protocol.SessionError
import edu.umn.irm.rapidcompanion.protocol.SourceCup
import edu.umn.irm.rapidcompanion.protocol.StationMessage
import edu.umn.irm.rapidcompanion.protocol.WorkflowCommand
import edu.umn.irm.rapidcompanion.protocol.stationEndpoint
import edu.umn.irm.rapidcompanion.session.CompanionSession
import java.io.File
import java.net.URI
import java.nio.charset.StandardCharsets
import java.util.UUID
import kotlinx.coroutines.ExperimentalCoroutinesApi
import kotlinx.coroutines.test.UnconfinedTestDispatcher
import kotlinx.coroutines.test.runTest
import kotlinx.serialization.json.Json
import kotlinx.serialization.json.int
import kotlinx.serialization.json.jsonObject
import kotlinx.serialization.json.jsonPrimitive
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNotEquals
import org.junit.Assert.assertNotNull
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Assert.fail
import org.junit.Test

private fun fixturesDirectory(): File {
    val configured = System.getProperty("rapid.fixtures.dir")
    val dir = if (!configured.isNullOrBlank()) {
        File(configured)
    } else {
        File("../../Tests/RapidCompanionCoreTests/Fixtures")
    }
    assertTrue("Missing fixtures directory at ${dir.absolutePath}", dir.isDirectory)
    return dir
}

private fun fixtureBytes(name: String, extension: String = "json"): ByteArray {
    val file = File(fixturesDirectory(), "$name.$extension")
    assertTrue("Missing fixture ${file.absolutePath}", file.isFile)
    return file.readBytes()
}

private fun fixtureText(name: String, extension: String = "json"): String =
    String(fixtureBytes(name, extension), StandardCharsets.UTF_8)

/**
 * Contract tests decoding verbatim messages from `Tests/RapidCompanionCoreTests/Fixtures/`
 * recorded from the RAPID desktop bridge, mirroring `ProtocolContractTests.swift`.
 */
class ProtocolContractTests {

    private fun replacing(text: String, old: String, replacement: String): String {
        assertTrue("Fixture no longer contains $old", text.contains(old))
        return text.replace(old, replacement)
    }

    private fun assertIncompatible(json: String) {
        try {
            StationMessage.decode(json)
            fail("Expected SessionError.Incompatible for payload: $json")
        } catch (_: SessionError.Incompatible) {
            // Expected
        }
    }

    @Test
    fun everyJsonFixtureInFixturesDirectoryDecodesSuccessfully() {
        val jsonFiles = fixturesDirectory()
            .listFiles { file -> file.isFile && file.extension == "json" }
            ?.sortedBy { it.name }
            .orEmpty()
        assertTrue("Expected at least 7 JSON fixtures, found ${jsonFiles.size}", jsonFiles.size >= 7)
        for (file in jsonFiles) {
            val decoded = StationMessage.decode(file.readBytes())
            assertEquals("Protocol version mismatch in ${file.name}", 1, decoded.v)
        }
    }

    @Test
    fun readOnlySnapshotFromDesktop() {
        val message = StationMessage.decode(fixtureBytes("snapshot-read-only"))
        assertEquals(StationMessage.Kind.SNAPSHOT, message.type)
        assertNull(message.id)
        val snapshot = message.snapshot
        assertEquals(1, snapshot.revision)
        assertEquals("IRM RAPID", snapshot.station)
        assertEquals("hardware", snapshot.mode)
        assertEquals("measuring", snapshot.phase)
        assertEquals("BC-12A", snapshot.sample)
        assertEquals("AF 20 mT", snapshot.treatment)
        assertEquals("00:01:23", snapshot.elapsed)
        assertFalse(snapshot.controlEnabled)
        assertEquals(emptyList<WorkflowCommand>(), snapshot.allowedCommands)
        assertEquals(
            listOf("SQUID", "Vacuum", "AF Demag", "DC Motors"),
            snapshot.diagnostics.map { it.name },
        )
        assertEquals(
            listOf("connected", "connected", "fault", "disconnected"),
            snapshot.diagnostics.map { it.state },
        )
        assertNull(snapshot.sourceCup)
        assertNull(snapshot.instrument)
    }

    @Test
    fun controlSnapshotOffersDesktopCommands() {
        val snapshot = StationMessage.decode(fixtureBytes("snapshot-control")).snapshot
        assertTrue(snapshot.controlEnabled)
        assertEquals(listOf(WorkflowCommand.PAUSE, WorkflowCommand.HALT), snapshot.allowedCommands)
        assertEquals(2, snapshot.revision)
    }

    @Test
    fun acceptedAndRejectedAcknowledgments() {
        val accepted = StationMessage.decode(fixtureBytes("ack-accepted"))
        assertEquals(StationMessage.Kind.ACK, accepted.type)
        assertNotNull(accepted.id)
        assertEquals(true, accepted.accepted)
        assertEquals("Pause requested.", accepted.message)
        assertEquals("paused", accepted.snapshot.phase)
        assertEquals(
            listOf(WorkflowCommand.RESUME, WorkflowCommand.HALT),
            accepted.snapshot.allowedCommands,
        )

        val stale = StationMessage.decode(fixtureBytes("ack-stale-revision"))
        assertEquals(false, stale.accepted)
        assertEquals("Workflow changed. Review current status and try again.", stale.message)
        assertTrue(stale.snapshot.revision >= accepted.snapshot.revision)
    }

    @Test
    fun unknownCommandsAndFieldsFromNewerDesktopAreIgnored() {
        var json = replacing(
            fixtureText("snapshot-control"),
            """"allowed_commands":["pause","halt"]""",
            """"allowed_commands":["pause","recalibrate","halt"]""",
        )
        json = replacing(
            json,
            """"revision":2""",
            """"revision":2,"queue_eta":"00:40:00"""",
        )
        val snapshot = StationMessage.decode(json).snapshot
        assertEquals(listOf(WorkflowCommand.PAUSE, WorkflowCommand.HALT), snapshot.allowedCommands)
    }

    @Test
    fun instrumentAndCalibrationSnapshotsFromDesktop() {
        val snapshot = StationMessage.decode(fixtureBytes("snapshot-instrument")).snapshot
        assertEquals(SourceCup(number = 12, specimen = "BC-12A"), snapshot.sourceCup)
        val telemetry = requireNotNull(snapshot.instrument)
        assertEquals(0.88, requireNotNull(telemetry.motion.liftFraction), 1e-9)
        assertEquals(listOf(0.2, -0.3), telemetry.motion.trayXy)
        assertEquals(listOf(0.1, -0.2, 0.3), telemetry.squid?.volts)
        assertEquals(listOf(1e-6, -2e-6, 3e-6), telemetry.squid?.momentEmu)
        assertEquals("idle", telemetry.baseline.state)
        assertTrue(WorkflowCommand.START_BASELINE in snapshot.allowedCommands)

        val ack = StationMessage.decode(fixtureBytes("ack-baseline"))
        assertEquals(true, ack.accepted)
        assertEquals("recording", ack.snapshot.instrument?.baseline?.state)
        assertTrue(WorkflowCommand.STOP_BASELINE in ack.snapshot.allowedCommands)

        val review = StationMessage.decode(fixtureBytes("snapshot-calibration")).snapshot
        val calibration = requireNotNull(review.instrument?.afCalibration)
        assertNull(review.sourceCup)
        assertTrue(review.allowedCommands.isEmpty())
        assertEquals("transverse", calibration.coil)
        assertEquals("review", calibration.state)
        assertEquals(listOf(0.3, 0.6, 6.0), calibration.points.last())
    }

    @Test
    fun incompatibleMessagesAreRejected() {
        assertIncompatible(replacing(fixtureText("snapshot-control"), """"v":1""", """"v":2"""))
        assertIncompatible(
            replacing(fixtureText("ack-accepted"), ""","message":"Pause requested."""", ""),
        )
        assertIncompatible(
            replacing(fixtureText("ack-accepted"), """"accepted":true,""", ""),
        )
        assertIncompatible(
            replacing(fixtureText("snapshot-control"), """"type":"snapshot"""", """"type":"telemetry""""),
        )
        assertIncompatible(
            replacing(fixtureText("snapshot-control"), """"revision":2""", """"revision":"2""""),
        )
    }

    @Test
    fun clientMessagesMatchDesktopExpectations() {
        val helloObj = Json.parseToJsonElement(ClientMessage.hello("pairing-key").encode()).jsonObject
        assertEquals(1, helloObj["v"]?.jsonPrimitive?.int)
        assertEquals("hello", helloObj["type"]?.jsonPrimitive?.content)
        assertEquals("pairing-key", helloObj["token"]?.jsonPrimitive?.content)
        assertFalse("id" in helloObj)
        assertFalse("action" in helloObj)
        assertFalse("revision" in helloObj)

        val id = UUID.randomUUID()
        val commandObj = Json.parseToJsonElement(
            ClientMessage.command(id = id, action = WorkflowCommand.HALT, revision = 7).encode(),
        ).jsonObject
        assertEquals(1, commandObj["v"]?.jsonPrimitive?.int)
        assertEquals("command", commandObj["type"]?.jsonPrimitive?.content)
        assertEquals(id.toString(), commandObj["id"]?.jsonPrimitive?.content)
        assertEquals("halt", commandObj["action"]?.jsonPrimitive?.content)
        assertEquals(7, commandObj["revision"]?.jsonPrimitive?.int)
        assertFalse("token" in commandObj)
    }
}

class StationEndpointTests {

    @Test
    fun secureStationAddressesAreNormalized() {
        assertEquals(
            "wss://station.example.org/rapid/v1",
            stationEndpoint("wss://station.example.org").toASCIIString(),
        )
        val trimmed = stationEndpoint("  WSS://station.example.org:8443/rapid/v1\n")
        assertEquals("station.example.org", trimmed.host)
        assertEquals(8443, trimmed.port)
        assertEquals("/rapid/v1", trimmed.path)
        assertEquals("/rapid/v1", stationEndpoint("wss://station.example.org/").path)
    }

    @Test
    fun unsafeOrAmbiguousAddressesAreRefused() {
        val invalidAddresses = listOf(
            "",
            "station.example.org",
            "ws://station.example.org/rapid/v1",
            "https://station.example.org/rapid/v1",
            "wss:///rapid/v1",
            "wss://user:secret@station.example.org/rapid/v1",
            "wss://station.example.org/rapid/v1?key=1",
            "wss://station.example.org/rapid/v1#frag",
            "wss://station.example.org/other",
            "wss://station.example.org:0/rapid/v1",
        )
        for (address in invalidAddresses) {
            try {
                stationEndpoint(address)
                fail("Accepted invalid address: $address")
            } catch (_: SessionError.InvalidEndpoint) {
                // Expected
            }
        }
    }
}

class PairingLinkTests {

    private fun desktopLink(): String = fixtureText("pairing-link", extension = "txt")

    @Test
    fun desktopQrCodeFillsAddressAndKey() {
        val link = PairingLink.parseScanned(desktopLink())
        assertEquals("wss://rapid-station.example.org:8443/rapid/v1", link.endpoint.toASCIIString())
        assertEquals(32, link.key.length)
        assertTrue(link.key.all { ch -> ch.isLetterOrDigit() || ch == '-' || ch == '_' })
        val opened = PairingLink.parse(URI(desktopLink().trim()))
        assertEquals(opened, link)
    }

    @Test
    fun otherCodesAndUnsafeLinksAreRefused() {
        val good = desktopLink().trim()
        val station = "wss%3A%2F%2Fstation.example.org%2Frapid%2Fv1"
        val invalidLinks = listOf(
            "",
            "https://example.org",
            "hello world",
            good.replace("rapid-companion://", "rapid://"),
            good.replace("://pair?", "://connect?"),
            good.replace("v=1", "v=2"),
            "rapid-companion://pair?v=1&url=$station",
            "rapid-companion://pair?v=1&url=$station&key=",
            "rapid-companion://pair?v=1&url=$station&key=a&key=b",
            "rapid-companion://pair?v=1&url=ws%3A%2F%2Fstation.example.org&key=abc",
            "rapid-companion://pair?v=1&url=wss%3A%2F%2Fuser%40station.example.org&key=abc",
            "rapid-companion://pair?v=1&url=$station&key=has%20space",
            "rapid-companion://pair?v=1&url=$station&key=abc#fragment",
            "rapid-companion://pair?v=1&url=$station&key=${"k".repeat(257)}",
        )
        for (text in invalidLinks) {
            try {
                PairingLink.parseScanned(text)
                fail("Accepted invalid pairing link: $text")
            } catch (_: SessionError.InvalidPairingCode) {
                // Expected
            }
        }
    }

    @Test
    fun newerDesktopsMayAddLinkParameters() {
        val link = PairingLink.parseScanned(
            "rapid-companion://pair?v=1&url=wss%3A%2F%2Fstation.example.org&key=abc&label=IRM",
        )
        assertEquals("wss://station.example.org/rapid/v1", link.endpoint.toASCIIString())
        assertEquals("abc", link.key)
    }
}

@OptIn(ExperimentalCoroutinesApi::class)
class DemoSessionTests {

    @Test
    fun demoCommandsFollowRevisionRules() = runTest {
        val dispatcher = UnconfinedTestDispatcher(testScheduler)
        val session = CompanionSession(scope = backgroundScope, mainDispatcher = dispatcher)
        session.startDemo()
        assertEquals(CompanionSession.Link.DEMO, session.link)
        val start = requireNotNull(session.snapshot)
        assertEquals("measuring", start.phase)
        assertEquals(
            listOf(WorkflowCommand.PAUSE, WorkflowCommand.HALT, WorkflowCommand.START_BASELINE),
            start.allowedCommands,
        )

        session.request(WorkflowCommand.PAUSE, atRevision = start.revision)
        val paused = requireNotNull(session.snapshot)
        assertEquals("paused", paused.phase)
        assertEquals(start.revision + 1, paused.revision)
        assertEquals(
            listOf(WorkflowCommand.RESUME, WorkflowCommand.HALT, WorkflowCommand.START_BASELINE),
            paused.allowedCommands,
        )

        session.request(WorkflowCommand.HALT, atRevision = start.revision)
        assertEquals("A stale revision must not act", "paused", session.snapshot?.phase)
        assertEquals(true, session.notice?.isError)

        session.request(WorkflowCommand.HALT, atRevision = paused.revision)
        assertEquals("halted", session.snapshot?.phase)
        assertEquals(listOf(WorkflowCommand.START_BASELINE), session.snapshot?.allowedCommands)
    }

    @Test
    fun demoClockOnlyAdvancesWhileMeasuring() = runTest {
        val dispatcher = UnconfinedTestDispatcher(testScheduler)
        val session = CompanionSession(scope = backgroundScope, mainDispatcher = dispatcher)
        session.startDemo()
        val before = requireNotNull(session.snapshot?.elapsed)
        session.tickDemo()
        assertNotEquals(before, session.snapshot?.elapsed)

        session.request(WorkflowCommand.PAUSE, atRevision = requireNotNull(session.snapshot?.revision))
        val pausedElapsed = session.snapshot?.elapsed
        session.tickDemo()
        assertEquals(pausedElapsed, session.snapshot?.elapsed)
    }

    @Test
    fun demoBaselineLoggingAdvancesRevisionAndCountsSamples() = runTest {
        val dispatcher = UnconfinedTestDispatcher(testScheduler)
        val session = CompanionSession(scope = backgroundScope, mainDispatcher = dispatcher)
        session.startDemo()
        val initial = requireNotNull(session.snapshot)
        assertEquals("idle", initial.instrument?.baseline?.state)

        session.request(WorkflowCommand.START_BASELINE, atRevision = initial.revision)
        val recording = requireNotNull(session.snapshot)
        assertEquals(initial.revision + 1, recording.revision)
        assertEquals("recording", recording.instrument?.baseline?.state)
        assertTrue(WorkflowCommand.STOP_BASELINE in recording.allowedCommands)

        session.tickDemo()
        assertEquals(1, session.snapshot?.instrument?.baseline?.samples)
        assertEquals(recording.revision, session.snapshot?.revision)
    }
}
