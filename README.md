# RAPID Companion

A native iPhone and iPad companion for the [RAPID desktop paleomagnetism control system](https://github.com/duserzym/RAPID). Follow the desktop workflow live, see instrument health, and request pause, resume, or halt for an active run.

## Connect to RAPID

1. Open `RAPIDCompanion.xcodeproj` in Xcode and run the universal target on an iPhone, iPad, or simulator. For a physical device, select your development team under Signing & Capabilities. The deployment target is iOS and iPadOS 17.
2. In the desktop app built from the [companion bridge branch](https://github.com/duserzym/RAPID/tree/codex/mobile-companion), open **File → Mobile Companion → Start sharing / Show pairing key**. RAPID listens on `127.0.0.1:8765` and displays a new pairing key. The desktop operator can separately enable workflow control from the same menu.
3. On the RAPID computer, configure a private, TLS-enabled reverse proxy with WebSocket forwarding to `http://127.0.0.1:8765`. For example, on an already configured private Tailscale network, run `tailscale serve --bg 8765` in an elevated Windows terminal, then use the HTTPS host it reports. Restrict access to the people who operate the station. [Tailscale Serve documentation](https://tailscale.com/docs/reference/tailscale-cli/serve)
4. In the app, enter `wss://<station-host>/rapid/v1` and the desktop pairing key. Keep the app in the foreground for the live feed. Use **Demo Mode** to try the interface without a station.

Start with the desktop in **No-Comm** mode when commissioning a station. Check that desktop and mobile show the same sample, step, and workflow state. Exercise pause, resume, and halt on a simulated queue, then turn off sharing to verify that the devices lose access. Live hardware operation requires the lab’s approval and on-site validation of its operating procedures.

The station owns workflow state and safety checks. Remote access expires when the desktop operator stops sharing, switches sessions, changes operating mode, or closes RAPID. Halt uses the desktop workflow shutdown path. Use the station’s physical emergency controls for emergencies.

[Version 1 WebSocket contract](PROTOCOL.md)
