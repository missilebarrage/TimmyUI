-- Mail > Auction sales on the minimap: an Auction House icon (a gold coin) on the minimap while
-- some of your auctions have sold since you last visited a mailbox. Pointing at it lists the
-- week's sales (Mail/AuctionSales.lua), each item with its price, the new ones first, and their
-- total. Off until switched on (/timmy > Mail); Preview shows it for a moment.
--
-- With EllesmereUI's minimap, the icon is one of its row of icons (tracking, calendar, mail,
-- crafting orders), in its look: it takes the place after the calendar, and the mail and crafting
-- icons move one place on while it shows (and back when it goes). EllesmereUI places its icons
-- itself, whenever it likes; each time it does, they are moved on again. With a style whose icons
-- don't form a row, it hangs under the calendar. With the game's own minimap, it goes before the
-- mail icon.
local _, ns = ...
local L = ns.L
local Sales = ns.AuctionSales

local Icon = {}
ns.SalesIcon = Icon

local PREVIEW = 20 -- seconds Preview shows the icon
local MAX_ROWS = 25
local SIZE = 21 -- EllesmereUI's icon size, unless its own calendar says otherwise
local COIN = "coin-gold"

local button
local eui = {} -- EllesmereUI's icons: calendar, mail, crafting, tracking
local given = {} -- [EllesmereUI's icon] = where EllesmereUI put it: { point, relativeTo, relativePoint, x, y }
local hooked = {}
local arranging = false
local previewUntil = 0

local function Secret(value)
	return issecretvalue ~= nil and issecretvalue(value)
end

------------------------------------------------------------------------------
-- The tooltip

local function Money(copper)
	if GetMoneyString then
		return GetMoneyString(copper, true)
	end
	return copper .. "c"
end

-- "Item x3", in the item's quality colour when its link is known, with its icon.
local function ItemText(sale)
	local text = sale.name
	local color = sale.link and sale.link:match("|c(%x%x%x%x%x%x%x%x)")
	if color then
		text = "|c" .. color .. text .. "|r"
	end
	if sale.count and sale.count > 1 then
		text = text .. " x" .. sale.count
	end
	local itemID = sale.link and tonumber(sale.link:match("item:(%d+)"))
	local icon = itemID and C_Item.GetItemIconByID and C_Item.GetItemIconByID(itemID)
	if icon then
		text = ("|T%s:14:14:0:0:64:64:5:59:5:59|t "):format(icon) .. text
	end
	return text
end

local function ShowTooltip(self)
	GameTooltip:SetOwner(self, "ANCHOR_LEFT")
	GameTooltip:SetText(L.SALES_TITLE, 1, 1, 1)
	local list = Sales.List()
	if #list == 0 then
		GameTooltip:AddLine(L.SALES_NONE, 0.7, 0.7, 0.7, true)
		GameTooltip:Show()
		return
	end
	local new, earlier = {}, {}
	for _, sale in ipairs(list) do
		table.insert(sale.new and new or earlier, sale)
	end
	local rows, total, unknown = 0, 0, false
	local function Rows(sales, bright)
		for _, sale in ipairs(sales) do
			if sale.price then
				total = total + sale.price
			else
				unknown = true
			end
			rows = rows + 1
			if rows <= MAX_ROWS then
				local shade = bright and 1 or 0.65
				local price = sale.price and Money(sale.price) or "?"
				GameTooltip:AddDoubleLine(ItemText(sale), price, shade, shade, shade, shade, shade, shade)
			end
		end
	end
	if #new > 0 then
		GameTooltip:AddLine(L.SALES_NEW, 0.4, 0.86, 0.4)
		Rows(new, true)
	end
	if #earlier > 0 then
		GameTooltip:AddLine(L.SALES_EARLIER, 0.6, 0.6, 0.6)
		Rows(earlier, false)
	end
	if rows > MAX_ROWS then
		GameTooltip:AddLine(L.SALES_MORE:format(rows - MAX_ROWS), 0.6, 0.6, 0.6)
	end
	GameTooltip:AddDoubleLine(L.SALES_TOTAL, Money(total), 1, 0.82, 0, 1, 1, 1)
	if unknown then
		GameTooltip:AddLine(L.SALES_UNKNOWN, 0.6, 0.6, 0.6, true)
	end
	GameTooltip:Show()
end

------------------------------------------------------------------------------
-- Where it goes

-- EllesmereUI's icons on the minimap (its buttons say which they are), once it has made them.
local function FindEllesmere()
	if eui.calendar then
		return true
	end
	if not (Minimap and Minimap.GetChildren) then
		return false
	end
	local keys = { _gameTime = "calendar", _mail = "mail", _crafting = "crafting", _tracking = "tracking" }
	for _, child in ipairs({ Minimap:GetChildren() }) do
		local ok, key = pcall(rawget, child, "_indicatorKey")
		if ok and keys[key] then
			eui[keys[key]] = child
		end
	end
	return eui.calendar ~= nil
end

local function Point(frame)
	local point, relativeTo, relativePoint, x, y = frame:GetPoint(1)
	if not point or Secret(x) or Secret(y) then
		return nil
	end
	return { point, relativeTo, relativePoint, x or 0, y or 0 }
end

-- Whether two spots hang from the same point of the same frame (one row of icons).
local function SameRow(a, b)
	return type(a) == "table" and type(b) == "table" and a[1] == b[1] and a[2] == b[2] and a[3] == b[3]
end

local function Place(frame, spot, dx, dy)
	frame:ClearAllPoints()
	frame:SetPoint(spot[1], spot[2], spot[3], spot[4] + (dx or 0), spot[5] + (dy or 0))
end

-- Lays the row out again: EllesmereUI's icons where it put them, then, while the icon shows, the
-- icon after the calendar and the ones after it moved one place on.
local function Lay()
	for _, frame in ipairs({ eui.mail, eui.crafting }) do
		if given[frame] then
			Place(frame, given[frame])
		end
	end
	local calendar = eui.calendar
	local spot = calendar:IsShown() and Point(calendar)
	if button:IsShown() and spot then
		-- One place on: as far as the next icon after the calendar is from it, or as the calendar
		-- is from the tracking icon before it.
		local step
		for _, frame in ipairs({ eui.mail, eui.crafting }) do
			local after = frame and frame:IsShown() and given[frame]
			if not step and SameRow(after, spot) then
				step = { after[4] - spot[4], after[5] - spot[5] }
			end
		end
		local tracking = eui.tracking and eui.tracking:IsShown() and Point(eui.tracking)
		if not step and SameRow(tracking, spot) then
			step = { spot[4] - tracking[4], spot[5] - tracking[5] }
		end
		button:ClearAllPoints()
		if step and (step[1] ~= 0 or step[2] ~= 0) then
			Place(button, spot, step[1], step[2])
			for _, frame in ipairs({ eui.mail, eui.crafting }) do
				local after = frame and frame:IsShown() and given[frame]
				if SameRow(after, spot) then
					Place(frame, after, step[1], step[2])
				end
			end
		else
			button:SetPoint("TOP", calendar, "BOTTOM", 0, 0)
		end
	end
end

local function Arrange()
	if arranging or not button or not eui.calendar then
		return
	end
	arranging = true
	local ok, err = pcall(Lay)
	arranging = false
	if not ok then
		geterrorhandler()(err)
	end
end

-- EllesmereUI placed one of its icons: that is where it goes while the icon is away.
local function Given(frame)
	if not arranging then
		given[frame] = Point(frame)
		Arrange()
	end
end

local function Follow(frame)
	if not frame or hooked[frame] then
		return
	end
	hooked[frame] = true
	given[frame] = Point(frame)
	hooksecurefunc(frame, "SetPoint", Given)
	for _, method in ipairs({ "Show", "Hide", "SetShown" }) do
		hooksecurefunc(frame, method, Arrange)
	end
end

local function Style(parent, size)
	button:SetParent(parent)
	button:SetSize(size, size)
	button.icon:ClearAllPoints()
	button.icon:SetPoint("CENTER")
	button.icon:SetSize(size - 6, size - 6)
end

-- The icon's home: EllesmereUI's row, the game's minimap icons, or the minimap's corner.
local function Home()
	if FindEllesmere() then
		local calendar = eui.calendar
		Style(Minimap, calendar:GetWidth() > 0 and calendar:GetWidth() or SIZE)
		button:SetFrameLevel(calendar:GetFrameLevel())
		button.background:SetShown(not rawget(calendar, "_bg") or rawget(calendar, "_bg"):IsShown())
		for _, frame in ipairs({ calendar, eui.mail, eui.crafting, eui.tracking }) do
			Follow(frame)
		end
		button.home = "eui"
		return
	end
	local indicators = MinimapCluster and MinimapCluster.IndicatorFrame
	if indicators and indicators.Layout then
		Style(indicators, 24)
		button.background:Hide()
		button.layoutIndex = 0.5 -- before the mail icon (1)
		button.home = "blizzard"
		return
	end
	Style(Minimap or UIParent, SIZE)
	button:ClearAllPoints()
	button:SetPoint("TOPLEFT", Minimap or UIParent, "TOPLEFT", 4, -4)
	button.home = "corner"
end

local function Build()
	-- Without a name: EllesmereUI's minimap takes named buttons for addons' own and hides them in its group.
	button = CreateFrame("Button", nil, Minimap or UIParent)
	button:SetSize(SIZE, SIZE)
	button.background = button:CreateTexture(nil, "BACKGROUND")
	button.background:SetAllPoints()
	button.background:SetColorTexture(0, 0, 0, 0.8)
	button.icon = button:CreateTexture(nil, "ARTWORK")
	button.icon:SetAtlas(COIN)
	button.icon:SetVertexColor(0.9, 0.9, 0.9)
	button:SetScript("OnEnter", function(self)
		self.icon:SetVertexColor(1, 1, 1)
		ShowTooltip(self)
	end)
	button:SetScript("OnLeave", function(self)
		self.icon:SetVertexColor(0.9, 0.9, 0.9)
		GameTooltip:Hide()
	end)
	button:Hide()
end

--- Shows or hides the icon: while the feature is on and a sale is new (or Preview runs).
function Icon.Update()
	local wanted = ns.db.ahSales and (Sales.HasNew() or GetTime() < previewUntil)
	if not button then
		if not wanted then
			return
		end
		Build()
	end
	if wanted then
		Home()
	end
	button:SetShown(wanted)
	if button.home == "eui" then
		Arrange()
	elseif button.home == "blizzard" then
		button:GetParent():Layout()
	end
	if wanted and button:IsMouseOver() then
		ShowTooltip(button) -- the list follows a sale while you point at it
	end
end

--- The settings page's Preview: the icon for a moment, new sales or not.
function Icon.Preview()
	previewUntil = GetTime() + PREVIEW
	Icon.Update()
	C_Timer.After(PREVIEW + 0.1, Icon.Update)
end

function Icon.Init()
	Sales.Init()
	ns.On("AUCTION_SALES_CHANGED", Icon.Update)
	ns.On("SETTING_CHANGED", function(key)
		if key == "ahSales" then
			Icon.Update()
		end
	end)
	-- EllesmereUI makes its minimap icons as the world loads.
	ns.RegisterEvent("PLAYER_ENTERING_WORLD", function()
		C_Timer.After(1, Icon.Update)
	end)
	Icon.Update()
end

--- For tests: the icon.
function Icon.Button()
	return button
end
