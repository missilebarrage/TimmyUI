-- Grey Tools' settings have a window of their own (/grey, Settings/Window.lua). Esc > Options >
-- AddOns > Grey Tools keeps a small page: a line about that, and a button that opens it.
local _, ns = ...
local L = ns.L

local Options = {}
ns.Options = Options

local panel, open

local function Build()
	panel = CreateFrame("Frame")
	panel:Hide()
	local title = panel:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
	title:SetPoint("TOPLEFT", 16, -16)
	title:SetText(L.TITLE)
	local text = panel:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
	text:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -10)
	text:SetPoint("RIGHT", panel, "RIGHT", -24, 0)
	text:SetJustifyH("LEFT")
	text:SetText(L.OPTIONS_STUB)
	open = CreateFrame("Button", nil, panel, "UIPanelButtonTemplate")
	open:SetSize(180, 26)
	open:SetPoint("TOPLEFT", text, "BOTTOMLEFT", 0, -14)
	open:SetText(L.BUTTON_OPEN_SETTINGS)
	open:SetScript("OnClick", function()
		-- The game's options make way for TimmyUI's window.
		if SettingsPanel and SettingsPanel:IsShown() then
			pcall(HideUIPanel, SettingsPanel)
		end
		Options.Open()
	end)
end

function Options.Init()
	if not (Settings and Settings.RegisterCanvasLayoutCategory and Settings.RegisterAddOnCategory) then
		return
	end
	Build()
	local category = Settings.RegisterCanvasLayoutCategory(panel, L.TITLE)
	Settings.RegisterAddOnCategory(category)
end

--- Opens the settings window, on page `page` (and tab `tab`) when given. Not in combat.
function Options.Open(page, tab)
	return ns.Window.Open(page, tab)
end

function Options.Toggle()
	ns.Window.Toggle()
end

-- For tests: the page in the game's options and its button.
function Options.Stub()
	return panel, open
end
