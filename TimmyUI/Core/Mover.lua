-- Moving the feeds: a frame over each that shows while Blizzard's Edit Mode is open or
-- after /stf move. Drag it, nudge it with the arrow keys while pointing at it (Shift: 10
-- pixels), right-click it to lock them all again. A line down the middle of the screen shows
-- meanwhile: a frame dropped with its middle near it snaps onto it, centred (the line lights up
-- while a dragged frame is that close).
local _, ns = ...
local L = ns.L
local Feed = ns.Feed

local Mover = {}
ns.Mover = Mover

local LINES_EACH_SIDE = 3
local ARROWS = { UP = { 0, 1 }, DOWN = { 0, -1 }, LEFT = { -1, 0 }, RIGHT = { 1, 0 } }
local SNAP = 16 -- how near the middle of the screen (UI units) a frame's middle snaps onto it
local LINE_COLOR = { 0.35, 0.7, 1, 0.5 } -- the boxes' blue
local SNAP_COLOR = { 1, 1, 1, 0.95 } -- a dragged frame would snap

local boxes = {}
local middle -- the line down the middle of the screen
local unlocked = false -- /stf move or an options button
local editMode = false -- Blizzard's Edit Mode is open

local function Border(parent, r, g, b, a)
	for _, points in ipairs({
		{ "TOPLEFT", "TOPRIGHT", nil, 1 },
		{ "BOTTOMLEFT", "BOTTOMRIGHT", nil, 1 },
		{ "TOPLEFT", "BOTTOMLEFT", 1, nil },
		{ "TOPRIGHT", "BOTTOMRIGHT", 1, nil },
	}) do
		local t = parent:CreateTexture(nil, "BORDER")
		t:SetColorTexture(r, g, b, a)
		t:SetPoint(points[1])
		t:SetPoint(points[2])
		if points[3] then
			t:SetWidth(points[3])
		else
			t:SetHeight(points[4])
		end
	end
end

local function UpdateText(box)
	-- TimmyUI's font, at the sizes of the game's fonts these started with.
	ns.Fonts.SetLike(box.label, GameFontNormal)
	if type(box.spec.label) == "function" then
		box.label:SetText(box.spec.label())
	end
	ns.Fonts.SetLike(box.hint, GameFontHighlightSmall)
	ns.Fonts.SetLike(box.coords, GameFontDisableSmall)
	local spec = box.spec
	box.coords:SetText(string.format("%d, %d", ns.db[spec.xKey], ns.db[spec.yKey]))
	box.hint:SetText(unlocked and L.MOVER_HINT or L.MOVER_HINT_EDIT_MODE)
end

local function Shown(box)
	return (unlocked or editMode) and (not box.spec.enabled or box.spec.enabled())
end

-- The line down the middle of the screen: thin and blue, white and wider while a dragged frame
-- would snap onto it.
local function Highlight(on)
	if not middle then
		return
	end
	middle.line:SetColorTexture(unpack(on and SNAP_COLOR or LINE_COLOR))
	middle.line:SetWidth(on and 2 or 1)
	middle.snapping = on
end

local function MiddleLine()
	if not middle then
		middle = CreateFrame("Frame", nil, UIParent)
		middle:SetAllPoints(UIParent)
		middle:SetFrameStrata("FULLSCREEN_DIALOG")
		middle:SetFrameLevel(1) -- under the boxes
		middle.line = middle:CreateTexture(nil, "ARTWORK")
		middle.line:SetPoint("TOP", UIParent, "TOP", 0, 0)
		middle.line:SetPoint("BOTTOM", UIParent, "BOTTOM", 0, 0)
		Highlight(false)
		middle:Hide()
	end
	return middle
end

-- Shows the boxes of the frames that are on while unlocked. Returns whether any shows.
function Mover.Update()
	local any = false
	for _, box in ipairs(boxes) do
		local shown = Shown(box)
		if shown then
			box.spec.layout(box)
			UpdateText(box)
		end
		box:SetShown(shown)
		any = any or shown
	end
	MiddleLine():SetShown(any)
	if not any then
		Highlight(false)
	end
	return any
end

--- The line down the middle of the screen (for tests).
function Mover.MiddleLine()
	return MiddleLine()
end

-- How far `target`'s middle is from the middle of the screen, sideways (UI units), or nil.
local function FromMiddle(target)
	local cx = target:GetCenter()
	local ux = UIParent:GetCenter()
	if not (cx and ux) then
		return nil
	end
	return cx * target:GetEffectiveScale() / UIParent:GetEffectiveScale() - ux
end

local function Near(target)
	local offset = FromMiddle(target)
	return offset ~= nil and math.abs(offset) <= SNAP
end

function Mover.IsUnlocked()
	return unlocked
end

function Mover.Unlock()
	unlocked = true
	Mover.Update()
end

function Mover.Lock()
	unlocked = false
	Mover.Update()
end

function Mover.Toggle()
	if unlocked then
		Mover.Lock()
		ns.Print(L.LOCKED)
		return
	end
	Mover.Unlock()
	if Mover.Update() then
		ns.Print(L.UNLOCKED)
	else
		-- Every frame that moves belongs to a feature that is off.
		Mover.Lock()
		ns.Print(L.MOVE_NOTHING)
	end
end

local function SetKeyboard(box, on)
	-- Keyboard capture can't change during combat lockdown.
	if InCombatLockdown() then
		return
	end
	box:EnableKeyboard(on)
	if on then
		box:SetPropagateKeyboardInput(true)
	end
end

-- A sample row for a box (rows show what the feed will look like there).
function Mover.SampleRow(box)
	local row = CreateFrame("Frame", nil, box)
	row.text, row.icon = Feed.BuildRow(row)
	return row
end

-- Adds a movable box for spec.target (a frame placed by spec.xKey/spec.yKey), named spec.label (a text, or
-- a function giving it as the box shows). spec.layout(box) sizes the box and fills its sample rows;
-- spec.enabled() hides the box while it is false;
-- spec.secure: a secure frame hangs on the target, so it can't be dragged in combat.
-- Returns the box; call Mover.Update() once its sample rows exist.
function Mover.Add(spec)
	local target = spec.target
	local box = CreateFrame("Frame", nil, target)
	box.spec = spec
	-- Above most of the interface, the options window included, so it can be dragged
	-- straight from there.
	box:SetFrameStrata("FULLSCREEN_DIALOG")
	box:EnableMouse(true)
	box:RegisterForDrag("LeftButton")
	box:Hide()

	local fill = box:CreateTexture(nil, "BACKGROUND")
	fill:SetAllPoints()
	fill:SetColorTexture(0.1, 0.45, 0.95, 0.22)
	Border(box, 0.35, 0.7, 1, 0.9)

	box.label = box:CreateFontString(nil, "OVERLAY", "GameFontNormal")
	box.label:SetPoint("BOTTOM", box, "TOP", 0, 4)
	if type(spec.label) == "string" then
		box.label:SetText(spec.label)
	end
	box.hint = box:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	box.hint:SetPoint("TOP", box, "BOTTOM", 0, -4)
	box.coords = box:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
	box.coords:SetPoint("TOPRIGHT", box, "TOPRIGHT", -4, -4)

	box:SetScript("OnDragStart", function()
		if spec.secure and InCombatLockdown() then
			return
		end
		target:StartMoving()
		-- While it moves: the line lights up when a drop here would snap.
		box:SetScript("OnUpdate", function()
			Highlight(Near(target))
		end)
	end)
	box:SetScript("OnDragStop", function()
		target:StopMovingOrSizing()
		box:SetScript("OnUpdate", nil)
		Highlight(false)
		Feed.SaveFramePosition(target, spec.xKey, spec.yKey)
		if math.abs(ns.db[spec.xKey]) <= SNAP and ns.db[spec.xKey] ~= 0 then
			ns.Set(spec.xKey, 0) -- dropped near the middle: centred
			Feed.PlaceFrame(target, spec.xKey, spec.yKey)
		end
		UpdateText(box)
	end)
	box:SetScript("OnMouseUp", function(_, button)
		if button == "RightButton" and unlocked then
			Mover.Lock()
			ns.Print(L.LOCKED)
		end
	end)
	box:SetScript("OnEnter", function()
		SetKeyboard(box, true)
	end)
	box:SetScript("OnLeave", function()
		SetKeyboard(box, false)
	end)
	box:SetScript("OnHide", function()
		SetKeyboard(box, false)
	end)
	box:SetScript("OnKeyDown", function(_, key)
		local step = ARROWS[key]
		if not InCombatLockdown() then
			box:SetPropagateKeyboardInput(step == nil)
		end
		if step then
			local n = IsShiftKeyDown() and 10 or 1
			Feed.NudgeFrame(target, spec.xKey, spec.yKey, step[1] * n, step[2] * n)
			UpdateText(box)
		end
	end)

	boxes[#boxes + 1] = box
	return box
end

------------------------------------------------------------------------------
-- The alerts feed's box: both lanes, with a sample line on each side of the middle line.

local function StatusLayout(box)
	local height = Feed.LineHeight()
	box:SetSize(Feed.WIDTH, 2 * LINES_EACH_SIDE * height + 2 * Feed.LANE_GAP)
	box:ClearAllPoints()
	box:SetPoint("CENTER", Feed.Root(), "CENTER", 0, 0)
	local up = ns.db.grow == "UP"
	local eventSample = ns.ActiveRules("combatStart")[1]
	local gainedSample = ns.ActiveRules("buffGained")[1]
	local r, g, b = ns.HexToRGB(ns.DEFAULT_COLORS.combatStart)
	local event = eventSample and ns.MessageFor(eventSample) or { text = L.DEFAULT_COMBAT_START, r = r, g = g, b = b }
	r, g, b = ns.HexToRGB(ns.DEFAULT_COLORS.buffGained)
	local gained = gainedSample and ns.MessageFor(gainedSample)
		or { text = L.SAMPLE_GAINED, icon = ns.SpellIcon(10060), r = r, g = g, b = b }
	for _, sample in ipairs({ { box.eventRow, event, up }, { box.gainedRow, gained, not up } }) do
		local row, message, above = sample[1], sample[2], sample[3]
		row:ClearAllPoints()
		row:SetSize(Feed.WIDTH, height)
		if above then
			row:SetPoint("BOTTOM", box, "CENTER", 0, Feed.LANE_GAP)
		else
			row:SetPoint("TOP", box, "CENTER", 0, -Feed.LANE_GAP)
		end
		Feed.FillRow(row, row.text, row.icon, message)
	end
end

-- Whether any message is on (the alerts feed has nothing to show otherwise).
local function AnyMessage()
	for _, rule in ipairs(ns.Rules()) do
		if rule.enabled then
			return true
		end
	end
	return false
end

function Mover.Init()
	local box = Mover.Add({
		target = Feed.Root(),
		label = L.MOVER_LABEL,
		xKey = "x",
		yKey = "y",
		layout = StatusLayout,
		enabled = AnyMessage,
	})
	local centre = box:CreateTexture(nil, "ARTWORK")
	centre:SetColorTexture(0.35, 0.7, 1, 0.5)
	centre:SetHeight(1)
	centre:SetPoint("LEFT", box, "LEFT", 6, 0)
	centre:SetPoint("RIGHT", box, "RIGHT", -6, 0)
	box.eventRow = Mover.SampleRow(box)
	box.gainedRow = Mover.SampleRow(box)
	Mover.Update()

	-- Keyboard capture can't be switched during combat, so it ends as combat starts (still
	-- allowed while PLAYER_REGEN_DISABLED runs); otherwise a pointer resting on a box could
	-- keep keys from reaching the game for the whole fight.
	ns.RegisterEvent("PLAYER_REGEN_DISABLED", function()
		for _, each in ipairs(boxes) do
			SetKeyboard(each, false)
		end
	end)

	if EventRegistry and EventRegistry.RegisterCallback then
		EventRegistry:RegisterCallback("EditMode.Enter", function()
			editMode = true
			Mover.Update()
		end, Mover)
		EventRegistry:RegisterCallback("EditMode.Exit", function()
			editMode = false
			Mover.Update()
		end, Mover)
	end

	ns.On("SETTING_CHANGED", function(key)
		if key ~= "hold" and key ~= "fade" then
			Mover.Update()
		end
	end)
	ns.On("RULES_CHANGED", Mover.Update)
end
