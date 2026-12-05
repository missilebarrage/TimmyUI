-- The settings window's Profiles page (the sidebar's Profiles row; Core/Profiles.lua keeps them):
-- the profile this character uses; the one in use, to rename, copy (New profile), fill from
-- another (Copy from), reset or delete; the profile new characters use; and the other characters
-- TimmyUI has seen log in, each with the profile it uses.
local _, ns = ...
local L = ns.L
local Theme = ns.Theme
local Widgets = ns.Widgets
local Profiles = ns.Profiles
local COLORS = Theme.COLORS
local WHITE = Theme.WHITE

local ProfilesPage = {}
ns.ProfilesPage = ProfilesPage

local PAD = 45
local WIDTH = 850
local ROW = 50
local CHARACTER_ROW = 40
local DROPDOWN = 240

local page, scroll, content, status, empty
local controls = {}
local characterRows = {}
local listTop = 0 -- where the characters' rows start in the scroll area

local function Choices()
	local list = {}
	for _, name in ipairs(Profiles.Names()) do
		list[#list + 1] = { name, name }
	end
	return list
end

-- A line under the profile's buttons: what went wrong (in red).
local function SetStatus(text, red)
	status:SetText(text or "")
	if red then
		status:SetTextColor(COLORS.red[1], COLORS.red[2], COLORS.red[3], 1)
	else
		status:SetTextColor(1, 1, 1, WHITE.dim)
	end
end

-- "Tim", "Tim and Alchy", "Tim, Alchy and Bob".
local function List(names)
	if #names <= 1 then
		return names[1] or ""
	end
	local head = table.concat(names, ", ", 1, #names - 1)
	return L.PROFILES_AND:format(head, names[#names])
end

local function UsedBy(name)
	local names = {}
	for _, info in ipairs(Profiles.Characters()) do
		if info.profile == name then
			names[#names + 1] = info.name
		end
	end
	if #names == 0 then
		return L.PROFILES_USED_BY_NONE
	end
	return L.PROFILES_USED_BY:format(List(names))
end

local function Why(reason)
	return reason == "COMBAT" and L.PROFILE_COMBAT or nil
end

-- A band across the page, `height` tall at `y`; `odd` picks the lighter one.
local function Band(y, height, odd)
	local row = CreateFrame("Frame", nil, content)
	row:SetPoint("TOPLEFT", 0, -y)
	row:SetSize(WIDTH, height)
	Theme.Fill(row, odd and COLORS.bandOdd or COLORS.bandEven)
	return row
end

local function Label(row, text, tooltip)
	local label = Theme.Text(row, 14, WHITE.label)
	label:SetPoint("LEFT", 20, 0)
	label:SetText(text or "")
	if tooltip then
		row:EnableMouse(true)
		Widgets.Tooltip(row, function()
			return label:GetText()
		end, tooltip)
	end
	return label
end

local function Section(text, y)
	local title = Widgets.Section(content, text, WIDTH)
	title:SetPoint("TOPLEFT", 0, -y)
	return y + 30
end

------------------------------------------------------------------------------
-- The other characters

local function FillCharacter(row)
	local info = row.info
	row.name:SetText(ns.ClassColored(info.name, info.class))
	row.realm:SetText(info.realm or "")
	row.profile:Refresh()
end

local function CharacterRow(index)
	local row = Band(listTop + (index - 1) * CHARACTER_ROW, CHARACTER_ROW, index % 2 == 1)
	row.name = Theme.Text(row, 14, 1)
	row.name:SetPoint("LEFT", 20, 0)
	row.realm = Theme.Text(row, 12, WHITE.dim)
	row.realm:SetPoint("LEFT", row.name, "RIGHT", 10, 0)
	row.profile = Widgets.Dropdown(row, {
		width = DROPDOWN,
		choices = Choices,
		get = function()
			return row.info and Profiles.For(row.info.guid)
		end,
		set = function(name)
			if row.info then
				Profiles.Assign(row.info.guid, name)
			end
		end,
	})
	row.profile:SetHeight(28)
	row.profile:SetPoint("RIGHT", -56, 0)
	row.forget = Widgets.IconButton(row, "close", 22)
	row.forget:SetPoint("RIGHT", -20, 0)
	row.forget:SetScript("OnClick", function()
		if row.info then
			Profiles.Forget(row.info.guid)
		end
	end)
	Widgets.Tooltip(row.forget, L.PROFILES_FORGET, L.PROFILES_FORGET_TOOLTIP)
	characterRows[index] = row
	return row
end

------------------------------------------------------------------------------
-- The page

function ProfilesPage.Refresh()
	if not page then
		return
	end
	local name = Profiles.Current()
	controls.uses:SetText(L.PROFILES_USES:format(Profiles.PlayerName() or ""))
	controls.profile:Refresh()
	if not controls.name:HasFocus() then
		controls.name:SetText(name)
	end
	controls.used:SetText(UsedBy(name))
	controls.copy:SetEnabled(#Profiles.Names() > 1)
	controls.delete:SetEnabled(name ~= Profiles.DefaultName())
	controls.default:Refresh()
	local others = {}
	for _, info in ipairs(Profiles.Characters()) do
		if not info.me then
			others[#others + 1] = info
		end
	end
	for index, info in ipairs(others) do
		local row = characterRows[index] or CharacterRow(index)
		row.info = info
		row:Show()
		FillCharacter(row)
	end
	for index = #others + 1, #characterRows do
		characterRows[index].info = nil
		characterRows[index]:Hide()
	end
	empty:SetShown(#others == 0)
	scroll:SetContentHeight(listTop + math.max(1, #others) * CHARACTER_ROW + 16)
end

-- Asks over the window, then does it.
local function Confirm(title, text, confirm, onConfirm)
	Widgets.Confirm(ns.Window.Frame(), { title = title, text = text, confirm = confirm, onConfirm = onConfirm })
end

local function Rename(box)
	if box.cancelled then
		box.cancelled = nil
	else
		local current = Profiles.Current()
		local renamed, reason = Profiles.Rename(current, box:GetText())
		if not renamed then
			SetStatus(reason == "TAKEN" and L.PROFILES_NAME_TAKEN:format(box:GetText()) or L.PROFILES_NAME_EMPTY, true)
		end
	end
	box:SetText((Profiles.Current()))
end

local function OnNew()
	local name, reason = Profiles.New()
	if not name then
		SetStatus(Why(reason), true)
		return
	end
	SetStatus("")
	controls.name:SetFocus()
	controls.name:HighlightText()
end

local function OnCopy(button)
	local current = Profiles.Current()
	local entries = {}
	for _, name in ipairs(Profiles.Names()) do
		if name ~= current then
			entries[#entries + 1] = { name, name }
		end
	end
	Widgets.OpenMenu(button, entries, nil, function(source)
		Confirm(
			L.PROFILES_COPY_TITLE:format(source),
			L.PROFILES_COPY_TEXT:format(source, current),
			L.PROFILES_COPY,
			function()
				local done, reason = Profiles.CopyFrom(source)
				SetStatus(not done and Why(reason) or nil, true)
			end
		)
	end, DROPDOWN)
end

local function OnReset()
	local current = Profiles.Current()
	Confirm(L.PROFILES_RESET_TITLE:format(current), L.PROFILES_RESET_TEXT, L.PROFILES_RESET, function()
		local done, reason = Profiles.Reset()
		SetStatus(not done and Why(reason) or nil, true)
	end)
end

local function OnDelete()
	local current = Profiles.Current()
	Confirm(
		L.PROFILES_DELETE_TITLE:format(current),
		L.PROFILES_DELETE_TEXT:format(Profiles.DefaultName()),
		L.PROFILES_DELETE,
		function()
			local done, reason = Profiles.Delete(current)
			SetStatus(not done and Why(reason) or nil, true)
		end
	)
end

local function Button(row, text, x, tooltip, onClick)
	local button = Widgets.Button(row, text, 150, 30)
	button:SetPoint("LEFT", x, 0)
	button:SetScript("OnClick", onClick)
	if tooltip then
		Widgets.Tooltip(button, text, tooltip)
	end
	return button
end

--- Builds the page in `host` (the window's content).
function ProfilesPage.Attach(host)
	page = CreateFrame("Frame", nil, host)
	page:SetAllPoints()
	scroll = Widgets.ScrollArea(page)
	scroll:SetPoint("TOPLEFT", PAD, -22)
	scroll:SetPoint("BOTTOMRIGHT", -PAD, 16)
	content = scroll.child
	content:SetWidth(WIDTH)

	local help = Theme.Paragraph(content, 13, WHITE.dim, WIDTH)
	help:SetPoint("TOPLEFT")
	help:SetText(L.PROFILES_HELP)
	local y = math.ceil(help:GetStringHeight()) + 24

	-- This character's profile.
	y = Section(L.PROFILES_THIS_CHARACTER, y)
	local row = Band(y, ROW, true)
	controls.uses = Label(row, nil, L.PROFILES_USES_TOOLTIP)
	controls.profile = Widgets.Dropdown(row, {
		width = DROPDOWN,
		choices = Choices,
		get = function()
			return (Profiles.Current())
		end,
		set = function(name)
			local done, reason = Profiles.Use(name)
			SetStatus(not done and Why(reason) or nil, true)
		end,
	})
	controls.profile:SetPoint("RIGHT", -20, 0)
	y = y + ROW + 26

	-- The profile in use.
	y = Section(L.PROFILES_IN_USE, y)
	row = Band(y, ROW, true)
	Label(row, L.PROFILES_NAME)
	controls.name = Widgets.EditBox(row, DROPDOWN, 28)
	controls.name:SetPoint("RIGHT", -20, 0)
	controls.name:SetMaxLetters(48)
	controls.name.OnCommit = Rename
	y = y + ROW
	row = Band(y, ROW, false)
	controls.new = Button(row, L.PROFILES_NEW, 20, L.PROFILES_NEW_TOOLTIP, OnNew)
	controls.copy = Button(row, L.PROFILES_COPY_FROM, 180, L.PROFILES_COPY_FROM_TOOLTIP, OnCopy)
	controls.reset = Button(row, L.PROFILES_RESET, 340, L.PROFILES_RESET_TOOLTIP, OnReset)
	controls.delete = Button(row, L.PROFILES_DELETE, 500, nil, OnDelete)
	Widgets.Tooltip(controls.delete, L.PROFILES_DELETE, function()
		return Profiles.Current() == Profiles.DefaultName() and L.PROFILES_DELETE_DEFAULT or L.PROFILES_DELETE_TOOLTIP
	end)
	y = y + ROW
	controls.used = Theme.Text(content, 13, WHITE.dim)
	controls.used:SetPoint("TOPLEFT", 20, -(y + 10))
	status = Theme.Text(content, 13, WHITE.dim)
	status:SetPoint("TOPLEFT", controls.used, "BOTTOMLEFT", 0, -6)
	y = y + 66

	-- New characters.
	y = Section(L.PROFILES_NEW_CHARACTERS, y)
	row = Band(y, ROW, true)
	Label(row, L.PROFILES_NEW_CHARACTERS_USE, L.PROFILES_NEW_CHARACTERS_TOOLTIP)
	controls.default = Widgets.Dropdown(row, {
		width = DROPDOWN,
		choices = Choices,
		get = Profiles.DefaultName,
		set = Profiles.SetDefault,
	})
	controls.default:SetPoint("RIGHT", -20, 0)
	y = y + ROW + 26

	-- The other characters.
	y = Section(L.PROFILES_CHARACTERS, y)
	listTop = y
	empty = Theme.Paragraph(content, 13, WHITE.dim, WIDTH - 40)
	empty:SetPoint("TOPLEFT", 20, -(y + 12))
	empty:SetText(L.PROFILES_NO_CHARACTERS)

	page:SetScript("OnShow", function()
		SetStatus("")
		ProfilesPage.Refresh()
	end)
	ns.On("PROFILE_CHANGED", function()
		if page:IsVisible() then
			ProfilesPage.Refresh()
		end
	end)
end

-- For tests.
function ProfilesPage.Controls()
	return controls, characterRows
end

function ProfilesPage.Status()
	return status and status:GetText()
end
