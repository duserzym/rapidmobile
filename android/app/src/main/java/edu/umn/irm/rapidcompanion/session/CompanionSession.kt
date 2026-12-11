package edu.umn.irm.rapidcompanion.session

import edu.umn.irm.rapidcompanion.protocol.ClientMessage
import edu.umn.irm.rapidcompanion.protocol.InstrumentTelemetry
import edu.umn.irm.rapidcompanion.protocol.SessionError
import edu.umn.irm.rapidcompanion.protocol.SourceCup
import edu.umn.irm.rapidcompanion.protocol.StationMessage
import edu.umn.irm.rapidcompanion.protocol.StationSnapshot
import edu.umn.irm.rapidcompanion.protocol.WorkflowCommand
import edu.umn.irm.rapidcompanion.protocol.stationEndpoint
import java.net.URI
import java.nio.charset.StandardCharsets
import java.util.Locale
import java.util.UUID
import java.util.concurrent.TimeUnit
import kotlinx.coroutines.CoroutineDispatcher
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.Job
import kotlinx.coroutines.channels.Channel
import kotlinx.coroutines.currentCoroutineContext
import kotlinx.coroutines.delay
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.asStateFlow
import kotlinx.coroutines.flow.update
import kotlinx.coroutines.isActive
import kotlinx.coroutines.launch
import okhttp3.OkHttpClient
import okhttp3.Request
import okhttp3.Response
import okhttp3.WebSocket
import okhttp3.WebSocketListener
import okio.ByteString

/**
 * Manages the live TLS WebSocket session (or simulated Demo Mode) to a RAPID desktop station.
 *
 * Credentials (pairing token) are held strictly in memory and cleared on disconnect or fatal
 * connection error, matching the iOS `CompanionSession` behavior.
 */
class CompanionSession(
    private val scope: CoroutineScope,
    private val mainDispatcher: CoroutineDispatcher = Dispatchers.Main.immediate,
    private val client: OkHttpClient = defaultOkHttpClient(),
    private val monotonicClockMs: () -> Long = { System.nanoTime() / 1_000_000L },
    private val wallClockMs: () -> Long = { System.currentTimeMillis() },
) {
    enum class Link(val title: String) {
        OFFLINE("Offline"),
        CONNECTING("Connecting"),
        LIVE("Live"),
        DEMO("Demo"),
    }

    data class Notice(
        val text: String,
        val isError: Boolean,
        val baseline: Boolean = false,
    )

    data class State(
        val link: Link = Link.OFFLINE,
        val snapshot: StationSnapshot? = null,
        val receivedAtMillis: Long? = null,
        val notice: Notice? = null,
        val issue: String? = null,
        val commandPending: Boolean = false,
        val baselinePending: Boolean = false,
    )

    private data class PendingCommand(
        val id: UUID,
        val sentAtMs: Long,
        val action: WorkflowCommand,
    )

    private data class Credentials(
        val url: URI,
        val token: String,
    )

    private sealed interface SocketEvent {
        data object Opened : SocketEvent
        data class TextFrame(val text: String) : SocketEvent
        data object BinaryFrame : SocketEvent
        data class Closed(val code: Int, val reason: String) : SocketEvent
        data class Failed(val error: Throwable) : SocketEvent
    }

    private val _state = MutableStateFlow(State())
    val state: StateFlow<State> = _state.asStateFlow()

    val link: Link get() = _state.value.link
    val snapshot: StationSnapshot? get() = _state.value.snapshot
    val notice: Notice? get() = _state.value.notice
    val issue: String? get() = _state.value.issue

    private var pending: PendingCommand? = null
    private var demoSeconds = 0
    private var demoLogging = false
    private var demoBaselineSamples = 0
    private var credentials: Credentials? = null
    private var generation = UUID.randomUUID()
    private var connectionJob: Job? = null
    private var activeSocket: WebSocket? = null
    private var lastFrameMs = monotonicClockMs()

    fun connect(address: String, token: String) {
        val endpoint = try {
            stationEndpoint(address)
        } catch (error: SessionError) {
            _state.update { it.copy(issue = error.message) }
            return
        }
        val key = token.trim()
        if (key.isEmpty()) {
            _state.update {
                it.copy(issue = "Enter the pairing key currently shown on the RAPID desktop.")
            }
            return
        }
        disconnect()
        credentials = Credentials(endpoint, key)
        resumeForeground()
    }

    fun disconnect() {
        credentials = null
        suspendConnection()
        _state.update { it.copy(notice = null, issue = null) }
    }

    fun suspendForBackground() {
        if (_state.value.link != Link.DEMO) {
            suspendConnection()
        }
    }

    fun resumeForeground() {
        val creds = credentials ?: return
        if (connectionJob != null) return
        val sessionId = generation
        _state.update { it.copy(link = Link.CONNECTING, issue = null) }
        connectionJob = scope.launch(mainDispatcher) {
            runConnection(creds.url, creds.token, sessionId)
        }
    }

    private fun suspendConnection() {
        generation = UUID.randomUUID()
        connectionJob?.cancel()
        connectionJob = null
        activeSocket?.close(CLOSE_GOING_AWAY, null)
        activeSocket = null
        clearLiveState()
        _state.update { it.copy(link = Link.OFFLINE) }
    }

    private fun clearLiveState() {
        val oldPending = pending
        pending = null
        _state.update { current ->
            val updatedNotice = if (oldPending != null) {
                Notice(
                    text = "Command outcome is unknown. Review the station state before retrying.",
                    isError = true,
                    baseline = oldPending.action.isBaseline,
                )
            } else {
                current.notice
            }
            current.copy(
                snapshot = null,
                receivedAtMillis = null,
                notice = updatedNotice,
                commandPending = false,
                baselinePending = false,
            )
        }
    }

    private suspend fun runConnection(url: URI, token: String, sessionId: UUID) {
        var hasConnected = false
        var failures = 0
        try {
            while (currentCoroutineContext().isActive && generation == sessionId) {
                val events = Channel<SocketEvent>(Channel.UNLIMITED)
                val request = Request.Builder().url(url.toASCIIString()).build()
                val socket = client.newWebSocket(
                    request,
                    object : WebSocketListener() {
                        override fun onOpen(webSocket: WebSocket, response: Response) {
                            events.trySend(SocketEvent.Opened)
                        }

                        override fun onMessage(webSocket: WebSocket, text: String) {
                            events.trySend(SocketEvent.TextFrame(text))
                        }

                        override fun onMessage(webSocket: WebSocket, bytes: ByteString) {
                            events.trySend(SocketEvent.BinaryFrame)
                        }

                        override fun onClosing(webSocket: WebSocket, code: Int, reason: String) {
                            webSocket.close(code, reason)
                            events.trySend(SocketEvent.Closed(code, reason))
                            events.close()
                        }

                        override fun onClosed(webSocket: WebSocket, code: Int, reason: String) {
                            events.trySend(SocketEvent.Closed(code, reason))
                            events.close()
                        }

                        override fun onFailure(
                            webSocket: WebSocket,
                            t: Throwable,
                            response: Response?,
                        ) {
                            events.trySend(SocketEvent.Failed(t))
                            events.close()
                        }
                    },
                )
                activeSocket = socket
                lastFrameMs = monotonicClockMs()

                val watchdog = scope.launch(mainDispatcher) {
                    while (isActive) {
                        delay(WATCHDOG_INTERVAL_MS)
                        if (activeSocket !== socket) return@launch
                        val now = monotonicClockMs()
                        if (now - lastFrameMs > FRAME_TIMEOUT_MS) {
                            clearLiveState()
                            _state.update { it.copy(link = Link.CONNECTING) }
                            socket.cancel()
                            return@launch
                        }
                        val currentPending = pending
                        if (currentPending != null && now - currentPending.sentAtMs > FRAME_TIMEOUT_MS) {
                            pending = null
                            _state.update {
                                it.copy(
                                    notice = Notice(
                                        text = "The station did not acknowledge this request. Review its current state.",
                                        isError = true,
                                        baseline = currentPending.action.isBaseline,
                                    ),
                                    commandPending = false,
                                    baselinePending = false,
                                )
                            }
                        }
                    }
                }

                var incompatible = false
                try {
                    val first = events.receiveCatching().getOrNull()
                    if (first is SocketEvent.Opened && generation == sessionId) {
                        val hello = ClientMessage.hello(token).encode()
                        if (socket.send(hello)) {
                            for (event in events) {
                                if (generation != sessionId) break
                                when (event) {
                                    is SocketEvent.TextFrame -> {
                                        if (event.text.toByteArray(StandardCharsets.UTF_8).size > MAX_MESSAGE_BYTES) {
                                            incompatible = true
                                            break
                                        }
                                        val message = try {
                                            StationMessage.decode(event.text)
                                        } catch (_: SessionError.Incompatible) {
                                            incompatible = true
                                            break
                                        }
                                        if (_state.value.snapshot == null && message.type != StationMessage.Kind.SNAPSHOT) {
                                            incompatible = true
                                            break
                                        }
                                        lastFrameMs = monotonicClockMs()
                                        accept(message)
                                        hasConnected = true
                                        failures = 0
                                    }

                                    SocketEvent.BinaryFrame -> {
                                        incompatible = true
                                        break
                                    }

                                    is SocketEvent.Closed,
                                    is SocketEvent.Failed,
                                    -> break

                                    SocketEvent.Opened -> Unit
                                }
                            }
                        }
                    }
                } finally {
                    watchdog.cancel()
                    socket.close(CLOSE_GOING_AWAY, null)
                    events.close()
                }

                if (generation != sessionId || !currentCoroutineContext().isActive) return
                activeSocket = null
                clearLiveState()

                if (incompatible || !hasConnected || failures >= MAX_RECONNECT_FAILURES) {
                    credentials = null
                    _state.update {
                        it.copy(
                            link = Link.OFFLINE,
                            issue = if (incompatible) {
                                SessionError.Incompatible.message
                            } else {
                                "Could not reach the station. Check the network, secure address, and current pairing key."
                            },
                        )
                    }
                    return
                }

                _state.update { it.copy(link = Link.CONNECTING) }
                val backoffMs = (1L shl failures) * 1_000L
                delay(backoffMs)
                failures += 1
            }
        } finally {
            if (generation == sessionId) {
                connectionJob = null
            }
        }
    }

    private fun accept(message: StationMessage) {
        val currentSnapshot = _state.value.snapshot
        val applySnapshot = currentSnapshot == null || message.snapshot.revision >= currentSnapshot.revision

        var resolvedNotice: Notice? = _state.value.notice
        val currentPending = pending
        if (message.type == StationMessage.Kind.ACK &&
            currentPending != null &&
            message.id == currentPending.id &&
            message.message != null &&
            message.accepted != null
        ) {
            pending = null
            resolvedNotice = Notice(
                text = message.message,
                isError = !message.accepted,
                baseline = currentPending.action.isBaseline,
            )
        }

        _state.update { current ->
            current.copy(
                snapshot = if (applySnapshot) message.snapshot else current.snapshot,
                receivedAtMillis = if (applySnapshot) wallClockMs() else current.receivedAtMillis,
                link = if (applySnapshot) Link.LIVE else current.link,
                issue = if (applySnapshot) null else current.issue,
                notice = resolvedNotice,
                commandPending = pending != null,
                baselinePending = pending?.action?.isBaseline == true,
            )
        }
    }

    fun request(action: WorkflowCommand, atRevision: Int) {
        val current = _state.value
        val currentSnapshot = current.snapshot
        if (currentSnapshot == null ||
            currentSnapshot.revision != atRevision ||
            action !in currentSnapshot.allowedCommands ||
            pending != null
        ) {
            _state.update {
                it.copy(
                    notice = Notice(
                        text = "Workflow changed. Review the current status before issuing a command.",
                        isError = true,
                        baseline = action.isBaseline,
                    ),
                )
            }
            return
        }

        if (current.link == Link.DEMO) {
            if (action.isBaseline) {
                demoLogging = action == WorkflowCommand.START_BASELINE
                if (demoLogging) demoBaselineSamples = 0
                updateDemo(phase = currentSnapshot.phase, revision = atRevision + 1)
                _state.update {
                    it.copy(
                        notice = Notice(
                            text = if (demoLogging) {
                                "Demo baseline logging started."
                            } else {
                                "Demo baseline logging stopped."
                            },
                            isError = false,
                            baseline = true,
                        ),
                    )
                }
                return
            }
            val nextPhase = when (action) {
                WorkflowCommand.PAUSE -> "paused"
                WorkflowCommand.RESUME -> "measuring"
                WorkflowCommand.HALT -> "halted"
                else -> currentSnapshot.phase
            }
            updateDemo(phase = nextPhase, revision = atRevision + 1)
            _state.update {
                it.copy(notice = Notice(text = "Demo workflow $nextPhase.", isError = false))
            }
            return
        }

        val socket = activeSocket
        if (current.link != Link.LIVE || socket == null) return

        val commandId = UUID.randomUUID()
        pending = PendingCommand(id = commandId, sentAtMs = monotonicClockMs(), action = action)
        _state.update {
            it.copy(
                notice = null,
                commandPending = true,
                baselinePending = action.isBaseline,
            )
        }

        val payload = ClientMessage.command(
            id = commandId,
            action = action,
            revision = atRevision,
        ).encode()

        if (!socket.send(payload)) {
            if (activeSocket === socket && pending?.id == commandId) {
                clearLiveState()
                _state.update { it.copy(link = Link.CONNECTING) }
                socket.cancel()
            }
        }
    }

    fun startDemo() {
        disconnect()
        demoSeconds = 83
        demoLogging = false
        demoBaselineSamples = 0
        _state.update { it.copy(link = Link.DEMO) }
        updateDemo(phase = "measuring", revision = 1)
    }

    fun tickDemo() {
        val current = _state.value
        val currentSnapshot = current.snapshot ?: return
        if (current.link != Link.DEMO) return
        if (currentSnapshot.phase == "measuring") demoSeconds += 1
        if (demoLogging) demoBaselineSamples += 1
        updateDemo(phase = currentSnapshot.phase, revision = currentSnapshot.revision)
    }

    private fun updateDemo(phase: String, revision: Int) {
        val workflowActions = when (phase) {
            "paused" -> listOf(WorkflowCommand.RESUME, WorkflowCommand.HALT)
            "halted" -> emptyList()
            else -> listOf(WorkflowCommand.PAUSE, WorkflowCommand.HALT)
        }
        val baselineAction = if (demoLogging) {
            WorkflowCommand.STOP_BASELINE
        } else {
            WorkflowCommand.START_BASELINE
        }
        val elapsed = String.format(
            Locale.US,
            "%02d:%02d:%02d",
            demoSeconds / 3600,
            (demoSeconds / 60) % 60,
            demoSeconds % 60,
        )
        val demoSnapshot = StationSnapshot(
            revision = revision,
            station = "Demo Station",
            mode = "simulation",
            phase = phase,
            sample = "DEMO-01A",
            step = "Step 3 of 8",
            treatment = "AF 20 mT",
            elapsed = elapsed,
            controlEnabled = true,
            allowedCommands = workflowActions + baselineAction,
            diagnostics = listOf("SQUID", "Vacuum", "AF Demag", "DC Motors").map { name ->
                StationSnapshot.Instrument(name = name, state = "simulated")
            },
            sourceCup = if (phase == "halted") null else SourceCup(number = 12, specimen = "DEMO-01A"),
            instrument = InstrumentTelemetry(
                motion = InstrumentTelemetry.Motion(
                    liftFraction = if (phase == "halted") 0.12 else 0.88,
                    turnDegrees = ((demoSeconds % 4) * 90).toDouble(),
                    trayMode = "xy",
                    trayXy = null,
                    clearanceSlot = 46,
                ),
                squid = InstrumentTelemetry.Squid(
                    timestamp = "",
                    source = "Measurement",
                    simulated = true,
                    volts = listOf(0.00387, -0.00175, 0.000194),
                    momentEmu = listOf(1.23e-6, -7.51e-7, 3.4e-7),
                    stale = false,
                ),
                baseline = InstrumentTelemetry.Baseline(
                    state = if (demoLogging) "recording" else "idle",
                    samples = demoBaselineSamples,
                ),
                afCalibration = null,
            ),
        )
        _state.update {
            it.copy(
                snapshot = demoSnapshot,
                receivedAtMillis = wallClockMs(),
            )
        }
    }

    companion object {
        private const val MAX_MESSAGE_BYTES = 32_768
        private const val WATCHDOG_INTERVAL_MS = 1_000L
        private const val FRAME_TIMEOUT_MS = 6_000L
        private const val MAX_RECONNECT_FAILURES = 3
        private const val CLOSE_GOING_AWAY = 1001

        fun defaultOkHttpClient(): OkHttpClient =
            OkHttpClient.Builder()
                .followRedirects(false)
                .followSslRedirects(false)
                .cache(null)
                .connectTimeout(10, TimeUnit.SECONDS)
                .writeTimeout(10, TimeUnit.SECONDS)
                .readTimeout(0, TimeUnit.MILLISECONDS)
                .build()
    }
}
