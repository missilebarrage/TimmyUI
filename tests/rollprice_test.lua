-- Loot > Show price: the auction house or vendor price on the game's own loot roll popup.

local BARB = World.ItemLink(5191, "Cruel Barb")
local OIL = World.ItemLink(20748, "Brilliant Mana Oil") -- its data isn't loaded yet

local function WithAuctionator(prices, basePrices)
	local w, ns = load()
	w:InstallAuctionator(prices or { [5191] = 12345 }, basePrices)
	return w, ns
end

-- A roll starts and its popup opens; the price comes a frame later.
local function Open(w, rollID, link, info)
	local popup = w:StartRoll(rollID, link, info)
	w:Advance(0.01)
	return popup
end

-- The price text on `popup` (TimmyUI's own font string), or nil.
local function PriceText(popup)
	for _, child in ipairs(popup.children) do
		if child ~= popup.Name and child.kind == "FontString" then
			return child
		end
	end
	return nil
end

test("roll price: just Auctionator's price under the item's name on the game's roll popup", function()
	local w, ns = WithAuctionator()
	local popup = Open(w, 1, BARB, { bop = false })
	eq(popup.Name:GetText(), "Cruel Barb", "the game filled in its popup")
	eq(ns.RollPrice.Text(popup), "1g 23s 45c")
	local text = PriceText(popup)
	local point, relativeTo, relativePoint, _, y = text:GetPoint(1)
	eq(point .. " " .. relativePoint, "TOPLEFT LEFT")
	eq(relativeTo, popup.Name, "under the name")
	eq(y, -math.ceil(popup.Name:GetStringHeight() / 2) - 1, "just under its text")
	eq(text:GetWidth(), 125, "no wider than the name")
end)

test("roll price: the name and the price are centred together; no price, the name goes back", function()
	local w, ns = WithAuctionator({ [5191] = 12345 })
	local popup = Open(w, 1, BARB, { bop = false })
	local up = math.floor((1 + PriceText(popup):GetStringHeight()) / 2 + 0.5)
	local point, relativeTo, relativePoint, x, y = popup.Name:GetPoint(1)
	eq(popup.Name:GetNumPoints(), 1)
	eq(point .. " " .. relativePoint .. " " .. x, "TOPLEFT TOPLEFT 60")
	eq(relativeTo, popup.Background)
	eq(y, -15 + up, "moved up by half the price's line")
	popup:Hide()
	w:StartRoll(2, BARB, { bop = true }) -- bind on pickup: no price on the same popup
	w:Advance(0.01)
	eq(ns.RollPrice.Text(popup), nil)
	eq(select(5, popup.Name:GetPoint(1)), -15, "back where the game put it")
	eq(popup.Name:GetNumPoints(), 1)
	popup:Hide()
	w:StartRoll(3, BARB, { bop = false })
	w:Advance(0.01)
	eq(select(5, popup.Name:GetPoint(1)), -15 + up, "up again, once")
	ns.Set("lootPrice", false)
	eq(select(5, popup.Name:GetPoint(1)), -15, "switched off: back")
end)

test("roll price: added a frame later, never inside the game's own popup code", function()
	local w, ns = WithAuctionator()
	local popup = w:StartRoll(1, BARB, { bop = false })
	eq(ns.RollPrice.Text(popup), nil, "not while the game opens the popup")
	w:Advance(0.01)
	eq(ns.RollPrice.Text(popup), "1g 23s 45c")
	local gone = w:StartRoll(2, BARB, { bop = false })
	gone:Hide() -- the roll ended at once
	w:Advance(0.01)
	eq(ns.RollPrice.Text(gone), nil)
end)

test("roll price: a stack's price is for all of it", function()
	local w, ns = WithAuctionator()
	local popup = Open(w, 1, BARB, { bop = false, count = 5 })
	eq(ns.RollPrice.Text(popup), "6g 17s 25c")
end)

test("roll price: nothing when no price is known", function()
	local w, ns = WithAuctionator({})
	local popup = Open(w, 1, BARB, { bop = false })
	eq(ns.RollPrice.Text(popup), nil, "no auction price, and vendors don't buy it: no line")
	popup:Hide()
	w:InstallAuctionator({ [5191] = 12345 })
	popup = Open(w, 2, BARB) -- bind on pickup
	eq(ns.RollPrice.Text(popup), nil, "can't be sold at the auction house, nor to vendors")
	popup:Hide()
	w.env.Auctionator = nil
	popup = Open(w, 3, BARB, { bop = false })
	eq(ns.RollPrice.Text(popup), nil, "no Auctionator, no vendor price")
end)

local VENDOR = " |cff9d9d9d(vendor)|r"

test("roll price: the vendor's price, marked, when the auction house can't or pays less", function()
	local w, ns = WithAuctionator({ [5191] = 12345 })
	w.itemInfo[5191] = { sell = 1500, bind = 1 }
	local popup = Open(w, 1, BARB) -- bind on pickup
	eq(ns.RollPrice.Text(popup), "15s" .. VENDOR, "bind on pickup: what a vendor pays")
	popup:Hide()
	popup = Open(w, 2, BARB, { bop = false })
	eq(ns.RollPrice.Text(popup), "1g 23s 45c", "the auction house pays more: its price, unmarked")
	popup:Hide()
	w.itemInfo[5191] = { sell = 20000, bind = 2 }
	popup = Open(w, 3, BARB, { bop = false, count = 2 })
	eq(ns.RollPrice.Text(popup), "4g" .. VENDOR, "a vendor pays more: theirs, for the whole stack")
	popup:Hide()
	w:InstallAuctionator({})
	popup = Open(w, 4, BARB, { bop = false })
	eq(ns.RollPrice.Text(popup), "2g" .. VENDOR, "no auction price")
	popup:Hide()
	w.env.Auctionator = nil
	popup = Open(w, 5, BARB, { bop = false })
	eq(ns.RollPrice.Text(popup), "2g" .. VENDOR, "no Auctionator")
end)

test("roll price: the vendor's price comes once the item's data loads", function()
	local w, ns = WithAuctionator({ [20748] = 5000 }, { [20748] = 100 })
	w.itemInfo[20748] = { sell = 10000, bind = 2 }
	local popup = Open(w, 1, OIL, { bop = false })
	eq(ns.RollPrice.Text(popup), "1s", "the plain item's auction price while it loads")
	w:Advance(0.5)
	eq(ns.RollPrice.Text(popup), "1g" .. VENDOR, "then a vendor's, who pays more")
end)

test("roll price: each popup and each new roll gets its own price", function()
	local w, ns = WithAuctionator({ [5191] = 12345, [5193] = 9000 })
	local first = Open(w, 1, BARB, { bop = false })
	local second = Open(w, 2, World.ItemLink(5193, "Cape of the Brotherhood"), { bop = false })
	ok(first ~= second, "two popups")
	eq(ns.RollPrice.Text(first), "1g 23s 45c")
	eq(ns.RollPrice.Text(second), "90s")
	first:Hide()
	local again = Open(w, 3, World.ItemLink(5193, "Cape of the Brotherhood"), { bop = false })
	eq(again, first, "the popup is used again")
	eq(ns.RollPrice.Text(again), "90s")
end)

test("roll price: random-suffix gear is priced again once the item's data loads", function()
	local w, ns = WithAuctionator({ [20748] = 5000 }, { [20748] = 100 })
	local popup = Open(w, 1, OIL, { bop = false })
	eq(ns.RollPrice.Text(popup), "1s", "the plain item's price while it loads")
	w:Advance(0.5)
	eq(ns.RollPrice.Text(popup), "50s")
end)

test("roll price: switched off and on, also while a popup is open", function()
	local w, ns = WithAuctionator()
	ok(Option(w, "loot", "lootPrice"), "on the Loot page")
	ns.Set("lootPrice", false)
	local popup = Open(w, 1, BARB, { bop = false })
	eq(ns.RollPrice.Text(popup), nil)
	ns.Set("lootPrice", true)
	eq(ns.RollPrice.Text(popup), "1g 23s 45c")
	ns.Set("lootPrice", false)
	eq(ns.RollPrice.Text(popup), nil)
end)

test("roll price: in TimmyUI's font, at the game's small text size", function()
	local w, ns = WithAuctionator()
	local popup = Open(w, 1, BARB, { bop = false })
	local text = PriceText(popup)
	eq(text.font.path, "Fonts\\FRIZQT__.TTF", "the game's font by default")
	eq(text.font.size, 10)
	ns.Set("font", "game:MORPHEUS")
	eq(text.font.path, "Fonts\\MORPHEUS.TTF", "an open popup follows")
	eq(text.font.size, 10)
end)
