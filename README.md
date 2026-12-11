<p><img src="docs/assets/app-icon.png" width="86" height="86" alt="RAPID Mobile app icon showing the full paleomagnetism instrument"></p>

# RAPID Mobile

RAPID Mobile brings the live [RAPID desktop](https://github.com/duserzym/RAPID) paleomagnetism workflow to iPhone, iPad, and Android phones and tablets. See the active tray cup, instrument cutaway, SQUID readings in volts and emu, and AF sweep progress and review points. With desktop authorization, request **Pause**, **Resume**, or **Halt**, or start and stop the baseline CSV on the station. Set up and apply AF calibrations at the desktop.

[Project website](https://duserzym.github.io/rapidmobile/) · [Setup guide](https://duserzym.github.io/rapidmobile/guide/) · [WebSocket protocol](PROTOCOL.md)

## App screens

<table>
  <tr>
    <th>iPhone</th>
    <th>iPad</th>
  </tr>
  <tr>
    <td valign="top"><a href="docs/assets/iphone.webp"><img src="docs/assets/iphone.webp" width="255" alt="RAPID Mobile on iPhone showing a simulated measurement and workflow controls"></a></td>
    <td valign="top"><a href="docs/assets/ipad.webp"><img src="docs/assets/ipad.webp" width="420" alt="RAPID Mobile on iPad with instrument status and workflow controls side by side"></a></td>
  </tr>
</table>

Both screens were captured in the iOS simulator using the app’s **Demo Mode**.

## Try the app

1. Open `RAPIDCompanion.xcodeproj` in Xcode and run the **RAPIDCompanion** scheme on an iPhone or iPad with iOS or iPadOS 17 or later. Select a development team under **Signing & Capabilities** for physical devices.
2. Select **Demo Mode** to explore the dashboard and try workflow controls with simulated data.
3. To connect to RAPID, use the [desktop companion bridge](https://github.com/duserzym/RAPID). Forward the desktop’s loopback bridge at `127.0.0.1:8765` through the station’s private TLS proxy.
4. On the desktop, open **File → Mobile Companion → Start sharing / Pair device** and enter the proxy’s address once. Scan the QR code with the device camera or **Scan Pairing Code** in the app, then tap **Connect**. You can also type `wss://<station-host>/rapid/v1` and the pairing key. Follow the [setup and verification guide](https://duserzym.github.io/rapidmobile/guide/) for the full procedure.

The desktop owns workflow state and safety checks. Sharing starts read-only. Enabling **Allow remote workflow control** makes the currently valid commands available to paired devices.

## Android

The native Android app lives in [`android/`](android/) (Kotlin, Jetpack Compose, Material 3, Android 8.0 / API 26 or later, package `edu.umn.irm.rapidcompanion`).

### Build and test

With JDK 17 and the Android SDK installed:

```bash
cd android
./gradlew testDebugUnitTest assembleDebug lint
```

If `android/gradle/wrapper/gradle-wrapper.jar` has not been generated yet in your checkout, run `gradle wrapper --gradle-version 8.11.1` inside `android/` once (the [Android build workflow](.github/workflows/android-build.yml) does this automatically in CI).

### Install the debug APK

- **From a local build:** connect an Android device with USB debugging enabled and run:
  ```bash
  adb install -r android/app/build/outputs/apk/debug/app-debug.apk
  ```
- **From GitHub Actions:** download the `rapid-companion-debug-apk` artifact from the [Android build workflow](.github/workflows/android-build.yml), transfer `app-debug.apk` to your Android device (or install with `adb install`), and allow installing from that source if prompted.

### Pair with a station

1. Open **RAPID** on Android and tap **Demo Mode** to explore the dashboard without a station, or tap **Connect Station** (or the top-right connection icon).
2. On the desktop, open **File → Mobile Companion → Start sharing / Pair device**.
3. Scan the QR code with **Scan Pairing Code** inside the app or with your Android camera (which opens the `rapid-companion://` deep link and pre-fills the form), or type `wss://<station-host>/rapid/v1` and the pairing key manually.
4. Review the station address and tap **Connect**. Like the iOS app, the pairing key is kept only in memory and cleared once connected.

## Visual theme

Both the iOS and Android apps share the RAPID desktop's UMN Maroon (`#7A0219`) and Gold (`#FDB515`) frosted-glass visual language from `RapidPy/rapid_main/rapid_main/glass_theme.py`, defined with matching tokens in `RAPIDCompanion/RapidTheme.swift` and `android/app/src/main/java/edu/umn/irm/rapidcompanion/ui/theme/RapidTheme.kt`. Light appearance (warm off-white canvas `#F6EFED`, translucent white glass cards with a maroon hairline outline, and maroon primary actions) is the default to match the desktop; both platforms also follow system Dark Mode with a maroon-tinted near-black canvas (`#140B0E`) and gold accent for dim-lab use. Android turns Material dynamic colour off so the brand theme always applies, and status chips on both platforms display the desktop's text prefixes (`READY`, `ACTIVE`, `WARNING`, `ERROR`, `UNAVAILABLE`, `SIMULATED`) so state never depends on colour alone.

## Documentation and builds

The public website is published from [`docs/`](docs/) by the [GitHub Pages workflow](.github/workflows/pages.yml). The [iPhone and iPad build](.github/workflows/ios-build.yml) verifies the universal target. Run it with the screenshots option to capture the current Demo Mode dashboard for both device sizes.

Both the iOS workflow (`swift test`) and the [Android build](.github/workflows/android-build.yml) (`./gradlew testDebugUnitTest`) decode the same messages recorded from the real desktop bridge (`Tests/RapidCompanionCoreTests/Fixtures`) and exercise the session's revision rules. Re-record the fixtures after a desktop protocol change with `tools/export_companion_fixtures.py <fixtures-dir>` in the RAPID repository.
