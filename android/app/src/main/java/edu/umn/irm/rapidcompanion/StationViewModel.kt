package edu.umn.irm.rapidcompanion

import android.app.Application
import android.content.Context
import androidx.lifecycle.AndroidViewModel
import androidx.lifecycle.viewModelScope
import edu.umn.irm.rapidcompanion.protocol.PairingLink
import edu.umn.irm.rapidcompanion.protocol.SessionError
import edu.umn.irm.rapidcompanion.protocol.WorkflowCommand
import edu.umn.irm.rapidcompanion.session.CompanionSession
import kotlinx.coroutines.Job
import kotlinx.coroutines.delay
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.asStateFlow
import kotlinx.coroutines.flow.update
import kotlinx.coroutines.isActive
import kotlinx.coroutines.launch

data class CommandConfirmation(
    val action: WorkflowCommand,
    val revision: Int,
)

/**
 * UI state alongside [CompanionSession].
 *
 * Only [stationAddress] is persisted in SharedPreferences (matching iOS `@AppStorage`).
 * [pairingKey] is kept strictly in memory and cleared once a live connection succeeds.
 */
data class StationUiState(
    val stationAddress: String = "",
    val pairingKey: String = "",
    val pairingIssue: String? = null,
    val showingConnection: Boolean = false,
    val pendingConfirmation: CommandConfirmation? = null,
)

class StationViewModel(application: Application) : AndroidViewModel(application) {
    private val prefs = application.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)

    val session = CompanionSession(scope = viewModelScope)

    private val _uiState = MutableStateFlow(
        StationUiState(
            stationAddress = prefs.getString(KEY_STATION_ADDRESS, "").orEmpty(),
        ),
    )
    val uiState: StateFlow<StationUiState> = _uiState.asStateFlow()

    private var demoTickerJob: Job? = null
    private var inForeground = true

    init {
        viewModelScope.launch {
            var previousLink = CompanionSession.Link.OFFLINE
            session.state.collect { state ->
                if (state.link == CompanionSession.Link.LIVE && previousLink != CompanionSession.Link.LIVE) {
                    _uiState.update {
                        it.copy(
                            pairingKey = "",
                            pairingIssue = null,
                            showingConnection = false,
                        )
                    }
                }
                previousLink = state.link
                updateDemoTicker(state.link == CompanionSession.Link.DEMO && inForeground)
            }
        }
    }

    fun updateAddress(address: String) {
        _uiState.update { it.copy(stationAddress = address) }
        prefs.edit().putString(KEY_STATION_ADDRESS, address).apply()
    }

    fun updatePairingKey(key: String) {
        _uiState.update { it.copy(pairingKey = key) }
    }

    fun openConnectionSheet() {
        _uiState.update { it.copy(showingConnection = true) }
    }

    fun dismissConnectionSheet() {
        _uiState.update { it.copy(showingConnection = false) }
    }

    fun connect() {
        val current = _uiState.value
        _uiState.update { it.copy(pairingIssue = null) }
        session.connect(address = current.stationAddress, token = current.pairingKey)
    }

    fun disconnect() {
        _uiState.update { it.copy(pairingKey = "", pairingIssue = null) }
        session.disconnect()
    }

    fun startDemo() {
        _uiState.update { it.copy(pairingIssue = null, showingConnection = false) }
        session.startDemo()
    }

    fun applyPairingLink(link: PairingLink) {
        val address = link.endpoint.toASCIIString()
        prefs.edit().putString(KEY_STATION_ADDRESS, address).apply()
        _uiState.update {
            it.copy(
                stationAddress = address,
                pairingKey = link.key,
                pairingIssue = null,
                showingConnection = true,
            )
        }
    }

    /**
     * Handles an incoming `rapid-companion://` deep link from the system camera or another app.
     * Per protocol v1, this only populates the connection form; the operator still taps Connect.
     */
    fun handlePairingUri(rawUri: String) {
        try {
            val link = PairingLink.parseScanned(rawUri)
            applyPairingLink(link)
        } catch (error: SessionError) {
            _uiState.update {
                it.copy(
                    pairingIssue = error.message,
                    showingConnection = true,
                )
            }
        }
    }

    fun promptCommand(action: WorkflowCommand, revision: Int) {
        _uiState.update {
            it.copy(pendingConfirmation = CommandConfirmation(action = action, revision = revision))
        }
    }

    fun dismissConfirmation() {
        _uiState.update { it.copy(pendingConfirmation = null) }
    }

    fun confirmCommand() {
        val pending = _uiState.value.pendingConfirmation ?: return
        _uiState.update { it.copy(pendingConfirmation = null) }
        session.request(action = pending.action, atRevision = pending.revision)
    }

    fun requestBaseline(action: WorkflowCommand, revision: Int) {
        session.request(action = action, atRevision = revision)
    }

    fun onForeground() {
        inForeground = true
        session.resumeForeground()
        updateDemoTicker(session.link == CompanionSession.Link.DEMO)
    }

    fun onBackground() {
        inForeground = false
        session.suspendForBackground()
        updateDemoTicker(false)
    }

    private fun updateDemoTicker(shouldRun: Boolean) {
        if (shouldRun && demoTickerJob == null) {
            demoTickerJob = viewModelScope.launch {
                while (isActive) {
                    delay(1_000L)
                    session.tickDemo()
                }
            }
        } else if (!shouldRun) {
            demoTickerJob?.cancel()
            demoTickerJob = null
        }
    }

    override fun onCleared() {
        demoTickerJob?.cancel()
        session.disconnect()
        super.onCleared()
    }

    companion object {
        private const val PREFS_NAME = "rapid_companion_prefs"
        private const val KEY_STATION_ADDRESS = "stationAddress"
    }
}
