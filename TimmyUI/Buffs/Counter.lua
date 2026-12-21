-- Buffs: a small counter of the buffs on you out of those you could have (such as 6/8), shown
-- in dungeons and raids (everywhere with "Show it everywhere") while you're out of combat:
-- the icon of the first one missing (a green tick once all are up) and the count. Half
-- see-through once complete, whole under the mouse. A click opens the list of what's missing
-- (List.lua); a right-click switches the list in use (Presets.lua: until you enter a dungeon or a raid,
-- where the profile's pick for it is used), leaving those picks as they are, or opens the lists.
-- /timmy > Buffs. With nothing to count it shows too (0/0): that right-click is how a list gets
-- switched on.
--
-- It hides in combat and boss encounters: the game hides auras from addons then. Moving it:
-- the Move button or Edit Mode, like the other frames.
local _, ns = ...
local L = ns.L
local Feed = ns.Feed
local Presets = ns.BuffPresets
local Check = ns.BuffCheck

local Buffs = {}
ns.Buffs = Buffs

local WIDTH, HEIGHT = 72, 24
local ICON = 22
local DONE_ALPHA, ALPHA = 0.5, 1
local TICK = "lootroll-icon-checkmark" -- 15 x 13
local GREEN = { 0.4, 0.86, 0.4 }
local AFTER_COMBAT = 1 -- another look this long after a fight: auras can stay hidden a moment
-- Restrictions that hide auras from addons: combat, a boss encounter, a keystone, a PvP match.
local HIDES_AURAS = { [0] = true, [1] = true, [2] = true, [3] = true }
local INACTIVE = Enum and Enum.AddOnRestrictionState and Enum.AddOnRestrictionState.Inactive or 0

local anchor, button, icon, tick, count, font
local result -- the last count shown (Check.Evaluate), nil while hidden
local queued = false
local inCombat = false
local restricted = {} -- restriction type -> true while it hides auras
local timer = 0 -- the weapon enchant timer's generation
local hovered = false

local function Plain(value, kind)
	if issecretvalue and issecretvalue(value) or type(value) ~= kind then
		return nil
	end
	return value
end

local function Restricted()
	return next(restricted) ~= nil
end

local function InScope()
	return ns.db.buffs and (ns.GroupInstance() ~= nil or ns.db.buffsEverywhere)
end

local function ApplyFont()
	if font then
		ns.Fonts.Set(font, 14, "OUTLINE")
	end
end

local function Look()
	if not result then
		return
	end
	local done = #result.missing == 0
	count:SetText(result.active .. "/" .. result.total)
	if done then
		count:SetTextColor(GREEN[1], GREEN[2], GREEN[3])
	else
		count:SetTextColor(1, 1, 1)
	end
	local first = result.missing[1]
	icon:SetShown(not done)
	tick:SetShown(done)
	if first then
		icon:SetTexture(first.icon or "Interface\\Icons\\INV_Misc_QuestionMark")
	end
	button:SetAlpha((done and not hovered) and DONE_ALPHA or ALPHA)
end

-- Hides the counter and its list now (as a fight or an encounter starts).
local function HideNow()
	result = nil
	if button then
		button:Hide()
	end
	if ns.BuffList then
		ns.BuffList.Hide()
	end
end

-- A look again when the next weapon enchant runs out (the game sends no event for that).
local function ArmTimer(at)
	timer = timer + 1
	if not at then
		return
	end
	local generation = timer
	C_Timer.After(math.max(0.1, at - GetTime() + 0.1), function()
		if generation == timer then
			Buffs.Queue()
		end
	end)
end

--- Counts again and shows the counter (or hides it).
function Buffs.Refresh()
	queued = false
	if not button then
		return
	end
	local evaluation
	if InScope() and not inCombat and not Restricted() and not ns.AurasSecret() then
		evaluation = Check.Evaluate((Presets.Active()))
	end
	if not evaluation or evaluation.unknown then
		HideNow()
		ArmTimer(nil)
		return
	end
	result = evaluation
	Look()
	button:Show()
	if ns.BuffList then
		ns.BuffList.Update(evaluation)
	end
	ArmTimer(evaluation.nextExpiry)
end

--- Counts again on the next frame (a burst of events counts once).
function Buffs.Queue()
	if not queued then
		queued = true
		C_Timer.After(0, Buffs.Refresh)
	end
end

--- The last count shown, nil while the counter is hidden.
function Buffs.Result()
	return result
end

--- The counter's frame (what the Mover moves).
function Buffs.Frame()
	return anchor
end

function Buffs.Button()
	return button
end

function Buffs.ResetPosition()
	Feed.ResetFramePosition(anchor, "buffsX", "buffsY")
end

--- Why it shows or not, for /grey status: "shown (3/8, Arcane Dungeon)", "outside dungeons and raids"...
function Buffs.Status()
	local text
	if not ns.db.buffs then
		text = L.BUFFS_STATUS_OFF
	elseif not InScope() then
		text = L.BUFFS_STATUS_OUTSIDE
	elseif inCombat or Restricted() or ns.AurasSecret() then
		text = L.BUFFS_STATUS_HIDDEN
	elseif not result then
		text = L.BUFFS_STATUS_UNKNOWN
	else
		local preset = Presets.Active()
		text = L.BUFFS_STATUS_SHOWN:format(result.active, result.total, preset and preset.name or L.BUFFS_NO_PRESET)
	end
	if result and result.hidden > 0 then
		text = text .. L.BUFFS_STATUS_SECRET:format(result.hidden)
	end
	return text
end

--- For tests: { shown, text, color = { r, g, b }, icon (texture), tick (shown), alpha }.
function Buffs.Shown()
	return {
		shown = button:IsShown(),
		text = count:GetText(),
		color = { count:GetTextColor() },
		icon = icon:IsShown() and icon:GetTexture() or nil,
		tick = tick:IsShown(),
		alpha = button:GetAlpha(),
	}
end

--- The right-click menu: the list in use (marked where the profile uses each), or the lists page.
function Buffs.OpenMenu(owner)
	if not (MenuUtil and MenuUtil.CreateContextMenu) then
		return
	end
	local function IsSelected(value)
		local active = Presets.Active()
		return (active and active.id or 0) == value
	end
	local function Select(value)
		Presets.Use(value ~= 0 and value or nil)
	end
	MenuUtil.CreateContextMenu(owner, function(_, root)
		root:CreateTitle(L.BUFFS_MENU_TITLE)
		root:CreateRadio(L.BUFFS_MENU_NONE, IsSelected, Select, 0)
		for _, preset in ipairs(Presets.All()) do
			root:CreateRadio(preset.name .. Presets.Marks(preset.id), IsSelected, Select, preset.id)
		end
		root:CreateDivider()
		root:CreateButton(L.BUFFS_MENU_EDIT, function()
			if ns.BuffsPage then
				local active = Presets.Active()
				ns.BuffsPage.Open(active and active.id)
			end
		end)
	end)
end

local function Create()
	font = CreateFont("TimmyUIBuffsFont")
	ApplyFont()
	anchor = CreateFrame("Frame", "TimmyUIBuffs", UIParent)
	anchor:SetFrameStrata("MEDIUM")
	anchor:SetSize(WIDTH, HEIGHT)
	anchor:SetMovable(true)
	anchor:SetClampedToScreen(true)
	anchor:SetDontSavePosition(true)
	Feed.PlaceFrame(anchor, "buffsX", "buffsY")

	button = CreateFrame("Button", "TimmyUIBuffsButton", anchor)
	button:SetAllPoints(anchor)
	button:RegisterForClicks("LeftButtonUp", "RightButtonUp")
	icon = button:CreateTexture(nil, "ARTWORK")
	icon:SetSize(ICON, ICON)
	icon:SetPoint("LEFT", button, "LEFT", 0, 0)
	icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
	tick = button:CreateTexture(nil, "ARTWORK")
	tick:SetSize(18, 16)
	tick:SetPoint("CENTER", icon, "CENTER", 0, 0)
	tick:SetAtlas(TICK)
	tick:Hide()
	count = button:CreateFontString(nil, "OVERLAY")
	count:SetFontObject(font)
	count:SetPoint("LEFT", icon, "RIGHT", 4, 0)
	button:SetScript("OnClick", function(self, mouseButton)
		if mouseButton == "RightButton" then
			Buffs.OpenMenu(self)
		elseif ns.BuffList and not InCombatLockdown() then
			ns.BuffList.Toggle()
		end
	end)
	button:SetScript("OnEnter", function(self)
		hovered = true
		self:SetAlpha(ALPHA)
	end)
	button:SetScript("OnLeave", function()
		hovered = false
		Look()
	end)
	button:Hide()

	local box = ns.Mover.Add({
		target = anchor,
		-- Where it will show: outside instances only with Show it everywhere.
		label = function()
			return ns.db.buffsEverywhere and L.BUFFS_MOVER or L.BUFFS_MOVER_INSTANCES
		end,
		xKey = "buffsX",
		yKey = "buffsY",
		layout = function(mover)
			mover:SetSize(WIDTH + 8, HEIGHT + 8)
			mover:ClearAllPoints()
			mover:SetPoint("CENTER", anchor, "CENTER", 0, 0)
		end,
		enabled = function()
			return ns.db.buffs
		end,
	})
	box.sample = box:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
	box.sample:SetPoint("CENTER", box, "CENTER", 0, 0)
	box.sample:SetText("6/8")
	ns.Mover.Update()
end

function Buffs.Init()
	Create()
	if ns.BuffList then
		ns.BuffList.Init()
	end
	ns.RegisterEvent("UNIT_AURA", Buffs.Queue, "player")
	ns.RegisterEvent("UNIT_INVENTORY_CHANGED", Buffs.Queue, "player")
	for _, event in ipairs({
		"GROUP_ROSTER_UPDATE",
		"UNIT_CONNECTION",
		"UNIT_LEVEL",
		"SPELLS_CHANGED",
		"BAG_UPDATE_DELAYED",
		"PLAYER_EQUIPMENT_CHANGED",
		"WEAPON_ENCHANT_CHANGED", -- skipped where the client lacks it
	}) do
		ns.RegisterEvent(event, Buffs.Queue)
	end
	ns.RegisterEvent("PLAYER_ENTERING_WORLD", function()
		ApplyFont()
		Presets.Arrive()
		Buffs.Queue()
	end)
	ns.RegisterEvent("PLAYER_LEAVING_WORLD", function()
		if ns.BuffList then
			ns.BuffList.Hide()
		end
	end)
	-- A preset item's data arrived: its name and the buff it gives are known now.
	ns.RegisterEvent("ITEM_DATA_LOAD_RESULT", function(itemID)
		itemID = Plain(itemID, "number")
		if itemID and Presets.HasItem(itemID) then
			Buffs.Queue()
		end
	end)
	-- Still allowed while PLAYER_REGEN_DISABLED runs: the list's secure buttons hide now.
	ns.RegisterEvent("PLAYER_REGEN_DISABLED", function()
		inCombat = true
		HideNow()
	end)
	ns.RegisterEvent("PLAYER_REGEN_ENABLED", function()
		inCombat = false
		Buffs.Queue()
		C_Timer.After(AFTER_COMBAT, Buffs.Queue)
	end)
	-- Announced before a restriction applies (auras still readable) and after it lifts.
	ns.RegisterEvent("ADDON_RESTRICTION_STATE_CHANGED", function(kind, state)
		kind, state = Plain(kind, "number"), Plain(state, "number")
		if not (kind and HIDES_AURAS[kind]) then
			return
		end
		if state ~= nil and state ~= INACTIVE then
			restricted[kind] = true
			HideNow()
		else
			restricted[kind] = nil
			Buffs.Queue()
		end
	end)
	ns.On("SETTING_CHANGED", function(key)
		if key == "buffs" or key == "buffsEverywhere" then
			Buffs.Queue()
			ns.Mover.Update() -- the box says where it shows
		elseif key == "buffsX" or key == "buffsY" then
			Feed.PlaceFrame(anchor, "buffsX", "buffsY")
		elseif key == "font" then
			ApplyFont()
		end
	end)
	ns.On("BUFF_PRESETS_CHANGED", Buffs.Queue)
	Buffs.Queue()
end
