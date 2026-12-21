-- Trinkets > the bar: your two trinkets, top then bottom. A click (or the button's key, Esc > Key
-- Bindings > TimmyUI) uses the trinket; the right button never does. Pointing at a button opens
-- its list (Trinkets/List.lua); right-click cancels the slot's waiting swap, else opens or closes
-- the list; Alt+right-click starts or stops the slot's rotation (or lets go of a trinket it holds).
-- Shift+drag moves the bar (unless locked), as do /grey move and Edit Mode.
--
-- Each button shows the trinket's cooldown with its own numbers, the swap waiting for the slot
-- (the incoming trinket's icon, bottom right), the rotation running (arrows, bottom left), a lock
-- while the rotation holds the trinket until you use it (click it to let go), the key that uses it
-- (top right) and a flash when it is ready.
--
-- The buttons are secure action buttons (using an item can't be done from addon code otherwise),
-- so the game won't let addons show, hide, move or resize the bar in combat: the in-combat and
-- out-of-combat display modes use the game's visibility rule, and changes made during a fight
-- (settings, a profile switch) take effect when it ends.
local _, ns = ...
local L = ns.L
local Items = ns.TrinketItems
local Swap = ns.TrinketSwap
local Rotation = ns.TrinketRotation
local Feed = ns.Feed
local Popover = ns.Popover
local Theme = ns.Theme

local Bar = {}
ns.TrinketBar = Bar

local SIZE = 36
local INSET = 4 -- the background's margin
local FLASH = 0.8 -- seconds the ready flash lasts
local KEY_DELAY = 0.3 -- action bar changes come in bursts
local NAMES = { [13] = "TimmyUITrinket13", [14] = "TimmyUITrinket14" }
local DRIVERS = { COMBAT = "[combat] show; hide", NOCOMBAT = "[combat] hide; show" }
local BLACK = { 0, 0, 0, 1 }
local PANEL = { 0.069, 0.058, 0.047, 0.85 }
local LOCK = "Interface\\PetBattles\\PetBattle-LockIcon"
local ARROWS = "Interface\\Buttons\\UI-RefreshButton"

local anchor -- placed by trinketX/Y; the bar and the mover's box hang on it
local bar -- secure holder of the buttons (its visibility rule)
local buttons = {} -- [slot] = button
local driver -- the visibility rule registered now
local deferred = false -- layout or visibility waiting for the end of combat
local fight = false -- between PLAYER_REGEN_DISABLED and PLAYER_REGEN_ENABLED
local alphaSet
local keysPending = false
local laidPixel -- a screen pixel in the bar's units, when it was laid out

local Secret = Items.Secret

--- The time a cooldown shows: "12m" from 10 minutes, "4:05" from a minute, "42" below.
function Bar.TimeText(left)
	local whole = math.max(1, math.ceil(left - 0.001)) -- a hair over a whole second doesn't count
	if left >= 600 then
		return ("%dm"):format(math.ceil(whole / 60))
	elseif left >= 60 then
		return ("%d:%02d"):format(math.floor(whole / 60), whole % 60)
	end
	return tostring(whole)
end

local function Font(text, size)
	ns.Fonts.Set(text, size, "OUTLINE")
end

local function ApplyFonts()
	for _, button in pairs(buttons) do
		Font(button.time, 14)
		Font(button.key, 10)
	end
end

------------------------------------------------------------------------------
-- What the buttons show

local function UpdateCooldown(button, start, duration)
	local left = Items.Remaining(start, duration)
	if left == nil or left <= 0 then
		if button.cdStart then
			button.cooldown:Clear()
			button.cdStart, button.cdDuration = nil, nil
		end
		button.time:SetText("")
		return
	end
	if button.cdStart ~= start or button.cdDuration ~= duration then
		button.cooldown:SetCooldown(start, duration)
		button.cdStart, button.cdDuration = start, duration
	end
	button.time:SetText(ns.db.trinketNumbers and Bar.TimeText(left) or "")
end

local function UpdateButton(button)
	local slot = button.slot
	local id = Items.Worn(slot)
	button.icon:SetTexture(id and GetInventoryItemTexture("player", slot) or Items.EmptyTexture(slot))
	UpdateCooldown(button, Items.SlotCooldown(slot))
	local waiting = Swap.Waiting(slot)
	if waiting then
		button.incoming.icon:SetTexture(waiting.icon or Items.Info(waiting.id).icon)
	end
	button.incoming:SetShown(waiting ~= nil)
	button.lock:SetShown(Rotation.ShowsLock(slot))
	button.arrows:SetShown(Rotation.Runs(slot))
end

--- Shows what the slots wear, their cooldowns and marks (each tick, and as they change).
function Bar.Refresh()
	if not bar then
		return
	end
	-- The UI scale changed (EllesmereUI sets it after login, without an event), or the screen.
	if laidPixel ~= Popover.Pixel(bar) then
		Bar.Layout()
	end
	for _, button in pairs(buttons) do
		UpdateButton(button)
	end
end

--- Flashes the button of `slot` (its trinket is ready).
function Bar.Flash(slot)
	local button = buttons[slot]
	if not button then
		return
	end
	button.flash:Show()
	button.flashUntil = GetTime() + FLASH
	C_Timer.After(FLASH, function()
		if button.flashUntil and GetTime() >= button.flashUntil - 0.01 then
			button.flash:Hide()
		end
	end)
end

------------------------------------------------------------------------------
-- Keys: the button's own, else the key of an action bar button that uses the slot

-- Action bar buttons whose key can be read: the game's bars (name, binding), EllesmereUI's (its
-- buttons know their binding) and other bar addons' (their buttons show their key).
local ACTION_BARS = {
	{ "ActionButton", "ACTIONBUTTON", 12 },
	{ "MultiBarBottomLeftButton", "MULTIACTIONBAR1BUTTON", 12 },
	{ "MultiBarBottomRightButton", "MULTIACTIONBAR2BUTTON", 12 },
	{ "MultiBarRightButton", "MULTIACTIONBAR3BUTTON", 12 },
	{ "MultiBarLeftButton", "MULTIACTIONBAR4BUTTON", 12 },
	{ "MultiBar5Button", "MULTIACTIONBAR5BUTTON", 12 },
	{ "MultiBar6Button", "MULTIACTIONBAR6BUTTON", 12 },
	{ "MultiBar7Button", "MULTIACTIONBAR7BUTTON", 12 },
	{ "EABButton", nil, 180 },
	{ "BT4Button", nil, 180 },
	{ "DominosActionButton", nil, 168 },
}
for index = 1, 15 do
	ACTION_BARS[#ACTION_BARS + 1] = { "ElvUI_Bar" .. index .. "Button", nil, 12 }
end

local function Readable(value)
	return value ~= nil and not Secret(value)
end

--- Whether macro text `body` uses equipment slot `slot`: "/use 13", "/use [mod:shift] 14"...
function Bar.MacroUsesSlot(body, slot)
	if type(body) ~= "string" then
		return false
	end
	local wanted = tostring(slot)
	for line in body:gmatch("[^\r\n]+") do
		local command, rest = line:match("^%s*/(%a+)%s+(.*)$")
		command = command and command:lower()
		if command == "use" or command == "cast" then
			for part in (rest .. ";"):gmatch("([^;]*);") do
				if part:gsub("%b[]", ""):match("^%s*(.-)%s*$") == wanted then
					return true
				end
			end
		end
	end
	return false
end

-- Whether action `action` uses equipment slot `slot`: the item worn there, or a macro for it.
local function ActionUsesSlot(action, slot, worn)
	local ok, kind, id = pcall(GetActionInfo, action)
	if not ok or not Readable(kind) or not Readable(id) then
		return false
	end
	if kind == "item" then
		return worn ~= nil and id == worn
	end
	if kind ~= "macro" or not GetMacroInfo then
		return false
	end
	local found, _, _, body = pcall(GetMacroInfo, id)
	return found and Readable(body) and Bar.MacroUsesSlot(body, slot) or false
end

local function KeyText(key)
	if not Readable(key) or key == "" then
		return nil
	end
	return GetBindingText and GetBindingText(key, 1) or key
end

-- The key of the first action bar button that uses `slot`, or nil.
local function ActionBarKey(slot)
	if not GetActionInfo then
		return nil
	end
	local worn = Items.Worn(slot)
	for _, each in ipairs(ACTION_BARS) do
		local prefix, command, count = each[1], each[2], each[3]
		for index = 1, count do
			local button = _G[prefix .. index]
			if not button then
				if index == 1 then
					break
				end
			else
				local action = button.action
				if type(action) ~= "number" and button.GetAttribute then
					local ok, value = pcall(button.GetAttribute, button, "action")
					action = ok and tonumber(value) or nil
				end
				if type(action) == "number" and ActionUsesSlot(action, slot, worn) then
					local binding = command and command .. index or button.commandName
					local key = type(binding) == "string" and KeyText(GetBindingKey(binding))
					if not key and button.GetName then
						key = KeyText(GetBindingKey("CLICK " .. button:GetName() .. ":LeftButton"))
					end
					if key then
						return key
					end
					local hotkey = button.HotKey
					local ok, text = pcall(function()
						return hotkey and hotkey:GetText()
					end)
					if ok and Readable(text) and type(text) == "string" and text ~= "" and text ~= RANGE_INDICATOR then
						return text
					end
				end
			end
		end
	end
	return nil
end

--- The key shown on the button of `slot` ("" for none).
function Bar.KeyFor(slot)
	if not ns.db.trinketKeys then
		return ""
	end
	return KeyText(GetBindingKey("CLICK " .. NAMES[slot] .. ":LeftButton")) or ActionBarKey(slot) or ""
end

function Bar.UpdateKeys()
	keysPending = false
	for slot, button in pairs(buttons) do
		button.key:SetText(Bar.KeyFor(slot))
	end
end

--- Keys, action bars or macros changed: the keys are read again a moment later.
function Bar.KeysChanged()
	if not bar or keysPending then
		return
	end
	keysPending = true
	C_Timer.After(KEY_DELAY, Bar.UpdateKeys)
end

------------------------------------------------------------------------------
-- Layout, visibility, opacity

-- Out of combat only (the bar is secure); otherwise when the fight ends.
local function Secure(fn)
	if InCombatLockdown() then
		deferred = true
		return false
	end
	fn()
	return true
end

-- The bar's width and height, whether it is horizontal, and the space between the buttons, in the bar's
-- units. The setting is in screen pixels, whatever the UI's scale and the bar's.
local function Size()
	local horizontal = ns.db.trinketLayout ~= "VERTICAL"
	local gap = ns.db.trinketGap * Popover.Pixel(bar)
	local length, thickness = 2 * SIZE + gap + 2 * INSET, SIZE + 2 * INSET
	if horizontal then
		return length, thickness, true, gap
	end
	return thickness, length, false, gap
end

-- Puts the bar at its place, the first button's corner on a whole screen pixel: from between two, a space of
-- 1 pixel could show as none or as 2.
local function Place()
	Feed.PlaceFrame(anchor, "trinketX", "trinketY")
	local x, y = anchor:GetCenter()
	local right, up = 0, 0
	if x and y then
		local pixel = Popover.Pixel(bar)
		local share = anchor:GetEffectiveScale() / bar:GetEffectiveScale() -- of the anchor's units in the bar's
		local function Rest(edge)
			return (math.floor(edge / pixel + 0.5) - edge / pixel) * pixel
		end
		right = Rest(x * share - bar:GetWidth() / 2 + INSET)
		up = Rest(y * share + bar:GetHeight() / 2 - INSET)
	end
	bar:ClearAllPoints()
	bar:SetPoint("CENTER", anchor, "CENTER", right, up)
end

local function DoLayout()
	local scale = ns.db.trinketScale / 100
	bar:SetScale(scale) -- first: the size of a screen pixel in the bar's units depends on it
	local width, height, horizontal, gap = Size()
	bar:SetSize(width, height)
	for index, slot in ipairs(Items.SLOTS) do
		local button = buttons[slot]
		local offset = INSET + (index - 1) * (SIZE + gap)
		button:ClearAllPoints()
		if horizontal then
			button:SetPoint("LEFT", bar, "LEFT", offset, 0)
		else
			button:SetPoint("TOP", bar, "TOP", 0, -offset)
		end
	end
	anchor:SetSize(width * scale, height * scale)
	Place()
	laidPixel = Popover.Pixel(bar)
	bar.background:SetShown(ns.db.trinketBackground)
	for _, edge in ipairs(bar.edges) do
		edge:SetShown(ns.db.trinketBackground)
	end
end

--- Sizes and places the bar for the settings (when the fight is over).
function Bar.Layout()
	if bar then
		Secure(DoLayout)
	end
end

local function DoVisibility()
	local wanted = ns.Trinkets.Active() and DRIVERS[ns.db.trinketShow] or nil
	if driver and driver ~= wanted then
		UnregisterStateDriver(bar, "visibility")
		driver = nil
	end
	if wanted then
		if driver ~= wanted then
			RegisterStateDriver(bar, "visibility", wanted)
			driver = wanted
		end
	else
		bar:SetShown(ns.Trinkets.Active())
	end
end

--- Shows or hides the bar for the settings (when the fight is over).
function Bar.ApplyVisibility()
	if bar then
		Secure(DoVisibility)
	end
end

local function Pointed()
	if not bar or not bar:IsVisible() then
		return false
	end
	for _, button in pairs(buttons) do
		if button:IsMouseOver() then
			return true
		end
	end
	return ns.TrinketList ~= nil and ns.TrinketList.IsOpen()
end

--- The bar's opacity: out of combat or in combat, full while you point at it or its list is open.
--- Set only when it changes (other addons may fade the screen too).
function Bar.ApplyAlpha(force)
	if not bar then
		return
	end
	local alpha = ((fight or InCombatLockdown()) and ns.db.trinketCombatAlpha or ns.db.trinketAlpha) / 100
	if alpha < 1 and Pointed() then
		alpha = 1
	end
	if force or alphaSet ~= alpha then
		bar:SetAlpha(alpha)
		alphaSet = alpha
	end
end

--- The fight starts (true) or ends (false): opacity, and what waited for the end.
function Bar.Fight(on)
	fight = on
	Bar.ApplyAlpha()
	if not on and bar and deferred then
		deferred = false
		DoLayout()
		DoVisibility()
	end
end

------------------------------------------------------------------------------
-- Building

local function SlotName(slot)
	return slot == 13 and L.TRINKET_TOP or L.TRINKET_BOTTOM
end

local function StartMove()
	if ns.db.trinketLocked or InCombatLockdown() or not IsShiftKeyDown() then
		return
	end
	anchor:StartMoving()
	anchor.moving = true
end

local function StopMove()
	if anchor.moving then
		anchor.moving = nil
		anchor:StopMovingOrSizing()
		Feed.SaveFramePosition(anchor, "trinketX", "trinketY")
	end
end

-- The slot's tooltip: the trinket (or the empty slot), the swap waiting for it, and the clicks.
local function ShowTooltip(button)
	local list = ns.TrinketList
	if not list.OwnTooltip(button, list.TooltipAnchor()) then
		return
	end
	local slot = button.slot
	if Items.Worn(slot) then
		GameTooltip:SetInventoryItem("player", slot)
	else
		GameTooltip:SetText(L.TRINKET_EMPTY:format(SlotName(slot)), 1, 1, 1)
	end
	local waiting = Swap.Waiting(slot)
	if waiting then
		GameTooltip:AddLine(L.TRINKET_TIP_WAITING:format(waiting.name or Items.Name(waiting.id)), 1, 0.82, 0)
	end
	GameTooltip:AddLine(L.TRINKET_TIP_SLOT, 0.6, 0.78, 1, true)
	if Rotation.ShowsLock(slot) then
		GameTooltip:AddLine(L.TRINKET_TIP_HELD, 0.55, 1, 0.55, true)
	elseif #Rotation.List(slot) > 0 then
		GameTooltip:AddLine(
			Rotation.Runs(slot) and L.TRINKET_TIP_ROTATION_ON or L.TRINKET_TIP_ROTATION_OFF,
			0.55,
			1,
			0.55,
			true
		)
	end
	GameTooltip:Show()
end

local function Hover(button, on)
	local r, g, b = Theme.Accent()
	if on then
		Theme.Recolor(button.edges, r, g, b, 1)
	else
		Theme.Recolor(button.edges, unpack(BLACK))
	end
	Bar.ApplyAlpha()
end

local function NewButton(slot)
	local button = CreateFrame("Button", NAMES[slot], bar, "SecureActionButtonTemplate")
	button:SetSize(SIZE, SIZE)
	button.slot = slot
	-- The left button only ("*": with any modifier, so keys with Shift and such work too); a
	-- plain "type" would use the trinket on a right-click as well.
	button:SetAttribute("*type1", "macro")
	button:SetAttribute("*macrotext1", "/use " .. slot)
	button:RegisterForClicks("AnyUp", "AnyDown")
	button:RegisterForDrag("LeftButton")
	Theme.Fill(button, BLACK)
	button.icon = button:CreateTexture(nil, "ARTWORK")
	button.icon:SetPoint("TOPLEFT", 1, -1)
	button.icon:SetPoint("BOTTOMRIGHT", -1, 1)
	button.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
	button.edges = Theme.Border(button, BLACK)
	button.cooldown = CreateFrame("Cooldown", nil, button, "CooldownFrameTemplate")
	button.cooldown:SetPoint("TOPLEFT", 1, -1)
	button.cooldown:SetPoint("BOTTOMRIGHT", -1, 1)
	button.cooldown:SetDrawEdge(false)
	button.cooldown:SetDrawBling(false)
	button.cooldown:SetHideCountdownNumbers(true)
	-- Above the cooldown's swipe: the numbers and marks.
	local top = CreateFrame("Frame", nil, button)
	top:SetAllPoints()
	top:SetFrameLevel(button:GetFrameLevel() + 3)
	button.top = top
	button.time = top:CreateFontString(nil, "OVERLAY")
	button.time:SetPoint("CENTER", 0, 0)
	button.key = top:CreateFontString(nil, "OVERLAY")
	button.key:SetPoint("TOPRIGHT", -2, -3)
	button.key:SetJustifyH("RIGHT")
	button.arrows = top:CreateTexture(nil, "OVERLAY")
	button.arrows:SetSize(12, 12)
	button.arrows:SetPoint("BOTTOMLEFT", 2, 2)
	button.arrows:SetTexture(ARROWS)
	button.arrows:SetVertexColor(Theme.Accent())
	button.arrows:Hide()
	button.flash = top:CreateTexture(nil, "OVERLAY")
	button.flash:SetAllPoints()
	button.flash:SetColorTexture(1, 1, 1, 0.35)
	button.flash:SetBlendMode("ADD")
	button.flash:Hide()
	-- The swap waiting for the slot: the incoming trinket, small, bottom right.
	local incoming = CreateFrame("Frame", nil, top)
	incoming:SetSize(16, 16)
	incoming:SetPoint("BOTTOMRIGHT", 3, -3)
	Theme.Fill(incoming, BLACK)
	incoming.icon = incoming:CreateTexture(nil, "ARTWORK")
	incoming.icon:SetPoint("TOPLEFT", 1, -1)
	incoming.icon:SetPoint("BOTTOMRIGHT", -1, 1)
	incoming.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
	incoming.edges = Theme.Border(incoming, { Theme.Accent() })
	incoming:Hide()
	button.incoming = incoming
	-- The rotation holds the trinket until you use it: a lock, top left; a click lets it go.
	local lock = CreateFrame("Button", nil, top)
	lock:SetSize(14, 14)
	lock:SetPoint("TOPLEFT", -3, 3)
	lock.icon = lock:CreateTexture(nil, "OVERLAY")
	lock.icon:SetAllPoints()
	lock.icon:SetTexture(LOCK)
	lock:SetScript("OnClick", function()
		Rotation.Resume(slot)
	end)
	lock:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		GameTooltip:SetText(L.TRINKET_LOCK)
		GameTooltip:AddLine(L.TRINKET_LOCK_TIP, 0.85, 0.85, 0.85, true)
		GameTooltip:Show()
	end)
	lock:SetScript("OnLeave", GameTooltip_Hide)
	lock:Hide()
	button.lock = lock

	-- Right-click (on its release: the button gets both halves of a click).
	button:HookScript("OnClick", function(self, mouse, down)
		if mouse ~= "RightButton" or down then
			return
		end
		if IsAltKeyDown() then
			Rotation.ToggleSlot(slot)
		elseif not Swap.Cancel(slot) then
			ns.TrinketList.Toggle(self, slot)
		end
		Bar.Refresh()
	end)
	button:SetScript("OnDragStart", StartMove)
	button:SetScript("OnDragStop", StopMove)
	button:SetScript("OnEnter", function(self)
		Hover(self, true)
		ns.TrinketList.SlotEntered(self, slot)
		ShowTooltip(self)
	end)
	button:SetScript("OnLeave", function(self)
		Hover(self, false)
		GameTooltip:Hide()
		ns.TrinketList.SlotLeft()
	end)
	buttons[slot] = button
	return button
end

local function MoverLayout(box)
	local width, height = Size()
	local scale = ns.db.trinketScale / 100
	box:SetSize(width * scale, height * scale)
	box:ClearAllPoints()
	box:SetPoint("CENTER", anchor, "CENTER", 0, 0)
end

--- Builds the bar (out of combat). Returns whether it is built.
function Bar.Build()
	if bar then
		return true
	end
	if InCombatLockdown() then
		return false
	end
	anchor = CreateFrame("Frame", "TimmyUITrinketAnchor", UIParent)
	anchor:SetMovable(true)
	anchor:SetDontSavePosition(true) -- its place is the profile's, not the game's own copy of it
	anchor:SetClampedToScreen(true)
	bar = CreateFrame("Frame", "TimmyUITrinketBar", UIParent, "SecureHandlerStateTemplate")
	bar:SetFrameStrata("MEDIUM")
	bar.background = Theme.Fill(bar, PANEL)
	bar.edges = Theme.Border(bar, BLACK)
	bar:Hide()
	for _, slot in ipairs(Items.SLOTS) do
		NewButton(slot)
	end
	ApplyFonts()
	DoLayout()
	ns.Mover.Add({
		target = anchor,
		label = L.TRINKET_MOVER,
		xKey = "trinketX",
		yKey = "trinketY",
		layout = MoverLayout,
		enabled = function()
			return ns.Trinkets.Active()
		end,
		secure = true,
	})
	ns.Mover.Update()
	Theme.OnAccent(function()
		for _, button in pairs(buttons) do
			button.arrows:SetVertexColor(Theme.Accent())
			Theme.Recolor(button.incoming.edges, Theme.Accent())
		end
	end)
	Bar.UpdateKeys()
	return true
end

--- A setting changed.
function Bar.SettingChanged(key)
	if not bar then
		return
	end
	if key == "trinketX" or key == "trinketY" then
		if not InCombatLockdown() then
			Place()
		end
	elseif key == "trinketScale" or key == "trinketLayout" or key == "trinketGap" or key == "trinketBackground" then
		Bar.Layout()
		ns.Mover.Update()
	elseif key == "trinketShow" or key == "trinkets" then
		Bar.ApplyVisibility()
	elseif key == "trinketAlpha" or key == "trinketCombatAlpha" then
		Bar.ApplyAlpha()
	elseif key == "trinketKeys" then
		Bar.UpdateKeys()
	elseif key == "trinketNumbers" then
		Bar.Refresh()
	elseif key == "font" then
		ApplyFonts()
	end
end

function Bar.ResetPosition()
	ns.Set("trinketX", ns.DEFAULTS.trinketX)
	ns.Set("trinketY", ns.DEFAULTS.trinketY)
end

--- For tests: the bar, its buttons and its anchor.
function Bar.Frames()
	return bar, buttons, anchor
end
