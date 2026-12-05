-- TimmyUI's font (/timmy > General > Font), for all of its text: the game's own
-- fonts, every font other addons share through LibSharedMedia (EllesmereUI registers its
-- fonts there), and "EllesmereUI font", which follows the font chosen in EllesmereUI. Nothing
-- here is required: without those addons the list is just the game's fonts. Each part keeps
-- its own text size and outline; only the typeface is shared.
--
-- Saved as a key: "default" (the game's standard font), "ellesmere", "game:<key>" or
-- "lsm:<name>". A font whose addon isn't loaded falls back to the game's standard font.
local _, ns = ...
local L = ns.L

local Fonts = {}
ns.Fonts = Fonts

-- Fonts every client has.
Fonts.GAME = {
	{ key = "FRIZQT", label = "Friz Quadrata", path = "Fonts\\FRIZQT__.TTF" },
	{ key = "ARIALN", label = "Arial Narrow", path = "Fonts\\ARIALN.TTF" },
	{ key = "SKURRI", label = "Skurri", path = "Fonts\\skurri.ttf" },
	{ key = "MORPHEUS", label = "Morpheus", path = "Fonts\\MORPHEUS.TTF" },
	{ key = "DAMAGE", label = "Combat Text", path = "Fonts\\K_Damage.TTF" },
	{ key = "2002", label = "2002", path = "Fonts\\2002.TTF" },
}

local MAX_NAME = 100

local function GameFont(key)
	for _, font in ipairs(Fonts.GAME) do
		if font.key == key then
			return font
		end
	end
	return nil
end

-- LibSharedMedia-3.0, if another addon loaded it.
local function SharedMedia()
	if not LibStub then
		return nil
	end
	local ok, lib = pcall(LibStub, "LibSharedMedia-3.0", true)
	return ok and type(lib) == "table" and lib or nil
end

-- EllesmereUI's public font functions, if it is loaded.
local function Ellesmere()
	local E = EllesmereUI
	if type(E) == "table" and type(E.GetFontPath) == "function" then
		return E
	end
	return nil
end

local function EllesmerePath()
	local E = Ellesmere()
	if not E then
		return nil
	end
	local ok, path = pcall(E.GetFontPath) -- no module key: EllesmereUI's main font
	if ok and type(path) == "string" and path ~= "" then
		return path
	end
	return nil
end

local function EllesmereName()
	local E = Ellesmere()
	if not (E and type(E.GetFontName) == "function") then
		return nil
	end
	local ok, name = pcall(E.GetFontName)
	-- Its internal choices ("__blizzard" and the like) aren't names to show.
	if ok and type(name) == "string" and name ~= "" and not name:find("^__") then
		return name
	end
	return nil
end

local function SharedMediaPath(name)
	local lib = SharedMedia()
	if not lib then
		return nil
	end
	local ok, path = pcall(lib.Fetch, lib, "font", name, true) -- true: no fallback font
	if ok and type(path) == "string" and path ~= "" then
		return path
	end
	return nil
end

function Fonts.EllesmereAvailable()
	return Ellesmere() ~= nil
end

-- Whether `key` can be saved (its font may still be missing right now).
function Fonts.IsValidKey(key)
	if type(key) ~= "string" then
		return false
	end
	if key == "default" or key == "ellesmere" then
		return true
	end
	local kind, rest = key:match("^(%a+):(.+)$")
	if kind == "game" then
		return GameFont(rest) ~= nil
	end
	return kind == "lsm" and #rest <= MAX_NAME
end

-- The font file for `key` (the saved choice by default), or the game's standard font.
function Fonts.Path(key)
	key = key or ns.db.font
	local path
	if key == "ellesmere" then
		path = EllesmerePath()
	elseif type(key) == "string" then
		local kind, rest = key:match("^(%a+):(.+)$")
		if kind == "game" then
			local font = GameFont(rest)
			path = font and font.path
		elseif kind == "lsm" then
			path = SharedMediaPath(rest)
		end
	end
	return path or Fonts.DefaultPath()
end

function Fonts.DefaultPath()
	return STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF"
end

-- Gives `target` (a font object or a font string) the chosen font at `size` with outline
-- `flags`: the game's standard font when the chosen file won't load (its addon gone, a typo
-- in someone's media pack). Returns the font file used.
function Fonts.Set(target, size, flags)
	flags = flags or ""
	local path = Fonts.Path()
	local ok, valid = pcall(target.SetFont, target, path, size, flags)
	if not ok or valid == false then
		path = Fonts.DefaultPath()
		target:SetFont(path, size, flags)
	end
	return path
end

-- The same at the size and outline of the game's font object `template`
-- (GameFontHighlightSmall...): TimmyUI's font in place of the game's look-alike.
function Fonts.SetLike(target, template)
	local _, size, flags = template:GetFont()
	return Fonts.Set(target, size or 12, flags)
end

local function Same(path)
	return path:lower():gsub("/", "\\")
end

-- The dropdown's entries as { key, label }: the game's standard font, EllesmereUI's font,
-- then every other font by name. Two names for one font file are listed once.
function Fonts.Choices()
	local choices = { { "default", L.FONT_DEFAULT } }
	if Ellesmere() then
		local name = EllesmereName()
		choices[#choices + 1] = { "ellesmere", name and L.FONT_ELLESMERE_NAMED:format(name) or L.FONT_ELLESMERE }
	end
	local others, files, labels = {}, {}, {}
	local function add(key, label, path)
		if files[Same(path)] or labels[label:lower()] then
			return
		end
		files[Same(path)], labels[label:lower()] = true, true
		others[#others + 1] = { key, label }
	end
	for _, font in ipairs(Fonts.GAME) do
		add("game:" .. font.key, font.label, font.path)
	end
	local lib = SharedMedia()
	if lib then
		local ok, names = pcall(lib.List, lib, "font")
		if ok and type(names) == "table" then
			for _, name in ipairs(names) do
				local path = type(name) == "string" and #name <= MAX_NAME and SharedMediaPath(name)
				if path then
					add("lsm:" .. name, name, path)
				end
			end
		end
	end
	table.sort(others, function(a, b)
		return a[2]:lower() < b[2]:lower()
	end)
	local current = ns.db.font
	local listed = current == "default" or (current == "ellesmere" and Ellesmere() ~= nil)
	for _, choice in ipairs(others) do
		choices[#choices + 1] = choice
		listed = listed or choice[1] == current
	end
	-- A saved font from an addon that isn't loaded stays visible as the choice.
	if not listed then
		local name = current == "ellesmere" and "EllesmereUI" or current:match("^%a+:(.+)$") or current
		choices[#choices + 1] = { current, L.FONT_MISSING:format(name) }
	end
	return choices
end
