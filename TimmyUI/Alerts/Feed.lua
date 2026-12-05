-- The feed on screen: an anchor frame whose centre line splits two lanes. Combat and
-- buff-expired messages (shown by this addon) stack on one side, newest nearest the line;
-- buff-gained messages (shown by the game's aura container, see Gains.lua) on the other.
--
-- The lanes stay apart because the aura container's size is secret: nothing of ours can
-- be placed relative to it.
local _, ns = ...
local L = ns.L

local Feed = {}
ns.Feed = Feed

Feed.WIDTH = 360
local MAX_LINES = 6
local ICON_GAP = 4
local LIVE_END_HOLD = 1 -- seconds a live line shows its last state before fading (at most "show for")
Feed.LANE_GAP = 2

local root -- TimmyUIAlerts
local font
local events -- the event lane: a stack of lines at the centre line
local previewRows = {}
local previewLane

------------------------------------------------------------------------------
-- Look

function Feed.LineHeight()
	return math.floor(ns.db.fontSize * 1.35 + 0.5)
end

function Feed.Font()
	return font
end

local applied = {} -- what the font object holds now

-- Gives the shared font object the chosen font, size and outline. Every row uses that
-- object, the game's aura rows included, so this needs no access to them.
local function ApplyFont(force)
	local flags = ns.db.outline
	if flags == "NONE" then
		flags = ""
	end
	local path, size = ns.Fonts.Path(), ns.db.fontSize
	if not force and applied.path == path and applied.size == size and applied.flags == flags then
		return
	end
	path = ns.Fonts.Set(font, size, flags)
	applied.path, applied.size, applied.flags = path, size, flags
	font:SetShadowColor(0, 0, 0, 1)
	font:SetShadowOffset(1, -1)
end

-- Picks up a font that changed elsewhere (EllesmereUI's font setting, a late SharedMedia
-- font). Cheap when nothing changed.
function Feed.RefreshFont()
	if font then
		ApplyFont(false)
	end
end

-- The font file in use (for tests and /stf status).
function Feed.FontPath()
	return applied.path
end

-- Creates the text and icon of one message row inside `row`.
function Feed.BuildRow(row)
	local text = row:CreateFontString(nil, "OVERLAY")
	text:SetFontObject(font)
	text:SetWordWrap(false)
	text:SetPoint("CENTER")
	local icon = row:CreateTexture(nil, "ARTWORK")
	icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
	icon:Hide()
	return text, icon
end

-- Shows `message` ({ text, r, g, b, icon }) in a row: the icon (if any and icons are on)
-- left of the text, the pair centred on the row.
function Feed.FillRow(row, text, icon, message)
	text:SetText(message.text)
	text:SetTextColor(message.r, message.g, message.b, 1)
	text:ClearAllPoints()
	if ns.db.icons and message.icon then
		local size = ns.db.fontSize
		icon:SetTexture(message.icon)
		icon:SetSize(size, size)
		icon:ClearAllPoints()
		icon:SetPoint("RIGHT", text, "LEFT", -ICON_GAP, 0)
		icon:Show()
		text:SetPoint("CENTER", row, "CENTER", (size + ICON_GAP) / 2, 0)
	else
		icon:Hide()
		text:SetPoint("CENTER", row, "CENTER", 0, 0)
	end
end

-- An alpha animation that holds a row for the "show for" time and then fades it out,
-- leaving it invisible. The group belongs to `owner` and animates `target` (default: the
-- owner itself). Returns the group and its two steps.
function Feed.NewFadeAnimation(owner, target)
	local group = owner:CreateAnimationGroup()
	local hold = group:CreateAnimation("Alpha")
	hold:SetFromAlpha(1)
	hold:SetToAlpha(1)
	hold:SetOrder(1)
	local fade = group:CreateAnimation("Alpha")
	fade:SetFromAlpha(1)
	fade:SetToAlpha(0)
	fade:SetOrder(2)
	if target then
		hold:SetTarget(target)
		fade:SetTarget(target)
	end
	group:SetToFinalAlpha(true)
	Feed.SetTiming(hold, fade)
	return group, hold, fade
end

function Feed.SetTiming(hold, fade)
	hold:SetDuration(ns.db.hold)
	fade:SetDuration(math.max(ns.db.fade, 0.01))
end

------------------------------------------------------------------------------
-- Stacks: message lines that start at a point of a frame and grow up or down. Each line
-- holds for the "show for" time, fades and leaves; the others close up behind it. A live line
-- (ShowLive) instead stays while its owner keeps it up to date, and fades once it ends (EndLive) or
-- goes at once (RemoveLive).

local Stack = {}
Stack.__index = Stack

-- options: up (function returning whether lines grow upwards), newestNearest (the newest
-- line sits at the start point and pushes older ones out; otherwise each new line goes
-- after the last), gap (pixels between the point and the first line), maxLines.
function Feed.NewStack(parent, point, options)
	return setmetatable({
		parent = parent,
		point = point,
		up = options.up,
		newestNearest = options.newestNearest,
		gap = options.gap or 0,
		maxLines = options.maxLines or MAX_LINES,
		lines = {}, -- newest first
		pool = {},
	}, Stack)
end

function Stack:Layout()
	local height = Feed.LineHeight()
	local up = self.up()
	local count = #self.lines
	for i, line in ipairs(self.lines) do
		local slot = self.newestNearest and i or (count - i + 1)
		local offset = self.gap + (slot - 1) * height
		line:ClearAllPoints()
		line:SetSize(Feed.WIDTH, height)
		if up then
			line:SetPoint("BOTTOM", self.parent, self.point, 0, offset)
		else
			line:SetPoint("TOP", self.parent, self.point, 0, -offset)
		end
	end
end

function Stack:Release(line)
	for i, other in ipairs(self.lines) do
		if other == line then
			table.remove(self.lines, i)
			break
		end
	end
	line.anim:Stop()
	line:Hide()
	line.message, line.liveKey = nil, nil
	self.pool[#self.pool + 1] = line
	self:Layout()
end

function Stack:NewLine()
	local line = CreateFrame("Frame", nil, self.parent)
	line.text, line.icon = Feed.BuildRow(line)
	line.anim, line.hold, line.fade = Feed.NewFadeAnimation(line)
	line.anim:SetScript("OnFinished", function()
		self:Release(line)
	end)
	line:Hide()
	return line
end

-- Shows `message`. The same text still on screen is restarted as the newest line instead
-- of being shown twice.
function Stack:Show(message)
	ApplyFont(false)
	local line
	for i, other in ipairs(self.lines) do
		if not other.liveKey and other.message.text == message.text then
			line = table.remove(self.lines, i)
			break
		end
	end
	line = line or table.remove(self.pool) or self:NewLine()
	line.message = message
	table.insert(self.lines, 1, line)
	while #self.lines > self.maxLines do
		self:Release(self.lines[#self.lines])
	end
	Feed.FillRow(line, line.text, line.icon, message)
	Feed.SetTiming(line.hold, line.fade)
	line.anim:Stop()
	line:SetAlpha(1)
	line:Show()
	line.anim:Play()
	self:Layout()
end

local function LiveLine(stack, key)
	for _, line in ipairs(stack.lines) do
		if line.liveKey == key then
			return line
		end
	end
	return nil
end

-- Shows `message` in the live line `key`, a new one as the newest line or the same one updated
-- where it is; it stays (no hold, no fade) until EndLive.
function Stack:ShowLive(key, message)
	ApplyFont(false)
	local line = LiveLine(self, key)
	if not line then
		line = table.remove(self.pool) or self:NewLine()
		line.liveKey = key
		table.insert(self.lines, 1, line)
		while #self.lines > self.maxLines do
			self:Release(self.lines[#self.lines])
		end
	end
	line.message = message
	Feed.FillRow(line, line.text, line.icon, message)
	line.anim:Stop()
	line:SetAlpha(1)
	line:Show()
	self:Layout()
end

-- Ends the live line `key`: its last words stay for a moment, then it fades and leaves like any
-- line. Returns whether there was one.
function Stack:EndLive(key)
	local line = LiveLine(self, key)
	if not line then
		return false
	end
	line.liveKey = nil
	Feed.SetTiming(line.hold, line.fade)
	line.hold:SetDuration(math.min(ns.db.hold, LIVE_END_HOLD))
	line.anim:Stop()
	line:SetAlpha(1)
	line.anim:Play()
	return true
end

-- Takes the live line `key` off at once; the others close up. Returns whether there was one.
function Stack:RemoveLive(key)
	local line = LiveLine(self, key)
	if not line then
		return false
	end
	self:Release(line)
	return true
end

-- The texts on screen, newest first.
function Stack:Messages()
	local out = {}
	for i, line in ipairs(self.lines) do
		out[i] = line.message.text
	end
	return out
end

------------------------------------------------------------------------------
-- The event lane

-- Shows a message in the event lane, newest nearest the centre line.
function Feed.Show(message)
	if events then
		events:Show(message)
	end
end

function Feed.ShowRule(rule)
	Feed.Show(ns.MessageFor(rule))
	if ns.Sounds then
		ns.Sounds.OnShown(rule)
	end
end

-- Shows every enabled message for `event` (combatStart, combatEnd).
function Feed.Announce(event)
	for _, rule in ipairs(ns.ActiveRules(event)) do
		Feed.ShowRule(rule)
	end
end

-- Shows `message` in the event lane's live line `key` (Stack:ShowLive), as the newest line or
-- updated where it is.
function Feed.ShowLive(key, message)
	if events then
		events:ShowLive(key, message)
	end
end

-- Lets the live line `key` fade out, its last words first.
function Feed.EndLive(key)
	return events ~= nil and events:EndLive(key)
end

-- Takes the live line `key` off at once.
function Feed.RemoveLive(key)
	return events ~= nil and events:RemoveLive(key)
end

-- Lines on screen, newest first (for tests and the options preview).
function Feed.ActiveMessages()
	return events and events:Messages() or {}
end

------------------------------------------------------------------------------
-- Preview of the gained lane (the real one is the game's; this addon can't add to it)

-- Positions `frame` at the start of the gained lane, the side the event lane doesn't use.
function Feed.PlaceGainedLane(frame)
	frame:ClearAllPoints()
	if ns.db.grow == "UP" then
		frame:SetPoint("TOP", root, "CENTER", 0, -Feed.LANE_GAP)
	else
		frame:SetPoint("BOTTOM", root, "CENTER", 0, Feed.LANE_GAP)
	end
end

local function PreviewRow(i)
	local row = previewRows[i]
	if not row then
		row = CreateFrame("Frame", nil, previewLane)
		row.text, row.icon = Feed.BuildRow(row)
		row.anim, row.hold, row.fade = Feed.NewFadeAnimation(row)
		row.anim:SetScript("OnFinished", function()
			row:Hide()
		end)
		previewRows[i] = row
	end
	return row
end

local function ShowPreviewGained(messages)
	Feed.PlaceGainedLane(previewLane)
	local height = Feed.LineHeight()
	local up = ns.db.grow == "UP"
	for i, row in ipairs(previewRows) do
		if not messages[i] then
			row.anim:Stop()
			row:Hide()
		end
	end
	for i, message in ipairs(messages) do
		local row = PreviewRow(i)
		row:ClearAllPoints()
		row:SetSize(Feed.WIDTH, height)
		if up then
			row:SetPoint("TOP", previewLane, "TOP", 0, -(i - 1) * height)
		else
			row:SetPoint("BOTTOM", previewLane, "BOTTOM", 0, (i - 1) * height)
		end
		Feed.FillRow(row, row.text, row.icon, message)
		Feed.SetTiming(row.hold, row.fade)
		row.anim:Stop()
		row:SetAlpha(1)
		row:Show()
		row.anim:Play()
	end
end

-- Samples of every enabled message, each in its own lane.
function Feed.Test()
	ApplyFont(false)
	local gained = {}
	for _, rule in ipairs(ns.ActiveRules("buffGained")) do
		if #gained < MAX_LINES then
			gained[#gained + 1] = ns.MessageFor(rule)
		end
	end
	if #gained == 0 then
		local r, g, b = ns.HexToRGB(ns.DEFAULT_COLORS.buffGained)
		gained[1] = { text = L.SAMPLE_GAINED, icon = ns.SpellIcon(10060), r = r, g = g, b = b }
	end
	local samples = {}
	for _, event in ipairs({ "range", "buffExpired", "cooldownReady", "itemReady", "combatEnd", "combatStart" }) do
		for _, rule in ipairs(ns.ActiveRules(event)) do
			local message = ns.MessageFor(rule)
			if event == "range" and ns.Range then -- as it shows when a Fireball falls a little short
				message.icon = ns.SpellIcon(10149)
				message.text = ns.Range.LineText(message.text, L.RANGE_UNDER:format(5), message.icon)
			end
			samples[#samples + 1] = message
		end
	end
	-- Shown oldest first, so the newest (+Combat) ends up nearest the centre line.
	for i = math.max(1, #samples - MAX_LINES + 1), #samples do
		Feed.Show(samples[i])
	end
	ShowPreviewGained(gained)
end

------------------------------------------------------------------------------
-- Position

function Feed.Root()
	return root
end

-- Frames on screen are placed by an offset from the screen centre, saved under two keys
-- (x/y for the alerts feed, killX/killY for the kill feed).
function Feed.PlaceFrame(frame, xKey, yKey)
	frame:ClearAllPoints()
	frame:SetPoint("CENTER", UIParent, "CENTER", ns.db[xKey], ns.db[yKey])
end

-- Saves where `frame` is now (after a drag) and anchors it there again.
function Feed.SaveFramePosition(frame, xKey, yKey)
	local cx, cy = frame:GetCenter()
	local ux, uy = UIParent:GetCenter()
	if not (cx and ux) then
		return
	end
	local scale = frame:GetEffectiveScale() / UIParent:GetEffectiveScale()
	ns.Set(xKey, cx * scale - ux)
	ns.Set(yKey, cy * scale - uy)
	Feed.PlaceFrame(frame, xKey, yKey)
end

function Feed.NudgeFrame(frame, xKey, yKey, dx, dy)
	ns.Set(xKey, ns.db[xKey] + dx)
	ns.Set(yKey, ns.db[yKey] + dy)
	Feed.PlaceFrame(frame, xKey, yKey)
end

function Feed.ResetFramePosition(frame, xKey, yKey)
	ns.Set(xKey, ns.DEFAULTS[xKey])
	ns.Set(yKey, ns.DEFAULTS[yKey])
	Feed.PlaceFrame(frame, xKey, yKey)
end

function Feed.ApplyPosition()
	Feed.PlaceFrame(root, "x", "y")
end

function Feed.SavePosition()
	Feed.SaveFramePosition(root, "x", "y")
end

function Feed.Nudge(dx, dy)
	Feed.NudgeFrame(root, "x", "y", dx, dy)
end

function Feed.ResetPosition()
	Feed.ResetFramePosition(root, "x", "y")
end

------------------------------------------------------------------------------

function Feed.Init()
	font = CreateFont("TimmyUIFont")
	ApplyFont(true)
	root = CreateFrame("Frame", "TimmyUIAlerts", UIParent)
	root:SetFrameStrata("HIGH")
	root:SetSize(Feed.WIDTH, 1)
	root:SetMovable(true)
	root:SetClampedToScreen(true)
	root:SetDontSavePosition(true)
	Feed.ApplyPosition()
	previewLane = CreateFrame("Frame", nil, root)
	previewLane:SetSize(Feed.WIDTH, 1)
	Feed.PlaceGainedLane(previewLane)
	events = Feed.NewStack(root, "CENTER", {
		up = function()
			return ns.db.grow == "UP"
		end,
		newestNearest = true,
		gap = Feed.LANE_GAP,
	})

	ns.On("SETTING_CHANGED", function(key)
		if key == "fontSize" or key == "outline" or key == "font" then
			ApplyFont(false)
			events:Layout()
		elseif key == "grow" then
			events:Layout()
			Feed.PlaceGainedLane(previewLane)
		elseif key == "x" or key == "y" then
			Feed.ApplyPosition()
		end
	end)
	-- Other addons' fonts are all registered by now.
	ns.RegisterEvent("PLAYER_ENTERING_WORLD", Feed.RefreshFont)
end
