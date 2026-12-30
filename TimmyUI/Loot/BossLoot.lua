-- Boss loot reminder (/grey > Loot): in a dungeon or a raid, every boss that still has something for you is named
-- on screen ("Loot: Baron Rivendare") until you have taken it.
--
-- What a corpse has for you is the game's to say: UNIT_LOOT tells as it changes, CanLootUnit when asked. So a boss
-- with nothing for you is never named, and one you left something on (your bags were full) stays, with how much.
-- Which corpses are a boss's: the creatures of a fight the game says was won (ENCOUNTER_END), and the instance's
-- bosses and rares in the BiS Tracker's data; when neither knows any, whatever got something for you just as the
-- fight was won. Some bosses' loot is in a chest (CHESTS), which the game says nothing about: that is named until
-- you have opened it, or someone else got something out of it. Should the game tell of no corpse at all, a boss is
-- named until you have looted something of its.
--
-- The sound comes, and the names flash, once you move on without the loot: 30 seconds after the kill and as later
-- fights end, a minute apart at least. Leaving the instance says what you left behind; back in the same one within
-- the hour its names show again, as after a /reload. A click on a name hides it for good.
local _, ns = ...
local L = ns.L
local Feed = ns.Feed

local BossLoot = {}
ns.BossLoot = BossLoot

local WIDTH, ROW, ICON, GAP = 320, 26, 20, 6
local TEXT_SIZE = 18
local MAX_ROWS = 5
local BAG = "Interface\\Icons\\INV_Misc_Bag_10"
local AROUND = 3 -- seconds before a fight was won from which what got loot can be its boss
local SETTLE = 5 -- seconds after it by when the game has told of its corpses
local FIRST = 30 -- seconds after a kill before the first sound
local AGAIN = 60 -- seconds between two sounds
local LOOK_AGAIN = 2 -- seconds after the loot window closed on something before asking whether it is still there
local KEEP = 60 * 60 -- seconds what is left in an instance is remembered
local BEHIND = 60 -- seconds the names of what you left behind stay after leaving
local SAMPLE = 8 -- seconds the Test button's sample shows
local MAX_NOTES = 300

-- The fights whose loot is in a chest: the encounter's ID -> the chest's object ID and name, and the boss its items
-- are under in the BiS Tracker's data (none: they are under the chest itself).
local CHESTS = {
	[243] = { 169243, "Chest of The Seven" }, -- The Seven, Blackrock Depths
	[368] = { 179564, "Gordok Tribute" }, -- King Gordok, Dire Maul
	[2791] = { 161495, "Secret Safe" }, -- The Vault, Blackrock Depths
	[3348] = { 673725, "Dreambound Cache", 250078 }, -- Nythus the Dreambound, Hyjal Summit
	[3487] = { 665113, "Del'lynar's Effects", 259911 }, -- Del'lynar Songwood, The Barrow Deeps
	[3490] = { 651023, "Cache of the Warden", 259912 }, -- Sonya Darkhallow, The Barrow Deeps
	[3758] = { 181074, "Arena Spoils", 16059 }, -- Theldren, Blackrock Depths
	[3760] = { 181083, "Sothos and Jarien's Heirlooms", 16102 }, -- Jarien and Sothos, Stratholme
}

local anchor, font, flash
local rows = {}
local saved = {} -- TimmyUIDB.bossLootLeft: each character's `state`
-- The instance you're in, or were in last: { map, name, copy (its number in its creatures' GUIDs), at (when you
-- were last in it), entries = { { key (a corpse's GUID; "object:ID", "fight:ID"), name, at, left (how many items you
-- left on it), object and npc (a chest's), any (whatever is looted next of that fight) } }, hidden = { [key] = true }
-- (clicked away) }.
local state
local inside = false
local bosses = {} -- [NPC ID] = name: this instance's, in the BiS Tracker's data
local units = {} -- [NPC ID] = name: the creatures of the fights won here
local corpses = {} -- [GUID] = { npc, at, has }: those here that have, or had, something for you
local closed = {} -- [GUID] = true: you opened it and nothing is left that you can take, until the game says more came
local window -- the loot window on screen: { sources = { [GUID] = true }, slots = { [slot] = { guid, mine } }, filled }
local heard = false -- the game has told of a corpse since you logged in
local compare = false -- back in an instance: the next GUID tells whether it is still the same one
local ghost = false -- you left as a ghost: what you left behind is said if you don't come back
local soundAt -- GetTime() of the last one
local behind -- the names of what you left behind, while they show
local sample = 0 -- the Test button's sample: the current one's number while it shows, else 0
local samples = 0

local function Plain(value, kind)
	if issecretvalue and issecretvalue(value) or type(value) ~= kind then
		return nil
	end
	return value
end

local function On()
	return ns.db.bossLoot == true
end

-- What a GUID is of ("Creature", "GameObject"), its ID, and the number of the instance it is in.
local function Parse(guid)
	local kind, copy, id = guid:match("^(%a+)%-%d+%-%d+%-%d+%-(%d+)%-(%d+)%-")
	return kind, tonumber(id), copy
end

-- Whether the game says corpse `guid` has something for you; nil when it doesn't know it (too far away, or a chest).
local function HasLoot(guid)
	if CanLootUnit and Parse(guid) then
		local ok, has = pcall(CanLootUnit, guid)
		if ok then
			return Plain(has, "boolean")
		end
	end
	return nil
end

-- What the game reported, for looking into after a raid: a test build's saved data only (ns.VERSION such as
-- "0.1.22-dev"). No players in it.
local function Note(text, ...)
	local notes = TimmyUIDB and TimmyUIDB.bossLootNotes
	if notes then
		notes[#notes + 1] = date("%m-%d %H:%M:%S ") .. text:format(...)
		if #notes > MAX_NOTES then
			table.remove(notes, 1)
		end
	end
end

------------------------------------------------------------------------------
-- On screen

-- The lines to show: { { text, entry } }.
local function Lines()
	local lines = {}
	if sample > 0 then
		for _, name in ipairs(L.SAMPLE_BOSSES) do
			lines[#lines + 1] = { text = L.BOSS_LOOT_LINE:format(name) }
		end
	elseif inside then
		for _, entry in ipairs(state.entries) do
			local name = entry.left and L.BOSS_LOOT_ITEMS:format(entry.name, entry.left) or entry.name
			lines[#lines + 1] = { text = L.BOSS_LOOT_LINE:format(name), entry = entry }
		end
	else
		for _, name in ipairs(behind or {}) do
			lines[#lines + 1] = { text = L.BOSS_LOOT_BEHIND_LINE:format(name) }
		end
	end
	local more = #lines - MAX_ROWS + 1
	if more > 1 then
		for index = #lines, MAX_ROWS, -1 do
			lines[index] = nil
		end
		lines[MAX_ROWS] = { text = L.BOSS_LOOT_MORE:format(more) }
	end
	return lines
end

local Refresh

local function Remove(entry)
	for index, each in ipairs(state.entries) do
		if each == entry then
			table.remove(state.entries, index)
			break
		end
	end
	Refresh()
end

local function NewRow(index)
	local row = CreateFrame("Button", nil, anchor)
	row:SetHeight(ROW)
	row:SetPoint("TOP", anchor, "TOP", 0, -(index - 1) * ROW)
	row:RegisterForClicks("LeftButtonUp")
	row.icon = row:CreateTexture(nil, "ARTWORK")
	row.icon:SetSize(ICON, ICON)
	row.icon:SetPoint("LEFT", row, "LEFT", 0, 0)
	row.icon:SetTexture(BAG)
	row.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
	row.text = row:CreateFontString(nil, "OVERLAY")
	row.text:SetFontObject(font)
	row.text:SetPoint("LEFT", row.icon, "RIGHT", GAP, 0)
	row.text:SetWordWrap(false)
	row:SetScript("OnClick", function(self)
		if self.entry then
			state.hidden[self.entry.key] = true
			GameTooltip:Hide()
			Remove(self.entry)
		end
	end)
	row:SetScript("OnEnter", function(self)
		if self.entry then
			GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
			GameTooltip:SetText(self.entry.name, 1, 1, 1)
			GameTooltip:AddLine(L.BOSS_LOOT_HIDE)
			GameTooltip:Show()
		end
	end)
	row:SetScript("OnLeave", GameTooltip_Hide)
	row:Hide()
	return row
end

function Refresh()
	if not anchor then
		return
	end
	local lines = Lines()
	for index = 1, math.max(#lines, #rows) do
		local line = lines[index]
		if line and not rows[index] then
			rows[index] = NewRow(index)
		end
		local row = rows[index]
		row.entry = line and line.entry
		if line then
			row.text:SetText(line.text)
			row:SetWidth(ICON + GAP + row.text:GetStringWidth())
		end
		row:EnableMouse(row.entry ~= nil)
		row:SetShown(line ~= nil)
	end
end

local function Alert()
	if ns.db.bossLootSound ~= "none" then
		ns.Sounds.Play(ns.db.bossLootSound)
	end
	flash:Stop()
	flash:Play()
end

------------------------------------------------------------------------------
-- What is left to loot

local function Find(key)
	for _, entry in ipairs(state and state.entries or {}) do
		if entry.key == key then
			return entry
		end
	end
	return nil
end

-- You moved on without it: the sound, unless you're fighting (then as that ends).
local function Remind()
	if not (On() and inside and #state.entries > 0) or InCombatLockdown() then
		return
	end
	local now = GetTime()
	if not soundAt or now - soundAt >= AGAIN then
		soundAt = now
		Alert()
	end
end

-- Names something to loot. `fields`: an entry's own.
local function Add(key, name, fields)
	if state.hidden[key] or Find(key) then
		return
	end
	local entry = fields or {}
	entry.key, entry.name, entry.at = key, name, time()
	state.entries[#state.entries + 1] = entry
	C_Timer.After(FIRST, function()
		if Find(key) == entry then
			Note("30 s later still there: %s, has loot: %s", name, tostring(HasLoot(key)))
			Remind()
		end
	end)
	Refresh()
end

-- A corpse's name: the game's when it tells, else the fight's or the data's.
local function NameOf(guid, npc)
	local name
	if UnitNameFromGUID then
		local ok, said = pcall(UnitNameFromGUID, guid)
		name = ok and Plain(said, "string") or nil
	end
	return name and name ~= "" and name or units[npc] or bosses[npc]
end

local function AddCorpse(guid, name)
	local corpse = corpses[guid]
	if corpse.has and not closed[guid] then
		Add(guid, name or NameOf(guid, corpse.npc))
	end
end

-- The corpses `matches` says are meant, in the order they got something for you.
local function Corpses(matches)
	local found = {}
	for guid, corpse in pairs(corpses) do
		if matches(corpse) then
			found[#found + 1] = guid
		end
	end
	table.sort(found, function(a, b)
		if corpses[a].at ~= corpses[b].at then
			return corpses[a].at < corpses[b].at
		end
		return a < b
	end)
	return found
end

-- Forgets the corpses and fights of an instance (another one, or another copy of it, was entered).
local function Forget()
	units, corpses, closed = {}, {}, {}
end

-- UNIT_LOOT: corpse `guid` has something for you now, or nothing any more.
local function OnLoot(guid, has)
	guid, has = Plain(guid, "string"), Plain(has, "boolean")
	if not guid or has == nil then
		return
	end
	heard = true
	if not (On() and inside) then
		return
	end
	local kind, npc, copy = Parse(guid)
	if kind ~= "Creature" and kind ~= "Vehicle" then
		return
	end
	if compare then
		compare = false
		if state.copy and state.copy ~= copy then
			-- The instance was reset meanwhile.
			state.entries, state.hidden = {}, {}
			Forget()
			Refresh()
		end
	end
	state.copy = copy
	corpses[guid] = corpses[guid] or { npc = npc, at = GetTime() }
	corpses[guid].has = has
	local boss = units[npc] or bosses[npc]
	if boss then
		Note("corpse %d %s: %s, asked: %s", npc, boss, tostring(has), tostring(HasLoot(guid)))
	end
	if has then
		if boss then
			AddCorpse(guid)
		end
		return
	end
	closed[guid] = nil
	local entry = Find(guid)
	-- When the game can't say on asking, it has only lost sight of the corpse.
	if entry and (HasLoot(guid) ~= nil or not CanLootUnit) then
		Remove(entry)
	end
end

-- A moment after a fight was won, when the game has told of none of its corpses.
local function Settle(id, name, fight, chest)
	local known = Corpses(function(corpse)
		return fight.units[corpse.npc] or bosses[corpse.npc] and corpse.at >= fight.at - AROUND
	end)
	if #known > 0 then
		return
	end
	local near = Corpses(function(corpse)
		return corpse.has and corpse.at >= fight.at - AROUND
	end)
	Note("%s: no corpse of its own for you, %d others, chest: %s", name, #near, tostring(chest ~= nil))
	for _, guid in ipairs(near) do
		AddCorpse(guid, name)
	end
	if #near == 0 and not chest and not heard then
		Add("fight:" .. id, name, { any = true })
	end
end

-- ENCOUNTER_END; `members`: the fight's creatures, { creatureID, creatureName }.
local function OnFight(id, name, _, _, success, members)
	id = Plain(id, "number")
	if not (On() and inside and id and success == 1) then
		return
	end
	name = Plain(name, "string") or L.BOSS_LOOT_A_BOSS
	local fight = { at = GetTime(), units = {} }
	local ids = {}
	for _, member in ipairs(Plain(members, "table") or {}) do
		local npc = type(member) == "table" and Plain(member.creatureID, "number")
		if npc then
			fight.units[npc] = true
			units[npc] = Plain(member.creatureName, "string") or name
			ids[#ids + 1] = npc
		end
	end
	Note("won %d %s, creatures: %s", id, name, table.concat(ids, " "))
	local own = Corpses(function(corpse)
		return fight.units[corpse.npc]
	end)
	for _, guid in ipairs(own) do
		AddCorpse(guid)
	end
	local chest = CHESTS[id]
	if chest then
		Add("object:" .. chest[1], chest[2], { object = chest[1], npc = chest[3] })
	end
	local here = state
	C_Timer.After(SETTLE, function()
		if On() and inside and state == here then
			Settle(id, name, fight, chest)
		end
	end)
end

------------------------------------------------------------------------------
-- Looting

-- The master looter can hand out what is locked for everyone else.
local function MasterLooter()
	return ns.LootSession ~= nil and ns.LootSession.IsMasterLooter() == true
end

-- LOOT_READY and LOOT_OPENED: what is in the window, and what it is on.
local function OnWindow(_, fromItem)
	if not (On() and inside) or Plain(fromItem, "boolean") then
		window = nil -- a bag's or a lockbox's
		return
	end
	window = window or { sources = {} }
	window.slots = {}
	local master = MasterLooter()
	for slot = 1, Plain(GetNumLootItems(), "number") or 0 do
		local ok, guid = pcall(GetLootSourceInfo, slot)
		guid = ok and Plain(guid, "string") or nil
		if guid then
			window.sources[guid] = true
		end
		if Plain(GetLootSlotType(slot), "number") ~= 0 then
			local locked = select(6, GetLootSlotInfo(slot))
			window.slots[slot] = { guid = guid, mine = master or Plain(locked, "boolean") ~= true }
			window.filled = true
		end
	end
end

-- Whether what window `on` is open on, GUID `guid`, is what `entry` names.
local function Matches(entry, guid)
	if entry.key == guid then
		return true
	end
	local kind, id = Parse(guid)
	if entry.object then
		return kind == "GameObject" and id == entry.object
	end
	return entry.any and (kind == "Creature" or kind == "Vehicle") and (units[id] ~= nil or bosses[id] ~= nil)
end

-- Whether loot window `on` is on what `entry` names; without anything from the game about that, on the last thing
-- named that the game wouldn't tell about either.
local function IsOn(on, entry)
	for guid in pairs(on.sources) do
		if Matches(entry, guid) then
			return true, guid
		end
	end
	return next(on.sources) == nil
		and on.filled == true
		and (entry.object or entry.any) ~= nil
		and entry == state.entries[#state.entries]
end

-- LOOT_CLOSED: named no longer, or with how much you left.
local function OnClosed()
	local on = window
	window = nil
	if not (on and On() and inside) then
		return
	end
	local left = {} -- [GUID, or false for no source] = items still there that you could take
	for _, slot in pairs(on.slots) do
		if slot.mine then
			left[slot.guid or false] = (left[slot.guid or false] or 0) + 1
		end
	end
	for guid in pairs(on.sources) do
		if not left[guid] then
			closed[guid] = true
		end
	end
	local looted = {}
	for _, entry in ipairs(state.entries) do
		local mine, guid = IsOn(on, entry)
		if mine then
			entry.left = left[guid or false]
			looted[#looted + 1] = entry
		end
	end
	for _, entry in ipairs(looted) do
		Note("looted %s, left: %d", entry.name, entry.left or 0)
		if not entry.left then
			Remove(entry)
		else
			C_Timer.After(LOOK_AGAIN, function()
				if inside and Find(entry.key) == entry and HasLoot(entry.key) == false then
					Remove(entry)
				end
			end)
		end
	end
	Refresh()
end

-- Someone got item `item`, or it is being rolled for: a chest it comes from has been opened, and there is nothing
-- more in it for you to fetch (unless you opened it yourself and left something).
local function OnItem(item)
	if not (On() and inside and ns.BisSources) then
		return
	end
	for index = #state.entries, 1, -1 do
		local entry = state.entries[index]
		if entry.object and not entry.left and not (window and IsOn(window, entry)) then
			local source = ns.BisSources.Of(item)[1]
			if source and (source.object == entry.object or entry.npc and source.npc == entry.npc) then
				Note("%s opened by someone else (item %d)", entry.name, item)
				Remove(entry)
			end
		end
	end
end

local function OnItemText(text)
	for item in (Plain(text, "string") or ""):gmatch("|Hitem:(%d+)") do
		OnItem(tonumber(item))
	end
end

------------------------------------------------------------------------------
-- Coming and going

local function Save()
	local guid = Plain(UnitGUID("player"), "string")
	if guid then
		saved[guid] = state
	end
end

-- Says what you left in the instance you were in, on screen for a minute and in chat.
local function LeftBehind()
	ghost = false
	local names = {}
	for index, entry in ipairs(state.entries) do
		names[index] = entry.name
	end
	Note("left %s with: %s", state.name, table.concat(names, ", "))
	ns.Print(L.BOSS_LOOT_BEHIND:format(state.name, table.concat(names, ", ")))
	behind = names
	Alert()
	C_Timer.After(BEHIND, function()
		if behind == names then
			behind = nil
			Refresh()
		end
	end)
end

local function Leave()
	inside, window = false, nil
	if #state.entries > 0 then
		if UnitIsDeadOrGhost("player") == true then
			ghost = true
		else
			LeftBehind()
		end
	end
end

local function Enter(map)
	inside, ghost, behind = true, false, nil
	local same = state and state.map == map and time() - state.at < KEEP
	if not same then
		local name = Plain((GetInstanceInfo()), "string") or ""
		state = { map = map, name = name, at = time(), entries = {}, hidden = {} }
		Forget()
	end
	compare = same
	bosses = ns.BisSources and ns.BisSources.Bosses(map) or {}
	Save()
end

-- After each loading screen, and as the setting changes.
local function Arrive()
	local kind, map
	if On() then
		kind, map = ns.GroupInstance()
	end
	if inside and not (kind and state.map == map) then
		if On() then
			Leave()
		else
			inside = false
		end
	end
	if kind and not inside then
		Enter(map)
	end
	Refresh()
end

-- Alive again outside: you didn't come back for it.
local function OnAlive()
	if ghost and not inside and UnitIsDeadOrGhost("player") ~= true then
		LeftBehind()
		Refresh()
	end
end

-- "X has been reset": nothing is left there.
local resetPattern
local function OnSystemMessage(text)
	if inside or not state then
		return
	end
	resetPattern = resetPattern or ns.FormatPattern(_G.INSTANCE_RESET_SUCCESS or "%s has been reset.")
	text = Plain(text, "string")
	if text and resetPattern and text:match(resetPattern) == state.name then
		state, behind, ghost = nil, nil, false
		Save()
		Refresh()
	end
end

------------------------------------------------------------------------------

--- TimmyUIDB.bossLootLeft, checked (ns.InitDB): each character's instance and what is left in it, for an hour.
function BossLoot.Load(db)
	local clean = {}
	for guid, raw in pairs(type(db.bossLootLeft) == "table" and db.bossLootLeft or {}) do
		local fine = type(guid) == "string" and type(raw) == "table" and type(raw.entries) == "table"
		if fine and type(raw.map) == "number" and type(raw.at) == "number" and time() - raw.at < KEEP then
			local kept = {
				map = raw.map,
				name = type(raw.name) == "string" and raw.name or "",
				copy = type(raw.copy) == "string" and raw.copy or nil,
				at = raw.at,
				entries = {},
				hidden = {},
			}
			for key in pairs(type(raw.hidden) == "table" and raw.hidden or {}) do
				kept.hidden[key] = type(key) == "string" and true or nil
			end
			for _, entry in ipairs(raw.entries) do
				if type(entry) == "table" and type(entry.key) == "string" and type(entry.name) == "string" then
					kept.entries[#kept.entries + 1] = {
						key = entry.key,
						name = entry.name,
						at = type(entry.at) == "number" and entry.at or raw.at,
						left = type(entry.left) == "number" and entry.left or nil,
						object = type(entry.object) == "number" and entry.object or nil,
						npc = type(entry.npc) == "number" and entry.npc or nil,
						any = entry.any == true or nil,
					}
				end
			end
			clean[guid] = kept
		end
	end
	db.bossLootLeft = clean
	saved = clean
	local release = type(ns.VERSION) == "string" and ns.VERSION:match("^v?%d+%.%d+%.%d+$")
	db.bossLootNotes = not release and (type(db.bossLootNotes) == "table" and db.bossLootNotes or {}) or nil
end

--- The Test button and /grey test: two sample bosses, with the sound.
function BossLoot.Test()
	samples = samples + 1
	sample = samples
	local mine = samples
	Refresh()
	Alert()
	C_Timer.After(SAMPLE, function()
		if sample == mine then
			sample = 0
			Refresh()
		end
	end)
end

function BossLoot.ResetPosition()
	Feed.ResetFramePosition(anchor, "bossLootX", "bossLootY")
end

--- For tests: the lines on screen, and each one's row.
function BossLoot.Shown()
	local texts, shown = {}, {}
	for _, row in ipairs(rows) do
		if row:IsShown() then
			texts[#texts + 1] = row.text:GetText()
			shown[#shown + 1] = row
		end
	end
	return texts, shown, anchor
end

local function ApplyFont()
	ns.Fonts.Set(font, TEXT_SIZE, "OUTLINE")
end

-- The names blink twice.
local function NewFlash()
	local group = anchor:CreateAnimationGroup()
	for step = 1, 4 do
		local fade = group:CreateAnimation("Alpha")
		fade:SetOrder(step)
		fade:SetDuration(0.25)
		fade:SetFromAlpha(step % 2 == 1 and 1 or 0.2)
		fade:SetToAlpha(step % 2 == 1 and 0.2 or 1)
	end
	return group
end

function BossLoot.Init()
	font = CreateFont("TimmyUIBossLootFont")
	ApplyFont()
	anchor = CreateFrame("Frame", "TimmyUIBossLoot", UIParent)
	anchor:SetFrameStrata("HIGH")
	anchor:SetSize(WIDTH, ROW)
	anchor:SetMovable(true)
	anchor:SetClampedToScreen(true)
	anchor:SetDontSavePosition(true)
	Feed.PlaceFrame(anchor, "bossLootX", "bossLootY")
	flash = NewFlash()

	local box = ns.Mover.Add({
		target = anchor,
		label = L.OPTION_BOSS_LOOT,
		xKey = "bossLootX",
		yKey = "bossLootY",
		layout = function(mover)
			mover:SetSize(WIDTH, 2 * ROW)
			mover:ClearAllPoints()
			mover:SetPoint("TOP", anchor, "TOP", 0, 0)
		end,
		enabled = On,
	})
	for index, name in ipairs(L.SAMPLE_BOSSES) do
		local text = box:CreateFontString(nil, "OVERLAY")
		text:SetFontObject(font)
		text:SetPoint("TOP", box, "TOP", 0, -(index - 1) * ROW - 4)
		text:SetText(L.BOSS_LOOT_LINE:format(name))
	end
	ns.Mover.Update()

	local guid = Plain(UnitGUID("player"), "string")
	state = guid and saved[guid] or nil

	ns.RegisterEvent("UNIT_LOOT", OnLoot)
	ns.RegisterEvent("ENCOUNTER_END", OnFight)
	ns.RegisterEvent("LOOT_READY", OnWindow)
	ns.RegisterEvent("LOOT_OPENED", OnWindow)
	ns.RegisterEvent("LOOT_SLOT_CLEARED", function(slot)
		if window then
			window.slots[slot] = nil
		end
	end)
	ns.RegisterEvent("LOOT_CLOSED", OnClosed)
	ns.RegisterEvent("CHAT_MSG_LOOT", OnItemText)
	ns.RegisterEvent("START_LOOT_ROLL", function(roll)
		if GetLootRollItemLink then
			OnItemText(GetLootRollItemLink(roll))
		end
	end)
	ns.RegisterEvent("PLAYER_REGEN_ENABLED", function()
		for _, entry in ipairs(inside and state.entries or {}) do
			if time() - entry.at >= FIRST then
				Remind()
				break
			end
		end
	end)
	ns.RegisterEvent("PLAYER_ENTERING_WORLD", function()
		ApplyFont()
		Arrive()
	end)
	-- Before every loading screen, a /reload and logging out.
	ns.RegisterEvent("PLAYER_LEAVING_WORLD", function()
		if inside then
			state.at = time()
		end
	end)
	ns.RegisterEvent("PLAYER_ALIVE", OnAlive)
	ns.RegisterEvent("PLAYER_UNGHOST", OnAlive)
	ns.RegisterEvent("CHAT_MSG_SYSTEM", OnSystemMessage)
	ns.On("SETTING_CHANGED", function(key)
		if key == "bossLoot" then
			if not On() then
				state, behind, ghost = nil, nil, false
				Forget()
			end
			Arrive()
			Save()
		elseif key == "bossLootX" or key == "bossLootY" then
			Feed.PlaceFrame(anchor, "bossLootX", "bossLootY")
		elseif key == "font" then
			ApplyFont()
			Refresh()
		end
	end)
	Arrive()
end
