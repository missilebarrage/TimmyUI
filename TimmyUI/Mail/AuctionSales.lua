-- Mail > Auction sales: this character's auctions that sold over the last week, for the minimap's
-- Auction House icon (Mail/SalesIcon.lua). Off until switched on (/timmy > Mail); nothing is
-- recorded meanwhile.
--
-- Where they come from:
-- - The game says when one of your auctions sells, wherever you are (the "A buyer has been found
--   for your auction of ..." line in chat comes from the same news): the sale is recorded then,
--   as new. Its price is what the auction asked, read from your list of auctions the last time
--   the auction house showed it (when you or Auctionator looked at your auctions, or after you
--   posted).
-- - Your list of auctions marks those sold while you were away: recorded too, as new.
-- - The auction house's mail of a sale carries an invoice: at a mailbox, each one sets the exact
--   price of its sale, or adds the sale if it wasn't known (sold while you were offline). The
--   invoices are read without opening the mail.
-- A sale is new until you visit a mailbox, where its gold arrives; the icon shows while one is.
--
-- Saved in TimmyUIDB.auctionSales[GUID] = { sales = { { at (time()), name, link, count, price,
-- exact, new, id (the auction's ID), buyer, mailAt } }, auctions = { [auction ID] = { name, link,
-- count, buyout, bid, at } } }: a week of sales, and the auctions seen in the last 3 days (an
-- auction lasts 48 hours at most).
local _, ns = ...

local Sales = {}
ns.AuctionSales = Sales

Sales.KEEP = 7 * 86400 -- a week of sales
local AUCTION_KEEP = 3 * 86400
local MAIL_DAYS = 30 -- how long the auction house's mail stays
local SAME_MAIL = 2 * 3600 -- one invoice read on two visits: its arrival time can't differ more
local MAX_SALES = 300
local SOLD_NOTE = 4 -- Enum.AuctionHouseNotification.AuctionSold
local SOLD = 1 -- Enum.AuctionStatus.Sold
local QUERY_DELAY = 2 -- seconds after posting (Auctionator posts in bursts)

local auctionOpen = false
local queryPending = false

local function Secret(value)
	return issecretvalue ~= nil and issecretvalue(value)
end

local function Text(value)
	if Secret(value) or type(value) ~= "string" or value == "" then
		return nil
	end
	return value
end

local function Number(value)
	if Secret(value) or type(value) ~= "number" or value ~= value then
		return nil
	end
	return value
end

local function Changed()
	ns.Fire("AUCTION_SALES_CHANGED")
end

------------------------------------------------------------------------------
-- Saved data

local function CleanSale(sale)
	if type(sale) ~= "table" or not Number(sale.at) or not Text(sale.name) then
		return nil
	end
	return {
		at = sale.at,
		name = sale.name,
		link = Text(sale.link),
		count = Number(sale.count),
		price = Number(sale.price),
		exact = sale.exact == true or nil,
		new = sale.new == true or nil,
		id = Number(sale.id),
		buyer = Text(sale.buyer),
		mailAt = Number(sale.mailAt),
	}
end

--- Checks the saved sales (at ADDON_LOADED): what doesn't hold up goes.
function Sales.Load(db)
	local all = {}
	for guid, data in pairs(type(db.auctionSales) == "table" and db.auctionSales or {}) do
		if type(guid) == "string" and type(data) == "table" then
			local clean = { sales = {}, auctions = {} }
			for _, sale in ipairs(type(data.sales) == "table" and data.sales or {}) do
				clean.sales[#clean.sales + 1] = CleanSale(sale)
			end
			for id, auction in pairs(type(data.auctions) == "table" and data.auctions or {}) do
				if Number(id) and type(auction) == "table" and Text(auction.name) and Number(auction.at) then
					clean.auctions[id] = {
						name = auction.name,
						link = Text(auction.link),
						count = Number(auction.count),
						buyout = Number(auction.buyout),
						bid = Number(auction.bid),
						at = auction.at,
					}
				end
			end
			all[guid] = clean
		end
	end
	db.auctionSales = all
end

local function Me()
	local guid = UnitGUID("player")
	if Secret(guid) or type(guid) ~= "string" then
		return nil
	end
	return guid
end

local scratch

-- This character's: { sales, auctions }.
local function Data()
	local guid = Me()
	local all = ns.db.auctionSales
	local data = guid and all[guid]
	if not data then
		data = { sales = {}, auctions = {} }
		if guid then
			all[guid] = data
		else
			scratch = scratch or data
			data = scratch
		end
	end
	return data
end

-- Drops sales older than a week (and the oldest past MAX_SALES), and auctions not seen for 3 days.
local function Prune(data)
	local now = time()
	local kept = {}
	for _, sale in ipairs(data.sales) do
		if now - sale.at <= Sales.KEEP then
			kept[#kept + 1] = sale
		end
	end
	-- Newest first; sales of the same second in the order recorded (the newest is put first).
	local order = {}
	for index, sale in ipairs(kept) do
		order[sale] = index
	end
	table.sort(kept, function(a, b)
		if a.at ~= b.at then
			return a.at > b.at
		end
		return order[a] < order[b]
	end)
	for index = MAX_SALES + 1, #kept do
		kept[index] = nil
	end
	data.sales = kept
	for id, auction in pairs(data.auctions) do
		if now - auction.at > AUCTION_KEEP then
			data.auctions[id] = nil
		end
	end
end

------------------------------------------------------------------------------
-- What the icon shows

local function On()
	return ns.db ~= nil and ns.db.ahSales == true
end

--- This character's sales of the last week, newest first.
function Sales.List()
	local data = Data()
	Prune(data)
	return data.sales
end

--- Whether a sale is new (since the last visit to a mailbox).
function Sales.HasNew()
	for _, sale in ipairs(Sales.List()) do
		if sale.new then
			return true
		end
	end
	return false
end

--- A visit to a mailbox: the sales so far are no longer new.
function Sales.Seen()
	local any = false
	for _, sale in ipairs(Data().sales) do
		if sale.new then
			sale.new, any = nil, true
		end
	end
	if any then
		Changed()
	end
end

------------------------------------------------------------------------------
-- Recording

local function NameOf(link)
	return link and link:match("%[(.-)%]") or nil
end

-- The price an auction got: its buyout, or (without one) the bid it was won with.
local function AskedPrice(auction)
	return auction and (auction.buyout or auction.bid) or nil
end

--- The game says auction `id` (of `name`) sold.
function Sales.Sold(name, id)
	if not On() then
		return
	end
	local data = Data()
	id = Number(id)
	if id then
		for _, sale in ipairs(data.sales) do
			if sale.id == id then
				return -- already known (from your list of auctions)
			end
		end
	end
	local auction = id and data.auctions[id]
	-- The auction's own item name first: the mail's invoice names the item the same way.
	name = (auction and auction.name) or Text(name)
	if not name then
		return
	end
	table.insert(data.sales, 1, {
		at = time(),
		name = name,
		link = auction and auction.link,
		count = auction and auction.count,
		price = AskedPrice(auction),
		new = true,
		id = id,
	})
	Prune(data)
	Changed()
end

--- Your list of auctions, as the auction house shows it: their prices kept for their sale, and
--- those sold since you last looked recorded.
function Sales.ReadAuctions()
	if not (On() and C_AuctionHouse and C_AuctionHouse.GetOwnedAuctions) then
		return
	end
	local ok, owned = pcall(C_AuctionHouse.GetOwnedAuctions)
	if not ok or type(owned) ~= "table" then
		return
	end
	local data = Data()
	local now, changed = time(), false
	for _, info in ipairs(owned) do
		local id = type(info) == "table" and Number(info.auctionID)
		if id then
			local link = Text(info.itemLink)
			local itemID = type(info.itemKey) == "table" and Number(info.itemKey.itemID)
			local name = NameOf(link) or (itemID and Text((C_Item.GetItemInfo(itemID))))
			if name then
				local auction = {
					name = name,
					link = link,
					count = Number(info.quantity),
					buyout = Number(info.buyoutAmount),
					bid = Number(info.bidAmount),
					at = now,
				}
				data.auctions[id] = auction
				if info.status == SOLD then
					local known = false
					for _, sale in ipairs(data.sales) do
						known = known or sale.id == id
					end
					if not known then
						table.insert(data.sales, 1, {
							at = now,
							name = name,
							link = link,
							count = auction.count,
							price = AskedPrice(auction),
							new = true,
							id = id,
						})
						changed = true
					end
				end
			end
		end
	end
	Prune(data)
	if changed then
		Changed()
	end
end

-- After posting: your list of auctions asked for once the burst of posts is over, so the new
-- ones' prices are known when they sell.
local function AuctionPosted()
	if not On() or queryPending then
		return
	end
	queryPending = true
	C_Timer.After(QUERY_DELAY, function()
		queryPending = false
		if auctionOpen and C_AuctionHouse and C_AuctionHouse.QueryOwnedAuctions then
			pcall(C_AuctionHouse.QueryOwnedAuctions, {})
		end
	end)
end

-- The unconfirmed sale an invoice is about: of that item (and count, when both are known), the
-- oldest first.
local function Unconfirmed(data, name, count)
	local found
	for _, sale in ipairs(data.sales) do
		if not sale.mailAt and sale.name == name and (not sale.count or not count or sale.count == count) then
			if not found or sale.at < found.at then
				found = sale
			end
		end
	end
	return found
end

-- Whether this invoice was read on an earlier visit.
local function Confirmed(data, name, count, price, buyer, arrived)
	for _, sale in ipairs(data.sales) do
		if
			sale.mailAt
			and sale.name == name
			and sale.count == count
			and sale.price == price
			and sale.buyer == buyer
			and math.abs(sale.mailAt - arrived) <= SAME_MAIL
		then
			return true
		end
	end
	return false
end

--- At a mailbox: the auction house's invoices of your sales set their exact prices, or add the
--- sales that weren't known.
function Sales.ReadInbox()
	if not (On() and GetInboxNumItems and GetInboxInvoiceInfo) then
		return
	end
	local data = Data()
	local now, changed = time(), false
	for index = 1, GetInboxNumItems() or 0 do
		local ok, kind, item, buyer, bid, _, _, _, _, _, _, count = pcall(GetInboxInvoiceInfo, index)
		kind, item, bid = ok and Text(kind), ok and Text(item), ok and Number(bid)
		if (kind == "seller" or kind == "seller_temp_invoice") and item and bid then
			buyer, count = Text(buyer), Number(count) or 1
			local daysLeft = Number((select(7, GetInboxHeaderInfo(index)))) or MAIL_DAYS
			local arrived = now - math.max(0, MAIL_DAYS - daysLeft) * 86400
			if now - arrived <= Sales.KEEP and not Confirmed(data, item, count, bid, buyer, arrived) then
				local sale = Unconfirmed(data, item, count)
				if not sale then
					sale = { at = arrived, name = item }
					table.insert(data.sales, sale)
				end
				sale.count, sale.price, sale.exact, sale.buyer, sale.mailAt = count, bid, true, buyer, arrived
				changed = true
			end
		end
	end
	Prune(data)
	if changed then
		Changed()
	end
end

--- Forgets a character's sales (Profiles: forgetting a character).
function Sales.Forget(guid)
	ns.db.auctionSales[guid] = nil
end

function Sales.Init()
	ns.RegisterEvent("AUCTION_HOUSE_SHOW_FORMATTED_NOTIFICATION", function(note, text, id)
		if note == SOLD_NOTE then
			Sales.Sold(text, id)
		end
	end)
	ns.RegisterEvent("OWNED_AUCTIONS_UPDATED", Sales.ReadAuctions)
	ns.RegisterEvent("AUCTION_HOUSE_AUCTION_CREATED", AuctionPosted)
	ns.RegisterEvent("AUCTION_HOUSE_SHOW", function()
		auctionOpen = true
	end)
	ns.RegisterEvent("AUCTION_HOUSE_CLOSED", function()
		auctionOpen = false
	end)
	ns.RegisterEvent("MAIL_SHOW", Sales.Seen)
	ns.RegisterEvent("MAIL_INBOX_UPDATE", Sales.ReadInbox)
end
