-- The settings window's Alerts > Messages tab: one row per message (on/off, event, spell or
-- item IDs, text, colour, sound, remove, up and down) and an Add button.
local _, ns = ...
local L = ns.L
local Theme = ns.Theme
local Widgets = ns.Widgets

local MessagesPage = {}
ns.MessagesPage = MessagesPage

local PAD = 45
local WIDTH = 850
local ROW_HEIGHT = 36
local QUESTION_MARK = "Interface\\Icons\\INV_Misc_QuestionMark"
local SPEAKER, SPEAKER_OFF = "voicechat-icon-speaker", "voicechat-icon-speaker-mute"
local SOUND_OFF_ALPHA = 0.45
-- Where each column starts in a row.
local COLUMNS = { event = 34, icon = 194, ids = 224, text = 362, swatch = 612, sound = 644 }

local page, scroll, content, status
local rows = {}

local function Rule(row)
	return ns.Rules()[row.index]
end

local function SpellText(spells)
	local parts = {}
	for i, id in ipairs(spells or {}) do
		parts[i] = tostring(id)
	end
	return table.concat(parts, ", ")
end

local function UnknownIDs(rule)
	local unknown = {}
	for _, id in ipairs(rule.spells or {}) do
		if not ns.IDKnown(rule, id) then
			unknown[#unknown + 1] = tostring(id)
		end
	end
	return unknown
end

-- Puts a message's values into its row. Boxes being typed in are left alone.
local function Fill(row)
	local rule = Rule(row)
	if not rule then
		row:Hide()
		return
	end
	row:Show()
	local hasIDs = ns.ID_EVENTS[rule.event] ~= nil
	row.enabled:Refresh()
	-- Rows move to other messages after a removal.
	row.event:Refresh()
	row.spells:SetShown(hasIDs)
	row.icon:SetShown(hasIDs)
	if hasIDs then
		if not row.spells:HasFocus() then
			row.spells:SetText(SpellText(rule.spells))
		end
		local first = rule.spells[1]
		row.icon:SetTexture(first and ns.IDIcon(rule, first) or QUESTION_MARK)
		if #UnknownIDs(rule) > 0 then
			row.spells:SetTextColor(1, 0.35, 0.35)
		else
			row.spells:SetTextColor(1, 1, 1)
		end
	end
	if not row.text:HasFocus() then
		row.text:SetText(rule.text)
	end
	row.text.Instructions:SetText(L.MESSAGE_DEFAULT:format(ns.DefaultText(rule)))
	row.text.Instructions:SetShown(row.text:GetText() == "")
	row.swatch.color:SetColorTexture(ns.HexToRGB(ns.RuleColorHex(rule)))
	row.sound.icon:SetAtlas(rule.sound and SPEAKER or SPEAKER_OFF)
	row.sound.icon:SetAlpha(rule.sound and 1 or SOUND_OFF_ALPHA)
	row.up:SetEnabled(row.index > 1)
	row.down:SetEnabled(row.index < #ns.Rules())
end

local function Update(row, fields)
	ns.UpdateRule(row.index, fields)
end

local function CommitSpells(box)
	local row = box:GetParent()
	if box.cancelled then
		box.cancelled = nil
		Fill(row)
		return
	end
	Update(row, { spells = ns.ParseSpellIDs(box:GetText()) })
	box:SetText(SpellText(Rule(row) and Rule(row).spells))
	Fill(row)
end

local function CommitText(box)
	local row = box:GetParent()
	if box.cancelled then
		box.cancelled = nil
		Fill(row)
		return
	end
	Update(row, { text = box:GetText() })
	Fill(row)
end

local function EditBox(row, width, onCommit)
	local box = Widgets.EditBox(row, width, 26)
	box:SetMaxLetters(120)
	box.OnCommit = onCommit
	return box
end

-- The IDs' names (red for IDs the game doesn't know).
local function IDTooltip(box)
	local rule = Rule(box:GetParent())
	if not rule then
		return
	end
	local items = ns.ITEM_EVENTS[rule.event] ~= nil
	GameTooltip:SetOwner(box, "ANCHOR_TOP")
	GameTooltip:SetText(items and L.ITEM_IDS or L.SPELL_IDS)
	if #rule.spells == 0 then
		GameTooltip:AddLine(items and L.NO_ITEMS or L.NO_SPELLS, 1, 0.35, 0.35, true)
	end
	for _, id in ipairs(rule.spells) do
		if ns.IDKnown(rule, id) then
			GameTooltip:AddDoubleLine(tostring(id), ns.IDLabel(rule, id), 1, 1, 1, 1, 0.82, 0)
		else
			local unknown = items and L.UNKNOWN_ITEM_IDS or L.UNKNOWN_IDS
			GameTooltip:AddLine(unknown:format(id), 1, 0.35, 0.35)
		end
	end
	GameTooltip:Show()
end

local function PickColor(row)
	local rule = Rule(row)
	if not rule or not ColorPickerFrame then
		return
	end
	local r, g, b = ns.HexToRGB(ns.RuleColorHex(rule))
	ColorPickerFrame:SetupColorPickerAndShow({
		r = r,
		g = g,
		b = b,
		swatchFunc = function()
			Update(row, { color = ns.RGBToHex(ColorPickerFrame:GetColorRGB()) })
			Fill(row)
		end,
		cancelFunc = function(previous)
			Update(row, { color = ns.RGBToHex(previous.r, previous.g, previous.b) })
			Fill(row)
		end,
	})
end

-- The sounds: none, then the game's, EllesmereUI's and SharedMedia's; a pick is kept and heard.
local function SoundEntries()
	local entries = { { false, L.SOUND_NONE } }
	for _, choice in ipairs(ns.Sounds.Choices()) do
		entries[#entries + 1] = { choice.key, choice.name }
	end
	return entries
end

local function PickSound(row, value)
	Update(row, { sound = value or false })
	ns.Sounds.Play(value or nil)
	Fill(row)
end

local function NewRow(index)
	local row = CreateFrame("Frame", nil, content)
	row:SetHeight(ROW_HEIGHT)
	row:SetPoint("TOPLEFT", content, "TOPLEFT", 0, -(index - 1) * ROW_HEIGHT)
	row:SetPoint("RIGHT", content, "RIGHT")
	row.index = index
	Theme.Fill(row, index % 2 == 1 and Theme.COLORS.bandOdd or Theme.COLORS.bandEven)

	row.enabled = Widgets.Checkbox(row, function()
		local rule = Rule(row)
		return rule ~= nil and rule.enabled
	end, function(on)
		Update(row, { enabled = on })
	end)
	row.enabled:SetPoint("LEFT", row, "LEFT", 8, 0)

	local events = {}
	for _, event in ipairs(ns.EVENTS) do
		events[#events + 1] = { event, L["EVENT_" .. event] }
	end
	row.event = Widgets.Dropdown(row, {
		width = 150,
		choices = events,
		get = function()
			local rule = Rule(row)
			return rule and rule.event
		end,
		set = function(value)
			Update(row, { event = value })
			Fill(row)
		end,
	})
	row.event:SetHeight(26)
	row.event:SetPoint("LEFT", row, "LEFT", COLUMNS.event, 0)

	row.icon = row:CreateTexture(nil, "ARTWORK")
	row.icon:SetSize(22, 22)
	row.icon:SetPoint("LEFT", row, "LEFT", COLUMNS.icon, 0)
	row.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)

	row.spells = EditBox(row, 128, CommitSpells)
	row.spells:SetPoint("LEFT", row, "LEFT", COLUMNS.ids, 0)
	row.spells:SetScript("OnEnter", IDTooltip)
	row.spells:SetScript("OnLeave", GameTooltip_Hide)

	row.text = EditBox(row, 240, CommitText)
	row.text:SetPoint("LEFT", row, "LEFT", COLUMNS.text, 0)

	row.swatch = CreateFrame("Button", nil, row)
	row.swatch:SetSize(22, 22)
	row.swatch:SetPoint("LEFT", row, "LEFT", COLUMNS.swatch, 0)
	Theme.Fill(row.swatch, { 0, 0, 0, 1 })
	row.swatch.edges = Theme.Border(row.swatch, Theme.COLORS.edgeHover)
	row.swatch.color = row.swatch:CreateTexture(nil, "ARTWORK")
	row.swatch.color:SetPoint("TOPLEFT", 2, -2)
	row.swatch.color:SetPoint("BOTTOMRIGHT", -2, 2)
	row.swatch:RegisterForClicks("LeftButtonUp", "RightButtonUp")
	row.swatch:SetScript("OnClick", function(_, button)
		if button == "RightButton" then
			Update(row, { color = false })
			Fill(row)
		else
			PickColor(row)
		end
	end)
	Widgets.Tooltip(row.swatch, L.COLOR, L.COLOR_HELP)

	-- The sound: a speaker (struck through and dim without one); a click lists the sounds, a
	-- pick plays it.
	row.sound = CreateFrame("Button", nil, row)
	row.sound:SetSize(22, 22)
	row.sound:SetPoint("LEFT", row, "LEFT", COLUMNS.sound, 0)
	row.sound.icon = row.sound:CreateTexture(nil, "ARTWORK")
	row.sound.icon:SetAllPoints()
	row.sound:SetScript("OnClick", function(self)
		if Widgets.MenuOwner() == self then
			Widgets.CloseMenu()
			return
		end
		local rule = Rule(row)
		Widgets.OpenMenu(self, SoundEntries(), rule and (rule.sound or false), function(value)
			PickSound(row, value)
		end, 200)
	end)
	function row.sound.Pick(_, value)
		PickSound(row, value)
	end
	Widgets.Tooltip(row.sound, function()
		local rule = Rule(row)
		return L.SOUND .. ": " .. (rule and ns.Sounds.Name(rule.sound) or L.SOUND_NONE)
	end, function()
		local rule = Rule(row)
		local buff = rule and (rule.event == "buffGained" or rule.event == "buffExpired")
		return buff and L.SOUND_HELP_BUFF or L.SOUND_HELP
	end)

	row.remove = Widgets.IconButton(row, "close", 22)
	row.remove:SetPoint("LEFT", row.sound, "RIGHT", 14, 0)
	row.remove:SetScript("OnClick", function()
		-- Drop an edit in progress first: the row will show the next message afterwards.
		for _, box in ipairs({ row.spells, row.text }) do
			if box:HasFocus() then
				box.cancelled = true
				box:ClearFocus()
			end
		end
		ns.RemoveRule(row.index)
	end)

	-- Order matters for buff-gained rows two buffs could fill in the same fight.
	for _, arrow in ipairs({ { "up", -1 }, { "down", 1 } }) do
		local key, offset = arrow[1], arrow[2]
		local button = Widgets.IconButton(row, key, 22)
		button:SetScript("OnClick", function()
			ns.MoveRule(row.index, offset)
		end)
		Widgets.Tooltip(button, offset < 0 and L.MOVE_UP or L.MOVE_DOWN, L.MOVE_HELP)
		row[key] = button
	end
	row.up:SetPoint("LEFT", row.remove, "RIGHT", 10, 0)
	row.down:SetPoint("LEFT", row.up, "RIGHT", 2, 0)

	rows[index] = row
	return row
end

function MessagesPage.Refresh()
	if not page then
		return
	end
	local count = #ns.Rules()
	for i = 1, count do
		Fill(rows[i] or NewRow(i))
	end
	for i = count + 1, #rows do
		rows[i]:Hide()
	end
	scroll:SetContentHeight(count * ROW_HEIGHT)
	status:SetText(ns.AurasSecret() and L.EDIT_IN_COMBAT or "")
end

-- Builds the tab in `host` (the window's content).
function MessagesPage.Attach(host)
	page = CreateFrame("Frame", nil, host)
	page:SetAllPoints()

	local help = Theme.Paragraph(page, 13, Theme.WHITE.dim, WIDTH)
	help:SetPoint("TOPLEFT", PAD, -22)
	help:SetText(L.MESSAGES_HELP .. "\n\n" .. L.MESSAGES_HELP_COMBAT)

	-- The columns' names, over the rows.
	for _, header in ipairs({
		{ L.EVENT, COLUMNS.event },
		{ L.IDS, COLUMNS.ids },
		{ L.MESSAGE, COLUMNS.text },
	}) do
		local label = Theme.Text(page, 12, Theme.WHITE.muted)
		label:SetPoint("TOPLEFT", help, "BOTTOMLEFT", header[2], -18)
		label:SetText(header[1]:upper())
	end

	scroll = Widgets.ScrollArea(page)
	scroll:SetPoint("TOPLEFT", help, "BOTTOMLEFT", 0, -38)
	scroll:SetPoint("BOTTOMRIGHT", page, "BOTTOMRIGHT", -PAD, 64)
	content = scroll.child
	content:SetWidth(WIDTH)

	local add = Widgets.Button(page, L.ADD_MESSAGE, 160, 32)
	add:SetPoint("BOTTOMLEFT", page, "BOTTOMLEFT", PAD, 18)
	add:SetScript("OnClick", function()
		local index = ns.AddRule({ event = "buffGained", spells = {}, text = "" })
		local row = index and rows[index]
		if row then
			row.spells:SetFocus()
			scroll:ScrollToEnd()
		end
	end)

	local test = Widgets.Button(page, L.BUTTON_TEST, 110, 32)
	test:SetPoint("LEFT", add, "RIGHT", 10, 0)
	test:SetScript("OnClick", function()
		ns.Feed.Test()
	end)

	status = Theme.Text(page, 12, Theme.WHITE.dim)
	status:SetPoint("LEFT", test, "RIGHT", 14, 0)

	page:SetScript("OnShow", MessagesPage.Refresh)
	ns.On("RULES_CHANGED", function()
		if page:IsVisible() then
			MessagesPage.Refresh()
		end
	end)
	-- The name of a message's item came from the server: its row's default text can say it.
	ns.RegisterEvent("ITEM_DATA_LOAD_RESULT", function(itemID, success)
		if success and page:IsVisible() and ns.IsRuleItem(itemID) then
			MessagesPage.Refresh()
		end
	end)
end

-- For tests.
function MessagesPage.Rows()
	return rows
end

function MessagesPage.Page()
	return page
end
