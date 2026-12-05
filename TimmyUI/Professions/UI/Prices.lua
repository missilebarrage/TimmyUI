local _, timmyUI = ...
local ns = timmyUI.Craft

--- The Prices tab: the lowest of the tabs down the Professions window's right side (under the
--- overview's and the professions'). It opens a page over the window with a search box for any
--- item that can be traded. Each match shows the last price Auctionator's scans found for it and
--- how long ago (grey once older than the "stale" days setting), and a star that keeps it among
--- your favorites, which the page lists while the search is empty. They are the game's own
--- Auction House favorites, kept the same (Model/AuctionFavorites.lua). Hover a row for the item's
--- tooltip; click it for its page with its price history (PriceDetail.lua); Shift-click links it
--- in chat; right-click to add or remove it as a favorite. Any of
--- Blizzard's tabs goes back, as does opening a profession; the window opens on its own pages.
---
--- Auctionator answers only by item ID (its public API), so the names come from Data/Items.lua
--- (generated from the game's tables), read the first time you search: a match shows once
--- Auctionator has a price for it. The tab itself is one of SideTabs.lua's.
---@class CraftPrices
local Prices = ns.Prices
local Database = ns.Database
local Events = ns.Events
local Format = ns.Format
local Pricing = ns.Pricing
local Style = ns.Style
local L = ns.L

local MAX_RESULTS = 200 -- matches listed at most
local MIN_LETTERS = 2 -- letters a search needs
local SEARCH_DELAY = 0.2 -- seconds after typing before it searches
local ROW_HEIGHT = 22
local STAR, STAR_OFF = "auctionhouse-icon-favorite", "auctionhouse-icon-favorite-off"
local ICON = "Interface/Icons/INV_Misc_Coin_01" -- the tab's: a pile of gold coins

local window -- ProfessionsFrame
local page, searchBox, caption, scrollBox, scrollBar, emptyText
local rowFrames = {} -- the page's rows: their item tooltips get the price history
local confirm -- the question before a favorite with a price history goes: { frame, text, remove, cancel, itemID }
local items, byID -- the item index, read from ns.ITEM_INDEX once: { id, name, lower } by name
local listed = {} -- the item IDs the page lists now

------------------------------------------------------------------------------
-- Favorites and the index

local function Favorites()
	local section = Database.Section("prices")
	if type(section.favorites) ~= "table" then
		section.favorites = {}
	end
	return section.favorites
end

---@param itemID integer
---@return boolean
function Prices.IsFavorite(itemID)
	return Favorites()[itemID] == true
end

--- Keeps item `itemID` among the favorites (or not), and shows it. A new favorite's price goes
--- into its history at once (Model/PriceHistory.lua); one that stops being a favorite loses its
--- history, unless `keepHistory` (unstarred in the auction house). Clicks go through
--- Prices.ToggleFavorite and Prices.Unfavorite, which ask first. The auction house's favorites
--- follow (Model/AuctionFavorites.lua).
function Prices.SetFavorite(itemID, on, keepHistory)
	Favorites()[itemID] = on and true or nil
	if on then
		ns.PriceHistory.Record()
	elseif not keepHistory then
		ns.PriceHistory.Forget(itemID)
	end
	Prices.Refresh(true)
	ns.AuctionFavorites.Changed(itemID, on)
end

local function Index()
	if not items then
		items, byID = {}, {}
		for id, name in (ns.ITEM_INDEX or ""):gmatch("(%d+)\t([^\n]+)") do
			local entry = { id = tonumber(id), name = name, lower = name:lower() }
			items[#items + 1] = entry
			byID[entry.id] = entry
		end
		ns.ITEM_INDEX = nil -- read: the table holds it now
		table.sort(items, function(a, b)
			if a.lower ~= b.lower then
				return a.lower < b.lower
			end
			return a.id < b.id
		end)
	end
	return items
end

-- The item's name in the client's language when the game has it, else the index's.
local function ItemName(itemID)
	local item = C_Item
	local name = item and item.GetItemNameByID and ns.Str(item.GetItemNameByID(itemID))
	if name then
		return name
	end
	Index()
	local entry = byID[itemID]
	return entry and entry.name or L.ITEM_FORMAT:format(itemID)
end

local function ItemIcon(itemID)
	local item = C_Item
	if item and item.GetItemIconByID then
		return item.GetItemIconByID(itemID)
	end
	return item and item.GetItemInfoInstant and select(5, item.GetItemInfoInstant(itemID)) or nil
end

-- The item's name in its quality's colour, and its link (nil until the game has the item).
local function NameAndLink(itemID)
	local item = C_Item
	local name = ItemName(itemID)
	if not (item and item.GetItemInfo) then
		return name, nil
	end
	local _, link, quality = item.GetItemInfo(itemID)
	local color = ns.Num(quality) and ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[quality]
	if color and color.hex then
		name = color.hex .. name .. "|r"
	elseif color and color.color and color.color.WrapTextInColorCode then
		name = color.color:WrapTextInColorCode(name)
	end
	if not link and item.RequestLoadItemDataByID then
		item.RequestLoadItemDataByID(itemID)
	end
	return name, ns.Str(link)
end

--- Items whose name holds `text` (two letters at least, any case) that Auctionator has a price
--- for: names starting with it first, then by name; at most MAX_RESULTS. Returns them and how
--- many matched.
---@param text string
---@return integer[]
---@return integer
function Prices.Search(text)
	local needle = (text or ""):lower():gsub("^%s+", ""):gsub("%s+$", "")
	if #needle < MIN_LETTERS then
		return {}, 0
	end
	local starts, inside = {}, {}
	for _, entry in ipairs(Index()) do
		local at = entry.lower:find(needle, 1, true)
		if at and Pricing.AuctionPrice(entry.id) then
			local list = at == 1 and starts or inside
			list[#list + 1] = entry.id
		end
	end
	local found = #starts + #inside
	for _, itemID in ipairs(inside) do
		if #starts >= MAX_RESULTS then
			break
		end
		starts[#starts + 1] = itemID
	end
	for index = #starts, MAX_RESULTS + 1, -1 do
		starts[index] = nil
	end
	return starts, found
end

-- The favorites, by name.
local function FavoriteList()
	local list = {}
	for itemID, on in pairs(Favorites()) do
		if on == true and type(itemID) == "number" then
			list[#list + 1] = itemID
		end
	end
	local names = {}
	for _, itemID in ipairs(list) do
		names[itemID] = ItemName(itemID):lower()
	end
	table.sort(list, function(a, b)
		if names[a] ~= names[b] then
			return names[a] < names[b]
		end
		return a < b
	end)
	return list
end

------------------------------------------------------------------------------
-- Rows

local function AgeText(age)
	age = ns.Num(age)
	if not age then
		return ""
	elseif age < 1 then
		return L.PRICES_TODAY
	elseif age < 2 then
		return L.PRICES_YESTERDAY
	end
	return L.PRICES_DAYS:format(math.floor(age))
end

-- For the item's page (PriceDetail.lua).
Prices.ItemText = NameAndLink
Prices.ItemIcon = ItemIcon
Prices.AgeText = AgeText
Prices.STAR, Prices.STAR_OFF = STAR, STAR_OFF

-- The list's parts, out of the way while an item's page shows.
local function ListParts()
	return { searchBox, caption, scrollBox, scrollBar }
end

-- Item `itemID`'s page over the list.
local function ShowItem(itemID)
	for _, part in ipairs(ListParts()) do
		part:Hide()
	end
	emptyText:Hide()
	ns.PriceDetail.Show(itemID)
end

-- The list again, as it was.
local function ShowList()
	ns.PriceDetail.Hide()
	for _, part in ipairs(ListParts()) do
		part:Show()
	end
	Prices.Refresh(true)
end

local function OpenMenu(owner, itemID)
	if not (MenuUtil and MenuUtil.CreateContextMenu) then
		return
	end
	MenuUtil.CreateContextMenu(owner, function(_, root)
		if Prices.IsFavorite(itemID) then
			root:CreateButton(L.PRICES_UNFAVORITE, function()
				Prices.Unfavorite(itemID)
			end)
		else
			root:CreateButton(L.PRICES_FAVORITE, function()
				Prices.SetFavorite(itemID, true)
			end)
		end
	end)
end

local function Build(row)
	row:RegisterForClicks("LeftButtonUp", "RightButtonUp")
	local highlight = row:CreateTexture(nil, "HIGHLIGHT")
	highlight:SetAllPoints()
	Style.SetAtlas(highlight, Style.ATLAS.hover)
	highlight:SetAlpha(0.5)
	row.Star = CreateFrame("Button", nil, row)
	row.Star:SetSize(16, 16)
	row.Star:SetPoint("LEFT", 6, 0)
	row.Star.Icon = row.Star:CreateTexture(nil, "ARTWORK")
	row.Star.Icon:SetAllPoints()
	row.Star:SetScript("OnClick", function()
		Prices.ToggleFavorite(row.itemID)
	end)
	row.Icon = row:CreateTexture(nil, "ARTWORK")
	row.Icon:SetSize(18, 18)
	row.Icon:SetPoint("LEFT", row.Star, "RIGHT", 6, 0)
	row.Price = row:CreateFontString(nil, "OVERLAY")
	row.Price:SetFontObject(Style.RowFont())
	row.Price:SetPoint("RIGHT", -10, 0)
	row.Price:SetJustifyH("RIGHT")
	row.Age = row:CreateFontString(nil, "OVERLAY")
	row.Age:SetFontObject(Style.SmallFont())
	row.Age:SetPoint("RIGHT", -150, 0)
	row.Age:SetJustifyH("RIGHT")
	row.Name = row:CreateFontString(nil, "OVERLAY")
	row.Name:SetFontObject(Style.RowFont())
	row.Name:SetPoint("LEFT", row.Icon, "RIGHT", 6, 0)
	row.Name:SetPoint("RIGHT", row.Age, "LEFT", -10, 0)
	row.Name:SetJustifyH("LEFT")
	row.Name:SetWordWrap(false)
	row:SetScript("OnClick", function(self, button)
		if button == "RightButton" then
			OpenMenu(self, self.itemID)
		elseif IsModifierKeyDown and IsModifierKeyDown() then
			if self.link and HandleModifiedItemClick then
				HandleModifiedItemClick(self.link)
			end
		else
			ShowItem(self.itemID)
		end
	end)
	row:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		GameTooltip:SetItemByID(self.itemID)
		GameTooltip:Show()
	end)
	row:SetScript("OnLeave", function()
		GameTooltip:Hide()
	end)
	rowFrames[row] = true
	row.built = true
end

local function InitRow(row, data)
	if not row.built then
		Build(row)
	end
	local itemID = data.itemID
	row.itemID = itemID
	local name, link = NameAndLink(itemID)
	row.link = link
	row.Name:SetText(name)
	row.Icon:SetTexture(ItemIcon(itemID))
	local favorite = Prices.IsFavorite(itemID)
	Style.SetAtlas(row.Star.Icon, favorite and STAR or STAR_OFF)
	row.Star.Icon:SetAlpha(favorite and 1 or 0.4)
	local price, age, stale = Pricing.AuctionPrice(itemID)
	row.Price:SetText(price and Format.Money(price) or L.PRICES_NO_PRICE)
	row.Age:SetText(price and AgeText(age) or "")
	local grey = not price or stale
	row.Price:SetAlpha(grey and 0.5 or 1)
	row.Age:SetTextColor(GRAY_FONT_COLOR:GetRGB())
end

-- The price history (Model/PriceHistory.lua) under a row's item tooltip: the last 30 days'
-- lowest, average and highest price, and how many days had one.
local function AddHistory(tooltip, itemID)
	local summary = ns.PriceHistory.Summary(itemID)
	if not summary then
		return
	end
	local label, value = NORMAL_FONT_COLOR, HIGHLIGHT_FONT_COLOR
	tooltip:AddLine(" ")
	tooltip:AddLine(L.PRICES_HISTORY, label:GetRGB())
	for _, line in ipairs({
		{ L.PRICES_HISTORY_LOW, summary.low },
		{ L.PRICES_HISTORY_AVERAGE, summary.average },
		{ L.PRICES_HISTORY_HIGH, summary.high },
	}) do
		local lr, lg, lb = label:GetRGB()
		local vr, vg, vb = value:GetRGB()
		tooltip:AddDoubleLine(line[1], Format.Money(line[2]), lr, lg, lb, vr, vg, vb)
	end
	local days = summary.days == 1 and L.PRICES_HISTORY_DAY or L.PRICES_HISTORY_DAYS:format(summary.days)
	tooltip:AddLine(days, GRAY_FONT_COLOR:GetRGB())
end

-- Item tooltips are filled in as the item's data comes, so the history goes on after that.
local function HookTooltips()
	if not (TooltipDataProcessor and TooltipDataProcessor.AddTooltipPostCall and Enum and Enum.TooltipDataType) then
		return
	end
	TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Item, function(tooltip)
		if tooltip ~= GameTooltip then
			return
		end
		local owner = tooltip:GetOwner()
		if owner and rowFrames[owner] and owner.itemID then
			AddHistory(tooltip, owner.itemID)
		end
	end)
end

------------------------------------------------------------------------------
-- Asking before a favorite goes

local function CloseConfirm()
	if confirm then
		confirm.frame:Hide()
		confirm.itemID = nil
	end
end

--- Unstars item `itemID`. When a price history is saved for it, a question over the page says it
--- will be deleted, and only Remove goes ahead.
---@param itemID integer
function Prices.Unfavorite(itemID)
	if not (confirm and ns.PriceHistory.Has(itemID)) then
		Prices.SetFavorite(itemID, false)
		return
	end
	confirm.itemID = itemID
	confirm.text:SetText(L.PRICES_UNFAVORITE_TEXT:format((NameAndLink(itemID))))
	confirm.frame:Show()
end

--- Stars item `itemID`, or unstars it (asking first, as Prices.Unfavorite does).
---@param itemID integer
function Prices.ToggleFavorite(itemID)
	if Prices.IsFavorite(itemID) then
		Prices.Unfavorite(itemID)
	else
		Prices.SetFavorite(itemID, true)
	end
end

-- The question: over the whole page, the list or the item's page dimmed behind it. A click
-- beside its box answers no, as does leaving the tab or closing the window.
local function CreateConfirm()
	local frame = CreateFrame("Frame", nil, page)
	frame:SetAllPoints(page)
	frame:SetFrameLevel(page:GetFrameLevel() + 100)
	frame:EnableMouse(true)
	frame:SetScript("OnMouseDown", CloseConfirm)
	frame:Hide()
	local dim = frame:CreateTexture(nil, "BACKGROUND")
	dim:SetAllPoints()
	dim:SetColorTexture(0, 0, 0, 0.6)

	local box = CreateFrame("Frame", nil, frame)
	box:SetSize(380, 132)
	box:SetPoint("CENTER", frame, "CENTER", 0, 40)
	box:EnableMouse(true) -- a click on the box isn't one beside it
	local fill = box:CreateTexture(nil, "BACKGROUND")
	fill:SetAllPoints()
	fill:SetColorTexture(0.06, 0.06, 0.06, 1)
	local border = CreateFrame("Frame", nil, box, "InsetFrameTemplate")
	border:SetAllPoints()

	local title = box:CreateFontString(nil, "OVERLAY")
	title:SetFontObject(Style.HeaderFont())
	title:SetPoint("TOP", box, "TOP", 0, -16)
	title:SetText(L.PRICES_UNFAVORITE_TITLE)
	local text = box:CreateFontString(nil, "OVERLAY")
	text:SetFontObject(Style.RowFont())
	text:SetPoint("TOP", title, "BOTTOM", 0, -10)
	text:SetWidth(340)
	text:SetJustifyH("CENTER")

	local remove = CreateFrame("Button", nil, box, "UIPanelButtonTemplate")
	remove:SetSize(120, 22)
	remove:SetPoint("BOTTOMRIGHT", box, "BOTTOM", -6, 14)
	remove:SetText(L.PRICES_UNFAVORITE_REMOVE)
	remove:SetScript("OnClick", function()
		local itemID = confirm.itemID
		CloseConfirm()
		if itemID then
			Prices.SetFavorite(itemID, false)
		end
	end)
	local cancel = CreateFrame("Button", nil, box, "UIPanelButtonTemplate")
	cancel:SetSize(120, 22)
	cancel:SetPoint("BOTTOMLEFT", box, "BOTTOM", 6, 14)
	cancel:SetText(L.PRICES_CANCEL)
	cancel:SetScript("OnClick", CloseConfirm)
	confirm = { frame = frame, text = text, remove = remove, cancel = cancel }
end

------------------------------------------------------------------------------
-- The page

--- Lists the search's matches, or the favorites while the search has fewer than two letters.
--- `keepScroll` keeps the list where it is (a favorite toggled, prices updated).
function Prices.Refresh(keepScroll)
	if not (page and page:IsShown()) then
		return
	end
	if ns.PriceDetail.Item() then
		ns.PriceDetail.Refresh(keepScroll)
		return
	end
	local text = searchBox:GetText() or ""
	local list, message
	if not Pricing.HasAuctionData() then
		list, message = {}, L.PRICES_NEED_AUCTIONATOR
		caption:SetText("")
	elseif #text:gsub("%s", "") < MIN_LETTERS then
		list = FavoriteList()
		caption:SetText(L.PRICES_FAVORITES)
		message = #list == 0 and L.PRICES_NO_FAVORITES or nil
	else
		local found
		list, found = Prices.Search(text)
		if found > #list then
			caption:SetText(L.PRICES_MORE:format(#list, found))
		else
			caption:SetText(L.PRICES_RESULTS:format(found))
		end
		message = #list == 0 and L.PRICES_NO_MATCHES or nil
	end
	listed = list
	local data = {}
	for index, itemID in ipairs(list) do
		data[index] = { itemID = itemID }
	end
	local retain = keepScroll and ScrollBoxConstants and ScrollBoxConstants.RetainScrollPosition or nil
	scrollBox:SetDataProvider(CreateDataProvider(data), retain)
	emptyText:SetText(message or "")
	emptyText:SetShown(message ~= nil)
end

local function CreatePage()
	-- Over the recipes or the overview, below the window's title. The window's portrait and border
	-- draw over its top-left corner, as over Blizzard's pages.
	page = CreateFrame("Frame", "TimmyUICraftPrices", window)
	page:SetPoint("TOPLEFT", window, "TOPLEFT", 4, -40)
	page:SetPoint("BOTTOMRIGHT", window, "BOTTOMRIGHT", -4, 4)
	page:SetFrameLevel(window.CraftingPage:GetFrameLevel() + 50)
	page:EnableMouse(true)
	page:Hide()
	local background = page:CreateTexture(nil, "BACKGROUND")
	background:SetAllPoints()
	background:SetColorTexture(0.05, 0.05, 0.05, 1)
	local inset = CreateFrame("Frame", nil, page, "InsetFrameTemplate")
	inset:SetPoint("TOPLEFT", 4, -4)
	inset:SetPoint("BOTTOMRIGHT", -4, 4)

	searchBox = CreateFrame("EditBox", nil, page, "SearchBoxTemplate")
	searchBox:SetSize(260, 20)
	searchBox:SetPoint("TOPLEFT", 20, -22) -- under the portrait's ring
	searchBox:SetAutoFocus(false)
	if searchBox.Instructions then
		searchBox.Instructions:SetText(L.PRICES_SEARCH)
	end
	searchBox:HookScript("OnTextChanged", function()
		Events.Debounce("pricesSearch", SEARCH_DELAY, Prices.Refresh)
	end)
	searchBox:HookScript("OnEnterPressed", function(self)
		self:ClearFocus()
	end)

	caption = page:CreateFontString(nil, "OVERLAY")
	caption:SetFontObject(Style.SmallFont())
	caption:SetPoint("LEFT", searchBox, "RIGHT", 16, 0)
	caption:SetPoint("RIGHT", page, "RIGHT", -20, 0)
	caption:SetJustifyH("RIGHT")
	caption:SetTextColor(NORMAL_FONT_COLOR:GetRGB())

	scrollBox = CreateFrame("Frame", nil, page, "WowScrollBoxList")
	scrollBox:SetPoint("TOPLEFT", 10, -52)
	scrollBox:SetPoint("BOTTOMRIGHT", -26, 10)
	scrollBar = CreateFrame("EventFrame", nil, page, "MinimalScrollBar")
	scrollBar:SetPoint("TOPLEFT", scrollBox, "TOPRIGHT", 6, 0)
	scrollBar:SetPoint("BOTTOMLEFT", scrollBox, "BOTTOMRIGHT", 6, 0)
	local view = CreateScrollBoxListLinearView()
	view:SetElementExtentCalculator(function()
		return ROW_HEIGHT
	end)
	view:SetElementInitializer("Button", InitRow)
	ScrollUtil.InitScrollBoxListWithScrollBar(scrollBox, scrollBar, view)

	emptyText = page:CreateFontString(nil, "OVERLAY")
	emptyText:SetFontObject(Style.RowFont())
	emptyText:SetPoint("TOP", scrollBox, "TOP", 0, -30)
	emptyText:SetWidth(420)
	emptyText:SetTextColor(GRAY_FONT_COLOR:GetRGB())
	emptyText:Hide()

	ns.PriceDetail.Create(page, ShowList)
	CreateConfirm()
end

--- For tests: the tab, the page, its search box and the item IDs listed.
function Prices.Frames()
	return {
		tab = ns.SideTabs.Tab("prices"),
		page = page,
		search = searchBox,
		caption = caption,
		empty = emptyText,
		box = scrollBox,
		detail = ns.PriceDetail.Frames(),
		confirm = confirm,
	}
end

function Prices.Listed()
	return listed
end

function Prices.Init()
	ns.SideTabs.Add({
		key = "prices",
		icon = ICON,
		tooltip = L.TAB_PRICES,
		setting = "pricesTab",
		create = function(frame)
			window = frame
			CreatePage()
			HookTooltips()
			Events.On("CF_PRICES_CHANGED", function()
				Prices.Refresh(true)
			end)
			return page
		end,
		onOpen = function()
			Prices.Refresh()
		end,
		onClose = function()
			CloseConfirm() -- a question left open answers no
			if ns.PriceDetail.Item() then
				ShowList() -- the page opens on the list next time
			end
		end,
	})
end
