local ADDON_NAME, ns = ...

Storylines = ns -- global handle for other addons and /dump

ns.STATE_TODO, ns.STATE_ACTIVE, ns.STATE_READY, ns.STATE_DONE = 0, 1, 2, 3

ns.GROUP_NAMES = {
    [1] = "Eastern Kingdoms",
    [2] = "Kalimdor",
    [3] = "Dungeons & Raids",
    [4] = "Battlegrounds",
    [5] = "Class Quests",
    [6] = "Professions",
}

local CHAT_PREFIX = "|cff33ff99Storylines:|r "

local defaults = {
    -- Lists
    hideCompleted = false,
    showSide = true,
    autoZone = true,
    showIgnored = false,
    hideTrivial = false,     -- hide storylines whose quests are all gray (too low level)
    maxLevelsAbove = 0,      -- hide storylines starting more than this many levels above you (0 = off)
    sortBy = "level",        -- "level" | "name" | "progress"
    hideFinishedZones = false,
    completionist = false,   -- a zone is finished only once its side quests are done too
    showQuestIDs = false,
    treeView = true,         -- show where a storyline branches into separate lines
    showAllProfessions = false, -- list professions this character hasn't learned too
    -- Window (size and position are stored as db.size / db.position once changed)
    scale = 1,
    bgAlpha = 1,
    textSize = "normal",     -- "small" | "normal" | "large"
    detailsSide = "auto",    -- "auto" | "right" | "left"
    locked = false,
    escClose = true,
    -- Notifications
    announce = true,
    repWarnings = "both",    -- "both" | "chat" | "screen" | "off"
    completeSound = true,
    -- Map
    waypoints = "tomtom",    -- "tomtom" (TomTom when installed) | "map" (the game's map pin)
    mapLogButton = false,    -- book button in the World Map's quest list (can overlap its track checkbox)
    minimap = { angle = 215, hide = false },
    ignoredQuests = {},
    ignoredStories = {},
    collapsedGroups = { [3] = true, [4] = true },
    favorites = {},          -- questID -> true
    favoriteStories = {},    -- storyline key -> true
}

local function applyDefaults(db, src)
    for k, v in pairs(src) do
        if db[k] == nil then
            if type(v) == "table" then
                db[k] = {}
                applyDefaults(db[k], v)
            else
                db[k] = v
            end
        elseif type(v) == "table" and type(db[k]) == "table" then
            applyDefaults(db[k], v)
        end
    end
end

function ns:Print(msg)
    DEFAULT_CHAT_FRAME:AddMessage(CHAT_PREFIX .. msg)
end

--- Puts every setting back to its default; keeps the ignored lists and collapsed groups.
function ns:ResetSettings()
    local keep = { ignoredQuests = true, ignoredStories = true, collapsedGroups = true, favorites = true,
        favoriteStories = true }
    local minimapAngle = self.db.minimap and self.db.minimap.angle
    for k in pairs(self.db) do
        if not keep[k] then
            self.db[k] = nil
        end
    end
    applyDefaults(self.db, defaults)
    self.db.minimap.angle = minimapAngle or self.db.minimap.angle
end

function ns:ClearIgnored()
    wipe(self.db.ignoredQuests)
    wipe(self.db.ignoredStories)
    self:InvalidateProgress()
    if self.RefreshUI then
        self:RefreshUI(true)
    end
end

function ns:IsQuestFavorite(questID)
    return self.db.favorites[questID] and true or false
end

function ns:SetQuestFavorite(questID, favorite)
    self.db.favorites[questID] = favorite or nil
end

-- Storylines are stored by key (their lowest quest ID), which stays the same across data updates.
function ns:IsStoryFavorite(story)
    return (story and self.db.favoriteStories[story.key]) and true or false
end

function ns:SetStoryFavorite(story, favorite)
    self.db.favoriteStories[story.key] = favorite or nil
end

function ns:ClearFavorites()
    wipe(self.db.favorites)
    wipe(self.db.favoriteStories)
    if self.RefreshUI then
        self:RefreshUI(true)
    end
end

--- Every favorited storyline and quest still valid for this character, grouped by zone (zone-less
-- ones, e.g. a quest whose storyline isn't filed under a real zone, are grouped under a nil areaID).
-- @return list of { areaID, stories = { story }, quests = { questID, state, story } }, sorted by
--   zone name; each zone's storylines sorted by name
function ns:GetFavorites()
    local byZone, order = {}, {}
    local function groupFor(areaID)
        local group = byZone[areaID or false]
        if not group then
            group = { areaID = areaID, stories = {}, quests = {} }
            byZone[areaID or false] = group
            order[#order + 1] = group
        end
        return group
    end
    for key in pairs(self.db.favoriteStories) do
        local story = self.storyByKey[key]
        -- Same test as search: a storyline with no quests for this character (other faction,
        -- class or race) isn't listed.
        if story and select(2, self:GetStoryProgress(story)) > 0 then
            table.insert(groupFor(story.zone).stories, story)
        end
    end
    for questID in pairs(self.db.favorites) do
        local shown, state = self:ResolveStep(questID)
        if shown then
            local list = self.storiesByQuest[questID]
            local story = list and list[1]
            local areaID = (story and story.zone) or self.sideZoneByQuest[questID]
            table.insert(groupFor(areaID).quests, { questID = questID, state = state, story = story })
        end
    end
    for _, group in ipairs(order) do
        table.sort(group.stories, function(a, b) return a.name < b.name end)
    end
    table.sort(order, function(a, b)
        local an = a.areaID and self:GetZoneName(a.areaID) or "\255"
        local bn = b.areaID and self:GetZoneName(b.areaID) or "\255"
        return an < bn
    end)
    return order
end

---------------------------------------------------------------------------
-- Data index
---------------------------------------------------------------------------

ns.storiesByQuest = {} -- questID -> { story, ... }
ns.storyByKey = {}     -- story key (lowest quest ID) -> story
ns.sideZoneByQuest = {} -- side quest ID -> areaID it belongs to (for this character, see UpdatePlayerInfo)
local sideHomeZone = {}  -- side quest ID -> areaID it is filed under in the data
local sideClassZones = {} -- side quest ID -> { classFile -> class areaID listing it }
ns.areaByMap = {}      -- uiMapID -> areaID
ns.areaByName = {}     -- lower-case zone name -> areaID

local function stepIDs(step)
    if type(step) == "table" then
        return step
    end
    return { step }
end
ns.StepIDs = stepIDs

function ns:BuildIndex()
    for areaID, zone in pairs(self.Zones) do
        zone.id = areaID
        for i, raw in ipairs(zone.stories) do
            -- raw[3] is the name Horde players see when it differs (a storyline shared by both factions).
            -- raw[4] links the steps of a branching storyline (each step's prerequisite steps).
            local story = { name = raw[1], nameAlliance = raw[1], nameHorde = raw[3] or raw[1],
                            steps = raw[2], links = raw[4], zone = areaID, homeZone = areaID, classZones = {} }
            local key
            for _, step in ipairs(story.steps) do
                for _, questID in ipairs(stepIDs(step)) do
                    key = (not key or questID < key) and questID or key
                    local list = self.storiesByQuest[questID]
                    if not list then
                        list = {}
                        self.storiesByQuest[questID] = list
                    end
                    list[#list + 1] = story
                end
            end
            story.key = key
            zone.stories[i] = story
            self.storyByKey[key] = story
        end
        for _, step in ipairs(zone.side) do
            sideHomeZone[stepIDs(step)[1]] = areaID
            self.sideZoneByQuest[stepIDs(step)[1]] = areaID
        end
        if zone.uiMap and zone.uiMap > 0 then
            self.areaByMap[zone.uiMap] = areaID
        end
        self.areaByName[zone.name:lower()] = areaID
    end
    -- Storylines and side quests filed under another zone but picked up here (zone.also / zone.alsoSide)
    -- are listed in both places. Merge them into level order.
    local function firstLevel(step)
        local q = self.Quests[stepIDs(step)[1]]
        return q and q[2] or 0
    end
    for areaID, zone in pairs(self.Zones) do
        local all = {}
        for _, story in ipairs(zone.stories) do
            all[#all + 1] = story
        end
        for _, key in ipairs(zone.also or {}) do
            all[#all + 1] = self.storyByKey[key]
        end
        if zone.classFile then
            -- Quests for several classes are filed under one class and listed under the others.
            for _, story in ipairs(all) do
                story.classZones[zone.classFile] = areaID
            end
            for _, list in ipairs({ zone.side, zone.alsoSide or {} }) do
                for _, step in ipairs(list) do
                    local questID = stepIDs(step)[1]
                    sideClassZones[questID] = sideClassZones[questID] or {}
                    sideClassZones[questID][zone.classFile] = areaID
                end
            end
        end
        table.sort(all, function(a, b)
            local la, lb = firstLevel(a.steps[1]), firstLevel(b.steps[1])
            if la ~= lb then
                return la < lb
            end
            return a.key < b.key
        end)
        zone.allStories = all
        local side = {}
        for _, step in ipairs(zone.side) do
            side[#side + 1] = step
        end
        for _, step in ipairs(zone.alsoSide or {}) do
            side[#side + 1] = step
        end
        table.sort(side, function(a, b)
            local la, lb = firstLevel(a), firstLevel(b)
            if la ~= lb then
                return la < lb
            end
            return stepIDs(a)[1] < stepIDs(b)[1]
        end)
        zone.allSide = side
    end
end

-- Localized zone names (and their lookup) come from the client when available.
function ns:GetZoneName(areaID)
    local zone = self.Zones[areaID]
    if not zone then
        return "?"
    end
    if zone.localName == nil then
        zone.localName = false
        if zone.skill then
            -- Profession entries: the profession name in the client's language, when the client has it.
            local name = C_TradeSkillUI and C_TradeSkillUI.GetTradeSkillDisplayName
                and C_TradeSkillUI.GetTradeSkillDisplayName(zone.skill)
            zone.localName = (name and name ~= "") and name or false
        elseif zone.classFile then
            -- Class entries in the "Class Quests" group: the class name in the client's language.
            local names = (UnitSex and UnitSex("player") == 3 and LOCALIZED_CLASS_NAMES_FEMALE)
                or LOCALIZED_CLASS_NAMES_MALE
            zone.localName = names and names[zone.classFile] or false
        elseif zone.uiMap > 0 and C_Map and C_Map.GetMapInfo then
            local info = C_Map.GetMapInfo(zone.uiMap)
            if info and info.name and info.name ~= "" then
                zone.localName = info.name
                self.areaByName[info.name:lower()] = areaID
            end
        end
    end
    return zone.localName or zone.name
end

function ns:GetQuestName(questID)
    local title = C_QuestLog and C_QuestLog.GetTitleForQuestID and C_QuestLog.GetTitleForQuestID(questID)
    if title and title ~= "" then
        return title
    end
    local q = self.Quests[questID]
    return q and q[1] or ("Quest #" .. questID)
end

function ns:GetQuestLevel(questID)
    local q = self.Quests[questID]
    return q and q[2] or 0
end

---------------------------------------------------------------------------
-- Player / quest state
---------------------------------------------------------------------------

local playerFaction, playerRace, playerClassBit, playerClassFile
local completedCache = {}
local progressCache = {} -- story -> { done, total, started }; cleared whenever quest state may change

function ns:UpdatePlayerInfo()
    local faction = UnitFactionGroup("player")
    playerFaction = (faction == "Alliance" and 1) or (faction == "Horde" and 2) or 0
    playerRace = select(3, UnitRace("player"))
    local _, classFile, classID = UnitClass("player")
    playerClassBit = classID and 2 ^ (classID - 1) or nil
    playerClassFile = classFile
    -- Storylines shared by both factions are named after the quests this faction sees.
    -- Quests shared by several classes belong to this character's class entry, not to the class
    -- they happen to be filed under.
    local function home(filed, classZones)
        local zone = self.Zones[filed]
        if zone.classFile and zone.classFile ~= playerClassFile and classZones then
            return classZones[playerClassFile] or filed
        end
        return filed
    end
    for _, story in pairs(self.storyByKey) do
        story.name = (playerFaction == 2) and story.nameHorde or story.nameAlliance
        story.zone = home(story.homeZone, story.classZones)
    end
    for questID, filed in pairs(sideHomeZone) do
        self.sideZoneByQuest[questID] = home(filed, sideClassZones[questID])
    end
    self:InvalidateProgress()
end

--- Forget cached storyline progress. Call after anything that changes quest state or what is counted.
function ns:InvalidateProgress()
    wipe(progressCache)
end

function ns:IsQuestForPlayer(questID)
    local q = self.Quests[questID]
    if not q then
        return false
    end
    if not playerFaction then
        self:UpdatePlayerInfo()
    end
    if q[3] ~= 0 and playerFaction ~= 0 and q[3] ~= playerFaction then
        return false
    end
    -- Class quests (q[5] = class bitmask) only for those classes.
    local classes = q[5]
    if classes and playerClassBit and math.floor(classes / playerClassBit) % 2 == 0 then
        return false
    end
    -- Profession quests (q[6] = skill line) only for that profession, unless all are shown.
    if q[6] and not self:IsProfessionShown(q[6]) then
        return false
    end
    local races = q[4]
    if races and playerRace then
        for _, raceID in ipairs(races) do
            if raceID == playerRace then
                return true
            end
        end
        -- Restricted to other races. Only trust that for the original races (IDs 1-8); for
        -- races the data may number differently (e.g. Forever's new race) the faction check decides.
        return playerRace > 8
    end
    return true
end

function ns:IsQuestCompleted(questID)
    if completedCache[questID] then
        return true
    end
    local isCompleted
    if C_QuestLog and C_QuestLog.IsQuestFlaggedCompleted then
        isCompleted = C_QuestLog.IsQuestFlaggedCompleted(questID)
    elseif IsQuestFlaggedCompleted then
        isCompleted = IsQuestFlaggedCompleted(questID)
    end
    if isCompleted then
        completedCache[questID] = true
    end
    return isCompleted and true or false
end

function ns:IsOnQuest(questID)
    if C_QuestLog then
        if C_QuestLog.IsOnQuest then
            return C_QuestLog.IsOnQuest(questID)
        elseif C_QuestLog.GetLogIndexForQuestID then
            return C_QuestLog.GetLogIndexForQuestID(questID) ~= nil
        end
    end
    return false
end

function ns:IsQuestReadyForTurnIn(questID)
    if C_QuestLog and C_QuestLog.ReadyForTurnIn then
        return C_QuestLog.ReadyForTurnIn(questID)
    elseif C_QuestLog and C_QuestLog.IsComplete then
        return C_QuestLog.IsComplete(questID)
    end
    return false
end

function ns:IsQuestIgnored(questID)
    return self.db.ignoredQuests[questID] and true or false
end

function ns:IsStoryIgnored(story)
    return self.db.ignoredStories[story.key] and true or false
end

--- Resolves a story step for the current character.
-- @return questID to show (nil when the step is not available to this character), state
-- Starting zone of each original race: Human, Orc, Dwarf, Night Elf, Undead, Tauren, Gnome, Troll.
local RACE_START_ZONE = { 12, 14, 1, 141, 85, 215, 1, 14 }

--- Whether a quest is picked up in the character's starting zone (by race).
local function givenInStartZone(questID)
    local home = playerRace and RACE_START_ZONE[playerRace]
    local d = home and ns.QuestDetails and ns.QuestDetails[questID]
    if not d or not ns.GetGiver then
        return false
    end
    local _, _, area = ns:GetGiver(d[4], d[5])
    return area == home
end

function ns:ResolveStep(step)
    local shown, state, preferred = nil, nil, false
    local alternatives = type(step) == "table" and #step > 1
    for _, questID in ipairs(stepIDs(step)) do
        if self:IsQuestForPlayer(questID) then
            if self:IsQuestCompleted(questID) then
                return questID, self.STATE_DONE
            end
            if self:IsOnQuest(questID) then
                local s = self:IsQuestReadyForTurnIn(questID) and self.STATE_READY or self.STATE_ACTIVE
                if not state or s > state then
                    shown, state = questID, s
                end
            elseif not shown then
                shown, state = questID, self.STATE_TODO
                preferred = alternatives and givenInStartZone(questID)
            elseif state == self.STATE_TODO and not preferred and alternatives and givenInStartZone(questID) then
                -- Of several alternatives you could take (race or starting-zone variants), show the one
                -- from your own starting zone.
                shown, preferred = questID, true
            end
        end
    end
    return shown, state
end

--- How a storyline branches, for the tree view. Only the steps this character sees count: a hidden
-- step (another class's quest) is skipped over to its own prerequisites.
-- @return depth[stepIndex] (0 = not inside a branch), start[stepIndex] (true where a branch begins)
function ns:GetStoryTree(story)
    local links, steps = story.links, story.steps
    local visible = {}
    for i, step in ipairs(steps) do
        visible[i] = self:ResolveStep(step) ~= nil
    end
    local function linkedSteps(i)
        local link = links and links[i]
        if link == nil then
            link = i - 1 -- linear storyline: each step follows the one before
        end
        if type(link) == "table" then
            return link
        end
        return link > 0 and { link } or {}
    end
    local function visibleParents(i, out, seen)
        for _, j in ipairs(linkedSteps(i)) do
            if not seen[j] then
                seen[j] = true
                if visible[j] then
                    out[#out + 1] = j
                else
                    visibleParents(j, out, seen)
                end
            end
        end
        return out
    end
    local parents, children = {}, {}
    for i in ipairs(steps) do
        if visible[i] then
            parents[i] = visibleParents(i, {}, {})
            for _, j in ipairs(parents[i]) do
                children[j] = (children[j] or 0) + 1
            end
        end
    end
    local depth, start, rootSeen = {}, {}, false
    for i in ipairs(steps) do
        if visible[i] then
            local p = parents[i]
            if #p == 0 then
                -- A storyline can have several starting quests; each later one starts its own line.
                depth[i], start[i], rootSeen = 0, rootSeen, true
            elseif #p == 1 then
                local j = p[1]
                if children[j] > 1 then
                    depth[i], start[i] = math.min(depth[j] + 1, 4), true
                else
                    depth[i] = depth[j]
                end
            else
                -- Branches join again: back out to the level they split from.
                local low = math.huge
                for _, j in ipairs(p) do
                    low = math.min(low, depth[j])
                end
                depth[i] = math.max(0, low - 1)
            end
        end
    end
    return depth, start
end

--- Progress of a story for the current character.
-- @return done, total, started (true when a step is done or in the quest log)
function ns:GetStoryProgress(story)
    local cached = progressCache[story]
    if cached then
        return cached[1], cached[2], cached[3]
    end
    local done, total, started = 0, 0, false
    for _, step in ipairs(story.steps) do
        local questID, state = self:ResolveStep(step)
        if questID and not self:IsQuestIgnored(questID) then
            total = total + 1
            if state == self.STATE_DONE then
                done = done + 1
            end
            if state ~= self.STATE_TODO then
                started = true
            end
        end
    end
    progressCache[story] = { done, total, started }
    return done, total, started
end

function ns:SetQuestIgnored(questID, ignored)
    self.db.ignoredQuests[questID] = ignored or nil
    self:InvalidateProgress()
end

function ns:SetStoryIgnored(story, ignored)
    self.db.ignoredStories[story.key] = ignored or nil
    self:InvalidateProgress()
end

--- Whether a zone entry is shown to this character: everything except other classes' entries
-- in the "Class Quests" group.
function ns:IsZoneForPlayer(zone)
    if not playerFaction then
        self:UpdatePlayerInfo()
    end
    if zone.skill then
        return self:IsProfessionShown(zone.skill)
    end
    return not zone.classFile or zone.classFile == playerClassFile
end

---------------------------------------------------------------------------
-- Professions
---------------------------------------------------------------------------

local professionRanks = {}     -- skill line ID -> skill rank, for the professions this character has
local professionsKnown = false -- false when the client can't tell (then every profession is shown)

--- Reads the character's professions and their skill ranks.
function ns:UpdateProfessions()
    wipe(professionRanks)
    professionsKnown = false
    if GetProfessions and GetProfessionInfo then
        professionsKnown = true
        local indices = { GetProfessions() }
        for i = 1, 6 do
            if indices[i] then
                local _, _, rank, _, _, _, skillLine = GetProfessionInfo(indices[i])
                if skillLine then
                    professionRanks[skillLine] = rank or 0
                end
            end
        end
    elseif GetNumSkillLines and GetSkillLineInfo then
        -- Classic: skill lines by name (English, or the client's language via the zone names).
        local byName = {}
        for _, zone in pairs(self.Zones) do
            if zone.skill then
                byName[zone.name:lower()] = zone.skill
                byName[self:GetZoneName(zone.id):lower()] = zone.skill
            end
        end
        professionsKnown = true
        for i = 1, GetNumSkillLines() do
            local name, isHeader, _, rank = GetSkillLineInfo(i)
            local skill = name and not isHeader and byName[name:lower()]
            if skill then
                professionRanks[skill] = rank or 0
            end
        end
    end
    self:InvalidateProgress()
end

--- Skill rank in a profession: a number, or false if not learned, or nil if the client can't tell.
function ns:GetProfessionRank(skill)
    if not professionsKnown then
        return nil
    end
    return professionRanks[skill] or false
end

function ns:GetProfessionName(skill)
    return self:GetZoneName(300000 + skill)
end

function ns:IsProfessionShown(skill)
    return self.db.showAllProfessions or self:GetProfessionRank(skill) ~= false
end

--- Stories of a zone that apply to the current character (faction, race, class), in display order.
function ns:GetZoneStories(areaID, includeIgnored)
    local list = {}
    local zone = self.Zones[areaID]
    if not zone or not self:IsZoneForPlayer(zone) then
        return list
    end
    for _, story in ipairs(zone.allStories) do
        local _, total = self:GetStoryProgress(story)
        if total > 0 and (includeIgnored or not self:IsStoryIgnored(story)) and self:StartsHereForPlayer(zone, story) then
            list[#list + 1] = story
        end
    end
    return list
end

--- A storyline listed in a zone only because it is picked up there (zone.alsoVia) is shown there only
-- to characters who start it with one of the quests picked up there: the quest shown for them in its
-- step (e.g. the variant from their own starting zone of a "pick one" step).
function ns:StartsHereForPlayer(zone, story)
    local via = zone.alsoVia and zone.alsoVia[story.key]
    if not via then
        return true
    end
    for _, step in ipairs(story.steps) do
        local shown = self:ResolveStep(step)
        if shown then
            for _, questID in ipairs(via) do
                if questID == shown then
                    return true
                end
            end
        end
    end
    return false
end

--- Side quests (quests that are not part of a chain) of a zone for the current character, including
-- the ones filed under another zone (e.g. a dungeon) but picked up here.
-- @return list of { questID, state, homeZone (areaID when filed under another zone) }
function ns:GetZoneSideQuests(areaID)
    local list = {}
    local zone = self.Zones[areaID]
    if not zone or not self:IsZoneForPlayer(zone) then
        return list
    end
    for _, step in ipairs(zone.allSide) do
        local questID, state = self:ResolveStep(step)
        if questID then
            local home = self.sideZoneByQuest[stepIDs(step)[1]]
            list[#list + 1] = { questID = questID, state = state, homeZone = home ~= areaID and home or nil }
        end
    end
    return list
end

--- @return storiesDone, storiesTotal, sideDone, sideTotal
function ns:GetZoneProgress(areaID)
    local storiesDone, storiesTotal = 0, 0
    for _, story in ipairs(self:GetZoneStories(areaID)) do
        local done, total = self:GetStoryProgress(story)
        storiesTotal = storiesTotal + 1
        if done == total then
            storiesDone = storiesDone + 1
        end
    end
    local sideDone, sideTotal = 0, 0
    for _, side in ipairs(self:GetZoneSideQuests(areaID)) do
        if not self:IsQuestIgnored(side.questID) then
            sideTotal = sideTotal + 1
            if side.state == self.STATE_DONE then
                sideDone = sideDone + 1
            end
        end
    end
    return storiesDone, storiesTotal, sideDone, sideTotal
end

--- Whether a zone counts as finished (green, hidden by "Hide finished zones"): every storyline done,
-- and with the Completionist option every side quest too. A zone with only side quests is finished
-- once those are done.
function ns:IsZoneComplete(done, total, sideDone, sideTotal)
    if total == 0 then
        return sideTotal > 0 and sideDone == sideTotal
    end
    return done == total and (sideDone == sideTotal or not self.db.completionist)
end

function ns:GetStoryLevelRange(story)
    local low, high
    for _, step in ipairs(story.steps) do
        local questID = self:ResolveStep(step)
        local level = questID and self:GetQuestLevel(questID)
        if level and level > 0 then
            low = (not low or level < low) and level or low
            high = (not high or level > high) and level or high
        end
    end
    return low, high
end

---------------------------------------------------------------------------
-- Current zone
---------------------------------------------------------------------------

function ns:FindAreaForMap(mapID)
    local guard = 0
    while mapID and mapID > 0 and guard < 10 do
        local areaID = self.areaByMap[mapID]
        if areaID then
            return areaID
        end
        local info = C_Map and C_Map.GetMapInfo and C_Map.GetMapInfo(mapID)
        mapID = info and info.parentMapID
        guard = guard + 1
    end
end

function ns:FindAreaByName(name)
    if not name or name == "" then
        return nil
    end
    if not self.localNamesLoaded then
        self.localNamesLoaded = true
        for areaID in pairs(self.Zones) do
            self:GetZoneName(areaID)
        end
    end
    name = name:lower()
    if self.areaByName[name] then
        return self.areaByName[name]
    end
    -- Otherwise accept an unambiguous start of a zone name ("westf" -> Westfall).
    -- @return areaID, or nil plus the matching zone names when the name is ambiguous
    local found, matches = nil, {}
    for zoneName, areaID in pairs(self.areaByName) do
        if zoneName:sub(1, #name) == name and not matches[areaID] then
            matches[areaID] = true
            found = found and -1 or areaID
        end
    end
    if found ~= -1 then
        return found
    end
    local names = {}
    for areaID in pairs(matches) do
        names[#names + 1] = self:GetZoneName(areaID)
    end
    table.sort(names)
    return nil, names
end

function ns:GetCurrentArea()
    local inInstance = IsInInstance and IsInInstance()
    if inInstance then
        local instanceName = GetInstanceInfo()
        local areaID = self:FindAreaByName(instanceName) or self:FindAreaByName(GetRealZoneText())
        if areaID then
            return areaID
        end
    end
    local mapID = C_Map and C_Map.GetBestMapForUnit and C_Map.GetBestMapForUnit("player")
    return self:FindAreaForMap(mapID) or self:FindAreaByName(GetRealZoneText())
end

---------------------------------------------------------------------------
-- Quest tracker button: a small button next to each tracked quest (where
-- addons like Spoken add their own) that opens its storyline here. It's a
-- separate button rather than a hook on the quest's own click, so it never
-- changes what clicking the quest itself does, and needs no option.
--
-- Three places to find rows in, since players commonly replace Blizzard's
-- tracker with Questie's own, and Spoken puts a button in the Quest Log too:
-- - Blizzard's default tracker (ObjectiveTrackerFrame): no title-line API
--   we could find on this client, so rows are matched by their own title
--   text against the player's quest log instead. The frame and its title
--   text are standard Blizzard UI.
-- - The Blizzard Quest Log / World Map quest list (QuestMapFrame, or
--   QuestLogFrame on older clients): same title-matching scan, different
--   root frame - same row shape either way.
-- - Questie's tracker: a separate frame tree (Questie_BaseFrame), not a
--   child of ObjectiveTrackerFrame, so the text-matching scan never finds
--   it. Its quest rows are the globals linePool1, linePool2, ... (one
--   per visible line, reused as the tracker redraws) with the questID
--   already on line.Quest.Id when line.mode == "quest" - no text matching
--   needed there.
---------------------------------------------------------------------------

-- Gap from the title text to our button. A row-geometry-based placement (anchored from the whole
-- panel's own right edge, to land clear of an addon's icons regardless of each row's own title
-- length) was tried here and on Questie's tracker, and made both worse, not better - back to this
-- simpler, if imperfect, placement. See commit history.
local ROW_BUTTON_GAP = 30

local trackerButtons = setmetatable({}, { __mode = "k" }) -- quest row frame -> button

local function onTrackerButtonClick(button)
    ns:OpenQuestInStorylines(button.questID)
end

local function onTrackerButtonEnter(button)
    GameTooltip:SetOwner(button, "ANCHOR_LEFT")
    GameTooltip:SetText("Open in Storylines")
    GameTooltip:Show()
end

--- Gets (creating if needed) the small button for a quest row.
local function getTrackerButton(row)
    local button = trackerButtons[row]
    if not button then
        button = CreateFrame("Button", nil, row)
        button:SetSize(14, 14)
        -- A book icon, not an arrow/triangle shape: those read as a second play button next to
        -- addons like Spoken that already put one on the same row.
        button:SetNormalTexture("Interface\\Icons\\INV_Misc_Book_09")
        button:SetHighlightTexture("Interface\\Buttons\\UI-Common-MouseHilight", "ADD")
        button:SetScript("OnClick", onTrackerButtonClick)
        button:SetScript("OnEnter", onTrackerButtonEnter)
        button:SetScript("OnLeave", GameTooltip_Hide)
        trackerButtons[row] = button
    end
    return button
end

--- The player's tracked quests' own title text (as the tracker itself shows it, stripped of the
-- "[level]" prefix), lower-cased and mapped to questID. Rebuilt on every scan since the log changes.
local function trackedTitles()
    local map = {}
    for _, entry in ipairs(ns:GetMyQuestLog()) do
        local name = ns:GetQuestName(entry.questID)
        if name then
            map[name:lower()] = entry.questID
        end
    end
    return map
end

local liveRows = {} -- quest row frames matched on the current scan

--- A Blizzard quest log row's own "track" checkbox, if it has one: a CheckButton child (the
-- map's quest log), or a texture region named like "...Check" (the classic quest log's tracked
-- mark). Read off the row itself rather than assumed at some offset, since its position is what
-- our button needs to stay clear of.
local function findRowCheck(row)
    -- Two levels: on this client the map's quest log row has no CheckButton directly on it
    -- (confirmed with /stl trackerdebug), only a plain Frame and a Button - the checkbox may be
    -- inside that Frame.
    local function search(f, depth)
        local ok, kids = pcall(function() return { f:GetChildren() } end)
        if not ok then
            return nil
        end
        for _, c in ipairs(kids) do
            local okType, kind = pcall(c.GetObjectType, c)
            if okType and kind == "CheckButton" then
                return c
            end
        end
        if depth < 2 then
            for _, c in ipairs(kids) do
                local found = search(c, depth + 1)
                if found then
                    return found
                end
            end
        end
    end
    local found = search(row, 1)
    if found then
        return found
    end
    local okRegions, regions = pcall(function() return { row:GetRegions() } end)
    if okRegions then
        for _, r in ipairs(regions) do
            local okName, name = pcall(r.GetName, r)
            if okName and type(name) == "string" and name:lower():find("check") then
                return r
            end
        end
    end
end

--- Recursively scans a frame tree for FontString regions whose text matches a tracked quest's
-- title (see trackedTitles), and places our button on whichever frame shows it (its regions
-- include that title, so that frame is the quest's own row). Used for both the Blizzard tracker
-- and the Blizzard Quest Log / World Map quest list - different frames, same row shape.
-- exclude (optional): a set of frames to recurse into but never place a button on directly -
-- Questie's own tracker rows, already handled (and better placed) by updateQuestieTrackerButtons;
-- without this, this blind text scan could also match one of those rows (reachable from
-- WorldMapFrame when Questie docks its tracker there) under this same frame reference, leaving a
-- second, stale button on it that never gets updated past this scan's own placement.
-- @return stats { regions = text regions seen, matched = how many matched a tracked quest,
--   matches = { {name = matched frame's own global name or nil, quest = its quest's name}, ... },
--   capped to 20 } - matched/matches aren't needed by normal callers, only by /stl trackerdebug
--   to see where a scan finds the wrong rows (or the right ones in the wrong place).
-- opts (optional): { exclude = (see above), underRow = true to place the button just below the
-- matched row's right end when it has no checkbox to go under - for the map's quest log, where
-- the row only spans its title line, so that's on the objective line below, where the checkbox
-- column is clear. }
local function scanFrameForTitles(root, titles, opts, depth, stats)
    local exclude = opts and opts.exclude
    depth = depth or 0
    stats = stats or { regions = 0, matched = 0, matches = {} }
    if not root then
        return stats
    end
    if depth > 6 then
        stats.depthLimited = true
        return stats
    end
    -- "subtree": skip this frame and everything under it (the quest details view, which has its
    -- own dedicated button - see updateQuestDetailsButton); true: don't place a button directly
    -- on this frame, but still look under it (Questie's own tracker rows).
    if exclude and exclude[root] == "subtree" then
        return stats
    end
    if root.GetRegions and not (exclude and exclude[root]) then
        local ok, regions = pcall(function() return { root:GetRegions() } end)
        if ok then
            for _, r in ipairs(regions) do
                if r.GetText then
                    local ok2, text = pcall(r.GetText, r)
                    if ok2 and text and text ~= "" then
                        stats.regions = stats.regions + 1
                        local stripped = text:match("^%[[%d%+%-]+%]%s*(.*)$") or text
                        local questID = titles[stripped:lower()]
                        if questID then
                            stats.matched = stats.matched + 1
                            if #stats.matches < 20 then
                                local ok3, name = pcall(root.GetName, root)
                                stats.matches[#stats.matches + 1] = { name = ok3 and name or nil,
                                    quest = ns:GetQuestName(questID) }
                            end
                            stats.firstRow = stats.firstRow or root
                            local button = getTrackerButton(root)
                            button.questID = questID
                            button:ClearAllPoints()
                            -- Under the row's own track checkbox when it has one (the map's quest
                            -- log): the space after the title is where Spoken's play button and
                            -- the quest type tag ("(Dungeon)") go, so any gap from the title lands
                            -- on one of them. Below the checkbox, on the objective line, is clear.
                            local check = findRowCheck(root)
                            if check then
                                button:SetPoint("TOP", check, "BOTTOM", 0, -1)
                            elseif opts and opts.underRow then
                                button:SetPoint("TOPRIGHT", root, "BOTTOMRIGHT", -2, -1)
                            else
                                button:SetPoint("LEFT", r, "RIGHT", ROW_BUTTON_GAP, 0)
                            end
                            button:Show()
                            liveRows[root] = true
                        end
                    end
                end
            end
        end
    end
    if root.GetChildren then
        local ok, kids = pcall(function() return { root:GetChildren() } end)
        if ok then
            for _, c in ipairs(kids) do
                scanFrameForTitles(c, titles, opts, depth + 1, stats)
            end
        end
    end
    return stats
end

--- Scans Questie's own tracker line pool (globals linePool1, linePool2, ...; see
-- Modules/Tracker/LinePool/TrackerLine.lua and TrackerLinePool.lua in Questie's source) for quest
-- title lines. Each one already carries its questID (line.Quest.Id), so this needs no text
-- matching at all.
--
-- No Questie_BaseFrame gate: Questie reparents these same lines elsewhere while the World Map is
-- open (its "quest list near the map" is this same tracker, docked differently, not a separate
-- one), so Questie_BaseFrame:IsVisible() isn't reliably true there even though the lines are.
-- Each line's own visibility is checked instead; with Questie not loaded, the loop just finds no
-- linePool1 and exits immediately, so skipping the gate costs nothing worth gating for.
-- @return a set of every row frame this placed a button on, so the generic scan below (shared
-- with Blizzard's own tracker and Quest Log, scanned unconditionally even when Questie is loaded,
-- since it also covers content Questie doesn't draw, like the quest log's own detail/description
-- view) knows to recurse into them but never place its own, separate button directly on one.
local function updateQuestieTrackerButtons()
    local questieRows = {}
    local i = 1
    while true do
        local line = _G["linePool" .. i]
        if not line then
            break
        end
        if line.mode == "quest" and line.Quest and line.Quest.Id and line.label and line:IsVisible() then
            questieRows[line] = true
            local button = getTrackerButton(line)
            button.questID = line.Quest.Id
            button:ClearAllPoints()
            -- Anchored to the quest's own objective sub-line ("- 0/1 ...", "- Ready for
            -- turn-in", ...) instead of the title: every screenshot so far shows that line with
            -- plenty of empty space after it, unlike the title line, which shares its row with
            -- Questie's own icons (play button, quest type tag, checkmark) at a position that
            -- doesn't move a flat gap out of the way reliably (tried and reverted; see commit
            -- history, along with a geometry-based placement that made things worse still).
            -- The objective line for this quest is simply the next pool entry: Questie draws
            -- a quest's own objective(s) immediately after its title, before the next quest's.
            -- Falls back to the title line itself when there isn't one (no objectives shown, or
            -- this is the last line in the pool).
            local nextLine = _G["linePool" .. (i + 1)]
            local anchor = (nextLine and nextLine.mode == "objective" and nextLine.label) or line.label
            -- Dropped a little below the objective line's own text, not level with it: the
            -- checkmark (and the type tag) reach down into that row too, not just the title row.
            button:SetPoint("TOPLEFT", anchor, "RIGHT", 6, -8)
            button:Show()
            liveRows[line] = true
        end
        i = i + 1
    end
    return questieRows
end

--- The quest log's details view (one quest's full text, with a "Back" button): its own frame, if
-- this client has one, and its Back button. The Back button is looked up by name first, then by
-- its text, since where it lives inside the details frame has moved between client versions.
local function findQuestDetails()
    local details = QuestMapFrame and QuestMapFrame.DetailsFrame
    if not details then
        return nil
    end
    local back = details.BackButton or (details.BackFrame and details.BackFrame.BackButton)
    if not back then
        local label = BACK or "Back"
        local function search(f, depth)
            if depth > 3 or back then
                return
            end
            local ok, kids = pcall(function() return { f:GetChildren() } end)
            if not ok then
                return
            end
            for _, c in ipairs(kids) do
                local okText, text = pcall(c.GetText, c)
                if okText and text == label then
                    back = c
                    return
                end
                search(c, depth + 1)
            end
        end
        search(details, 0)
    end
    return details, back
end

--- The quest the details view is showing.
local function detailsQuestID(details)
    local questID = C_QuestLog and C_QuestLog.GetSelectedQuest and C_QuestLog.GetSelectedQuest()
    if questID and questID > 0 then
        return questID
    end
    if details.questID then
        return details.questID
    end
    local index = GetQuestLogSelection and GetQuestLogSelection()
    local info = index and index > 0 and C_QuestLog and C_QuestLog.GetInfo and C_QuestLog.GetInfo(index)
    return info and info.questID
end

--- A button in the details view's own top row, right after "Back" - the row where addons like
-- Spoken put their own buttons for that quest. Its own placement rather than the generic text
-- scan's: that scan stops 6 frames deep, and the details text sits deeper than that inside the
-- map, so it never reached the title there at all.
-- @return the details frame while it's shown (for the generic scan to skip entirely), or nil
local function updateQuestDetailsButton()
    local details, back = findQuestDetails()
    if not (details and back and details:IsVisible()) then
        return nil
    end
    local questID = detailsQuestID(details)
    if questID then
        local button = getTrackerButton(details)
        button.questID = questID
        button:SetSize(18, 18)
        button:ClearAllPoints()
        button:SetPoint("LEFT", back, "RIGHT", 8, 0)
        button:Show()
        liveRows[details] = true
    end
    return details
end

--- Hides any button whose row wasn't matched on the latest scan (the quest is no longer tracked,
-- the window closed, or a tracker rebuilt its rows).
local function updateTrackerButtons()
    wipe(liveRows)
    -- Run first: the generic scan below is told its rows (see scanFrameForTitles's exclude
    -- param), so it never places a second, separate button directly on one of them - it can
    -- still reach a row Questie's own scan missed (not a "quest" line, or not visible) by
    -- recursing past it, same as any other frame.
    local questieRows = updateQuestieTrackerButtons()
    local details = updateQuestDetailsButton()
    if details then
        questieRows[details] = "subtree"
    end
    local titles = trackedTitles()
    if next(titles) then
        if ObjectiveTrackerFrame and ObjectiveTrackerFrame:IsVisible() then
            scanFrameForTitles(ObjectiveTrackerFrame, titles, { exclude = questieRows })
        end
        -- Off by default (option "mapLogButton"): on some clients the button still overlaps the
        -- quest list's track checkbox. Questie's tracker and the details view above aren't
        -- affected - only this generic scan of the map's quest list is.
        local mapOpts = { exclude = questieRows, underRow = true }
        local mapLog = ns.db and ns.db.mapLogButton
        -- WorldMapFrame rather than QuestMapFrame/QuestLogFrame specifically: whatever draws the
        -- quest list next to the map (Blizzard's own, or an addon's reparented into it) should be
        -- a descendant of it either way, and it's the one name that's been standard across every
        -- client era. Scanned in addition to, not instead of, the more specific frames below, in
        -- case either turns out not to be a descendant of it on this client after all. Also
        -- covers content Questie doesn't draw at all, like the quest log's own detail/description
        -- view, so this always runs, Questie loaded or not.
        if mapLog and WorldMapFrame and WorldMapFrame:IsVisible() then
            scanFrameForTitles(WorldMapFrame, titles, mapOpts)
        end
        local questLog = QuestMapFrame or QuestLogFrame
        if mapLog and questLog and questLog:IsVisible() then
            scanFrameForTitles(questLog, titles, mapOpts)
        end
    end
    for row, button in pairs(trackerButtons) do
        if not liveRows[row] then
            button:Hide()
        end
    end
end

local trackerTicker
--- Starts polling both trackers for our buttons' placement. Needs no hook into any specific
-- tracker function (neither exposes one we could find): a periodic scan works off the tracker
-- frames alone. Tried again on PLAYER_LOGIN in case neither tracker frame is there yet.
local function hookQuestTracker()
    if not trackerTicker and C_Timer and C_Timer.NewTicker then
        trackerTicker = C_Timer.NewTicker(1, updateTrackerButtons)
    end
end
hookQuestTracker()

---------------------------------------------------------------------------
-- Quest plan: what to do with your current quest log
---------------------------------------------------------------------------

--- The player's real quest log, tagged with the in-game zone header each quest is filed under.
-- @return list of { questID, zoneName }
function ns:GetMyQuestLog()
    local list = {}
    if not (C_QuestLog and C_QuestLog.GetNumQuestLogEntries and C_QuestLog.GetInfo) then
        return list
    end
    local zoneName
    for i = 1, C_QuestLog.GetNumQuestLogEntries() do
        local info = C_QuestLog.GetInfo(i)
        if info then
            if info.isHeader then
                zoneName = info.title
            elseif info.questID and info.questID > 0 then
                list[#list + 1] = { questID = info.questID, zoneName = zoneName }
            end
        end
    end
    return list
end

--- Available quests in a zone that aren't already in `exclude`, sorted by level and capped to a
-- handful, for "while you're there, you could also grab".
local function zoneSuggestions(areaID, exclude)
    local out = {}
    local function consider(questID, state)
        if questID and state == ns.STATE_TODO and not exclude[questID] and not ns:IsQuestIgnored(questID)
            and ns:GetQuestAvailability(questID) == "available" then
            out[#out + 1] = { questID = questID, state = state }
        end
    end
    for _, story in ipairs(ns:GetZoneStories(areaID)) do
        for _, step in ipairs(story.steps) do
            consider(ns:ResolveStep(step))
        end
    end
    for _, side in ipairs(ns:GetZoneSideQuests(areaID)) do
        consider(side.questID, side.state)
    end
    table.sort(out, function(a, b) return ns:GetQuestLevel(a.questID) < ns:GetQuestLevel(b.questID) end)
    while #out > 5 do
        table.remove(out)
    end
    return out
end

--- Groups the current quest log by zone, ready-to-turn-in quests pulled out first, and zones
-- sorted by how many of your quests are there (the biggest cluster is the most efficient place to
-- go next). Each resolved zone also lists a few quests you haven't picked up yet but could, for
-- "while you're there".
-- @return { ready = { {questID, zoneName} }, zones = { {areaID, name, quests = {{questID,state}},
--   suggestions = {{questID,state}}} }, totalQuests, totalZones }
function ns:BuildQuestPlan()
    local byZone, order, total = {}, {}, 0
    local ready = {}
    for _, entry in ipairs(self:GetMyQuestLog()) do
        total = total + 1
        local state = self:IsQuestReadyForTurnIn(entry.questID) and self.STATE_READY or self.STATE_ACTIVE
        local areaID = entry.zoneName and self:FindAreaByName(entry.zoneName)
        local key = areaID or entry.zoneName or "?"
        local bucket = byZone[key]
        if not bucket then
            bucket = { areaID = areaID, name = areaID and self:GetZoneName(areaID) or entry.zoneName or "Unknown",
                       quests = {}, exclude = {} }
            byZone[key] = bucket
            order[#order + 1] = bucket
        end
        bucket.quests[#bucket.quests + 1] = { questID = entry.questID, state = state }
        bucket.exclude[entry.questID] = true
        if state == self.STATE_READY then
            ready[#ready + 1] = { questID = entry.questID, zoneName = bucket.name, areaID = bucket.areaID }
        end
    end
    for _, bucket in ipairs(order) do
        bucket.suggestions = bucket.areaID and zoneSuggestions(bucket.areaID, bucket.exclude) or {}
        bucket.exclude = nil
    end
    table.sort(order, function(a, b) return #a.quests > #b.quests end)
    table.sort(ready, function(a, b)
        if a.zoneName ~= b.zoneName then
            return a.zoneName < b.zoneName
        end
        return a.questID < b.questID
    end)
    return { ready = ready, zones = order, totalQuests = total, totalZones = #order }
end

---------------------------------------------------------------------------
-- Announcements
---------------------------------------------------------------------------

local function storyLink(story)
    return "|cffffd100" .. story.name .. "|r"
end

function ns:OnQuestTurnedIn(questID)
    completedCache[questID] = true
    self:InvalidateProgress()
    local stories = self.storiesByQuest[questID]
    if not stories or not self:IsQuestForPlayer(questID) then
        return
    end
    for _, story in ipairs(stories) do
        if not self:IsStoryIgnored(story) then
            local done, total = self:GetStoryProgress(story)
            local complete = total > 0 and done == total
            if complete and self.db.completeSound and PlaySound and SOUNDKIT and SOUNDKIT.IG_QUEST_LIST_COMPLETE then
                PlaySound(SOUNDKIT.IG_QUEST_LIST_COMPLETE)
            end
            if self.db.announce and complete then
                self:Print(("Storyline complete: %s (%s)"):format(storyLink(story), self:GetZoneName(story.zone)))
                local zoneDone, zoneTotal = self:GetZoneProgress(story.zone)
                if zoneTotal > 0 and zoneDone == zoneTotal then
                    self:Print(("All %d storylines of %s are complete!"):format(zoneTotal, self:GetZoneName(story.zone)))
                end
            elseif self.db.announce and total > 0 then
                self:Print(("Storyline progress: %s %d/%d"):format(storyLink(story), done, total))
            end
        end
    end
end

---------------------------------------------------------------------------
-- Events
---------------------------------------------------------------------------

local events = CreateFrame("Frame")
events:RegisterEvent("ADDON_LOADED")
events:RegisterEvent("PLAYER_LOGIN")
events:RegisterEvent("QUEST_TURNED_IN")
events:RegisterEvent("QUEST_ACCEPTED")
events:RegisterEvent("QUEST_REMOVED")
events:RegisterEvent("QUEST_LOG_UPDATE")
events:RegisterEvent("ZONE_CHANGED_NEW_AREA")
events:RegisterEvent("PLAYER_ENTERING_WORLD")
events:RegisterEvent("PLAYER_LEVEL_UP") -- difficulty colors and XP depend on the level
events:RegisterEvent("GOSSIP_SHOW")       -- talking to a quest giver: warn about reputation-locked quests
events:RegisterEvent("QUEST_GREETING")
events:RegisterEvent("UPDATE_FACTION")    -- reputation changes can unlock quests
events:RegisterEvent("SKILL_LINES_CHANGED") -- learning or leveling a profession

local refreshPending = false
local function requestRefresh()
    if refreshPending or not ns.RefreshUI then
        return
    end
    refreshPending = true
    C_Timer.After(0.3, function()
        refreshPending = false
        ns:RefreshUI(true)
    end)
end
ns.RequestRefresh = requestRefresh

---------------------------------------------------------------------------
-- What's new: a one-time popup when the addon updates, summarizing new
-- features in plain language (see Data/WhatsNew.lua) - not CHANGELOG.md's
-- more technical wording.
---------------------------------------------------------------------------

StaticPopupDialogs["STORYLINES_WHATS_NEW"] = {
    button1 = OKAY or "Okay",
    timeout = 0,
    whileDead = true,
    hideOnEscape = true,
    showAlert = true,
}

--- Shows what changed since the player last saw this (by version, not CHANGELOG.md), once per
-- update. Does nothing on a brand new install (nothing to compare to) or if nothing changed.
function ns:CheckWhatsNew()
    local getMetadata = (C_AddOns and C_AddOns.GetAddOnMetadata) or GetAddOnMetadata
    local version = getMetadata and getMetadata(ADDON_NAME, "Version")
    local history = ns.WhatsNew
    if not version or not history or not history[1] then
        return
    end
    local last = self.db.lastSeenVersion
    local isUpgrade = last and last ~= version
    -- An existing install (saved settings already exist) from before lastSeenVersion existed at
    -- all: an upgrade too, just one we can't place in the history, same as an old, unrecognized
    -- version below.
    local isUntrackedExisting = not last and not self.isFreshInstall
    if isUpgrade or isUntrackedExisting then
        local lines, foundLast = {}, false
        if isUpgrade then
            for _, entry in ipairs(history) do
                if entry.version == last then
                    foundLast = true
                    break
                end
                for _, line in ipairs(entry.lines) do
                    lines[#lines + 1] = "- " .. line
                end
            end
        end
        if not foundLast then
            -- Old/unrecognized version, or untracked existing install: just the latest entry.
            wipe(lines)
            for _, line in ipairs(history[1].lines) do
                lines[#lines + 1] = "- " .. line
            end
        end
        if #lines > 0 then
            local popup = StaticPopupDialogs["STORYLINES_WHATS_NEW"]
            popup.text = ("Storylines %s - what's new:\n\n%s"):format(version, table.concat(lines, "\n"))
            StaticPopup_Show("STORYLINES_WHATS_NEW")
        end
    end
    self.db.lastSeenVersion = version
end

events:SetScript("OnEvent", function(_, event, arg1)
    if event == "ADDON_LOADED" then
        if arg1 == ADDON_NAME then
            -- A genuinely new install (nothing saved yet) vs. an existing one that simply
            -- predates some newer field (e.g. lastSeenVersion, added for ns:CheckWhatsNew) -
            -- checked before applyDefaults fills either kind in the same way.
            ns.isFreshInstall = not StorylinesDB or not next(StorylinesDB)
            StorylinesDB = StorylinesDB or {}
            -- Reputation warnings used to be on/off.
            if type(StorylinesDB.repWarnings) == "boolean" then
                StorylinesDB.repWarnings = StorylinesDB.repWarnings and "both" or "off"
            end
            applyDefaults(StorylinesDB, defaults)
            ns.db = StorylinesDB
            ns:BuildIndex()
        end
    elseif event == "PLAYER_LOGIN" then
        ns:UpdatePlayerInfo()
        ns:UpdateProfessions()
        if ns.InitMinimapButton then
            ns:InitMinimapButton()
        end
        hookQuestTracker()
        ns:CheckWhatsNew()
    elseif event == "QUEST_TURNED_IN" then
        ns:OnQuestTurnedIn(arg1)
        ns:CheckFollowUpReputation(arg1)
        requestRefresh()
    elseif event == "SKILL_LINES_CHANGED" then
        ns:UpdateProfessions()
        requestRefresh()
    elseif event == "GOSSIP_SHOW" or event == "QUEST_GREETING" then
        ns:CheckQuestGiverReputation()
    elseif event == "ZONE_CHANGED_NEW_AREA" or event == "PLAYER_ENTERING_WORLD" then
        if ns.OnZoneChanged then
            ns:OnZoneChanged()
        end
    else
        -- QUEST_ACCEPTED / QUEST_REMOVED / QUEST_LOG_UPDATE / PLAYER_LEVEL_UP / UPDATE_FACTION
        ns:InvalidateProgress()
        requestRefresh()
    end
end)

---------------------------------------------------------------------------
-- Slash commands
---------------------------------------------------------------------------

--- Opens a zone by (partial) name. Returns false when nothing matched and quiet is set.
local function showZone(name, quiet)
    local areaID, candidates = ns:FindAreaByName(name)
    if areaID then
        ns:ShowUI(areaID)
    elseif candidates then
        ns:Print("Which zone? " .. table.concat(candidates, ", "))
    elseif quiet then
        return false
    else
        ns:Print("Unknown zone: " .. name)
    end
    return true
end

local function slashHandler(msg)
    msg = strtrim(msg or "")
    local cmd, rest = msg:match("^(%S*)%s*(.-)$")
    cmd = (cmd or ""):lower()
    if cmd == "" then
        ns:ToggleUI()
    elseif cmd == "minimap" then
        ns.db.minimap.hide = not ns.db.minimap.hide
        ns:UpdateMinimapButton()
        ns:Print("Minimap button " .. (ns.db.minimap.hide and "hidden." or "shown."))
    elseif cmd == "announce" then
        ns.db.announce = not ns.db.announce
        ns:Print("Chat announcements " .. (ns.db.announce and "enabled." or "disabled."))
    elseif cmd == "repwarn" then
        ns.db.repWarnings = (ns.db.repWarnings == "off") and "both" or "off"
        ns:Print("Reputation warnings " .. (ns.db.repWarnings ~= "off" and "enabled." or "disabled."))
    elseif cmd == "reset" then
        ns:ClearIgnored()
        ns:Print("All ignored quests and storylines were restored.")
    elseif cmd == "trackerdebug" then
        local function frameInfo(name)
            local f = _G[name]
            if not f then
                return name .. ": doesn't exist"
            end
            local ok, visible = pcall(f.IsVisible, f)
            return name .. ": exists, " .. (ok and (visible and "visible" or "hidden") or "IsVisible errored")
        end
        ns:Print("Tracker button diagnostics:")
        ns:Print(frameInfo("ObjectiveTrackerFrame"))
        ns:Print(frameInfo("WorldMapFrame"))
        ns:Print(frameInfo("QuestMapFrame"))
        ns:Print(frameInfo("QuestLogFrame"))
        ns:Print(frameInfo("Questie_BaseFrame"))
        ns:Print("linePool1: " .. (_G.linePool1 and "exists" or "doesn't exist"))
        local details, back = findQuestDetails()
        if details then
            local okShown, shown = pcall(details.IsVisible, details)
            ns:Print(("Quest details view: exists, %s; Back button %s; quest shown: %s"):format(
                (okShown and shown) and "visible" or "hidden", back and "found" or "NOT found",
                tostring(detailsQuestID(details))))
        else
            ns:Print("Quest details view: QuestMapFrame.DetailsFrame doesn't exist")
        end
        local titles = trackedTitles()
        local known = 0
        for _ in pairs(titles) do
            known = known + 1
        end
        ns:Print(("Tracked quest titles known: %d"):format(known))
        if WorldMapFrame and WorldMapFrame:IsVisible() and known > 0 then
            local stats = scanFrameForTitles(WorldMapFrame, titles, { underRow = true })
            ns:Print(("WorldMapFrame scan: %d text regions seen, %d matched a tracked quest%s"):format(
                stats.regions, stats.matched, stats.depthLimited and " (stopped early, 6 levels deep)" or ""))
            for i, m in ipairs(stats.matches) do
                ns:Print(("  %d. %s -> %s"):format(i, m.name or "<unnamed frame>", m.quest))
                if i >= 8 then
                    break
                end
            end
            -- What the first matched row is made of, so a placement that still misses can be
            -- fixed from what's actually there instead of another guess.
            local row = stats.firstRow
            if row then
                local check = findRowCheck(row)
                local okW, w = pcall(row.GetWidth, row)
                local okH, h = pcall(row.GetHeight, row)
                ns:Print(("First matched row: %sx%s, track checkbox %s"):format(
                    okW and math.floor((w or 0) + 0.5) or "?", okH and math.floor((h or 0) + 0.5) or "?",
                    check and "found" or "NOT found"))
                local function describe(o)
                    local okType, kind = pcall(o.GetObjectType, o)
                    local okName, name = pcall(o.GetName, o)
                    local okText, text = pcall(function() return o.GetText and o:GetText() end)
                    local okShown, shown = pcall(o.IsShown, o)
                    return ("%s %s%s%s"):format(okType and tostring(kind) or "?",
                        okName and name or "<unnamed>", (okShown and not shown) and " (hidden)" or "",
                        (okText and type(text) == "string" and text ~= "") and (" %q"):format(text:sub(1, 25)) or "")
                end
                local okKids, kids = pcall(function() return { row:GetChildren() } end)
                for n, c in ipairs(okKids and kids or {}) do
                    ns:Print("  child: " .. describe(c))
                    local okGrand, grand = pcall(function() return { c:GetChildren() } end)
                    for g, gc in ipairs(okGrand and grand or {}) do
                        ns:Print("    grandchild: " .. describe(gc))
                        if g >= 4 then
                            break
                        end
                    end
                    if n >= 8 then
                        break
                    end
                end
                local okRegions, regions = pcall(function() return { row:GetRegions() } end)
                for n, r in ipairs(okRegions and regions or {}) do
                    ns:Print("  region: " .. describe(r))
                    if n >= 8 then
                        break
                    end
                end
            end
        elseif known == 0 then
            ns:Print("No tracked quests to match against - track at least one quest first.")
        else
            ns:Print("WorldMapFrame isn't visible right now - open the map's quest list, then run this again.")
        end
        -- Checks the one assumption the Questie-tracker placement relies on: that a quest's own
        -- objective line is simply the next pool entry. Prints a sample of "quest" lines and what
        -- actually follows them, since that's held for some views (the floating tracker) but
        -- apparently not others (a bigger, multi-zone list) - this says which, instead of guessing.
        local shown = 0
        local i = 1
        while shown < 10 do
            local line = _G["linePool" .. i]
            if not line then
                break
            end
            if line.mode == "quest" and line.Quest and line:IsVisible() then
                local nextLine = _G["linePool" .. (i + 1)]
                local nextDesc
                if not nextLine then
                    nextDesc = "<no such line>"
                else
                    local ok, text = pcall(nextLine.label and nextLine.label.GetText, nextLine.label)
                    nextDesc = ("mode=%s, shown=%s, text=%q"):format(tostring(nextLine.mode),
                        tostring(nextLine:IsVisible()), (ok and text) and text:sub(1, 40) or "<none>")
                end
                ns:Print(("linePool%d (quest %d) -> linePool%d: %s"):format(i, line.Quest.Id, i + 1, nextDesc))
                shown = shown + 1
            end
            i = i + 1
        end
    elseif cmd == "options" or cmd == "config" or cmd == "settings" then
        ns:OpenOptions()
    elseif cmd == "zone" or cmd == "z" then
        showZone(rest)
    elseif cmd == "find" or cmd == "search" then
        ns:Search(rest)
    elseif cmd == "help" then
        ns:Print("Commands:")
        ns:Print("/storylines - toggle the window")
        ns:Print("/storylines zone <name> - show a zone (e.g. /stl zone westfall, or just /stl westf)")
        ns:Print("/storylines find <name> - find zones, dungeons, storylines and quests by name")
        ns:Print("/storylines options - open the settings")
        ns:Print("/storylines minimap - show/hide the minimap button")
        ns:Print("/storylines announce - toggle chat messages when you finish a storyline step")
        ns:Print("/storylines repwarn - toggle warnings when your reputation is too low for a quest")
        ns:Print("/storylines reset - restore all ignored quests and storylines")
    elseif not showZone(msg, true) then
        ns:Print("Unknown command. Type /storylines help")
    end
end

SLASH_STORYLINES1 = "/storylines"
SLASH_STORYLINES2 = "/stl"
SlashCmdList.STORYLINES = slashHandler
