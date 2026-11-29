# QuestOverlap patch notes

Versions before 1.7.0 are historical notes reconstructed from the saved builds. They do not represent earlier commits or downloadable releases in this repository.

## 1.9.1 — Quiet automatic updates

- Stop invalidating cached pages on every quest-log/objective notification. First compare the small accepted-quest registry and native turn-in readiness; ordinary kill/item progress does not recalculate zone lists.
- Coalesce notifications into a single 1.2-second check. Acceptance, removal and turn-in events reset the settlement delay; hidden panels do no probes, timers or queries, and combat defers checks.
- Run genuine status updates behind the current list without clearing it, disabling controls, clearing focus or stopping rewards. Reuse unchanged result objects to avoid redraws after unrelated quest changes.
- Preserve the quest being read when rows move, using the player's scroll position when the result arrives rather than when the query started. Keep the reward watcher when chain IDs are unchanged.
- Validation: 469 local automated checks, all 6,087 installed Forever quests and five Lua 5.1 syntax checks. Stress case: 1,000 unchanged notifications across 20 batches yield 20 small probes, zero planner queries, zero row redraws and zero reward restarts. A hidden-panel burst of 1,000 notifications performs no probes or timers. These tests do not measure live-game FPS.

## 1.9.0 — Live planning status and detour summaries

- Update visible quest statuses and counts after acceptance, abandonment/removal, turn-in and quest-log/objective events. Coalesce event bursts for 1.2 seconds to allow Forever's delayed completion state to settle; keep the current list, filter and scroll while updating.
- Refresh only the requested page using existing indexes. Hidden pages wait until opened. Preserve best-zone membership/order until level-up or manual Refresh while updating its counts from the quest-level index. Defer updates during combat and label stale cached results.
- Summarize each outside pickup's potential remaining destination quests and known path level requirements. Label additional prerequisites and alternative branches rather than promising an unconditional unlock.
- Show up to two known per-quest reward examples, prioritizing guaranteed items, choices, base reputation and XP. Zone browsing uses static or already-cached data; client reward requests remain limited to an explicitly opened chain.
- Group outside pickups by zone and giver. Keep multiple pickup sources on one quest entry, with its map cycling and right-click chain preview preserved.
- Save navigation, zone tab, status filter, search and panel position per character across logins. A saved chain view resumes at its zone's Outside pickups list. Do not save quest results or completion history.
- Continue showing remaining chain follow-ups after a completed starter/intermediate step.
- Validate against updated installed Questie 12.16.0 and QuestieDB 1.1.7, contract 5: 447 automated checks, 6,087 quest records and Lua 5.1 syntax checks for all five shipped Lua files. Live-client rendering remains unverified.

## 1.8.0 — Compact available-quest tooltips

- Mob hovers show one yellow count of unaccepted quests you can accept now. Active, completed and locked quests are excluded from QuestOverlap's section; no section appears when none qualify.
- Hold Shift to show quest names, difficulty and acceptance levels, plus known giver names/zones. Release Shift to collapse immediately without re-hovering.
- Count each quest once across kill and item-drop objectives. Defer giver lookups until details are requested.
- Use Forever's native tooltip rebuild on Shift events; preserve native/Questie lines without polling or ongoing background work.
- Zone lists, filters, recommendations, chains and rewards retain their existing behavior.
- Validation: 392 local automated checks using the installed Forever database and simulated client state; all five shipped Lua files pass Lua 5.1 syntax checks. Live game verification remains outstanding.

## 1.7.0 — Quest chains and reward previews

- Right-click an outside pickup to open Chain & rewards in the existing panel.
- Show known follow-ups and branches, predecessors, zones, levels and additional prerequisites.
- Label optional breadcrumbs, mutually exclusive alternatives, and dungeon/raid quests.
- Show XP estimates at the player's level, base reputation gains/losses, client-reported money, guaranteed items and choose-one rewards separately.
- Fetch client reward data only for the opened chain, in finite batches. Missing data stays explicitly unknown; closing the view stops its work.
- Preserve left-click pickup maps and provide Back to pickups navigation.
- Validation: 376 local automated checks and five Lua files passing Lua 5.1 syntax checks. Live game verification remains outstanding.

## 1.6.0 — Faster quest and zone loading

- Separate the zone picker from full quest/chain metadata loading.
- Index quests by level and destination; check only relevant quests and prerequisite paths for a destination.
- Share eligibility checks between the zone list and outside pickups.
- Replace the 25-operation frame limit with a roughly 1.5 ms time budget and a 1,024-item safety cap.
- Allow planner reads before the mob-tooltip index finishes.
- Keep static indexes across level-up and manual refresh; handle incomplete quest names without a sort error.
- Measured quest-field reads fell by about 91% for the picker, 82% for the first tested destination and 99% for the next destination. These are operation counts, not measured game loading times.

## 1.5.0 — Session caching and pickup map pins

- Cache visited pages for the login session; preserve the current page and scroll position when reopening.
- Automatically invalidate suggestions only on level-up, with manual Refresh retained as an override.
- Defer visible level-up refreshes during combat; keep cached pages readable.
- Click outside quests to show known pickup locations through Forever Questie's map adapter.
- Cycle multiple pickup locations and clear the addon-owned pin without removing unrelated markers.
- Mark unknown coordinates explicitly.

## 1.4.0 — Zone quest filters

- Add Not completed, All, Active, Available and Locked filters.
- Hide completed quests by default; include ready-to-turn-in quests in Active.
- Show filtered result counts separately from whole-zone totals.
- Preserve the selected filter across refreshes, zone changes and reopening during the session.
- Filter cached results immediately without another quest scan.

## 1.3.0 — Quest status overview and minimap access

- Add a zone overview with active, available, locked, ready-to-turn-in and completed quests.
- Display quest difficulty separately from minimum acceptance level, with eligibility explanations.
- Keep completed and locked quests out of recommendation scores.
- Replace the rectangular launcher with a round, draggable minimap book icon using Questie's existing libraries.
- Save minimap icon position; add quest levels to mob tooltip entries.

## 1.2.0 — Native planner UI

- Add a lightweight native panel with Best zones, Choose zone, Refresh and searchable zone choices.
- Make recommendations clickable and outside pickups scrollable without chat pagination.
- Add movable panel/launcher access and Escape-to-close support.
- Create the panel lazily and reuse a bounded pool of visible rows.
- Keep slash commands available as optional shortcuts.

## 1.1.0 — Destination planning

- Recommend zones using eligible quests within three quest levels of the character.
- Count available quests and unfinished quests in the log; exclude completed/locked quests, repeatables, and dungeon/raid content from ranking.
- Find available outside pickups that lead to a chosen zone through deliveries, objectives, breadcrumbs and quest chains.
- Include known pickup givers/sources and zones, with Forever zone mapping support.
- Add `/qo next`, `/qo zone <zone>` and `/qo more` with bounded, on-demand processing.

## 1.0.0 — Initial addon

- Extend mob tooltips with green active objectives/progress, yellow available quests and grey future quests with required levels.
- Support kill, shared kill-credit and quest-item-drop objectives, including nested item containers.
- Use the installed Forever Questie database and corrected client adapters rather than a separate quest database.
- Respect faction/race, class, level, completion, prerequisites and exclusive quest restrictions.
- Include available quest givers and zones where known; omit irrelevant/completed tooltip objectives.
- Build a finite mob index and avoid idle polling or custom map/window controls.
