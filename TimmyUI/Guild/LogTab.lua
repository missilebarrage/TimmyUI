-- The guild changelog on the game's guild window (Guild & Communities): a tab of its own below Info, while
-- the changelog is on (/timmy > Guild). Its page is the whole changelog (Guild/LogList.lua); the tab has
-- the window's own mark for news while there's something you haven't seen. The game's tab that was below
-- Info moves one place down meanwhile.
--
-- Addon code never switches that window's pages or hides what is on them: the roster's rows would stop
-- changing ranks and notes until a /reload. So this page lies over the one the game shows, whose parts
-- only turn see-through, and whatever makes the game show a page (its tabs, also the one it was on) takes
-- ours away again. What runs in the game's own flow is post-hooks.
local _, ns = ...
local L = ns.L
local Popover = ns.Popover
local Log = ns.GuildLog
local LogList = ns.GuildLogList

local LogTab = {}
ns.GuildLogTab = LogTab

local GAME_ADDON = "Blizzard_Communities"
local TEMPLATE = "RightSideTabTemplate" -- the window's other tabs'
local ICON = "Interface\\Icons\\INV_Misc_Book_09"
local MARK = "communities-icon-notification"
local CLICK = 856 -- SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON, as the other tabs
local GAP = 20 -- between the tabs
local LEVEL = 1300 -- over everything on the game's pages (the chat's edit box is at 1200)
local LOOK = { width = 592, how = 300, when = 480 } -- as wide as the roster
-- The page, from the window's edges: left where the roster starts, its title on the line of the roster's
-- search, the list between the window's top and bottom bars.
local LEFT, LINE, TOP, BOTTOM = 196, 42, 66, 34
local TABS = { "ChatTab", "RosterTab", "GuildBenefitsTab", "GuildInfoTab", "GuildPreferredPlaySettingsTab" }
local ICON_INSET = 2 -- of the flat look's box around the icon

local window -- the game's
local tab, page, area, log
local faded = {} -- the parts of the game's page that are see-through: [part] = its opacity
local home -- where the game has the tab below Info

------------------------------------------------------------------------------
-- The page

-- The parts of the game's page (not the communities at its left) see-through, or as they were.
local function Fade(on)
	for part, alpha in pairs(faded) do
		part:SetAlpha(alpha)
	end
	faded = {}
	for _, name in ipairs(on and window:GetDisplayMode() or {}) do
		local part = window[name]
		if part and name ~= "CommunitiesList" then
			faded[part] = part:GetAlpha()
			part:SetAlpha(0)
		end
	end
end

-- One tab looks picked: ours with its page open, else the one of the game's page (Roster for the list of
-- applicants too).
local function Check()
	local open = page ~= nil and page:IsShown()
	tab:SetChecked(open)
	for _, name in ipairs(TABS) do
		local each = window[name]
		if
			each
			and (
				each.displayMode == window:GetDisplayMode()
				or (name == "RosterTab" and window.IsShowingApplicantList and window:IsShowingApplicantList())
			)
		then
			each:SetChecked(not open)
		end
	end
end

local function Build()
	local guild = Log.Guild()
	page.since:SetText(guild and #guild.log > 0 and L.GUILD_LOG_SINCE:format(LogList.Day(guild.started)) or "")
	area:Fit(LOOK.width, log:Read(), window:GetHeight() - TOP - BOTTOM)
end

local function CreatePage()
	page = CreateFrame("Frame", nil, window)
	page:SetPoint("TOPLEFT", window.CommunitiesList, "TOPRIGHT", 0, 0)
	page:SetPoint("BOTTOMRIGHT", window, "BOTTOMRIGHT", 0, 0)
	page:SetFrameLevel(LEVEL)
	page:EnableMouse(true) -- nothing for what is under it
	page:EnableMouseWheel(true)
	page:SetScript("OnMouseWheel", function() end)
	page:Hide()
	page.title = page:CreateFontString(nil, "OVERLAY", "GameFontNormal")
	page.title:SetPoint("LEFT", window, "TOPLEFT", LEFT, -LINE)
	page.title:SetText(L.GUILD_LOG_TAB)
	page.since = page:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
	page.since:SetPoint("RIGHT", window, "TOPLEFT", LEFT + LOOK.width, -LINE)
	-- In the window's own fonts, as the roster.
	area = Popover.Scroll(page, { body = GameFontHighlightSmall, small = GameFontHighlightSmall }, function()
		return LogList.STEP
	end)
	area.scroll:SetPoint("TOPLEFT", window, "TOPLEFT", LEFT, -TOP)
	LOOK.dress = ns.GuildRoster and ns.GuildRoster.Band
	log = LogList.New(area, LOOK)
	-- Taken away, or the window closed: it opens on the game's page again.
	page:SetScript("OnHide", function()
		page:Hide()
		Fade(false)
		Check()
		Log.Seen()
	end)
end

local function Open()
	PlaySound(CLICK)
	if not page then
		CreatePage()
	end
	if not page:IsShown() then
		area.offset = 0
		Build()
		page:Show()
		Fade(true)
	end
	Check()
end

local function Close()
	if page then
		page:Hide()
	end
end

------------------------------------------------------------------------------
-- The tab

local function ShowTooltip(self)
	GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
	GameTooltip:SetText(L.GUILD_LOG_TAB)
	local new = Log.New()
	if new > 0 then
		GameTooltip:AddLine(L.GUILD_LOG_TAB_NEW:format(new), 1, 1, 1)
	end
	GameTooltip:Show()
end

local function CreateTab()
	tab = CreateFrame("CheckButton", nil, window, TEMPLATE)
	tab:SetFrameLevel(window.GuildInfoTab:GetFrameLevel())
	tab:SetPoint("TOPLEFT", window.GuildInfoTab, "BOTTOMLEFT", 0, -GAP)
	tab.Icon:SetTexture(ICON)
	tab.mark = tab:CreateTexture(nil, "OVERLAY")
	tab.mark:SetAtlas(MARK)
	tab.mark:SetSize(17, 17)
	tab.mark:SetPoint("CENTER", tab, "TOPRIGHT", 0, 0)
	tab:SetScript("OnClick", Open)
	tab:SetScript("OnEnter", ShowTooltip)
	tab:SetScript("OnLeave", GameTooltip_Hide)
end

-- Under a skin that takes the game's art off the window's tabs (EllesmereUI's): the icon alone, in a flat
-- box, as it has them.
local function Dress()
	local art = window.GuildInfoTab:GetRegions()
	if tab.box or not art or art:GetAlpha() > 0 then
		return
	end
	for _, region in ipairs({ tab:GetRegions() }) do
		if region ~= tab.Icon and region ~= tab.mark then
			region:SetAlpha(0)
		end
	end
	tab.Icon:SetTexCoord(0.12, 0.88, 0.12, 0.88)
	tab.box = CreateFrame("Frame", nil, tab)
	tab.box:SetPoint("TOPLEFT", tab.Icon, "TOPLEFT", -ICON_INSET, ICON_INSET)
	tab.box:SetPoint("BOTTOMRIGHT", tab.Icon, "BOTTOMRIGHT", ICON_INSET, -ICON_INSET)
	tab.box:SetFrameLevel(math.max(0, tab:GetFrameLevel() - 2))
	Popover.Fill(tab.box, Popover.COLORS.panel)
	Popover.Border(tab.box, { 0, 0, 0, 1 })
	local glow = tab:CreateTexture(nil, "HIGHLIGHT")
	glow:SetColorTexture(1, 1, 1, 0.1)
	glow:SetAllPoints(tab.box)
end

-- The game's tab that was below Info goes below ours, or back.
local function Place(shown)
	local under = window.GuildPreferredPlaySettingsTab
	if under then
		home = home or { under:GetPoint(1) }
		under:ClearAllPoints()
		if shown then
			under:SetPoint("TOPLEFT", tab, "BOTTOMLEFT", 0, -GAP)
		else
			under:SetPoint(unpack(home))
		end
	end
end

-- Follows the game's tabs (Info shows for a guild, not for other communities), the setting and the log.
local function Update()
	if not window then
		return
	end
	local shown = ns.db.guildLog and window.GuildInfoTab:IsShown()
	if not tab then
		if not shown then
			return
		end
		CreateTab()
		C_Timer.After(0, Dress) -- a skin may come right after
	end
	tab:SetShown(shown)
	Place(shown)
	if not shown then
		Close()
	end
	Dress()
	tab.mark:SetShown(Log.New() > 0)
	Check()
end

-- The guild window's addon may load with the game or on the window's first opening.
local function Attach()
	local frame = CommunitiesFrame
	if
		window
		or not ns.db.guildLog
		or not (frame and frame.GuildInfoTab and frame.CommunitiesList and frame.GetDisplayMode)
		or not (frame.SetDisplayMode and frame.UpdateCommunitiesTabs)
	then
		return
	end
	window = frame
	hooksecurefunc(window, "UpdateCommunitiesTabs", Update)
	hooksecurefunc(window, "SetDisplayMode", Close)
end

function LogTab.Init()
	Attach()
	ns.RegisterEvent("ADDON_LOADED", function(name)
		if name == GAME_ADDON then
			Attach()
		end
	end)
	ns.On("SETTING_CHANGED", function(key)
		if key == "guildLog" then
			Attach()
			Update()
		end
	end)
	ns.On("GUILD_LOG_CHANGED", function()
		Update()
		if page and page:IsShown() then
			Build()
		end
	end)
end

--- For tests: { tab, page, open, title, since } and, with the page made, the list as it shows (LogList's
--- Shown).
function LogTab.Shown()
	local out = log and log:Shown() or {}
	out.tab, out.page, out.open = tab, page, page ~= nil and page:IsVisible()
	if page then
		out.title, out.since = page.title:GetText(), page.since:GetText()
	end
	return out
end
