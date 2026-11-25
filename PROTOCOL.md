# RAPID Companion protocol v1

The app connects using a TLS WebSocket at `/rapid/v1`. A private TLS proxy forwards this path to the desktop bridge on loopback. Each text message is a UTF-8 JSON object with integer `v: 1` and a string `type`.

The client sends `{"v":1,"type":"hello","token":"…"}` as its first message. A valid pairing key grants access to current station telemetry and the set of commands enabled by the desktop operator. The desktop closes unauthorized or incompatible connections. The key is regenerated when sharing starts.

The desktop sends `{"v":1,"type":"snapshot","snapshot":{…}}` after authentication, after a command, and every second. The snapshot fields are:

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

Clients ignore snapshot fields and `allowed_commands` entries they do not recognize, so the desktop can add optional information or new actions without a protocol version change. A different `v`, an unknown message `type`, or a missing or mistyped required field is incompatible.

Send `{"v":1,"type":"command","id":"<UUID>","action":"pause","revision":42}` to request an action on the workflow shown at that revision. Actions are `pause`, `resume`, and `halt`. The desktop rechecks the action, authorization, workflow state, and revision immediately before dispatching its existing workflow handler. Accepted commands advance the revision before dispatch, so retransmitting the same request cannot execute it again. Elapsed time and diagnostic refreshes do not change the command revision.

The desktop replies to the requester with `{"v":1,"type":"ack","id":"<UUID>","accepted":true,"message":"Pause requested.","snapshot":{…}}`. Acceptance means the desktop accepted the workflow request. Physical completion and cleanup are reflected in subsequent snapshots. After a timeout or reconnect, wait for a fresh snapshot and review workflow state before issuing a new command.

## Pairing link

The desktop’s pairing window shows a QR code for `rapid-companion://pair?v=1&url=<percent-encoded wss address>&key=<pairing key>`. The app registers the `rapid-companion` scheme, so the system camera can open it. `v`, `url` and `key` must each appear once. `url` follows the same rules as a typed address. `key` is 1–256 printable ASCII characters without spaces. Apps ignore other parameters. A link only fills in the connection form; the person holding the device still confirms **Connect**. The key in the code is a secret for the current sharing session and is retired when sharing stops.

## Workflow phases

Display the desktop’s reported phase throughout cleanup and publication. The appearance of `returning` means the desktop has entered its safe-return phase. `saving` means it is writing measurement data. Wait for the desktop to report `complete` before displaying a completed workflow.
