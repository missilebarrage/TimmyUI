-- Trinkets > the list: your trinkets, for one slot of the bar. It opens when you point at the
-- slot (or only while Shift is held, or only on a right-click) and closes a moment after the mouse
-- leaves it and the bar; Escape closes it too. It isn't secure, so it opens in combat as well,
-- where a click queues the swap for the end of the fight.
--
-- It shows the trinkets in your bags and the ones you wear (greyed), the slot's own first, then by
-- name; with "Keep places" each one keeps its spot (new ones go last, and a swap puts the trinket
-- you took off where the one you put on was, so icons don't move under the mouse). Each shows its
-- cooldown, and its place in the slot's rotation.
--
-- Click: put it on in the slot (with "Classic clicks", left-click puts it in the top slot and
-- right-click in the bottom one, whichever list it is). Alt+click: in or out of the slot's
-- rotation. Shift+click: its link in chat, or, with "Shift+click hides", hide it from the lists
-- (hold Shift over the bar or the list to see hidden ones, faded; Shift+click shows one again).
local _, ns = ...
local L = ns.L
local Items = ns.TrinketItems
local Swap = ns.TrinketSwap
local Rotation = ns.TrinketRotation
local Theme = ns.Theme
local Popover = ns.Popover

local List = {}
ns.TrinketList = List

local SIZE = 36
local GAP = 4
local PAD = 4
local OVERLAP = 2 -- the list overlaps the button a little, so the mouse can cross
local HIDE_DELAY = 0.3
local MAX_PLACES = 120 -- "Keep places": forgotten trinkets go once the list grows past this
local BLACK = { 0, 0, 0, 1 }
local TIP_ANCHOR = { DOWN = "ANCHOR_TOP", UP = "ANCHOR_BOTTOM", LEFT = "ANCHOR_RIGHT", RIGHT = "ANCHOR_LEFT" }

local frame -- TimmyUITrinketList
local cells = {}
local owner, ownerSlot -- the bar button it opened from, and its slot
local toggled = {} -- shown or hidden while Shift is held: they keep their spot until it's let go

local Secret = Items.Secret

local function SlotName(slot)
	return Rotation.SlotName(slot)
end

------------------------------------------------------------------------------
-- What the list shows

local function Places()
	local guid = UnitGUID("player")
	if Secret(guid) or type(guid) ~= "string" then
		return nil
	end
	local orders = ns.db.trinketOrder
	orders[guid] = orders[guid] or {}
	return orders[guid]
end

-- "Keep places": the items in the spots they had; new ones go last, in the order they came.
local function Place(items)
	local places = Places()
	if not places then
		return items
	end
	local present = {}
	for _, item in ipairs(items) do
		present[item.id] = true
	end
	if #places > MAX_PLACES then
		local kept = {}
		for _, id in ipairs(places) do
			if present[id] then
				kept[#kept + 1] = id
			end
		end
		wipe(places)
		for index, id in ipairs(kept) do
			places[index] = id
		end
	end
	local index = {}
	for position, id in ipairs(places) do
		if index[id] == nil then
			index[id] = position
		end
	end
	for order, item in ipairs(items) do
		item.order = order
		if index[item.id] == nil then
			places[#places + 1] = item.id
			index[item.id] = #places
		end
	end
	table.sort(items, function(a, b)
		local pa, pb = index[a.id], index[b.id]
		if pa ~= pb then
			return pa < pb
		end
		return a.order < b.order -- two of the same trinket
	end)
	return items
end

-- Whether the pointer is over the bar or the list.
local function MouseOnTrinkets()
	if frame and frame:IsShown() then
		if frame:IsMouseOver() then
			return true
		end
		for _, cell in ipairs(cells) do
			if cell:IsShown() and cell:IsMouseOver() then
				return true
			end
		end
	end
	local _, buttons = ns.TrinketBar.Frames()
	for _, button in pairs(buttons or {}) do
		if button:IsVisible() and button:IsMouseOver() then
			return true
		end
	end
	return false
end

local function Hides()
	return ns.db.trinketShiftHides == true
end

--- Whether hidden trinkets show now: Shift held over the bar or the list.
function List.ShowsHidden()
	return Hides() and IsShiftKeyDown() == true and MouseOnTrinkets()
end

-- Leaves out worn trinkets ("Hide worn trinkets") and hidden ones (shown at the end, faded, while
-- Shift shows them). Returns the items and how many are hidden.
local function Filter(items)
	local showHidden = List.ShowsHidden()
	local kept, atEnd, hiddenCount = {}, {}, 0
	for _, item in ipairs(items) do
		item.hidden = Hides() and ns.db.trinketHidden[item.id] == true or nil
		local listed = not (ns.db.trinketHideWorn and item.worn)
		if listed and not item.hidden then
			if showHidden and toggled[item.id] == "shown" then
				atEnd[#atEnd + 1] = item
			else
				kept[#kept + 1] = item
			end
		elseif listed and not showHidden then
			hiddenCount = hiddenCount + 1
		elseif listed and toggled[item.id] == "hidden" then
			kept[#kept + 1] = item
		elseif listed then
			atEnd[#atEnd + 1] = item
		end
	end
	for _, item in ipairs(atEnd) do
		kept[#kept + 1] = item
	end
	return kept, hiddenCount
end

--- What the list of `slot` shows: the entries (Items entries, .hidden for a hidden one shown) and
--- how many are hidden.
function List.Entries(slot)
	local items = Items.InBags()
	local seen = {}
	for _, item in ipairs(items) do
		seen[item.id] = true
	end
	for _, worn in ipairs(Items.SLOTS) do
		local entry = Items.WornEntry(worn)
		if entry and not seen[entry.id] then
			items[#items + 1] = entry
			seen[entry.id] = true
		end
	end
	table.sort(items, function(a, b)
		local at, bt = a.worn == slot, b.worn == slot
		if at ~= bt then
			return at
		end
		return Items.ByName(a, b)
	end)
	if ns.db.trinketKeepOrder then
		items = Place(items)
	end
	return Filter(items)
end

--- A swap from the bags (TRINKET_SWAPPED): with "Keep places", the trinket taken off takes the spot
--- of the one put on.
function List.Swapped(_, onID, offID, fromBags)
	if not (ns.db.trinketKeepOrder and fromBags and onID and offID and onID ~= offID) then
		return
	end
	local places = Places()
	if not places then
		return
	end
	local on, off
	for position, id in ipairs(places) do
		if id == onID and not on then
			on = position
		elseif id == offID and not off then
			off = position
		end
	end
	if on and off then
		places[on], places[off] = offID, onID
	elseif on then
		places[on] = offID
		places[#places + 1] = onID
	end
end

------------------------------------------------------------------------------
-- Tooltips

--- The side the list opens on: "UP", "DOWN", "LEFT" or "RIGHT". Auto: away from the screen's
--- edge (a bar below the middle opens it upwards, one right of it to the left).
function List.Side()
	local side = ns.db.trinketSide
	if side ~= "AUTO" then
		return side
	end
	if ns.db.trinketLayout == "VERTICAL" then
		return ns.db.trinketX > 0 and "LEFT" or "RIGHT"
	end
	return ns.db.trinketY < 0 and "UP" or "DOWN"
end

--- Where the bar's tooltips go: away from the list.
function List.TooltipAnchor()
	return TIP_ANCHOR[List.Side()] or "ANCHOR_LEFT"
end

--- Gives GameTooltip to `tipOwner` where the setting says: next to it (`anchor`), where the game
--- shows its tooltips, or at the mouse. False when tooltips are off.
function List.OwnTooltip(tipOwner, anchor)
	local where = ns.db.trinketTips
	if where == "OFF" then
		return false
	elseif where == "GAME" and GameTooltip_SetDefaultAnchor then
		GameTooltip_SetDefaultAnchor(GameTooltip, tipOwner)
	elseif where == "MOUSE" then
		GameTooltip:SetOwner(tipOwner, "ANCHOR_CURSOR")
	else
		GameTooltip:SetOwner(tipOwner, anchor)
	end
	return true
end

local function ShowCellTooltip(cell)
	local item, slot = cell.item, ownerSlot
	if not item or not List.OwnTooltip(cell, "ANCHOR_RIGHT") then
		return
	end
	if item.worn then
		GameTooltip:SetInventoryItem("player", item.worn)
		GameTooltip:AddLine(L.TRINKET_WORN_IN:format(SlotName(item.worn)), 0.45, 0.85, 1)
	elseif item.bag then
		GameTooltip:SetBagItem(item.bag, item.bagSlot)
	end
	if ns.db.trinketClassic then
		GameTooltip:AddLine(L.TRINKET_HINT_CLASSIC, 0.6, 0.78, 1, true)
	else
		GameTooltip:AddLine(L.TRINKET_HINT_EQUIP:format(SlotName(slot)), 0.6, 0.78, 1, true)
	end
	local rank = Rotation.Rank(slot, item.id)
	GameTooltip:AddLine(
		rank and L.TRINKET_HINT_QUEUED:format(rank, SlotName(slot)) or L.TRINKET_HINT_QUEUE:format(SlotName(slot)),
		0.6,
		0.78,
		1,
		true
	)
	if item.hidden then
		GameTooltip:AddLine(L.TRINKET_HINT_UNHIDE, 1, 0.5, 0.5, true)
	elseif Hides() then
		GameTooltip:AddLine(L.TRINKET_HINT_HIDE, 0.6, 0.78, 1, true)
	end
	GameTooltip:Show()
end

------------------------------------------------------------------------------
-- The frame

local function ScheduleHide()
	if not (frame and frame:IsShown()) or ns.db.trinketOpen == "CLICK" then
		return
	end
	C_Timer.After(HIDE_DELAY, function()
		if frame:IsShown() and not MouseOnTrinkets() then
			List.Close()
		end
	end)
end

local function ToggleHidden(item)
	local hidden = ns.db.trinketHidden
	local name = item.name or Items.Name(item.id)
	local withShift = IsShiftKeyDown() == true
	if hidden[item.id] then
		hidden[item.id] = nil
		if withShift then
			toggled[item.id] = toggled[item.id] ~= "hidden" and "shown" or nil
		end
		ns.Print(L.TRINKET_SHOWN:format(name))
	else
		hidden[item.id] = true
		if withShift then
			toggled[item.id] = toggled[item.id] ~= "shown" and "hidden" or nil
		end
		ns.Print(L.TRINKET_HIDDEN:format(name))
	end
	List.Refresh()
end

--- Puts `item` on in `slot` as picked by you: the rotation hears of it first.
function List.Equip(item, slot)
	if item.worn == slot then
		return "here"
	end
	Rotation.ManualSwap(slot, item.id)
	local result = Swap.Equip(item, slot, "hand")
	ns.TrinketBar.Refresh()
	return result
end

local function CellClick(cell, mouse)
	local item, slot = cell.item, ownerSlot
	if not item or not slot then
		return
	end
	if IsAltKeyDown() then
		Rotation.Toggle(slot, item.id)
		List.Refresh()
		return
	end
	if IsShiftKeyDown() then
		if Hides() then
			ToggleHidden(item)
		elseif item.link and ChatFrameUtil and ChatFrameUtil.InsertLink then
			ChatFrameUtil.InsertLink(item.link)
		end
		return
	end
	local target = slot
	if ns.db.trinketClassic then
		target = mouse == "RightButton" and 14 or 13
	elseif mouse == "RightButton" then
		return
	end
	List.Equip(item, target)
	List.Close()
end

local function NewCell(index)
	local cell = CreateFrame("Button", nil, frame)
	cell:SetSize(SIZE, SIZE)
	cell:RegisterForClicks("LeftButtonUp", "RightButtonUp")
	Theme.Fill(cell, BLACK)
	cell.icon = cell:CreateTexture(nil, "ARTWORK")
	cell.icon:SetPoint("TOPLEFT", 1, -1)
	cell.icon:SetPoint("BOTTOMRIGHT", -1, 1)
	cell.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
	cell.edges = Theme.Border(cell, BLACK)
	cell.cooldown = CreateFrame("Cooldown", nil, cell, "CooldownFrameTemplate")
	cell.cooldown:SetPoint("TOPLEFT", 1, -1)
	cell.cooldown:SetPoint("BOTTOMRIGHT", -1, 1)
	cell.cooldown:SetDrawEdge(false)
	cell.cooldown:SetDrawBling(false)
	cell.cooldown:SetHideCountdownNumbers(true)
	local top = CreateFrame("Frame", nil, cell)
	top:SetAllPoints()
	top:SetFrameLevel(cell:GetFrameLevel() + 3)
	cell.time = top:CreateFontString(nil, "OVERLAY")
	cell.time:SetPoint("CENTER", 0, 0)
	cell.rank = top:CreateFontString(nil, "OVERLAY")
	cell.rank:SetPoint("BOTTOMLEFT", 3, 3)
	ns.Fonts.Set(cell.time, 12, "OUTLINE")
	ns.Fonts.Set(cell.rank, 11, "OUTLINE")
	cell:SetScript("OnClick", CellClick)
	cell:SetScript("OnEnter", function(self)
		Theme.Recolor(self.edges, Theme.Accent())
		ShowCellTooltip(self)
	end)
	cell:SetScript("OnLeave", function(self)
		Theme.Recolor(self.edges, unpack(BLACK))
		GameTooltip:Hide()
		ScheduleHide()
	end)
	cells[index] = cell
	return cell
end

local function UpdateCellCooldown(cell)
	local start, duration = C_Container.GetItemCooldown(cell.item.id)
	local left = Items.Remaining(start, duration)
	if left == nil or left <= 0 then
		cell.cooldown:Clear()
		cell.time:SetText("")
		return
	end
	cell.cooldown:SetCooldown(start, duration)
	cell.time:SetText(ns.db.trinketNumbers and ns.TrinketBar.TimeText(left) or "")
end

local function Build()
	frame = CreateFrame("Frame", "TimmyUITrinketList", UIParent)
	frame:SetFrameStrata("DIALOG")
	frame:SetClampedToScreen(true)
	frame:EnableMouse(true)
	Theme.Fill(frame, Popover.COLORS.panel)
	Theme.Border(frame, Popover.COLORS.border)
	frame.empty = frame:CreateFontString(nil, "OVERLAY")
	frame.empty:SetPoint("CENTER")
	ns.Fonts.Set(frame.empty, 12, "")
	frame:SetScript("OnLeave", ScheduleHide)
	frame:SetScript("OnHide", function()
		owner, ownerSlot = nil, nil
		ns.TrinketBar.ApplyAlpha()
	end)
	frame:Hide()
	if type(UISpecialFrames) == "table" then
		table.insert(UISpecialFrames, "TimmyUITrinketList")
	end
end

local function Anchor(side)
	frame:ClearAllPoints()
	if side == "DOWN" then
		frame:SetPoint("TOPLEFT", owner, "BOTTOMLEFT", -PAD, OVERLAP)
	elseif side == "UP" then
		frame:SetPoint("BOTTOMLEFT", owner, "TOPLEFT", -PAD, -OVERLAP)
	elseif side == "LEFT" then
		frame:SetPoint("TOPRIGHT", owner, "TOPLEFT", OVERLAP, PAD)
	else
		frame:SetPoint("TOPLEFT", owner, "TOPRIGHT", -OVERLAP, PAD)
	end
end

-- Fills the open list again.
local function Fill()
	local items, hiddenCount = List.Entries(ownerSlot)
	frame:SetScale(ns.db.trinketScale / 100 * ns.db.trinketListScale / 100)
	Anchor(List.Side())
	if #items == 0 then
		for _, cell in ipairs(cells) do
			cell:Hide()
		end
		frame.empty:SetText(hiddenCount > 0 and L.TRINKET_ALL_HIDDEN or L.TRINKET_NONE)
		frame.empty:Show()
		frame:SetSize(math.max(120, frame.empty:GetStringWidth() + 24), 36)
		return
	end
	frame.empty:Hide()
	local columns = math.min(#items, ns.db.trinketColumns)
	local rows = math.ceil(#items / ns.db.trinketColumns)
	local r, g, b = Theme.Accent()
	for index, item in ipairs(items) do
		local cell = cells[index] or NewCell(index)
		local column, row = (index - 1) % ns.db.trinketColumns, math.floor((index - 1) / ns.db.trinketColumns)
		cell:ClearAllPoints()
		cell:SetPoint("TOPLEFT", PAD + column * (SIZE + GAP), -PAD - row * (SIZE + GAP))
		cell.item = item
		cell.icon:SetTexture(item.icon)
		cell.icon:SetDesaturated(item.worn ~= nil or item.hidden == true)
		cell.icon:SetAlpha(item.hidden and 0.35 or 1)
		local rank = Rotation.Rank(ownerSlot, item.id)
		cell.rank:SetText(rank and tostring(rank) or "")
		cell.rank:SetTextColor(r, g, b, 1)
		UpdateCellCooldown(cell)
		cell:Show()
	end
	for index = #items + 1, #cells do
		cells[index].item = nil
		cells[index]:Hide()
	end
	frame:SetSize(columns * (SIZE + GAP) - GAP + 2 * PAD, rows * (SIZE + GAP) - GAP + 2 * PAD)
end

--- Opens the list of `slot` from bar button `button`.
function List.Open(button, slot)
	if not frame then
		Build()
	end
	owner, ownerSlot = button, slot
	Fill()
	frame:Show()
	ns.TrinketBar.ApplyAlpha()
end

function List.Close()
	if frame and frame:IsShown() then
		frame:Hide()
	end
end

--- Whether the list is open; with `slot`, open for that slot.
function List.IsOpen(slot)
	return frame ~= nil and frame:IsShown() and (slot == nil or ownerSlot == slot)
end

--- Right-click on a slot: the list of that slot opens, or closes (in "Right-click" mode; with
--- hover it is open already and stays).
function List.Toggle(button, slot)
	if List.IsOpen(slot) then
		if ns.db.trinketOpen == "CLICK" then
			List.Close()
		end
		return
	end
	List.Open(button, slot)
end

--- The pointer is on bar button `button` (of `slot`): its list opens when the setting says so.
function List.SlotEntered(button, slot)
	local open = ns.db.trinketOpen
	if open == "HOVER" or (open == "SHIFT" and IsShiftKeyDown()) then
		List.Open(button, slot)
	end
end

function List.SlotLeft()
	ScheduleHide()
end

--- Fills the open list again (bags, gear, rotation or settings changed).
function List.Refresh()
	if List.IsOpen() then
		if owner and owner:IsVisible() then
			Fill()
		else
			List.Close()
		end
	end
end

--- Each tick: the cooldowns on the open list; it closes when its button went away.
function List.Tick()
	if not List.IsOpen() then
		return
	end
	if not (owner and owner:IsVisible()) then
		List.Close()
		return
	end
	for _, cell in ipairs(cells) do
		if cell:IsShown() and cell.item then
			UpdateCellCooldown(cell)
		end
	end
end

--- Shift went down or up: with "Shift only", the list under the pointer opens; hidden trinkets
--- show or go.
function List.ModifierChanged()
	if not IsShiftKeyDown() then
		wipe(toggled)
	elseif ns.db.trinketOpen == "SHIFT" and not List.IsOpen() then
		local _, buttons = ns.TrinketBar.Frames()
		for slot, button in pairs(buttons or {}) do
			if button:IsVisible() and button:IsMouseOver() then
				List.Open(button, slot)
				return
			end
		end
	end
	if Hides() then
		List.Refresh()
	end
end

--- For tests: the list frame and its cells.
function List.Frames()
	return frame, cells
end
