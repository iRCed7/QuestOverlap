# QuestOverlap patch notes

Versions before 1.7.0 are historical notes reconstructed from the saved builds. They do not represent earlier commits or downloadable releases in this repository.

## 1.14.2 — Restore zone names after the Questie naming API change

- Replace calls to the removed TrackerUtils:GetZoneNameByID helper with a shared resolver that prefers ZoneDB.GetZoneName. Retain older tracker and native client fallbacks, validate returned names, and pass AreaTable IDs with the correct dot/colon calling conventions.
- Restore readable zone names in Best zones, the zone picker/search, outside pickups, mob quest-giver details and Onyxia map-pin labels. Reproduce the missing tracker helper and verify Mount Hyjal, Eastern Plaguelands, Winterspring, Blasted Lands and Western Plaguelands from the reported screenshot.
- Preserve bounded construction and session caching with no new polling, scans or reward requests. OpenMap requires no settings changes; /reload rebuilds cached labels after installing the update.
- Validation: 799 automated checks against 6,111 installed Forever quests and simulated client state; six Lua 5.1 syntax checks. Execute the installed Questie naming implementation and cover legacy/native fallbacks, failed providers and cache reuse. Live-game/OpenMap rendering remains unverified.

## 1.14.1 — Compact Onyxia guide and keep it open for map clicks

- Limit each quest to two lines across Pickup route, Attunement, LBRS extras and Winterfall. Reuse quest/book/check icons and the purple XP icon, with level, name, short status and the relevant giver visible. Long text does not wrap; full text remains on hover.
- Move IDs, minimum levels, prerequisites, both handoffs, directions, optional notes and coordinates into each quest's tooltip. Compact the route overview while keeping all travel and XP notes on hover.
- Keep the guide open and preserve scroll position when clicking pickup or turn-in pins. No extra planner or reward requests occur. Missing coordinates and map failures retain the guide; outside-pickup map/reopen behavior is unchanged.
- Remove the stray zero caused by a string-substitution return value. Restore wrapping when pooled rows are reused in other views.
- Update eligibility calls for the changed Questie 12.19.1 signature, preserving prerequisite/level locks without collecting all requirements. Refresh integration extraction for the current next-quest helper and introduction requirement; verify the prior 12.18.0 fixture too.
- Validation: 781 automated checks against 6,111 installed Forever quests and simulated client state; six Lua 5.1 syntax checks. Live-game rendering and map behavior remain unverified.

## 1.14.0 — Separate ordinary quest objectives from farming and loot turn-ins

- Split mob tooltips into one-time objectives, repeatable quests, and other loot/item turn-ins. The main yellow count includes distinct available quests with direct kill/shared-credit objectives or matching quest-specific items. Repeatable and incidental loot matches have separate muted counts; repeatable-only/loot-only mobs explicitly show zero one-time objectives.
- Hold Shift for grouped details, Daily/Weekly/Monthly labels where flagged, matched item names and known givers. Preserve immediate Shift expansion/collapse and duplicate suppression. Deduplicate quests and matched items; direct objectives take priority over ordinary loot within the same quest/mob match.
- Read repeatability from installed Questie flag semantics, not quest level, name or reputation rewards. Separate one-time cloth donations too. Keep quest-specific items inside ordinary dropped containers in the main group. Unknown item classes are shown under other loot/item turn-ins rather than assumed quest-specific.
- Preserve existing eligibility: active, completed, level-locked and incompatible quests are omitted in every tooltip group. Keep cross-zone targeted quests; this is not a geographic filter. Zone planning and Onyxia tracking behavior remain unchanged.
- Reuse the finite startup index with scalar match classifications and cached repeat flags. Item names and giver details are deferred to Shift. No client reward requests, polling or all-zone planning is added.
- Validation: 751 automated checks against 6,106 installed Forever quests and simulated client state, plus six Lua 5.1 syntax checks. Includes actual Winterfall E'ko, bead turn-ins, Winterfall Intrusion, Demon Dogs, Carrion Grubbage and Mageweave donation records. Live-game rendering remains unverified.

## 1.13.0 — Onyxia attunement guide and tracked pickup route

- Add Onyxia guide and /qo onyxia, opening a faction-specific Pickup route. Group available pickups by giver, prioritize ready hand-ins, and collect Kargath/Flame Crest extras before the Horde LBRS stage. Accepted quests move to marked ongoing work; later stages omit unaccepted LBRS extras.
- Automatically mark Picked up, Ready to turn in and Completed from live quest state and known history. Reuse coalesced status updates, session caching, scroll anchoring and bounded rows; save the selected route per character. Next step jumps to current work.
- Include the complete 16-step Alliance and 15-step Forever Horde paths, with giver locations, turn-ins, dungeon visits and route instructions. Handle both Great Masquerade IDs as one step, the BRD note prerequisites, the parallel first three skulls and Axtroz's all-three gate.
- Include seven optional Horde LBRS quests with their inside-dungeon handoffs, plus two optional Winterfall quests. Support pickup and turn-in map pins using installed coordinates; missing dungeon/drop locations remain explicit.
- Show per-quest XP and partial remaining reward totals from current-level static/cached data. Never add assumed dungeon-kill totals, fixed grind rates or completion flags. Read only the selected guide's records, without all-zone scans, polling or client reward requests.
- Validation: 686 automated checks against 6,106 installed Forever quests and simulated client state, plus six Lua 5.1 syntax checks. Live-game rendering and server events remain unverified. Pickup ordering does not model current location, flight paths or hearthstone cooldown.

## 1.12.4 — Compact controls and continent picker

- Replace the five status buttons with one native Status dropdown beside the zone tabs. Preserve all filters and saved selection; use two control rows and reclaim 58 pixels for the quest list. Keep long chain titles readable.
- Open Choose zone with collapsed continent groups, ordered with Eastern Kingdoms and Kalimdor first. Use installed Questie continent lookups and dungeon entrance geography, retaining Forever-specific regions and named areas with unknown geography under Other zones.
- Hide internal dungeon markers, unknown labels and unnamed Area-number entries. Search all groups without opening them; retain STV and named-zone ID search. Toggle groups and filter cached lists without new planner queries or client reward requests.
- Validation: 570 automated checks using the installed 6,098-quest Forever database and simulated client state, plus all five Lua 5.1 syntax checks. Live-game visuals remain unverified.

## 1.12.3 — Compact outside pickups

- Reduce each outside pickup to quest level/name, Chain/Single status, pickup giver/source and zone with known coordinates, and an XP icon/amount. Remove verbose destination paths, detour counts and reward examples from the list; retain full chain details on right-click.
- Match the displayed source to the first map target. Left-click opens its pickup map/pin, preserving the cached page and scroll position on return. Keep source cycling and mark missing coordinates explicitly.
- Preview up to five sources on hover with a remaining-source count, so a quest with many givers cannot fill the whole list. Show unknown XP as ? and scaling quest levels as scales.
- Cache pickup XP during the existing bounded planner pass; no new background scans, client reward requests or polling. XP is for that pickup quest only.
- Validation: 562 automated checks against the installed 6,098-quest Forever database and simulated client state, plus all five Lua 5.1 syntax checks. Live-game visuals remain unverified.

## 1.12.2 — Quest-level ranges in Best zones

- Show a compact blue range such as [44~50] beside each zone name, using the lowest/highest known quest difficulty in its current plan. Include active quests and eligible follow-ups; excluded and other-zone quests do not widen the range.
- Scaling quests use the current player level. Ignore unknown levels; show [?] when no included quest has a usable level. Compute the range during the existing cached planning pass, with no additional scans or client requests.
- Validation: 559 automated checks against the installed 6,087-quest Forever database and simulated client state, plus all five Lua 5.1 syntax checks. Live-game visuals remain unverified.

## 1.12.1 — Clear abandoned-quest kill progress

- When a quest leaves the log, discard its cached partial/finished kill counts before estimating it as an available quest again. Mark unavailable objective quantities as unknown until Load rewards obtains current data; never trigger an automatic unaccepted-objective request.
- Retain the compact colored zone summaries, current-level reward plans and overlapping kill XP introduced in 1.12.0.
- Validation: 555 automated checks against the installed 6,087-quest Forever database, including abandonment and no-request regressions, plus all five Lua 5.1 syntax checks. Live-game rendering and full-level kill XP remain estimates/unverified.

## 1.12.0 — Compact zone summaries and overlapping kill XP

- Replace verbose Best zones rows with colored Available / Total / In your log counts, native XP/gold icons and amounts, and projected level. Move coverage and assumptions to the existing native hover tooltip. Shorten sort buttons to Quests, XP and Gold; rename Load gold to Load rewards.
- Limit reward plans to quests attainable at the current level, including outstanding active/ready quests and reachable follow-ups. Require all grouped prerequisites or an eligible single prerequisite within the plan/completion history. Higher-level intermediates and non-quest locks block later rewards. Completed and ambiguous optional/exclusive paths remain excluded.
- Include estimated normal-mob objective XP in both XP sorting and level projection. Use native remaining quantities with Questie's corrected objective IDs. Concurrent same-mob objectives share kills, generic kill credit reuses specific kills, and sequential chain stages require fresh kills. Never treat Questie's icon field as a required count.
- Use local spawn data and a solo, unrested normal-mob model based on Forever's observed below-level formula. Unknown quantities, elite/out-of-zone targets and item drops without rates contribute no invented kill XP; hover coverage marks omissions. No speculative higher-level kill bonus, group/rested/buff or exploration XP is added.
- Read active progress only when rendering; unaccepted objective requests stay in the explicit finite Load rewards queue. No polling, automatic bulk requests or replanning on sort/hover/reward arrival. Quests sort uses the displayed total including reachable follow-ups; other sorts use cached reward amounts.
- Validation: 553 automated checks against the installed 6,087-quest Forever database and simulated client state, plus five Lua 5.1 syntax checks. Includes kill overlap, generic credits, sequential/active-parent stages, current-level/prerequisite gates, native progress/secret counts, partial data and compact hover UI. Live-game rendering and full-level kill rates remain unverified.

## 1.11.0 — Reward sorting and projected levels

- Add Sort: Quests, Sort: XP and Sort: Gold to Best zones. XP/gold sort descending by known subtotal with unknown rewards last and stable ties. Preserve the original session ranking and remember the selected display sort per character.
- Show the approximate level and percent toward the next level after adding each zone plan's quest XP to the player's current XP bar. Use the same available-start/local-follow-up plan; mark partial data and stop at the client level cap.
- Verify Forever's level thresholds against the live current-level requirement. Restricted/transient XP or an unrecognized future XP curve produces an unknown estimate. Hold quest reward rates at current values; no kill/exploration XP or quest-order simulation is included.
- Sorting uses cached totals only. Reopening samples current XP without requerying quests or restarting gold loading. Gold responses can reorder the gold view while preserving the zone being read. No polling, new background scans or automatic reward requests.
- Validation: 527 automated checks with the installed 6,087-quest Forever database and simulated client state, plus five Lua 5.1 syntax checks. Includes boundaries, multiple level-ups, cap, unknown/zero/negative values, stable sorts, saved preference and no-query/no-loader UI checks. Live-game visuals and server reward availability remain unverified.

## 1.10.0 — Best-zone XP and gold estimates

- Add reward plans to Best zones: all currently available quests assigned to each zone plus potential local follow-ups. Traverse intermediate steps elsewhere but count only the listed zone's rewards. Deduplicate shared quests across starters.
- Show estimated XP at the player's current level, known net gold, available/future quest counts, later level requirements and data coverage. Unknown values stay unknown; partial coverage is a known subtotal. Exclude active, ready and completed quests, repeatables and dungeon/raid paths. Conservatively omit optional breadcrumbs and mutually exclusive paths, with a count of omitted steps.
- Add Load gold for a user-triggered, finite client lookup, limited to two quest reads/requests per frame. No automatic bulk requests, item enumeration, quest-log selection changes or idle polling. Coalesce response redraws, preserve the reading position, and stop loading when closing/changing views or entering combat. Responses never requery quest lists.
- Reuse session snapshots and static chain indexes; retain the existing quiet automatic-status checks and fixed recommendation order. A retained zone still gets estimates for lower/higher-level available quests after its ranking-range quests run out.
- Validation: 499 automated checks against the installed 6,087-quest Forever database and simulated client state, plus all five Lua 5.1 syntax checks. Live-game rendering and server reward availability remain unverified. Questie has no money reward column; Forever may withhold unaccepted rewards. XP is an estimate, gold excludes loot/item sales, and follow-ups may need additional prerequisites. Zone ranking remains by quest count.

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
