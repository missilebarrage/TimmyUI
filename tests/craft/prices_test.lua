-- The Prices tab, the lowest of the tabs down the Professions window's right side: a page with a
-- search over every item that can be traded for Auctionator's last price, and favorites on its
-- first page.

local Professions = Harness.Professions

local LINEN, BOLT, WOOL, RUNECLOTH, BLACK_LOTUS = 2589, 2996, 2592, 14047, 13468

-- A tailor's window with Auctionator prices for a few cloths (copper) and how old they are (days).
local function Open(options)
	options = options or {}
	local configure = options.configure
	options.configure = function(world, env)
		world.items[LINEN] = { name = "Linen Cloth", classID = 7, quality = 1 }
		world.items[BOLT] = { name = "Bolt of Linen Cloth", classID = 7, quality = 1 }
		if configure then
			configure(world, env)
		end
	end
	local world, ns = Harness.Boot(options)
	world.auction[LINEN], world.auctionAge[LINEN] = 50, 0
	world.auction[BOLT], world.auctionAge[BOLT] = 200, 1
	world.auction[WOOL], world.auctionAge[WOOL] = 125, 3
	world.auction[RUNECLOTH], world.auctionAge[RUNECLOTH] = 3000, 10 -- older than 7 days: stale
	local frame = Professions.Open(world)
	return world, ns, frame
end

local function Page(ns)
	return ns.Prices.Frames()
end

-- A click on a side tab comes as a mouse-up inside it (the tabs are frames, not buttons).
local function Click(tab, button, upInside)
	tab:GetScript("OnMouseUp")(tab, button or "LeftButton", upInside ~= false)
end

local function Checked(tab)
	return tab.SelectedTexture:IsShown()
end

local function OpenPrices(ns)
	Click(Page(ns).tab)
end

-- Blizzard's pages are see-through (alpha 0) while the Prices page shows.
local function Alphas(frame)
	return { frame.CraftingPage:GetAlpha(), frame.BookPage:GetAlpha() }
end

local function Type(world, ns, text)
	local search = Page(ns).search
	search:SetText(text)
	search:GetScript("OnTextChanged")(search, true)
	world:Advance(0.3)
end

local function Rows(ns)
	return Page(ns).box.rows or {}
end

local function RowFor(ns, itemID)
	for _, row in ipairs(Rows(ns)) do
		if row.itemID == itemID then
			return row
		end
	end
	return nil
end

describe("Prices tab", function()
	it("adds a Prices tab under the profession tabs on the window's right side", function()
		local world, ns, frame = Open()
		local tab = Page(ns).tab
		expect(tab:IsShown()).toBe(true)
		expect(tab.tooltipText).toBe("Prices")
		expect(tab.Icon:GetTexture()).toBe("Interface/Icons/INV_Misc_Coin_01")
		expect(tab.fillToInterior).toBe(true)
		expect(Checked(tab)).toBe(false)
		expect(Page(ns).page:IsShown()).toBe(false)
		-- Tailoring and Cooking have tabs: it goes under Cooking's.
		local point, relativeTo, relativePoint, x, y = tab:GetPoint(1)
		expect({ point, relativeTo, relativePoint, x, y }).toEqual({
			"TOPLEFT",
			frame.rightProfessionTabs[2],
			"BOTTOMLEFT",
			0,
			-2,
		})
		expect(tab:GetNumPoints()).toBe(1)
		-- One profession left (SKILL_LINES_CHANGED refreshes the tabs), then none.
		world.professionTabs = { 197 }
		frame:RefreshRightTabs()
		expect(select(2, tab:GetPoint(1))).toBe(frame.rightProfessionTabs[1])
		world.professionTabs = {}
		frame:RefreshRightTabs()
		expect(select(2, tab:GetPoint(1))).toBe(frame.ProfessionsOverviewTab)
		expect(tab:GetNumPoints()).toBe(1)
	end)

	it("opens its page over the recipes, checked alone; a profession tab goes back", function()
		local world, ns, frame = Open()
		local tab, tailoring = Page(ns).tab, frame.rightProfessionTabs[1]
		expect(Checked(tailoring)).toBe(true)
		Click(tab, "RightButton")
		Click(tab, "LeftButton", false) -- let go outside it
		expect(Page(ns).page:IsShown()).toBe(false)
		expect(Alphas(frame)).toEqual({ 1, 1 })
		Click(tab)
		local page = Page(ns).page
		expect(page:IsShown()).toBe(true)
		expect(page:GetFrameLevel()).toBeGreaterThan(frame.CraftingPage:GetFrameLevel())
		-- Below the window's title; Blizzard's pages (and their skill bars, a strata higher than
		-- the window) see-through under it, not hidden.
		local point, relativeTo, relativePoint, x, y = page:GetPoint(1)
		expect({ point, relativeTo, relativePoint, x, y }).toEqual({ "TOPLEFT", frame, "TOPLEFT", 4, -40 })
		expect(Alphas(frame)).toEqual({ 0, 0 })
		expect(frame.CraftingPage:IsShown()).toBe(true)
		expect(Checked(tab)).toBe(true)
		expect(Checked(tailoring)).toBe(false)
		expect(Checked(frame.ProfessionsOverviewTab)).toBe(false)
		expect(world.professionCasts).toEqual({})
		Click(tailoring)
		expect(page:IsShown()).toBe(false)
		expect(Alphas(frame)).toEqual({ 1, 1 })
		expect(Checked(tab)).toBe(false)
		expect(Checked(tailoring)).toBe(true)
		expect(frame.CraftingPage:IsShown()).toBe(true)
		expect(world.professionCasts).toEqual({ 197 })
	end)

	it("opens over the professions overview too, and the overview's tab goes back", function()
		local _, ns, frame = Open()
		local tab, overview = Page(ns).tab, frame.ProfessionsOverviewTab
		Click(overview)
		expect(frame.BookPage:IsShown()).toBe(true)
		expect(tab:IsShown()).toBe(true)
		frame.BookPage:SetAlpha(0.8) -- whatever it was, it comes back
		Click(tab)
		expect(Page(ns).page:IsShown()).toBe(true)
		expect(Alphas(frame)).toEqual({ 0, 0 })
		expect(Checked(tab)).toBe(true)
		expect(Checked(overview)).toBe(false)
		Click(overview)
		expect(Page(ns).page:IsShown()).toBe(false)
		expect(Alphas(frame)).toEqual({ 1, 0.8 })
		expect(Checked(overview)).toBe(true)
		expect(Checked(tab)).toBe(false)
		expect(frame.BookPage:IsShown()).toBe(true)
	end)

	it("stays the checked tab while the window refreshes its tabs", function()
		local _, ns, frame = Open()
		OpenPrices(ns)
		frame:RefreshRightTabs()
		Click(Page(ns).tab) -- again: nothing changes
		expect(Page(ns).page:IsShown()).toBe(true)
		expect(Alphas(frame)).toEqual({ 0, 0 })
		expect(Checked(Page(ns).tab)).toBe(true)
		expect(Checked(frame.rightProfessionTabs[1])).toBe(false)
		Click(frame.rightProfessionTabs[1])
		expect(Alphas(frame)).toEqual({ 1, 1 })
	end)

	it("goes back to the recipes when a profession opens", function()
		local world, ns, frame = Open()
		OpenPrices(ns)
		Professions.Open(world)
		expect(Page(ns).page:IsShown()).toBe(false)
		expect(Alphas(frame)).toEqual({ 1, 1 })
		expect(Checked(Page(ns).tab)).toBe(false)
		expect(Checked(frame.rightProfessionTabs[1])).toBe(true)
	end)

	it("opens on the window's own pages every time", function()
		local world, ns, frame = Open()
		OpenPrices(ns)
		frame:Hide()
		expect(Page(ns).page:IsShown()).toBe(false)
		expect(Alphas(frame)).toEqual({ 1, 1 })
		expect(Checked(Page(ns).tab)).toBe(false)
		expect(Checked(frame.rightProfessionTabs[1])).toBe(true)
		Professions.Open(world)
		expect(Page(ns).page:IsShown()).toBe(false)
		expect(Page(ns).tab:IsShown()).toBe(true)
	end)

	it("hides the tab with its setting off, and in the gamepad UI", function()
		local world, ns, frame = Open()
		OpenPrices(ns)
		ns.Database.Set("pricesTab", false)
		expect(Page(ns).tab:IsShown()).toBe(false)
		expect(Page(ns).page:IsShown()).toBe(false)
		expect(Alphas(frame)).toEqual({ 1, 1 })
		expect(Checked(frame.rightProfessionTabs[1])).toBe(true)
		ns.Database.Set("pricesTab", true)
		expect(Page(ns).tab:IsShown()).toBe(true)
		frame:Hide()
		world.gamepad = true
		Professions.Open(world)
		expect(Page(ns).tab:IsShown()).toBe(false)
	end)
	it("searches every tradeable item for Auctionator's price, names starting with it first", function()
		local world, ns = Open()
		OpenPrices(ns)
		Type(world, ns, "linen")
		expect(ns.Prices.Listed()).toEqual({ LINEN, BOLT })
		expect(Page(ns).caption:GetText()).toBe("2 items")
		Type(world, ns, "CLOTH")
		expect(ns.Prices.Listed()).toEqual({ BOLT, LINEN, RUNECLOTH, WOOL })
		Type(world, ns, "l")
		expect(ns.Prices.Listed()).toEqual({})
		expect(Page(ns).caption:GetText()).toBe("Favorites")
	end)

	it("shows a match's price, how old it is, and greys stale ones", function()
		local world, ns = Open()
		OpenPrices(ns)
		Type(world, ns, "cloth")
		local linen = RowFor(ns, LINEN)
		expect(Harness.Plain(linen.Price:GetText())).toBe("50c")
		expect(linen.Age:GetText()).toBe("today")
		expect(Harness.Plain(linen.Name:GetText())).toBe("Linen Cloth")
		expect(linen.Price:GetAlpha()).toBe(1)
		expect(RowFor(ns, BOLT).Age:GetText()).toBe("1 day ago")
		expect(RowFor(ns, WOOL).Age:GetText()).toBe("3 days ago")
		local runecloth = RowFor(ns, RUNECLOTH)
		expect(Harness.Plain(runecloth.Price:GetText())).toBe("30s")
		expect(runecloth.Price:GetAlpha()).toBe(0.5)
		expect(Harness.Plain(runecloth.Name:GetText())).toBe("Runecloth")
	end)

	it("says when nothing matches, and leaves out items without an auction price", function()
		local world, ns = Open()
		OpenPrices(ns)
		Type(world, ns, "black lotus")
		expect(ns.Prices.Listed()).toEqual({})
		expect(Page(ns).empty:GetText()).toBe("No item with an auction price matches.")
		world.auction[BLACK_LOTUS] = 150000
		Type(world, ns, "black lotu")
		expect(ns.Prices.Listed()).toEqual({ BLACK_LOTUS })
		expect(Page(ns).empty:IsShown()).toBe(false)
	end)

	it("keeps favorites on the first page; the star and right-click toggle them", function()
		local world, ns = Open()
		OpenPrices(ns)
		expect(ns.Prices.Listed()).toEqual({})
		expect(Page(ns).empty:GetText()).toBe("Search for an item, then click its star to keep it here.")
		Type(world, ns, "cloth")
		local wool = RowFor(ns, WOOL)
		expect(wool.Star.Icon:GetAtlas()).toBe("auctionhouse-icon-favorite-off")
		wool.Star:GetScript("OnClick")(wool.Star)
		expect(ns.Prices.IsFavorite(WOOL)).toBe(true)
		expect(RowFor(ns, WOOL).Star.Icon:GetAtlas()).toBe("auctionhouse-icon-favorite")
		local linen = RowFor(ns, LINEN)
		linen:GetScript("OnClick")(linen, "RightButton")
		local menu = world.menus[#world.menus]
		expect(menu.entries[1].text).toBe("Add to favorites")
		menu.entries[1].callback()
		Type(world, ns, "")
		expect(ns.Prices.Listed()).toEqual({ LINEN, WOOL })
		expect(Page(ns).caption:GetText()).toBe("Favorites")
		local row = RowFor(ns, WOOL)
		row:GetScript("OnClick")(row, "RightButton")
		menu = world.menus[#world.menus]
		expect(menu.entries[1].text).toBe("Remove from favorites")
		menu.entries[1].callback()
		local confirm = Page(ns).confirm
		expect(confirm.frame:IsShown()).toBe(true) -- its price history would go: it asks first
		confirm.remove:GetScript("OnClick")(confirm.remove)
		expect(ns.Prices.Listed()).toEqual({ LINEN })
	end)

	it("remembers favorites across sessions", function()
		local world, ns = Open()
		ns.Prices.SetFavorite(BOLT, true)
		local next = Harness.Restart(world)
		expect(next.ns.Prices.IsFavorite(BOLT)).toBe(true)
	end)

	it("links an item with shift-click", function()
		local world, ns = Open()
		OpenPrices(ns)
		Type(world, ns, "linen")
		world.modifiers.shift = true
		world.chatOpen = true
		local row = RowFor(ns, LINEN)
		row:GetScript("OnClick")(row, "LeftButton")
		expect(#world.linksInserted).toBe(1)
		expect(world.linksInserted[1]).toMatch("Linen Cloth")
	end)

	it("follows Auctionator's new scans", function()
		local world, ns = Open()
		OpenPrices(ns)
		Type(world, ns, "linen")
		world.auction[LINEN] = 75
		Harness.Addons.ScanFinished(world)
		world:Advance(3)
		expect(Harness.Plain(RowFor(ns, LINEN).Price:GetText())).toBe("75c")
	end)

	it("asks for Auctionator when it isn't installed", function()
		local world, ns = Open({ auctionator = false })
		OpenPrices(ns)
		Type(world, ns, "linen")
		expect(ns.Prices.Listed()).toEqual({})
		expect(Page(ns).empty:GetText()).toBe("Install Auctionator and scan the auction house to see prices here.")
	end)

	it("reads the item index once, the first time it searches", function()
		local world, ns = Open()
		expect(type(ns.ITEM_INDEX)).toBe("string")
		OpenPrices(ns)
		Type(world, ns, "linen")
		expect(ns.ITEM_INDEX).toBeNil()
		Type(world, ns, "bolt")
		expect(ns.Prices.Listed()).toEqual({ BOLT })
	end)

	it("lists at most 200 matches and says how many there were", function()
		local world, ns = Open({
			configure = function()
				-- An index of 250 "Test Cloth N" items, all with prices.
			end,
		})
		local lines = {}
		for id = 900001, 900250 do
			lines[#lines + 1] = id .. "\tSample Cloth " .. id
			world.auction[id] = 10
		end
		ns.ITEM_INDEX = table.concat(lines, "\n") .. "\n"
		local search = ns.Prices.Search("sample")
		expect(#search).toBe(200)
		OpenPrices(ns)
		Type(world, ns, "sample")
		expect(Page(ns).caption:GetText()).toBe("200 of 250 items: type more to narrow it down")
	end)
end)

local HOUSE = "Realm Alliance" -- the test character's realm and faction
local DAY = 86400

-- The saved days of item `itemID` at `house` (this one unless given): { [day] = copper }.
local function Saved(world, itemID, house)
	local history = world.env.TimmyUIDB.craft.prices.history or {}
	return (history[house or HOUSE] or {})[itemID]
end

local function Day(ns, offset)
	return ns.PriceHistory.Today() + (offset or 0)
end

-- Auctionator scans: item `itemID` at `price`, seen today; its update reaches TimmyUI 2 s later.
local function Scan(world, itemID, price)
	world.auction[itemID], world.auctionAge[itemID] = price, 0
	Harness.Addons.ScanFinished(world)
	world:Advance(3)
end

-- A day goes by: what Auctionator saw is a day older.
local function NextDay(world)
	for itemID, age in pairs(world.auctionAge) do
		world.auctionAge[itemID] = age + 1
	end
	world:Advance(DAY)
end

describe("Price history", function()
	it("keeps each favorite's price under the day Auctionator saw it", function()
		local world, ns = Open()
		ns.Prices.SetFavorite(LINEN, true) -- seen today
		ns.Prices.SetFavorite(BOLT, true) -- seen yesterday
		expect(Saved(world, LINEN)).toEqual({ [Day(ns)] = 50 })
		expect(Saved(world, BOLT)).toEqual({ [Day(ns, -1)] = 200 })
		expect(Saved(world, WOOL)).toBeNil()
	end)

	it("adds a day for each day's scan; a day keeps its last price", function()
		local world, ns = Open()
		ns.Prices.SetFavorite(LINEN, true)
		local first = Day(ns)
		Scan(world, LINEN, 45)
		expect(Saved(world, LINEN)).toEqual({ [first] = 45 })
		NextDay(world)
		Scan(world, LINEN, 60)
		expect(Saved(world, LINEN)).toEqual({ [first] = 45, [first + 1] = 60 })
	end)

	it("keeps the last 30 days", function()
		local world, ns = Open()
		ns.Prices.SetFavorite(LINEN, true)
		local first = Day(ns)
		for day = 1, 31 do
			NextDay(world)
			Scan(world, LINEN, 50 + day)
		end
		local days = Saved(world, LINEN)
		local count = 0
		for _ in pairs(days) do
			count = count + 1
		end
		expect(count).toBe(30)
		expect(days[first + 1]).toBeNil()
		expect(days[first + 2]).toBe(52)
		expect(days[first + 31]).toBe(81)
	end)

	it("leaves out prices Auctionator saw more than 30 days ago", function()
		local world, ns = Open()
		world.auctionAge[RUNECLOTH] = 30
		ns.Prices.SetFavorite(RUNECLOTH, true)
		expect(Saved(world, RUNECLOTH)).toBeNil()
		world.auctionAge[RUNECLOTH] = 29
		ns.Prices.SetFavorite(RUNECLOTH, true)
		expect(Saved(world, RUNECLOTH)).toEqual({ [Day(ns, -29)] = 3000 })
	end)

	it("only for favorites: one that stops being one loses its history", function()
		local world, ns = Open()
		ns.Prices.SetFavorite(LINEN, true)
		ns.Prices.SetFavorite(BOLT, true)
		ns.Prices.SetFavorite(LINEN, false)
		expect(Saved(world, LINEN)).toBeNil()
		expect(ns.PriceHistory.Has(LINEN)).toBe(false)
		expect(ns.PriceHistory.Has(BOLT)).toBe(true, "the others' stay")
		NextDay(world)
		Scan(world, LINEN, 70)
		expect(Saved(world, LINEN)).toBeNil("no longer kept")
		ns.Prices.SetFavorite(BOLT, false)
		expect(world.env.TimmyUIDB.craft.prices.history).toEqual({}) -- nothing left to keep
	end)

	-- WoW Forever: realm names are regional, the realm name the game gives is the instance you
	-- landed on (it changes between logins) or nothing at all, and the auction house is one for
	-- each ruleset (PvP, PvE...) and faction.
	local function Forever(world, env, realm)
		env.RegionalUniqueNamesEnabled = function()
			return true
		end
		world.gameRules = { [201] = true } -- the PvP ruleset
		world.player.realm = realm
	end

	it("on WoW Forever, keeps one history for the ruleset and faction, whatever the realm name says", function()
		local world, ns = Open({
			configure = function(world, env)
				Forever(world, env, "")
			end,
		})
		ns.Prices.SetFavorite(LINEN, true)
		expect(Saved(world, LINEN, "PvP Alliance")).toEqual({ [Day(ns)] = 50 })
		NextDay(world)
		world.player.realm = "CAMWOW US2 Realm 4 PvP"
		Scan(world, LINEN, 60)
		expect(Saved(world, LINEN, "PvP Alliance")).toEqual({ [Day(ns, -1)] = 50, [Day(ns)] = 60 })
		expect(#ns.PriceHistory.Days(LINEN)).toBe(2)
		world.gameRules = {}
		expect(ns.PriceHistory.Days(LINEN)).toEqual({}, "a PvE realm's auction house is another")
		Scan(world, LINEN, 70)
		expect(Saved(world, LINEN, "PvE Alliance")).toEqual({ [Day(ns)] = 70 })
	end)

	it("without a realm name outside WoW Forever, keeps nothing (and doesn't fail)", function()
		local world, ns = Open()
		world.player.realm = ""
		ns.Prices.SetFavorite(LINEN, true)
		expect(world.env.TimmyUIDB.craft.prices.history).toBeNil()
		expect(ns.PriceHistory.Days(LINEN)).toEqual({})
	end)

	it("keeps each auction house's apart: your realm and faction", function()
		local world, ns = Open()
		ns.Prices.SetFavorite(LINEN, true)
		world.player.faction = "Horde"
		Scan(world, LINEN, 90)
		expect(Saved(world, LINEN)).toEqual({ [Day(ns)] = 50 })
		expect(Saved(world, LINEN, "Realm Horde")).toEqual({ [Day(ns)] = 90 })
		expect(ns.PriceHistory.Days(LINEN)).toEqual({ { day = Day(ns), price = 90 } })
	end)

	it("shows the last 30 days under the item's tooltip on the Prices tab", function()
		local world, ns = Open()
		ns.Prices.SetFavorite(LINEN, true)
		NextDay(world)
		Scan(world, LINEN, 71) -- 50 and 71: an average of 60.5, shown as 61
		OpenPrices(ns)
		local tooltip = world.env.GameTooltip
		local function Hover(itemID)
			local row = RowFor(ns, itemID)
			row:GetScript("OnEnter")(row)
			for _, entry in ipairs(world.tooltipPostCalls) do
				entry.fn(tooltip, {})
			end
			local lines = {}
			for index, line in ipairs(tooltip.lines or {}) do
				lines[index] = Harness.Plain(line[1])
					.. (line[2] ~= nil and type(line[2]) == "string" and (" | " .. Harness.Plain(line[2])) or "")
			end
			return lines
		end
		expect(Hover(LINEN)).toEqual({
			" ",
			"Last 30 days",
			"Lowest | 50c",
			"Average | 61c",
			"Highest | 71c",
			"A price on 2 days",
		})
		Type(world, ns, "bolt")
		expect(Hover(BOLT)).toEqual({}, "no history: nothing added")
	end)

	it("remembers the history across sessions", function()
		local world, ns = Open()
		ns.Prices.SetFavorite(LINEN, true)
		local today = Day(ns)
		local next = Harness.Restart(world)
		expect(next.ns.PriceHistory.Days(LINEN)).toEqual({ { day = today, price = 50 } })
	end)
end)

describe("Price detail", function()
	local function Detail(ns)
		return Page(ns).detail
	end

	local function ClickRow(ns, itemID, button)
		local row = RowFor(ns, itemID)
		row:GetScript("OnClick")(row, button or "LeftButton")
	end

	-- The chart's days that have a point (1 is 29 days ago, 30 today).
	local function Points(ns)
		local list = {}
		for index, slot in ipairs(Detail(ns).slots) do
			if slot.dot:IsShown() then
				list[#list + 1] = index
			end
		end
		return list
	end

	-- Where day `index`'s point is on the chart: x, y from its bottom left.
	local function Where(ns, index)
		local _, _, _, x, y = Detail(ns).slots[index].dot:GetPoint(1)
		return x, y
	end

	-- The line's pieces that show: { from x, from y, to x, to y }.
	local function Line(ns)
		local pieces = {}
		for _, segment in ipairs(Detail(ns).segments) do
			if segment:IsShown() then
				local _, _, x1, y1 = segment:GetStartPoint()
				local _, _, x2, y2 = segment:GetEndPoint()
				pieces[#pieces + 1] = { x1, y1, x2, y2 }
			end
		end
		return pieces
	end

	-- What the tooltip shows when you point at a slot or the item, without colour codes.
	local function Point(world, frame)
		frame:GetScript("OnEnter")(frame)
		local lines = {}
		for index, line in ipairs(world.env.GameTooltip.lines or {}) do
			lines[index] = Harness.Plain(line[1])
		end
		if world.env.GameTooltip.text then
			table.insert(lines, 1, Harness.Plain(world.env.GameTooltip.text))
		end
		frame:GetScript("OnLeave")(frame)
		return lines
	end

	-- The days under the chart: "date | how long ago | price", newest first.
	local function DayRows(ns)
		local rows = {}
		for index, row in ipairs(Detail(ns).days.rows or {}) do
			rows[index] = row.Date:GetText()
				.. " | "
				.. row.Ago:GetText()
				.. " | "
				.. Harness.Plain(row.Price:GetText())
		end
		return rows
	end

	-- Linen Cloth starred on Monday Sep 21 at 50c, then scanned at 71c and 60c on the next two days.
	local function ThreeDays()
		local world, ns = Open()
		ns.Prices.SetFavorite(LINEN, true)
		NextDay(world)
		Scan(world, LINEN, 71)
		NextDay(world)
		Scan(world, LINEN, 60)
		OpenPrices(ns)
		return world, ns
	end

	it("a click on a row opens the item's page over the list; Back returns to the list as it was", function()
		local world, ns = Open()
		ns.Prices.SetFavorite(LINEN, true)
		OpenPrices(ns)
		Type(world, ns, "cloth")
		ClickRow(ns, LINEN)
		local detail = Detail(ns)
		expect(detail.frame:IsShown()).toBe(true)
		expect(ns.PriceDetail.Item()).toBe(LINEN)
		expect(Page(ns).search:IsShown()).toBe(false)
		expect(Page(ns).box:IsShown()).toBe(false)
		expect(Harness.Plain(detail.name:GetText())).toBe("Linen Cloth")
		expect(Harness.Plain(detail.price:GetText())).toBe("50c · today")
		detail.back:GetScript("OnClick")(detail.back)
		expect(detail.frame:IsShown()).toBe(false)
		expect(ns.PriceDetail.Item()).toBeNil()
		expect(Page(ns).search:IsShown()).toBe(true)
		expect(Page(ns).box:IsShown()).toBe(true)
		expect(Page(ns).search:GetText()).toBe("cloth")
		expect(ns.Prices.Listed()).toEqual({ BOLT, LINEN, RUNECLOTH, WOOL })
		expect(Page(ns).box.retainedScroll).toBe(true)
	end)

	it("Shift-click still links the item, and right-click still opens its menu", function()
		local world, ns = Open()
		OpenPrices(ns)
		Type(world, ns, "linen")
		world.modifiers.shift = true
		world.chatOpen = true
		ClickRow(ns, LINEN)
		expect(#world.linksInserted).toBe(1)
		expect(ns.PriceDetail.Item()).toBeNil()
		world.modifiers.shift = false
		local menus = #world.menus
		ClickRow(ns, LINEN, "RightButton")
		expect(#world.menus).toBe(menus + 1)
		expect(ns.PriceDetail.Item()).toBeNil()
	end)

	it("charts the last 30 days as a line: a point on each day with a price, today at the right", function()
		local world, ns = ThreeDays()
		ClickRow(ns, LINEN)
		local detail = Detail(ns)
		expect(Points(ns)).toEqual({ 28, 29, 30 })
		local x28, y28 = Where(ns, 28)
		local x29, y29 = Where(ns, 29)
		local x30, y30 = Where(ns, 30)
		expect(y29 > y30 and y30 > y28).toBe(true) -- 71 > 60 > 50
		expect(y28 > 0).toBe(true)
		expect({ x28, x29, x30 }).toEqual({ 27.5 * 18, 28.5 * 18, 29.5 * 18 }, "in the middle of their day")
		expect(Line(ns)).toEqual({ { x28, y28, x29, y29 }, { x29, y29, x30, y30 } }, "joined in order")
		expect(detail.segments[1]:GetThickness()).toBe(2)
		expect(Harness.Plain(detail.highLabel:GetText())).toBe("71c")
		expect(Harness.Plain(detail.lowLabel:GetText())).toBe("50c")
		expect(detail.empty:IsShown()).toBe(false)
		expect(Point(world, detail.slots[30])).toEqual({ "Wed, Sep 23", "today", "60c" })
		expect(Point(world, detail.slots[29])).toEqual({ "Tue, Sep 22", "1 day ago", "71c" })
		expect(Point(world, detail.slots[1])).toEqual({ "Tue, Aug 25", "29 days ago", "No price" })
	end)

	it("a day pointed at: a guide down through it and its point larger, until the pointer leaves", function()
		local _, ns = ThreeDays()
		ClickRow(ns, LINEN)
		local detail = Detail(ns)
		local slot = detail.slots[29]
		expect(detail.guide:IsShown()).toBe(false)
		slot:GetScript("OnEnter")(slot)
		expect(detail.guide:IsShown()).toBe(true)
		expect(select(2, detail.guide:GetPoint(1))).toBe(slot)
		expect(slot.dot:GetWidth()).toBe(10)
		slot:GetScript("OnLeave")(slot)
		expect(detail.guide:IsShown()).toBe(false)
		expect(slot.dot:GetWidth()).toBe(6)
		local blank = detail.slots[5]
		blank:GetScript("OnEnter")(blank)
		expect(detail.guide:IsShown()).toBe(true, "a day without a price too")
		expect(blank.dot:IsShown()).toBe(false)
		blank:GetScript("OnLeave")(blank)
	end)

	it("days without a price between two that had one: the line goes straight over them", function()
		local world, ns = Open()
		ns.Prices.SetFavorite(LINEN, true)
		NextDay(world)
		NextDay(world)
		NextDay(world)
		Scan(world, LINEN, 80)
		OpenPrices(ns)
		ClickRow(ns, LINEN)
		expect(Points(ns)).toEqual({ 27, 30 })
		local x27, y27 = Where(ns, 27)
		local x30, y30 = Where(ns, 30)
		expect(Line(ns)).toEqual({ { x27, y27, x30, y30 } })
	end)

	it("its lowest, average and highest, and the days, newest first", function()
		local _, ns = ThreeDays()
		ClickRow(ns, LINEN)
		local detail = Detail(ns)
		expect(Harness.Plain(detail.stats:GetText())).toBe(
			"Lowest 50c     Average 60c     Highest 71c     A price on 3 days"
		)
		expect(DayRows(ns)).toEqual({
			"Wed, Sep 23 | today | 60c",
			"Tue, Sep 22 | 1 day ago | 71c",
			"Mon, Sep 21 | 2 days ago | 50c",
		})
		expect(detail.hint:GetText()).toBe("")
	end)

	it("an item that isn't a favorite says to star it; its star starts its history", function()
		local world, ns = Open()
		OpenPrices(ns)
		Type(world, ns, "bolt")
		ClickRow(ns, BOLT)
		local detail = Detail(ns)
		expect(detail.hint:GetText()).toBe("Star it to keep its price for the next 30 days.")
		expect(detail.empty:IsShown()).toBe(true)
		expect(Points(ns)).toEqual({})
		expect(Line(ns)).toEqual({})
		expect(detail.star.Icon:GetAtlas()).toBe("auctionhouse-icon-favorite-off")
		detail.star:GetScript("OnClick")(detail.star)
		expect(ns.Prices.IsFavorite(BOLT)).toBe(true)
		expect(detail.star.Icon:GetAtlas()).toBe("auctionhouse-icon-favorite")
		expect(Points(ns)).toEqual({ 29 }, "Auctionator saw it yesterday")
		expect(Line(ns)).toEqual({}, "one point: no line yet")
		expect(detail.hint:GetText()).toBe("")
		expect(ns.PriceDetail.Item()).toBe(BOLT, "still on its page")
	end)

	it("follows Auctionator's scans while it shows", function()
		local world, ns = ThreeDays()
		ClickRow(ns, LINEN)
		Scan(world, LINEN, 80)
		local detail = Detail(ns)
		expect(Harness.Plain(detail.price:GetText())).toBe("80c · today")
		expect(Harness.Plain(detail.highLabel:GetText())).toBe("80c")
		expect(DayRows(ns)[1]).toBe("Wed, Sep 23 | today | 80c")
	end)

	it("opens on the list again after you leave the tab or close the window", function()
		local world, ns, frame = Open()
		ns.Prices.SetFavorite(LINEN, true)
		OpenPrices(ns)
		ClickRow(ns, LINEN)
		frame:Hide()
		Professions.Open(world)
		OpenPrices(ns)
		expect(ns.PriceDetail.Item()).toBeNil()
		expect(Detail(ns).frame:IsShown()).toBe(false)
		expect(Page(ns).search:IsShown()).toBe(true)
		expect(ns.Prices.Listed()).toEqual({ LINEN })
	end)
end)

describe("Unstarring", function()
	local function Confirm(ns)
		return Page(ns).confirm
	end

	local function ClickStar(ns, itemID)
		local star = RowFor(ns, itemID).Star
		star:GetScript("OnClick")(star)
	end

	it("asks before an item with a price history goes, saying the history goes too", function()
		local _, ns = Open()
		ns.Prices.SetFavorite(LINEN, true)
		OpenPrices(ns)
		ClickStar(ns, LINEN)
		local confirm = Confirm(ns)
		expect(confirm.frame:IsShown()).toBe(true)
		expect(Harness.Plain(confirm.text:GetText())).toBe(
			"Removing Linen Cloth from your favorites also deletes the price history saved for it on this computer."
		)
		expect(ns.Prices.IsFavorite(LINEN)).toBe(true, "not yet")
		confirm.cancel:GetScript("OnClick")(confirm.cancel)
		expect(confirm.frame:IsShown()).toBe(false)
		expect(ns.Prices.IsFavorite(LINEN)).toBe(true)
		expect(ns.PriceHistory.Has(LINEN)).toBe(true, "Cancel keeps it all")
		ClickStar(ns, LINEN)
		confirm.remove:GetScript("OnClick")(confirm.remove)
		expect(confirm.frame:IsShown()).toBe(false)
		expect(ns.Prices.IsFavorite(LINEN)).toBe(false)
		expect(ns.PriceHistory.Has(LINEN)).toBe(false)
		expect(ns.Prices.Listed()).toEqual({})
	end)

	it("with no price history saved, nothing to ask", function()
		local _, ns = Open()
		ns.Prices.SetFavorite(BLACK_LOTUS, true) -- no auction price: nothing kept
		expect(ns.PriceHistory.Has(BLACK_LOTUS)).toBe(false)
		OpenPrices(ns)
		ClickStar(ns, BLACK_LOTUS)
		expect(Confirm(ns).frame:IsShown()).toBe(false)
		expect(ns.Prices.IsFavorite(BLACK_LOTUS)).toBe(false)
	end)

	it("the item's page asks too, and shows it unstarred after", function()
		local _, ns = Open()
		ns.Prices.SetFavorite(LINEN, true)
		OpenPrices(ns)
		local row = RowFor(ns, LINEN)
		row:GetScript("OnClick")(row, "LeftButton")
		local detail = Page(ns).detail
		detail.star:GetScript("OnClick")(detail.star)
		local confirm = Confirm(ns)
		expect(confirm.frame:IsShown()).toBe(true)
		expect(confirm.frame:GetFrameLevel()).toBeGreaterThan(detail.frame:GetFrameLevel())
		confirm.remove:GetScript("OnClick")(confirm.remove)
		expect(ns.PriceDetail.Item()).toBe(LINEN, "still on its page")
		expect(detail.star.Icon:GetAtlas()).toBe("auctionhouse-icon-favorite-off")
		expect(detail.hint:GetText()).toBe("Star it to keep its price for the next 30 days.")
		expect(detail.empty:IsShown()).toBe(true)
	end)

	it("a click beside the question, leaving the tab or closing the window answers no", function()
		local world, ns, frame = Open()
		ns.Prices.SetFavorite(LINEN, true)
		OpenPrices(ns)
		ClickStar(ns, LINEN)
		local confirm = Confirm(ns)
		confirm.frame:GetScript("OnMouseDown")(confirm.frame, "LeftButton")
		expect(confirm.frame:IsShown()).toBe(false)
		ClickStar(ns, LINEN)
		frame:Hide()
		Professions.Open(world)
		OpenPrices(ns)
		expect(confirm.frame:IsShown()).toBe(false)
		expect(ns.Prices.IsFavorite(LINEN)).toBe(true)
		expect(ns.PriceHistory.Has(LINEN)).toBe(true)
	end)

	it("asks for a history at another auction house too, and Remove deletes it at every one", function()
		local world, ns = Open()
		world.player.faction = "Horde"
		ns.Prices.SetFavorite(LINEN, true) -- kept for the Horde's auction house only
		world.player.faction = "Alliance"
		expect(Saved(world, LINEN)).toBeNil()
		OpenPrices(ns)
		ClickStar(ns, LINEN)
		local confirm = Confirm(ns)
		expect(confirm.frame:IsShown()).toBe(true)
		confirm.cancel:GetScript("OnClick")(confirm.cancel)
		Scan(world, LINEN, 90)
		expect(Saved(world, LINEN)).toEqual({ [Day(ns)] = 90 })
		ClickStar(ns, LINEN)
		confirm.remove:GetScript("OnClick")(confirm.remove)
		expect(Saved(world, LINEN)).toBeNil()
		expect(Saved(world, LINEN, "Realm Horde")).toBeNil()
		expect(world.env.TimmyUIDB.craft.prices.history).toEqual({})
	end)
end)

describe("Auction house favorites", function()
	local function Said(world, text)
		for _, line in ipairs(world.printed) do
			if line:find(text, 1, true) then
				return true
			end
		end
		return false
	end

	local function AH(world)
		local ids = {}
		for id in pairs(world.ahFavorites) do
			ids[#ids + 1] = id
		end
		table.sort(ids)
		return ids
	end

	local function Mine(ns)
		local ids = {}
		for id in pairs(ns.Database.Section("prices").favorites or {}) do
			ids[#ids + 1] = id
		end
		table.sort(ids)
		return ids
	end

	it("the first time the auction house opens, the two lists merge", function()
		local world, ns = Open()
		ns.Prices.SetFavorite(LINEN, true)
		world.ahFavorites[WOOL] = true
		world.ahListed[WOOL] = 20
		world:OpenAuctionHouse()
		expect(Mine(ns)).toEqual({ LINEN, WOOL })
		expect(AH(world)).toEqual({ LINEN, WOOL })
		expect(Saved(world, WOOL)).toEqual({ [Day(ns, -3)] = 125 }, "a new favorite's price is kept at once")
	end)

	it(
		"a star clicked in the auction house stars the item on the Prices tab at once; unstarred keeps its days",
		function()
			local world, ns = Open()
			world:OpenAuctionHouse()
			world:StarInAuctionHouse(BOLT, true)
			expect(ns.Prices.IsFavorite(BOLT)).toBe(true)
			expect(world.ahCalls).toBe(1, "your click only: nothing told back")
			ns.Prices.SetFavorite(WOOL, true) -- and a star on the Prices tab still goes there
			world:Advance(0.2)
			expect(world.ahFavorites[WOOL]).toBe(true)
			ns.Prices.SetFavorite(WOOL, false)
			expect(Saved(world, BOLT)).toEqual({ [Day(ns, -1)] = 200 })
			world:StarInAuctionHouse(BOLT, false)
			expect(ns.Prices.IsFavorite(BOLT)).toBe(false)
			expect(Saved(world, BOLT)).toEqual({ [Day(ns, -1)] = 200 }, "the auction house can't ask: the days stay")
		end
	)

	it("a star on the Prices tab reaches the auction house at once while it is open, else as it opens", function()
		local world, ns = Open()
		ns.Prices.SetFavorite(BOLT, true) -- closed: the game isn't listening
		expect(AH(world)).toEqual({})
		world:OpenAuctionHouse()
		expect(AH(world)).toEqual({ BOLT })
		ns.Prices.SetFavorite(WOOL, true)
		world:Advance(0.2)
		expect(AH(world)).toEqual({ WOOL, BOLT }, "at once while open")
		world:CloseAuctionHouse()
		ns.Prices.SetFavorite(BOLT, false)
		expect(AH(world)).toEqual({ WOOL, BOLT }, "not yet")
		world:OpenAuctionHouse()
		expect(AH(world)).toEqual({ WOOL }, "unstarred there too")
		expect(Mine(ns)).toEqual({ WOOL })
	end)

	it("unstarred in the auction house while TimmyUI wasn't there: the Prices tab follows as it opens", function()
		local world, ns = Open()
		ns.Prices.SetFavorite(LINEN, true)
		world:OpenAuctionHouse()
		world:CloseAuctionHouse()
		world.ahFavorites[LINEN] = nil -- another time, without TimmyUI
		world:OpenAuctionHouse()
		expect(Mine(ns)).toEqual({})
		expect(Saved(world, LINEN)).toEqual({ [Day(ns)] = 50 }, "its days stay")
	end)

	it("a starred item the favorites search doesn't list (none on sale) joins once another search shows it", function()
		local world, ns = Open()
		world.ahFavorites[RUNECLOTH] = true -- starred, none on sale
		world:OpenAuctionHouse()
		expect(Mine(ns)).toEqual({})
		world.ahBrowse = { WOOL, RUNECLOTH }
		world.env.C_AuctionHouse.SendBrowseQuery({})
		world:Advance(0.2)
		expect(Mine(ns)).toEqual({ RUNECLOTH }, "only the starred one")
	end)

	it("the auction house's favorites full: the Prices tab keeps its own star and says so once", function()
		local world, ns = Open()
		world.ahMax = 1
		world.ahFavorites[WOOL] = true
		world.ahListed[WOOL] = 5
		ns.Prices.SetFavorite(LINEN, true)
		ns.Prices.SetFavorite(BOLT, true)
		world:OpenAuctionHouse()
		expect(Mine(ns)).toEqual({ LINEN, WOOL, BOLT })
		expect(AH(world)).toEqual({ WOOL })
		expect(Said(world, "The auction house's favorites are full")).toBe(true)
		local count = #world.printed
		world:CloseAuctionHouse()
		world:OpenAuctionHouse()
		expect(#world.printed).toBe(count, "once")
		expect(Mine(ns)).toEqual({ LINEN, WOOL, BOLT }, "still starred on the tab")
		world.ahMax = 10 -- room made
		world:CloseAuctionHouse()
		world:OpenAuctionHouse()
		expect(AH(world)).toEqual({ LINEN, WOOL, BOLT }, "they go there once there's room")
	end)

	it("with the Prices tab off, nothing is synced; switched on in the auction house, they merge", function()
		local world, ns = Open()
		ns.Database.Set("pricesTab", false)
		ns.Prices.SetFavorite(LINEN, true)
		world.ahFavorites[WOOL] = true
		world.ahListed[WOOL] = 5
		world:OpenAuctionHouse()
		world:StarInAuctionHouse(BOLT, true)
		expect(Mine(ns)).toEqual({ LINEN })
		expect(AH(world)).toEqual({ WOOL, BOLT })
		ns.Database.Set("pricesTab", true)
		world:Advance(0.2)
		expect(AH(world)).toEqual({ LINEN, WOOL, BOLT })
		expect(Mine(ns)).toEqual({ LINEN }, "the search had come already: the rest joins at the next one")
		world.env.C_AuctionHouse.SearchForFavorites({})
		world:Advance(0.2)
		expect(Mine(ns)).toEqual({ LINEN, WOOL }, "listed ones")
	end)
end)
