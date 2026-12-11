# QuestOverlap for WoW Forever

A lightweight quest-planning addon powered by the **Forever builds of Questie and QuestieDB**.

- Mob tooltips separate **one-time objectives**, **repeatable quests**, and **other loot/item turn-ins**. Repeatable farming and ordinary cloth/gem/herb/potion matches no longer inflate the main count. Hold Shift for grouped names, levels, matching items and pickup details. All groups still include only unaccepted quests predicted available now.
- Find zones with quests around your level. Browse collapsed continent groups or search all zones; internal and unknown zone labels stay hidden. A single native Status dropdown beside the zone tabs replaces the extra filter-button row.
- Compact Best zones rows show colored **Available / Total / In your log** counts, XP and gold icons with amounts, and projected level. Hover for the breakdown; press **Load rewards** to check missing client data.
- A compact **[44~50]** beside each zone shows the lowest/highest quest difficulty in its current plan, including eligible follow-ups. Scaling quests use your level; unknown levels are not invented.
- Sort by **Quests**, **XP** or **Gold**. Estimates include current-level attainable follow-ups and outstanding quests in your log. Known objective kills contribute XP: concurrent objectives share kills, while sequential chain stages need fresh kills. Unknown quantities/drop rates are not guessed. Current reward rates and solo, unrested normal-mob estimates apply; no exploration/group/bonus XP.
- Compact outside pickups show quest level/name, giver and location, estimated quest XP, and a Chain/Single indicator. Left-click for its pickup map; right-click for full chain details.
- Preview known follow-ups, prerequisites, XP, reputation, money and item rewards.
- **Onyxia guide:** complete faction-specific attunement paths with pickup/turn-in directions and automatic In your log / Ready / Completed markings. Two-line entries reuse quest/book/check and XP icons, with full directions on hover. The default Pickup route batches available quests by giver and stage, including useful Horde LBRS extras; a route menu also offers the full chain and optional Winterfall quests. Known quest XP is shown without invented dungeon-kill totals.
- Open the native panel from a draggable minimap book icon. Confirmed quest-status changes update counts using cached indexes; unchanged notifications cause no list reload or redraw; the recommended zone set stays fixed until level-up or manual Refresh while your chosen display sort follows the totals.
- Remember the selected zone/view, tab, filter, search and panel position per character across logins. Quest results are read fresh each login.

## Download and install

Download **QuestOverlap-1.14.2.zip** from the [latest release](https://github.com/iRCed7/QuestOverlap/releases/latest), then extract the `QuestOverlap` folder into your Forever client's `Interface/AddOns` directory. Enable **QuestOverlap**, **Questie**, and **QuestieDB**, then restart the game or `/reload` after updating.

Use the installable release ZIP, rather than GitHub's automatically generated source-code archive.

Click the minimap book icon and **Onyxia guide** for the pickup route (**/qo onyxia** also works). Use **Route** to switch to the complete attunement path. Left-click guide steps for pickup pins; right-click for turn-in pins. The guide stays open and keeps its scroll position. Hover a quest for full instructions and coordinates. The route respects prerequisites but does not model flight paths, hearthstone cooldown or current location.

For zone planning, choose a zone, then **Outside pickups**. Left-click a quest for its pickup map; right-click for **Chain & rewards**.

[Full usage and compatibility notes](QuestOverlap/README.md) · [Patch notes](CHANGELOG.md) · [Release process](PUBLISHING.md)

## Compatibility and validation

Targets **WoW Forever Interface 16001**, developed against Questie **12.19.1** and QuestieDB **1.1.13**. Quest databases and libraries are supplied by those dependencies and are not bundled here. This is not a generic Classic addon.

The current version passed **799 local automated checks** using the installed Forever database and simulated client state, plus Lua 5.1 syntax validation. Live-client rendering and server reward availability have not been verified by those tests. Missing database/client reward information is displayed explicitly. Zone labels support the current Questie ZoneDB naming API and older tracker/native fallbacks, including when OpenMap is enabled.

## Development

Install Node.js 24 and run:

```sh
npm ci
npm test
```

These checks validate Lua syntax and run the standalone UI, reward, guide and tooltip harnesses. The full database integration suite requires your own installed Forever addons:

```sh
npm run test:forever -- "/path/to/World of Warcraft/_forever_/Interface/AddOns"
```

Build the eight-file installable addon with PowerShell 7:

```powershell
./scripts/package-questoverlap.ps1
```

Only the current source is imported into Git history. Versions **1.0.0–1.6.0** are documented as historical patch notes; their source snapshots and binaries are intentionally not published.
