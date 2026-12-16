-- Buffs: the checklist window the counter opens, in the popover look (Core/Popover.lua): every buff
-- you could have, in three sections: self buffs (your list's spells), party buffs (class buffs and
-- blessings) and items (your list's items and weapon enhancements); then your list's potions, which
-- aren't buffs: they only have to be in your bags, and don't count. Items and potions have how many you
-- have in your bags or, switched with the header's button beside the X, in your banks (your bank
-- and the Warbank, the account bank, together; remembered in the profile). Each row has a box:
-- ticked when the buff is on you, with the time left (amber in its last five minutes), or the potion
-- in your bags; empty when it's missing, with who can give it (their names in class colour, "You"
-- for you). The hand an oil goes on follows its name. A missing one you could fix now (in your bags,
-- yours to cast, someone here can give it) is dimmed light grey; one you can't (none in your bags) has
-- its name in red. It opens in the middle of the screen and stays where you drag it, until a /reload;
-- its X, Escape or a click on the counter closes it.
--
-- A click uses what a row offers: the item (an elixir, a flask, food; never a potion), the oil or stone
-- on its weapon, or the buff when you can cast it yourself (on you). The header's padlock keeps a click
-- from using up an item by accident: while it's shut only your own casts work. It's shut outside dungeons
-- and raids (again each time the window opens) and open in them, until you click it or zone. Rows are the
-- game's secure action buttons, so the window opens, changes and closes only out of combat; as a fight
-- starts it closes (the game closes it too, should addon code be too late). While the auction house is open,
-- with Auctionator, a Shop button under the list searches it for the list's items (Buffs/Shop.lua).
local _, ns = ...
local L = ns.L
local Popover = ns.Popover

local BuffList = {}
ns.BuffList = BuffList

local WIDTH = 320
local ROW = 22
local ICON = 18
local BOX = 12 -- the check box
local GAP = 8 -- over a section (but the first)
local MAX_LIST = 700 -- the list's most height before it scrolls (a raid's whole list)...
local SCREEN = 0.7 -- ...and at most this much of the screen's
local WHEEL = 3 -- rows a mouse wheel notch scrolls
local EDGE = 6 -- a row's texts from its right end: an item's count, a buff's time left or givers
local COUNT = 40 -- the count's column; an item's time left sits before it
local FOOTER = 32 -- under the list while it has its Shop button
local AMBER = { 1, 0.7, 0.2 }
local GREEN = { 0.4, 0.86, 0.4 }
local RED = { 1, 0.35, 0.35 }
local GREY = { 0.72, 0.72, 0.72 } -- missing, but you could fix it now
local WHITE = { 1, 1, 1 }
local DIM_ICON = 0.5
local HAND = "ff8c8c8c" -- the hand a weapon enhancement goes on, after its name
local QUESTION = "Interface\\Icons\\INV_Misc_QuestionMark"
local ATTRIBUTES = { "type", "item", "macrotext", "spell", "unit" }
-- The sections in their order: the rows' category, the title, and whether they have counts.
local SECTIONS = {
	{ "self", L.BUFFS_SELF },
	{ "party", L.BUFF_PARTY },
	{ "items", L.BUFFS_ITEMS, true },
	{ "potions", L.BUFFS_POTIONS, true },
}
-- The header's button: what a click shows (the bank while the bags are counted).
local BAG_ATLAS, BAG_TEXTURE = "bag-main", "Interface\\Buttons\\Button-Backpack-Up"
local BANK_TEXTURE = "Interface\\Minimap\\Tracking\\Banker"
-- The padlock's pieces on its 20 x 20 button: { x, y (from its bottom left), width, height }. The shackle
-- is shut with both legs in the body, or raised with the right one out.
local BODY = { 5, 3, 10, 7 }
local KEYHOLE = { 9, 5, 2, 3 }
local SHUT = { { 6, 10, 2, 5 }, { 12, 10, 2, 5 }, { 8, 14, 4, 1 }, { 7, 15, 6, 1 } }
local OPEN = { { 6, 10, 2, 7 }, { 12, 13, 2, 4 }, { 8, 16, 4, 1 }, { 7, 17, 6, 1 } }
local REFUSED = 0.8 -- seconds the padlock stays red after a click it held back

local popover, frame, list, toggle, lock, shop
local fonts
local rows = {}
local heading -- the count column's name, on the title line of the first section with counts
local placed = false -- put on the screen once (then it stays where it is)
local ticking = 0 -- the 1 s refresh's generation (while open)
local locked = true -- a click doesn't use up an item

-- Time left: "m:ss" under an hour, "1 h 52 min" over.
local function Clock(seconds)
	seconds = math.max(0, math.floor(seconds + 0.5))
	if seconds >= 3600 then
		return L.BUFFS_HOURS:format(math.floor(seconds / 3600), math.floor(seconds % 3600 / 60))
	end
	return string.format("%d:%02d", math.floor(seconds / 60), math.floor(seconds % 60))
end

-- Tooltips go towards the middle of the screen from the window.
local function TooltipAnchor()
	local x = frame:GetCenter()
	return x and x > UIParent:GetWidth() / 2 and "ANCHOR_LEFT" or "ANCHOR_RIGHT"
end

-- Whether the lock holds back a click on the row of `data`: one that would use up an item. Your own casts
-- use up nothing.
local function Held(data)
	return locked and data.action ~= nil and data.action.type ~= "spell"
end

-- What a row is, under the mouse: the spell or item, and what a click does.
local function ShowTooltip(row)
	local data = row.data
	if not data then
		return
	end
	GameTooltip:SetOwner(row, TooltipAnchor())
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
	if Held(data) then
		GameTooltip:AddLine(L.BUFFS_CLICK_LOCKED, AMBER[1], AMBER[2], AMBER[3])
	elseif action then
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

-- The padlock as the lock is now: red for a moment after a click it held back, amber while it's open
-- outside dungeons and raids, else white and dim until pointed at, as the X.
local function ShowLock()
	local color = WHITE
	if locked and GetTime() < lock.redUntil - 0.01 then
		color = RED
	elseif not locked and not ns.GroupInstance() then
		color = AMBER
	end
	local shackle = locked and SHUT or OPEN
	for index, piece in ipairs(lock.pieces) do
		local spot = shackle[index] or BODY
		piece:ClearAllPoints()
		piece:SetPoint("BOTTOMLEFT", lock, "BOTTOMLEFT", spot[1], spot[2])
		piece:SetSize(spot[3], spot[4])
		piece:SetColorTexture(color[1], color[2], color[3], 1)
	end
	local dim = color == WHITE and not lock:IsMouseOver()
	lock:SetAlpha(dim and Popover.GLYPH_ALPHA or Popover.GLYPH_HOVER_ALPHA)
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
	row.check = Popover.CheckBox(row, BOX) -- ticked when the buff is on you
	row.check:SetPoint("LEFT", row, "LEFT", 2, 0)
	row.icon = row:CreateTexture(nil, "ARTWORK")
	row.icon:SetSize(ICON, ICON)
	row.icon:SetPoint("LEFT", row.check, "RIGHT", 7, 0)
	row.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
	row.hint = Popover.Text(row, fonts.small, "RIGHT")
	row.count = Popover.Text(row, fonts.body, "RIGHT")
	row.count:SetPoint("RIGHT", row, "RIGHT", -EDGE, 0)
	row.name = Popover.Text(row, fonts.body)
	row:SetScript("OnEnter", ShowTooltip)
	row:SetScript("OnLeave", GameTooltip_Hide)
	row:SetScript("PostClick", function(self)
		if self.data and Held(self.data) then
			lock.redUntil = GetTime() + REFUSED
			ShowLock()
			C_Timer.After(REFUSED, ShowLock)
		end
	end)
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

-- How many of an item's or a potion's row `data` there are where the window counts now: your bags, or
-- your banks.
local function Number(data)
	if ns.db.buffsBanks then
		return (data.bank or 0) + (data.account or 0)
	end
	return data.bags or 0
end

-- An item's or a potion's count (`counted`; a buff has none): none in the bags is red while the buff
-- or the potion is missing; none in the banks is a muted dash.
local function SetCount(row, data, counted)
	local text = row.count
	text:SetShown(counted)
	if not counted then
		return
	end
	local number = Number(data)
	if number > 0 then
		text:SetText(tostring(number))
		text:SetTextColor(1, 1, 1, 0.9)
	elseif ns.db.buffsBanks then
		text:SetText("–")
		text:SetTextColor(1, 1, 1, Popover.MUTED)
	else
		text:SetText("0")
		if data.have then
			text:SetTextColor(1, 1, 1, Popover.MUTED)
		else
			text:SetTextColor(RED[1], RED[2], RED[3])
		end
	end
end

-- Row `row` shows `data` at `y` in the list, an item or a potion (`counted`) with its count.
local function Fill(row, data, y, now, counted)
	row.data = data
	row:ClearAllPoints()
	row:SetPoint("TOPLEFT", list, "TOPLEFT", 0, -y)
	row.icon:SetTexture(data.icon or QUESTION)
	row.name:SetText(data.where and data.name .. "  |c" .. HAND .. data.where .. "|r" or data.name)
	row.hint:ClearAllPoints()
	row.hint:SetPoint("RIGHT", row, "RIGHT", -(counted and EDGE + COUNT or EDGE), 0)
	row.name:ClearAllPoints()
	row.name:SetPoint("LEFT", row.icon, "RIGHT", 6, 0)
	row.name:SetPoint("RIGHT", row.hint, "LEFT", -8, 0)
	SetCount(row, data, counted)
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
	SetAction(row, not Held(data) and data.action or nil)
	row:Show()
end

-- The count column's name, on the title line at `y` (nil: nothing has a count, hidden).
local function SetHeading(y)
	if not heading then
		heading = Popover.Text(list, fonts.small, "RIGHT")
		heading:SetTextColor(1, 1, 1, Popover.MUTED)
	end
	heading:SetShown(y ~= nil)
	if y then
		heading:ClearAllPoints()
		heading:SetPoint("TOPRIGHT", list, "TOPLEFT", WIDTH - EDGE, -y)
		heading:SetText(ns.db.buffsBanks and L.BUFFS_BANKS or L.BUFFS_BAGS)
	end
end

-- A button in the header, left of `beside`: dim until pointed at, as the X. `tip()` is its tooltip,
-- `click()` what a click does.
local function HeaderButton(beside, tip, click)
	local button = CreateFrame("Button", nil, popover.header)
	button:SetSize(20, 20)
	button:SetPoint("RIGHT", beside, "LEFT", -4, 0)
	button:SetAlpha(Popover.GLYPH_ALPHA)
	button:SetScript("OnEnter", function(self)
		self:SetAlpha(Popover.GLYPH_HOVER_ALPHA)
		GameTooltip:SetOwner(self, "ANCHOR_TOP")
		GameTooltip:SetText(tip())
		GameTooltip:Show()
	end)
	button:SetScript("OnLeave", function(self)
		self:SetAlpha(Popover.GLYPH_ALPHA)
		GameTooltip:Hide()
	end)
	button:SetScript("OnClick", function(self)
		click()
		if GameTooltip:GetOwner() == self then
			self:GetScript("OnEnter")(self) -- what a click does now
		end
	end)
	return button
end

-- The button beside the X: switches the counts between your bags and your banks. Its icon is what a
-- click shows (the banker's purse while the bags are counted, a bag while the banks are).
local function NewToggle()
	local button = HeaderButton(popover.close, function()
		return ns.db.buffsBanks and L.BUFFS_SHOW_BAGS or L.BUFFS_SHOW_BANKS
	end, function()
		ns.Set("buffsBanks", not ns.db.buffsBanks)
	end)
	button.icon = button:CreateTexture(nil, "ARTWORK")
	button.icon:SetSize(16, 16)
	button.icon:SetPoint("CENTER")
	return button
end

-- The padlock beside it (ShowLock draws it as it is now).
local function NewLock()
	local button = HeaderButton(toggle, function()
		return locked and L.BUFFS_LOCKED or L.BUFFS_UNLOCKED
	end, function()
		locked = not locked
		BuffList.Update(ns.Buffs.Result())
	end)
	button:HookScript("OnLeave", ShowLock) -- dim again only while it's white
	button.redUntil = 0
	button.pieces = {} -- the shackle's, then the body
	for index = 1, #SHUT + 1 do
		button.pieces[index] = button:CreateTexture(nil, "ARTWORK")
	end
	local keyhole = button:CreateTexture(nil, "OVERLAY")
	keyhole:SetPoint("BOTTOMLEFT", KEYHOLE[1], KEYHOLE[2])
	keyhole:SetSize(KEYHOLE[3], KEYHOLE[4])
	keyhole:SetColorTexture(0, 0, 0, 0.8)
	return button
end

local function SetToggle()
	local icon = toggle.icon
	if not ns.db.buffsBanks then
		icon:SetTexCoord(0, 1, 0, 1)
		icon:SetTexture(BANK_TEXTURE)
	elseif Popover.HasAtlas(BAG_ATLAS) then
		icon:SetAtlas(BAG_ATLAS)
	else
		icon:SetTexture(BAG_TEXTURE)
	end
end

-- Lays out `evaluation` (Check.Evaluate): its sections with their rows. Out of combat only.
local function Build(evaluation)
	local sections = {}
	for _, data in ipairs(evaluation.rows) do
		sections[data.category] = sections[data.category] or {}
		table.insert(sections[data.category], data)
	end
	local now, y, used, titles = GetTime(), 0, 0, 0
	local headingY
	for _, section in ipairs(SECTIONS) do
		local shown, title, counted = sections[section[1]], section[2], section[3] == true
		if shown then
			titles = titles + 1
			y = titles > 1 and y + GAP or y
			headingY = headingY or (counted and y or nil)
			y = popover:Section(titles, title, y)
			for _, data in ipairs(shown) do
				used = used + 1
				Fill(rows[used] or NewRow(used), data, y, now, counted)
				y = y + ROW
			end
		end
	end
	SetToggle()
	ShowLock()
	SetHeading(headingY)
	popover:HideSections(titles + 1)
	for index = used + 1, #rows do
		local row = rows[index]
		row.data = nil
		SetAction(row, nil)
		row:Hide()
	end
	local preset = evaluation.preset and evaluation.preset.name or L.BUFFS_NO_PRESET
	popover.subtitle:SetText(preset .. "  ·  " .. evaluation.active .. "/" .. evaluation.total)
	popover:Size(WIDTH, y, math.min(MAX_LIST, math.floor(UIParent:GetHeight() * SCREEN)))
	local shopping = ns.BuffShop ~= nil and ns.BuffShop.Available()
	shop:SetShown(shopping)
	if shopping then
		frame:SetHeight(frame:GetHeight() + FOOTER)
	end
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
	toggle = NewToggle()
	lock = NewLock()
	popover.subtitle:SetPoint("RIGHT", lock, "LEFT", -6, 0) -- a long list name ends before it
	shop = Popover.Button(frame, L.BUFFS_SHOP, 80, 22, fonts.small)
	shop:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -Popover.PAD, 10)
	shop.tooltip = L.BUFFS_SHOP_TIP
	shop:SetScript("OnClick", function()
		ns.BuffShop.Search()
	end)
	shop:Hide()
	popover:Window()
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

--- Opens the window, or closes it. Not in combat.
function BuffList.Toggle()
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
	if not ns.GroupInstance() then
		locked = true -- unlocking out here lasts until the window closes
	end
	popover.offset = 0
	Build(evaluation)
	if not placed then
		-- Centred, from its top edge down.
		placed = true
		frame:ClearAllPoints()
		frame:SetPoint("TOP", UIParent, "CENTER", 0, math.floor(frame:GetHeight() / 2))
	end
	frame:Show()
	Tick()
end

--- Shows `evaluation` while the window is open (out of combat only: its buttons are secure).
function BuffList.Update(evaluation)
	if evaluation and frame and frame:IsShown() and not InCombatLockdown() then
		Build(evaluation)
	end
end

--- Closes the window (out of combat; in combat the game has closed it).
function BuffList.Hide()
	if frame and frame:IsShown() and not InCombatLockdown() then
		frame:Hide()
	end
end

function BuffList.IsShown()
	return frame ~= nil and frame:IsShown()
end

--- For tests: { shown, title, subtitle, sections = { { title, y } }, heading (the count
--- column's name, nil when hidden), headingX, headingY, toggle (the header's button), lock (its padlock),
--- locked, shop (the Shop button, nil when hidden), rows = { { name,
--- category, checked, nameColor, iconAlpha, hint, hintColor, count (nil when hidden), countColor,
--- icon, frame, y, type, item, macrotext, spell, unit } }, offset, range, frame, close, scroll }.
function BuffList.Shown()
	local out = { shown = BuffList.IsShown(), rows = {}, sections = {} }
	if not frame then
		return out
	end
	out.frame, out.close, out.scroll, out.toggle = frame, popover.close, popover.scroll, toggle
	out.lock, out.locked = lock, locked
	out.shop = shop:IsShown() and shop or nil
	out.title, out.subtitle = popover.title:GetText(), popover.subtitle:GetText()
	out.offset, out.range = popover.offset, popover.range
	for _, section in ipairs(popover.sections) do
		if section:IsShown() then
			out.sections[#out.sections + 1] = { title = section:GetText(), y = select(5, section:GetPoint(1)) }
		end
	end
	if heading and heading:IsShown() then
		out.heading = heading:GetText()
		out.headingX, out.headingY = select(4, heading:GetPoint(1))
	end
	for _, row in ipairs(rows) do
		if row:IsShown() then
			local shown = {
				name = row.name:GetText(),
				category = row.data and row.data.category,
				checked = row.check.tick:IsShown(),
				nameColor = { row.name:GetTextColor() },
				iconAlpha = row.icon:GetAlpha(),
				hint = row.hint:GetText(),
				hintColor = { row.hint:GetTextColor() },
				count = row.count:IsShown() and row.count:GetText() or nil,
				countColor = { row.count:GetTextColor() },
				icon = row.icon:GetTexture(),
				frame = row,
				y = select(5, row:GetPoint(1)),
				type = row:GetAttribute("type"),
				item = row:GetAttribute("item"),
				macrotext = row:GetAttribute("macrotext"),
				spell = row:GetAttribute("spell"),
				unit = row:GetAttribute("unit"),
			}
			out.rows[#out.rows + 1] = shown
		end
	end
	return out
end

function BuffList.Init()
	-- Where you arrive sets the lock.
	ns.RegisterEvent("PLAYER_ENTERING_WORLD", function()
		locked = not ns.GroupInstance()
	end)
	ns.On("SETTING_CHANGED", function(key)
		if key == "font" and fonts then
			Popover.ApplyFonts(fonts)
		elseif key == "buffs" and not ns.db.buffs then
			BuffList.Hide()
		elseif key == "buffsBanks" then
			BuffList.Update(ns.Buffs.Result())
		end
	end)
end
