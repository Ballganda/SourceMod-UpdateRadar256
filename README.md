# SourceMod-UpdateRadar256

A SourceMod plugin for Counter-Strike: Source. It stops this server error on servers with many players:

```
DLL_MessageEnd: Refusing to send user message UpdateRadar of 256 bytes to client, user message size limit is 255 bytes
```

It keeps the radar working for every player when the error would drop radar updates.

Based on [UpdateRadar Fix](https://forums.alliedmods.net/showthread.php?t=170105) by GoD-Tony. Version 2 is a rewrite. The output to clients is the same. The parts go out in the same tick, and the plugin costs less server time.

## The problem

The server sends each player an `UpdateRadar` user message, about once per second. The message has one entry for each player that the game puts on that player's radar. Each entry is 7 bytes:

| Bits | Field |
| --- | --- |
| 8 | player index |
| 13 | x position / 4 (signed) |
| 13 | y position / 4 (signed) |
| 13 | z position / 4 (signed) |
| 9 | yaw angle |

A 0 byte ends the message. A message with more than 36 entries is larger than 255 bytes. The engine refuses to send it and prints the error above. In a 32v32 test, dead players got messages with up to 62 entries (435 bytes).

Without this plugin, a player who gets a refused message gets no radar update that time. The engine prints "256 bytes" for every refused message, because it cuts the message off at its 256-byte buffer before the size check. Dead players are hit most, because their messages have the most entries. In the 32v32 client test without the plugin, the client never got a radar message with more than 36 players.

## What the plugin does

1. It hooks `UpdateRadar`. A message of 255 bytes or less goes through unchanged. The plugin only checks its size.
2. It blocks a larger message and copies its entries.
3. In the same server tick, right after the game finishes the message, it sends the entries again as two or more messages. Each message has at most 36 entries and is at most 253 bytes. The messages go to the same recipients, with the same reliable flag.

## Effect on the client radar

- The client gets the same entries that the game built, split across two messages instead of one. The radar shows every player that the game meant to show.
- There is no delay. The parts are sent in the same tick as the original message. Version 1 of the plugin sent them one server frame later.
- Nothing changes for messages of 255 bytes or less. On a server with fewer than about 37 players on a radar, the plugin never splits a message.
- The message includes enemies. The client decides which dots to draw:
  - Alive player: teammates, and enemies that the player or a teammate has spotted.
  - Dead player: teammates only when `mp_forcecamera` is 1 (the server default). Both teams when it is 0.
  - Spectator: both teams.
- The radar also shows players that the client already gets through normal entity updates (players near the client's view). `UpdateRadar` adds the positions of the other players. On de_dust2 with players close together, the radar looked almost the same with and without the plugin. The difference is in players far from the view.

## Requirements

- Counter-Strike: Source dedicated server. The plugin refuses to load on other games.
- SourceMod 1.12 or later.

## Install

1. Copy `plugins/sm-updateradar256.smx` to `cstrike/addons/sourcemod/plugins/`.
2. Remove `updateradar_fix.smx` (version 1) if the server has it. Do not run both.
3. Change the map or run `sm plugins load sm-updateradar256`.
4. Check with `sm plugins list`. Read the version there. After a reload, the version cvar keeps the value of the first build that was loaded.

## Cvars

| Cvar | Default | Meaning |
| --- | --- | --- |
| `sm_updateradar256_version` | plugin version | Read only. Shows the plugin version. |

There is no config file.

## Performance

The plugin has no per-frame code. It does work only when the game sends an `UpdateRadar` message:

- 255 bytes or less: one size check.
- Larger: one 7-byte copy per entry and one send per part.

Measured on a local server with SourceMod 1.12, 64 bots on de_dust2, 100 tick, 141 s per run, 3 runs each:

| Build | Server time used by the plugin |
| --- | --- |
| Version 1 (`updateradar_fix`) | 1320 to 1846 µs per second |
| Version 2 (this plugin) | 188 to 242 µs per second |

Version 1 ran code on every server frame and copied each message one bit at a time. Version 2 copies whole bytes, because each entry is exactly 7 bytes. It also sends the parts from the message post hook, so it needs no queue and no per-frame code.

## Testing

Tested on a local CS:S server, 32v32 (64 bots, or 63 bots and one real client):

- No "Refusing to send user message UpdateRadar" lines with the plugin. Without it, there were 1013 to 1372 lines in 2.5 to 3 minutes.
- A test plugin decoded every message that was sent (214,696 entries). Each entry matched the player's real position.
- Each of the 1107 oversized messages became exactly two parts: 36 entries, then the remaining entries. Both parts went in the same tick, to the same recipient.
- A real client logged the messages it got (`net_showmsg svc_UserMessage`). With the plugin, it got pairs of 253 and up to 183 bytes, which is 62 players. Without the plugin, it never got more than 36 players in one message.
- In a second client run, all 64 players stayed alive (`bot_dont_shoot 1`), and the client watched as a dead CT for about 2 minutes. Without the plugin, the client got 0 `UpdateRadar` messages, and the server refused 8379. With the plugin, it got 358: 179 pairs of split parts and no refusals. Screenshots of the radar showed teammate dots in both runs, because the client saw those players through normal entity updates.
- A third client run used `mp_forcecamera 0` and the plugin, and had no refusals. As a dead CT and as a spectator, the radar showed both teams, and the dots moved. As an alive CT, the radar showed teammates and a few red dots. At that time the server marked 9 to 16 of the 31 Terrorists as spotted. Unspotted Terrorists did not show.

## Build

```powershell
.\build.ps1 -SourceModDir <path to addons\sourcemod>
```

The build compiles `scripting/*.sp` into `plugins/*.smx`. It fails on any compiler warning. `-Deploy` copies the `.smx` to that SourceMod install.

## License

GNU General Public License v3.0. See [LICENSE](LICENSE).
