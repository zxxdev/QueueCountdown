# QueueCountdown

A countdown on the battleground, arena and dungeon invitations of the 3.3.5a client (Wrath of the Lich King), and no Leave Queue button to click by mistake.

[![CI](https://github.com/zxxdev/QueueCountdown/actions/workflows/ci.yml/badge.svg)](https://github.com/zxxdev/QueueCountdown/actions/workflows/ci.yml)
[![Latest release](https://img.shields.io/github/v/release/zxxdev/QueueCountdown)](https://github.com/zxxdev/QueueCountdown/releases/latest)
[![License: PolyForm Strict 1.0.0](https://img.shields.io/badge/license-PolyForm%20Strict%201.0.0-blue)](LICENSE)

Screenshots from the game come with the first release.

## Why

When a queue pops, the game asks you to enter, but it does not show how long you have left, and right next to Enter sits Leave Queue. One click in the wrong place, and the wait of the last half hour is gone. QueueCountdown shows the time left and takes that button away.

## What it does

- **A countdown bar** on the bottom edge of the invitation's border: yellow, with a spark at its end, and red from 15 seconds down. The time left is written under the window, outlined so it reads over any ground; while another popup hangs right below, it is left out there so it never lands on that popup.
- **The seconds on the Enter button**: `Enter Battle (37)`, `Enter Dungeon (12)`. The button only grows while counting, so its edges do not move under the mouse, and at zero it drops the number, as the server may still take a late click.
- **No Leave Queue button** on the invitation. Enter sits alone in the middle. To leave the queue, use the menu of the minimap eye, as before.
- **One bar per window.** If KPack or Leatrix Plus put their own timer bar on the same window, it is hidden while this one shows. Their settings are not touched.

It works on two windows:

| Window | Where the time comes from |
|---|---|
| Battleground and arena invitation | The game's own time left (`GetBattlefieldPortExpiration`), in whole seconds. The bar moves smoothly between them. |
| "Dungeon is ready" | The game does not say, so the bar counts 40 seconds from the moment the window shows, the client's own wait. Servers built on TrinityCore wait 45 seconds, so there the bar reaches zero a little early, never late. |

## Install

1. Download `QueueCountdown-<version>.zip` from the [latest release](https://github.com/zxxdev/QueueCountdown/releases/latest).
2. Unzip it into `Interface/AddOns` in the game folder, so that you have `Interface/AddOns/QueueCountdown/QueueCountdown.toc`.
3. Start the game, or type `/reload`.

There is nothing to set up. Addon managers that read `## X-Part-Of`, such as ACP, list it in the "Zxx" group.

## How it works

```mermaid
flowchart LR
    A[Battleground invitation<br>StaticPopup_Show] --> C[Countdown starts]
    B[Dungeon proposal<br>LFG_PROPOSAL_SHOW] --> C
    C --> D[Clock on: one OnUpdate]
    D --> E[Bar, text and Enter button]
    D --> F{Window closed<br>or proposal ended?}
    F -- yes --> G[Clock off]
```

- **Nothing runs while there is no invitation.** At load the addon makes one frame, which listens for one event (`LFG_PROPOSAL_SHOW`), and hooks `StaticPopup_Show` to see the battleground invitation. Its clock (`OnUpdate`) is set only while a window is counted down, and taken away when the last one closes. The events for the end of a dungeon proposal are listened to only while one is open.
- **Bars are made the first time a window needs one**, and kept for the next invitation.
- **A smooth bar from whole seconds.** The game says the battleground time left in whole seconds. The bar is drawn from `GetTime()`, and the moment the game's number changes says where each second starts. When the bar has to correct itself, it runs a little faster or slower until it is right again: it never jumps and never goes back.
- **The client's windows are left as the client made them**, apart from the two buttons. Nothing of the client's is replaced, so other addons that use these windows see them as usual.

## Quality

Every pull request runs [luacheck](https://github.com/lunarmodules/luacheck) and the tests with [busted](https://github.com/lunarmodules/busted) on Lua 5.1, the client's version. The tests play the invitations on a small simulated client (`spec/client.lua`), laid out like the client's own interface files: battleground and dungeon invitations, both ways the game could round its seconds, a window hidden and shown again, two invitations at once, and bars from other addons.

## Limitations

- The dungeon countdown is the client's 40 seconds, not a time read from the server.
- If you open the game with an invitation already up (after `/reload`), the dungeon window gets no bar until the next proposal.
- Any timer bar on these two windows is taken for another addon's and hidden while the countdown shows. The client itself puts none there.
- Only the 3.3.5a client. Later clients changed these windows.

## Development

You need Lua 5.1, LuaRocks, busted and luacheck.

```sh
luarocks install --local busted 2.3.0-1
luarocks install --local luacheck 1.2.0-1
luacheck .
busted
```

| Path | What it is |
|---|---|
| `QueueCountdown.toc` | What the game loads |
| `QueueCountdown.lua` | The whole addon |
| `spec/client.lua` | The simulated client the tests run on |
| `spec/queuecountdown_spec.lua` | The tests |
| `.github/workflows/release.yml` | Builds the zip and the release from a version tag |

## License

Copyright (c) 2026 zxxdev. [PolyForm Strict License 1.0.0](LICENSE): you may download QueueCountdown and use it to play. Changing it, sharing it or posting it anywhere else needs permission first: ask in the [issues](https://github.com/zxxdev/QueueCountdown/issues).
