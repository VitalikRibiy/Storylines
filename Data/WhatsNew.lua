local _, ns = ...

-- Shown once, the first time a player logs in on a newer version (see ns:CheckWhatsNew in
-- Core.lua). Newest first. Plain, human language for players - not CHANGELOG.md's more
-- technical wording, and not every change, just what a player would actually notice.
ns.WhatsNew = {
    { version = "1.0.13", lines = {
        "New option for completionists: a zone is only marked finished once you've done all its side "
            .. "quests too, not just its storylines. Turn it on in Options, under Lists.",
        "Updated quest data from Questie: more quests are now linked into their storylines, and "
            .. "the Mount Hyjal, Gelkis and Magram centaur quests show for both factions.",
        "Fixed an error when hovering the Quest Plan or Favorites button.",
    } },
    { version = "1.0.12", lines = {
        "You can now favorite a whole storyline, not just a single quest: click the star at the end "
            .. "of a storyline's row. Favorited storylines show up in your Favorites list under their "
            .. "zone, and you can click one to see its quests.",
        "The favorite stars are bigger, so they're easier to see and click.",
    } },
    { version = "1.0.10", lines = {
        "The book button in the World Map's quest list is now off by default, since it could cover "
            .. "the track checkbox. You can turn it back on in Options, under Map and minimap. The "
            .. "buttons in Questie's tracker and in quest details stay as they are.",
    } },
    { version = "1.0.9", lines = {
        "Favorites: click the star next to any quest to save it to your Favorites list (the "
            .. "Favorites button, next to Quest Plan) - including quests you haven't picked up yet.",
        "A small book button next to your quests opens that quest's storyline: in Questie's "
            .. "tracker, in the World Map quest log, and at the top of a quest's details.",
        "\"Follow my zone\" no longer switches zones you only fly over - it waits until you land.",
        "New quests for The Drowned City, Krol'dok Stronghold, Alcaz Prison and Blackmaw Hold.",
    } },
}
