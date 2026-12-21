-- Trinkets (Forever Trinket Menu's core, in TimmyUI's look): a bar with your two trinkets, a list
-- to swap them, swaps that wait for the end of a fight, a rotation, ready alerts and keys. Off
-- until switched on (/timmy > Trinkets).
--
-- This file starts the parts and feeds them the game's events; a tick four times a second
-- refreshes the cooldowns, the alerts, the waiting swaps and the rotation while it is on. Forever
-- Trinket Menu does the same job: while it is loaded, TimmyUI's trinkets stay off (the two would
-- fight over the slots), and their settings page says why.
local _, ns = ...
local L = ns.L
local Items = ns.TrinketItems
local Swap = ns.TrinketSwap
local Rotation = ns.TrinketRotation
local Bar = ns.TrinketBar
local List = ns.TrinketList
local Alerts = ns.TrinketAlerts

local Trinkets = {}
ns.Trinkets = Trinkets

Trinkets.STANDALONE = "ForeverTrinketMenu"
local TICK = 0.25
local DATA_DELAY = 0.2 -- item data arrives in bursts

-- The bar's keys (Esc > Options > Keybindings > TimmyUI): names for Bindings.xml.
BINDING_CATEGORY_TIMMYUI = L.TITLE
_G["BINDING_NAME_CLICK TimmyUITrinket13:LeftButton"] = L.TRINKET_BIND_TOP
_G["BINDING_NAME_CLICK TimmyUITrinket14:LeftButton"] = L.TRINKET_BIND_BOTTOM

local started = false -- events registered (not while Forever Trinket Menu is loaded)
local ticking = false
local dataPending = false
local buildPending = false -- switched on during a fight: built when it ends

--- Whether Forever Trinket Menu is loaded.
function Trinkets.Standalone()
	if not (C_AddOns and C_AddOns.IsAddOnLoaded) then
		return false
	end
	local ok, loaded = pcall(C_AddOns.IsAddOnLoaded, Trinkets.STANDALONE)
	return ok and loaded == true
end

--- Whether TimmyUI's trinkets run: switched on, and Forever Trinket Menu isn't loaded.
function Trinkets.Active()
	return ns.db ~= nil and ns.db.trinkets == true and started and not Trinkets.Standalone()
end

local function Tick()
	ticking = false
	if not Trinkets.Active() then
		return
	end
	Bar.Refresh()
	List.Tick()
	Alerts.Check()
	Swap.Flush()
	Rotation.Check()
	Bar.ApplyAlpha()
	ticking = true
	C_Timer.After(TICK, Tick)
end

local function StartTicking()
	if not ticking then
		ticking = true
		C_Timer.After(TICK, Tick)
	end
end

--- The feature went on or off (or the profile changed): builds, shows or hides the bar.
function Trinkets.Update()
	if not started then
		return
	end
	if Trinkets.Active() then
		if not Bar.Build() then
			buildPending = true -- secure frames can't be made during a fight
			return
		end
		buildPending = false
		Bar.ApplyVisibility()
		Bar.ApplyAlpha(true)
		Bar.Refresh()
		Bar.UpdateKeys()
		Alerts.Check()
		StartTicking()
		Rotation.Check(true)
	else
		Bar.ApplyVisibility()
		List.Close()
		Swap.Clear()
		Alerts.Reset()
	end
	ns.Mover.Update()
end

-- Item data arrived: the bar, the list and the Rotation tab show names and icons once a burst is
-- over.
local function DataArrived(id)
	if not Items.Requested(id) or dataPending then
		return
	end
	dataPending = true
	C_Timer.After(DATA_DELAY, function()
		dataPending = false
		if Trinkets.Active() then
			Bar.Refresh()
			List.Refresh()
		end
		if ns.TrinketRotationPage then
			ns.TrinketRotationPage.RefreshShown()
		end
	end)
end

-- Calls fn on a game event while the trinkets run.
local function On(event, fn, unit)
	ns.RegisterEvent(event, function(...)
		if Trinkets.Active() then
			fn(...)
		end
	end, unit)
end

-- A cast ended, or you are alive again: what waited for it goes on now.
local function Swapped()
	Swap.Flush()
	Rotation.Check(true)
end

local function Events()
	On("PLAYER_EQUIPMENT_CHANGED", function(slot)
		if Items.IsSlot(slot) then
			Bar.Refresh()
			List.Refresh()
			Bar.KeysChanged()
			Alerts.Check()
			Rotation.Check()
		end
	end)
	On("BAG_UPDATE_DELAYED", function()
		List.Refresh()
		Rotation.Check()
	end)
	for _, event in ipairs({ "BAG_UPDATE_COOLDOWN", "SPELL_UPDATE_COOLDOWN" }) do
		On(event, function()
			Bar.Refresh()
			Alerts.Check()
		end)
	end
	-- Not only while on: a change made during the fight (switched off, say) waits for its end.
	ns.RegisterEvent("PLAYER_REGEN_DISABLED", function()
		Bar.Fight(true)
	end)
	ns.RegisterEvent("PLAYER_REGEN_ENABLED", function()
		if buildPending then
			Trinkets.Update()
		end
		Bar.Fight(false)
		if Trinkets.Active() then
			Swap.Flush()
			Rotation.Check(true)
			Bar.Refresh()
		end
	end)
	for _, event in ipairs({
		"UNIT_SPELLCAST_STOP",
		"UNIT_SPELLCAST_CHANNEL_STOP",
		"UNIT_SPELLCAST_INTERRUPTED",
		"UNIT_SPELLCAST_FAILED",
	}) do
		On(event, Swapped, "player")
	end
	On("PLAYER_ALIVE", Swapped)
	On("PLAYER_UNGHOST", Swapped)
	for _, event in ipairs({ "UPDATE_BINDINGS", "ACTIONBAR_SLOT_CHANGED", "UPDATE_MACROS" }) do
		On(event, Bar.KeysChanged)
	end
	On("MODIFIER_STATE_CHANGED", function(key)
		if type(key) == "string" and key:find("SHIFT") then
			List.ModifierChanged()
		end
	end)
	ns.RegisterEvent("ITEM_DATA_LOAD_RESULT", DataArrived) -- the Rotation tab shows while it is off too
	ns.RegisterEvent("GET_ITEM_INFO_RECEIVED", DataArrived)
	On("PLAYER_ENTERING_WORLD", function()
		Bar.Refresh()
		Bar.UpdateKeys()
	end)
	ns.On("SETTING_CHANGED", function(key)
		if key == "trinkets" then
			Trinkets.Update()
		elseif Trinkets.Active() and (key == "font" or key:find("^trinket")) then
			Bar.SettingChanged(key)
			List.Refresh()
			if key == "trinketWaitEffect" or key == "trinketDelay" or key == "trinketHoldHand" then
				Rotation.Check(true)
			end
		end
	end)
	ns.On("TRINKET_WAITING_CHANGED", function()
		if Trinkets.Active() then
			Bar.Refresh()
		end
	end)
	ns.On("TRINKET_ROTATION_CHANGED", function()
		if Trinkets.Active() then
			Bar.Refresh()
			List.Refresh()
		end
	end)
	ns.On("TRINKET_SWAPPED", List.Swapped)
end

function Trinkets.Init()
	if Trinkets.Standalone() then
		if ns.db.trinkets then
			ns.Print(L.TRINKET_STANDALONE)
		end
		return
	end
	started = true
	Events()
	Trinkets.Update()
end

------------------------------------------------------------------------------
-- /grey trinkets

local SLOT_WORDS = { top = 13, ["1"] = 13, ["13"] = 13, bottom = 14, ["2"] = 14, ["14"] = 14 }

--- /grey trinkets [pause|resume [top|bottom] | load <queue> top|bottom | test].
function Trinkets.Command(rest)
	local word, arg = (rest or ""):match("^(%S*)%s*(.-)%s*$")
	word = (word or ""):lower()
	if word == "" then
		ns.Window.Open("trinkets")
		return
	end
	if Trinkets.Standalone() then
		ns.Print(L.TRINKET_STANDALONE)
		return
	end
	if word == "test" then
		Alerts.Test()
	elseif word == "pause" or word == "resume" then
		local slot = SLOT_WORDS[arg:lower()]
		if arg ~= "" and not slot then
			ns.Print(L.TRINKET_USAGE)
			return
		end
		Rotation.Pause(slot, word == "pause")
	elseif word == "load" then
		local name, which = arg:match("^(.-)%s+(%S+)$")
		local slot = which and SLOT_WORDS[which:lower()]
		if not (name and name ~= "" and slot) then
			ns.Print(L.TRINKET_USAGE)
		elseif Rotation.LoadQueue(name, slot) then
			ns.Print(L.TRINKET_QUEUE_LOADED:format(name, Rotation.SlotName(slot)))
		else
			ns.Print(L.TRINKET_QUEUE_MISSING:format(name))
		end
	else
		ns.Print(L.TRINKET_USAGE)
	end
end
