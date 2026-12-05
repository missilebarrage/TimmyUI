-- Buff-gained messages, shown by Blizzard's custom aura container.
--
-- In combat the game hides aura data from addons, but its aura container can still find a
-- buff on you by spell ID and display it. Every buff-gained message gets an aura group in
-- the container that matches only its spells and shows at most one row. A row is one of the
-- container's aura buttons; its "duration text" is this addon's message. The game shows the
-- button while the buff is on you and draws the text itself, coloured through a curve over
-- the buff's elapsed time: full colour for the "show for" time, then fading to nothing. The
-- addon never learns when a buff arrives, which is the point of the design.
--
-- Tying the fade to the buff's own age (not to an animation started on arrival) matters: the
-- container rebuilds every row on many events (UNIT_FLAGS when combat starts or ends, stuns,
-- PvP flags, loading screens, filter changes). A rebuilt row of a buff that is already old
-- is evaluated at its age and stays invisible.
--
-- Rules the container enforces (Blizzard_AuraContainer):
-- * Its buttons refuse calls from addon code while aura data is secret, except inside
--   initializeFrame. Restyling rows therefore waits until combat ends.
-- * Groups can't be removed: unused ones are disabled and reused for later messages.
-- * A row disappears with its buff, so a buff used up quickly shortens its message.
-- * Duration text needs a duration: buffs without one (permanent auras) show nothing.
-- * A row keeps its line in the lane while its buff lasts, faded or not. So whenever aura
--   data is readable (out of combat, and just before combat starts) the rows are put in an
--   order where that can't leave an empty line above a message: buffs you don't have first
--   (anything gained in combat lands right under the centre line), then messages showing
--   now (newest first), then buffs you have had for a while (longest left last). During
--   combat the order can't change; two buffs gained in that fight keep the list order.
--
-- Whether the game applies the curve's alpha isn't documented, so at start-up the addon runs
-- the same binding on a font string of its own (readable, unlike the rows) and looks at what
-- changed. If the alpha isn't applied, rows fall back to an alpha animation the container
-- plays when a buff arrives: it fades, but the container's rebuilds replay it for buffs you
-- still have.
local _, ns = ...
local Feed = ns.Feed

local Gains = {}
ns.Gains = Gains

local GROUP_PREFIX = "stf"
local FILTER = "HELPFUL"
local UPDATE_INTERVAL = 0.05 -- seconds between the game's text updates (smooth fades)
local ICON_CROP = ":0:0:0:64:64:5:59:5:59" -- after the height: width, offset, size, trim
local ANY_VALUE = -1e9 -- the formatter's rule applies to every duration value
local RESTRICTION_ACTIVATING = Enum and Enum.AddOnRestrictionState and Enum.AddOnRestrictionState.Activating or 1

local lane, container
local groups = {} -- [i] = { key, rows = {}, rule, spellsKey, enabled }
local pending = false -- a change waiting for aura data to be readable
local broken = false
-- How rows fade: "age" (the duration text binding) or "animation" (the fallback); and where
-- the binding put the curve's alpha ("alpha", "vertex", "text", "none"; nil = not tested).
local mode, channel = "animation", nil

-- Whether buff-gained messages come from the aura container (else Tracker reads them).
function Gains.Available()
	return container ~= nil and not broken
end

-- Rows can be changed when aura data isn't secret (or inside initializeFrame).
local function CanTouchRows()
	return not ns.AurasSecret()
end

local function LayoutOptions(index)
	return { layoutIndex = index, elementWidth = Feed.WIDTH, elementHeight = Feed.LineHeight() }
end

local function SpellsKey(rule)
	return table.concat(rule.spells, ",")
end

local function SpellSet(rule)
	local set = {}
	for _, id in ipairs(rule.spells) do
		set[id] = true
	end
	return set
end

-- Inline icons fade with the text unless only the glyph colour fades.
local function InlineIcons()
	return mode == "animation" or channel ~= "text"
end

-- The row's text: the icon inline (so it fades with the words) and the message.
function Gains.RowText(message)
	if ns.db.icons and message.icon and InlineIcons() then
		return string.format("|T%s:0%s|t %s", tostring(message.icon), ICON_CROP, message.text)
	end
	return message.text
end

-- Full colour from the buff's start until the "show for" time, then a fade to nothing.
local function FadeCurve(r, g, b)
	local curve = C_CurveUtil.CreateColorCurve()
	curve:SetType(Enum.LuaCurveType.Linear)
	local hold = ns.db.hold
	curve:AddPoint(0, CreateColor(r, g, b, 1))
	curve:AddPoint(hold, CreateColor(r, g, b, 1))
	curve:AddPoint(hold + math.max(ns.db.fade, 0.05), CreateColor(r, g, b, 0))
	return curve
end

-- Duration-text options that make the game draw `message`: a formatter whose one rule is
-- the text itself (no number in it; "%" doubled), and the fade curve over elapsed time.
local function TextOptions(message)
	local formatter = C_StringUtil.CreateNumericRuleFormatter()
	formatter:SetBreakpoints({ { threshold = ANY_VALUE, format = Gains.RowText(message):gsub("%%", "%%%%") } })
	local binding = C_DurationUtil.CreateDurationTextBinding()
	binding:SetUpdateInterval(UPDATE_INTERVAL)
	return {
		binding = binding,
		textFormatter = formatter,
		textColor = {
			curve = FadeCurve(message.r, message.g, message.b),
			property = Enum.DurationTextBindingProperty.ElapsedDuration,
		},
	}
end

-- Runs the duration text binding on a hidden font string of our own, for a buff 50 seconds
-- old, and reports where the curve's alpha (0 by then) ended up.
local function ProbeFade()
	if not (C_DurationUtil and C_DurationUtil.CreateDuration and C_DurationUtil.CreateDurationTextBinding) then
		return nil
	end
	local ok, result = pcall(function()
		local frame = CreateFrame("Frame", nil, UIParent)
		frame:Hide()
		local fs = frame:CreateFontString(nil, "OVERLAY")
		fs:SetFontObject(Feed.Font())
		local options = TextOptions({ text = "probe", r = 1, g = 1, b = 1 })
		local duration = C_DurationUtil.CreateDuration()
		duration:SetTimeFromStart(GetTime() - 50, 100, 1)
		local binding = options.binding
		binding:SetFontString(fs)
		binding:SetDuration(duration)
		binding:SetFormatter(options.textFormatter)
		binding:SetTextColorCurve(options.textColor.curve, options.textColor.property)
		binding:SetEnabled(true)
		binding:UpdateFontString()
		binding:SetEnabled(false)
		local alpha = fs:GetAlpha()
		local _, _, _, vertexAlpha = fs:GetVertexColor()
		local _, _, _, textAlpha = fs:GetTextColor()
		if issecretvalue and (issecretvalue(alpha) or issecretvalue(vertexAlpha) or issecretvalue(textAlpha)) then
			return "secret" -- can't be read: trust the binding
		end
		local function faded(value)
			return type(value) == "number" and value < 0.5
		end
		if faded(alpha) then
			return "alpha"
		elseif faded(vertexAlpha) then
			return "vertex"
		elseif faded(textAlpha) then
			return "text"
		end
		return "none"
	end)
	return ok and result or nil
end

local BLANK = { text = "", r = 1, g = 1, b = 1 }

local function StyleRow(group, row)
	local button = row.button
	button:SetSize(Feed.WIDTH, Feed.LineHeight())
	local message = group.rule and ns.MessageFor(group.rule) or BLANK
	if mode == "age" then
		local ok, err = pcall(button.SetDurationText, button, row.text, TextOptions(message))
		row.styled = ok
		row.error = not ok and err or nil
	else
		row.styled = pcall(row.text.SetText, row.text, Gains.RowText(message))
		pcall(row.text.SetTextColor, row.text, message.r, message.g, message.b, 1)
		if row.hold then
			pcall(Feed.SetTiming, row.hold, row.fade)
		end
	end
end

-- Builds one row inside a new aura button. Called by the container while it creates the
-- button (the one moment every call on it is allowed), in or out of combat.
local function InitRow(group, button)
	-- Every button is the same kind: if the first can't take duration text, none can.
	if mode == "age" and not button.SetDurationText then
		mode = "animation"
	end
	pcall(button.EnableMouse, button, false) -- no clicks or aura tooltips
	local holder = CreateFrame("Frame", nil, button)
	holder:SetAllPoints(button)
	local text = holder:CreateFontString(nil, "OVERLAY")
	text:SetFontObject(Feed.Font())
	text:SetWordWrap(false)
	text:SetPoint("CENTER", holder, "CENTER", 0, 0)
	local row = { button = button, holder = holder, text = text }
	group.rows[#group.rows + 1] = row
	if mode == "animation" then
		-- The container only takes animations of regions (the font string, not a frame),
		-- and their targets can't change once it has them.
		local anim, hold, fade = Feed.NewFadeAnimation(holder, text)
		row.hold, row.fade = hold, fade
		local register = button.AddAuraAssignedAnimation or button.AddAuraShownAnimation
		row.animated = register and pcall(register, button, anim) or false
	end
	StyleRow(group, row)
end

local function Fail(err)
	broken = true
	if container then
		container:Hide()
	end
	geterrorhandler()(err)
	ns.Fire("GAINS_UNAVAILABLE")
end

local function NewGroup(i)
	local group = { key = GROUP_PREFIX .. i, rows = {}, enabled = true, spellsKey = "" }
	groups[i] = group
	local ok, err = pcall(container.AddAuraGroup, container, group.key, FILTER, {
		maxFrameCount = 1,
		candidateFilters = { includeSpellIDs = {} },
		initializeFrame = function(button)
			InitRow(group, button)
		end,
		layout = LayoutOptions(i),
	})
	if not ok then
		groups[i] = nil
		Fail(err)
		return nil
	end
	return group
end

-- Points each group at its message (spells, text, look) and switches off unused groups.
function Gains.Sync()
	if not Gains.Available() then
		return
	end
	if not CanTouchRows() then
		pending = true
		return
	end
	pending = false
	local rules = ns.ActiveRules("buffGained")
	for i, rule in ipairs(rules) do
		local group = groups[i] or NewGroup(i)
		if not group then
			return
		end
		group.rule = rule
		local key = SpellsKey(rule)
		if group.spellsKey ~= key then
			group.spellsKey = key
			container:SetAuraGroupCandidateFilters(group.key, { includeSpellIDs = SpellSet(rule) })
		end
		if not group.enabled then
			container:SetAuraGroupEnabled(group.key, true)
			group.enabled = true
		end
		group.layoutIndex = group.layoutIndex or i
		container:SetAuraGroupLayout(group.key, LayoutOptions(group.layoutIndex))
		for _, row in ipairs(group.rows) do
			StyleRow(group, row)
		end
	end
	for i = #rules + 1, #groups do
		local group = groups[i]
		group.rule = nil
		if group.enabled then
			container:SetAuraGroupEnabled(group.key, false)
			group.enabled = false
		end
	end
	Gains.Reorder()
end

-- How long a message's buff has been on you and how long it has left, or nil if it isn't.
-- Only while aura data is readable.
local function BuffAge(rule)
	local bestAge, bestLeft
	local now = GetTime()
	for _, id in ipairs(rule.spells) do
		local aura = ns.AuraData(id)
		if aura then
			local duration, expiration = aura.duration, aura.expirationTime
			local age, left = math.huge, math.huge -- no duration: as old as it gets
			if type(duration) == "number" and type(expiration) == "number" and duration > 0 and expiration > 0 then
				age, left = now - (expiration - duration), expiration - now
			end
			if not bestAge or age < bestAge then
				bestAge, bestLeft = age, left
			end
		end
	end
	return bestAge, bestLeft
end

-- Orders the rows so a faded row (its buff still on you) never sits above a message; see
-- the notes at the top. Needs readable aura data; otherwise the order stays.
function Gains.Reorder()
	if not Gains.Available() or ns.AurasSecret() then
		return
	end
	local showing = ns.db.hold + ns.db.fade
	local list = {}
	for i, group in ipairs(groups) do
		if group.enabled and group.rule then
			local age, left = BuffAge(group.rule)
			local class, key
			if not age then
				class, key = 1, i -- not on you: arrives at the top, in list order
			elseif age <= showing then
				class, key = 2, age -- showing now: newest first
			else
				class, key = 3, left -- had it a while: the longest left goes last
			end
			list[#list + 1] = { group = group, class = class, key = key, i = i }
		end
	end
	table.sort(list, function(a, b)
		if a.class ~= b.class then
			return a.class < b.class
		elseif a.key ~= b.key then
			return a.key < b.key
		end
		return a.i < b.i
	end)
	for index, entry in ipairs(list) do
		local group = entry.group
		if group.layoutIndex ~= index then
			group.layoutIndex = index
			container:SetAuraGroupLayout(group.key, LayoutOptions(index))
		end
	end
end

local reorderQueued = false

-- Reorders on the next frame (UNIT_AURA can fire many times in one frame).
local function QueueReorder()
	if reorderQueued then
		return
	end
	reorderQueued = true
	C_Timer.After(0, function()
		reorderQueued = false
		Gains.Reorder()
	end)
end

-- Lines the lane up with the feed: it grows away from the centre line, on the side the
-- combat messages don't use.
function Gains.Layout()
	if not lane then
		return
	end
	Feed.PlaceGainedLane(lane)
	if not container then
		return
	end
	local up = ns.db.grow == "UP"
	local point = up and "TOP" or "BOTTOM"
	container:ClearAllPoints()
	container:SetPoint(point, lane, point, 0, 0)
	container:SetFlowLayoutAnchorPoint(point)
	container:SetFlowLayoutGrowthDirection(
		AnchorUtil.FlowDirection.Right,
		up and AnchorUtil.FlowDirection.Down or AnchorUtil.FlowDirection.Up
	)
end

-- Applies a change that had to wait for aura data to be readable again.
local function Retry()
	if pending and CanTouchRows() then
		Gains.Sync()
	end
end

function Gains.Init()
	lane = CreateFrame("Frame", nil, Feed.Root())
	lane:SetSize(Feed.WIDTH, 1)
	local ok, frame = pcall(CreateFrame, "AuraContainer", nil, lane, "CustomAuraContainerTemplate")
	if ok and frame and frame.AddAuraGroup then
		channel = ProbeFade()
		mode = (channel and channel ~= "none") and "age" or "animation"
		container = frame
		container:SetUnit("player")
		-- Edit Mode would swap in sample auras.
		if container.SetEditModePreviewEnabled then
			container:SetEditModePreviewEnabled(false)
		end
		container:SetFlowLayoutAxis(AnchorUtil.FlowLayoutAxis.Vertical)
	end
	Gains.Layout()
	Gains.Sync()

	ns.On("RULES_CHANGED", Gains.Sync)
	ns.On("SETTING_CHANGED", function(key)
		if key == "grow" then
			Gains.Layout()
		elseif key == "fontSize" or key == "icons" or key == "hold" or key == "fade" then
			Gains.Sync()
		end
	end)
	ns.RegisterEvent("ADDON_RESTRICTION_STATE_CHANGED", function(_, state)
		if state == RESTRICTION_ACTIVATING then
			-- The last readable moment before combat: the order the fight will use.
			Gains.Reorder()
		end
		C_Timer.After(0, Retry)
	end)
	ns.RegisterEvent("UNIT_AURA", QueueReorder, "player")
	ns.RegisterEvent("PLAYER_ENTERING_WORLD", QueueReorder)
	ns.RegisterEvent("PLAYER_REGEN_ENABLED", function()
		C_Timer.After(0, Retry)
	end)
end

-- For tests and /stf status.
function Gains.Pending()
	return pending
end

function Gains.GroupCount()
	return #groups
end

-- How rows fade, for /stf status: "age" or "animation", where the binding put the alpha,
-- and whether the first row took its setup (nil before any row exists).
function Gains.FadeInfo()
	local group = groups[1]
	local row = group and group.rows[1]
	local took = nil
	if row then
		took = row.styled == true and (mode == "age" or row.animated == true)
	end
	return mode, channel, took
end
