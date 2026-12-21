-- Loot > Show price: the game's own loot roll popup (the one with the Need, Greed and Pass
-- buttons) also shows what the item is worth, under its name: Auctionator's auction house
-- price, or what a vendor pays, marked "(vendor)", when that is more, when the item can't go to
-- the auction house (bind on pickup) or when there is no auction price (no Auctionator, or no
-- scan of it). For the whole stack when there are several, in TimmyUI's font. Nothing shows
-- when neither is known; off until switched on (/timmy > Loot).
--
-- Blizzard fills a popup's item (icon, name, buttons) in GroupLootFrame_SetupItemDisplay; the
-- price goes in a text of TimmyUI's own under the name, the name moved up by half a line so the
-- two are centred together where the name alone was (and put back when no price shows), on
-- the next frame: the popups open inside the managed screen layout's pass, and code of ours
-- running in there would leave the rest of it tainted. Auctionator prices random-suffix gear
-- ("of the Monkey") by its full name, which needs the item's data: while that loads it gives
-- the plain item's price, so the price is looked up again once the data is there.
local _, ns = ...
local L = ns.L

local RollPrice = {}
ns.RollPrice = RollPrice

local GAP = 1 -- pixels between the name's text and the price
local GRAY = "9d9d9d" -- the "(vendor)" mark
local labels = {} -- popup -> its price text
local loading = {} -- popup -> ID of the item whose data is loading
local lifted = {} -- popup -> { points = the name's own anchors, applied = as moved, up = pixels }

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

local function Auctionator1()
	local api = Auctionator and Auctionator.API and Auctionator.API.v1
	if type(api) == "table" and type(api.GetAuctionPriceByItemLink) == "function" then
		return api
	end
	return nil
end

-- Auctionator's price of the item `link`, in copper, or nil.
function RollPrice.Price(link)
	local api = Auctionator1()
	if not api then
		return nil
	end
	local ok, price = pcall(api.GetAuctionPriceByItemLink, ns.ADDON, link)
	price = ok and Plain(price, "number")
	if price and price > 0 then
		return math.floor(price)
	end
	return nil
end

-- What a vendor pays for one item `link`, in copper; nil while the client loads the item's data
-- or when vendors don't buy it.
function RollPrice.VendorPrice(link)
	if not (C_Item and C_Item.GetItemInfo) then
		return nil
	end
	local ok, sell = pcall(function()
		return (select(11, C_Item.GetItemInfo(link)))
	end)
	sell = ok and Plain(sell, "number")
	if sell and sell > 0 then
		return sell
	end
	return nil
end

-- Copper as the game writes money: coins, or letters in colorblind mode.
local function Money(copper)
	if GetMoneyString then
		return GetMoneyString(copper, true, true)
	end
	local gold, silver = math.floor(copper / 10000), math.floor(copper / 100) % 100
	local parts = {}
	if gold > 0 then
		parts[#parts + 1] = gold .. "g"
	end
	if silver > 0 then
		parts[#parts + 1] = silver .. "s"
	end
	if copper % 100 > 0 or #parts == 0 then
		parts[#parts + 1] = copper % 100 .. "c"
	end
	return table.concat(parts, " ")
end

local function Points(region)
	local out = {}
	for i = 1, region:GetNumPoints() do
		out[i] = { region:GetPoint(i) }
	end
	return out
end

local function Same(a, b)
	if #a ~= #b then
		return false
	end
	for i = 1, #a do
		for j = 1, 5 do
			if a[i][j] ~= b[i][j] then
				return false
			end
		end
	end
	return true
end

-- Moves `popup`'s item name `up` pixels above where the game put it (0: back there). When the game
-- (or a skin) anchored the name again since, that new place is its own.
local function Lift(popup, up)
	local name = popup.Name
	local state = lifted[popup]
	local now = Points(name)
	if not state or not Same(now, state.applied) then
		state = { points = now, applied = now, up = 0 }
		lifted[popup] = state
	end
	if state.up == up then
		return
	end
	name:ClearAllPoints()
	for _, point in ipairs(state.points) do
		name:SetPoint(point[1], point[2], point[3], point[4] or 0, (point[5] or 0) + up)
	end
	state.applied, state.up = Points(name), up
end

local function Label(popup)
	local label = labels[popup]
	if not label then
		label = popup:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
		label:SetWidth(popup.Name:GetWidth())
		label:SetJustifyH("LEFT")
		label:SetWordWrap(false)
		labels[popup] = label
	end
	return label
end

local function Clear(popup)
	loading[popup] = nil
	if labels[popup] then
		labels[popup]:Hide()
		Lift(popup, 0)
	end
end

-- Puts the price of `popup`'s item on it.
local function Update(popup)
	if type(popup) ~= "table" or type(popup.Name) ~= "table" or (popup.IsForbidden and popup:IsForbidden()) then
		return
	end
	if not popup:IsShown() then
		Clear(popup) -- gone before its price came
		return
	end
	local rollID = Plain(popup.rollID, "number")
	local link = rollID and Plain(GetLootRollItemLink(rollID), "string")
	if not (ns.db.lootPrice and link) then
		Clear(popup)
		return
	end
	local _, _, count, _, bindOnPickUp = GetLootRollItemInfo(rollID)
	count = math.max(1, Plain(count, "number") or 1)
	-- Bind on pickup can't go to the auction house: only a vendor's price counts.
	local auction = not Plain(bindOnPickUp, "boolean") and RollPrice.Price(link) or nil
	local vendor = RollPrice.VendorPrice(link)
	local text
	if vendor and (not auction or vendor > auction) then
		text = Money(vendor * count) .. " |cff" .. GRAY .. L.LOOT_PRICE_VENDOR .. "|r"
	elseif auction then
		text = Money(auction * count)
	end
	local label = Label(popup)
	ns.Fonts.SetLike(label, GameFontHighlightSmall) -- also picks up a font changed meanwhile
	if text then
		label:SetText(text)
		label:Show()
		-- The name and the price as one block, centred where the name alone was.
		Lift(popup, math.floor((GAP + label:GetStringHeight()) / 2 + 0.5))
		label:ClearAllPoints()
		label:SetPoint("TOPLEFT", popup.Name, "LEFT", 0, -math.ceil(popup.Name:GetStringHeight() / 2) - GAP)
	else
		label:Hide()
		Lift(popup, 0)
	end
	loading[popup] = nil
	local itemID = tonumber(link:match("item:(%d+)"))
	if itemID and C_Item and C_Item.IsItemDataCachedByID and not C_Item.IsItemDataCachedByID(itemID) then
		loading[popup] = itemID
		if C_Item.RequestLoadItemDataByID then
			pcall(C_Item.RequestLoadItemDataByID, itemID)
		end
	end
end

local function UpdateAll()
	for i = 1, 4 do
		local popup = _G["GroupLootFrame" .. i]
		if type(popup) == "table" and popup.IsShown and popup:IsShown() then
			Update(popup)
		end
	end
	for popup in pairs(labels) do
		if popup:IsShown() then
			Update(popup)
		end
	end
end

-- The text of `popup`'s price (for tests and /grey status), or nil while none shows.
function RollPrice.Text(popup)
	local label = labels[popup]
	return label and label:IsShown() and label:GetText() or nil
end

function RollPrice.Init()
	if type(GroupLootFrame_SetupItemDisplay) ~= "function" then
		return
	end
	hooksecurefunc("GroupLootFrame_SetupItemDisplay", function(popup)
		C_Timer.After(0, function()
			Update(popup)
		end)
	end)
	ns.RegisterEvent("ITEM_DATA_LOAD_RESULT", function(itemID)
		for popup, waiting in pairs(loading) do
			if waiting == itemID and popup:IsShown() then
				Update(popup)
			end
		end
	end)
	ns.On("SETTING_CHANGED", function(key)
		if key == "lootPrice" or key == "font" then
			UpdateAll()
		end
	end)
end
