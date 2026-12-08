-- Buffs > Lists: the export and import window, in the settings window's look, above it.
-- Export shows a list's text, selected for Ctrl+C (typing doesn't change it); Import takes
-- pasted text, says what it holds (or why it can't be read) and adds it under a free name.
-- Escape or the X closes it, and so does leaving the Lists tab.
local _, ns = ...
local L = ns.L
local Theme = ns.Theme
local Widgets = ns.Widgets
local Presets = ns.BuffPresets

local BuffShare = {}
ns.BuffShare = BuffShare

local WIDTH, HEIGHT = 520, 320
local PAD = 20
local HEADER = 44
local BOX_WIDTH, BOX_HEIGHT = WIDTH - 2 * PAD - 16, 130
local GREEN = Theme.COLORS.green
local RED = Theme.COLORS.red
-- The art of the game's scrolling text box, hidden for the settings look.
local BOX_ART = {
	"TopLeftTex",
	"TopRightTex",
	"TopTex",
	"BottomLeftTex",
	"BottomRightTex",
	"BottomTex",
	"LeftTex",
	"RightTex",
	"MiddleTex",
}

local dialog, title, help, scroll, box, status, primary, cancel
local mode -- "export" or "import"
local exported = "" -- the export text, put back should it be typed over
local decoded -- the preset the pasted text holds, cleaned

local function Count(t)
	local n = 0
	for _ in pairs(t) do
		n = n + 1
	end
	return n
end

local function Preview()
	local clean, reason = Presets.Decode(box:GetText())
	decoded = clean
	if clean then
		local changes = Count(clean.party) + (clean.blessings and 1 or 0)
		local name = Presets.FreeName(clean.name)
		status:SetText(L.BUFF_IMPORT_PREVIEW:format(clean.name, #clean.entries, #clean.potions, changes, name))
		status:SetTextColor(GREEN[1], GREEN[2], GREEN[3])
	else
		status:SetText(L.BUFF_IMPORT_REASONS[reason] or "")
		status:SetTextColor(RED[1], RED[2], RED[3])
	end
	primary:SetEnabled(clean ~= nil)
end

local function OnText(self, userInput)
	if mode == "export" then
		if userInput then
			self:SetText(exported)
			self:HighlightText()
		end
	elseif mode == "import" then
		Preview()
	end
end

local function Import()
	if not decoded then
		return
	end
	local id, reason = Presets.Add(decoded)
	if not id then
		status:SetText(L.BUFF_IMPORT_REASONS[reason] or "")
		status:SetTextColor(RED[1], RED[2], RED[3])
		return
	end
	ns.Print(L.BUFF_IMPORTED:format(Presets.Get(id).name))
	BuffShare.Hide()
	if ns.BuffsPage then
		ns.BuffsPage.Select(id)
	end
end

local function Create()
	dialog = CreateFrame("Frame", "TimmyUIBuffShare", UIParent)
	dialog:SetFrameStrata("FULLSCREEN_DIALOG") -- above the settings window
	dialog:SetToplevel(true)
	dialog:SetClampedToScreen(true)
	dialog:EnableMouse(true)
	dialog:SetScale(Theme.Scale())
	dialog:SetSize(WIDTH, HEIGHT)
	dialog:SetPoint("CENTER", UIParent, "CENTER", 0, 40)
	dialog:Hide()
	Theme.Fill(dialog, Theme.COLORS.wizard)
	Theme.Border(dialog, Theme.COLORS.edgeHover)
	local header = CreateFrame("Frame", nil, dialog)
	header:SetPoint("TOPLEFT")
	header:SetPoint("TOPRIGHT")
	header:SetHeight(HEADER)
	Theme.Fill(header, Theme.COLORS.header)
	Theme.Line(header, "BOTTOM", Theme.COLORS.line)
	title = Theme.Text(header, 16, 1)
	title:SetPoint("LEFT", PAD, 0)
	local close = Widgets.IconButton(header, "close", 22)
	close:SetPoint("RIGHT", -10, 0)
	close:SetScript("OnClick", function()
		BuffShare.Hide()
	end)
	dialog.close = close

	help = Theme.Paragraph(dialog, 13, Theme.WHITE.dim, WIDTH - 2 * PAD)
	help:SetPoint("TOPLEFT", dialog, "TOPLEFT", PAD, -(HEADER + 14))

	-- The text, in a dark well; the game's scrolling text box (a plain one should the
	-- template be missing) without its art.
	local well = CreateFrame("Frame", nil, dialog)
	well:SetSize(WIDTH - 2 * PAD, BOX_HEIGHT + 12)
	well:SetPoint("TOPLEFT", dialog, "TOPLEFT", PAD, -(HEADER + 44))
	Theme.Fill(well, Theme.COLORS.input)
	Theme.Border(well, Theme.COLORS.edge)
	local ok, frame = pcall(CreateFrame, "ScrollFrame", nil, well, "InputScrollFrameTemplate")
	scroll = ok and frame or CreateFrame("ScrollFrame", nil, well)
	scroll:SetSize(BOX_WIDTH, BOX_HEIGHT)
	scroll:SetPoint("TOPLEFT", well, "TOPLEFT", 8, -6)
	for _, key in ipairs(BOX_ART) do
		if scroll[key] then
			scroll[key]:Hide()
		end
	end
	box = scroll.EditBox
	if not box then
		box = CreateFrame("EditBox", nil, scroll)
		box:SetMultiLine(true)
		scroll:SetScrollChild(box)
	end
	if scroll.CharCount then
		scroll.CharCount:Hide()
	end
	box:SetWidth(BOX_WIDTH - 18)
	box:SetAutoFocus(false)
	box:SetMaxLetters(0)
	box:SetFontObject(Theme.Font(12))
	box:SetTextColor(1, 1, 1, 0.9)
	box:SetScript("OnEscapePressed", function()
		BuffShare.Hide()
	end)
	box:HookScript("OnTextChanged", OnText)
	box:HookScript("OnEditFocusGained", function(self)
		if mode == "export" then
			self:HighlightText()
		end
	end)

	status = Theme.Paragraph(dialog, 12, 1, WIDTH - 2 * PAD)
	status:SetPoint("TOPLEFT", well, "BOTTOMLEFT", 0, -10)
	primary = Widgets.Button(dialog, "", 120, 32, true)
	primary:SetPoint("BOTTOMRIGHT", dialog, "BOTTOMRIGHT", -PAD, 16)
	primary:SetScript("OnClick", function()
		if mode == "import" then
			Import()
		else
			BuffShare.Hide()
		end
	end)
	cancel = Widgets.Button(dialog, L.BUFF_CANCEL, 120, 32)
	cancel:SetPoint("RIGHT", primary, "LEFT", -10, 0)
	cancel:SetScript("OnClick", function()
		BuffShare.Hide()
	end)

	dialog:SetScript("OnHide", function()
		mode = nil
		decoded = nil
		box:ClearFocus()
		box:SetText("")
		status:SetText("")
	end)
	-- Escape closes it (with the box focused, its own Escape does).
	if type(UISpecialFrames) == "table" then
		table.insert(UISpecialFrames, "TimmyUIBuffShare")
	end
end

local function Open(kind)
	if not dialog then
		Create()
	end
	mode = kind
	dialog:SetScale(Theme.Scale())
	title:SetTextColor(Theme.Accent())
	primary:Paint(false)
	status:SetText("")
	dialog:Show()
	return true
end

--- Shows preset `id`'s export text.
function BuffShare.Export(id)
	local text = Presets.Export(id)
	if not text or not Open("export") then
		return
	end
	exported = text
	title:SetText(L.BUFF_EXPORT_TITLE)
	help:SetText(L.BUFF_EXPORT_HELP)
	primary:SetText(L.BUFF_CLOSE)
	primary:SetEnabled(true)
	cancel:Hide()
	box:SetText(text)
	box:SetFocus()
	box:HighlightText()
end

--- Asks for an export text to import.
function BuffShare.Import()
	if not Presets.CanShare() or not Open("import") then
		return
	end
	title:SetText(L.BUFF_IMPORT_TITLE)
	help:SetText(L.BUFF_IMPORT_HELP)
	primary:SetText(L.BUFF_IMPORT)
	primary:SetEnabled(false)
	cancel:Show()
	box:SetText("")
	decoded = nil
	box:SetFocus()
end

function BuffShare.Hide()
	if dialog and dialog:IsShown() then
		dialog:Hide()
	end
end

--- For tests: { shown, mode, title, help, text, status, statusColor, primary, cancel, box,
--- frame, close }.
function BuffShare.Shown()
	local out = { shown = dialog ~= nil and dialog:IsShown() }
	if not dialog then
		return out
	end
	out.mode, out.title, out.help = mode, title:GetText(), help:GetText()
	out.text, out.status, out.statusColor = box:GetText(), status:GetText(), { status:GetTextColor() }
	out.primary, out.cancel, out.box, out.frame, out.close = primary, cancel, box, dialog, dialog.close
	return out
end
