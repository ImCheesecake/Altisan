# Libraries

Altisan embeds these libraries unchanged. Each belongs to its authors.

| Library | Version | License | Source |
|---|---|---|---|
| LibStub | 1.0 | Public domain | https://www.wowace.com/projects/libstub |
| CallbackHandler-1.0 | minor 8 | Ace3 BSD-style (part of Ace3) | https://www.wowace.com/projects/callbackhandler |
| LibDataBroker-1.1 | minor 4 | None stated by the author | https://github.com/tekkub/libdatabroker-1-1 |
| LibDBIcon-1.0 | minor 57 | Ace3 BSD-style | https://www.curseforge.com/wow/addons/libdbicon-1-0 |
| LibProfessionDB | 1.10.4 (minor 14) | GPL-3.0 (MIT up to 1.10.2) | https://www.curseforge.com/wow/addons/libprofessiondb (project 1558781, file 10463530) |
| LibQuestDB | 0.2.3 (minor 26), NPCs and quest givers | MIT | https://www.curseforge.com/wow/addons/questdb (project 1700352, file 10147170) |
| LibItemDB | 1.18.1 (minor 57), where items are sold and their price, Forever's data | GPL-3.0 (MIT up to 1.17.0) | https://www.curseforge.com/wow/addons/libitemdb (project 1558208, file 10528699) |
| ForeverTracker | shortest-path-forever commit 7231cca (2026-11-09), `UI/TrackerQuestie.lua`, `TrackerEqot.lua`, `TrackerLock.lua`, `TrackerOrder.lua`, `TrackerHost.lua` | GPL-3.0-or-later (`LICENSE`) | https://github.com/cjber/shortest-path-forever |
| GatherLiteNodes | GatherLite commit b8d87b5 (`scripts/nodes.lua`, its herb and ore rows the same since 2026-11-11), the skill each herb and ore node needs | MIT (`LICENSE`) | https://github.com/Wuild/GatherLite |
| ForeverDBZones | ForeverDB 0.92.6 (`Data/Zones.lua`, 2026-12-21), each zone's side and level range | GPL-3.0 with an attribution term (`LICENSE.txt`, `NOTICE.txt`, `COPYING.txt`) | https://www.curseforge.com/wow/addons/foreverdb (project 1725334, file 10493099) |
| QuestieDBForever | QuestieDB commit 5a68449 (2026-12-22), Forever recipe sources, item vendors, Forever's own quests that ask for a material, and their NPCs | GPLv3 (`LICENSE.md`) | https://github.com/Questie/QuestieDB |

All three Lib*DB are by Pimptasty (the name in their licences), https://www.curseforge.com/members/pmptasty on CurseForge.

LibDataBroker-1.1's repository has no license file. It is embedded the way nearly every
addon with a minimap button embeds it.

LibProfessionDB is copied with only its Forever data: an offline recipe database built from the
game's own client files. On Forever, its sources and some skill levels are copied from Vanilla
until Forever data exists; the tooltip marks those as unconfirmed. NPC names are English. It also
lists recipes that were never in the game, which are hidden (275 since 1.10.2, 23 before: it
now also hides every recipe whose crafted item the client doesn't have). To update: replace
`LibProfessionDB/LibProfessionDB-1.0.lua` and `LibProfessionDB/Data/Forever/` with the new
release's, and regenerate the file list in `LibProfessionDB/LibProfessionDB.xml` from the release's
`ProfessionDB_Camelot.toc`. Only Forever data changes matter. If a player has a newer copy from
another addon, LibStub uses that one.

LibQuestDB is cut down to its NPC files (names, titles, factions, spawn points, zones) and
who gives each quest (`Quests.lua`): no quest text, rewards, objects, routes, walk map or `QuestieSource.lua`. Its data is re-expressed from the CMaNGOS world
database (GPL-3.0); the library itself is MIT. It also has Forever's own NPCs
from its author's in-game capture (`HarvestNPCs.lua`, `HarvestNPCText.lua`; 30 since 0.2.0, 494
since 0.2.2; captured on Alliance only, so their faction is what an Alliance character saw: a
vendor both factions use reads Alliance), and since 0.2.0 files capital-city NPCs under the
city instead of the zone around it. `LibQuestDB.xml` lists the files and how to update.

LibItemDB is cut down to its library file and Forever data files: `ItemPlaces.lua` (which
creatures drop an item and which vendors sell it, at most 8 vendors per item, with their faction
and map points), `ItemPlacesLearned.lua` (places its author's players saw in game, added to an item's
ItemPlaces row since 1.16.0; no spawn count, vendors without a faction), `VendorPrices.lua` (a vendor's base
price) and `PlaceNames.lua` per language (the vendors' names where they differ from English, for
deDE, esES, esMX, frFR, koKR, ruRU, zhCN and zhTW; each loads only on its own client; no ptBR one).
Forever's ItemPlaces (since 1.9.0, swapped in for 0.13.0) is Vanilla's filtered to Forever's items
plus the gear vendors Forever's client lists (`docs/research/libitemdb-2026-11-12.md`), built from
the same CMaNGOS database as LibQuestDB's Forever NPCs; since 1.11.0 it adds Forever's own items
from AllTheThings (`docs/research/libitemdb-2026-11-21.md`; AllTheThings is MIT).
`LibItemDB.xml` lists the files and how to update.

ForeverTracker is the shared quest tracker column several Forever addons ship as the same files
(cjber's Shortest Path and Field Guide, SkillUp Forever): the first addon loaded builds the column
(`ForeverTrackerHost`, frame `ForeverTrackerCompanion`) and every other one, Altisan included, puts
its section in it. It sits under Blizzard's quests, steps around Questie's and EQ Objective
Tracker's lists, and floats on its own when FlareUI hides Blizzard's tracker. The files are copied
unchanged; the `.toc` loads them after `Core.lua`, which sets the `ns.L` and
`ns.TrackerHostSettings` they read (settings saved in `AltisanDB.tracker`). On 2026-11-10 the
files left that repository for ForeverCore, a standalone addon the other Forever addons now
require (https://github.com/cjber/forever-core), which uses the same global and frame and adopts a
column an older copy built. `Altisan.toc` lists ForeverCore under `OptionalDeps`, so when it's
installed it loads first, draws the column, and Altisan's copy puts its section in that one
(`docs/research/forevercore-tracker-2026-11-16.md`). There's no newer copy to take: ForeverCore's
docs say consumers don't copy its files.

QuestieDBForever isn't a library but data, written by Altisan's `dev/questiedb.js` from
QuestieDB's GPLv3 Forever layers only (the generated delta-base and the player traces, every
commit by BreakBB or Logonz, on its `LICENSE.md` GPLv3 list), never its Classic base. It holds the
vendors, drops and quests for each recipe LibProfessionDB's `Sources.lua` has no source for (its
`VendorSources.lua`, the Alliance Merchant's Favor quartermasters and 56 other vendors its author visited, isn't read, so the
Horde ones stay), the vendors of every
item it has them for (Forever's own items, which LibItemDB's lists lack), Forever's own quests that
ask for a crafting material (67, those LibQuestDB lacks; how many is read from the quest's text), and the NPCs
those name that LibQuestDB lacks or knows only from its capture (Altisan takes QuestieDB's faction
for those). QuestieDB's rows come from Wowhead's Forever data. To update:
`git clone https://github.com/Questie/QuestieDB`, then `cd dev && node questiedb.js <that folder> <Forever build>`
(the build is for the item names on wago.tools, used only to read the amounts; it writes the file and copies the licence), and change the commit above.

ForeverDBZones isn't a library but one of ForeverDB's data files, copied unchanged: for each
zone (by map ID) its continent, side, level range (each faction's too), quest hubs with their own
ranges and flight nodes, from levels players saw in Forever where it has them. Data from
ForeverDB.net (https://foreverdb.net). Its licence asks for that credit line wherever Altisan lists
its sources, and keeps its first line. It sets `ns.zoneData` on Altisan's own table. To update:
download the newest ForeverDB from CurseForge and copy `ForeverDB/Data/Zones.lua`,
`LICENSE.txt`, `NOTICE.txt` and `COPYING.txt` here, then change the version above.

GatherLiteNodes isn't a library but data, written by Altisan's `dev/gatherlite.js` from GatherLite's
`scripts/nodes.lua` (MIT, by Wuild): for each herb and ore node, by object ID, the first skill
step of its row, the skill a node needs. Only the herb and ore rows, not its chests or fishing
pools. Altisan takes, for each herb and ore, its easiest node that LibItemDB says gives it. To
update: `git clone https://github.com/Wuild/GatherLite`, then `cd dev && node gatherlite.js <that
folder>` (it writes the file and copies the licence), and change the commit above.
