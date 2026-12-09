-- The settings window's Buffs > Lists tab: your buff lists (in the code "presets"; the
-- built-in ones under New, Templates.lua, are what the player sees as presets). On top, the list
-- being edited (New, Copy, Delete, Export, Import), its name, and whether this character uses
-- it in dungeons and in raids. Under it, the class buffs it expects (ticked: counted once someone in
-- the group can give them) and the blessings it wants, then its entries, a row each: what
-- kind it is (Item: its buff on you; Weapon: an oil or stone on that weapon; Buff: a spell's
-- buff on you), its IDs, what counts, remove, up and down, and Add item under them. Then its potions
-- (items that only have to be in your bags), a row each: its IDs, their names, remove, up and down,
-- and Add potion under them.
local _, ns = ...
local L = ns.L
local Data = ns.BuffData
local Presets = ns.BuffPresets
local Theme = ns.Theme
local Widgets = ns.Widgets

local BuffsPage = {}
ns.BuffsPage = BuffsPage

local PAD = 45
local ROW_HEIGHT = 36
local TABLE_TOP = 50 -- a table's title and column names, over its first row
local TABLE_GAP = 24 -- between the entries' table and the potions'
local ADD_GAP, ADD_HEIGHT = 10, 28 -- a table's add button, under its last row
local MARGIN = 8 -- under the last row
local GRID_ROW = 28
local GRID_COLUMNS = { 0, 283, 566 }
local BLESSING_COLUMNS = { 200, 340, 480 }
local CONTENT_WIDTH = 850
local CONFIRM_SECONDS = 4 -- Delete's "Sure?" lasts this long
local QUESTION_MARK = "Interface\\Icons\\INV_Misc_QuestionMark"
local RED = { 1, 0.35, 0.35 }
local KINDS = { "item", "weapon", "spell" }
local KIND_NAMES = { item = "BUFF_KIND_ITEM", weapon = "BUFF_KIND_WEAPON", spell = "BUFF_KIND_SPELL" }
local TABLES = { "entries", "potions" } -- a list's tables (its fields), one under the other

local page, scroll, content, status
local controls = {} -- the widgets around the tables (tests read them)
local partyChecks, blessingChecks = {}, {}
local tables = {} -- [field] = its frame: rows (made as needed), top (where it starts in the scroll area)
local tablesTop = 0 -- where the first one starts
local selected -- the ID of the preset being edited
local selectedIn -- the profile it is in (each profile has its own lists, their IDs too)
local confirming = 0 -- Delete's "Sure?": its generation (0: not asking)

local function MyClass()
	local _, class = UnitClass("player")
	return class
end

local function ClassName(class)
	local names = LOCALIZED_CLASS_NAMES_MALE
	if type(names) == "table" and names[class] then
		return names[class]
	end
	return class:sub(1, 1) .. class:sub(2):lower()
end

local function Profile()
	local _, profile = ns.Profiles.Current()
	return profile
end

-- Edits preset `id` of the profile in use.
local function SetSelected(id)
	selected, selectedIn = id, Profile()
end

-- The preset being edited (the first one when none is picked, it is gone or the profile in use
-- changed), or nil.
local function Selected()
	local profile = Profile()
	local preset = selectedIn == profile and selected and Presets.Get(selected)
	if not preset then
		preset = Presets.All()[1]
		selected, selectedIn = preset and preset.id or nil, profile
	end
	return preset
end

local function IDText(ids)
	local parts = {}
	for i, id in ipairs(ids) do
		parts[i] = tostring(id)
	end
	return table.concat(parts, ", ")
end

local function IsItemKind(entry)
	return entry.kind ~= "spell"
end

local function Known(entry, id)
	if IsItemKind(entry) then
		return ns.ItemExists(id)
	end
	return ns.SpellName(id) ~= nil
end

local function Label(entry, id)
	if IsItemKind(entry) then
		return ns.ItemName(id) or L.UNKNOWN_ITEM:format(id)
	end
	return ns.SpellName(id) or L.UNKNOWN_SPELL:format(id)
end

-- Whether item `id` is food (its buff: any Well Fed).
local function IsFood(id)
	if not (C_Item and C_Item.GetItemSpell) then
		return false
	end
	local ok, name = pcall(C_Item.GetItemSpell, id)
	return ok and type(name) == "string" and Data.IsFoodSpell(name)
end

-- The class buff that makes all of items `ids` needless (they're scrolls of its stat,
-- Data.STAND_INS), or nil.
local function StandInFor(ids)
	local key
	for _, id in ipairs(ids) do
		local each = Data.STAND_INS[id]
		if not each or (key and each ~= key) then
			return nil
		end
		key = each
	end
	return key and Data.BY_KEY[key]
end

-- What counts for an entry, in words: its items' or spells' names.
local function EntryText(entry)
	if #entry.ids == 0 then
		return entry.kind == "weapon" and L.BUFF_ANY_ENHANCEMENT or L.BUFF_NO_IDS
	end
	local names, seen = {}, {}
	for _, id in ipairs(entry.ids) do
		local name = Label(entry, id)
		if not seen[name] then -- a spell's ranks share a name
			seen[name] = true
			names[#names + 1] = name
		end
	end
	local text = table.concat(names, ", ")
	local buff = entry.kind == "item" and StandInFor(entry.ids)
	if buff then
		text = L.BUFF_STAND_IN:format(text, ns.SpellName(buff.ids[1]) or buff.key)
	elseif entry.kind == "item" and IsFood(entry.ids[1]) then
		text = L.BUFF_ANY_WELL_FED:format(text)
	end
	return text
end

local function EntryIcon(entry)
	local first = entry.ids[1]
	if not first then
		return nil
	end
	if IsItemKind(entry) then
		return ns.ItemIcon(first)
	end
	return ns.SpellIcon(first)
end

local function Unknown(entry)
	for _, id in ipairs(entry.ids) do
		if not Known(entry, id) then
			return true
		end
	end
	return false
end

-- The entry or potion row `row` is for.
local function Entry(row)
	local preset = Selected()
	return preset and preset[row.which][row.index]
end

-- Says `text` under the lists, or beside table `host`'s add button; any other message goes.
local function SetStatus(text, host)
	if not status then
		return
	end
	status:SetText("")
	for _, each in pairs(tables) do
		each.status:SetText("")
	end
	local target = host and host.status or status
	target:SetText(text or "")
end

------------------------------------------------------------------------------
-- Rows

-- Puts an entry's or a potion's values into its row. A box being typed in and open menus are left alone.
local function Fill(row)
	local entry = Entry(row)
	if not entry then
		row:Hide()
		return
	end
	row:Show()
	local weapon = entry.kind == "weapon"
	if row.which == "entries" then -- a potion has no kind, nor a hand
		row.kind:Refresh()
		row.slot:SetShown(weapon)
		if weapon then
			row.slot:Refresh()
		end
	end
	if not row.ids:HasFocus() then
		row.ids:SetText(IDText(entry.ids))
	end
	if Unknown(entry) then
		row.ids:SetTextColor(RED[1], RED[2], RED[3])
	else
		row.ids:SetTextColor(1, 1, 1)
	end
	row.icon:SetTexture(EntryIcon(entry) or QUESTION_MARK)
	row.label:ClearAllPoints()
	row.label:SetPoint("LEFT", weapon and row.slot or row.ids, "RIGHT", 10, 0)
	row.label:SetPoint("RIGHT", row, "LEFT", 700, 0)
	row.label:SetText(EntryText(entry))
	local count = #Selected()[row.which]
	row.up:SetEnabled(row.index > 1)
	row.down:SetEnabled(row.index < count)
end

local function Update(row, fields)
	Presets.UpdateEntry(selected, row.index, fields, row.which)
end

local function CommitIDs(box)
	local row = box:GetParent()
	if box.cancelled then
		box.cancelled = nil
		Fill(row)
		return
	end
	Update(row, { ids = ns.ParseSpellIDs(box:GetText()) })
	local entry = Entry(row)
	box:SetText(entry and IDText(entry.ids) or "")
	Fill(row)
end

-- The IDs' names (red for IDs the game doesn't know).
local function IDTooltip(box)
	local entry = Entry(box:GetParent())
	if not entry then
		return
	end
	local items = IsItemKind(entry)
	GameTooltip:SetOwner(box, "ANCHOR_TOP")
	GameTooltip:SetText(items and L.ITEM_IDS or L.SPELL_IDS)
	if #entry.ids == 0 then
		GameTooltip:AddLine(items and L.NO_ITEMS or L.NO_SPELLS, RED[1], RED[2], RED[3], true)
	end
	for _, id in ipairs(entry.ids) do
		if Known(entry, id) then
			GameTooltip:AddDoubleLine(tostring(id), Label(entry, id), 1, 1, 1, 1, 0.82, 0)
		else
			local unknown = items and L.UNKNOWN_ITEM_IDS or L.UNKNOWN_IDS
			GameTooltip:AddLine(unknown:format(id), RED[1], RED[2], RED[3])
		end
	end
	GameTooltip:Show()
end

-- What an entry's row has beyond a potion's: its kind and, for a weapon, the hand.
local function NewKind(row)
	local kinds = {}
	for _, kind in ipairs(KINDS) do
		kinds[#kinds + 1] = { kind, L[KIND_NAMES[kind]] }
	end
	row.kind = Widgets.Dropdown(row, {
		width = 130,
		choices = kinds,
		get = function()
			local entry = Entry(row)
			return entry and entry.kind
		end,
		set = function(value)
			Update(row, { kind = value })
			Fill(row)
		end,
	})
	row.kind:SetHeight(26)
	row.kind:SetPoint("LEFT", row, "LEFT", 8, 0)
	row.slot = Widgets.Dropdown(row, {
		width = 110,
		choices = { { "main", L.BUFFS_MAIN_HAND }, { "off", L.BUFFS_OFF_HAND } },
		get = function()
			local entry = Entry(row)
			return entry and entry.slot
		end,
		set = function(value)
			Update(row, { slot = value })
			Fill(row)
		end,
	})
	row.slot:SetHeight(26)
	row.slot:SetPoint("LEFT", row.ids, "RIGHT", 10, 0)
end

-- Row `index` of table `host`. A potion's IDs take the room of an entry's kind too, so the names line up.
local function NewRow(host, index)
	local row = CreateFrame("Frame", nil, host)
	row:SetSize(CONTENT_WIDTH, ROW_HEIGHT)
	row:SetPoint("TOPLEFT", host, "TOPLEFT", 0, -TABLE_TOP - (index - 1) * ROW_HEIGHT)
	row.which, row.index = host.which, index
	Theme.Fill(row, index % 2 == 1 and Theme.COLORS.bandOdd or Theme.COLORS.bandEven)
	local potion = host.which == "potions"

	row.icon = row:CreateTexture(nil, "ARTWORK")
	row.icon:SetSize(22, 22)
	row.icon:SetPoint("LEFT", row, "LEFT", potion and 8 or 148, 0)
	row.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)

	row.ids = Widgets.EditBox(row, potion and 270 or 130, 26)
	row.ids:SetPoint("LEFT", row.icon, "RIGHT", 10, 0)
	row.ids:SetMaxLetters(180) -- 20 IDs
	row.ids.OnCommit = CommitIDs
	row.ids:SetScript("OnEnter", IDTooltip)
	row.ids:SetScript("OnLeave", GameTooltip_Hide)

	if not potion then
		NewKind(row)
	end

	row.label = Theme.Text(row, 13, Theme.WHITE.label)

	row.remove = Widgets.IconButton(row, "close", 22)
	row.remove:SetPoint("LEFT", row, "LEFT", 720, 0)
	row.remove:SetScript("OnClick", function()
		-- Drop an edit in progress first: the row shows the next one afterwards.
		if row.ids:HasFocus() then
			row.ids.cancelled = true
			row.ids:ClearFocus()
		end
		Presets.RemoveEntry(selected, row.index, row.which)
	end)

	for _, arrow in ipairs({ { "up", -1 }, { "down", 1 } }) do
		local key, offset = arrow[1], arrow[2]
		local button = Widgets.IconButton(row, key, 22)
		button:SetScript("OnClick", function()
			Presets.MoveEntry(selected, row.index, offset, row.which)
		end)
		row[key] = button
	end
	row.up:SetPoint("LEFT", row.remove, "RIGHT", 10, 0)
	row.down:SetPoint("LEFT", row.up, "RIGHT", 2, 0)

	host.rows[index] = row
	return row
end

local AddRow

-- The table of the list's field `which`: its title and column names ({ text, x }), then its rows (they
-- come as needed, and BuffsPage.Refresh puts the table in its place), then its button `add` that adds one
-- of kind `kind` (`full` says why when it can't).
local function NewTable(which, title, columns, add, kind, full)
	local host = CreateFrame("Frame", nil, content)
	host:SetSize(CONTENT_WIDTH, TABLE_TOP)
	host.which, host.rows = which, {}
	Widgets.Section(host, title, CONTENT_WIDTH):SetPoint("TOPLEFT", host, "TOPLEFT", 0, 0)
	for _, column in ipairs(columns) do
		local label = Theme.Text(host, 12, Theme.WHITE.muted)
		label:SetPoint("TOPLEFT", host, "TOPLEFT", column[2], -30)
		label:SetText(column[1]:upper())
	end
	host.add = Widgets.Button(host, add, 140, ADD_HEIGHT)
	host.add:SetScript("OnClick", function()
		AddRow(which, kind, full)
	end)
	host.status = Theme.Text(host, 12, Theme.WHITE.dim)
	host.status:SetPoint("LEFT", host.add, "RIGHT", 14, 0)
	tables[which] = host
	return host
end

-- Adds an empty row to table `which`, ready for its IDs and in view with the add button under it; `full`
-- says why when it can't.
function AddRow(which, kind, full)
	local index = selected and Presets.AddEntry(selected, { kind = kind, ids = {} }, which)
	local host = tables[which]
	SetStatus(not index and full or "", host)
	local row = host.rows[index]
	if row then
		row.ids:SetFocus()
		local top = host.top + TABLE_TOP + (index - 1) * ROW_HEIGHT
		local bottom = top + ROW_HEIGHT + ADD_GAP + ADD_HEIGHT + MARGIN
		scroll:ScrollTo(math.max(bottom - scroll:GetHeight(), math.min(top, scroll.offset)))
	end
end

------------------------------------------------------------------------------
-- The page

local function StopConfirming()
	confirming = 0
	controls.delete:SetText(L.BUFF_DELETE)
end

function BuffsPage.Refresh()
	if not page then
		return
	end
	local preset = Selected()
	local any = preset ~= nil
	controls.preset:Refresh()
	controls.preset:SetEnabled(any)
	local share = Presets.CanShare()
	controls.copy:SetEnabled(any)
	controls.delete:SetEnabled(any)
	controls.export:SetEnabled(any and share)
	controls.import:SetEnabled(share)
	for _, widget in ipairs({
		controls.nameLabel,
		controls.name,
		controls.useLabel,
		controls.dungeons,
		controls.dungeonsLabel,
		controls.raids,
		controls.raidsLabel,
		scroll,
	}) do
		widget:SetShown(any)
	end
	controls.empty:SetShown(not any)
	if not any then
		SetStatus("")
		return
	end
	if not controls.name:HasFocus() then
		controls.name:SetText(preset.name)
	end
	controls.useLabel:SetText(L.BUFF_USE_ON)
	controls.dungeons:Refresh()
	controls.raids:Refresh()
	for _, buff in ipairs(Data.PARTY) do
		partyChecks[buff.key]:Refresh()
	end
	for _, kind in ipairs(Data.BLESSING_ORDER) do
		blessingChecks[kind]:Refresh()
	end
	local y = tablesTop
	for _, which in ipairs(TABLES) do
		local host, count = tables[which], #preset[which]
		host.top = y
		host:ClearAllPoints()
		host:SetPoint("TOPLEFT", content, "TOPLEFT", 0, -y)
		host:SetHeight(TABLE_TOP + count * ROW_HEIGHT + ADD_GAP + ADD_HEIGHT)
		host.add:ClearAllPoints()
		host.add:SetPoint("TOPLEFT", host, "TOPLEFT", 0, -(TABLE_TOP + count * ROW_HEIGHT + ADD_GAP))
		for index = 1, count do
			Fill(host.rows[index] or NewRow(host, index))
		end
		for index = count + 1, #host.rows do
			host.rows[index]:Hide()
		end
		y = y + host:GetHeight() + TABLE_GAP
	end
	scroll:SetContentHeight(y - TABLE_GAP + MARGIN)
end

--- Edits preset `id` (when the page shows).
function BuffsPage.Select(id)
	if id and Presets.Get(id) then
		SetSelected(id)
	end
	if page and confirming ~= 0 then
		StopConfirming()
	end
	SetStatus("")
	BuffsPage.Refresh()
end

--- The preset being edited (its ID), or nil.
function BuffsPage.Selected()
	Selected()
	return selected
end

-- New: an empty preset, or (when there are built-in ones) a menu of them.
local function NewPreset(raw)
	local id, reason = Presets.Add(raw)
	if not id then
		SetStatus(reason == "FULL" and L.BUFF_FULL or "")
		return
	end
	BuffsPage.Select(id)
	controls.name:SetFocus()
	controls.name:HighlightText()
end

-- A new preset from built-in template `template` (Templates.lua), under its name.
local function FromTemplate(template)
	local raw = {}
	for key, value in pairs(template.preset) do
		raw[key] = value
	end
	raw.name = template.name
	NewPreset(raw)
end

local function TemplateButtons(level, templates)
	for _, template in ipairs(templates) do
		level:CreateButton(template.label or template.name, function()
			FromTemplate(template)
		end)
	end
end

-- New: an empty preset, or (with built-in ones) a menu: an empty preset, your class's built-in
-- presets, then the other classes' in a submenu each.
local function OnNew(button)
	local templates = Data.TEMPLATES
	if #templates == 0 or not (MenuUtil and MenuUtil.CreateContextMenu) then
		NewPreset({ name = L.BUFFS_PRESET_NAME })
		return
	end
	local class = MyClass()
	local mine, others, classes = {}, {}, {}
	for _, template in ipairs(templates) do
		if template.class == class then
			mine[#mine + 1] = template
		else
			if not others[template.class] then
				others[template.class] = {}
				classes[#classes + 1] = template.class
			end
			table.insert(others[template.class], template)
		end
	end
	table.sort(classes, function(a, b)
		return ClassName(a) < ClassName(b)
	end)
	MenuUtil.CreateContextMenu(button, function(_, root)
		root:CreateButton(L.BUFF_NEW_EMPTY, function()
			NewPreset({ name = L.BUFFS_PRESET_NAME })
		end)
		if #mine > 0 then
			root:CreateDivider()
			root:CreateTitle(L.BUFF_NEW_PRESETS:format(ClassName(class)))
			TemplateButtons(root, mine)
		end
		if #classes > 0 then
			root:CreateDivider()
			local other = root:CreateButton(L.BUFF_NEW_OTHER)
			for _, each in ipairs(classes) do
				TemplateButtons(other:CreateButton(ns.ClassColored(ClassName(each), each)), others[each])
			end
		end
	end)
end

local function OnDelete()
	if not selected then
		return
	end
	if confirming == 0 then
		confirming = confirming + 1
		local generation = confirming
		controls.delete:SetText("|cffff5959" .. L.BUFF_DELETE_SURE .. "|r")
		C_Timer.After(CONFIRM_SECONDS, function()
			if confirming == generation then
				StopConfirming()
			end
		end)
		return
	end
	StopConfirming()
	if controls.name:HasFocus() then
		controls.name.cancelled = true
		controls.name:ClearFocus()
	end
	Presets.Remove(selected)
	selected = nil
	BuffsPage.Refresh()
end

local function CommitName(box)
	if box.cancelled then
		box.cancelled = nil
	elseif selected then
		Presets.Rename(selected, box:GetText())
	end
	local preset = Selected()
	box:SetText(preset and preset.name or "")
end

local function Button(text, width, anchor, x)
	local button = Widgets.Button(page, text, width, 30)
	button:SetPoint("LEFT", anchor, "RIGHT", x, 0)
	return button
end

-- A checkbox with its name after it; get() says whether it is ticked, set(on) on a click.
local function Check(parent, x, y, text, get, set)
	local check = Widgets.Checkbox(parent, get, set)
	check:SetPoint("TOPLEFT", parent, "TOPLEFT", x, y)
	local label = Theme.Text(parent, 13, Theme.WHITE.label)
	label:SetPoint("LEFT", check, "RIGHT", 8, 0)
	label:SetText(text)
	check.label = label
	return check, label
end

-- Whether the preset being edited counts party buff `key` / wants blessing `kind`.
local function PartyOn(key)
	local preset = Selected()
	return preset ~= nil and Presets.Party(preset, key, MyClass())
end

local function BlessingOn(kind)
	local preset = Selected()
	if not preset then
		return false
	end
	for _, each in ipairs(Presets.WantedBlessings(preset, MyClass())) do
		if each == kind then
			return true
		end
	end
	return false
end

-- Builds the tab in `host` (the window's content).
function BuffsPage.Attach(host)
	page = CreateFrame("Frame", nil, host)
	page:SetAllPoints()

	-- The preset being edited, and what to do with presets.
	controls.preset = Widgets.Dropdown(page, {
		width = 230,
		choices = function()
			local list = {}
			for _, preset in ipairs(Presets.All()) do
				list[#list + 1] = { preset.id, preset.name .. Presets.Marks(preset.id) }
			end
			return list
		end,
		get = function()
			return selected
		end,
		set = function(value)
			if controls.name:HasFocus() then
				controls.name:ClearFocus()
			end
			BuffsPage.Select(value)
		end,
	})
	controls.preset:SetPoint("TOPLEFT", page, "TOPLEFT", PAD, -24)
	controls.new = Button(L.BUFF_NEW, 80, controls.preset, 10)
	controls.new:SetScript("OnClick", OnNew)
	controls.copy = Button(L.BUFF_COPY, 80, controls.new, 6)
	controls.copy:SetScript("OnClick", function()
		local id, reason = Presets.Copy(selected)
		if id then
			BuffsPage.Select(id)
		else
			SetStatus(reason == "FULL" and L.BUFF_FULL or "")
		end
	end)
	controls.delete = Button(L.BUFF_DELETE, 90, controls.copy, 6)
	controls.delete:SetScript("OnClick", OnDelete)
	controls.export = Button(L.BUFF_EXPORT, 80, controls.delete, 6)
	controls.export:SetScript("OnClick", function()
		if ns.BuffShare and selected then
			ns.BuffShare.Export(selected)
		end
	end)
	controls.import = Button(L.BUFF_IMPORT, 80, controls.export, 6)
	controls.import:SetScript("OnClick", function()
		if ns.BuffShare then
			ns.BuffShare.Import()
		end
	end)

	-- Its name and this character's picks.
	controls.nameLabel = Theme.Text(page, 14, Theme.WHITE.label)
	controls.nameLabel:SetPoint("TOPLEFT", controls.preset, "BOTTOMLEFT", 0, -22)
	controls.nameLabel:SetText(L.BUFF_NAME)
	controls.name = Widgets.EditBox(page, 220, 26)
	controls.name:SetPoint("LEFT", controls.nameLabel, "RIGHT", 12, 0)
	controls.name:SetMaxLetters(32)
	controls.name.OnCommit = CommitName
	controls.useLabel = Theme.Text(page, 14, Theme.WHITE.label)
	controls.useLabel:SetPoint("LEFT", controls.name, "RIGHT", 28, 0)
	controls.dungeons, controls.dungeonsLabel = Check(page, 0, 0, L.BUFF_DUNGEONS, function()
		return selected ~= nil and Presets.Assigned("dungeon") == selected
	end, function(on)
		Presets.Assign("dungeon", on and selected or nil)
	end)
	controls.dungeons:ClearAllPoints()
	controls.dungeons:SetPoint("LEFT", controls.useLabel, "RIGHT", 10, 0)
	controls.raids, controls.raidsLabel = Check(page, 0, 0, L.BUFF_RAIDS, function()
		return selected ~= nil and Presets.Assigned("raid") == selected
	end, function(on)
		Presets.Assign("raid", on and selected or nil)
	end)
	controls.raids:ClearAllPoints()
	controls.raids:SetPoint("LEFT", controls.dungeonsLabel, "RIGHT", 18, 0)
	controls.empty = Theme.Text(page, 14, Theme.WHITE.dim)
	controls.empty:SetPoint("TOPLEFT", controls.preset, "BOTTOMLEFT", 0, -22)
	controls.empty:SetText(L.BUFF_NO_PRESETS)

	scroll = Widgets.ScrollArea(page)
	scroll:SetPoint("TOPLEFT", controls.nameLabel, "BOTTOMLEFT", 0, -22)
	scroll:SetPoint("BOTTOMRIGHT", page, "BOTTOMRIGHT", -PAD, 24)
	content = scroll.child
	content:SetWidth(CONTENT_WIDTH)

	-- Party buffs: a tick each, in three columns; then the blessings.
	local party = Widgets.Section(content, L.BUFF_PARTY, CONTENT_WIDTH)
	party:SetPoint("TOPLEFT", content, "TOPLEFT", 0, 0)
	controls.defaults = Widgets.Button(content, L.BUFF_DEFAULTS, 100, 26)
	controls.defaults:SetPoint("TOPRIGHT", content, "TOPRIGHT", 0, 6)
	controls.defaults:SetScript("OnClick", function()
		Presets.ResetParty(selected)
	end)
	Widgets.Tooltip(controls.defaults, L.BUFF_DEFAULTS, L.BUFF_DEFAULTS_TOOLTIP)
	local y = -30
	for index, buff in ipairs(Data.PARTY) do
		local column = (index - 1) % #GRID_COLUMNS + 1
		local line = math.floor((index - 1) / #GRID_COLUMNS)
		local name = ns.SpellName(buff.ids[1]) or buff.key
		local text = L.BUFF_PARTY_LABEL:format(name, ns.ClassColored(ClassName(buff.class), buff.class))
		partyChecks[buff.key] = Check(content, GRID_COLUMNS[column], y - line * GRID_ROW, text, function()
			return PartyOn(buff.key)
		end, function(on)
			Presets.SetParty(selected, buff.key, on, MyClass())
		end)
	end
	y = y - math.ceil(#Data.PARTY / #GRID_COLUMNS) * GRID_ROW - 6
	local blessings = Theme.Text(content, 13, Theme.WHITE.label)
	blessings:SetPoint("TOPLEFT", content, "TOPLEFT", 0, y - 2)
	blessings:SetText(L.BUFF_BLESSINGS)
	for index, kind in ipairs(Data.BLESSING_ORDER) do
		blessingChecks[kind] = Check(content, BLESSING_COLUMNS[index], y, L.BUFF_BLESSING_NAMES[kind], function()
			return BlessingOn(kind)
		end, function(on)
			Presets.SetBlessing(selected, kind, on, MyClass())
		end)
	end
	tablesTop = -(y - GRID_ROW - 20)

	-- The entries and the potions. Column starts, matching NewRow: dropdown 8 + 130 + 10, icon 22 + 10,
	-- IDs 130 + 10; a potion's icon 8 + 22 + 10, IDs 270 + 10.
	local entries = NewTable(
		"entries",
		L.BUFF_ENTRIES,
		{ { L.BUFF_KIND, 8 }, { L.BUFF_IDS, 180 }, { L.BUFF_COUNTS_AS, 320 } },
		L.BUFF_ADD,
		"item",
		L.BUFF_ENTRIES_FULL
	)
	local potions = NewTable(
		"potions",
		L.BUFFS_POTIONS,
		{ { L.BUFF_IDS, 40 }, { L.BUFF_ANY_OF, 320 } },
		L.BUFF_ADD_POTION,
		"potion",
		L.BUFF_POTIONS_FULL
	)
	controls.add, controls.addPotion = entries.add, potions.add
	-- A message about the lists themselves (50 at most), under them.
	status = Theme.Text(page, 12, Theme.WHITE.dim)
	status:SetPoint("BOTTOMLEFT", page, "BOTTOMLEFT", PAD, 6)
	controls.status = status

	page:SetScript("OnShow", BuffsPage.Refresh)
	page:SetScript("OnHide", function()
		if ns.BuffShare then
			ns.BuffShare.Hide()
		end
	end)
	ns.On("BUFF_PRESETS_CHANGED", function()
		if page:IsVisible() then
			BuffsPage.Refresh()
		end
	end)
	-- Another profile's lists: a Delete asked about the one before isn't asked about these.
	ns.On("PROFILE_CHANGED", function()
		if confirming ~= 0 then
			StopConfirming()
		end
	end)
	-- A preset item's name came from the server: its row can say it.
	ns.RegisterEvent("ITEM_DATA_LOAD_RESULT", function(itemID, success)
		if success and page:IsVisible() and Presets.HasItem(itemID) then
			BuffsPage.Refresh()
		end
	end)
end

--- Opens the tab (on preset `id` when given). Not in combat.
function BuffsPage.Open(id)
	if InCombatLockdown() then
		ns.Print(L.OPTIONS_IN_COMBAT)
		return
	end
	if id and Presets.Get(id) then
		SetSelected(id)
	end
	ns.Window.Open("buffs", "lists")
end

-- For tests.
function BuffsPage.Controls()
	return controls, partyChecks, blessingChecks
end

function BuffsPage.Rows(which)
	return tables[which or "entries"].rows
end

function BuffsPage.Tables()
	return tables, scroll
end

function BuffsPage.Page()
	return page
end
