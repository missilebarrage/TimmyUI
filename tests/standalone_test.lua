-- TimmyUI on its own: no EllesmereUI, no SharedMedia, no Auctionator, no DungeonJournal. Every
-- feature works with TimmyUI's own look, the game's fonts and the game's sounds; EllesmereUI is
-- only ever used where TimmyUI offers something extra with it, and never required.

-- A world with every feature and option on (as Check All in the wizard, and more), a word on the
-- loot filter's list, and no optional addon.
local function AllOn()
	local _, probe = load({ fresh = true })
	local sv = { lootFilterWords = { "Waylaid Crate" } }
	for key, value in pairs(probe.DEFAULTS) do
		if value == false then
			sv[key] = true
		end
	end
	return load(nil, sv)
end

test("standalone: everything on, no optional addon: every page and tab opens, samples show", function()
	local w, ns = AllOn()
	ok(w.env.EllesmereUI == nil and w.env.EllesmereUIDB == nil, "no EllesmereUI")
	ok(w.env.LibStub == nil, "no SharedMedia")
	eq(ns.db.lootFilter, true)
	local opened = 0
	for _, page in ipairs(ns.SettingsPages.Ordered()) do
		ok(ns.Window.Open(page.key), "page " .. page.key)
		opened = opened + 1
		for _, tab in ipairs(page.tabs or {}) do
			ok(ns.Window.Open(page.key, tab.key), page.key .. " > " .. tab.key)
		end
	end
	ok(opened > 15, "the pages are there")
	ns.Window.Close()
	w:Slash("test")
	w:Slash("status")
	w:Advance(2)
	eq(#w.errors, 0)
end)

test("standalone: TimmyUI's own accent, the game's fonts and the game's sounds", function()
	local w, ns = AllOn()
	same({ ns.Theme.Accent() }, { 0.863, 0.655, 0.498 }, "TimmyUI's accent")
	eq(ns.Theme.FontPath(), ns.Fonts.DefaultPath(), "the window's font: TimmyUI's, the game's standard one")
	local fonts = {}
	for _, choice in ipairs(ns.Fonts.Choices()) do
		fonts[#fonts + 1] = choice[1]
	end
	same(fonts, {
		"default",
		"game:2002",
		"game:ARIALN",
		"game:DAMAGE",
		"game:FRIZQT",
		"game:MORPHEUS",
		"game:SKURRI",
	}, "the game's fonts")
	local sounds = ns.Sounds.Choices()
	eq(#sounds, 9, "the game's own sounds")
	ns.Sounds.Play(sounds[1].key)
	same(w.soundFiles[#w.soundFiles], { 567416, "Master" }, "played by file ID")
	-- A buff message's sound goes to the game by its file ID (it plays it in combat too).
	ns.AddRule({ event = "buffGained", spells = { 10060 }, text = "PI!", sound = "game:566652" })
	local registered = false
	for _, entry in pairs(w.auraSounds) do
		registered = registered or (entry.info.spellID == 10060 and entry.info.soundFileID == 566652)
	end
	ok(registered, "registered with the game")
end)

test("standalone: the auction sales icon joins the game's own minimap icons", function()
	local w, ns = AllOn()
	ns.SalesIcon.Preview()
	local button = ns.SalesIcon.Button()
	eq(button.home, "blizzard")
	eq(button:GetParent(), w.env.MinimapCluster.IndicatorFrame)
	ok(button:IsShown())
end)

-- Lua source without comments and the insides of strings (so text that names EllesmereUI doesn't
-- count, only code that uses it).
local function Code(line)
	line = line:gsub("\\.", "x")
	line = line:gsub('"[^"]*"', '""'):gsub("'[^']*'", "''")
	return (line:gsub("%-%-.*$", ""))
end

test("standalone: EllesmereUI is used only at its optional integration points; the TOC never needs it", function()
	-- Each guarded: it is used only when loaded, and TimmyUI has its own otherwise.
	local allowed = {
		"Alerts/Sounds.lua", -- its alert sounds join the list
		"Core/Fonts.lua", -- "EllesmereUI font"
		"Core/Popover.lua", -- its accent colour
		"Dungeons/JournalTracker.lua", -- its accent colour, followed live
		"Loot/LootFilter.lua", -- reads whether its Quick Loot is on
		"Settings/Theme.lua", -- follows its accent colour
	}
	local toc = assert(io.open(ROOT .. "/TimmyUI/TimmyUI.toc"))
	local found, seen = {}, {}
	for entry in toc:lines() do
		entry = entry:gsub("\r", "")
		if entry:match("^##%s*Dependencies") or entry:match("^##%s*RequiredDeps") or entry:match("^##%s*Dep%s*:") then
			error("the TOC requires an addon: " .. entry)
		end
		if entry ~= "" and not entry:match("^#") then
			local path = entry:gsub("\\", "/")
			local file = assert(io.open(ROOT .. "/TimmyUI/" .. path))
			for line in file:lines() do
				if Code(line):find("%f[%w_]EllesmereUI") and not seen[path] then
					seen[path] = true
					found[#found + 1] = path
				end
			end
			file:close()
		end
	end
	toc:close()
	table.sort(found)
	same(found, allowed)
end)
