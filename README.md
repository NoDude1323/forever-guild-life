# Forever Guild Life

A lightweight guild-management and community addon for **World of Warcraft: Forever**. Plan group activities, coordinate guild members and organize crafting orders without leaving the game.

**Status: 0.9.8 – public beta.** Feedback and bug reports are welcome!

## Features

- Activities dashboard with live guild activities, online members, workshop status and the next two calendar events.
- Share spontaneous questing, farming, dungeon and PvP groups with an editable zone (defaults to your current location), level range, duration and group capacity; join by whispering the organizer. Activities have a 180-second offline grace period after the last update; the owner's activity can resume after a reload or short reconnect when saved data is available. Brief guild-data interruptions and zone changes no longer discard the local activity.
- Classic-inspired visual refresh with textured cards, icons and calendar date badges.
- Guild roster with search, filters, class colors and primary/secondary roles. Online-only is the default in the member list.
- Dungeon level ranges and eligible guild members.
- Upcoming guild events, attendance, available places and group-role overview. Scrollable event descriptions and own responses; event creation and editing use the native WoW calendar.
- Guild profession and recipe directory, automatic local recipe scanning, native item and reagent tooltips. Left-click recipes to view details; right-click to list crafters.
- Guild workshop: request crafting, specify crafts and notes, calculate reagents, claim, release, complete or cancel orders.
- Automatic guild-only addon messaging; no external service. Workshop orders are stored locally and synchronized between FGL users.
- Access via `/fgl`, the minimap or the guild-window shortcut.

## Installation

1. Download the addon ZIP (or Source code (zip) if no separate asset is attached) from [Releases](https://github.com/NoDude1323/forever-guild-life/releases).
2. Extract the inner `ForeverGuildLife` folder into `World of Warcraft/_forever_/Interface/AddOns/`.
3. Start WoW or run `/reload`. Open the addon with `/fgl`.
4. Open your profession windows so FGL can capture recipes. For guild synchronization, other guild members also need FGL.

## Beta testing

Please test live activity synchronization, calendar attendance and updates, role/profession sync, recipe material data, and workshop orders between **two different accounts**. Crafting and item delivery remain manual. Simultaneous claims may temporarily conflict until synchronization resolves them; there is no central server. Dungeon level ranges are recommendations, not guaranteed access requirements.

**Known Forever calendar limitation:** switching an existing signed-up guild-event response to Tentative may not work in the native WoW calendar or FGL. FGL does not remove the event as a workaround.

Report bugs via [Issues](https://github.com/NoDude1323/forever-guild-life/issues). Include the addon version, steps to reproduce, expected/observed behavior and any Lua errors (for activity issues, run `/fgl activity`) (without private account information).

## Deutsch

Forever Guild Life unterstützt die Gildenverwaltung mit einem Aktivitäten-Dashboard, spontanen Gruppen und Mitgliederübersicht, Dungeon-Levelbereichen, Terminplanung, Rollen, Berufen, Rezepten und einer Gildenwerkstatt. Die Daten werden ausschließlich über den WoW-Gilden-Addon-Kanal abgeglichen. Der WoW-Kalender bleibt für das Erstellen und Bearbeiten von Terminen zuständig.

**Bekannte Einschränkung:** Der Wechsel von „Angemeldet“ auf „Vielleicht“ kann im nativen Forever-Kalender und in FGL ohne Statusänderung bleiben.

**Beta-Tester:** Bitte insbesondere Aktivitäten, Aufträge und Materialdaten zwischen zwei Accounts, Kalenderanmeldungen und die Aktualisierung nach einem Charakterwechsel prüfen.

[Changelog](ForeverGuildLife/CHANGELOG.md) · [MIT License](LICENSE)
