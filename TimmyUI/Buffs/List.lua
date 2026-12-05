-- Buffs: the checklist the counter opens, in the popover look (Core/Popover.lua): every buff you
-- could have, in a fixed order (class buffs, blessings, then the list's entries), each with a
-- box: ticked when it's on you, with the time left (amber in its last five minutes); empty when
-- it's missing, with who can give it (their names in class colour, "You" for you) or how many
-- you carry. A missing one you could fix now (in your bags, yours to cast, someone here can
-- give it) is dimmed light grey; one you can't (none in your bags) has its name in red. It opens
-- beside the counter, towards the side of the screen with room.
--
-- A click uses what a row offers: the item (an elixir, a flask, food), the oil or stone on its
-- weapon, or the buff when you can cast it yourself (on you). Rows are the game's secure
-- action buttons, so the list opens, changes and closes only out of combat; as a fight starts
-- it closes (the game closes it too, should addon code be too late).
local _, ns = ...
local L = ns.L
local Popover = ns.Popover

local BuffList = {}
ns.BuffList = BuffList

local WIDTH = 300
local ROW = 20
local ICON = 16
local BOX = 12 -- the check box
local MAX_LIST = 360 -- the list's most height before it scrolls
local WHEEL = 3 -- rows a mouse wheel notch scrolls
local AMBER = { 1, 0.7, 0.2 }
local GREEN = { 0.4, 0.86, 0.4 }
local RED = { 1, 0.35, 0.35 }
local GREY = { 0.72, 0.72, 0.72 } -- missing, but you could fix it now
local DIM_ICON = 0.5
local QUESTION = "Interface\\Icons\\INV_Misc_QuestionMark"
local TICK = "lootroll-icon-checkmark" -- 15 x 13
local TICK_TEXTURE = "Interface\\Buttons\\UI-CheckBox-Check" -- the game's, without the atlas
local ATTRIBUTES = { "type", "item", "macrotext", "spell", "unit" }

local popover, frame, list, footer
local fonts
local rows = {}
local ticking = 0 -- the 1 s refresh's generation (while open)

-- Time left: "m:ss" under an hour, "1 h 52 min" over.
local function Clock(seconds)
	seconds = math.max(0, math.floor(seconds + 0.5))
	if seconds >= 3600 then
		return L.BUFFS_HOURS:format(math.floor(seconds / 3600), math.floor(seconds % 3600 / 60))
	end
	return string.format("%d:%02d", math.floor(seconds / 60), math.floor(seconds % 60))
end

-- What a row is, under the mouse: the spell or item, and what a click does.
local function ShowTooltip(row)
	local data = row.data
	if not data then
		return
	end
	-- Towards the middle of the screen.
	GameTooltip:SetOwner(row, ns.db.buffsX < 0 and "ANCHOR_RIGHT" or "ANCHOR_LEFT")
	if data.inventory and data.have then
		GameTooltip:SetInventoryItem("player", data.inventory)
	elseif data.item then
		GameTooltip:SetItemByID(data.item)
	elseif data.spell then
		GameTooltip:SetSpellByID(data.spell)
	else
		GameTooltip:SetText(data.name)
	end
	local action = data.action
	if action then
		local hint = L.BUFFS_CLICK_USE
		if action.type == "spell" then
			hint = data.kind == "weapon" and L.BUFFS_CLICK_APPLY or L.BUFFS_CLICK_CAST
		elseif action.type == "macro" then
			hint = L.BUFFS_CLICK_APPLY
		end
		GameTooltip:AddLine(hint, GREEN[1], GREEN[2], GREEN[3])
	end
	GameTooltip:Show()
end

local function NewRow(index)
	local row = CreateFrame("Button", nil, list, "SecureActionButtonTemplate")
	row:SetSize(WIDTH, ROW)
	-- Act on the click's release, as buttons do (this client's default for addon buttons is the
	-- key-down half, which a mouse click registered for its release never reaches).
	row:RegisterForClicks("LeftButtonUp")
	row:SetAttribute("useOnKeyDown", false)
	local glow = row:CreateTexture(nil, "HIGHLIGHT")
	glow:SetAllPoints()
	glow:SetColorTexture(1, 1, 1, 0.06)
	-- The check box: dark with a hairline edge; a green tick when the buff is on you.
	row.check = CreateFrame("Frame", nil, row)
	row.check:SetSize(BOX, BOX)
	row.check:SetPoint("LEFT", row, "LEFT", 2, 0)
	Popover.Fill(row.check, { 0, 0, 0, 0.45 })
	Popover.Border(row.check, { 1, 1, 1, 0.3 })
	row.check.tick = row.check:CreateTexture(nil, "OVERLAY")
	if Popover.HasAtlas(TICK) then
		row.check.tick:SetAtlas(TICK)
		row.check.tick:SetSize(13, 11)
	else
		row.check.tick:SetTexture(TICK_TEXTURE)
		row.check.tick:SetSize(18, 18)
	end
	row.check.tick:SetPoint("CENTER", row.check, "CENTER", 0, 0)
	row.icon = row:CreateTexture(nil, "ARTWORK")
	row.icon:SetSize(ICON, ICON)
	row.icon:SetPoint("LEFT", row.check, "RIGHT", 7, 0)
	row.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
	row.hint = Popover.Text(row, fonts.small, "RIGHT")
	row.hint:SetPoint("RIGHT", row, "RIGHT", -6, 0)
	row.name = Popover.Text(row, fonts.body)
	row.name:SetPoint("LEFT", row.icon, "RIGHT", 6, 0)
	row.name:SetPoint("RIGHT", row.hint, "LEFT", -8, 0)
	row:SetScript("OnEnter", ShowTooltip)
	row:SetScript("OnLeave", GameTooltip_Hide)
	rows[index] = row
	return row
end

-- What a click on `row` does now (attributes change only when the action does).
local function SetAction(row, action)
	local key = ""
	if action then
		key = action.type .. "|" .. tostring(action.item or action.macrotext or action.spell)
	end
	if row.actionKey == key then
		return
	end
	row.actionKey = key
	for _, attribute in ipairs(ATTRIBUTES) do
		row:SetAttribute(attribute, action and action[attribute] or nil)
	end
end

-- Lays out `evaluation` (Check.Evaluate): a row per buff, in its fixed order. Out of combat only.
local function Build(evaluation)
	local y, used = 0, 0
	local now = GetTime()
	for _, data in ipairs(evaluation.rows) do
		used = used + 1
		local row = rows[used] or NewRow(used)
		row.data = data
		row:ClearAllPoints()
		row:SetPoint("TOPLEFT", list, "TOPLEFT", 0, -y)
		row.icon:SetTexture(data.icon or QUESTION)
		row.name:SetText(data.name)
		row.check.tick:SetShown(data.have == true)
		row.icon:SetAlpha((data.have or not data.available) and 1 or DIM_ICON)
		if data.have then
			row.name:SetTextColor(1, 1, 1, 0.9)
			local timed = data.expires and data.expires > 0
			row.hint:SetText(timed and Clock(data.expires - now) or "")
			if data.expiring then
				row.hint:SetTextColor(AMBER[1], AMBER[2], AMBER[3])
			else
				row.hint:SetTextColor(1, 1, 1, Popover.DIM)
			end
		else
			local color = data.available and GREY or RED
			row.name:SetTextColor(color[1], color[2], color[3])
			row.hint:SetText(data.hint or "")
			row.hint:SetTextColor(1, 1, 1, Popover.DIM)
		end
		SetAction(row, data.action)
		row:Show()
		y = y + ROW
	end
	for index = used + 1, #rows do
		local row = rows[index]
		row.data = nil
		SetAction(row, nil)
		row:Hide()
	end
	footer:ClearAllPoints()
	footer:SetPoint("TOPLEFT", list, "TOPLEFT", 0, -(y + 6))
	y = y + 6 + ROW
	local preset = evaluation.preset and evaluation.preset.name or L.BUFFS_NO_PRESET
	popover.subtitle:SetText(preset .. "  ·  " .. evaluation.active .. "/" .. evaluation.total)
	popover:Size(WIDTH, y, MAX_LIST)
end

local function Create()
	fonts = Popover.NewFonts("TimmyUIBuffList")
	popover = Popover.New({
		name = "TimmyUIBuffList",
		title = L.BUFFS_TITLE,
		fonts = fonts,
		wheelStep = function()
			return WHEEL * ROW
		end,
		secure = true,
	})
	frame, list = popover.frame, popover.list
	footer = Popover.Text(list, fonts.small)
	footer:SetTextColor(1, 1, 1, Popover.MUTED)
	footer:SetText(L.BUFFS_FOOTER)
	frame:HookScript("OnHide", function()
		ticking = ticking + 1
	end)
end

-- While open: the times count down, and a buff that runs out loses its tick.
local function Tick()
	ticking = ticking + 1
	local generation = ticking
	local function Step()
		if generation ~= ticking or not frame:IsShown() then
			return
		end
		ns.Buffs.Refresh()
		C_Timer.After(1, Step)
	end
	C_Timer.After(1, Step)
end

--- Opens the list from `owner` (the counter), or closes it. Not in combat.
function BuffList.Toggle(owner)
	if not Popover or InCombatLockdown() then
		return
	end
	if not frame then
		Create()
	end
	if frame:IsShown() then
		frame:Hide()
		return
	end
	local evaluation = ns.Buffs.Result()
	if not evaluation then
		return
	end
	popover.offset = 0
	Build(evaluation)
	Popover.Place(frame, owner, ns.Buffs.Frame(), Popover.GAP, true)
	frame:Show()
	Tick()
end

--- Shows `evaluation` while the list is open (out of combat only: its buttons are secure).
function BuffList.Update(evaluation)
	if frame and frame:IsShown() and not InCombatLockdown() then
		Build(evaluation)
	end
end

--- Closes the list (out of combat; in combat the game has closed it).
function BuffList.Hide()
	if frame and frame:IsShown() and not InCombatLockdown() then
		frame:Hide()
	end
end

function BuffList.IsShown()
	return frame ~= nil and frame:IsShown()
end

--- For tests: { shown, title, subtitle, footer, rows = { { name, checked, nameColor, iconAlpha,
--- hint, hintColor, icon, frame, y, type, item, macrotext, spell, unit } }, offset, range, frame,
--- close, scroll }.
function BuffList.Shown()
	local out = { shown = BuffList.IsShown(), rows = {} }
	if not frame then
		return out
	end
	out.frame, out.close, out.scroll = frame, popover.close, popover.scroll
	out.title, out.subtitle = popover.title:GetText(), popover.subtitle:GetText()
	out.footer = footer:GetText()
	out.offset, out.range = popover.offset, popover.range
	for _, row in ipairs(rows) do
		if row:IsShown() then
			out.rows[#out.rows + 1] = {
				name = row.name:GetText(),
				checked = row.check.tick:IsShown(),
				nameColor = { row.name:GetTextColor() },
				iconAlpha = row.icon:GetAlpha(),
				hint = row.hint:GetText(),
				hintColor = { row.hint:GetTextColor() },
				icon = row.icon:GetTexture(),
				frame = row,
				y = select(5, row:GetPoint(1)),
				type = row:GetAttribute("type"),
				item = row:GetAttribute("item"),
				macrotext = row:GetAttribute("macrotext"),
				spell = row:GetAttribute("spell"),
				unit = row:GetAttribute("unit"),
			}
		end
	end
	return out
end

function BuffList.Init()
	ns.On("SETTING_CHANGED", function(key)
		if key == "font" and fonts then
			Popover.ApplyFonts(fonts)
		elseif key == "buffs" and not ns.db.buffs then
			BuffList.Hide()
		end
	end)
end
