local _, timmyUI = ...
local ns = timmyUI.Craft

--- TimmyUI's own tabs under the tabs down the Professions window's right side (the overview's
--- and the professions'): Prices, then Cooldowns, in the order they're added. Each opens its
--- page over the window; one page at a time. Any of Blizzard's tabs goes back, as does opening
--- a profession; the window opens on its own pages.
---
--- The tabs are TimmyUI's frames on Blizzard's side-tab template. Blizzard's frames are only
--- hooked, and their tabs' checked look set: they're never clicked or called (a profession tab
--- casts its spell, which addons can't).
---@class CraftSideTabs
local SideTabs = ns.SideTabs
local Database = ns.Database
local Events = ns.Events

-- Ours, top to bottom: { key, icon, tooltip, setting, create, onOpen, onClose, tab, page }.
local specs = {}
local byKey = {}
local window -- ProfessionsFrame
local open -- the spec whose page shows
local faded = {} -- Blizzard's pages made see-through under ours: their alpha before, by page

--- Adds a tab. `spec`: key, icon (texture path), tooltip, setting (a boolean setting that shows
--- it), create(window) making its page (hidden) and returning it, and optional onOpen() and
--- onClose() as its page shows and goes. Add them before Init.
---@param spec table
function SideTabs.Add(spec)
	specs[#specs + 1] = spec
	byKey[spec.key] = spec
end

-- Blizzard's tabs down the window's right side: the professions overview (the book), then one per
-- profession, the shown ones first.
local function TheirTabs()
	local list = { window.ProfessionsOverviewTab }
	for _, their in ipairs(window.rightProfessionTabs) do
		list[#list + 1] = their
	end
	return list
end

-- Checks Blizzard's tab with ID `selectedID` and unchecks the others (all of them for nil).
local function CheckTheirs(selectedID)
	for _, their in ipairs(TheirTabs()) do
		their:SetChecked(selectedID ~= nil and their:GetID() == selectedID)
	end
end

-- Makes Blizzard's pages see-through under ours (`on`), or as they were. Parts of them sit in a
-- higher strata than the window (the overview's skill bars, the recipes' rank bar), which no page
-- in the window can cover; a parent's alpha hides them too. Alpha only: showing or hiding
-- Blizzard's pages from here would run their scripts as TimmyUI's and taint them.
local function Fade(on)
	for _, blizzard in ipairs({ window.CraftingPage, window.BookPage }) do
		if on then
			faded[blizzard] = blizzard:GetAlpha()
			blizzard:SetAlpha(0)
		elseif faded[blizzard] then
			blizzard:SetAlpha(faded[blizzard])
			faded[blizzard] = nil
		end
	end
end

-- Takes our open page away (and runs its onClose), leaving Blizzard's pages as they are.
local function TakeAway()
	local was = open
	open = nil
	was.page:Hide()
	was.tab:SetChecked(false)
	if was.onClose then
		was.onClose()
	end
end

--- Shows tab `key`'s page over the window (in place of another of ours, if one shows), its tab
--- the checked one.
---@param key string
function SideTabs.Open(key)
	local spec = byKey[key]
	if not (spec and spec.page) or open == spec then
		return
	end
	if open then
		TakeAway()
	else
		Fade(true)
	end
	open = spec
	spec.page:Show()
	spec.tab:SetChecked(true)
	CheckTheirs(nil)
	if spec.onOpen then
		spec.onOpen()
	end
end

--- Back to the page Blizzard's tabs show, their selected tab checked again.
function SideTabs.Close()
	if not open then
		return
	end
	TakeAway()
	Fade(false)
	CheckTheirs(window.selectedGamepadTabID)
end

---@param key string
---@return boolean
function SideTabs.IsOpen(key)
	return open ~= nil and open.key == key
end

--- Tab `key`'s frame (nil until the window loads).
function SideTabs.Tab(key)
	return byKey[key] and byKey[key].tab
end

-- The gamepad UI steps through Blizzard's tabs only.
local function GamepadUI()
	return InputUtil and InputUtil.IsGamepadUIEnabled and InputUtil.IsGamepadUIEnabled() or false
end

-- Ours under the lowest of Blizzard's tabs that shows, each under the one before; a tab whose
-- setting is off (or all of them, in the gamepad UI) is left out.
local function Place()
	local last = window.ProfessionsOverviewTab
	for _, their in ipairs(window.rightProfessionTabs) do
		if their:IsShown() then
			last = their
		end
	end
	local gamepad = GamepadUI()
	for _, spec in ipairs(specs) do
		local wanted = Database.Get(spec.setting) and not gamepad
		spec.tab:ClearAllPoints()
		spec.tab:SetPoint("TOPLEFT", last, "BOTTOMLEFT", 0, -2)
		spec.tab:SetShown(wanted)
		if wanted then
			last = spec.tab
		elseif open == spec then
			SideTabs.Close()
		end
	end
end

local function CreateTab(spec)
	-- Blizzard's side tab, as the profession tabs use it: the icon fills it, the tooltip names it,
	-- and a click comes as a mouse-up.
	local tab = CreateFrame("Frame", nil, window, "LargeSideTabButtonTemplate")
	tab.tooltipText = spec.tooltip
	tab.Icon:SetTexture(spec.icon)
	tab:SetFillToInterior(true)
	tab:SetChecked(false)
	tab:SetCustomOnMouseUpHandler(function(_, button, upInside)
		if button == "LeftButton" and upInside then
			SideTabs.Open(spec.key)
		end
	end)
	spec.tab = tab
end

-- Forever's window: its two pages, and the tabs down its right side.
local function HasPagesAndTabs(frame)
	return frame
		and frame.CraftingPage
		and frame.BookPage
		and frame.ProfessionsOverviewTab
		and frame.rightProfessionTabs
end

local function Setup()
	if window or not HasPagesAndTabs(ProfessionsFrame) then
		return
	end
	window = ProfessionsFrame
	for _, spec in ipairs(specs) do
		spec.page = spec.create(window)
		spec.page:Hide()
		CreateTab(spec)
	end
	-- A click on one of Blizzard's tabs shows its page; the window checks that tab itself.
	for _, their in ipairs(TheirTabs()) do
		their:HookScript("OnMouseUp", function(_, button, upInside)
			if button == "LeftButton" and upInside then
				SideTabs.Close()
			end
		end)
	end
	-- The window checks its own tabs again as professions open and the list refreshes: while a page
	-- of ours shows, its tab stays the checked one.
	hooksecurefunc(window, "RightTabSelected", function()
		if open then
			CheckTheirs(nil)
		end
	end)
	-- The window shows a tab per profession you have, refreshed as it opens and as you learn one.
	hooksecurefunc(window, "RefreshRightTabs", Place)
	-- Opening a profession (its spell, a keybind, a recipe link) shows its recipes.
	Events.On("TRADE_SKILL_SHOW", SideTabs.Close)
	-- The window opens on its own pages every time.
	window:HookScript("OnHide", SideTabs.Close)
	Events.On("CF_SETTINGS_CHANGED", function(key)
		for _, spec in ipairs(specs) do
			if spec.setting == key then
				Place()
				return
			end
		end
	end)
	Place()
end

--- After the tabs are added: sets them up once Blizzard's Professions window loads.
function SideTabs.Init()
	if EventUtil and EventUtil.ContinueOnAddOnLoaded then
		EventUtil.ContinueOnAddOnLoaded("Blizzard_Professions", Setup)
	else
		Events.On("ADDON_LOADED", function(name)
			if name == "Blizzard_Professions" then
				Setup()
			end
		end)
	end
end
