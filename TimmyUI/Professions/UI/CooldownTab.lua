local _, timmyUI = ...
local ns = timmyUI.Craft

--- The Cooldowns tab (a clock), under the Prices tab down the Professions window's right side
--- (SideTabs.lua). Its page lists the profession cooldowns of every character on the account
--- (Model/Cooldowns.lua: Mooncloth, the shared transmute cooldown, the Salt Shaker and Essence of
--- Innovation): each character in their class colour, then each of their cooldowns with its gold
--- per day ("+13g 76s/day"), when it's ready and the time left, or Ready; under the list, the gold
--- per day of them all. Pointing at a cooldown shows what its gold per day comes from. It follows
--- new readings, prices and the clock while it shows.
---@class CraftCooldownTab
local CooldownTab = ns.CooldownTab
local Cooldowns = ns.Cooldowns
local Events = ns.Events
local Format = ns.Format
local Style = ns.Style
local Database = ns.Database
local L = ns.L

local ROW_HEIGHT = 22
local TICK = 30 -- seconds between refreshes while the page shows (the times are in minutes)
local ICON = "Interface/Icons/INV_Misc_PocketWatch_02" -- the tab's: a pocket watch
local READY = "40ff40"
-- The columns' right edges, from the row's: gold per day, when it's ready, the time left.
local GOLD_RIGHT, AT_RIGHT, LEFT_RIGHT = 230, 120, 10
local GOLD_WIDTH = 140
local MUTED = "8c8c8c" -- the "/day" after an amount

local window -- ProfessionsFrame
local page, caption, scrollBox, scrollBar, emptyText
local totalLabel, totalText, totalLine
local generation = 0 -- the current refresh timer (a newer one replaces it)
local shown = {} -- what the page lists now: { { kind, ... } }

-- When `ready` (a time() value) comes, as the clock shows it: weekday and time, in the 24-hour
-- format when the game's clock uses it.
local function Clock(ready)
	local cvar = C_CVar
	local military = cvar ~= nil and cvar.GetCVar ~= nil and cvar.GetCVar("timeMgrUseMilitaryTime") == "1"
	local clock = military and date("%H:%M", ready) or (date("%I:%M %p", ready):gsub("^0", ""))
	return date("%a", ready) .. " " .. clock
end

-- The list's rows (a character, then each of their cooldowns with its gold per day), and the
-- gold per day of all of them (nil when none is known).
local function Rows(now)
	local rows, total = {}, nil
	for _, character in ipairs(Cooldowns.List(now)) do
		rows[#rows + 1] = { kind = "character", entry = character.entry }
		for _, cooldown in ipairs(character.cooldowns) do
			local gold = Cooldowns.Gold(character.entry, cooldown.def)
			rows[#rows + 1] = {
				kind = "cooldown",
				def = cooldown.def,
				left = cooldown.left,
				ready = now + cooldown.left,
				gold = gold,
			}
			if gold.perDay then
				total = (total or 0) + gold.perDay
			end
		end
	end
	return rows, total
end

-- An amount a day, "+13g 76s/day" (? when unknown).
local function GoldText(perDay)
	if not perDay then
		return Format.Unknown()
	end
	return Format.Profit(perDay, true) .. Format.Color(L.CD_PER_DAY, MUTED)
end

-- Pointing at a cooldown: the craft its gold per day counts, what it costs and sells for, and the
-- profit every so many days.
local function ShowGold(row)
	local data = row.data
	if not (data and data.kind == "cooldown") then
		return
	end
	local gold = data.gold
	local craft, evaluation = gold.craft, gold.evaluation
	GameTooltip:SetOwner(row, "ANCHOR_RIGHT")
	GameTooltip:SetText(craft and ns.Compat.SpellName(craft.spell) or data.def.name)
	if gold.unseen then
		GameTooltip:AddLine(L.CD_GOLD_UNSEEN, 0.6, 0.6, 0.6, true)
	elseif evaluation then
		GameTooltip:AddLine(ns.RecipeList.CostLine(evaluation), 1, 1, 1)
		if evaluation.profit then
			local every = craft.days == 1 and L.CD_GOLD_EVERY_DAY or L.CD_GOLD_EVERY_DAYS:format(craft.days)
			GameTooltip:AddLine(L.CD_GOLD_PROFIT:format(Format.Profit(evaluation.profit, true), every), 1, 1, 1)
		elseif not ns.Pricing.HasAuctionData() then
			GameTooltip:AddLine(L.NEEDS_AUCTIONATOR, 0.6, 0.6, 0.6, true)
		end
		if evaluation.stale then
			GameTooltip:AddLine(L.STALE_NOTE:format(Database.Get("staleDays")), 0.6, 0.6, 0.6, true)
		end
	end
	GameTooltip:Show()
end

-- The caption: the next cooldown to be ready, or that all are.
local function NextText(rows)
	local soonest
	for _, row in ipairs(rows) do
		if row.kind == "character" then
			soonest = soonest or false
		elseif row.left > 0 and (not soonest or row.left < soonest.left) then
			soonest = row
		end
	end
	if soonest == nil then
		return ""
	elseif soonest == false then
		return L.CD_PAGE_ALL_READY
	end
	return L.CD_PAGE_NEXT:format(soonest.def.name, soonest.character, Format.TimeLeft(soonest.left))
end

local function Build(row)
	row.Icon = row:CreateTexture(nil, "ARTWORK")
	row.Icon:SetSize(18, 18)
	row.Icon:SetPoint("LEFT", 26, 0)
	row.Left = row:CreateFontString(nil, "OVERLAY")
	row.Left:SetFontObject(Style.RowFont())
	row.Left:SetPoint("RIGHT", -LEFT_RIGHT, 0)
	row.Left:SetJustifyH("RIGHT")
	row.At = row:CreateFontString(nil, "OVERLAY")
	row.At:SetFontObject(Style.SmallFont())
	row.At:SetPoint("RIGHT", -AT_RIGHT, 0)
	row.At:SetJustifyH("RIGHT")
	row.At:SetTextColor(GRAY_FONT_COLOR:GetRGB())
	row.Gold = row:CreateFontString(nil, "OVERLAY")
	row.Gold:SetFontObject(Style.RowFont())
	row.Gold:SetPoint("RIGHT", -GOLD_RIGHT, 0)
	row.Gold:SetWidth(GOLD_WIDTH)
	row.Gold:SetJustifyH("RIGHT")
	row.Gold:SetWordWrap(false)
	row.Name = row:CreateFontString(nil, "OVERLAY")
	row.Name:SetFontObject(Style.RowFont())
	row.Name:SetPoint("RIGHT", row.Gold, "LEFT", -10, 0)
	row.Name:SetJustifyH("LEFT")
	row.Name:SetWordWrap(false)
	row:EnableMouse(true)
	row:SetScript("OnEnter", ShowGold)
	row:SetScript("OnLeave", GameTooltip_Hide)
	row.built = true
end

local function InitRow(row, data)
	if not row.built then
		Build(row)
	end
	row.kind, row.data = data.kind, data
	row.Name:ClearAllPoints()
	row.Name:SetPoint("RIGHT", row.Gold, "LEFT", -10, 0)
	if data.kind == "character" then
		row.Icon:Hide()
		row.Name:SetPoint("LEFT", 10, 0)
		row.Name:SetFontObject(Style.HeaderFont())
		row.Name:SetText(Format.ClassColored(data.entry.name, data.entry.class))
		row.Gold:SetText("")
		row.Left:SetText("")
		row.At:SetText("")
		return
	end
	row.Gold:SetText(GoldText(data.gold.perDay))
	row.Icon:Show()
	row.Icon:SetTexture(ns.Prices.ItemIcon(data.def.icon))
	row.Name:SetPoint("LEFT", row.Icon, "RIGHT", 6, 0)
	row.Name:SetFontObject(Style.RowFont())
	row.Name:SetText(data.def.name)
	if data.left > 0 then
		row.Left:SetText(Format.TimeLeft(data.left))
		row.At:SetText(Clock(data.ready))
	else
		row.Left:SetText(Format.Color(L.CD_READY_NOW, READY))
		row.At:SetText("")
	end
end

--- Lists the cooldowns again, keeping the scroll where it is.
function CooldownTab.Refresh()
	if not (page and page:IsShown()) then
		return
	end
	local now = time()
	local rows, total = Rows(now)
	-- Each cooldown row knows its character's name, for the caption.
	local character
	for _, row in ipairs(rows) do
		if row.kind == "character" then
			character = row.entry.name
		else
			row.character = character
		end
	end
	shown = rows
	caption:SetText(NextText(rows))
	local retain = ScrollBoxConstants and ScrollBoxConstants.RetainScrollPosition or nil
	scrollBox:SetDataProvider(CreateDataProvider(rows), retain)
	emptyText:SetText(L.CD_NONE)
	emptyText:SetShown(#rows == 0)
	totalText:SetText(GoldText(total))
	for _, region in ipairs({ totalLabel, totalText, totalLine }) do
		region:SetShown(#rows > 0)
	end
end

-- While the page shows: again every TICK seconds, as the times count down. A hidden page's timer
-- stops at its next tick.
local function Tick()
	generation = generation + 1
	local mine = generation
	C_Timer.After(TICK, function()
		if mine == generation and page:IsShown() then
			CooldownTab.Refresh()
			Tick()
		end
	end)
end

local function CreatePage()
	-- Over the recipes or the overview, below the window's title, as the Prices page.
	page = CreateFrame("Frame", "TimmyUICraftCooldowns", window)
	page:SetPoint("TOPLEFT", window, "TOPLEFT", 4, -40)
	page:SetPoint("BOTTOMRIGHT", window, "BOTTOMRIGHT", -4, 4)
	page:SetFrameLevel(window.CraftingPage:GetFrameLevel() + 50)
	page:EnableMouse(true)
	local background = page:CreateTexture(nil, "BACKGROUND")
	background:SetAllPoints()
	background:SetColorTexture(0.05, 0.05, 0.05, 1)
	local inset = CreateFrame("Frame", nil, page, "InsetFrameTemplate")
	inset:SetPoint("TOPLEFT", 4, -4)
	inset:SetPoint("BOTTOMRIGHT", -4, 4)

	local title = page:CreateFontString(nil, "OVERLAY")
	title:SetFontObject(Style.TitleFont())
	title:SetPoint("TOPLEFT", 20, -24) -- under the portrait's ring
	title:SetText(L.CD_PAGE_TITLE)

	caption = page:CreateFontString(nil, "OVERLAY")
	caption:SetFontObject(Style.SmallFont())
	caption:SetPoint("LEFT", title, "RIGHT", 16, 0)
	caption:SetPoint("RIGHT", page, "RIGHT", -20, 0)
	caption:SetJustifyH("RIGHT")
	caption:SetTextColor(NORMAL_FONT_COLOR:GetRGB())

	scrollBox = CreateFrame("Frame", nil, page, "WowScrollBoxList")
	scrollBox:SetPoint("TOPLEFT", 10, -52)
	scrollBox:SetPoint("BOTTOMRIGHT", -26, 40) -- the total under it
	scrollBar = CreateFrame("EventFrame", nil, page, "MinimalScrollBar")
	scrollBar:SetPoint("TOPLEFT", scrollBox, "TOPRIGHT", 6, 0)
	scrollBar:SetPoint("BOTTOMLEFT", scrollBox, "BOTTOMRIGHT", 6, 0)
	local view = CreateScrollBoxListLinearView()
	view:SetElementExtentCalculator(function()
		return ROW_HEIGHT
	end)
	view:SetElementInitializer("Frame", InitRow)
	ScrollUtil.InitScrollBoxListWithScrollBar(scrollBox, scrollBar, view)

	-- The gold per day of them all, under the list.
	totalLine = page:CreateTexture(nil, "ARTWORK")
	totalLine:SetColorTexture(1, 1, 1, 0.1)
	totalLine:SetHeight(1)
	totalLine:SetPoint("TOPLEFT", scrollBox, "BOTTOMLEFT", 0, -4)
	totalLine:SetPoint("TOPRIGHT", scrollBox, "BOTTOMRIGHT", 0, -4)
	totalLabel = page:CreateFontString(nil, "OVERLAY")
	totalLabel:SetFontObject(Style.HeaderFont())
	totalLabel:SetPoint("TOPLEFT", scrollBox, "BOTTOMLEFT", 10, -12)
	totalLabel:SetText(L.CD_GOLD_TOTAL)
	totalText = page:CreateFontString(nil, "OVERLAY")
	totalText:SetFontObject(Style.RowFont())
	totalText:SetPoint("TOPRIGHT", scrollBox, "BOTTOMRIGHT", -GOLD_RIGHT, -12)
	totalText:SetJustifyH("RIGHT")

	emptyText = page:CreateFontString(nil, "OVERLAY")
	emptyText:SetFontObject(Style.RowFont())
	emptyText:SetPoint("TOP", scrollBox, "TOP", 0, -30)
	emptyText:SetWidth(420)
	emptyText:SetTextColor(GRAY_FONT_COLOR:GetRGB())
	emptyText:Hide()
end

--- For tests: the tab, the page, its caption and empty text, the rows listed and the total.
function CooldownTab.Frames()
	return {
		tab = ns.SideTabs.Tab("cooldowns"),
		page = page,
		caption = caption,
		empty = emptyText,
		box = scrollBox,
		total = totalText,
	}
end

function CooldownTab.Listed()
	return shown
end

function CooldownTab.Init()
	ns.SideTabs.Add({
		key = "cooldowns",
		icon = ICON,
		tooltip = L.TAB_COOLDOWNS,
		setting = "cooldownsTab",
		create = function(frame)
			window = frame
			CreatePage()
			Events.On("CF_COOLDOWNS_CHANGED", CooldownTab.Refresh)
			Events.On("CF_PRICES_CHANGED", CooldownTab.Refresh)
			return page
		end,
		onOpen = function()
			CooldownTab.Refresh()
			Tick() -- a timer left from before stops: Tick starts a new generation
		end,
	})
end
