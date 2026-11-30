<p><img src="docs/assets/app-icon.png" width="86" height="86" alt="RAPID Mobile app icon showing the full paleomagnetism instrument"></p>

# RAPID Mobile

RAPID Mobile brings the live [RAPID desktop](https://github.com/duserzym/RAPID) paleomagnetism workflow to iPhone and iPad. See the active tray cup, instrument cutaway, SQUID readings in volts and emu, and AF sweep progress and review points. With desktop authorization, request **Pause**, **Resume**, or **Halt**, or start and stop the baseline CSV on the station. Set up and apply AF calibrations at the desktop.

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

## Documentation and builds

The public website is published from [`docs/`](docs/) by the [GitHub Pages workflow](.github/workflows/pages.yml). The [iPhone and iPad build](.github/workflows/ios-build.yml) verifies the universal target. Run it with the screenshots option to capture the current Demo Mode dashboard for both device sizes.

The same workflow also runs `swift test`, which decodes messages recorded from the real desktop bridge (`Tests/RapidCompanionCoreTests/Fixtures`) and exercises the session's revision rules. Re-record the fixtures after a desktop protocol change with `tools/export_companion_fixtures.py <fixtures-dir>` in the RAPID repository.
