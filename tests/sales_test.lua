-- Mail > Auction sales on the minimap: the sales recorded and the Auction House icon.

local HERO = 19950 -- Zandalarian Hero Charm
local FLASK = 20130 -- Diamond Flask

local function Link(id, name)
	return World.ItemLink(id, name, "a335ee") -- epic purple
end

local function Sales(options, sv)
	sv = sv or {}
	if sv.ahSales == nil then
		sv.ahSales = true
	end
	return load(options, sv)
end

-- Your auctions, as the auction house lists them.
local function Auctions(w, list)
	w.ownedAuctions = list
	w:Fire("OWNED_AUCTIONS_UPDATED")
end

local function Charm(status)
	return {
		auctionID = 7,
		itemLink = Link(HERO, "Zandalarian Hero Charm"),
		itemKey = { itemID = HERO },
		quantity = 1,
		buyoutAmount = 125000,
		status = status or 0,
	}
end

local function Icon(ns)
	return ns.SalesIcon.Button()
end

-- Where a frame hangs: its first point's y offset.
local function Y(frame)
	return frame.points[1][5]
end

-- The tooltip's lines since `from`: { method, left, right } each.
local function Lines(w, from)
	local lines = {}
	for index = from, #w.tooltip do
		local call = w.tooltip[index]
		if call[1] == "SetText" or call[1] == "AddLine" or call[1] == "AddDoubleLine" then
			lines[#lines + 1] = { call[1], call[2], call[1] == "AddDoubleLine" and call[3] or nil }
		end
	end
	return lines
end

test("auction sales: a sale shows the icon under EllesmereUI's calendar; the mail icon moves one on", function()
	local w, ns = Sales()
	local eui = w:EllesmereMinimap({ mail = true })
	Auctions(w, { Charm() })
	ok(not Icon(ns) or not Icon(ns):IsShown(), "no icon without a sale")
	eq(Y(eui._mail), -42, "the mail icon under the calendar")
	w:SellAuction(7, "Zandalarian Hero Charm")
	local icon = Icon(ns)
	ok(icon:IsShown(), "a sale: the icon")
	eq(icon:GetParent(), w.env.Minimap)
	same({ icon.points[1][1], icon.points[1][3] }, { "TOPRIGHT", "TOPLEFT" }, "in EllesmereUI's row")
	eq(icon.points[1][2], w.env.Minimap)
	eq(Y(icon), -42, "right under the calendar")
	eq(Y(eui._mail), -63, "the mail icon one place on")
	eq(icon.icon:GetAtlas(), "coin-gold")
	eq(icon:GetName(), nil, "EllesmereUI hides named buttons in its group of addon buttons")
	same({ icon.w, icon.h }, { 21, 21 }, "EllesmereUI's size")
	w:EllesmereLayout()
	eq(Y(eui._mail), -63, "EllesmereUI laid its icons out again: moved on again")
	eq(Y(icon), -42)
	eui._crafting:Show()
	w:EllesmereLayout()
	eq(Y(eui._crafting), -84, "crafting orders after the mail")
	eq(#w.errors, 0)
end)

test("auction sales: pointing at the icon lists the week's sales with their prices", function()
	local w, ns = Sales()
	w:EllesmereMinimap()
	Auctions(w, {
		Charm(),
		{
			auctionID = 8,
			itemLink = Link(FLASK, "Diamond Flask"),
			itemKey = { itemID = FLASK },
			quantity = 2,
			buyoutAmount = 90000,
			status = 0,
		},
	})
	w:SellAuction(7, "Zandalarian Hero Charm")
	w:Advance(60)
	w:SellAuction(8, "Diamond Flask")
	w:SellAuction(9, "Black Lotus") -- posted where TimmyUI didn't see its price
	local from = #w.tooltip + 1
	w:Hover(Icon(ns))
	local lines = Lines(w, from)
	eq(lines[1][2], "Auction House sales")
	eq(lines[2][2], "New since your last mailbox visit")
	ok(lines[3][2]:find("Black Lotus", 1, true), "newest first")
	eq(lines[3][3], "?", "its price unknown")
	ok(lines[4][2]:find("Diamond Flask", 1, true) and lines[4][2]:find("x2", 1, true), "how many")
	ok(lines[4][2]:find("|cffa335ee", 1, true), "in the item's colour")
	eq(lines[4][3], "9g")
	eq(lines[5][3], "12g 50s")
	same({ lines[6][2], lines[6][3] }, { "Total this week", "21g 50s" })
	ok(lines[7][2]:find("mail of that sale", 1, true), "what ? means")
end)

test("auction sales: visiting a mailbox makes them seen; the icon goes and the mail icon comes back", function()
	local w, ns = Sales()
	local eui = w:EllesmereMinimap({ mail = true })
	Auctions(w, { Charm() })
	w:SellAuction(7, "Zandalarian Hero Charm")
	ok(Icon(ns):IsShown())
	w:OpenMailbox()
	ok(not Icon(ns):IsShown(), "seen")
	eq(Y(eui._mail), -42, "the mail icon back in its place")
	ok(not ns.AuctionSales.HasNew())
	eq(#ns.AuctionSales.List(), 1, "still listed for the week")
	w:SellAuction(7, "Zandalarian Hero Charm")
	ok(not Icon(ns):IsShown(), "the same sale twice: once")
	eq(#w.errors, 0)
end)

test("auction sales: the mail's invoice sets the exact price, or adds a sale made while you were offline", function()
	local w, ns = Sales()
	w:EllesmereMinimap()
	Auctions(w, { Charm() })
	w:SellAuction(7, "Zandalarian Hero Charm")
	w.inbox = {
		{
			sender = "Auction House",
			money = 114000,
			invoice = { item = "Zandalarian Hero Charm", bid = 120000, buyer = "Bob" },
		},
		{
			sender = "Auction House",
			money = 47500,
			daysLeft = 29.5,
			invoice = { item = "Diamond Flask", bid = 50000, buyer = "Ann", count = 2 },
		},
		{ sender = "Bob", money = 500, canReply = true },
	}
	w:OpenMailbox()
	local list = ns.AuctionSales.List()
	eq(#list, 2)
	eq(list[1].name, "Zandalarian Hero Charm", "the newest first")
	eq(list[1].price, 120000, "the price it sold for")
	ok(list[1].exact)
	eq(list[2].name, "Diamond Flask", "sold while you were away (12 hours ago)")
	eq(list[2].count, 2)
	eq(list[2].price, 50000)
	near(list[2].at, w.env.time() - 43200, "when its mail arrived", 1)
	ok(not list[2].new, "seen: you are at the mailbox")
	w:Fire("MAIL_INBOX_UPDATE")
	w:Advance(600)
	w:OpenMailbox()
	eq(#ns.AuctionSales.List(), 2, "read again on another visit: the same sales")
end)

test("auction sales: sold while you were away, your list of auctions shows it", function()
	local w, ns = Sales()
	w:EllesmereMinimap()
	Auctions(w, { Charm(1) })
	ok(Icon(ns):IsShown(), "new")
	eq(ns.AuctionSales.List()[1].price, 125000)
	Auctions(w, { Charm(1) })
	eq(#ns.AuctionSales.List(), 1, "once")
	w:SellAuction(7, "Zandalarian Hero Charm")
	eq(#ns.AuctionSales.List(), 1, "and the news of it too")
end)

test("auction sales: after posting, your auctions are asked for once, at the auction house", function()
	local w, ns = Sales()
	w:Fire("AUCTION_HOUSE_AUCTION_CREATED", 1)
	w:Advance(3)
	eq(w.ownedQueries, 0, "not away from the auction house")
	w:Fire("AUCTION_HOUSE_SHOW")
	for id = 1, 3 do
		w:Fire("AUCTION_HOUSE_AUCTION_CREATED", id)
		w:Advance(0.5)
	end
	w.ownedAuctions = { Charm() }
	w:Advance(3)
	eq(w.ownedQueries, 1, "once the posts are over")
	w:SellAuction(7, "Zandalarian Hero Charm")
	eq(ns.AuctionSales.List()[1].price, 125000, "the new auction's price known")
	w:Fire("AUCTION_HOUSE_CLOSED")
end)

test("auction sales: a week of sales is kept; older ones go", function()
	local w, ns = Sales({ guid = "Player-1-0000000A" }, {
		auctionSales = {
			["Player-1-0000000A"] = {
				sales = {
					{ at = 0, name = "Ancient", price = 1 },
					{ name = "No time" },
				},
				auctions = { [5] = { name = "Old", at = 0 }, bad = {} },
			},
			[3] = {},
		},
	})
	local saved = w.env.TimmyUIDB.auctionSales
	ok(saved[3] == nil, "a bad key goes")
	eq(#ns.AuctionSales.List(), 0, "8 days old: gone")
	local auctions = saved["Player-1-0000000A"].auctions
	auctions[5] = { name = "Old", at = w.env.time() - 4 * 86400 }
	auctions[6] = { name = "Recent", at = w.env.time() - 2 * 86400 }
	w:SellAuction(1, "Fresh")
	eq(#ns.AuctionSales.List(), 1)
	ok(auctions[5] == nil, "auctions not seen for 3 days go")
	ok(auctions[6] ~= nil, "a 2-day-old one stays (it may still sell)")
	w:Advance(7 * 86400 + 60, 3600)
	eq(#ns.AuctionSales.List(), 0, "a week later")
	ns.Profiles.Forget("Player-1-0000000A")
	ok(saved["Player-1-0000000A"] ~= nil, "not your own character")
	saved["Player-1-0000000B"] = { sales = {}, auctions = {} }
	ns.Profiles.Forget("Player-1-0000000B")
	ok(saved["Player-1-0000000B"] == nil, "another character forgotten: its sales go")
end)

test("auction sales: off, nothing is recorded and no icon shows", function()
	local w, ns = load()
	w:EllesmereMinimap({ mail = true })
	Auctions(w, { Charm() })
	w:SellAuction(7, "Zandalarian Hero Charm")
	ok(not Icon(ns) or not Icon(ns):IsShown())
	eq(#ns.AuctionSales.List(), 0)
	ns.Set("ahSales", true)
	ok(not Icon(ns) or not Icon(ns):IsShown(), "nothing new")
	eq(#w.errors, 0)
end)

test("auction sales: with the game's own minimap, the icon goes before the mail icon", function()
	local w, ns = Sales()
	w:SellAuction(7, "Zandalarian Hero Charm")
	local indicators = w.env.MinimapCluster.IndicatorFrame
	local icon = Icon(ns)
	eq(icon:GetParent(), indicators)
	indicators.MailFrame:Show()
	indicators:Layout()
	same(indicators.order, { icon, indicators.MailFrame })
	w:OpenMailbox()
	same(indicators.order, { indicators.MailFrame }, "gone after the mailbox")
end)

test("auction sales: EllesmereUI's icons in no row: under the calendar", function()
	local w, ns = Sales()
	local eui = w:EllesmereMinimap({ tracking = false })
	w:SellAuction(7, "Zandalarian Hero Charm")
	local icon = Icon(ns)
	same({ icon.points[1][1], icon.points[1][2], icon.points[1][3] }, { "TOP", eui._gameTime, "BOTTOM" })
end)

test("auction sales: Preview shows the icon for a moment; the setting and the wizard", function()
	local w, ns = Sales()
	w:EllesmereMinimap()
	PageButton(w, "mail", "Test"):Click()
	ok(Icon(ns):IsShown(), "shown")
	local from = #w.tooltip + 1
	w:Hover(Icon(ns))
	eq(Lines(w, from)[2][2], "No sales in the last 7 days.")
	w:Hover(nil)
	w:Advance(21)
	ok(not Icon(ns):IsShown(), "gone after the moment")
	local toggle = Option(w, "mail", "ahSales")
	ok(toggle:GetValue())
	toggle:SetValue(false)
	w:SellAuction(7, "Zandalarian Hero Charm")
	ok(not Icon(ns):IsShown())
end)

test("auction sales: an invoice is about the sale of its item and count; not your purchases", function()
	local w, ns = Sales()
	w:EllesmereMinimap()
	Auctions(w, {
		Charm(),
		{
			auctionID = 8,
			itemLink = Link(FLASK, "Diamond Flask"),
			itemKey = { itemID = FLASK },
			quantity = 2,
			buyoutAmount = 90000,
			status = 0,
		},
		{
			auctionID = 9,
			itemLink = Link(FLASK, "Diamond Flask"),
			itemKey = { itemID = FLASK },
			quantity = 5,
			buyoutAmount = 200000,
			status = 0,
		},
	})
	w:SellAuction(7, "Zandalarian Hero Charm (1)") -- the game's words may differ from the item's name
	w:SellAuction(8, "Diamond Flask")
	w:Advance(60)
	w:SellAuction(9, "Diamond Flask")
	w.inbox = {
		{ sender = "Auction House", invoice = { item = "Diamond Flask", bid = 190000, buyer = "Ann", count = 5 } },
		{ sender = "Auction House", invoice = { item = "Zandalarian Hero Charm", bid = 125000, buyer = "Bob" } },
		{ sender = "Auction House", invoice = { kind = "buyer", item = "Black Lotus", bid = 30000, buyer = "Cid" } },
	}
	w:OpenMailbox()
	local byCount = {}
	for _, sale in ipairs(ns.AuctionSales.List()) do
		byCount[(sale.name .. sale.count)] = sale
	end
	eq(#ns.AuctionSales.List(), 3, "no sale added: the three were known, the purchase isn't one")
	eq(byCount["Diamond Flask5"].price, 190000, "the five flasks' invoice")
	eq(byCount["Diamond Flask2"].price, 90000, "not the two's")
	ok(not byCount["Diamond Flask2"].exact)
	ok(byCount["Zandalarian Hero Charm1"].exact, "the charm's, by its item's name")
end)

test("auction sales: the tooltip puts the new sales first, then the week's earlier ones", function()
	local w, ns = Sales()
	w:EllesmereMinimap()
	Auctions(w, {
		Charm(),
		{
			auctionID = 8,
			itemLink = Link(FLASK, "Diamond Flask"),
			itemKey = { itemID = FLASK },
			quantity = 1,
			buyoutAmount = 45000,
			status = 0,
		},
	})
	w:SellAuction(7, "Zandalarian Hero Charm")
	w:OpenMailbox()
	w:Advance(60)
	w:SellAuction(8, "Diamond Flask")
	local from = #w.tooltip + 1
	w:Hover(Icon(ns))
	local lines = Lines(w, from)
	eq(lines[2][2], "New since your last mailbox visit")
	ok(lines[3][2]:find("Diamond Flask", 1, true))
	eq(lines[4][2], "Earlier this week")
	ok(lines[5][2]:find("Zandalarian Hero Charm", 1, true))
	same({ lines[6][2], lines[6][3] }, { "Total this week", "17g" })
end)
