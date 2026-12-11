# RAPID Companion protocol v1

This protocol is consumed by two native mobile clients in this repository: the iOS/iPadOS app (`RAPIDCompanion/`) and the Android app (`android/`). Both test suites verify decoding against the shared desktop fixtures in `Tests/RapidCompanionCoreTests/Fixtures/`.

The app connects using a TLS WebSocket at `/rapid/v1`. A private TLS proxy forwards this path to the desktop bridge on loopback. Each text message is a UTF-8 JSON object with integer `v: 1` and a string `type`.

The client sends `{"v":1,"type":"hello","token":"…"}` as its first message. A valid pairing key grants access to current station telemetry and the set of commands enabled by the desktop operator. The desktop closes unauthorized or incompatible connections. The key is regenerated when sharing starts.

The desktop sends `{"v":1,"type":"snapshot","snapshot":{…}}` after authentication, after a command, and every 250 ms while a client is connected. Older desktops broadcast once per second. The snapshot fields are:

| Field | Type | Meaning |
| --- | --- | --- |
| `revision` | integer | Monotonic command revision for this sharing session |
| `station` | string | Configured lab name |
| `mode` | string | `simulation` or `hardware` |
| `phase` | string | Desktop workflow phase |
| `sample`, `step`, `treatment` | string | Desktop workflow context, empty when unavailable |
| `elapsed` | string | Desktop elapsed time in HH:MM:SS |
| `control_enabled` | boolean | Whether the desktop operator enabled workflow control |
| `allowed_commands` | string array | Commands currently valid for this workflow |
| `diagnostics` | object array | Objects with string `name` and `state` |
| `source_cup` | optional object | Original queued `number` and `specimen`. Null while no specimen cup is active |
| `instrument` | optional object | `motion`, `squid`, `baseline`, and `af_calibration` telemetry |

Clients ignore snapshot fields and `allowed_commands` entries they do not recognize, so the desktop can add optional information or new actions without a protocol version change. A different `v`, an unknown message `type`, or a missing or mistyped required field is incompatible.

Send `{"v":1,"type":"command","id":"<UUID>","action":"pause","revision":42}` to request an action at the displayed revision. Workflow actions are `pause`, `resume`, and `halt`. `start_baseline` and `stop_baseline` control the shared desktop CSV logger when the operator enables remote control. The desktop rechecks authorization, availability, and revision immediately before dispatch. Accepted commands advance the revision before dispatch, so retransmitting a request at the same revision cannot execute it again. Periodic telemetry and sample count updates preserve the command revision. A change to the source cup or available commands advances it.

The desktop replies to the requester with `{"v":1,"type":"ack","id":"<UUID>","accepted":true,"message":"Pause requested.","snapshot":{…}}`. Acceptance means the desktop accepted the workflow request. Physical completion and cleanup are reflected in subsequent snapshots. After a timeout or reconnect, wait for a fresh snapshot and review workflow state before issuing a new command.

## Instrument telemetry

- `motion` carries `lift_fraction` (0–1 from the top to bottom of the schematic), `turn_degrees`, `tray_mode` (`xy` or `chain`), `tray_xy` (two relative encoder coordinates in −1…1), and `clearance_slot`. Unobserved positions are null. Simulation may use a schematic phase animation while positions are unavailable.
- `squid` may be null while waiting for measurements. It carries `timestamp`, `source`, `simulated`, `stale`, and the XYZ arrays `volts` and `moment_emu`. Either array may be null. A reading becomes stale after three seconds. Moment is in instrument axes before holder and background correction.
- `baseline` carries `state` (`idle`, `recording`, `stopping`, `saved`, or `error`) and `samples`. The desktop writes and owns the CSV.
- `af_calibration` may be null when the desktop calibration dialog is closed. While open it reports `coil`, `state`, `simulated`, `point`, `total`, and `points`. Completed points are `[drive V, monitor peak V, field mT]` triples. Sweep setup, start, recovery, and curve acceptance use the desktop controls.

## Pairing link

The desktop’s pairing window shows a QR code for `rapid-companion://pair?v=1&url=<percent-encoded wss address>&key=<pairing key>`. The app registers the `rapid-companion` scheme, so the system camera can open it. `v`, `url` and `key` must each appear once. `url` follows the same rules as a typed address. `key` is 1–256 printable ASCII characters without spaces. Apps ignore other parameters. A link only fills in the connection form; the person holding the device still confirms **Connect**. The key in the code is a secret for the current sharing session and is retired when sharing stops.

## Workflow phases

Display the desktop’s reported phase throughout cleanup and publication. The appearance of `returning` means the desktop has entered its safe-return phase. `saving` means it is writing measurement data. Wait for the desktop to report `complete` before displaying a completed workflow.
