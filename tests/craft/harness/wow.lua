-- Fake WoW client: a table-driven "world" (clock, timers, events, player, settings...) plus the
-- game API functions the addon calls, installed into a sandbox environment. Professions and
-- third-party addons are added by professions.lua and addons.lua.

local Widgets = dofile(HARNESS_DIR .. "/widgets.lua")

local Wow = {}
Wow.Widgets = Widgets

-- Tooltip methods.
Widgets.Define("SetOwner", function(self, owner, anchor)
	self.owner, self.anchor = owner, anchor
	self.lines = {}
end)
Widgets.Define("AddLine AddDoubleLine", function(self, ...)
	self.lines = self.lines or {}
	self.lines[#self.lines + 1] = { ... }
end)
Widgets.Define("ClearLines", function(self)
	self.lines = {}
end)
Widgets.Define("NumLines", function(self)
	return #(self.lines or {})
end)
Widgets.Define("GetOwner", function(self)
	return self.owner
end)

--- A value the game would hide from addons. Any attempt to inspect it raises.
local SECRET = newproxy(true)
do
	local meta = getmetatable(SECRET)
	local function Forbidden()
		error("attempt to inspect a secret value", 2)
	end
	meta.__index = Forbidden
	meta.__newindex = Forbidden
	meta.__call = Forbidden
	meta.__concat = Forbidden
	meta.__add = Forbidden
	meta.__sub = Forbidden
	meta.__mul = Forbidden
	meta.__div = Forbidden
	meta.__unm = Forbidden
	meta.__lt = Forbidden
	meta.__le = Forbidden
	meta.__len = Forbidden
	meta.__tostring = Forbidden
end
Wow.SECRET = SECRET

local World = {}
World.__index = World

---@return table world
function Wow.NewWorld(options)
	options = options or {}
	local world = setmetatable({
		options = options,
		clock = { server = options.now or 1790000000, uptime = 5000 },
		timers = {},
		nextTimerId = 0,
		eventFrames = {},
		unknownEvents = {},
		createdObjects = 0,
		errors = {},
		printed = {},
		player = {
			guid = "Player-1-0000AAAA",
			name = "Tester",
			faction = "Alliance",
			race = "Gnome",
			class = "MAGE",
			className = "Mage",
			realm = "Realm",
		},
		units = {},
		loadedAddons = {},
		loadableAddons = {},
		missingFonts = {},
		cvars = {},
		menus = {},
		combat = false,
		modifiers = {},
		hooks = {},
	}, World)
	-- options.player: another character (its guid, name, class...).
	for key, value in pairs(options.player or {}) do
		world.player[key] = value
	end
	return world
end

--- The player casts `spellID` (UNIT_SPELLCAST_SUCCEEDED); tests set the cooldowns it starts.
function World:Cast(spellID)
	self:Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-3-1-1-1-" .. spellID .. "-0000000001", spellID)
end

--- Fires a game event at every frame that registered it.
function World:Fire(event, ...)
	local frames = self.eventFrames[event]
	if not frames then
		return
	end
	-- Snapshot first: handlers may register or unregister while dispatching.
	local list = {}
	for frame in pairs(frames) do
		list[#list + 1] = frame
	end
	for _, frame in ipairs(list) do
		local units = frame.unitEvents and frame.unitEvents[event]
		if not units or units[(...)] then
			Widgets.RunScript(frame, "OnEvent", event, ...)
		end
	end
end

--- Advances both clocks and runs every timer that comes due, in order.
function World:Advance(seconds)
	local target = self.clock.uptime + seconds
	while true do
		local nextTimer
		for _, timer in ipairs(self.timers) do
			if not timer.cancelled and timer.due <= target and (not nextTimer or timer.due < nextTimer.due) then
				nextTimer = timer
			end
		end
		if not nextTimer then
			break
		end
		local delta = nextTimer.due - self.clock.uptime
		self.clock.uptime = nextTimer.due
		self.clock.server = self.clock.server + delta
		if nextTimer.interval then
			nextTimer.due = nextTimer.due + nextTimer.interval
			nextTimer.remaining = nextTimer.remaining and nextTimer.remaining - 1
			if nextTimer.remaining == 0 then
				nextTimer.cancelled = true
			end
		else
			nextTimer.cancelled = true
		end
		nextTimer.callback(nextTimer.handle)
	end
	self.clock.server = self.clock.server + (target - self.clock.uptime)
	self.clock.uptime = target
	-- Drop finished timers so long tests stay fast.
	local kept = {}
	for _, timer in ipairs(self.timers) do
		if not timer.cancelled then
			kept[#kept + 1] = timer
		end
	end
	self.timers = kept
end

--- Everything the addon printed, joined.
function World:Output()
	return table.concat(self.printed, "\n")
end

local function Copy(source, into)
	into = into or {}
	for key, value in pairs(source) do
		into[key] = value
	end
	return into
end
Wow.Copy = Copy

--- Builds a sandbox environment exposing the fake API backed by the given world.
function Wow.CreateEnvironment(world)
	local options = world.options
	local env = {}
	world.env = env

	-- Lua standard library (no io/os/require/load*: addons can't use them either).
	for _, name in ipairs({
		"assert",
		"error",
		"ipairs",
		"next",
		"pairs",
		"pcall",
		"rawequal",
		"rawget",
		"rawset",
		"select",
		"setmetatable",
		"getmetatable",
		"tonumber",
		"tostring",
		"type",
		"unpack",
		"xpcall",
		"newproxy",
	}) do
		env[name] = _G[name]
	end
	env.string = Copy(string)
	env.table = Copy(table)
	env.math = Copy(math)
	env._G = env
	env.print = function(...)
		local parts = {}
		for index = 1, select("#", ...) do
			parts[#parts + 1] = tostring((select(index, ...)))
		end
		world.printed[#world.printed + 1] = table.concat(parts, " ")
	end
	env.debugprofilestop = function()
		return os.clock() * 1000
	end
	env.wipe = function(t)
		for key in pairs(t) do
			t[key] = nil
		end
		return t
	end
	-- time() is now on the server's clock; time(date) is that date's time, as in the game (in the
	-- test run's time zone: UTC).
	env.time = function(when)
		if when then
			return os.time(when)
		end
		return math.floor(world.clock.server)
	end
	env.date = function(format, when)
		return os.date(format, when or math.floor(world.clock.server))
	end
	env.GetServerTime = function()
		return math.floor(world.clock.server)
	end

	-- Secrets and error isolation.
	env.issecretvalue = function(value)
		return rawequal(value, SECRET)
	end
	env.securecallfunction = function(fn, ...)
		local results = { pcall(fn, ...) }
		if not results[1] then
			world.errors[#world.errors + 1] = results[2]
			return
		end
		return unpack(results, 2, table.maxn(results))
	end

	-- hooksecurefunc([table,] name, hook): the hook runs after the original, with the same
	-- arguments; its return values are ignored.
	env.hooksecurefunc = function(target, name, hook)
		if type(target) == "string" then
			target, name, hook = env, target, name
		end
		local original = target[name]
		assert(type(original) == "function", "hooksecurefunc: no function " .. tostring(name))
		target[name] = function(...)
			local results = { original(...) }
			hook(...)
			return unpack(results, 1, table.maxn(results))
		end
		world.hooks[#world.hooks + 1] = { target = target, name = name }
	end

	-- Time.
	env.GetTime = function()
		return world.clock.uptime
	end
	env.C_Timer = {}
	local function AddTimer(delay, callback, interval, iterations)
		world.nextTimerId = world.nextTimerId + 1
		local timer = {
			id = world.nextTimerId,
			due = world.clock.uptime + delay,
			callback = callback,
			interval = interval,
			remaining = iterations,
		}
		local handle = {
			Cancel = function()
				timer.cancelled = true
			end,
			IsCancelled = function()
				return timer.cancelled == true
			end,
		}
		timer.handle = handle
		world.timers[#world.timers + 1] = timer
		return handle
	end
	env.C_Timer.After = function(delay, callback)
		AddTimer(delay, callback)
	end
	env.C_Timer.NewTimer = function(delay, callback)
		return AddTimer(delay, callback)
	end
	env.C_Timer.NewTicker = function(interval, callback, iterations)
		return AddTimer(interval, callback, interval, iterations)
	end

	-- Frames.
	-- What Blizzard's templates bring that the part's own frames use (children, methods).
	local TEMPLATES = {
		-- A tab down a window's side (SidePanelTabButtonMixin): its icon, the glow that shows while
		-- it's checked (shown until the first SetChecked, as in the game), and the handler its
		-- owner gives it for a click, which comes as a mouse-up (it's a Frame, not a Button).
		LargeSideTabButtonTemplate = function(frame)
			frame.Icon = Widgets.Create(world, "Texture", nil, frame)
			frame.SelectedTexture = Widgets.Create(world, "Texture", nil, frame)
			function frame:SetChecked(checked)
				self.SelectedTexture:SetShown(checked)
			end
			function frame:SetCustomOnMouseUpHandler(handler)
				self.customMouseUpHandler = handler
			end
			function frame:SetFillToInterior(fill)
				self.fillToInterior = fill
			end
			frame:SetScript("OnMouseUp", function(self, button, upInside)
				if self.customMouseUpHandler then
					self.customMouseUpHandler(self, button, upInside)
				end
			end)
		end,
		SearchBoxTemplate = function(frame)
			frame.Instructions = Widgets.Create(world, "FontString", nil, frame, { template = "GameFontDisable" })
			frame.clearButton = Widgets.Create(world, "Button", nil, frame)
			frame.text = ""
		end,
	}
	env.CreateFrame = function(frameType, name, parent, template)
		local frame = Widgets.Create(world, frameType, name, parent, { template = template })
		if TEMPLATES[template] then
			TEMPLATES[template](frame)
		end
		if name then
			env[name] = frame
		end
		if world.onCreateFrame then
			world.onCreateFrame(frame, frameType, name, parent, template)
		end
		return frame
	end
	env.UIParent = Widgets.Create(world, "Frame", "UIParent")
	env.UIParent.width, env.UIParent.height = 1920, 1080
	env.GameTooltip = Widgets.Create(world, "GameTooltip", "GameTooltip")
	env.GameTooltip.shown = false
	env.SlashCmdList = {}
	env.CreateFont = function(name)
		local font = { name = name }
		-- Like the client: no return value, and an error for a font file that can't load.
		function font:SetFont(path, size, flags)
			if world.missingFonts[path] then
				error("invalid font asset")
			end
			self.path, self.size, self.flags = path, size, flags
		end
		function font:GetFont()
			return self.path, self.size, self.flags
		end
		function font:CopyFontObject(other)
			self.copiedFrom = other
			if type(other) == "table" and other.GetFont then
				self.path, self.size, self.flags = other:GetFont()
			end
		end
		function font:SetTextColor() end
		function font:SetShadowColor() end
		function font:SetShadowOffset() end
		if name then
			env[name] = font
		end
		return font
	end
	for _, name in ipairs({
		"GameFontHighlight_NoShadow",
		"GameFontNormal",
		"GameFontNormalSmall",
		"GameFontHighlightSmall",
		"GameFontDisableSmall",
	}) do
		local font = env.CreateFont(name)
		font:SetFont("Fonts\\FRIZQT__.TTF", 12, "")
	end
	env.InCombatLockdown = function()
		return world.combat
	end
	env.IsShiftKeyDown = function()
		return world.modifiers.shift == true
	end
	env.IsControlKeyDown = function()
		return world.modifiers.ctrl == true
	end
	env.IsAltKeyDown = function()
		return world.modifiers.alt == true
	end
	env.IsModifierKeyDown = function()
		return world.modifiers.shift == true or world.modifiers.ctrl == true or world.modifiers.alt == true
	end
	env.GetBuildInfo = function()
		return "1.60.1", "70338", "Oct 1 2026", 16001
	end

	-- Colors (ColorMixin-like tables).
	local function Color(r, g, b)
		return {
			r = r,
			g = g,
			b = b,
			GetRGB = function(self)
				return self.r, self.g, self.b
			end,
		}
	end
	env.DIFFICULT_DIFFICULTY_COLOR = Color(1, 0.5, 0.25)
	env.FAIR_DIFFICULTY_COLOR = Color(1, 1, 0)
	env.EASY_DIFFICULTY_COLOR = Color(0.25, 0.75, 0.25)
	env.TRIVIAL_DIFFICULTY_COLOR = Color(0.5, 0.5, 0.5)
	env.GRAY_FONT_COLOR = Color(0.5, 0.5, 0.5)
	env.DISABLED_FONT_COLOR = Color(0.5, 0.5, 0.5)
	env.NORMAL_FONT_COLOR = Color(1, 0.82, 0)
	env.HIGHLIGHT_FONT_COLOR = Color(1, 1, 1)
	env.PROFESSION_RECIPE_COLOR = Color(0.86, 0.86, 0.86)
	-- GlobalStrings for money: amounts with coin icons, or letters in colorblind mode.
	env.GOLD_AMOUNT_TEXTURE = "%d|TInterface\\MoneyFrame\\UI-GoldIcon:%d:%d:2:0|t"
	env.SILVER_AMOUNT_TEXTURE = "%d|TInterface\\MoneyFrame\\UI-SilverIcon:%d:%d:2:0|t"
	env.COPPER_AMOUNT_TEXTURE = "%d|TInterface\\MoneyFrame\\UI-CopperIcon:%d:%d:2:0|t"
	env.GOLD_AMOUNT_SYMBOL = "g"
	env.SILVER_AMOUNT_SYMBOL = "s"
	env.COPPER_AMOUNT_SYMBOL = "c"
	env.C_CVar = {
		GetCVar = function(name)
			return world.cvars[name]
		end,
	}
	env.GREEN_FONT_COLOR = Color(0.1, 1, 0.1)
	env.RED_FONT_COLOR = Color(1, 0.1, 0.1)
	env.ITEM_QUALITY_COLORS = {}
	for quality = 0, 7 do
		env.ITEM_QUALITY_COLORS[quality] = Color(1, 1, 1)
	end

	-- Units.
	env.UnitGUID = function(unit)
		if unit == "player" then
			return world.player.guid
		end
		local data = world.units[unit]
		return data and data.guid
	end
	env.UnitName = function(unit)
		if unit == "player" then
			return world.player.name, world.player.surname -- WoW Forever: the surname second
		end
		local data = world.units[unit]
		return data and data.name
	end
	env.UnitClass = function(unit)
		if unit == "player" then
			return world.player.className, world.player.class
		end
	end
	env.GetRealmName = function()
		return world.player.realm
	end
	env.UnitFactionGroup = function(unit)
		if unit == "player" then
			return world.player.faction, world.player.faction
		end
	end

	-- Context menus (Blizzard_Menu): the generator runs at once and the entries are kept, so
	-- tests can read them and pick checkboxes, radios and buttons.
	local function NewMenuDescription(entries)
		local root = {}
		local function Add(entry)
			entries[#entries + 1] = entry
			function entry.SetEnabled(self, enabled)
				self.disabled = not enabled
			end
			function entry.SetTooltip(self, tooltip)
				self.tooltip = tooltip
			end
			entry.children = {}
			local inner = NewMenuDescription(entry.children)
			for key, value in pairs(inner) do
				entry[key] = entry[key] or value
			end
			return entry
		end
		function root.CreateTitle(_, text)
			return Add({ kind = "title", text = text })
		end
		function root.CreateDivider()
			return Add({ kind = "divider" })
		end
		function root.CreateSpacer()
			return Add({ kind = "spacer" })
		end
		function root.CreateButton(_, text, callback, data)
			return Add({ kind = "button", text = text, callback = callback, data = data })
		end
		function root.CreateCheckbox(_, text, isSelected, setSelected, data)
			return Add({
				kind = "checkbox",
				text = text,
				isSelected = isSelected,
				setSelected = setSelected,
				data = data,
			})
		end
		function root.CreateRadio(_, text, isSelected, setSelected, data)
			return Add({ kind = "radio", text = text, isSelected = isSelected, setSelected = setSelected, data = data })
		end
		function root.SetTag(_, tag)
			root.tag = tag
		end
		return root
	end
	Wow.NewMenuDescription = NewMenuDescription
	env.MenuUtil = {
		CreateContextMenu = function(owner, generator)
			local menu = { owner = owner, entries = {} }
			generator(owner, NewMenuDescription(menu.entries))
			world.menus[#world.menus + 1] = menu
			return menu
		end,
	}
	-- Menu.ModifyMenu(tag, callback): kept so tests can open a tagged menu.
	world.menuModifiers = {}
	env.Menu = {
		ModifyMenu = function(tag, callback)
			world.menuModifiers[tag] = world.menuModifiers[tag] or {}
			table.insert(world.menuModifiers[tag], callback)
		end,
	}

	env.Enum = {
		SpellBookSpellBank = { Player = 0, Pet = 1 },
		GameRule = { WorldMapTrackingPinDisabled = 101, PvPRuleset = 201, RPRuleset = 202, HardcoreRuleset = 203 },
		ItemBind = { None = 0, OnAcquire = 1, OnEquip = 2, OnUse = 3, Quest = 4 },
		TradeskillRelativeDifficulty = { Optimal = 0, Medium = 1, Easy = 2, Trivial = 3 },
		CraftingReagentType = { Modifying = 0, Basic = 1, Finishing = 2, Automatic = 3 },
		TooltipDataType = { Item = 0, Spell = 1, Unit = 2 },
		PlayerInteractionType = { Auctioneer = 21 },
	}

	-- Items: world.items[itemID] = { name, sellPrice, bindType, quality, classID, subclassID,
	-- equipLoc, icon, itemLevel, loading = true while the client hasn't received it }.
	world.items = world.items or {}
	world.itemRequests = {}
	local function Link(itemID, item)
		return string.format("|cffffffff|Hitem:%d::::::::|h[%s]|h|r", itemID, item.name)
	end
	-- Items carried (bags and bank): world.itemCounts[itemID]; item cooldowns:
	-- world.itemCooldowns[itemID] = { start, duration }.
	world.itemCounts = world.itemCounts or {}
	world.itemCooldowns = world.itemCooldowns or {}
	env.C_Item = {
		GetItemCount = function(itemID)
			return world.itemCounts[itemID] or 0
		end,
		GetItemCooldown = function(itemID)
			local cooldown = world.itemCooldowns[itemID] or { start = 0, duration = 0 }
			if world.combat then
				return SECRET, SECRET, true
			end
			return cooldown.start, cooldown.duration, true
		end,
		GetItemInfo = function(itemID)
			local item = world.items[itemID]
			if not item or item.loading then
				return nil
			end
			return item.name,
				Link(itemID, item),
				item.quality or 1,
				item.itemLevel or 1,
				0,
				"",
				"",
				20,
				item.equipLoc or "",
				item.icon or 134400,
				item.sellPrice or 0,
				item.classID or 7,
				item.subclassID or 0,
				item.bindType or 0
		end,
		GetItemInfoInstant = function(itemID)
			local item = world.items[itemID]
			if not item then
				return nil
			end
			return itemID, "", "", item.equipLoc or "", item.icon or 134400, item.classID or 7, item.subclassID or 0
		end,
		GetItemNameByID = function(itemID)
			local item = world.items[itemID]
			if item and not item.loading then
				return item.name
			end
		end,
		RequestLoadItemDataByID = function(itemID)
			world.itemRequests[#world.itemRequests + 1] = itemID
			local item = world.items[itemID]
			if item and item.loading then
				env.C_Timer.After(0.1, function()
					if item.fails then
						world:Fire("ITEM_DATA_LOAD_RESULT", itemID, false)
						return
					end
					item.loading = false
					world:Fire("ITEM_DATA_LOAD_RESULT", itemID, true)
				end)
			end
		end,
	}

	-- Spells: world.spellNames[spellID], world.knownSpells[spellID], and cooldowns
	-- world.cooldowns[spellID] = { start = GetTime() it started, duration }, hidden (secret)
	-- during a fight as on the live client.
	world.spellNames = world.spellNames or {}
	world.knownSpells = world.knownSpells or {}
	world.cooldowns = world.cooldowns or {}
	env.C_Spell = {
		GetSpellCooldown = function(spellID)
			local cooldown = world.cooldowns[spellID] or { start = 0, duration = 0 }
			if world.combat then
				return { startTime = SECRET, duration = SECRET, isEnabled = true, modRate = 1 }
			end
			return { startTime = cooldown.start, duration = cooldown.duration, isEnabled = true, modRate = 1 }
		end,
		GetSpellName = function(spellID)
			return world.spellNames[spellID] or ("Spell " .. spellID)
		end,
		GetSpellLink = function(spellID)
			return string.format("|cff71d5ff|Hspell:%d:0|h[%s]|h|r", spellID, env.C_Spell.GetSpellName(spellID))
		end,
	}
	env.C_SpellBook = {
		IsSpellKnown = function(spellID, bank)
			assert(bank == nil or bank == 0, "IsSpellKnown: player spell bank expected")
			return world.knownSpells[spellID] == true
		end,
	}

	-- Merchants and trainers: world.merchant = { items = { {itemID, price, stack, numAvailable} } },
	-- world.trainer = { services = { {spell, cost, rank} } }; the NPC is world.units.npc.
	env.GetMerchantNumItems = function()
		return world.merchant and #world.merchant.items or 0
	end
	env.GetMerchantItemID = function(index)
		local entry = world.merchant and world.merchant.items[index]
		return entry and entry[1]
	end
	env.C_MerchantFrame = {
		GetItemInfo = function(index)
			local entry = world.merchant and world.merchant.items[index]
			if not entry then
				return nil
			end
			return {
				price = entry[2],
				stackCount = entry[3] or 1,
				numAvailable = entry[4] or -1,
				hasExtendedCost = entry.extended == true,
			}
		end,
	}
	env.GetNumTrainerServices = function()
		return world.trainer and #world.trainer.services or 0
	end
	env.GetTrainerServiceInfo = function(index)
		local entry = world.trainer and world.trainer.services[index]
		if entry then
			return env.C_Spell.GetSpellName(entry[1]), "available"
		end
	end
	env.GetTrainerServiceCost = function(index)
		local entry = world.trainer and world.trainer.services[index]
		return entry and entry[2] or 0
	end
	env.GetTrainerServiceSkillReq = function(index)
		local entry = world.trainer and world.trainer.services[index]
		if entry then
			return "Tailoring", entry[3], true
		end
	end
	env.C_TooltipInfo = {
		GetTrainerService = function(index)
			local entry = world.trainer and world.trainer.services[index]
			return entry and { id = entry[1], lines = {} } or nil
		end,
	}

	env.C_GameRules = {
		IsGameRuleActive = function(rule)
			return (world.gameRules or {})[rule] == true
		end,
	}

	env.C_AddOns = {
		GetAddOnMetadata = function(_, field)
			if field == "Version" then
				return options.version or "@project-version@"
			end
		end,
		IsAddOnLoaded = function(name)
			return world.loadedAddons[name] == true
		end,
		LoadAddOn = function(name)
			local loader = world.loadableAddons[name]
			if not loader then
				return false, "MISSING"
			end
			if not world.loadedAddons[name] then
				loader()
				world.loadedAddons[name] = true
			end
			return true
		end,
	}

	-- The game's Auction House favorites (its own, the star on an item there), shared with addons
	-- only while it is open (world.auctionHouseOpen): world.ahFavorites[item ID] = true, at most
	-- world.ahMax (100) of them; world.ahListed[item ID] = quantity on sale (its favorites search
	-- lists only those); world.ahBrowse = item IDs another search finds. The server answers a
	-- moment later (0.05 s), as the game does.
	world.ahFavorites, world.ahListed, world.ahBrowse, world.ahResults = {}, {}, {}, {}
	world.ahCalls = 0 -- SetFavoriteItem calls the game got
	local function ItemKey(itemID)
		return { itemID = itemID, itemLevel = 0, itemSuffix = 0, battlePetSpeciesID = 0 }
	end
	local function Results(ids)
		local results = {}
		for _, id in ipairs(ids) do
			results[#results + 1] = { itemKey = ItemKey(id), totalQuantity = world.ahListed[id] or 1, minPrice = 100 }
		end
		env.C_Timer.After(0.05, function()
			world.ahResults = results
			world:Fire("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED")
		end)
	end
	env.C_AuctionHouse = {
		MakeItemKey = function(itemID)
			assert(type(itemID) == "number", "an item ID")
			return ItemKey(itemID)
		end,
		FavoritesAreAvailable = function()
			return world.auctionHouseOpen == true
		end,
		HasFavorites = function()
			return next(world.ahFavorites) ~= nil
		end,
		HasMaxFavorites = function()
			local count = 0
			for _ in pairs(world.ahFavorites) do
				count = count + 1
			end
			return count >= (world.ahMax or 100)
		end,
		IsFavoriteItem = function(itemKey)
			assert(type(itemKey) == "table" and type(itemKey.itemID) == "number", "an item key")
			return world.ahFavorites[itemKey.itemID] == true
		end,
		SetFavoriteItem = function(itemKey, on)
			assert(type(itemKey) == "table" and type(itemKey.itemID) == "number", "an item key")
			assert(type(on) == "boolean", "true or false")
			world.ahCalls = world.ahCalls + 1
			if not world.auctionHouseOpen then
				return -- nothing to talk to
			end
			world.ahFavorites[itemKey.itemID] = on or nil
			env.C_Timer.After(0.05, function()
				world:Fire("AUCTION_HOUSE_FAVORITES_UPDATED")
			end)
		end,
		SearchForFavorites = function()
			local ids = {}
			for id in pairs(world.ahFavorites) do
				if world.ahListed[id] then
					ids[#ids + 1] = id
				end
			end
			table.sort(ids)
			Results(ids)
		end,
		SendBrowseQuery = function()
			Results(world.ahBrowse)
		end,
		GetBrowseResults = function()
			return world.ahResults
		end,
	}

	world.baselineGlobals = {}
	for key in pairs(env) do
		world.baselineGlobals[key] = true
	end
	return env
end

--- The auction house opens: the game shares its favorites, and its window (with any starred)
--- runs its favorites search as it shows.
function World:OpenAuctionHouse()
	self.auctionHouseOpen = true
	self:Fire("AUCTION_HOUSE_SHOW")
	if self.env.C_AuctionHouse.HasFavorites() then
		self.env.C_AuctionHouse.SearchForFavorites({})
	end
	self:Advance(0.2)
end

function World:CloseAuctionHouse()
	self.auctionHouseOpen = false
	self:Fire("AUCTION_HOUSE_CLOSED")
end

--- You click item `itemID`'s star in the auction house (its window calls the game).
function World:StarInAuctionHouse(itemID, on)
	self.env.C_AuctionHouse.SetFavoriteItem(self.env.C_AuctionHouse.MakeItemKey(itemID), on)
	self:Advance(0.2)
end

--- Remembers every global that exists before the addon loads (after all fakes are installed).
function World:CaptureBaseline()
	self.baselineGlobals = {}
	for key in pairs(self.env) do
		self.baselineGlobals[key] = true
	end
end

--- Globals the addon created that it isn't allowed to.
function World:LeakedGlobals(allowed)
	local leaked = {}
	for key in pairs(self.env) do
		if not self.baselineGlobals[key] and not allowed[key] then
			leaked[#leaked + 1] = key
		end
	end
	table.sort(leaked)
	return leaked
end

-- Saved variables round trip -------------------------------------------------------

local function SerializeSaved(value)
	local kind = type(value)
	if kind == "number" then
		if value ~= value or value == math.huge or value == -math.huge then
			error("non-finite number in saved variables")
		end
		return string.format("%.17g", value)
	elseif kind == "string" then
		return string.format("%q", value)
	elseif kind == "boolean" then
		return tostring(value)
	elseif kind == "table" then
		local parts = {}
		for key, inner in pairs(value) do
			if type(key) ~= "string" and type(key) ~= "number" then
				error("unsupported key type in saved variables: " .. type(key))
			end
			parts[#parts + 1] = "[" .. SerializeSaved(key) .. "]=" .. SerializeSaved(inner)
		end
		return "{" .. table.concat(parts, ",") .. "}"
	end
	error("cannot save a " .. kind)
end

--- Writes a saved variable out and reads it back, the way the client does at logout.
function Wow.RoundTrip(value)
	if value == nil then
		return nil
	end
	local chunk = assert(loadstring("return " .. SerializeSaved(value)))
	return chunk()
end

Wow.World = World
return Wow
