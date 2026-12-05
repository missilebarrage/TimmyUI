-- Loot history: the loot roll panel's dice button (above its rows) opens this
-- popover. On top, the gold each player earned from this instance's loot rolls, most to least:
-- what the items they won are worth (the better of Auctionator's price and the vendor's, only
-- the vendor's for items that can't be traded), everyone who rolled listed. Its reset button starts that count
-- again: the drops in the history then stop counting (remembered for each character, so a
-- /reload keeps it), the list of rolls stays. Under it, the rolls themselves,
-- from the game's own loot history (what its Loot History window shows): each boss or pack
-- under its name, the newest first, its items as the panel's rows (the item, who won it, how
-- many picked each choice; click one for who rolled what).
--
-- It looks like EllesmereUI's and Sesh's windows: a warm near-black panel with a hairline
-- border, a darker header strip with the title in the accent colour (EllesmereUI's live accent
-- while it is loaded) and a thin white X. It opens next to the button, towards the side of the
-- screen with the most room. The list scrolls with the mouse wheel when it is long, follows new
-- rolls while open, and closes with the X, the button or Escape.
local _, ns = ...
local L = ns.L
local LootRolls = ns.LootRolls
local Popover = ns.Popover -- Core/Popover.lua: the look (nil in a session started before it existed)

local LootHistory = {}
ns.LootHistory = LootHistory

local MAX_LIST = 360 -- the list's most height before it scrolls
local SECTION_GAP = 12
local ENCOUNTER_GAP = 6
local RANK_LINE = 20 -- a player's line in the ranking
local WHEEL = 3 -- lines a mouse wheel notch scrolls
local BIND_ON_PICKUP, BIND_QUEST = 1, 4

local RESET_ATLAS = "uitools-icon-refresh" -- the game's circling arrow, of the close X's set
local RESET_TEXTURE = "Interface\\Buttons\\UI-RefreshButton" -- the game's, without the atlas

local popover -- Popover.New: frame, header, title, subtitle, close, scroll, list...
local frame, list, empty, reset, nothing
local fonts -- title, small, body
local owner -- the button it opened from
local items = {} -- loot rows shown, by drop: key -> item (rows and open states are kept)
local pool = {} -- rows of drops no longer in the history
local encounterHeaders, ranks = {}, {}
local requested = {} -- items whose data was asked for (once each: one that can't load isn't asked again)
local waiting = {} -- of those, the ones still loading

local function Secret(value)
	return issecretvalue ~= nil and issecretvalue(value)
end

-- `value` if it is readable and of type `kind`.
local function Plain(value, kind)
	if Secret(value) or type(value) ~= kind then
		return nil
	end
	return value
end

------------------------------------------------------------------------------
-- The game's loot history

-- The encounters with loot, the newest first: { { id, name, start } }.
local function Encounters()
	local ok, infos = pcall(C_LootHistory.GetAllEncounterInfos)
	local out = {}
	for _, info in ipairs(ok and type(infos) == "table" and infos or {}) do
		local id = type(info) == "table" and Plain(info.encounterID, "number")
		if id then
			out[#out + 1] = {
				id = id,
				name = Plain(info.encounterName, "string") or "",
				start = Plain(info.startTime, "number") or 0,
				order = #out,
			}
		end
	end
	table.sort(out, function(a, b)
		if a.start ~= b.start then
			return a.start > b.start
		end
		return a.order > b.order
	end)
	return out
end

-- An encounter's drops, as the game sorts them: their loot list keys.
local function Drops(encounterID)
	local ok, drops = pcall(C_LootHistory.GetSortedDropsForEncounter, encounterID)
	local out = {}
	for _, drop in ipairs(ok and type(drops) == "table" and drops or {}) do
		local key = type(drop) == "table" and Plain(drop.lootListKey, "number")
		if key then
			out[#out + 1] = key
		end
	end
	return out
end

-- What an item is worth, in copper: the better of its auction price (when it can be traded) and
-- what a vendor pays, as the roll popup shows it. Nil while the client loads the item's data.
local function Value(link)
	local ok, sell, bind = pcall(function()
		local info = { C_Item.GetItemInfo(link) }
		return info[11], info[14]
	end)
	sell, bind = ok and Plain(sell, "number"), ok and Plain(bind, "number")
	if not sell then
		local id = tonumber(link:match("item:(%d+)"))
		if id and not requested[id] and C_Item.RequestLoadItemDataByID then
			requested[id], waiting[id] = true, true
			pcall(C_Item.RequestLoadItemDataByID, id)
		end
		return nil
	end
	if bind ~= BIND_ON_PICKUP and bind ~= BIND_QUEST then
		local auction = ns.RollPrice and ns.RollPrice.Price(link)
		if auction and auction > sell then
			return auction
		end
	end
	return sell
end

-- The logged-in character's last reset: the drops it left out ({ [key] = item link }).
local function ResetDrops()
	local guid = Plain(UnitGUID("player"), "string")
	local all = ns.db.lootGoldReset
	local drops = guid and type(all) == "table" and all[guid]
	return type(drops) == "table" and drops or {}
end

-- A name without its realm ("Tim-Realm": "Tim").
local function Short(name)
	return (name:gsub("%-.*$", ""))
end

-- Everyone who rolled since the last reset, with what the items they won are worth: { { name,
-- class, value, won = { { link, value } } } }, the most first.
local function Ranking(entries)
	local people, ranked = {}, {}
	local function Person(name, class)
		local person = people[name]
		if not person then
			person = { name = name, class = class, value = 0, won = {} }
			people[name] = person
			ranked[#ranked + 1] = person
		end
		person.class = person.class or class
		return person
	end
	local before = ResetDrops()
	for _, entry in ipairs(entries) do
		local drop = entry.drop
		if before[entry.key] ~= drop.link then
			for _, roll in ipairs(drop.rolls) do
				Person(roll.name, roll.class)
			end
			local winner = drop.ended and drop.winner
			if winner then
				local person = Person(winner.name, winner.class)
				local value = Value(drop.link)
				person.value = person.value + (value or 0)
				person.won[#person.won + 1] = { link = drop.link, value = value }
			end
		end
	end
	table.sort(ranked, function(a, b)
		if a.value ~= b.value then
			return a.value > b.value
		end
		if #a.won ~= #b.won then
			return #a.won > #b.won
		end
		return a.name < b.name
	end)
	return ranked
end

local function Money(copper)
	if GetMoneyString then
		return GetMoneyString(copper, true)
	end
	return copper .. "c"
end

------------------------------------------------------------------------------
-- The list

local function EncounterHeader(index)
	local text = encounterHeaders[index]
	if not text then
		text = Popover.Text(list, fonts.small)
		text:SetTextColor(1, 1, 1, Popover.DIM)
		encounterHeaders[index] = text
	end
	return text
end

-- What a player won, under the mouse: each item and its worth.
local function ShowWinnings(row)
	local person = row.person
	if not person then
		return
	end
	GameTooltip:SetOwner(row, ns.db.lootX < 0 and "ANCHOR_RIGHT" or "ANCHOR_LEFT")
	GameTooltip:SetText(ns.ClassColored(Short(person.name), person.class))
	if #person.won == 0 then
		GameTooltip:AddLine(L.LOOT_HISTORY_WON_NOTHING, 1, 1, 1)
	end
	for _, won in ipairs(person.won) do
		GameTooltip:AddDoubleLine(won.link, won.value and Money(won.value) or "?", 1, 1, 1, 1, 1, 1)
	end
	GameTooltip:AddLine(L.LOOT_HISTORY_VALUE_HINT, 0.6, 0.6, 0.6, true)
	GameTooltip:Show()
end

local function Rank(index)
	local row = ranks[index]
	if row then
		return row
	end
	row = CreateFrame("Frame", nil, list)
	row:EnableMouse(true)
	row.stripe = Popover.Fill(row, index % 2 == 1 and Popover.COLORS.rowOdd or Popover.COLORS.rowEven)
	local glow = row:CreateTexture(nil, "HIGHLIGHT")
	glow:SetAllPoints()
	glow:SetColorTexture(1, 1, 1, 0.06)
	row.rank = Popover.Text(row, fonts.body, "RIGHT")
	row.rank:SetWidth(18)
	row.rank:SetPoint("LEFT", row, "LEFT", 0, 0)
	row.rank:SetTextColor(1, 1, 1, Popover.MUTED)
	row.value = Popover.Text(row, fonts.body, "RIGHT")
	row.value:SetPoint("RIGHT", row, "RIGHT", -6, 0)
	row.count = Popover.Text(row, fonts.small, "RIGHT")
	row.count:SetPoint("RIGHT", row.value, "LEFT", -10, 0)
	row.count:SetTextColor(1, 1, 1, Popover.DIM)
	row.name = Popover.Text(row, fonts.body)
	row.name:SetPoint("LEFT", row.rank, "RIGHT", 8, 0)
	row.name:SetPoint("RIGHT", row.count, "LEFT", -8, 0)
	row:SetScript("OnEnter", ShowWinnings)
	row:SetScript("OnLeave", GameTooltip_Hide)
	ranks[index] = row
	return row
end

-- Reads the history and lays the list out; the open rows stay open, the scroll where it was.
local function Build()
	local line, width = LootRolls.LineHeight(), LootRolls.Width()
	local groups, all = {}, {}
	for _, encounter in ipairs(Encounters()) do
		local entries = {}
		for _, key in ipairs(Drops(encounter.id)) do
			local drop = LootRolls.ReadDrop(encounter.id, key)
			if drop then
				entries[#entries + 1] = { key = encounter.id .. ":" .. key, drop = drop }
				all[#all + 1] = entries[#entries]
			end
		end
		if #entries > 0 then
			groups[#groups + 1] = { name = encounter.name, entries = entries }
		end
	end

	local y, section, seen = 0, 0, {}
	-- Gold earned: everyone who rolled since the last reset, the most first.
	local people = Ranking(all)
	if #all > 0 then
		section = section + 1
		y = popover:Section(section, L.LOOT_HISTORY_GOLD, y)
		reset:ClearAllPoints()
		reset:SetPoint("LEFT", popover.sections[section], "RIGHT", 4, 0)
		reset:Show()
		nothing:ClearAllPoints()
		nothing:SetPoint("TOPLEFT", list, "TOPLEFT", 0, -y)
		nothing:SetShown(#people == 0)
		if #people == 0 then
			y = y + RANK_LINE
		end
		for index, person in ipairs(people) do
			local row = Rank(index)
			row.person = person
			row:ClearAllPoints()
			row:SetPoint("TOPLEFT", list, "TOPLEFT", 0, -y)
			row:SetSize(width, RANK_LINE)
			row.rank:SetText(index)
			row.name:SetText(ns.ClassColored(Short(person.name), person.class))
			row.count:SetText(#person.won == 1 and L.LOOT_HISTORY_ONE or L.LOOT_HISTORY_COUNT:format(#person.won))
			row.value:SetText(Money(person.value))
			row:Show()
			y = y + RANK_LINE
		end
		y = y + SECTION_GAP
	else
		reset:Hide()
		nothing:Hide()
	end
	for index = #people + 1, #ranks do
		ranks[index].person = nil
		ranks[index]:Hide()
	end

	-- The rolls, each boss or pack under its name.
	local shown = 0
	if #groups > 0 then
		section = section + 1
		y = popover:Section(section, L.LOOT_HISTORY_LOOT, y)
	end
	for index, group in ipairs(groups) do
		if index > 1 then
			y = y + ENCOUNTER_GAP
		end
		local text = EncounterHeader(index)
		text:ClearAllPoints()
		text:SetPoint("TOPLEFT", list, "TOPLEFT", 0, -y)
		text:SetWidth(width)
		text:SetText(group.name)
		text:Show()
		y = y + line
		for _, entry in ipairs(group.entries) do
			local item = items[entry.key]
			if not item then
				item = {
					key = entry.key,
					block = table.remove(pool) or LootRolls.NewRow(list, LootHistory.Refresh),
				}
				item.block.item = item
				items[entry.key] = item
			end
			local drop = entry.drop
			item.link, item.icon, item.rolls, item.waiting = drop.link, drop.icon, drop.rolls, drop.waiting
			item.allPassed, item.winner, item.ended = drop.allPassed, drop.winner, drop.ended
			LootRolls.FillRow(item)
			local block = item.block
			block:ClearAllPoints()
			block:SetPoint("TOPLEFT", list, "TOPLEFT", 0, -y)
			block:Show()
			y = y + block:GetHeight() + LootRolls.ItemGap
			seen[entry.key] = true
			shown = shown + 1
		end
	end
	for key, item in pairs(items) do
		if not seen[key] then
			item.block:Hide()
			item.block.item = nil
			pool[#pool + 1] = item.block
			items[key] = nil
		end
	end
	for index = #groups + 1, #encounterHeaders do
		encounterHeaders[index]:Hide()
	end
	popover:HideSections(section + 1)

	empty:SetShown(shown == 0)
	local count = shown == 1 and L.LOOT_HISTORY_ONE or L.LOOT_HISTORY_COUNT:format(shown)
	local instance = IsInInstance and IsInInstance() and GetInstanceInfo and Plain(GetInstanceInfo(), "string")
	popover.subtitle:SetText(shown == 0 and "" or (instance and (instance .. "  ·  " .. count) or count))
	popover:Size(width, math.max(line, y), MAX_LIST)
end

------------------------------------------------------------------------------
-- The window

-- The reset button: a dim circling arrow, bright under the mouse, with what it does.
local function ResetGlyph(button)
	local icon = button:CreateTexture(nil, "ARTWORK")
	icon:SetSize(14, 14)
	icon:SetPoint("CENTER")
	if Popover.HasAtlas(RESET_ATLAS) then
		icon:SetAtlas(RESET_ATLAS)
	else
		icon:SetTexture(RESET_TEXTURE)
	end
	icon:SetAlpha(Popover.GLYPH_ALPHA)
	button.icon = icon
	button:SetScript("OnEnter", function(self)
		icon:SetAlpha(Popover.GLYPH_HOVER_ALPHA)
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		GameTooltip:SetText(L.LOOT_HISTORY_RESET)
		GameTooltip:AddLine(L.LOOT_HISTORY_RESET_HINT, 1, 1, 1, true)
		GameTooltip:Show()
	end)
	button:SetScript("OnLeave", function()
		icon:SetAlpha(Popover.GLYPH_ALPHA)
		GameTooltip_Hide()
	end)
end

local function Create()
	fonts = Popover.NewFonts("TimmyUILootHistory")
	popover = Popover.New({
		name = "TimmyUILootHistory",
		title = L.LOOT_HISTORY,
		fonts = fonts,
		wheelStep = function()
			return WHEEL * LootRolls.LineHeight()
		end,
	})
	frame, list = popover.frame, popover.list
	empty = Popover.Text(list, fonts.body)
	empty:SetTextColor(1, 1, 1, Popover.DIM)
	empty:SetPoint("TOPLEFT", 0, 0)
	empty:SetText(L.LOOT_HISTORY_EMPTY)
	nothing = Popover.Text(list, fonts.body)
	nothing:SetTextColor(1, 1, 1, Popover.DIM)
	nothing:SetText(L.LOOT_HISTORY_GOLD_EMPTY)
	nothing:Hide()
	reset = CreateFrame("Button", nil, list)
	reset:SetSize(16, 16)
	ResetGlyph(reset)
	reset:SetScript("OnClick", function()
		LootHistory.ResetGold()
	end)
	reset:Hide()
end

--- Opens the popover from `button` (or closes it when it is open).
---@param button table
function LootHistory.Toggle(button)
	if not Popover then
		return
	end
	if not frame then
		Create()
	end
	if frame:IsShown() then
		frame:Hide()
		return
	end
	owner = button
	popover.offset = 0
	Build()
	Popover.Place(frame, owner, LootRolls.Frame(), Popover.GAP)
	frame:Show()
end

--- Starts Gold earned again for the logged-in character: the drops in the loot history now stop
--- counting; the rolls list stays.
function LootHistory.ResetGold()
	local guid = Plain(UnitGUID("player"), "string")
	if not guid then
		return
	end
	local drops = {}
	for _, encounter in ipairs(Encounters()) do
		for _, key in ipairs(Drops(encounter.id)) do
			local drop = LootRolls.ReadDrop(encounter.id, key)
			if drop then
				drops[encounter.id .. ":" .. key] = drop.link
			end
		end
	end
	ns.db.lootGoldReset[guid] = drops
	LootHistory.Refresh()
end

--- Reads the history again while the popover is open.
function LootHistory.Refresh()
	if frame and frame:IsShown() then
		Build()
	end
end

local function Lines(block)
	local out = {}
	for _, line in ipairs(block.lines) do
		if line.left:IsShown() then
			out[#out + 1] = { line.left:GetText(), line.right:GetText() }
		end
	end
	return out
end

--- For tests: { shown, title, subtitle, empty, sections, headers (encounters), ranking = { {
--- rank, name, count, value, frame } }, rows = { { name, winner, result, lines, frame, y } },
--- offset, range, frame, header, scroll, close }.
function LootHistory.Shown()
	local out = { shown = frame ~= nil and frame:IsShown(), sections = {}, headers = {}, ranking = {}, rows = {} }
	if not frame then
		return out
	end
	out.frame, out.header, out.scroll, out.close = frame, popover.header, popover.scroll, popover.close
	out.reset = reset
	out.nothing = nothing:IsShown() and nothing:GetText() or nil
	out.title, out.subtitle = popover.title:GetText(), popover.subtitle:GetText()
	out.empty = empty:IsShown() and empty:GetText() or nil
	out.offset, out.range = popover.offset, popover.range
	for _, section in ipairs(popover.sections) do
		if section:IsShown() then
			out.sections[#out.sections + 1] = section:GetText()
		end
	end
	for _, text in ipairs(encounterHeaders) do
		if text:IsShown() then
			out.headers[#out.headers + 1] = text:GetText()
		end
	end
	for _, row in ipairs(ranks) do
		if row:IsShown() then
			out.ranking[#out.ranking + 1] = {
				rank = row.rank:GetText(),
				name = row.name:GetText(),
				count = row.count:GetText(),
				value = row.value:GetText(),
				frame = row,
			}
		end
	end
	local shown = {}
	for _, item in pairs(items) do
		shown[#shown + 1] = item
	end
	table.sort(shown, function(a, b)
		return select(5, a.block:GetPoint(1)) > select(5, b.block:GetPoint(1))
	end)
	for _, item in ipairs(shown) do
		local block = item.block
		out.rows[#out.rows + 1] = {
			name = block.name:GetText(),
			winner = block.winner:IsShown() and block.winner:GetText() or nil,
			result = block.result:GetText(),
			lines = Lines(block),
			frame = block,
			y = select(5, block:GetPoint(1)),
		}
	end
	return out
end

function LootHistory.Init()
	if not (C_LootHistory and C_LootHistory.GetAllEncounterInfos and C_LootHistory.GetSortedDropsForEncounter) then
		return
	end
	ns.RegisterEvent("LOOT_HISTORY_UPDATE_DROP", LootHistory.Refresh)
	ns.RegisterEvent("LOOT_HISTORY_UPDATE_ENCOUNTER", LootHistory.Refresh)
	ns.RegisterEvent("LOOT_HISTORY_CLEAR_HISTORY", LootHistory.Refresh)
	-- An item's data arrived: its vendor price (and its auction price by full name) is known.
	ns.RegisterEvent("ITEM_DATA_LOAD_RESULT", function(item)
		item = Plain(item, "number")
		if item and waiting[item] then
			waiting[item] = nil
			LootHistory.Refresh()
		end
	end)
	ns.On("SETTING_CHANGED", function(key)
		if key == "lootRolls" and not ns.db.lootRolls and frame then
			frame:Hide()
		elseif key == "font" then
			if Popover then
				Popover.ApplyFonts(fonts)
			end
			LootHistory.Refresh()
		elseif key == "lootTextSize" or key == "lootWidth" or key == "lootDetails" then
			LootHistory.Refresh()
		end
	end)
end
