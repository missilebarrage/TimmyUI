local _, timmyUI = ...
local ns = timmyUI.Craft

--- The Prices tab's item page, opened by a click on an item's row and laid over the list: the
--- item (Shift-click it to link it, point at it for its tooltip), its star, and the last price
--- Auctionator saw and when. Then its price history (Model/PriceHistory.lua) as a line graph of
--- the last 30 days: a point on each day that had a price, a line joining them, today at the right
--- (point at a day for its date and price), with its lowest and highest marked; their lowest,
--- average and highest; and the days, newest first. Back returns to the list as it was.
---@class CraftPriceDetail
local Detail = ns.PriceDetail
local Prices = ns.Prices
local Pricing = ns.Pricing
local History = ns.PriceHistory
local Format = ns.Format
local Style = ns.Style
local L = ns.L

local PAD = 10
local CHART_TOP = 118 -- from the page's top: under the item and the chart's title
local CHART_WIDTH, CHART_HEIGHT = 540, 130
local LABEL_WIDTH = 80 -- the prices left of the chart
local DAY_HEIGHT = 18
local PRICE_COLOR = { 0.95, 0.74, 0.22, 1 } -- the line and its points
local PRICE_HOVER = { 1, 0.9, 0.55, 1 }
local THICKNESS = 2 -- the line's
local DOT, DOT_HOVER = 6, 10 -- a point's size, and while pointed at
local DISC = "Interface\\CharacterFrame\\TempPortraitAlphaMask" -- a white disc
local MARK_COLOR = { 1, 1, 1, 0.12 } -- the lowest and highest
local GUIDE_COLOR = { 1, 1, 1, 0.2 } -- down through the day pointed at

local frame, onBack, backButton
local itemButton, icon, name, price, hint, star
local chart, empty, highLine, lowLine, highLabel, lowLabel, guide
local slots = {} -- a column for each day: its point while it had a price
local segments = {} -- the line: a piece from each point to the next
local stats, dayBox
local shown -- the item shown; nil while the list shows
local days = {} -- its history: { day, price }, oldest first

local function Color(texture, color)
	texture:SetColorTexture(color[1], color[2], color[3], color[4])
end

local function Tint(texture, color)
	texture:SetVertexColor(color[1], color[2], color[3], color[4])
end

-- "Mon, Dec 1" for day `day`.
local function DateText(day)
	local when = date("*t", History.DayTime(day))
	return L.PRICES_DATE:format(L.PRICES_WEEKDAYS[when.wday], L.PRICES_MONTHS[when.month], when.day)
end

-- How high a price stands on the chart: the lowest a little above the floor, the highest a little
-- under the top; all the same, four fifths up.
local function Height(value, low, high)
	local floor, top
	if high > low then
		local pad = (high - low) * 0.2
		floor, top = math.max(0, low - pad), high + pad * 0.25
	else
		floor, top = 0, high * 1.25
	end
	if top <= floor then
		return CHART_HEIGHT
	end
	return math.max(2, (value - floor) / (top - floor) * CHART_HEIGHT)
end

------------------------------------------------------------------------------
-- The chart

local function SlotEnter(slot)
	if slot.price then
		slot.dot:SetSize(DOT_HOVER, DOT_HOVER)
		Tint(slot.dot, PRICE_HOVER)
	end
	guide:ClearAllPoints()
	guide:SetPoint("TOP", slot, "TOP", 0, 0)
	guide:SetPoint("BOTTOM", slot, "BOTTOM", 0, 0)
	guide:Show()
	GameTooltip:SetOwner(slot, "ANCHOR_TOP")
	GameTooltip:SetText(DateText(slot.day))
	GameTooltip:AddLine(Prices.AgeText(History.Today() - slot.day), GRAY_FONT_COLOR:GetRGB())
	if slot.price then
		GameTooltip:AddLine(Format.Money(slot.price), HIGHLIGHT_FONT_COLOR:GetRGB())
	else
		GameTooltip:AddLine(L.PRICES_NO_PRICE, GRAY_FONT_COLOR:GetRGB())
	end
	GameTooltip:Show()
end

local function SlotLeave(slot)
	slot.dot:SetSize(DOT, DOT)
	Tint(slot.dot, PRICE_COLOR)
	guide:Hide()
	GameTooltip:Hide()
end

-- Piece `index` of the line, made the first time it is needed.
local function Segment(index)
	local segment = segments[index]
	if not segment then
		segment = chart:CreateLine(nil, "ARTWORK")
		segment:SetThickness(THICKNESS)
		Color(segment, PRICE_COLOR)
		segments[index] = segment
	end
	return segment
end

-- A column for each of the last 30 days, oldest at the left: a point at its price while that day
-- had one, and a line from each point to the next (over the days between without a price).
local function DrawChart(summary)
	local today = History.Today()
	local byDay = {}
	for _, entry in ipairs(days) do
		byDay[entry.day] = entry.price
	end
	local width = CHART_WIDTH / History.DAYS
	local pieces, lastX, lastY = 0, nil, nil
	for index, slot in ipairs(slots) do
		slot.day = today - (History.DAYS - index)
		slot.price = byDay[slot.day]
		if slot.price then
			local x, y = (index - 0.5) * width, Height(slot.price, summary.low, summary.high)
			slot.dot:ClearAllPoints()
			slot.dot:SetPoint("CENTER", chart, "BOTTOMLEFT", x, y)
			slot.dot:Show()
			if lastX then
				pieces = pieces + 1
				local segment = Segment(pieces)
				segment:SetStartPoint("BOTTOMLEFT", chart, lastX, lastY)
				segment:SetEndPoint("BOTTOMLEFT", chart, x, y)
				segment:Show()
			end
			lastX, lastY = x, y
		else
			slot.dot:Hide()
		end
	end
	for index = pieces + 1, #segments do
		segments[index]:Hide()
	end
	empty:SetShown(summary.days == 0)
	local marks = summary.days > 0
	local highY = marks and Height(summary.high, summary.low, summary.high) or 0
	local lowY = marks and Height(summary.low, summary.low, summary.high) or 0
	for _, mark in ipairs({ { highLine, highLabel, highY, summary.high }, { lowLine, lowLabel, lowY, summary.low } }) do
		local line, label, y, value = mark[1], mark[2], mark[3], mark[4]
		local show = marks and (line == highLine or summary.low < summary.high)
		line:SetShown(show)
		label:SetShown(show)
		if show then
			line:ClearAllPoints()
			line:SetPoint("BOTTOMLEFT", chart, "BOTTOMLEFT", 0, y)
			line:SetPoint("BOTTOMRIGHT", chart, "BOTTOMRIGHT", 0, y)
			label:ClearAllPoints()
			label:SetPoint("RIGHT", chart, "BOTTOMLEFT", -6, y)
			label:SetText(Format.Money(value))
		end
	end
end

------------------------------------------------------------------------------
-- The days

local function InitDay(row, data)
	if not row.built then
		row.built = true
		local highlight = row:CreateTexture(nil, "HIGHLIGHT")
		highlight:SetAllPoints()
		Style.SetAtlas(highlight, Style.ATLAS.hover)
		highlight:SetAlpha(0.5)
		row.Date = row:CreateFontString(nil, "OVERLAY")
		row.Date:SetFontObject(Style.RowFont())
		row.Date:SetPoint("LEFT", 8, 0)
		row.Ago = row:CreateFontString(nil, "OVERLAY")
		row.Ago:SetFontObject(Style.SmallFont())
		row.Ago:SetPoint("LEFT", row.Date, "RIGHT", 8, 0)
		row.Ago:SetTextColor(GRAY_FONT_COLOR:GetRGB())
		row.Price = row:CreateFontString(nil, "OVERLAY")
		row.Price:SetFontObject(Style.RowFont())
		row.Price:SetPoint("RIGHT", -10, 0)
		row.Price:SetJustifyH("RIGHT")
	end
	row.Date:SetText(DateText(data.day))
	row.Ago:SetText(Prices.AgeText(History.Today() - data.day))
	row.Price:SetText(Format.Money(data.price))
end

------------------------------------------------------------------------------
-- The page

--- Fills the page for the item shown: after a scan, a new favorite, a new day. `keepScroll` keeps
--- the days where they are.
function Detail.Refresh(keepScroll)
	if not shown then
		return
	end
	local itemID = shown
	local text, link = Prices.ItemText(itemID)
	itemButton.link = link
	icon:SetTexture(Prices.ItemIcon(itemID))
	name:SetText(text)
	local favorite = Prices.IsFavorite(itemID)
	Style.SetAtlas(star.Icon, favorite and Prices.STAR or Prices.STAR_OFF)
	star.Icon:SetAlpha(favorite and 1 or 0.4)
	local last, age = Pricing.AuctionPrice(itemID)
	if last then
		price:SetText(L.PRICES_DETAIL_PRICE:format(Format.Money(last), Prices.AgeText(age)))
	else
		price:SetText(L.PRICES_NO_PRICE)
	end
	days = History.Days(itemID)
	local summary = History.Summary(itemID) or { days = 0, low = 0, high = 0, average = 0 }
	if not favorite then
		hint:SetText(L.PRICES_DETAIL_NOT_FAVORITE)
	elseif summary.days == 0 then
		hint:SetText(L.PRICES_DETAIL_NO_HISTORY)
	else
		hint:SetText("")
	end
	DrawChart(summary)
	if summary.days > 0 then
		local count = summary.days == 1 and L.PRICES_HISTORY_DAY or L.PRICES_HISTORY_DAYS:format(summary.days)
		stats:SetText(
			L.PRICES_DETAIL_STATS:format(
				Format.Money(summary.low),
				Format.Money(summary.average),
				Format.Money(summary.high),
				count
			)
		)
	else
		stats:SetText("")
	end
	local newestFirst = {}
	for index = #days, 1, -1 do
		newestFirst[#newestFirst + 1] = days[index]
	end
	local retain = keepScroll and ScrollBoxConstants and ScrollBoxConstants.RetainScrollPosition or nil
	dayBox:SetDataProvider(CreateDataProvider(newestFirst), retain)
end

--- Shows item `itemID`'s page.
---@param itemID integer
function Detail.Show(itemID)
	shown = itemID
	frame:Show()
	Detail.Refresh()
end

function Detail.Hide()
	shown = nil
	frame:Hide()
end

--- The item shown, or nil while the list shows.
---@return integer?
function Detail.Item()
	return shown
end

local function Text(parent, font, point, relativeTo, relativePoint, x, y)
	local text = parent:CreateFontString(nil, "OVERLAY")
	text:SetFontObject(font)
	text:SetPoint(point, relativeTo, relativePoint, x, y)
	return text
end

local function CreateChart()
	local title = Text(frame, Style.HeaderFont(), "BOTTOMLEFT", frame, "TOPLEFT", PAD, -(CHART_TOP - 6))
	title:SetText(L.PRICES_HISTORY)
	chart = CreateFrame("Frame", nil, frame)
	chart:SetSize(CHART_WIDTH, CHART_HEIGHT)
	chart:SetPoint("TOPLEFT", frame, "TOPLEFT", PAD + LABEL_WIDTH, -CHART_TOP)
	local floor = chart:CreateTexture(nil, "BORDER")
	floor:SetPoint("BOTTOMLEFT")
	floor:SetPoint("BOTTOMRIGHT")
	floor:SetHeight(1)
	Color(floor, { 1, 1, 1, 0.3 })
	highLine = chart:CreateTexture(nil, "BORDER")
	highLine:SetHeight(1)
	Color(highLine, MARK_COLOR)
	lowLine = chart:CreateTexture(nil, "BORDER")
	lowLine:SetHeight(1)
	Color(lowLine, MARK_COLOR)
	guide = chart:CreateTexture(nil, "BORDER")
	guide:SetWidth(1)
	Color(guide, GUIDE_COLOR)
	guide:Hide()
	highLabel = Text(chart, Style.SmallFont(), "RIGHT", chart, "TOPLEFT", -6, 0)
	lowLabel = Text(chart, Style.SmallFont(), "RIGHT", chart, "BOTTOMLEFT", -6, 0)
	local width = CHART_WIDTH / History.DAYS
	for index = 1, History.DAYS do
		local slot = CreateFrame("Button", nil, chart)
		slot:SetSize(width, CHART_HEIGHT)
		slot:SetPoint("BOTTOMLEFT", chart, "BOTTOMLEFT", (index - 1) * width, 0)
		-- Above the line, which is the chart's own (the columns are frames on top of it).
		slot.dot = slot:CreateTexture(nil, "OVERLAY")
		slot.dot:SetTexture(DISC)
		slot.dot:SetSize(DOT, DOT)
		Tint(slot.dot, PRICE_COLOR)
		slot.dot:Hide()
		slot:SetScript("OnEnter", SlotEnter)
		slot:SetScript("OnLeave", SlotLeave)
		slots[index] = slot
	end
	local oldest = Text(chart, Style.SmallFont(), "TOPLEFT", chart, "BOTTOMLEFT", 0, -4)
	oldest:SetText(L.PRICES_DETAIL_OLDEST)
	oldest:SetTextColor(GRAY_FONT_COLOR:GetRGB())
	local newest = Text(chart, Style.SmallFont(), "TOPRIGHT", chart, "BOTTOMRIGHT", 0, -4)
	newest:SetText(L.PRICES_DETAIL_TODAY)
	newest:SetTextColor(GRAY_FONT_COLOR:GetRGB())
	empty = Text(chart, Style.RowFont(), "CENTER", chart, "CENTER", 0, 0)
	empty:SetText(L.PRICES_DETAIL_EMPTY)
	empty:SetTextColor(GRAY_FONT_COLOR:GetRGB())
end

--- Builds the page inside `parent` (the Prices page); `back` returns to the list.
---@param parent table
---@param back function
function Detail.Create(parent, back)
	onBack = back
	frame = CreateFrame("Frame", nil, parent)
	frame:SetAllPoints(parent)
	frame:Hide()

	backButton = CreateFrame("Button", nil, frame, "UIPanelButtonTemplate")
	backButton:SetSize(90, 22)
	backButton:SetPoint("TOPLEFT", frame, "TOPLEFT", PAD + 6, -14)
	backButton:SetText(L.PRICES_BACK)
	backButton:SetScript("OnClick", function()
		onBack()
	end)

	itemButton = CreateFrame("Button", nil, frame)
	itemButton:SetSize(36, 36)
	itemButton:SetPoint("TOPLEFT", frame, "TOPLEFT", PAD + 6, -48)
	icon = itemButton:CreateTexture(nil, "ARTWORK")
	icon:SetAllPoints()
	itemButton:SetScript("OnClick", function(self)
		if self.link and HandleModifiedItemClick then
			HandleModifiedItemClick(self.link)
		end
	end)
	itemButton:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		GameTooltip:SetItemByID(shown)
		GameTooltip:Show()
	end)
	itemButton:SetScript("OnLeave", function()
		GameTooltip:Hide()
	end)
	name = Text(frame, Style.TitleFont(), "TOPLEFT", itemButton, "TOPRIGHT", 10, -1)
	price = Text(frame, Style.RowFont(), "TOPLEFT", name, "BOTTOMLEFT", 0, -4)
	hint = Text(frame, Style.SmallFont(), "LEFT", price, "RIGHT", 12, 0)
	hint:SetTextColor(GRAY_FONT_COLOR:GetRGB())

	star = CreateFrame("Button", nil, frame)
	star:SetSize(20, 20)
	star:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -PAD - 8, -16)
	star.Icon = star:CreateTexture(nil, "ARTWORK")
	star.Icon:SetAllPoints()
	star:SetScript("OnClick", function()
		Prices.ToggleFavorite(shown)
	end)

	CreateChart()
	stats = Text(frame, Style.RowFont(), "TOPLEFT", frame, "TOPLEFT", PAD + 6, -(CHART_TOP + CHART_HEIGHT + 26))

	dayBox = CreateFrame("Frame", nil, frame, "WowScrollBoxList")
	dayBox:SetPoint("TOPLEFT", frame, "TOPLEFT", PAD, -(CHART_TOP + CHART_HEIGHT + 50))
	dayBox:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -26, PAD)
	local dayBar = CreateFrame("EventFrame", nil, frame, "MinimalScrollBar")
	dayBar:SetPoint("TOPLEFT", dayBox, "TOPRIGHT", 6, 0)
	dayBar:SetPoint("BOTTOMLEFT", dayBox, "BOTTOMRIGHT", 6, 0)
	local view = CreateScrollBoxListLinearView()
	view:SetElementExtentCalculator(function()
		return DAY_HEIGHT
	end)
	view:SetElementInitializer("Button", InitDay)
	ScrollUtil.InitScrollBoxListWithScrollBar(dayBox, dayBar, view)
end

--- For tests: the page's parts.
function Detail.Frames()
	return {
		frame = frame,
		back = backButton,
		name = name,
		price = price,
		hint = hint,
		star = star,
		item = itemButton,
		slots = slots,
		segments = segments,
		guide = guide,
		empty = empty,
		highLabel = highLabel,
		lowLabel = lowLabel,
		stats = stats,
		days = dayBox,
	}
end
