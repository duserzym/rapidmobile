package edu.umn.irm.rapidcompanion

import android.content.Intent
import android.graphics.Color
import android.os.Bundle
import androidx.activity.ComponentActivity
import androidx.activity.SystemBarStyle
import androidx.activity.compose.setContent
import androidx.activity.enableEdgeToEdge
import androidx.activity.viewModels
import androidx.compose.material3.windowsizeclass.ExperimentalMaterial3WindowSizeClassApi
import androidx.compose.material3.windowsizeclass.calculateWindowSizeClass
import androidx.compose.runtime.DisposableEffect
import androidx.compose.runtime.getValue
import androidx.lifecycle.Lifecycle
import androidx.lifecycle.LifecycleEventObserver
import androidx.lifecycle.compose.LocalLifecycleOwner
import androidx.lifecycle.compose.collectAsStateWithLifecycle
import edu.umn.irm.rapidcompanion.protocol.PairingLink
import edu.umn.irm.rapidcompanion.ui.StationDashboardScreen
import edu.umn.irm.rapidcompanion.ui.theme.RapidCompanionTheme

class MainActivity : ComponentActivity() {
    private val viewModel: StationViewModel by viewModels()

    @OptIn(ExperimentalMaterial3WindowSizeClassApi::class)
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        enableEdgeToEdge(
            statusBarStyle = SystemBarStyle.dark(Color.TRANSPARENT),
            navigationBarStyle = SystemBarStyle.dark(Color.TRANSPARENT),
        )

        if (savedInstanceState == null) {
            deliverPairingIntent(intent)
        }

        setContent {
            val windowSizeClass = calculateWindowSizeClass(this)
            val uiState by viewModel.uiState.collectAsStateWithLifecycle()
            val sessionState by viewModel.session.state.collectAsStateWithLifecycle()
            val lifecycleOwner = LocalLifecycleOwner.current

            DisposableEffect(lifecycleOwner) {
                val observer = LifecycleEventObserver { _, event ->
                    when (event) {
                        Lifecycle.Event.ON_START -> viewModel.onForeground()
                        Lifecycle.Event.ON_STOP -> viewModel.onBackground()
                        else -> Unit
                    }
                }
                lifecycleOwner.lifecycle.addObserver(observer)
                onDispose {
                    lifecycleOwner.lifecycle.removeObserver(observer)
                }
            }

            RapidCompanionTheme(darkTheme = true, dynamicColor = true) {
                StationDashboardScreen(
                    windowSizeClass = windowSizeClass,
                    uiState = uiState,
                    sessionState = sessionState,
                    onOpenConnection = viewModel::openConnectionSheet,
                    onDismissConnection = viewModel::dismissConnectionSheet,
                    onAddressChange = viewModel::updateAddress,
                    onPairingKeyChange = viewModel::updatePairingKey,
                    onPairingLinkScanned = viewModel::applyPairingLink,
                    onConnect = viewModel::connect,
                    onDisconnect = viewModel::disconnect,
                    onStartDemo = viewModel::startDemo,
                    onPromptCommand = viewModel::promptCommand,
                    onConfirmCommand = viewModel::confirmCommand,
                    onDismissConfirmation = viewModel::dismissConfirmation,
                    onRequestBaseline = viewModel::requestBaseline,
                )
            }
        }
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        deliverPairingIntent(intent)
    }

    private fun deliverPairingIntent(intent: Intent?) {
        if (intent?.action != Intent.ACTION_VIEW) return
        val data = intent.data ?: return
        if (data.scheme.equals(PairingLink.SCHEME, ignoreCase = true)) {
            viewModel.handlePairingUri(data.toString())
        }
    }
}
