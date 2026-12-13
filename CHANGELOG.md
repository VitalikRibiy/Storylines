# Changelog

All notable changes to Storylines. The newest version is at the top.

## [1.0.13] - Unreleased

### Added
- **Completionist option** (Options, under Lists): a zone only counts as finished - green, and hidden
  by "Hide finished zones" - once all its side quests are done too, not just its storylines. Its
  progress bar then counts side quests, and the zone's tooltip says how many are left. Requested on
  CurseForge.

### Changed
- **Updated to QuestieDB's latest data**: 647 storylines and 1,092 side quests, up from 632 and
  down from 1,217. 144 former side quests are now linked into their storylines, the Mount Hyjal,
  Gelkis Village and Magram centaur quests are available to the other faction too, and the weekly
  "In Demand" quests and quests Questie lists as unobtainable are left out.
- **The Shaper's Terrace** uses its real AreaID (16667), where QuestieDB now files its quests;
  without this it would have been listed twice.

### Fixed
- **Error when hovering the Quest Plan or Favorites button** ("bad argument #6 to SetText"): their
  tooltips passed the text-wrap flag where the game expects a transparency value. Reported on
  CurseForge.

## [1.0.12] - 2026-12-07

### Added
- **Whole storylines can be favorited**, not only single quests: storyline rows have their own
  star. In Favorites they're listed under their zone, above the starred quests, and expand in place
  to show their quests, same as in a zone. "Clear favorites" clears both.

### Changed
- **Bigger favorite stars**: as tall as the row (and they grow with the "Text size" option).

## [1.0.11] - 2026-12-07

### Fixed
- **Mount Hyjal and Shen'dralas are listed under Kalimdor**, not the Eastern Kingdoms.
- **Darkspear Islands is listed under Battlegrounds**: it's WoW Forever's new 15v15 battleground,
  not a questing zone. Reported on CurseForge.

## [1.0.10] - 2026-12-01

### Fixed
- **The book button in the World Map's quest list is off by default now.** For some players it
  still covered that list's track checkbox. Turn it back on under Options → Map and minimap →
  "Book button in the map's quest list". The buttons in Questie's tracker and in a quest's
  details view are unchanged and still always shown.

## [1.0.9] - 2026-12-01

### Added
- **Favorites.** Click a quest's star (next to any quest, in any list) to add it to a new
  Favorites view (button next to Quest Plan). Unlike Quest Plan, it includes quests you haven't
  picked up yet, so it's a list you build yourself of what you want to do next, wherever it is.
  Completed favorites stay listed, struck through, until you remove them. Options → Maintenance
  has a "Clear favorites" button, same as ignored quests.
- **The tracker button also works in the Blizzard Quest Log / World Map quest list**, not just
  the tracker - the same place Spoken puts its own button. There it sits under each quest's own
  track checkbox (or, where the checkbox isn't part of the quest's row, just below the row's right
  end - the same spot), clear of Spoken's play button and the "(Dungeon)" tag after the title.
- **A button in the quest details view too** (one quest's full text, opened from the map's quest
  log): in its top row, right after "Back", where addons like Spoken put theirs.
- 36 quests recovered for The Drowned City, Krol'dok Stronghold, Alcaz Prison and Blackmaw Hold,
  now that QuestieDB has given them real zone IDs and their first quests (4 new storylines, 10
  new side quests).
- **What's new popup.** The first time you log in after an update, a short popup summarizes what
  changed, in plain language - shown once, not on a fresh install.

### Changed
- **The tracker button is a book icon now**, not an arrow - the old one read as a second play
  button next to Spoken's, on the same row.
- **"Follow my zone" ignores zones you only fly over** (a flight path or a flying mount), so the
  window doesn't keep jumping away from what you were reading; it switches once you land.
  Requested on CurseForge.

### Fixed
- **Still no tracker button for Questie users.** 1.0.8's fix only covered Blizzard's own tracker.
  Questie replaces it with its own separate tracker UI, which the title-matching scan never looks
  at. It now also scans Questie's tracker directly, using the questID Questie already attaches to
  each quest line - more reliable than title matching, where it applies.
- Favorite stars were barely visible; they're a little bigger now.
- **The button could land right on top of an icon an addon like Spoken already put on the same
  row**, reading as if there were only one button there at all (it was always clickable - just
  invisible under the other icon). On Questie's tracker, it now anchors to the quest's own
  objective line ("- 0/1 ...") instead of the title, where there's room, a little below it so the
  checkmark (which reaches into that row too) also stays clear. Elsewhere (Blizzard's tracker, the
  Quest Log), it's just a wider gap from the title - an improvement, not a full fix, but without
  the risk of a more precise placement that was tried there too and made things worse instead (see
  commit history).
- **A second, stale button could land on a quest Questie's own tracker already got right**, in the
  big multi-zone quest list the World Map shows: a generic text scan meant for Blizzard's own quest
  log was also matching Questie's rows there, under a different frame reference than Questie's own
  scan uses, so it never got the fix above - it just sat there, anchored the old way, looking like
  the real button hadn't moved. That generic scan now skips any row Questie's own scan already
  placed a button on, rather than being skipped outright - an earlier attempt did that, and broke
  the button in the quest details view (Blizzard's own, not something Questie draws), making it
  show up on some quests but not others instead of consistently.

## [1.0.8] - 2026-11-19

### Fixed
- **The tracker button never showed up.** It relied on tracker internals (`QuestObjectiveTracker`,
  `ObjectiveTracker_Update`) that this client doesn't expose. It now finds each quest's own row by
  matching the title text the tracker already shows, so it no longer depends on any specific
  tracker API.

## [1.0.7] - 2026-11-19

### Changed
- **Open from the quest log, reworked.** Replaced the quest-log click option with a small button
  next to each quest in your tracker (where addons like Spoken add their own). Click it to open
  that quest's storyline here, with its chain expanded and that quest selected. Always on, and
  it's its own separate button, so it never changes what clicking the quest itself does.

## [1.0.6] - 2026-11-18

### Added
- **Open from the quest log.** A new option (off by default, Options → Lists → "Open from the
  quest log") makes clicking a quest in the Blizzard quest log also open its storyline here, with
  that quest selected. Right-click and shift-click are left alone, so the quest log's own context
  menu and chat-link still work normally.

### Fixed
- **Shen'dralas, Mount Hyjal and Riverglades were missing most of their quests.** New WoW Forever
  zones consistently lag behind on QuestieDB's own zone tagging, so their quests were silently
  dropped before they could ever become storylines (same bug, different zones each time).
  Shen'dralas gets the rest of its pylon-restoration content (a 17-step storyline plus a side
  quest). Mount Hyjal goes from 8 to 22 storylines and 32 side quests (111 quests recovered).
  Riverglades gains 5 storylines, including the full "Smuggler's" questline, and more side
  quests (34 quests recovered). A handful of Zephras Isle's own campsite quests are fixed too.

## [1.0.5] - 2026-11-16

### Added
- **Quest Plan.** A new **Quest Plan** button next to Current Zone scans your actual quest log
  and tells you what to do next: quests ready to turn in first, then your biggest cluster of
  quests in one zone (the most efficient place to go), down to your smallest. Each zone also
  lists a few quests you haven't picked up yet but could while you're there. Click any quest to
  inspect it and set a waypoint, same as everywhere else in the addon.

### Changed
- **Updated to QuestieDB's latest data.** Mostly coordinate and quest-giver fixes; one
  unobtainable quest ("An Unfortunate End") was removed upstream.

## [1.0.4] - 2026-11-16

### Changed
- **Updated to QuestieDB's latest data.** It now uses community-submitted trace data to fill in
  quest relations across the board, which picked up the vast majority of what we'd been linking
  by hand (removed 20 now-redundant hand-made links, including the whole Paladin "Earthen Ring
  travelers" chain, which turned out to be part of a much longer 12-step "Old Fire-Eye" storyline
  upstream now links correctly on its own). The data now has 609 storylines and 1,028 side quests,
  up from 557 and 1,382.

## [1.0.3] - 2026-11-13

### Fixed
- **Linked 8 more quests into their storylines**: Vengeful Trail -> Shared Fury (Ashenvale,
  confirmed in-game after the earlier scan excluded it as ambiguous - the same NPC happens to both
  give and take in both quests), and 7 more found by re-running the handoff scan against
  QuestieDB's latest data: Your Final Reward -> Ill Tidings (Azshara), two pairs in Riverglades, a
  pair in Dustwallow Marsh, a Paladin side-chain, and one in the Blasted Lands.
- **Removed our hand-made Shaman "Call of Water" links** now that QuestieDB chains them natively -
  and more completely: it also starts two quests earlier than we had it, and turned out to be one
  straight line rather than three parallel waterskin fetches, which our own version had wrong.

### Changed
- **Updated to QuestieDB's latest data** (another batch of fixes and new quests, and much better
  NPC/turn-in data: "no turn-in known" dropped from 327 to 109). The data now has 557 storylines
  and 1,382 side quests, up from 546 and 1,409.

## [1.0.2] - 2026-11-11

### Fixed
- **A quest requiring the other faction's version of itself could never be completed.**
  QuestieDB sometimes lists a faction-shared step's Alliance and Horde requirements together, so a
  Horde quest could end up needing an Alliance-only quest first (or vice versa) - something no
  character could ever do. Such requirements are now dropped instead of permanently locking the
  quest.
- **Linked the Paladin's "Orb of Althalaxx" chain** (A Strange Artifact → ... → Return to Delgren):
  QuestieDB has no prerequisite data for it at all, but each quest's turn-in NPC is the next one's
  giver.
- **17 more quests linked into their storylines** by the same method - checking every quest with
  no chain data for one whose turn-in NPC/object is uniquely another such quest's own giver, then
  verifying each by hand: two more Paladin side-chains, a Shaman "Call of Water" chain, a Rogue
  Stromgarde Keep infiltration, and others in Durotar, Riverglades and Wetlands.
- **Shaper's Terrace** now has its quests (QuestieDB gave it a real AreaID, though it's not in
  QuestieDB's own dungeon table yet). 4 of WoW Forever's new dungeons still have none.

### Changed
- **Updated to QuestieDB's latest data**, which merged in a large batch of new quests. The data
  now has 546 storylines and 1,409 side quests across 51 zones, up from 537 and 1,037.

## [1.0.1] - 2026-11-09

### Fixed
- **Breadcrumb quests with their own real prerequisite were wrongly left as side quests.** A
  quest that only *optionally* leads into another (a "breadcrumb") was also losing its *own*
  requirement in the process, so quests genuinely gated behind an earlier one showed up as
  unrelated side quests instead of continuing that storyline. For example, Wetlands' "Report to
  Captain Stoutfist" (which needs "The Algaz Gauntlet" first) is a storyline again. This also
  means **Lightforge Iron and Morbent Fel** (Duskwood) were never actually split by WoW Forever's
  official release like 1.0.0's changelog said — that was this same bug. They're one 15-step
  "Morbent Fel" storyline again. The fix applies everywhere this pattern occurs, not just
  Wetlands: the data now has 533 storylines and 1,051 side quests, up from 529 and 1,096.
- **5 more quest chains linked**, found by checking which quests are genuinely needed to reach
  another even though QuestieDB has no formal requirement for it yet: Excavation Site: Wetlands'
  Dragonmaw Rumors → Open the Maw and Elder Knowledge → Earthen Echo (the pairs from the original
  report), plus The Crown of Will (Hillsbrad/Alterac), Trollbane → Sigil of Strom (the Uldaman key
  sigils), and Blackfathom Deeps' In Search of Thaelrid → Blackfathom Villainy. The data now has
  536 storylines and 1,043 side quests.

## [1.0.0] - 2026-11-06

### Changed
- **Quest data updated for WoW Forever's official release.** Regenerated from QuestieDB's current
  Forever database (previously the beta data).
  - **The Hall of Thanes, Ruins of Lordaeron, City of Dalaran and Excavation Site: Wetlands** now
    have their quests, and are no longer listed as "no quests yet". 5 new dungeons (The Drowned
    City, Krol'dok Stronghold, Alcaz Prison, Blackmaw Hold, Shaper's Terrace) still have none in
    QuestieDB and will fill in with a later update.
  - **Lightforge Iron and Morbent Fel** (Duskwood) are now two storylines instead of one, matching
    a correction in the official data; **Westfall's Morbent Fel line also gained an alternate
    starting quest.**
  - The data now has 529 storylines and 1,096 side quests across 50 zones, up from 489 and 1,078
    across 48 zones.

### Fixed
- **Crafting order writs** ("Craftsman's Writ: ...", new in the official release) no longer show
  up as unplaced side quests; they aren't tied to any real zone.

## [0.5.2] - 2026-10-05

### Added
- **Storyline branches as a tree.** When a quest opens several lines, each line is listed
  indented under it with a guide line, in the storyline list and in the details panel. For
  example, after **Goblin Invaders** you see **Shredding Machines** and **The Elder Crone**'s
  chain as two separate branches.
  - A line of several quests is **one row you can open and close** ("The Elder Crone ... The
    Flying Machine Airport (6 quests) 2/6"). The line you are on starts open, the others closed.
  - Where lines join again, the list steps back out. Lines that aren't for your faction or class
    don't count.
  - Turn it off in the options ("Show storyline branches as a tree") for a flat list.

### Fixed
- **Short side quests are listed next to the quest that unlocks them**, not at the end of the
  storyline. For example, **Shredding Machines** now comes right after **Goblin Invaders** in
  "The Flying Machine Airport" (Thunder Bluff), before the long Elder Crone chain. 19 storylines
  are affected, e.g. Battle of Hillsbrad, Raene's Cleansing, Northshire Valley and The Fate of
  Zephras.

## [0.5.1] - 2026-10-05

### Added
- **Search.** Type in the box at the top left of the window (or `/stl find <name>`) to find
  zones, dungeons and raids, storylines and quests by name. Each quest shows its storyline and
  zone; click a result to open it.

### Fixed
- **Storylines are listed in another zone only if you start them there.** Durotar's **Burning
  Blade Medallion** no longer shows in Tirisfal Glades unless you are an Undead warlock, who
  starts it there.
- **"Pick one" steps with a version for each starting zone show your own version.** For example,
  Undead warlocks see Piercing the Veil (Tirisfal Glades) and Orc and Troll warlocks see Vile
  Familiars (Durotar). Shaman's **Call of Earth** shows in Mulgore for Tauren and in Durotar for
  Orcs and Trolls.

## [0.5.0] - 2026-10-04

### Added
- **Options page** under Options → AddOns → Storylines. Open it with `/stl options` or by
  right-clicking the minimap button.
  - **Window:** scale, background opacity, text size, which side the details panel opens on,
    lock window, close with Escape, and reset size and position.
  - **Lists:** hide completed, side quests, show ignored and follow my zone, plus the new list
    options below.
  - **Notifications:** chat messages, reputation warnings (chat, screen, both or off) and the
    storyline-complete sound.
  - **Map:** show the minimap button, and use TomTom or the game's map pin for waypoints.
  - **Clear ignored** quests and storylines, and **reset to defaults**.
- **Resizable window.** Drag the bottom-right corner. The size and position are remembered.
- **Professions.** Profession quests have their own **Professions** group, one entry per
  profession (Blacksmithing, Cooking, Engineering…). Only the professions you have learned are
  listed; an option shows them all. Quests show the skill they need, e.g. "needs Cooking 50".
- **Hide gray (too low level) quests** and **hide quests far above your level.** Both apply to
  storylines and side quests. The ones you have started are always shown.
- **Sort storylines** by level, name or progress.
- **Hide finished zones** in the zone list.
- **Show quest IDs** next to quest names.

### Changed
- The storyline-complete sound has its own setting, so it can play without chat messages.

### Fixed
- **Quests for several classes** (e.g. **The Forging of Quel'Serrar** for warriors and paladins) no
  longer show another class's name next to them. They are listed as your own class's quests.

## [0.4.0] - 2026-10-04

### Added
- **All of WoW Forever's quests.** Storylines now knows every WoW Forever quest, including the
  ones Forever added, instead of only the original quests.
  - New zone: **Zephras Isle** with its storylines, including **The Fate of Zephras**.
  - **All of Forever's new dungeons** are in the zone list: Ruins of Lordaeron, The Hall of Thanes,
    City of Dalaran, Excavation Site: Wetlands, The Drowned City, Krol'dok Stronghold, Alcaz Prison,
    Blackmaw Hold and Shaper's Terrace. Most have no known quests yet ("no quests yet"); they fill
    in with a later update.
  - Forever's new quests in existing zones (Elwynn Forest, Dun Morogh, Westfall, Tirisfal Glades,
    Durotar, Mulgore and more).
- **Class Quests.** Your own class's quest chains (paladin tomes, warlock summons, druid forms…)
  appear under **Class Quests** in the zone list and in the zone or city where they start.
  You never see another class's quests.

### Changed
- **Quest data follows WoW Forever:** levels, races, rewards and requirements now match Forever.
  For example, The Defias Brotherhood gives 200 Stormwind reputation in Forever, and "Young
  Crocolisk Skins" no longer shows a wrong Honored with Ironforge requirement.
- **Breadcrumbs are side quests.** Optional quests that only send you to another quest are no
  longer steps of a storyline, so skipping them never leaves a storyline unfinished.
- **Storylines shared by both factions are named for your faction.** For example, Alliance
  players no longer see a Horde quest name.
- **Same-named storylines in one zone are told apart** by quest giver, reputation or level, e.g.
  "Khan Hratha (Magram Clan)" and "Khan Hratha (Gelkis Clan)".

### Fixed
- **Dungeons and battlegrounds were missing from the zone list.** Wailing Caverns, The Deadmines,
  The Stockade, Scarlet Monastery, Zul'Farrak and others had only side quests of their own and
  weren't shown. They're now listed, and a dungeon also lists the storylines that lead into it
  (e.g. **Leaders of the Fang** under Wailing Caverns, **The Defias Brotherhood** under The
  Deadmines).
- **Every classic dungeon and raid is listed**, including Onyxia's Lair and Blackwing Lair, which
  were missing. Quests are also filed under a dungeon when you kill or loot their targets only
  there.
- **Dire Maul** is listed once instead of once per wing.
- **Deeprun Tram** is listed under Eastern Kingdoms instead of Dungeons & Raids.
- **The Ashenvale Hunt** lead-ins and similar "pick one" breadcrumbs are no longer merged into
  other storylines.
- **"Proving Grounds"** (Alterac Valley, Stormpike Guard) is no longer shown to Horde players.
- **Forever class-trainer quests** (e.g. "Sparring Match") are no longer shown to every class,
  only to the class that gets them.

## [0.3.1] - 2026-10-04

### Fixed
- **Isha Awak** (The Barrens) no longer starts with The Hunter's Way and Sergra Darkthorn. These
  breadcrumbs aren't required for it.
- **Quests are now also listed where you pick them up**, e.g. Undercity's dungeon quests (The Book
  of Ur, Hearts of Zeal, Into The Scarlet Monastery…). The zone they belong to is shown in grey.

## [0.3.0] - 2026-10-03

### Added
- **Quest availability.** Each quest shows whether you can pick it up now, need a higher level,
  or must finish earlier quests first, based on its real requirements.
- **Reputation requirements.**
  - Quests that need more reputation are marked ("needs Honored") in the list.
  - The details panel shows a warning with how much reputation you still need.
  - Storylines containing such quests get a ⚠ icon.
  - You're warned in chat and on screen when you talk to a quest giver, or turn in a quest, whose
    quest your reputation is too low for. `/stl repwarn` turns these warnings off.
- `/stl` accepts the start of a zone name (e.g. `/stl westf`).

### Changed
- **Storyline steps are listed one branch at a time** instead of interleaving separate branches.

### Fixed
- **31 real quests were missing**, e.g. the Thousand Needles "Test of Faith" chain, "Poor Old
  Blanchy" and "Heroes of Old".
- **Expanding Dungeons & Raids or Battlegrounds** is now remembered after `/reload`.
- **Difficulty colors and XP** update when you level up.
- **The zone list** scrolls to your zone when the window opens.
- **Faster refreshes** while the window is open.

## [0.2.0] - 2026-10-03

### Added
- **Details panel.** Click a storyline or quest to see:
  - storyline overview: levels, progress, XP left, where it starts;
  - quest details: objectives, quest giver and turn-in with coordinates and map waypoints
    (TomTom supported), rewards, and the quests it requires and leads to.
- **Quest levels colored by difficulty**, like the quest log.
- **Quest type icons** for dungeon, raid, elite, PvP and escort quests.

## [0.1.0] - 2026-10-03

### Added
- **First release.**
  - A zone list with completed / total storylines per zone.
  - Each zone's storylines, with progress, crossed out when finished.
  - Side quests.
  - Faction and race filtering.
  - Chat messages for storyline progress.
  - Right-click to ignore a quest or storyline.
  - Minimap button and addon compartment entry.
  - `/stl` command.
