# QueueCountdown

Shows how long you have left to enter when a battleground, arena or dungeon queue pops, and takes away the Leave Queue button so you never click it by mistake. For WoW 3.3.5a (Wrath of the Lich King).

[![CI](https://github.com/zxxdev/QueueCountdown/actions/workflows/ci.yml/badge.svg)](https://github.com/zxxdev/QueueCountdown/actions/workflows/ci.yml)
[![Latest release](https://img.shields.io/github/v/release/zxxdev/QueueCountdown)](https://github.com/zxxdev/QueueCountdown/releases/latest)
[![License: PolyForm Strict 1.0.0](https://img.shields.io/badge/license-PolyForm%20Strict%201.0.0-blue)](LICENSE)

Screenshots from the game come with the first release.

## What it does

- **A countdown bar** on the queue window: yellow, and red for the last 15 seconds. The time left is written under the window.
- **The seconds on the Enter button**: `Enter Battle (37)`, `Enter Dungeon (12)`.
- **No Leave Queue button.** Enter sits alone in the middle. You can still leave the queue from the minimap eye, as always.
- **Only one timer.** If KPack or Leatrix Plus show their own timer on the same window, it is hidden while this one shows.

Works on the battleground and arena invitation and on the "dungeon is ready" window.

## Install

1. Download `QueueCountdown-<version>.zip` from the [latest release](https://github.com/zxxdev/QueueCountdown/releases/latest).
2. Unzip it into `Interface/AddOns` in your game folder.
3. Start the game, or type `/reload`.

There is nothing to set up.

## Good to know

- The game does not say how long a dungeon invitation lasts, so the bar counts the usual 40 seconds. Some servers wait a few seconds more: the bar may reach zero while you can still enter.
- After a `/reload` with a dungeon invitation already up, the bar shows from the next one.

## License

Copyright (c) 2026 zxxdev. [PolyForm Strict License 1.0.0](LICENSE): you may download QueueCountdown and use it to play. Changing it, sharing it or posting it anywhere else needs permission first: ask in the [issues](https://github.com/zxxdev/QueueCountdown/issues).
