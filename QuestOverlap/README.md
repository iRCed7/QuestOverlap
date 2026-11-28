# QuestOverlap 1.8.0

A small World of Warcraft Forever addon that adds quest overlaps to a mob's existing tooltip.

- Hover a mob to see one yellow line: **QuestOverlap: N available quests (Shift)**.
- Only unaccepted quests you can accept now count. Active, completed and locked quests are omitted from this section. When none qualify, no section is added.
- **Hold Shift** to expand quest names, quest difficulty, minimum acceptance levels, and known quest givers/zones. Release Shift to collapse, without moving the mouse.

Kill objectives, shared kill credit, direct quest-item drops, and items inside mob-dropped containers are included. A quest with multiple matching objectives counts once. The zone planner still supports all quest statuses and completed history.

## Use the panel (no commands needed)

Click the round **book icon around the minimap**. Hover it to see the **QuestOverlap** label. It replaces the old rectangular button.

- **Best zones:** shows the recommended next zone and alternatives. Click any zone to see its quest statuses and requirements.
- **Choose zone:** search for a destination such as **Riverglades**, then click its name. Enter also selects a single matching result.
- **Zone quests:** shows active, available, ready-to-turn-in, locked, and completed quests, with separate totals. Each entry shows quest difficulty, minimum acceptance level, and whether it can be accepted now. Higher-level locks show your level and the required level; prerequisite and other locks show their reason. Known giver locations are shown for available and locked quests.
- **Status filters:** **Not completed** (the default) hides turned-in quests; **All** restores them. Choose **Active**, **Available**, or **Locked** to show only that group. Active includes quests ready to turn in. The selected filter is greyed out. Filters apply only to Zone quests and remain selected through Refresh, zone changes and reopening the panel during the current session. They reset to Not completed after reload/login.
- The footer shows how many quests match the filter; totals above the list always describe the whole zone. Filtering uses the current result immediately, without another quest scan. Use Refresh to update character state.
- **Outside pickups:** switches to eligible quests in other zones that lead to the selected zone. It also shows starter and destination quest levels and minimum acceptance levels.
- **Left-click an outside quest** to open its pickup zone and show a book pin using Questie's map system. The panel closes to reveal the map; reopening it restores the same list and scroll position. Click the quest again to cycle through other known pickup locations. **Clear map pin** removes the last QuestOverlap pin. Each click replaces that pin; unrelated Questie markers are left alone.
- **Right-click an outside quest** for **Chain & rewards**. It shows the selected pickup and known reachable follow-ups, including branches beyond the selected destination. Each step shows its predecessor, quest/acceptance levels, current eligibility, zone, prerequisites, and available reward information. **Back to pickups** returns to the original zone.
- Chain previews label optional breadcrumbs, mutually exclusive alternatives, and dungeon/raid quests. An edge means a potential follow-up, not a guarantee that the selected quest alone unlocks it. Additional prerequisite quests and active-parent requirements are shown. Positive grouped prerequisites may be satisfied by Questie's eligible alternatives; entries labeled "exact quest required" cannot. Completed, incompatible, hidden, and unreachable steps are filtered out.
- Rewards are shown **per quest**, with guaranteed items separate from **choose one** options. XP is Questie's estimate at your current level (where its XP database has coverage); reputation is the database's **base value**, including any losses, before character bonuses. Money and item rewards come from the client's quest-ID APIs. Missing information is labeled unknown/unavailable, never silently treated as zero. The client can withhold rewards for an unaccepted quest; a preview is not guaranteed to include every reward. Alternative branches are not summed into a misleading combined payoff.
- Client reward data is requested only for an explicitly opened chain, in a finite queue of at most two quest reads/requests per frame. Results update as the client responds. Click a step to retry missing data. Closing the panel or leaving the chain stops the queue and event watcher; reopening resumes it. Combat stops requests; reopen the chain or click a step afterward. This adds no reward lookups to normal zone browsing and does not change the selected quest in your quest log.
- Map locations include NPCs, objects and known sources of item-started quests. A pin is one representative known spawn per pickup source/zone, not a live NPC position. Unknown coordinates are labeled and cannot be mapped; right-click chain previews still work. Pins use Questie's visibility/exploration settings and are available outside combat.
- Read all pickup details using the mouse wheel or scrollbar. The UI does not require chat pagination.
- **Refresh:** optional manual override; clears cached suggestions and rechecks the current view. Otherwise, accepting or completing quests does not change the session's suggestions.
- Drag the title bar to move the panel, or drag the book icon around the minimap. Close with **X** or **Escape**. The icon position is saved across sessions; the panel position lasts for the current session.

The selected zone's quest list includes **all quest levels**, not just the recommendation range. It uses Questie's zone category, known turn-ins and objectives to establish relevance. Completed status comes from the client's completion flags or Questie's recorded history. Active and ready-to-turn-in states come from the live quest log. Faction/class-incompatible and hidden quests remain excluded. Completed or locked quests never inflate the recommendation score. Questie data and known completion history can be incomplete; availability remains a prediction until confirmed at the giver.

The panel is created on first use. It reuses only enough rows for the visible list, even with hundreds of zones. It has no polling or animation loop. Each requested page is cached in memory for the login session. Switching back to a visited page uses its snapshot; reopening the panel preserves the current page and scroll position. A never-visited page still needs its first calculation. Closing during that first calculation cancels it, so reopening retries the unfinished request. If opened before Questie finishes loading, use **Refresh** once loading finishes.

**Level-up is the only automatic refresh.** It clears cached snapshots and recalculates the visible page, or waits until the next open if the panel is closed. Combat defers a visible level-up refresh until combat ends. Cached pages can still be read during combat. Reload/logout clears the session cache. Suggestions and quest-status labels reflect the last calculation, so a newly accepted or completed quest remains unchanged until level-up or manual Refresh. Mob tooltips still read current state on hover.

Newly received client reward data can fill in missing rewards while Chain & rewards is open; this does not recalculate zone suggestions or chain eligibility.

## Where to go next

Click **Best zones**. Zones are listed in descending order of eligible quests, with the best match labeled **Recommended**. The optional `/qo next` command still prints the same results in chat.

- "Around your level" means **quest difficulty within 3 levels** of your character, not the minimum level needed to accept the quest.
- Counts available quests plus unfinished quests already in your log, shown separately. Completed quests, locked follow-ups, incompatible faction/class quests, repeatables, and dungeon/raid quests do not inflate the recommendation.
- Uses Questie's zone category, combining subzones with their parent zone. Quests without a geographic zone category are not counted. Counts represent known quest content, not travel time or an XP-per-hour estimate. Some counted quests have to be picked up elsewhere; click the recommended zone to check before traveling.

## What to pick up before visiting a zone

Click **Choose zone**, search for **Riverglades**, select it, then click **Outside pickups** to list quests you can **accept now in other zones** that lead there. Each result gives the quest name/ID, known outside quest giver or item/object source, pickup zone, destination quest, and number of follow-up steps when applicable. The optional `/qo zone Riverglades` command still prints outside pickups.

- Finds direct deliveries and chain entry points through prerequisite, child/parent, next-quest, enabling-quest, and breadcrumb links. If you completed the original starter, an available later step can appear instead.
- Uses known turn-in locations, quest zone categories, and objectives confined to the destination. A material dropping in many zones does not by itself create a travel recommendation. "Zone quest" means Questie categorizes it under that zone; it is weaker location evidence than a known turn-in.
- This list is **not limited to the +/-3 level range**. It shows all known eligible outside pickups, including low-level lead-ins. Already accepted, completed, unavailable, and unknown-location pickups are omitted. Later steps can have additional level or other prerequisites; a listed path is not a promise you can finish the whole chain immediately.
- Partial names are supported, and ambiguous names produce choices. You can also use a listed AreaTable ID. `/qo zone stv` is a shortcut for Stranglethorn Vale.
- In chat mode only, **`/qo more`** shows the next page. Re-run the original command for fresh chat results. `/qo` opens or closes the panel; `/qo help` prints command help.

The zone picker reads zone categories without loading quest names or chains. Recommendations use a quest-level index, and the first full destination view builds reusable destination and chain indexes. Subsequent destinations check only quests relevant to that zone and their prerequisite paths, sharing eligibility checks between the quest list and outside pickups. These static indexes survive level-up and manual Refresh; character snapshots still refresh as described above. Revisited UI pages reuse their cached results. There is no background planning while idle. Combat stops an in-progress calculation; retry afterward. Optional slash commands continue to request fresh results without replacing the UI snapshots.

## Loading performance in 1.6.0

The old worker stopped after 25 work items per frame even if its time budget was unused. It now continues until approximately 1.5 ms has elapsed (checked between items), with a 1,024-item safety cap. The tooltip index uses the same approach, and planner reads can begin as soon as Questie's database is ready without waiting for that tooltip index.

Work-count comparison using the installed 6,084-quest database and simulated Alliance level 40, in the sequence picker, recommendations, Riverglades, Desolace:

| Operation | 1.5.0 quest-field reads | 1.6.0 quest-field reads |
| --- | ---: | ---: |
| Cold zone picker | 70,077 | 6,084 |
| First recommendations, including picker setup | 88,650 | 42,909 |
| First destination, Riverglades | 401,940 | 71,361 |
| Next destination, Desolace | 402,131 | 3,939 |

Picker, recommendation, Riverglades and Desolace results were compared against 1.5.0 and matched. The comparison also exposed an old sort error with incomplete quest names in STV; missing names now fall back to a quest ID label. These are database-operation counts, **not measured in-game loading times**. New-session initialization and first-time destination indexing still require some work; previously visited pages continue to use their session cache.

## Installation

1. Install and enable the **Forever builds of both Questie and QuestieDB**. This release was developed against Questie **12.15.0** and QuestieDB **1.1.6**, database contract 4.
2. Extract the ZIP into `World of Warcraft/_forever_/Interface/AddOns/`. The final path must be `AddOns/QuestOverlap/QuestOverlap.toc`, without an extra enclosing folder.
3. Restart the game if it was running when the folder was added. Enable **QuestOverlap** in the character selection AddOns list.
4. Log in, allow Questie and the brief overlap index to finish loading, then hover a mob. Hold Shift for details. Re-hover after a quest change to see its current state.

**Updating from earlier versions:** replace the existing `QuestOverlap` folder with the folder in this ZIP, then restart the game or `/reload`. Both dependencies must remain enabled. No saved settings need migration.

The panel uses native WoW controls. The round minimap icon reuses Questie's already-loaded LibDataBroker and LibDBIcon; no libraries are bundled. Only the icon position is stored in `QuestOverlapDB`. No quest database, completion history or scan results are saved. To remove it, delete the `QuestOverlap` folder with the game closed.

## Compatibility and behavior

- Targets Forever **Interface 16001**. The inspected local executable is **1.60.1.71139**. This is not a generic Classic addon or a dependency-free quest database.
- Reads the installed QuestieDB through Questie's corrected query adapters. Forever quests and areas are supported wherever that database supplies their objectives, drops, and starter locations. Database omissions cannot be inferred from a mob; update both dependencies for new data.
- Uses Questie's own race/faction, class, quest eligibility, prerequisite and objective-order logic. This includes Forever's extended race masks. Availability is a database-based prediction, not a server promise; the quest giver remains authoritative.
- Questie's map visibility level range does not restrict these overlaps. Internally blacklisted/removed content, incompatible races/classes, completed/exclusive quests, and unreachable prerequisite branches are filtered out of tooltip and pickup suggestions. The zone overview shows relevant completed history separately, including completed repeatables while the client or Questie marks them completed.
- Chooses one known starter, preferring an NPC with a zone. Object or item starters are shown when no suitable NPC is known. Questie area IDs are resolved through its zone helper, not treated as UI map IDs.
- Forever restricts unit data inside instances and may restrict other tooltip/progress data. Like Questie's Forever unit lookup, QuestOverlap skips instance tooltips and unreadable data. Blizzard's existing tooltip remains available. It does not guess mob identities from names or bypass restrictions.
- A one-time, in-memory mob index is built after Questie reports ready. Work is split across frames (approximately 1.5 ms per slice, checked between quests, with a 1,024-item safety cap) and pauses in combat. The planner uses the same bounded approach on request. There are no polling timers, ongoing quest-log scans, or idle per-frame work. Character state is read on hover or when calculating a new plan; reload after updating database addons.
- Native and Questie quest lines remain intact; active quests may still appear in their existing sections. QuestOverlap's own section shows only currently available, unaccepted quests. Shift uses Forever's native tooltip rebuild on modifier events, with no polling.

## Validation

Automated checks use the **installed Forever database**, Questie's actual `GetQuest`/eligibility functions, and simulated client state. They cover all 6,084 quest rows in the inspected database, actual Forever-only item drops, corrected item-first and kill-credit-first objectives, active progress, completion, factions/classes, Skyborne race masks, level limits, prerequisites/exclusivity, nested drops, secret values/tables, compact available-only counts, Shift expansion/collapse, deferred giver lookups and deduplication, and finite startup work. Planner checks cover ranking, unavailable quest exclusion, direct deliveries, multi-zone chains, completed roots, cycles, breadcrumbs, multiple/faction-specific givers, ambiguous zone names, pagination, cancellation, and combat. Integration checks use Forever's actual zone mappings and Riverglades pickups in Desolace and Stranglethorn Vale. The UI widget harness checks lazy creation, clickable results, search, refresh, scrolling to the final result, bounded row reuse across 503 zones, native scroll-handler preservation, long pickup details, cancellation, stale callbacks, zone-status tabs, minimap registration, saved-position wiring and closing. Zone overview checks cover completed/active/available/locked states, ready-to-turn-in separation, level and prerequisite explanations, and fresh status after accepting, turning in, or leveling. Session-cache checks cover unchanged snapshots after quest changes, cached access in combat, manual invalidation, native and event-driven level changes, and reopening without requests. Map checks cover source coordinates, unknown positions, scoped pin replacement/cleanup, combat rejection, UI source cycling and real Riverglades pickup coordinates. Chain checks cover forward traversal, cycles, grouped prerequisites, optional breadcrumbs and faction exclusions. Reward tests cover guaranteed/choice items, unknown versus explicit zero, secret values, delayed events, finite request queues and cancellation. All five shipped Lua files pass Lua 5.1 syntax checks. The widget harness is not a visual or live-client test.

**Not yet verified in a live game session.** Before relying on it, check these in the open world:

1. Hover a mob needed by an unaccepted kill or item-drop quest; confirm a single yellow count line.
2. Hold Shift while hovering; confirm names, quest/acceptance levels and known giver zones appear. Release Shift to collapse without re-hovering.
3. Verify the listed quests can be accepted at their actual givers; multiple matching objectives should count each quest once.
4. Accept a listed quest and re-hover; it should disappear from QuestOverlap's section. Native/Questie lines may still show it.
5. Confirm locked, higher-level and completed quests do not appear, and mobs with no eligible quests have no QuestOverlap section.
6. Check with Questie's tooltips enabled, then in combat. Inside instances, expect no QuestOverlap section.
7. Click **QuestOverlap**, then **Best zones**; check its level range and available/in-log counts. Switch pages and reopen: completed pages should not recalculate. Accept or complete a quest: suggestions should remain unchanged until manual Refresh or level-up.
8. Click **Choose zone**, search for **Riverglades**, and select it. Check a completed quest, an active quest, an available quest and a higher-level locked quest against your log/givers. Click **Outside pickups** and verify a pickup at its giver.
9. Check window and minimap icon dragging, close with Escape, reopen, and test at your usual resolution/UI scale. Reload and confirm that the icon position persists. Close during a query and confirm that reopening works normally.
10. Click an outside quest with coordinates, confirm the map opens at the pickup zone and its book pin has the correct tooltip, then reopen the panel and click again to cycle sources. Use Clear map pin; other Questie markers should remain. Check a level-up with the window open and closed, and while in combat.
11. Right-click an outside pickup. Check the listed prerequisite path, optional/alternative branches, and rewards against the actual quest givers. Confirm that choice rewards are labeled Choose one, missing data remains explicit, and Back to pickups returns to the original zone. Close while rewards are loading and reopen; no ongoing work should remain after closing.

## Inspected sources

Checked 26-28 November 2026. No Questie implementation or quest database is bundled in this addon.

- Shift expansion: Forever's [TooltipDataHandler](https://github.com/Gethe/wow-ui-source/blob/forever/Interface/AddOns/Blizzard_SharedXMLGame/Tooltip/TooltipDataHandler.lua), including `GetPrimaryTooltipData` and `RebuildFromTooltipInfo`. Rebuilding recreates the original tooltip info list and reruns its decorators.

- Installed Questie 12.15.0, commit `7cbd9c305c9e885d69b2317c690ecf4e9fcf75fb`: [Forever manifest](https://github.com/Questie/Questie/blob/7cbd9c305c9e885d69b2317c690ecf4e9fcf75fb/Questie_Forever.toc), [database and eligibility adapters](https://github.com/Questie/Questie/blob/7cbd9c305c9e885d69b2317c690ecf4e9fcf75fb/Database/QuestieDB.lua), [player race/class checks](https://github.com/Questie/Questie/blob/7cbd9c305c9e885d69b2317c690ecf4e9fcf75fb/Modules/QuestiePlayer.lua), [tooltip pipeline](https://github.com/Questie/Questie/blob/7cbd9c305c9e885d69b2317c690ecf4e9fcf75fb/Modules/Tooltips/Tooltip.lua), and `Public/RegisterOnReady.lua`.
- Installed `QuestieDB/QuestieDB_Forever.toc`, `src/meta/{quest,npc,item}Meta.lua`, `src/read/baked.lua`, `src/read/shared.lua`, and `src/corrections/Forever/foreverQuestFixes.lua`: version 1.1.6, contract 4, flavor Forever, commit `4377c981ac368d1593ec92788218e0a689a6a02b`. Inspected both baked metadata and runtime correction/ordering behavior.
- [Forever client quest API source](https://github.com/Gethe/wow-ui-source/blob/forever/Interface/AddOns/Blizzard_APIDocumentationGenerated/QuestLogDocumentation.lua): `C_QuestLog.IsOnQuest`, `IsQuestFlaggedCompleted`, `ReadyForTurnIn`, and `GetQuestObjectives`. The objective records have no NPC/item identifier; matching therefore uses Questie's corrected objective order and checks the native objective type.
- Planner: installed `Questie/Database/Zones/zoneDB.lua`, `Modules/Journey/QuestDetailsFrame.lua`, and `QuestieDB/support/Forever/Zones/{subZoneToParentZone,areaIdToUiMapId,uiMapIdToAreaId,dungeons}.lua`. These establish parent-zone/canonical-map conversion and the distinction between chain links and exclusive/sibling quest relations. Riverglades is AreaTable **16591**, UiMap **2548** in the inspected data; runtime code reads these mappings rather than hardcoding the IDs.
- Native UI: Forever's [basic frame templates](https://github.com/Gethe/wow-ui-source/blob/forever/Interface/AddOns/Blizzard_UIPanelTemplates/Mainline/UIPanelTemplates.xml), [ScrollFrameTemplate](https://github.com/Gethe/wow-ui-source/blob/forever/Interface/AddOns/Blizzard_SharedXML/SecureUIPanelTemplates.xml), [scrollbar setup](https://github.com/Gethe/wow-ui-source/blob/forever/Interface/AddOns/Blizzard_SharedXML/SecureUIPanelTemplates.lua), and [ScrollUtil](https://github.com/Gethe/wow-ui-source/blob/forever/Interface/AddOns/Blizzard_SharedXML/Shared/Scroll/ScrollUtil.lua). Uses Forever's `ScrollFrameTemplate` and preserves its native scrollbar/wheel handlers.
- Minimap icon: installed `Questie/embeds.xml`, `Libs/LibDBIcon-1.0/LibDBIcon-1.0.lua` (minor 56), and `Modules/MinimapIcon.lua`. Inspected library registration, round border/icon creation, minimap shape positioning, saved angle, and drag-only update handler. The UI harness checks registration and saved-position wiring; actual icon rendering/dragging still needs an in-game check.
- Map pickup integration: installed `Modules/QuestieCompat.lua` (`OpenWorldMap`, which uses Forever's `C_Map.OpenWorldMap`), `Modules/Map/QuestieMap.lua` (`DrawManualIcon`, `UnloadManualFrames` and their type-scoped ownership), `Modules/Map/QuestieMapUtils.lua`, `Modules/FramePool/QuestieFrame.lua`, `Modules/Tooltips/MapIconTooltip.lua`, and `Modules/Journey/QuestieSearchResults.lua`. QuestOverlap never calls `WorldMapFrame:SetMapID` directly. Coordinates remain associated with their original AreaTable-to-UiMap mapping.
- Chain/reward preview: installed QuestieDB `src/meta/questMeta.lua` (reputation and chain fields; no item/money reward columns), Questie's `Database/QuestXP/QuestieXP.lua`, Forever `support/Forever/QuestXP/xpDB-traces.lua`, `Modules/Expansions.lua`, `Modules/QuestieReputation.lua`, and `IsPreQuestGroupFulfilled`. Native reward behavior was cross-checked against Forever's [QuestInfo renderer](https://github.com/Gethe/wow-ui-source/blob/forever/Interface/AddOns/Blizzard_UIPanels_Game/Mainline/QuestInfo.lua), [quest request/event API](https://github.com/Gethe/wow-ui-source/blob/forever/Interface/AddOns/Blizzard_APIDocumentationGenerated/QuestLogDocumentation.lua), and the installed QuestieTrace quest-log tracker and ItemTree quest-ID reward adapter. No ItemTree dependency or reward database is added.
