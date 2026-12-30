-- BiS Tracker: where items come from. Data.lua has a line per source, "<code><side> <fields>,<items>,":
--   k token            a raid set's piece: comes from its token's source
--   d place npc        a boss or other creature of an instance
--   b place            several of an instance's bosses
--   t place            an instance's trash
--   o place object     a chest in an instance
--   i place            an instance; which of its bosses isn't known
--   q quest place      a quest's reward (place 0: none)
--   l place            a legendary questline
--   h                  the quests for the dungeon sets' upgrades (tier 0.5)
--   v npc place [faction standing]    sold, some only at a standing with a faction
--   r faction standing a faction's reward
--   c profession       crafted
--   p                  the PvP vendors
--   n place npc        a creature out in the world
--   z place [object]   something else in a zone, or a chest or the like there
--   e place            a holiday
--   w                  a world drop
--   x text             anything else, in words
-- side: A or H, when it is only there for the Alliance or the Horde. The best source comes first.
local _, ns = ...
local L = ns.L
local Data = ns.BisData

local Sources = {}
ns.BisSources = Sources

local KINDS = {
	k = { "token", "token" },
	d = { "drop", "place", "npc" },
	b = { "bosses", "place" },
	t = { "trash", "place" },
	o = { "chest", "place", "object" },
	i = { "instance", "place" },
	q = { "quest", "quest", "place" },
	l = { "questline", "place" },
	h = { "tierHalf" },
	v = { "vendor", "npc", "place", "faction", "standing" },
	r = { "reputation", "faction", "standing" },
	c = { "crafted", "profession" },
	p = { "pvp" },
	n = { "creature", "place", "npc" },
	z = { "zone", "place", "object" },
	e = { "event", "place" },
	w = { "world" },
	x = { "text" },
}

local known = {} -- [item ID] = its sources, once looked up

-- A line's source: { kind, and the fields of its kind; side, name and map (of its place) }.
local function Parse(line)
	local code, side, rest = line:match("^(%l)(%u?) ?([^,]*),")
	local shape = KINDS[code]
	if not shape then
		return nil
	end
	local source = { kind = shape[1], side = side ~= "" and side or nil }
	if source.kind == "text" then
		source.text = rest
		return source
	end
	local number = 1
	for word in rest:gmatch("%S+") do
		number = number + 1
		if shape[number] then
			source[shape[number]] = tonumber(word) or word
		end
	end
	local place = Data.PLACES[source.place]
	if place then
		source.name, source.map = place[1], place[2]
	end
	return source
end

local function Find(item)
	local key = "," .. item .. ","
	local mine = UnitFactionGroup("player") == "Horde" and "H" or "A"
	local list, others = {}, {}
	for _, line in ipairs(Data.SOURCES) do
		if line:find(key, 1, true) then
			local source = Parse(line)
			if source and source.kind == "token" then
				-- Where the token comes from, and which token it is.
				for _, from in ipairs(Sources.Of(source.token)) do
					local copy = { token = source.token }
					for field, value in pairs(from) do
						copy[field] = value
					end
					list[#list + 1] = copy
				end
			elseif source then
				local into = (source.side == nil or source.side == mine) and list or others
				into[#into + 1] = source
			end
		end
	end
	-- Only the other side has it: better than nothing.
	return #list > 0 and list or others
end

--- Where item `item` comes from, the best first: { { kind, ... } } ({}: not known).
function Sources.Of(item)
	if not known[item] then
		known[item] = Find(item)
	end
	return known[item]
end

local function NPCName(npc)
	return npc and Data.NPCS:match("\n" .. npc .. "=([^\n]+)") or nil
end

-- The quest's title, once the game has it (asked for here; QUEST_DATA_LOAD_RESULT says it came).
local asked = {}
local function QuestTitle(quest)
	if not (C_QuestLog and C_QuestLog.GetTitleForQuestID) then
		return nil
	end
	local ok, title = pcall(C_QuestLog.GetTitleForQuestID, quest)
	if ok and type(title) == "string" and title ~= "" then
		return title
	end
	if not asked[quest] and C_QuestLog.RequestLoadQuestByID then
		asked[quest] = true
		pcall(C_QuestLog.RequestLoadQuestByID, quest)
	end
	return nil
end

-- The parts there are, with a comma between.
local function Join(...)
	local parts = {}
	for index = 1, select("#", ...) do
		local part = select(index, ...)
		if part then
			parts[#parts + 1] = part
		end
	end
	return table.concat(parts, ", ")
end

local TEXTS = {
	drop = function(source)
		return Join(NPCName(source.npc), source.name)
	end,
	bosses = function(source)
		return Join(L.BIS_SEVERAL_BOSSES, source.name)
	end,
	trash = function(source)
		return Join(L.BIS_TRASH, source.name)
	end,
	chest = function(source)
		return Join(Data.OBJECTS[source.object], source.name)
	end,
	quest = function(source)
		local title = QuestTitle(source.quest)
		return Join(title and L.BIS_QUEST:format(title) or L.BIS_A_QUEST, source.name)
	end,
	questline = function(source)
		return Join(L.BIS_QUESTLINE, source.name)
	end,
	tierHalf = function()
		return L.BIS_TIER_HALF
	end,
	vendor = function(source)
		if source.faction then
			return Join(Data.FACTIONS[source.faction], source.standing)
		end
		return Join(NPCName(source.npc), source.name)
	end,
	reputation = function(source)
		return Join(Data.FACTIONS[source.faction], source.standing)
	end,
	crafted = function(source)
		return source.profession
	end,
	pvp = function()
		return L.BIS_PVP
	end,
	world = function()
		return L.BIS_WORLD_DROP
	end,
	text = function(source)
		return source.text
	end,
}
TEXTS.creature = TEXTS.drop
TEXTS.zone = TEXTS.chest

--- A source in words: "Kathris, Hyjal Summit".
function Sources.Text(source)
	local text = TEXTS[source.kind]
	return text and text(source) or source.name or ""
end

-- Trash with a drop of its own: Fel Steed, Razorfen Spearhide, Arugal's Voidwalker.
local TRASH = { [3864] = true, [4438] = true, [4627] = true }

--- The bosses and rares that drop something in the instance whose map is `map`: { [NPC ID] = name }.
function Sources.Bosses(map)
	local out = {}
	for _, line in ipairs(Data.SOURCES) do
		local place, npc = line:match("^d%u? (%d+) (%d+),")
		place, npc = Data.PLACES[tonumber(place)], tonumber(npc)
		if place and place[2] == map and not TRASH[npc] then
			out[npc] = NPCName(npc)
		end
	end
	return out
end

--- The source of item `item` in the instance whose map is `map`, or nil.
function Sources.In(item, map)
	for _, source in ipairs(Sources.Of(item)) do
		if source.map == map then
			return source
		end
	end
	return nil
end
