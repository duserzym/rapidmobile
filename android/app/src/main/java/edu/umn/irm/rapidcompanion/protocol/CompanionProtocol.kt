package edu.umn.irm.rapidcompanion.protocol

import java.io.ByteArrayOutputStream
import java.net.URI
import java.net.URISyntaxException
import java.nio.charset.StandardCharsets
import java.util.UUID
import kotlinx.serialization.KSerializer
import kotlinx.serialization.SerialName
import kotlinx.serialization.Serializable
import kotlinx.serialization.SerializationException
import kotlinx.serialization.descriptors.PrimitiveKind
import kotlinx.serialization.descriptors.PrimitiveSerialDescriptor
import kotlinx.serialization.descriptors.SerialDescriptor
import kotlinx.serialization.encoding.Decoder
import kotlinx.serialization.encoding.Encoder
import kotlinx.serialization.json.Json
import kotlinx.serialization.json.JsonElement
import kotlinx.serialization.json.JsonNull

@Serializable
enum class WorkflowCommand(
    val rawValue: String,
    val title: String,
) {
    @SerialName("pause")
    PAUSE("pause", "Pause"),

    @SerialName("resume")
    RESUME("resume", "Resume"),

    @SerialName("halt")
    HALT("halt", "Halt"),

    @SerialName("start_baseline")
    START_BASELINE("start_baseline", "Log baseline"),

    @SerialName("stop_baseline")
    STOP_BASELINE("stop_baseline", "Stop logging"),
    ;

    val isBaseline: Boolean
        get() = this == START_BASELINE || this == STOP_BASELINE

    companion object {
        fun fromRawValue(value: String): WorkflowCommand? =
            entries.firstOrNull { it.rawValue == value }
    }
}

@Serializable
data class SourceCup(
    val number: Int,
    val specimen: String,
)

@Serializable
data class InstrumentTelemetry(
    val motion: Motion,
    val squid: Squid? = null,
    val baseline: Baseline,
    @SerialName("af_calibration")
    val afCalibration: AFCalibration? = null,
) {
    @Serializable
    data class Motion(
        @SerialName("lift_fraction")
        val liftFraction: Double? = null,
        @SerialName("turn_degrees")
        val turnDegrees: Double? = null,
        @SerialName("tray_mode")
        val trayMode: String,
        @SerialName("tray_xy")
        val trayXy: List<Double>? = null,
        @SerialName("clearance_slot")
        val clearanceSlot: Int,
    )

    @Serializable
    data class Squid(
        val timestamp: String,
        val source: String,
        val simulated: Boolean,
        val volts: List<Double>? = null,
        @SerialName("moment_emu")
        val momentEmu: List<Double>? = null,
        val stale: Boolean,
    )

    @Serializable
    data class Baseline(
        val state: String,
        val samples: Int,
    )

    @Serializable
    data class AFCalibration(
        val coil: String,
        val state: String,
        val simulated: Boolean,
        val point: Int,
        val total: Int,
        val points: List<List<Double>>,
    )
}

data class StationSnapshot(
    val revision: Int,
    val station: String,
    val mode: String,
    val phase: String,
    val sample: String,
    val step: String,
    val treatment: String,
    val elapsed: String,
    val controlEnabled: Boolean,
    val allowedCommands: List<WorkflowCommand>,
    val diagnostics: List<Instrument>,
    val sourceCup: SourceCup? = null,
    val instrument: InstrumentTelemetry? = null,
) {
    @Serializable
    data class Instrument(
        val name: String,
        val state: String,
    )
}

object UuidSerializer : KSerializer<UUID> {
    override val descriptor: SerialDescriptor =
        PrimitiveSerialDescriptor("edu.umn.irm.rapidcompanion.protocol.UUID", PrimitiveKind.STRING)

    override fun serialize(encoder: Encoder, value: UUID) {
        encoder.encodeString(value.toString())
    }

    override fun deserialize(decoder: Decoder): UUID =
        parseStrictUuid(decoder.decodeString()) ?: throw SerializationException("Invalid UUID")
}

@Serializable
data class ClientMessage(
    val v: Int,
    val type: String,
    val token: String? = null,
    @Serializable(with = UuidSerializer::class)
    val id: UUID? = null,
    val action: WorkflowCommand? = null,
    val revision: Int? = null,
) {
    fun encode(): String = protocolJson.encodeToString(serializer(), this)

    companion object {
        fun hello(token: String): ClientMessage =
            ClientMessage(v = 1, type = "hello", token = token)

        fun command(id: UUID, action: WorkflowCommand, revision: Int): ClientMessage =
            ClientMessage(v = 1, type = "command", id = id, action = action, revision = revision)
    }
}

data class StationMessage(
    val v: Int,
    val type: Kind,
    val snapshot: StationSnapshot,
    val id: UUID? = null,
    val accepted: Boolean? = null,
    val message: String? = null,
) {
    enum class Kind(val rawValue: String) {
        SNAPSHOT("snapshot"),
        ACK("ack"),
        ;

        companion object {
            fun fromRawValue(value: String): Kind? =
                entries.firstOrNull { it.rawValue == value }
        }
    }

    companion object {
        fun decode(data: ByteArray): StationMessage =
            decode(String(data, StandardCharsets.UTF_8))

        fun decode(text: String): StationMessage {
            // kotlinx.serialization accepts quoted numbers for Int fields; the desktop
            // bridge never sends them, and the iOS decoder rejects them.
            try {
                val root = protocolJson.parseToJsonElement(text) as? kotlinx.serialization.json.JsonObject
                    ?: throw SessionError.Incompatible
                val snapshot = root["snapshot"] as? kotlinx.serialization.json.JsonObject
                for (value in listOf(root["v"], snapshot?.get("revision"))) {
                    if (value is kotlinx.serialization.json.JsonPrimitive && value.isString) {
                        throw SessionError.Incompatible
                    }
                }
            } catch (_: SerializationException) {
                throw SessionError.Incompatible
            }
            val wire = try {
                protocolJson.decodeFromString(StationMessageWire.serializer(), text)
            } catch (_: SerializationException) {
                throw SessionError.Incompatible
            } catch (_: IllegalArgumentException) {
                throw SessionError.Incompatible
            }

            if (wire.v != 1) throw SessionError.Incompatible
            val kind = Kind.fromRawValue(wire.type) ?: throw SessionError.Incompatible
            val parsedId = if (wire.id != null) {
                parseStrictUuid(wire.id) ?: throw SessionError.Incompatible
            } else {
                null
            }
            if (kind == Kind.ACK && (parsedId == null || wire.accepted == null || wire.message == null)) {
                throw SessionError.Incompatible
            }

            return StationMessage(
                v = wire.v,
                type = kind,
                snapshot = wire.snapshot.toSnapshot(),
                id = parsedId,
                accepted = wire.accepted,
                message = wire.message,
            )
        }
    }
}

sealed class SessionError(override val message: String) : Exception(message) {
    data object InvalidEndpoint :
        SessionError("Enter a secure station URL such as wss://station.example.org/rapid/v1.")

    data object Incompatible :
        SessionError("This station returned an incompatible RAPID protocol message.")

    data object InvalidPairingCode :
        SessionError("This is not a current RAPID pairing code. Show the code from File \u2192 Mobile Companion on the desktop.")
}

/**
 * Validates and normalizes a station WebSocket address.
 * Only `wss://` endpoints with no userinfo, query, or fragment and path `""`, `"/"`, or `"/rapid/v1"`
 * are accepted, normalized to `wss://<host>[:<port>]/rapid/v1`.
 */
fun stationEndpoint(address: String): URI {
    val trimmed = address.trim()
    if (trimmed.isEmpty()) throw SessionError.InvalidEndpoint
    val uri = try {
        URI(trimmed)
    } catch (_: URISyntaxException) {
        throw SessionError.InvalidEndpoint
    }
    if (uri.isOpaque) throw SessionError.InvalidEndpoint
    if (uri.scheme?.lowercase() != "wss") throw SessionError.InvalidEndpoint
    val host = uri.host
    if (host.isNullOrEmpty()) throw SessionError.InvalidEndpoint
    if (uri.rawUserInfo != null) throw SessionError.InvalidEndpoint
    if (uri.rawQuery != null || uri.rawFragment != null) throw SessionError.InvalidEndpoint
    val rawAuthority = uri.rawAuthority ?: throw SessionError.InvalidEndpoint
    if (rawAuthority.endsWith(":")) throw SessionError.InvalidEndpoint
    val port = uri.port
    if (port != -1 && port !in 1..65_535) throw SessionError.InvalidEndpoint
    val rawPath = uri.rawPath ?: ""
    if (rawPath != "" && rawPath != "/" && rawPath != "/rapid/v1") {
        throw SessionError.InvalidEndpoint
    }
    return try {
        URI("wss", null, host, port, "/rapid/v1", null, null)
    } catch (_: URISyntaxException) {
        throw SessionError.InvalidEndpoint
    }
}

/**
 * The station address and pairing key carried by the desktop's QR code:
 * `rapid-companion://pair?v=1&url=<wss address>&key=<pairing key>`.
 * A link only fills in the connection form; the operator still confirms Connect.
 */
data class PairingLink(
    val endpoint: URI,
    val key: String,
) {
    companion object {
        const val SCHEME = "rapid-companion"

        fun parse(uri: URI): PairingLink {
            if (uri.isOpaque) throw SessionError.InvalidPairingCode
            if (uri.scheme?.lowercase() != SCHEME) throw SessionError.InvalidPairingCode
            if (uri.host?.lowercase() != "pair") throw SessionError.InvalidPairingCode
            if (uri.port != -1) throw SessionError.InvalidPairingCode
            val rawPath = uri.rawPath ?: ""
            if (rawPath.isNotEmpty() && rawPath != "/") throw SessionError.InvalidPairingCode
            if (uri.rawUserInfo != null || uri.rawFragment != null) {
                throw SessionError.InvalidPairingCode
            }
            val rawQuery = uri.rawQuery
            if (rawQuery.isNullOrEmpty()) throw SessionError.InvalidPairingCode

            val items = parseQueryItems(rawQuery) ?: throw SessionError.InvalidPairingCode
            fun single(name: String): String {
                val values = items.filter { it.first == name }
                if (values.size != 1) throw SessionError.InvalidPairingCode
                val value = values[0].second
                if (value.isNullOrEmpty()) throw SessionError.InvalidPairingCode
                return value
            }

            if (single("v") != "1") throw SessionError.InvalidPairingCode
            val key = single("key")
            if (key.length > 256 || !key.all { ch -> ch.code in 33..126 }) {
                throw SessionError.InvalidPairingCode
            }
            val endpoint = try {
                stationEndpoint(single("url"))
            } catch (_: SessionError) {
                throw SessionError.InvalidPairingCode
            }
            return PairingLink(endpoint = endpoint, key = key)
        }

        fun parseScanned(text: String): PairingLink {
            val trimmed = text.trim()
            if (trimmed.isEmpty()) throw SessionError.InvalidPairingCode
            val uri = try {
                URI(trimmed)
            } catch (_: URISyntaxException) {
                throw SessionError.InvalidPairingCode
            }
            return parse(uri)
        }
    }
}

@Serializable
private data class StationSnapshotWire(
    val revision: Int,
    val station: String,
    val mode: String,
    val phase: String,
    val sample: String,
    val step: String,
    val treatment: String,
    val elapsed: String,
    @SerialName("control_enabled")
    val controlEnabled: Boolean,
    @SerialName("allowed_commands")
    val allowedCommands: List<String>,
    val diagnostics: List<StationSnapshot.Instrument>,
    @SerialName("source_cup")
    val sourceCup: JsonElement? = null,
    val instrument: JsonElement? = null,
) {
    fun toSnapshot(): StationSnapshot {
        val decodedCup = sourceCup?.takeUnless { it is JsonNull }?.let { element ->
            runCatching { protocolJson.decodeFromJsonElement(SourceCup.serializer(), element) }
                .getOrNull()
        }
        val decodedInstrument = instrument?.takeUnless { it is JsonNull }?.let { element ->
            runCatching {
                protocolJson.decodeFromJsonElement(InstrumentTelemetry.serializer(), element)
            }.getOrNull()
        }
        return StationSnapshot(
            revision = revision,
            station = station,
            mode = mode,
            phase = phase,
            sample = sample,
            step = step,
            treatment = treatment,
            elapsed = elapsed,
            controlEnabled = controlEnabled,
            allowedCommands = allowedCommands.mapNotNull(WorkflowCommand::fromRawValue),
            diagnostics = diagnostics,
            sourceCup = decodedCup,
            instrument = decodedInstrument,
        )
    }
}

@Serializable
private data class StationMessageWire(
    val v: Int,
    val type: String,
    val snapshot: StationSnapshotWire,
    val id: String? = null,
    val accepted: Boolean? = null,
    val message: String? = null,
)

private val protocolJson = Json {
    ignoreUnknownKeys = true
    encodeDefaults = false
}

private val STRICT_UUID_REGEX =
    Regex("^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$")

private fun parseStrictUuid(value: String): UUID? {
    if (!STRICT_UUID_REGEX.matches(value)) return null
    return try {
        UUID.fromString(value)
    } catch (_: IllegalArgumentException) {
        null
    }
}

private fun parseQueryItems(rawQuery: String): List<Pair<String, String?>>? {
    val result = mutableListOf<Pair<String, String?>>()
    for (part in rawQuery.split('&')) {
        if (part.isEmpty()) continue
        val eq = part.indexOf('=')
        if (eq < 0) {
            val name = percentDecode(part) ?: return null
            result.add(name to null)
        } else {
            val name = percentDecode(part.substring(0, eq)) ?: return null
            val value = percentDecode(part.substring(eq + 1)) ?: return null
            result.add(name to value)
        }
    }
    return result
}

/**
 * Decodes RFC 3986 `%HH` UTF-8 escapes without translating `+` into spaces.
 */
private fun percentDecode(raw: String): String? {
    val out = ByteArrayOutputStream(raw.length)
    var i = 0
    while (i < raw.length) {
        val ch = raw[i]
        if (ch == '%') {
            if (i + 2 >= raw.length) return null
            val hi = raw[i + 1].digitToIntOrNull(16) ?: return null
            val lo = raw[i + 2].digitToIntOrNull(16) ?: return null
            out.write((hi shl 4) or lo)
            i += 3
        } else {
            out.write(ch.toString().toByteArray(StandardCharsets.UTF_8))
            i += 1
        }
    }
    return String(out.toByteArray(), StandardCharsets.UTF_8)
}
