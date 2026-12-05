-- The font setting: game fonts, SharedMedia fonts and EllesmereUI's font.

local EUI = { path = "Interface\\AddOns\\EllesmereUI\\media\\fonts\\Expressway.TTF", name = "Expressway" }
local LSM = {
	["Expressway"] = "Interface\\AddOns\\EllesmereUI\\media\\fonts\\Expressway.TTF",
	["Poppins"] = "Interface\\AddOns\\EllesmereUI\\media\\fonts\\Poppins.ttf",
	["Friz Quadrata TT"] = "Fonts\\FRIZQT__.TTF", -- the same file as the game's entry
	["Morpheus"] = "Fonts\\MORPHEUS_CYR.TTF", -- the same name as the game's entry
}

local function Keys(choices)
	local out = {}
	for i, c in ipairs(choices) do
		out[i] = c[1]
	end
	return out
end

local function FontSetting(w)
	return Option(w, "general", "font")
end

test("fonts: the game's standard font by default, the game's fonts to pick from", function()
	local w, ns = load()
	eq(ns.db.font, "default")
	eq(ns.Feed.FontPath(), "Fonts\\FRIZQT__.TTF", "STANDARD_TEXT_FONT")
	same(Keys(ns.Fonts.Choices()), {
		"default",
		"game:2002",
		"game:ARIALN",
		"game:DAMAGE",
		"game:FRIZQT",
		"game:MORPHEUS",
		"game:SKURRI",
	})
	eq(ns.Fonts.Choices()[1][2], "Game default")
	ok(not ns.Fonts.EllesmereAvailable())
	eq(#FontSetting(w):Choices(), 7, "the settings' dropdown lists them")
end)

test("fonts: EllesmereUI font follows EllesmereUI, also after it changes", function()
	local w, ns = load({ eui = EUI })
	local choices = ns.Fonts.Choices()
	same(choices[2], { "ellesmere", "EllesmereUI font (Expressway)" })
	ns.Set("font", "ellesmere")
	eq(w.fonts.TimmyUIFont.path, EUI.path)
	w.euiFont.path = "Interface\\AddOns\\EllesmereUI\\media\\fonts\\Poppins.ttf"
	w:EnterCombat()
	eq(w.fonts.TimmyUIFont.path, w.euiFont.path, "picked up with the next message")
	w.euiFont.name = "__blizzard"
	eq(ns.Fonts.Choices()[2][2], "EllesmereUI font", "internal names aren't shown")
end)

test("fonts: SharedMedia fonts are listed once each", function()
	local _, ns = load({ lsm = LSM })
	same(Keys(ns.Fonts.Choices()), {
		"default",
		"game:2002",
		"game:ARIALN",
		"game:DAMAGE",
		"lsm:Expressway",
		"game:FRIZQT",
		"game:MORPHEUS",
		"lsm:Poppins",
		"game:SKURRI",
	})
	ns.Set("font", "lsm:Poppins")
	eq(ns.Feed.FontPath(), LSM.Poppins)
end)

test("fonts: one that isn't there falls back to the game font and stays listed", function()
	local w, ns = load(nil, { font = "lsm:Gone Font" })
	eq(ns.db.font, "lsm:Gone Font", "kept: its addon may be back next time")
	eq(ns.Feed.FontPath(), "Fonts\\FRIZQT__.TTF")
	local choices = ns.Fonts.Choices()
	same(choices[#choices], { "lsm:Gone Font", "Gone Font (not loaded)" })
	eq(#w.errors, 0)
	local _, ns2 = load(nil, { font = "ellesmere" })
	eq(ns2.Feed.FontPath(), "Fonts\\FRIZQT__.TTF", "EllesmereUI not loaded")
	choices = ns2.Fonts.Choices()
	same(choices[#choices], { "ellesmere", "EllesmereUI (not loaded)" })
end)

test("fonts: a file that won't load falls back to the game font", function()
	local w = World.new({ lsm = { Broken = "Interface\\AddOns\\Gone\\broken.ttf" } })
	w.badFonts["Interface\\AddOns\\Gone\\broken.ttf"] = true
	w:Load(ROOT, { font = "lsm:Broken" })
	eq(w.ns.Feed.FontPath(), "Fonts\\FRIZQT__.TTF")
	eq(w.fonts.TimmyUIFont.path, "Fonts\\FRIZQT__.TTF")
	eq(#w.errors, 0)
end)

test("fonts: unusable saved values go back to the default", function()
	for _, bad in ipairs({ "game:NOPE", "weird", 12, "lsm:" .. string.rep("x", 101) }) do
		local _, ns = load(nil, { font = bad })
		eq(ns.db.font, "default", tostring(bad))
	end
	local _, ns = load()
	ok(not ns.Set("font", "game:NOPE"), "refused")
	ok(ns.Set("font", "game:DAMAGE"))
	eq(ns.Feed.FontPath(), "Fonts\\K_Damage.TTF")
end)

test("fonts: picking one in the options shows a preview", function()
	local w, ns = load({ eui = EUI })
	FontSetting(w):SetValue("ellesmere")
	eq(ns.Feed.FontPath(), EUI.path)
	same(w:FeedTexts(), { "+Combat", "-Combat" }, "preview shown")
	w:Advance(10)
	FontSetting(w):SetValue("ellesmere")
	same(w:FeedTexts(), {}, "no preview when nothing changed")
end)

test("fonts: size and outline still apply on top of the chosen font", function()
	local w, ns = load({ eui = EUI })
	ns.Set("font", "ellesmere")
	ns.Set("fontSize", 32)
	ns.Set("outline", "THICKOUTLINE")
	local f = w.fonts.TimmyUIFont
	eq(f.path, EUI.path)
	eq(f.size, 32)
	eq(f.flags, "THICKOUTLINE")
end)

test("fonts: one font on the General page for all of TimmyUI's text", function()
	local w, ns = load()
	ok(FontSetting(w), "on General")
	Option(w, "alerts", "hold")
	eq(ns.Window.Control("alerts", "font"), nil, "no longer on Alerts")
	w:InstallAuctionator({ [5191] = 12345 })
	local popup = w:StartRoll(1, World.ItemLink(5191, "Cruel Barb"), { bop = false })
	ns.Mover.Unlock()
	w:Advance(0.01)
	ns.Set("font", "game:MORPHEUS")
	local morpheus = "Fonts\\MORPHEUS.TTF"
	eq(w.fonts.TimmyUIFont.path, morpheus, "the status feed (and kill feed)")
	eq(w.fonts.TimmyUILootFont.path, morpheus, "the loot roll panel")
	eq(w.fonts.TimmyUIFlightLabelFont.path, morpheus, "flight path labels")
	local price
	for _, child in ipairs(popup.children) do
		if child ~= popup.Name and child.kind == "FontString" then
			price = child
		end
	end
	eq(price.font.path, morpheus, "the price on the roll popup")
	local box = ns.Feed.Root().children[3]
	eq(box.label.font.path, morpheus, "the boxes shown while moving frames")
	eq(box.label.font.size, 12, "at their own size")
	eq(box.hint.font.size, 10)
end)
