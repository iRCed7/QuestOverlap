# QuestOverlap for WoW Forever

A lightweight quest-planning addon powered by the **Forever builds of Questie and QuestieDB**.

- Mob tooltips show a compact count of unaccepted quests you can accept now, including quest-item drops. Hold Shift for names, levels and pickup details.
- Find zones with quests around your level; filter a zone's quests by status.
- Compare estimated XP and known net gold from currently available quests and potential follow-ups **in each listed zone**. Shared quests count once; partial data coverage and higher level gates stay visible. Press **Load gold** for an explicit client lookup; browsing never starts bulk reward requests.
- Sort Best zones by **Quests**, **XP** or **Gold**, with the selection saved per character. See your projected level and XP-bar percentage after the plan's quest XP, including current bar progress and excluding kills/exploration. Projections use current reward rates; unknown data stays explicit.
- Find outside pickups grouped by zone and giver, with clickable pickup map pins and summaries of potential destination quests, path level requirements and known reward examples.
- Preview known follow-ups, prerequisites, XP, reputation, money and item rewards.
- Open the native panel from a draggable minimap book icon. Confirmed quest-status changes update counts using cached indexes; unchanged notifications cause no list reload or redraw; best-zone ordering stays fixed until level-up or manual Refresh.
- Remember the selected zone/view, tab, filter, search and panel position per character across logins. Quest results are read fresh each login.

## Download and install

Download **QuestOverlap-1.11.0.zip** from the [latest release](https://github.com/iRCed7/QuestOverlap/releases/latest), then extract the `QuestOverlap` folder into your Forever client's `Interface/AddOns` directory. Enable **QuestOverlap**, **Questie**, and **QuestieDB**, then restart the game or `/reload` after updating.

Use the installable release ZIP, rather than GitHub's automatically generated source-code archive.

Click the minimap book icon. Choose a zone, then **Outside pickups**. Left-click a quest for its pickup map; right-click for **Chain & rewards**.

[Full usage and compatibility notes](QuestOverlap/README.md) · [Patch notes](CHANGELOG.md) · [Release process](PUBLISHING.md)

## Compatibility and validation

Targets **WoW Forever Interface 16001**, developed against Questie **12.16.0** and QuestieDB **1.1.7**. Quest databases and libraries are supplied by those dependencies and are not bundled here. This is not a generic Classic addon.

The current version passed **527 local automated checks** using the installed Forever database and simulated client state, plus Lua 5.1 syntax validation. Live-client rendering and server reward availability have not been verified by those tests. Missing database/client reward information is displayed explicitly.

## Development

Install Node.js 24 and run:

```sh
npm ci
npm test
```

These checks validate Lua syntax and run the standalone UI and reward harnesses. The full database integration suite requires your own installed Forever addons:

```sh
npm run test:forever -- "/path/to/World of Warcraft/_forever_/Interface/AddOns"
```

Build the seven-file installable addon with PowerShell 7:

```powershell
./scripts/package-questoverlap.ps1
```

Only the current source is imported into Git history. Versions **1.0.0–1.6.0** are documented as historical patch notes; their source snapshots and binaries are intentionally not published.
