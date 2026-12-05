-- The setup wizard. TimmyUI starts with every feature off: on a new install, half a second after
-- the loading screen and out of combat, this lists its features on cards by group, to tick the
-- ones wanted (pointing at one tells what it does). Nothing changes until Finish, which switches
-- the ticked ones on at once (no reload). Skip setup leaves everything off; Escape puts it off
-- until the next loading screen. /timmy setup, or Setup Wizard in the settings window, opens it
-- again, ticked as things are, to switch features on or off.
local _, ns = ...
local L = ns.L
local Theme = ns.Theme
local Widgets = ns.Widgets
local COLORS = Theme.COLORS
local WHITE = Theme.WHITE

local Wizard = {}
ns.Wizard = Wizard

local WIDTH, HEIGHT = 940, 754
local PAD = 40
local TOP = 150 -- the header: progress, step, title, subtitle
local BOTTOM = 96 -- the footer: Back, Next
local GAP = 20
local CARD_WIDTH = (WIDTH - 2 * PAD - GAP) / 2
local CARD_HEAD = 50
local FEATURE_ROW = 42
local DELAY = 0.5 -- seconds after the loading screen

------------------------------------------------------------------------------
-- The features

local COMBAT = { combatStart = true, combatEnd = true }

-- A TimmyUI setting that switches a feature.
local function Setting(key, tooltip)
	return {
		id = key,
		tooltip = tooltip,
		get = function()
			return ns.Get(key) == true
		end,
		apply = function(on)
			ns.Set(key, on)
		end,
	}
end

-- A Professions setting (the part stays off while the old Craft Forever addon is loaded).
local function Craft(key, tooltip)
	return {
		id = key,
		tooltip = tooltip,
		available = function()
			return ns.Craft ~= nil and ns.Craft.Database ~= nil and not ns.Craft.OldAddonLoaded()
		end,
		get = function()
			return ns.Craft.Database.Get(key) == true
		end,
		apply = function(on)
			ns.Craft.Database.Set(key, on)
		end,
	}
end

-- The two combat messages (+Combat, -Combat): on when either is; switching on brings back one
-- that was deleted.
local function CombatMessages()
	return {
		id = "combat",
		tooltip = L.WIZARD_COMBAT_TOOLTIP,
		get = function()
			for _, rule in ipairs(ns.Rules()) do
				if COMBAT[rule.event] and rule.enabled then
					return true
				end
			end
			return false
		end,
		apply = function(on)
			local found = {}
			for index, rule in ipairs(ns.Rules()) do
				if COMBAT[rule.event] then
					found[rule.event] = true
					if rule.enabled ~= on then
						ns.UpdateRule(index, { enabled = on })
					end
				end
			end
			if on then
				for _, event in ipairs({ "combatStart", "combatEnd" }) do
					if not found[event] then
						ns.AddRule({ event = event, text = "" })
					end
				end
			end
		end,
	}
end

local function Craftable()
	return ns.Craft and ns.Craft.L or {}
end

-- The cards, by step: { step, column, name, features }.
local function Cards()
	local craftL = Craftable()
	-- DungeonJournal's tracker, when that addon is loaded.
	local tracker = Setting("djTracker", L.OPTION_DJ_TRACKER_TOOLTIP)
	tracker.available = function()
		return ns.JournalTracker ~= nil and ns.JournalTracker.Available()
	end
	-- Parts whose files didn't load (an update installed mid-session adds files after a restart).
	local xpBar = Setting("xpBar", L.OPTION_XP_BAR_TOOLTIP)
	xpBar.available = function()
		return ns.XPBar ~= nil
	end
	local buffs = Setting("buffs", L.OPTION_BUFFS_TOOLTIP)
	buffs.available = function()
		return ns.Buffs ~= nil
	end
	local guild = Setting("guildInvite", L.OPTION_GUILD_INVITE_TOOLTIP)
	guild.available = function()
		return ns.GuildInvite ~= nil
	end
	-- The loot filter, when its part loaded.
	local lootFilter = Setting("lootFilter", L.OPTION_LOOT_FILTER_TOOLTIP)
	lootFilter.available = function()
		return ns.LootFilter ~= nil
	end
	-- The trinket bar, unless Forever Trinket Menu (the same job) is loaded.
	local trinkets = Setting("trinkets", L.OPTION_TRINKETS_TOOLTIP)
	trinkets.available = function()
		return ns.Trinkets ~= nil and not ns.Trinkets.Standalone()
	end
	return {
		{
			step = 2,
			column = 1,
			name = L.GROUP_ALERTS,
			features = { CombatMessages(), Setting("killFeed", L.KILL_FEED_ENABLE_TOOLTIP), trinkets },
		},
		{
			step = 2,
			column = 1,
			name = L.GROUP_TRAVEL,
			features = {
				Setting("flightLabels", L.OPTION_FLIGHT_LABELS_TOOLTIP),
				Setting("announceFlights", L.OPTION_ANNOUNCE_FLIGHTS_TOOLTIP),
				Setting("waypoints", L.OPTION_WAYPOINTS_TOOLTIP),
			},
		},
		{
			step = 2,
			column = 2,
			name = L.GROUP_QUESTING,
			features = {
				Setting("questAccept", L.OPTION_QUEST_ACCEPT_TOOLTIP),
				Setting("questComplete", L.OPTION_QUEST_COMPLETE_TOOLTIP),
				Setting("questShare", L.OPTION_QUEST_SHARE_TOOLTIP),
				xpBar,
			},
		},
		{
			step = 2,
			column = 2,
			name = L.GROUP_INTERFACE,
			features = {
				Setting("tipIDs", L.OPTION_TIP_IDS_TOOLTIP),
				Setting("muteErrors", L.OPTION_MUTE_ERRORS_TOOLTIP),
				Setting("sitButton", L.OPTION_SIT_BUTTON_TOOLTIP),
				Setting("dailyReset", L.OPTION_DAILY_RESET_TOOLTIP),
			},
		},
		{
			step = 3,
			column = 1,
			name = L.GROUP_DUNGEONS,
			features = {
				Setting("announceReset", L.OPTION_ANNOUNCE_RESET_TOOLTIP),
				tracker,
				buffs,
				Setting("lootRolls", L.OPTION_LOOT_ROLLS_TOOLTIP),
				Setting("lootPrice", L.OPTION_LOOT_PRICE_TOOLTIP),
				Setting("rememberBinds", L.OPTION_REMEMBER_BINDS_TOOLTIP),
				lootFilter,
			},
		},
		{
			step = 3,
			column = 2,
			name = L.GROUP_ECONOMY,
			features = {
				Craft("listOverlay", craftL.OPTION_LIST_OVERLAY_TOOLTIP),
				Craft("showCosts", craftL.OPTION_SHOW_COSTS_TOOLTIP),
				Craft("pricesTab", craftL.OPTION_PRICES_TAB_TOOLTIP),
				Craft("cooldownsTab", craftL.OPTION_COOLDOWNS_TAB_TOOLTIP),
				Craft("cooldownAlerts", craftL.OPTION_COOLDOWN_ALERTS_TOOLTIP),
				Setting("mailSkipPlayers", L.OPTION_MAIL_SKIP_PLAYERS_TOOLTIP),
				Setting("ahSales", L.OPTION_AH_SALES_TOOLTIP),
			},
		},
		{
			step = 3,
			column = 2,
			name = L.GROUP_SOCIAL,
			features = { guild },
		},
	}
end

local function Available(feature)
	return not feature.available or feature.available()
end

------------------------------------------------------------------------------
-- The wizard

local STEPS = {
	{ title = L.WIZARD_WELCOME_TITLE, subtitle = L.WIZARD_WELCOME_SUBTITLE },
	{ title = L.WIZARD_PICK_TITLE, subtitle = L.WIZARD_PICK_SUBTITLE_1 },
	{ title = L.WIZARD_PICK_TITLE, subtitle = L.WIZARD_PICK_SUBTITLE_2 },
	{ title = L.WIZARD_DONE_TITLE, subtitle = L.WIZARD_DONE_SUBTITLE },
}

local dimmer, panel
local dots, stepText, titleText, subtitle, back, nextButton, skip, summary
local pages = {} -- a frame per step
local cards = {} -- built cards: { frame, spec, features, boxes, count }
local step = 1
local choices = {} -- feature id -> ticked
local pending = false -- waiting for combat to end to show

local function Name(feature)
	local text = L.WIZARD_FEATURES[feature.id]
	return text and text[1] or feature.id
end

local function Line(feature)
	local text = L.WIZARD_FEATURES[feature.id]
	return text and text[2] or ""
end

local function Each(fn)
	for _, card in ipairs(cards) do
		for _, feature in ipairs(card.features) do
			fn(feature, card)
		end
	end
end

local function Count(card)
	local on = 0
	for _, feature in ipairs(card.features) do
		if choices[feature.id] then
			on = on + 1
		end
	end
	card.count:SetText(L.WIZARD_COUNT:format(on, #card.features))
end

local function Refresh()
	for _, card in ipairs(cards) do
		for _, box in ipairs(card.boxes) do
			box:Refresh()
		end
		Count(card)
	end
end

-- A small text button, dim until pointed at, then in the accent colour.
local function Link(parent, text, onClick)
	local link = CreateFrame("Button", nil, parent)
	link.text = Theme.Text(link, 12, WHITE.dim)
	link.text:SetPoint("CENTER")
	link.text:SetText(text)
	link:SetSize(link.text:GetStringWidth() + 6, 18)
	link:SetScript("OnEnter", function(self)
		self.text:SetTextColor(Theme.Accent())
	end)
	link:SetScript("OnLeave", function(self)
		self.text:SetTextColor(1, 1, 1, WHITE.dim)
	end)
	link:SetScript("OnClick", onClick)
	return link
end

local function Highlight(card, on)
	if on then
		local r, g, b = Theme.Accent()
		Theme.Recolor(card.edges, r, g, b, 0.9)
	elseif not card.frame:IsMouseOver() then
		Theme.Recolor(card.edges, unpack(COLORS.edge))
	end
end

local function BuildCard(spec, parent, x, y)
	local card = { spec = spec, features = {}, boxes = {} }
	for _, feature in ipairs(spec.features) do
		if Available(feature) then
			card.features[#card.features + 1] = feature
		end
	end
	if #card.features == 0 then
		return nil, 0
	end
	local height = CARD_HEAD + #card.features * FEATURE_ROW + 12
	local frame = CreateFrame("Frame", nil, parent)
	frame:SetSize(CARD_WIDTH, height)
	frame:SetPoint("TOPLEFT", x, -y)
	frame:EnableMouse(true)
	card.frame = frame
	Theme.Fill(frame, COLORS.field)
	card.edges = Theme.Border(frame, COLORS.edge)
	card.band = frame:CreateTexture(nil, "ARTWORK")
	card.band:SetPoint("TOPLEFT")
	card.band:SetPoint("TOPRIGHT")
	card.band:SetHeight(3)
	card.title = Theme.Text(frame, 17, 1)
	card.title:SetPoint("TOPLEFT", 16, -18)
	card.title:SetText(spec.name)
	card.count = Theme.Text(frame, 13, WHITE.dim)
	card.count:SetPoint("LEFT", card.title, "RIGHT", 10, 0)
	frame:SetScript("OnEnter", function()
		Highlight(card, true)
	end)
	frame:SetScript("OnLeave", function()
		Highlight(card, false)
	end)

	local function All(on)
		return function()
			for _, feature in ipairs(card.features) do
				choices[feature.id] = on
			end
			Refresh()
		end
	end
	card.none = Link(frame, L.WIZARD_UNCHECK_ALL, All(false))
	card.none:SetPoint("TOPRIGHT", -12, -16)
	local bar = Theme.Text(frame, 12, WHITE.faint)
	bar:SetPoint("RIGHT", card.none, "LEFT", -2, 0)
	bar:SetText("|")
	card.all = Link(frame, L.WIZARD_CHECK_ALL, All(true))
	card.all:SetPoint("RIGHT", bar, "LEFT", -2, 0)

	for index, feature in ipairs(card.features) do
		local row = CreateFrame("Frame", nil, frame)
		row:SetPoint("TOPLEFT", 0, -(CARD_HEAD + (index - 1) * FEATURE_ROW))
		row:SetSize(CARD_WIDTH, FEATURE_ROW)
		row:EnableMouse(true)
		local box = Widgets.Checkbox(row, function()
			return choices[feature.id] == true
		end, function(on)
			choices[feature.id] = on
			Count(card)
		end)
		box:SetPoint("TOPLEFT", 16, -6)
		box.feature = feature
		card.boxes[#card.boxes + 1] = box
		local name = Theme.Text(row, 14, WHITE.label)
		name:SetPoint("TOPLEFT", 46, -6)
		name:SetText(Name(feature))
		local line = Theme.Text(row, 12, WHITE.dim)
		line:SetPoint("TOPLEFT", name, "BOTTOMLEFT", 0, -4)
		line:SetPoint("RIGHT", -16, 0)
		line:SetText(Line(feature))
		row:SetScript("OnMouseUp", function(_, button)
			if button == "LeftButton" then
				box:Click()
			end
		end)
		row:SetScript("OnEnter", function()
			Highlight(card, true)
		end)
		row:SetScript("OnLeave", function()
			Highlight(card, false)
		end)
		Widgets.Tooltip(row, Name(feature), feature.tooltip)
		Widgets.Tooltip(box, Name(feature), feature.tooltip)
	end
	cards[#cards + 1] = card
	return card, height
end

local function Paint()
	local r, g, b = Theme.Accent()
	stepText:SetTextColor(r, g, b, 1)
	for _, card in ipairs(cards) do
		card.band:SetColorTexture(r, g, b, 1)
		card.title:SetTextColor(r, g, b, 1)
	end
	-- Where you are: a dot a step, the current one a wide pill.
	local left = 0
	for index, dot in ipairs(dots) do
		local width = index == step and 22 or 8
		dot:SetWidth(width)
		dot:ClearAllPoints()
		dot:SetPoint("LEFT", left, 0)
		left = left + width + 8
		if index == step then
			dot:SetColorTexture(r, g, b, 1)
		elseif index < step then
			dot:SetColorTexture(r, g, b, 0.45)
		else
			dot:SetColorTexture(1, 1, 1, 0.18)
		end
	end
	nextButton:Paint(false)
end

local function Picked()
	local names = {}
	Each(function(feature)
		if choices[feature.id] then
			names[#names + 1] = Name(feature)
		end
	end)
	return names
end

local function Show(index)
	step = index
	for each, page in ipairs(pages) do
		page:SetShown(each == index)
	end
	stepText:SetText(L.WIZARD_STEP:format(index, #STEPS))
	titleText:SetText(STEPS[index].title)
	subtitle:SetText(STEPS[index].subtitle)
	back:SetShown(index > 1)
	nextButton:SetText(index == #STEPS and L.WIZARD_FINISH or L.WIZARD_NEXT)
	if index == #STEPS then
		local names = Picked()
		if #names == 0 then
			summary:SetText(L.WIZARD_DONE_NONE)
		else
			summary:SetText(L.WIZARD_DONE_SOME:format(table.concat(names, ", ")))
		end
	end
	Paint()
end

local function Close()
	Widgets.HideTip()
	if dimmer then
		dimmer:Hide()
	end
end

--- Finish: the ticked features on, the others off; no reload needed.
function Wizard.Finish()
	local on = 0
	Each(function(feature)
		local want = choices[feature.id] == true
		if feature.get() ~= want then
			feature.apply(want)
		end
		if want then
			on = on + 1
		end
	end)
	ns.db.setupDone = true
	Close()
	ns.Print(on > 0 and L.WIZARD_FINISHED:format(on) or L.WIZARD_FINISHED_NONE)
end

--- Skip setup (first run: everything stays off), or Cancel when opened again: nothing changes.
function Wizard.Skip()
	local first = not ns.db.setupDone
	ns.db.setupDone = true
	Close()
	if first then
		ns.Print(L.WIZARD_SKIPPED)
	end
end

local function Paragraph(parent, text, y)
	local block = Theme.Paragraph(parent, 15, 0.8, WIDTH - 2 * PAD)
	block:SetPoint("TOPLEFT", PAD, -y)
	block:SetText(text)
	return block
end

local function Create()
	dimmer = CreateFrame("Frame", "TimmyUISetup", UIParent)
	dimmer:SetAllPoints(UIParent)
	dimmer:SetFrameStrata("FULLSCREEN_DIALOG")
	dimmer:EnableMouse(true)
	dimmer:Hide()
	Theme.Fill(dimmer, COLORS.dim)
	dimmer:SetScript("OnHide", Widgets.HideTip)
	-- Escape puts it off until the next loading screen.
	if type(UISpecialFrames) == "table" then
		table.insert(UISpecialFrames, "TimmyUISetup")
	end

	panel = CreateFrame("Frame", nil, dimmer)
	panel:SetScale(Theme.Scale())
	panel:SetSize(WIDTH, HEIGHT)
	panel:SetPoint("CENTER")
	panel:EnableMouse(true)
	Theme.Fill(panel, COLORS.wizard)
	Theme.Border(panel, COLORS.edge)

	dots = {}
	local strip = CreateFrame("Frame", nil, panel)
	strip:SetSize((#STEPS - 1) * 16 + 22, 8)
	strip:SetPoint("TOP", 0, -28)
	for index = 1, #STEPS do
		local dot = strip:CreateTexture(nil, "ARTWORK")
		dot:SetSize(8, 8)
		dots[index] = dot
	end

	stepText = Theme.Text(panel, 13, 1, "CENTER")
	stepText:SetPoint("TOP", 0, -52)
	titleText = Theme.Text(panel, 26, 1, "CENTER")
	titleText:SetPoint("TOP", 0, -74)
	subtitle = Theme.Text(panel, 14, WHITE.dim, "CENTER")
	subtitle:SetPoint("TOP", 0, -110)

	skip = Link(panel, L.WIZARD_SKIP, function()
		Wizard.Skip()
	end)
	skip:SetPoint("TOPRIGHT", -18, -16)

	-- The steps.
	for index = 1, #STEPS do
		local page = CreateFrame("Frame", nil, panel)
		page:SetPoint("TOPLEFT", 0, -TOP)
		page:SetPoint("BOTTOMRIGHT", 0, BOTTOM)
		page:Hide()
		pages[index] = page
	end
	local y = 16
	for _, text in ipairs(L.WIZARD_WELCOME_BODY) do
		local block = Paragraph(pages[1], text, y)
		y = y + block:GetStringHeight() + 18
	end
	local columns = { [2] = { 0, 0 }, [3] = { 0, 0 } } -- each column's height so far, by step
	for _, spec in ipairs(Cards()) do
		local used = columns[spec.step]
		local left = PAD + (spec.column - 1) * (CARD_WIDTH + GAP)
		local _, height = BuildCard(spec, pages[spec.step], left, used[spec.column])
		if height > 0 then
			used[spec.column] = used[spec.column] + height + GAP
		end
	end
	summary = Paragraph(pages[#STEPS], "", 16)
	local hint = Paragraph(pages[#STEPS], L.WIZARD_DONE_HINT, 0)
	hint:ClearAllPoints()
	hint:SetPoint("TOPLEFT", summary, "BOTTOMLEFT", 0, -18)
	hint:SetTextColor(1, 1, 1, WHITE.dim)

	-- The footer.
	back = Widgets.Button(panel, L.WIZARD_BACK, 150, 38)
	back:SetPoint("BOTTOMLEFT", PAD, 40)
	back:SetScript("OnClick", function()
		Show(math.max(1, step - 1))
	end)
	nextButton = Widgets.Button(panel, L.WIZARD_NEXT, 220, 38, true)
	nextButton:SetPoint("BOTTOMRIGHT", -PAD, 40)
	nextButton:SetScript("OnClick", function()
		if step < #STEPS then
			Show(step + 1)
		else
			Wizard.Finish()
		end
	end)
	local footnote = Theme.Text(panel, 12, WHITE.dim, "CENTER")
	footnote:SetPoint("BOTTOM", 0, 14)
	footnote:SetText(L.WIZARD_FOOTNOTE)
	Theme.OnAccent(function()
		if dimmer:IsShown() then
			Paint()
		end
	end)
end

--- Opens the wizard (out of combat), ticked as things are now.
function Wizard.Open()
	if InCombatLockdown() then
		ns.Print(L.OPTIONS_IN_COMBAT)
		return false
	end
	if ns.Window then
		ns.Window.Close()
	end
	if not dimmer then
		Create()
	end
	Each(function(feature)
		choices[feature.id] = feature.get() == true
	end)
	Refresh()
	skip.text:SetText(ns.db.setupDone and L.WIZARD_CANCEL or L.WIZARD_SKIP)
	skip:SetWidth(skip.text:GetStringWidth() + 6)
	panel:SetScale(Theme.Scale())
	Show(1)
	dimmer:Show()
	return true
end

function Wizard.IsShown()
	return dimmer ~= nil and dimmer:IsShown()
end

--- For tests: the step shown, the cards ({ frame, features, boxes, all, none, count }), the
--- buttons and the summary.
function Wizard.State()
	return {
		step = step,
		cards = cards,
		back = back,
		next = nextButton,
		skip = skip,
		summary = summary and summary:GetText(),
		choices = choices,
		title = titleText and titleText:GetText(),
		pages = pages,
	}
end

-- A new install: shown once the loading screen is gone, out of combat.
local function Try()
	if ns.db.setupDone or Wizard.IsShown() then
		return
	end
	if InCombatLockdown() then
		pending = true
		return
	end
	Wizard.Open()
end

function Wizard.Init()
	ns.RegisterEvent("PLAYER_ENTERING_WORLD", function()
		if not ns.db.setupDone then
			C_Timer.After(DELAY, Try)
		end
	end)
	ns.RegisterEvent("PLAYER_REGEN_ENABLED", function()
		if pending then
			pending = false
			C_Timer.After(DELAY, Try)
		end
	end)
	-- It gets out of the way of a fight, and comes back after it on a new install.
	ns.RegisterEvent("PLAYER_REGEN_DISABLED", function()
		if Wizard.IsShown() then
			Close()
			pending = not ns.db.setupDone
		end
	end)
end
