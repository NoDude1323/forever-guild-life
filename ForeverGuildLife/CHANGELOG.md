# Forever Guild Life
## 0.9.8
- Restore the existing guild-name fallback when membership is confirmed, and accept a missing realm name on Forever; keep the realm component stable throughout the login.
- Expand /fgl activity to report which guild information is available.

## 0.9.7
- Preserve active activities when guild information is temporarily unavailable; resume guild synchronization when it returns.
- Add /fgl activity diagnostics and keep the refresh timer scheduled even if an update fails.

## 0.9.6
- Activity zone is editable; defaults to the current zone, with a Current button to reset it. Editing an activity preserves its chosen zone.

## 0.9.5
- Live activities stay visible for 180 seconds after the last heartbeat, unless their duration expires earlier.
- Save the owner's active activity per guild and character; restore within the grace period after reload or short reconnect when SavedVariables were saved, preserving the original expiry. Ending removes the saved entry.

## 0.9.4
- Close the role selection dialog with the main FGL window; unsaved drafts are discarded.
- Left-click recipes for details and workshop orders; right-click lists crafters. Updated tooltips and help.
- Members defaults to online only; dungeon and profession member lists keep independent filters.

## 0.9.3
- Fix calendar event details: separate numeric invite count from current server-time table, preventing a Lua type comparison error.

## 0.9.2
- Classic-inspired visual refresh with textured dashboard cards, calendar date badges, navigation and category icons, group occupancy bars, and class/profession/role/item icons in lists.
- No changes to guild data, calendar, workshop or activity logic.

## 0.9.1
- Split window initialization into smaller functions to stay below the WoW Lua 60-upvalue limit.

## 0.9.0
- New Activities dashboard with online members, open workshop orders and upcoming events.
- Spontaneous guild activities with category, zone, optional level range, duration, current group size and whisper to organizer.
- Guild-only live activity synchronization, expiry and heartbeat (no permanent activity archive).
- Restore list area to member/profession/event views and move refresh to footer.

## 0.8.2
- Allow changing one's own event response even with editing rights; never remove an event to decline.
- Close event detail when the main window closes; preserve the calendar tab.

## 0.8.1
- Dedicated, scrollable event description above participants; status messages stay separate.
- Load event descriptions independently of participant completeness.

## 0.8.0
- Guild workshop: persistent crafting orders, quantities and notes, claiming, releasing, completion and cancellation.
- Rate-limited peer-to-peer guild synchronization; deterministic revision conflict resolution.
- On-demand guild reagent snapshots and native item tooltips.

## 0.7.4
- Right-click recipe details, native item/spell icon tooltips and captured local reagents.
- Workshop order action disabled pending the order implementation; remote reagent sync not yet implemented.

## 0.7.3
- Check actual native calendar visibility instead of local shown state.
- Restore rendering readable participants when reported invite count differs.

## 0.7.2
- Invalidate participant snapshots on native calendar changes and manual refresh.
- Reload after native calendar closes; accept confirmed complete lists, including zero participants.

## 0.7.1
- Cache participant records along with counts, show cached records immediately while live details load.
- Reset scroll position, isolate role lookup failures, add participant diagnostics.

## 0.7.0
- Recognize exact dungeon titles or shared description markers; local manual mapping.
- Enforce configured minimum level for FGL signups and tentative responses only.
- Calculate five-player role coverage without double-counting dual specs.

## 0.6.1
- Larger community shortcut and icon, compact left-aligned footer actions.
- Label the calendar event description.
- Suppress background calendar requests while native create/view/calendar frames are open.

## 0.6.0
- Automatic guild-only role, profession and recipe sharing. Rate-limited chunked recipe snapshots; remote data session-only.
- Remove sharing toggles and demo controls, refresh invokes full guild sync.
- Add independent shortcut tab on CommunitiesFrame.

## 0.5.0
- Compact online/total count and next two upcoming events with clickable accepted/free/full status.
- Standard dungeon capacity five, optional explicit capacity marker, no guessed raid size.
- Opaque help window.

## 0.4.1
- Bounded automatic scan retries while an own profession window is open.
- Detect legacy craft and modern profession frames and additional data events; prevent update storms from postponing scans.

## 0.4.0
- Per-character primary and optional distinct secondary role.
- Show roles in guild member and dungeon member lists and event participants.
- Optional live role sharing between FGL clients.

## 0.3.3
- Retain the selected profession when opening recipes; clear the filter with All recipes.
- Back navigation preserves the selected profession.

## 0.3.2
- Decouple own profession capture from roster name matching; use verified player identity and direct guild membership.
- Center guild name under the window title.

## 0.3.1
- Classic skill-list and craft-window support (including enchanting).
- More precise scan diagnostics for unresolved profession and guild character.

## 0.3.0
- Opaque event detail window.
- Accepted participant counts in overview, sequential read-only loading (up to 20 events per refresh).
- Persist own characters' professions and learned recipes by guild and character; searchable recipe directory and crafters.
- Profession scan on opening own trade skill window, manual /fgl scan. Recipe network sync not implemented.

## 0.2.3
- Remove direct event creation and editing after confirmed client blocks of AddEvent and UpdateEvent.
- New event opens the native calendar; dungeon planning remains a manual entry draft.
- Keep event and participant display; log and stop blocked response actions separately.

## 0.2.2
- Native WoW calendar management shortcut for event editing/deletion.
- Event diagnostic /fgl event reports native calendar state and calendar-granted edit/remove permissions.
- Reason for disabled FGL edit displayed in detail panel. No direct deletion.

## 0.2.1
- Trace individual calendar write API calls with /fgl write.
- Stop calendar writes when WoW reports an addon action blocked/forbidden; do not retry.
- Native calendar fallback button in the event form.

## 0.2.0
- Native guild calendar event creation and editing, participants and response status.
- Sign up, tentative responses and decline/withdraw depending on event type and permissions.
- Create a guild event from a dungeon and show eligible character counts.
- Uses the confirmed 0.1.1 guild event API only.

## 0.1.1
- Click a profession to view matching guild characters and skill levels.
- Optional sharing and manual sync via guild addon messages (session-only received data).
- Listen for guild calendar updates and provide /fgl calendar diagnostics.
- Clear search when opening a dungeon or profession.

## 0.1.0
- First test build: guild roster, search, sorting and online filter.
- Dungeon suggestions with editable recommended level ranges and matching guild members.
- Read-only native guild calendar preview and calendar shortcut.
- Personal profession preview.
- Demo mode, minimap button, German/English UI, help and patchnotes.
- No custom guild synchronization yet.







