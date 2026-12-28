# Forever Guild Life

A lightweight guild-management and community addon for **World of Warcraft: Forever**. Plan group activities, coordinate guild members and organize crafting orders without leaving the game.

**Status: 0.8.2 – public beta.** Feedback and bug reports are welcome!

## Features

- Guild roster with search, filters, class colors and primary/secondary roles.
- Dungeon level ranges and eligible guild members.
- Upcoming guild events, attendance, available places and group-role overview. Scrollable event descriptions and own responses; event creation and editing use the native WoW calendar.
- Guild profession and recipe directory, automatic local recipe scanning, native item and reagent tooltips.
- Guild workshop: request crafting, specify crafts and notes, calculate reagents, claim, release, complete or cancel orders.
- Automatic guild-only addon messaging; no external service. Workshop orders are stored locally and synchronized between FGL users.
- Access via `/fgl`, the minimap or the guild-window shortcut.

## Installation

1. Download the addon ZIP from [Releases](https://github.com/NoDude1323/forever-guild-life/releases).
2. Extract the `ForeverGuildLife` folder into `World of Warcraft/_forever_/Interface/AddOns/`.
3. Start WoW or run `/reload`. Open the addon with `/fgl`.
4. Open your profession windows so FGL can capture recipes. For guild synchronization, other guild members also need FGL.

## Beta testing

Please test calendar attendance and updates, role/profession sync, recipe material data, and workshop orders between **two different accounts**. Crafting and item delivery remain manual. Simultaneous claims may temporarily conflict until synchronization resolves them; there is no central server. Dungeon level ranges are recommendations, not guaranteed access requirements.

Report bugs via [Issues](https://github.com/NoDude1323/forever-guild-life/issues). Include the addon version, steps to reproduce, expected/observed behavior and any Lua errors (without private account information).

## Deutsch

Forever Guild Life unterstützt die Gildenverwaltung mit Mitgliederübersicht, Dungeon-Levelbereichen, Terminplanung, Rollen, Berufen, Rezepten und einer Gildenwerkstatt. Die Daten werden ausschließlich über den WoW-Gilden-Addon-Kanal abgeglichen. Der WoW-Kalender bleibt für das Erstellen und Bearbeiten von Terminen zuständig.

**Beta-Tester:** Bitte insbesondere Aufträge und Materialdaten zwischen zwei Accounts, Kalenderanmeldungen und die Aktualisierung nach einem Charakterwechsel prüfen.

[Changelog](ForeverGuildLife/CHANGELOG.md) · [MIT License](LICENSE)
