-- Loads the addon into a fresh sandbox the way the client does: files in TOC order, each
-- called with (addonName, namespace).

local Wow = dofile(HARNESS_DIR .. "/wow.lua")
local Professions = dofile(HARNESS_DIR .. "/professions.lua")
local Addons = dofile(HARNESS_DIR .. "/addons.lua")
Professions.DefineWidgets(Wow.Widgets)

local Loader = {}
Loader.Wow = Wow
Loader.SECRET = Wow.SECRET
Loader.Professions = Professions
Loader.Addons = Addons
Loader.ADDON = "TimmyUI"
--- Every world created during the current test (errors in them fail the test).
Loader.created = {}

local ADDON_DIR = ROOT_DIR .. "/TimmyUI"
local TOC = ADDON_DIR .. "/TimmyUI.toc"
-- The Professions part (formerly the Craft Forever addon): the TOC lines under Professions\.
local PART = "^Professions/"

-- The Professions part's features (off on a new install).
Loader.FEATURES = { "listOverlay", "showCosts", "pricesTab", "cooldownAlerts", "cooldownsTab" }

-- Globals the addon is allowed to create.
local ALLOWED_GLOBALS = {
	TimmyUIDB = true,
	SLASH_TIMMYUICRAFT1 = true,
	TimmyUICraftList = true,
	TimmyUICraftCosts = true,
	TimmyUICraftPrices = true,
	TimmyUICraftCooldowns = true,
	TimmyUICraftFontRow = true,
	TimmyUICraftFontHeader = true,
	TimmyUICraftFontHeaderNormal = true,
	TimmyUICraftFontSmall = true,
	TimmyUICraftFontRowNormal = true,
	TimmyUICraftFontTitle = true,
}
Loader.ALLOWED_GLOBALS = ALLOWED_GLOBALS

local function TocFiles(toc)
	local files = {}
	for line in io.lines(toc) do
		line = line:gsub("\r$", "")
		local file = line:gsub("\\", "/")
		if line ~= "" and not line:match("^#") and file:match(PART) then
			files[#files + 1] = file
		end
	end
	return files
end

--- The Professions part's files, in load order, as listed in TimmyUI's TOC.
function Loader.TocFiles()
	return TocFiles(TOC)
end

--- The TOC's "## Key: Value" metadata.
function Loader.TocMetadata()
	local metadata = {}
	for line in io.lines(TOC) do
		local key, value = line:match("^##%s*([%w%-_]+)%s*:%s*(.-)%s*$")
		if key then
			metadata[key] = value
		end
	end
	return metadata
end

local function RunFile(path, env, addonName, ns)
	local chunk = assert(loadfile(path))
	setfenv(chunk, env)
	chunk(addonName, ns)
end

--- Creates a world, loads every addon file into it and returns world, ns.
---@param options table? world options (saved, configure, profession, ...)
function Loader.Load(options)
	options = options or {}
	local world = Wow.NewWorld(options)
	Loader.created[#Loader.created + 1] = world
	local env = Wow.CreateEnvironment(world)
	Professions.Install(world, env)
	Addons.Install(world, env)
	if options.configure then
		options.configure(world, env)
	end
	world:CaptureBaseline()
	if options.saved then
		env.TimmyUIDB = Wow.RoundTrip(options.saved.TimmyUIDB)
		-- The separate Craft Forever addon's saved variables, when it is loaded too.
		env.CraftForeverDB = Wow.RoundTrip(options.saved.CraftForeverDB)
	end
	local parent = {} -- TimmyUI's namespace; the part keeps its own in parent.Craft
	-- TimmyUI's settings window, standing in: the pages it was asked to open (world.openedPages).
	world.openedPages = {}
	parent.Window = {
		Open = function(page)
			world.openedPages[#world.openedPages + 1] = page
			return true
		end,
	}
	-- Parts of TimmyUI's core a test stands in for (Fonts, On).
	for key, value in pairs(options.parent or {}) do
		parent[key] = value
	end
	for _, file in ipairs(Loader.TocFiles()) do
		RunFile(ADDON_DIR .. "/" .. file, env, Loader.ADDON, parent)
	end
	-- The features start off on a new install; a test world's player has them on, as an install
	-- from before they went off does, unless options.fresh.
	if not options.fresh then
		for _, key in ipairs(Loader.FEATURES) do
			parent.Craft.Database.DEFAULTS[key] = true
		end
	end
	world.loadedAddons[Loader.ADDON] = true
	world.ns = parent.Craft
	return world, parent.Craft
end

--- Loads the addon and plays the login sequence.
function Loader.Boot(options)
	options = options or {}
	local world, ns = Loader.Load(options)
	world:Fire("ADDON_LOADED", Loader.ADDON)
	world:Fire("PLAYER_LOGIN")
	local isReload = options.reload == true
	world:Fire("PLAYER_ENTERING_WORLD", not isReload, isReload)
	if options.settle ~= false then
		world:Advance(options.settleSeconds or 3)
	end
	return world, ns
end

--- Logs out (or reloads), writes saved variables through a serialization round trip, then
--- starts a new client session from them.
function Loader.Restart(world, restartOptions)
	restartOptions = restartOptions or {}
	world:Fire("PLAYER_LOGOUT")
	local options = {}
	for key, value in pairs(world.options) do
		options[key] = value
	end
	options.saved = { TimmyUIDB = world.env.TimmyUIDB }
	options.reload = restartOptions.reload == true
	options.now = world.clock.server + (restartOptions.gap or 0)
	return Loader.Boot(options)
end

--- Text as a player reads it: color escapes dropped, coin icons turned into g/s/c.
---@param text string
---@return string
function Loader.Plain(text)
	text = text:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
	text = text:gsub("|TInterface\\MoneyFrame\\UI%-(%a)%a*Icon:0:0:2:0|t", function(coin)
		return coin:lower()
	end)
	return text
end

function Loader.LeakedGlobals(world)
	return world:LeakedGlobals(ALLOWED_GLOBALS)
end

return Loader
