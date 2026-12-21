-- Loot > Remember bind confirmations: once you click Okay on "Looting this item will bind it to
-- you", that item doesn't ask again: later loots of the same item are confirmed for you and
-- the prompt closes as it opens. Cancel, and it keeps asking. "Forget all" makes every item ask
-- again. Items are remembered by item ID (by name where the game gives no link), for all your
-- characters; chat says when one is remembered.
--
-- The game asks in two ways, with the same words:
-- * looting a bind-on-pickup item yourself: LOOT_BIND_CONFIRM(slot) opens the "LOOT_BIND"
--   prompt (its data: the loot slot); Okay calls ConfirmLootSlot(slot);
-- * rolling Need or Greed on one in a group: CONFIRM_LOOT_ROLL(rollID, rollType) opens the
--   "CONFIRM_LOOT_ROLL" prompt (ConfirmLootRollDialog_Show; its data: the roll); Okay calls
--   ConfirmLootRoll(rollID, rollType).
-- A Disenchant roll is never confirmed for you (winning it destroys the item). The item is
-- read as the game asks, while the slot or roll still holds it. The events and the prompts
-- opening are both watched (whichever comes first), and Okay is caught in the dialog's
-- OnAccept and in the confirm call, all with hooksecurefunc: the game's code runs as it is.
--
-- Saved as ns.db.bindItems: [item ID] = item name, or [item name] = true.
local _, ns = ...
local L = ns.L

local BindConfirm = {}
ns.BindConfirm = BindConfirm

local DISENCHANT = Enum and Enum.LootRollType and Enum.LootRollType.Disenchant or 3

-- The two prompts: how to read their item and confirm them.
local KINDS = {
	loot = {
		dialog = "LOOT_BIND",
		link = function(slot)
			return GetLootSlotLink(slot)
		end,
		name = function(slot)
			return select(2, GetLootSlotInfo(slot))
		end,
		confirm = function(slot)
			ConfirmLootSlot(slot)
		end,
	},
	roll = {
		dialog = "CONFIRM_LOOT_ROLL",
		link = function(rollID)
			return GetLootRollItemLink(rollID)
		end,
		name = function(rollID)
			return select(2, GetLootRollItemInfo(rollID))
		end,
		confirm = function(rollID, rollType)
			ConfirmLootRoll(rollID, rollType)
		end,
	},
}

local asked = { loot = {}, roll = {} } -- [kind][slot or roll] = { id, name, link } it asks about
local handled = { loot = {}, roll = {} } -- [kind][slot or roll] = GetTime() it was confirmed for you
local refused = false -- the game refused to confirm for the addon: prompts stay for this session
local last -- what happened to the last prompt (for /grey status)

local function Secret(value)
	return issecretvalue ~= nil and issecretvalue(value)
end

-- The item a prompt asks about: { id, name, link }, or nil (money, nothing there).
local function ItemOf(kind, key)
	local item = {}
	local ok, link = pcall(KINDS[kind].link, key)
	if ok and type(link) == "string" and not Secret(link) then
		item.link = link
		item.id = tonumber(link:match("item:(%d+)"))
	end
	local okName, name = pcall(KINDS[kind].name, key)
	if okName and type(name) == "string" and name ~= "" and not Secret(name) then
		item.name = name
	end
	if item.id or item.name then
		return item
	end
	return nil
end

local function Remembered(item)
	if not item then
		return false
	end
	local items = ns.db.bindItems
	if (item.id and items[item.id]) or (item.name and items[item.name]) then
		return true
	end
	if item.name then
		for _, name in pairs(items) do
			if name == item.name then
				return true
			end
		end
	end
	return false
end

local function HidePrompt(kind, key)
	pcall(StaticPopup_Hide, KINDS[kind].dialog, key)
end

-- A prompt asks (or is about to) about loot slot / roll `key`.
local function OnAsk(kind, key, rollType)
	if not ns.db.rememberBinds or type(key) ~= "number" or rollType == DISENCHANT then
		return
	end
	local now = GetTime()
	local done = handled[kind][key]
	if done and now - done < 2 then
		HidePrompt(kind, key) -- confirmed a moment ago: the prompt opened after that
		return
	end
	local item = ItemOf(kind, key) or asked[kind][key]
	asked[kind][key] = item
	if refused or not Remembered(item) then
		if not (last and last.result == "failed") then
			last = { item = item, result = "asked" }
		end
		return
	end
	handled[kind][key] = now
	local ok, err = pcall(KINDS[kind].confirm, key, rollType)
	if not ok then
		-- The prompt stays for you; no more tries this session.
		handled[kind][key] = nil
		refused = true
		last = { item = item, result = "failed", err = err }
		ns.Print(L.BIND_FAILED:format(tostring(err)))
		return
	end
	last = { item = item, result = "confirmed" }
	HidePrompt(kind, key)
	C_Timer.After(0, function()
		HidePrompt(kind, key)
	end)
end

-- Okay (or the game confirming) on the prompt for `key`: its item doesn't ask again.
local function Remember(kind, key, rollType)
	if not ns.db.rememberBinds or type(key) ~= "number" or rollType == DISENCHANT then
		return
	end
	local item = asked[kind][key] or ItemOf(kind, key)
	if not item or Remembered(item) then
		return
	end
	if item.id then
		ns.db.bindItems[item.id] = item.name or true
	else
		ns.db.bindItems[item.name] = true
	end
	ns.Print(L.BIND_REMEMBERED:format(item.link or item.name))
end

function BindConfirm.Count()
	local count = 0
	for _ in pairs(ns.db.bindItems) do
		count = count + 1
	end
	return count
end

-- Every item asks again. Returns how many were remembered.
function BindConfirm.Forget()
	local count = BindConfirm.Count()
	wipe(ns.db.bindItems)
	return count
end

-- What happened to the last prompt, for /grey status.
function BindConfirm.Status()
	if not last then
		return L.BIND_STATUS_NONE
	end
	local name = last.item and (last.item.name or last.item.id) or "?"
	return L["BIND_STATUS_" .. last.result:upper()]:format(tostring(name), tostring(last.err))
end

local function Hook(name, fn)
	if type(_G[name]) == "function" then
		hooksecurefunc(name, fn)
	end
end

local function HookAccept(dialog, fn)
	local info = StaticPopupDialogs and StaticPopupDialogs[dialog]
	if info and type(info.OnAccept) == "function" then
		hooksecurefunc(info, "OnAccept", fn)
	end
end

function BindConfirm.Init()
	-- Looting it yourself.
	ns.RegisterEvent("LOOT_BIND_CONFIRM", function(slot)
		OnAsk("loot", slot)
	end)
	Hook("StaticPopup_Show", function(which, _, _, slot)
		if which == "LOOT_BIND" then
			OnAsk("loot", slot)
		end
	end)
	HookAccept("LOOT_BIND", function(_, slot)
		Remember("loot", slot)
	end)
	Hook("ConfirmLootSlot", function(slot)
		if asked.loot[slot] and not handled.loot[slot] then
			Remember("loot", slot)
		end
	end)
	ns.RegisterEvent("LOOT_CLOSED", function()
		wipe(asked.loot)
		wipe(handled.loot)
	end)

	-- Rolling on it in a group.
	ns.RegisterEvent("CONFIRM_LOOT_ROLL", function(rollID, rollType)
		OnAsk("roll", rollID, rollType)
	end)
	Hook("ConfirmLootRollDialog_Show", function(rollID, rollType)
		OnAsk("roll", rollID, rollType)
	end)
	HookAccept("CONFIRM_LOOT_ROLL", function(_, rollID, rollType)
		Remember("roll", rollID, rollType)
	end)
	Hook("ConfirmLootRoll", function(rollID, rollType)
		if asked.roll[rollID] and not handled.roll[rollID] then
			Remember("roll", rollID, rollType)
		end
	end)
	ns.RegisterEvent("CANCEL_LOOT_ROLL", function(rollID)
		asked.roll[rollID] = nil
		handled.roll[rollID] = nil
	end)
end
