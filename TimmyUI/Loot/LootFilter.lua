-- Loot > Loot filter: items you never want stay behind when you loot everything at once
-- (Shift + right-click, or the game's Auto Loot), and in a group their rolls are passed for you.
-- The list (/timmy > Loot > Excluded items, Loot/FilterPage.lua) holds single items (dragged in,
-- Shift-clicked, or typed as an ID) and words: an item whose name has them stays too ("Waylaid
-- Crate" covers every kind of crate). Clicking an item in the loot window still takes it. Money is
-- always taken. Off until switched on.
--
-- How: the game's own auto loot can't be told to skip an item, so while the filter is on and has
-- something in it, TimmyUI does the "loot everything" itself. For the session it switches the
-- game's off: its auto loot key (Options > Controls > Auto Loot Key, Shift unless changed) becomes
-- none, and Auto Loot (autoLootDefault), if on, goes off. TimmyUI reads that key itself: when the
-- loot window opens with it held (or Auto Loot was on and it isn't), every slot but the excluded
-- items and the locked ones is taken, and the window closes once nothing else is left. The key
-- counts when it was let go just before the window opened (the click comes a moment earlier).
--
-- Your saved settings stay yours: whenever the game saves key bindings, your key goes into the save
-- (and none comes back after); while the game's menu (Esc) or Options are open they have your own
-- settings (Options reads them as it opens), and whatever you change there is taken up; logging out
-- or switching the filter off puts everything back. Your settings are remembered in the saved
-- variables while switched off, so they come back even after the game shut down first. If the game
-- auto loots anyway (it didn't let TimmyUI switch its key off), TimmyUI takes the items it wants
-- straight away and closes the window as soon as only excluded ones are left: the game may still
-- pick some up first.
--
-- Saved for all your characters: TimmyUIDB.lootFilterItems[item ID] = its name (true until known),
-- TimmyUIDB.lootFilterWords = { "Waylaid Crate", ... }; while switched off,
-- TimmyUIDB.lootFilterYours = { key, auto } (your auto loot key and Auto Loot).
local _, ns = ...
local L = ns.L

local Filter = {}
ns.LootFilter = Filter

local AUTOLOOT = "AUTOLOOTTOGGLE"
local CVAR = "autoLootDefault"
local GRACE = 0.6 -- seconds: a key let go this long before the loot window opened still counts
local PASS = 0 -- RollOnLoot: pass
local SLOT_ITEM = Enum and Enum.LootSlotType and Enum.LootSlotType.Item or 1
local MAX_LETTERS = 40 -- words, at most

local off = false -- the game's own auto loot is switched off: TimmyUI loots everything itself
local yours -- your own auto loot: { key = "SHIFT", auto = false }, while switched off
local refused = false -- the game didn't switch its auto loot key off for TimmyUI
local paused = false -- the game's menu or Options are open: they show (and save) your own settings
local saving = false -- TimmyUI is saving key bindings with your own key in them
local pending = false -- a switch waits for combat to end
local warned = false -- said that EllesmereUI's Quick Loot takes everything
local letGo = {} -- [key] = GetTime() it was let go
local session -- the loot window open now: { all = loot everything, asked = { [slot] = true } }
local left = 0 -- excluded items left behind this session (for /tui status)

local function Secret(value)
	return issecretvalue ~= nil and issecretvalue(value)
end

local function Text(value)
	if Secret(value) or type(value) ~= "string" or value == "" then
		return nil
	end
	return value
end

local function IDOf(link)
	return link and tonumber(link:match("item:(%d+)")) or nil
end

local function NameOf(link)
	return link and link:match("%[(.-)%]") or nil
end

------------------------------------------------------------------------------
-- The list

local function Items()
	return ns.db.lootFilterItems
end

local function Words()
	return ns.db.lootFilterWords
end

-- Words as typed: without escape codes and control characters, single spaces, trimmed, at most
-- MAX_LETTERS letters; nil when nothing is left.
local function CleanWords(text)
	if type(text) ~= "string" then
		return nil
	end
	text = text:gsub("[|%c]", ""):gsub("%s+", " "):gsub("^ ", ""):gsub(" $", "")
	local letters = {}
	for char in text:gmatch("[%z\1-\127\194-\244][\128-\191]*") do
		if #letters == MAX_LETTERS then
			break
		end
		letters[#letters + 1] = char
	end
	text = table.concat(letters):gsub(" $", "")
	return text ~= "" and text or nil
end

--- Checks the saved list (at ADDON_LOADED): what doesn't hold up goes.
function Filter.Load(db)
	local items = {}
	if type(db.lootFilterItems) == "table" then
		for id, name in pairs(db.lootFilterItems) do
			if type(id) == "number" and id > 0 and id == math.floor(id) then
				items[id] = Text(name) or true
			end
		end
	end
	db.lootFilterItems = items
	local words, seen = {}, {}
	if type(db.lootFilterWords) == "table" then
		for _, text in ipairs(db.lootFilterWords) do
			local clean = CleanWords(text)
			if clean and not seen[clean:lower()] then
				seen[clean:lower()] = true
				words[#words + 1] = clean
			end
		end
	end
	db.lootFilterWords = words
end

--- How many items and words the list holds.
function Filter.Count()
	local count = #Words()
	for _ in pairs(Items()) do
		count = count + 1
	end
	return count
end

--- Whether an item (its ID and/or name) is on the list.
function Filter.Excluded(id, name)
	if id and Items()[id] then
		return true
	end
	name = Text(name)
	if name then
		local lower = name:lower()
		for _, words in ipairs(Words()) do
			if lower:find(words:lower(), 1, true) then
				return true
			end
		end
	end
	return false
end

--- An item's name for the list: its own once the game knows it, else the one saved, else "Item 123".
function Filter.ItemName(id)
	local name = ns.ItemName(id)
	if name then
		return name
	end
	local saved = Items()[id]
	return type(saved) == "string" and saved or L.LOOT_FILTER_ITEM_N:format(id)
end

--- The list, by name: { kind = "item", id, name } and { kind = "words", text }.
function Filter.Entries()
	local entries = {}
	for id in pairs(Items()) do
		entries[#entries + 1] = { kind = "item", id = id, name = Filter.ItemName(id) }
	end
	for _, text in ipairs(Words()) do
		entries[#entries + 1] = { kind = "words", text = text }
	end
	table.sort(entries, function(a, b)
		local x, y = (a.name or a.text):lower(), (b.name or b.text):lower()
		if x ~= y then
			return x < y
		end
		if a.kind ~= b.kind then
			return a.kind == "words"
		end
		return (a.id or 0) < (b.id or 0)
	end)
	return entries
end

local function Changed()
	ns.Fire("LOOT_FILTER_CHANGED")
	Filter.Apply()
end

-- What `input` names: an item (a link, or an ID: its ID and the link's name) or words.
local function Parse(input)
	if type(input) == "number" then
		input = tostring(input)
	end
	if type(input) ~= "string" then
		return nil
	end
	local id = IDOf(input)
	if id then
		return { id = id, name = NameOf(input) }
	end
	local number = input:match("^%s*(%d+)%s*$")
	if number then
		return { id = tonumber(number) }
	end
	local words = CleanWords(input)
	return words and { words = words } or nil
end

--- Puts `input` on the list: an item link, an item ID or words. Returns "item" (and its ID) or
--- "words" (and the words), or nil and why: "EMPTY", "NO_ITEM" (no such item ID), "KNOWN".
function Filter.Add(input)
	local entry = Parse(input)
	if not entry then
		return nil, "EMPTY"
	end
	if entry.id then
		if not entry.name and not ns.ItemExists(entry.id) then
			return nil, "NO_ITEM"
		end
		if Items()[entry.id] then
			return nil, "KNOWN"
		end
		Items()[entry.id] = entry.name or ns.ItemName(entry.id) or true
		Changed()
		return "item", entry.id
	end
	for _, words in ipairs(Words()) do
		if words:lower() == entry.words:lower() then
			return nil, "KNOWN"
		end
	end
	table.insert(Words(), entry.words)
	Changed()
	return "words", entry.words
end

--- Takes item `id` off the list. Returns whether it was on it.
function Filter.RemoveItem(id)
	if not Items()[id] then
		return false
	end
	Items()[id] = nil
	Changed()
	return true
end

--- Takes `text` off the list (in any case). Returns the words as they were on it, or nil.
function Filter.RemoveWords(text)
	local clean = CleanWords(text)
	for index, words in ipairs(Words()) do
		if clean and words:lower() == clean:lower() then
			table.remove(Words(), index)
			Changed()
			return words
		end
	end
	return nil
end

--- Takes `input` off the list (as Add reads it). Returns what it was: "item" and its name, or
--- "words" and them; nil when it wasn't on the list.
function Filter.Remove(input)
	local entry = Parse(input)
	if entry and entry.id and Items()[entry.id] then
		local name = Filter.ItemName(entry.id)
		Filter.RemoveItem(entry.id)
		return "item", name
	end
	local words = entry and entry.words and Filter.RemoveWords(entry.words)
	if words then
		return "words", words
	end
	return nil
end

--- Add, then chat says what happened. Returns whether `input` went on the list.
function Filter.AddAndSay(input)
	local kind, value = Filter.Add(input)
	if kind == "item" then
		ns.Print(L.LOOT_FILTER_ADDED_ITEM:format(Filter.ItemName(value)))
	elseif kind == "words" then
		ns.Print(L.LOOT_FILTER_ADDED_WORDS:format(value))
	elseif value == "KNOWN" then
		ns.Print(L.LOOT_FILTER_KNOWN)
	elseif value == "NO_ITEM" then
		ns.Print(L.LOOT_FILTER_NO_ITEM:format((tostring(input):gsub("%s", ""))))
	else
		ns.Print(L.LOOT_FILTER_TYPE_FIRST)
	end
	return kind ~= nil
end

--- /tui loot: the list's tab; /tui loot add|remove <item link, item ID or words>: a change to it.
function Filter.Command(rest)
	local verb, what = (rest or ""):match("^(%S*)%s*(.-)%s*$")
	verb = verb:lower()
	if verb == "add" then
		Filter.AddAndSay(what)
	elseif verb == "remove" or verb == "delete" then
		local kind, value = Filter.Remove(what)
		if kind == "item" then
			ns.Print(L.LOOT_FILTER_REMOVED_ITEM:format(value))
		elseif kind == "words" then
			ns.Print(L.LOOT_FILTER_REMOVED_WORDS:format(value))
		else
			ns.Print(L.LOOT_FILTER_NOT_ON:format(what))
		end
	else
		ns.Options.Open("loot", "filter")
	end
end

-- An item's name arrived: the list keeps it for when the game doesn't know it.
local function NameArrived(id, success)
	if success == false or not Items()[id] then
		return
	end
	local name = ns.ItemName(id)
	if name and Items()[id] ~= name then
		Items()[id] = name
		ns.Fire("LOOT_FILTER_CHANGED")
	end
end

------------------------------------------------------------------------------
-- The game's auto loot, switched off while TimmyUI loots

-- The filter has work: it is on and holds something.
local function Wanted()
	return ns.db ~= nil and ns.db.lootFilter == true and Filter.Count() > 0
end

local function GetKey()
	if not GetModifiedClick then
		return nil
	end
	local ok, key = pcall(GetModifiedClick, AUTOLOOT)
	return ok and type(key) == "string" and key or nil
end

local function SetKey(key)
	if SetModifiedClick then
		pcall(SetModifiedClick, AUTOLOOT, key)
	end
	return GetKey() == key
end

local function AutoOn()
	return GetCVarBool(CVAR) == true
end

local function SetAuto(on)
	if SetCVar then
		pcall(SetCVar, CVAR, on and "1" or "0")
	end
end

-- Remembers your auto loot (saved too, in case the game shuts down before it is back).
local function Remember()
	ns.db.lootFilterYours = { key = yours.key, auto = yours.auto }
end

-- The game's auto loot goes off; yours is remembered. Again while off: a key that came back since
-- (key bindings loaded again, the game started anew after a crash) is yours, and goes off again.
local function SwitchOff()
	local key = GetKey()
	if not key then
		refused = true
		return
	end
	if not off then
		yours = { key = key, auto = AutoOn() }
	elseif key ~= "NONE" then
		yours.key = key
	end
	off = true
	Remember()
	refused = key ~= "NONE" and not SetKey("NONE")
	if yours.auto and AutoOn() then
		SetAuto(false)
	end
end

-- Your auto loot back, and forgotten once it is.
local function SwitchBack()
	if not off then
		return
	end
	if GetKey() ~= yours.key then
		SetKey(yours.key)
	end
	if yours.auto and not AutoOn() then
		SetAuto(true)
	end
	if GetKey() == yours.key then
		off = false
		ns.db.lootFilterYours = nil
	end
end

-- Your auto loot as remembered when the game shut down before it was back: TimmyUI's none may
-- still be set (the game keeps its keys over a reload), and is yours again unless the filter wants it.
local function Recover()
	local saved = ns.db.lootFilterYours
	if type(saved) ~= "table" or type(saved.key) ~= "string" or saved.key == "" then
		ns.db.lootFilterYours = nil
		return
	end
	yours = { key = saved.key, auto = saved.auto == true }
	off = true
end

--- Whether EllesmereUI's Quick Loot is on: it takes everything (without Shift), excluded items too.
function Filter.QuickLootOn()
	return type(EllesmereUIDB) == "table" and EllesmereUIDB.quickLoot == true
end

--- Switches the game's auto loot off while the filter has work, and back when it hasn't. Not while
--- the game's menu or Options are open, nor in combat (after it).
function Filter.Apply()
	if paused then
		return
	end
	if InCombatLockdown() then
		pending = true
		return
	end
	pending = false
	if Wanted() then
		SwitchOff()
		if Filter.QuickLootOn() and not warned then
			warned = true
			ns.Print(L.LOOT_FILTER_QUICK_LOOT)
		end
	else
		SwitchBack()
	end
end

-- The game saved key bindings (its Options closing, a key binding mode...): saved again with your
-- own key, then none again. A key set meanwhile is yours now.
local function Saved(set)
	if not off or saving then
		return
	end
	local now = GetKey()
	if now and now ~= "NONE" and now ~= yours.key then
		yours.key = now
		Remember()
	end
	if yours.key == "NONE" then
		return
	end
	saving = true
	SetKey(yours.key)
	pcall(SaveBindings, set or (GetCurrentBindingSet and GetCurrentBindingSet()))
	SetKey("NONE")
	saving = false
end

-- Key bindings changed (loaded again, say): an auto loot key that came back is yours, and goes off
-- (after combat, in a fight).
local function BindingsChanged()
	if off and not saving and not paused then
		local now = GetKey()
		if now and now ~= "NONE" then
			Filter.Apply()
		end
	end
end

-- The game's menu (Esc) and its Options show your own auto loot while open (Options reads it as it
-- opens), and what you set there is taken up once both are closed.
local menus = {}

local function MenusOpen()
	for _, frame in ipairs(menus) do
		if frame:IsShown() then
			return true
		end
	end
	return false
end

local function MenuShown()
	paused = true
	if not InCombatLockdown() then
		SwitchBack()
	end
end

local function MenuHidden()
	-- A frame later: closing one may open the other (Esc > Options, and back).
	C_Timer.After(0, function()
		if paused and not MenusOpen() then
			paused = false
			Filter.Apply()
		end
	end)
end

local function HookMenus()
	for _, frame in ipairs({ GameMenuFrame, SettingsPanel }) do
		if type(frame) == "table" and frame.HookScript and frame.IsShown then
			menus[#menus + 1] = frame
			frame:HookScript("OnShow", MenuShown)
			frame:HookScript("OnHide", MenuHidden)
		end
	end
end

------------------------------------------------------------------------------
-- Looting

local function KeyChanged(key, down)
	local which = type(key) == "string" and key:match("^[LR](%u+)$")
	if which and down == 0 then
		letGo[which] = GetTime()
	end
end

-- Whether `key` ("SHIFT", "CTRL", "ALT") is down.
local function Down(key)
	if key == "SHIFT" then
		return IsShiftKeyDown()
	elseif key == "CTRL" then
		return IsControlKeyDown()
	elseif key == "ALT" then
		return IsAltKeyDown()
	end
	return nil
end

-- Whether `key` is held, or was let go a moment ago. No key (NONE): never.
local function Held(key)
	local down = Down(key)
	if down == nil then
		return false
	end
	if down then
		return true
	end
	return letGo[key] ~= nil and GetTime() - letGo[key] <= GRACE
end

-- Whether this loot is "everything at once": the game auto loots it, or (while TimmyUI does that)
-- your auto loot key says so.
local function LootAll(autoloot)
	if autoloot == true or autoloot == 1 then
		return true
	end
	if not off then
		return false
	end
	return yours.auto ~= Held(yours.key)
end

-- Loot slot `slot`: "skip" (an excluded item), "locked" (not yours to take now), "take" (the rest,
-- money too), or nil (empty).
local function SlotKind(slot)
	local okType, kind = pcall(GetLootSlotType, slot)
	if not okType or type(kind) ~= "number" or kind == 0 then
		return nil
	end
	local okInfo, _, name, _, _, _, locked = pcall(GetLootSlotInfo, slot)
	if okInfo and locked == true then
		return "locked"
	end
	if kind == SLOT_ITEM then
		local okLink, link = pcall(GetLootSlotLink, slot)
		link = okLink and Text(link) or nil
		if Filter.Excluded(IDOf(link), (okInfo and Text(name)) or NameOf(link)) then
			return "skip"
		end
	end
	return "take"
end

-- The window closes, a frame later (the game may still be opening it), unless closed by then.
local function Close(current)
	C_Timer.After(0, function()
		if session == current then
			pcall(CloseLoot)
		end
	end)
end

-- Takes every slot but the excluded and locked ones (each asked once); once nothing else is left
-- and an excluded item is, the window closes.
local function Take()
	local current = session
	local waiting, skipped = false, 0
	for slot = 1, GetNumLootItems() or 0 do
		local kind = SlotKind(slot)
		if kind == "take" then
			waiting = true
			if not current.asked[slot] then
				current.asked[slot] = true
				pcall(LootSlot, slot)
			end
		elseif kind == "skip" then
			skipped = skipped + 1
		end
	end
	if not waiting and skipped > 0 and not current.closing then
		current.closing = true
		left = left + skipped
		Close(current)
	end
end

local function LootReady(autoloot)
	if not Wanted() then
		return
	end
	if not session then
		session = { all = LootAll(autoloot), asked = {} }
	end
	if session.all then
		Take()
	end
end

local function SlotCleared()
	if session and session.all then
		Take()
	end
end

local function LootClosed()
	session = nil
end

-- A group roll starts: an excluded item is passed (a frame later, the game's popup set up first).
local function RollStarted(rollID)
	if not (Wanted() and ns.db.lootFilterRolls) then
		return
	end
	local okLink, link = pcall(GetLootRollItemLink, rollID)
	link = okLink and Text(link) or nil
	local okInfo, _, name = pcall(GetLootRollItemInfo, rollID)
	name = (okInfo and Text(name)) or NameOf(link)
	if not Filter.Excluded(IDOf(link), name) then
		return
	end
	C_Timer.After(0, function()
		if pcall(RollOnLoot, rollID, PASS) then
			ns.Print(L.LOOT_FILTER_PASSED:format(link or name or "?"))
		end
	end)
end

------------------------------------------------------------------------------

--- For /tui status: the filter's state.
function Filter.Status()
	local state
	if not ns.db.lootFilter then
		state = L.LOOT_FILTER_STATUS_OFF
	elseif Filter.Count() == 0 then
		state = L.LOOT_FILTER_STATUS_EMPTY
	elseif refused then
		state = L.LOOT_FILTER_STATUS_REFUSED
	elseif off and yours.key == "NONE" then
		state = yours.auto and L.LOOT_FILTER_STATUS_ALWAYS or L.LOOT_FILTER_STATUS_NEVER
	elseif off then
		state = (yours.auto and L.LOOT_FILTER_STATUS_AUTO or L.LOOT_FILTER_STATUS_KEY):format(yours.key)
	else
		state = L.LOOT_FILTER_STATUS_WAITING
	end
	return L.STATUS_LOOT_FILTER:format(state, Filter.Count(), left)
end

--- For tests: the game's auto loot as TimmyUI holds it ({ key, auto }, or nil), and whether the
--- game refused.
function Filter.Taken()
	return off and yours or nil, refused
end

function Filter.Init()
	ns.RegisterEvent("MODIFIER_STATE_CHANGED", KeyChanged)
	ns.RegisterEvent("LOOT_READY", LootReady)
	ns.RegisterEvent("LOOT_OPENED", LootReady)
	ns.RegisterEvent("LOOT_SLOT_CLEARED", SlotCleared)
	ns.RegisterEvent("LOOT_CLOSED", LootClosed)
	ns.RegisterEvent("START_LOOT_ROLL", RollStarted)
	ns.RegisterEvent("ITEM_DATA_LOAD_RESULT", NameArrived)
	ns.RegisterEvent("UPDATE_BINDINGS", BindingsChanged)
	ns.RegisterEvent("PLAYER_REGEN_ENABLED", function()
		if pending then
			Filter.Apply()
		end
	end)
	-- Logging out (or reloading): your auto loot back before the game saves its settings.
	ns.RegisterEvent("PLAYER_LOGOUT", SwitchBack)
	if type(SaveBindings) == "function" then
		hooksecurefunc("SaveBindings", Saved)
	end
	HookMenus()
	Recover()
	ns.On("SETTING_CHANGED", function(key)
		if key == "lootFilter" then
			Filter.Apply()
		end
	end)
	ns.On("PROFILE_CHANGED", Filter.Apply)
	Filter.Apply()
end
