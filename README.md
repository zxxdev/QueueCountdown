**English** · [Español](README.es.md)

# QueueCountdown

When a battleground, arena or dungeon queue pops, QueueCountdown shows how long you have left to enter. It also hides the Leave Queue button, so you can't click it by mistake.

**For World of Warcraft 3.3.5a (Wrath of the Lich King, build 12340).** Not made for Retail or the Classic clients.

[![Latest release](https://img.shields.io/github/v/release/zxxdev/QueueCountdown)](https://github.com/zxxdev/QueueCountdown/releases/latest)
[![License: PolyForm Strict 1.0.0](https://img.shields.io/badge/license-PolyForm%20Strict%201.0.0-blue)](LICENSE)

## What it does

- **A countdown bar** along the bottom of the queue window. It turns red in the last 15 seconds, and the time left is also written just below the window.
- **The seconds on the Enter button**: `Enter Battle (37)`, `Enter Dungeon (12)`.
- **No double timers.** If KPack or Leatrix Plus also put a timer on the window, theirs is hidden while this one shows.

You can still leave the queue the usual way: right-click the queue icon on the minimap.

## Install

1. Download **QueueCountdown-&lt;version&gt;.zip** from the [latest release](https://github.com/zxxdev/QueueCountdown/releases/latest) (not the "Source code" files).
2. Unzip it into the `Interface\AddOns` folder inside your WoW folder. You should now have `Interface\AddOns\QueueCountdown`.
3. Restart the game. When you update, `/reload` is enough.

There is nothing to set up.

## Good to know

- The game does not say how long a dungeon invitation lasts, so the bar counts the usual 40 seconds. Some servers give you a few more seconds, so you may still be able to enter after the bar hits zero.
- If you `/reload` while a dungeon invitation is open, that one has no bar. The next one will.

## Problems?

Found a bug? Tell us in the [issues](https://github.com/zxxdev/QueueCountdown/issues).

## License

Copyright (c) 2026 zxxdev. [PolyForm Strict License 1.0.0](LICENSE): you may download QueueCountdown and use it to play. Changing it, sharing it or posting it anywhere else needs permission first: ask in the [issues](https://github.com/zxxdev/QueueCountdown/issues).
