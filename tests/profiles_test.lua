-- Profiles: settings saved by name, one per character, switched at once.

local ALT = "Player-4372-00000002"
local OTHER = "Player-4372-00000003"

local function Copy(value)
	if type(value) ~= "table" then
		return value
	end
	local out = {}
	for key, inner in pairs(value) do
		out[key] = Copy(inner)
	end
	return out
end

-- Logs character `name` (GUID `guid`) in with saved variables `sv`.
local function As(guid, name, sv, options)
	options = options or {}
	options.guid, options.name = guid, name
	return load(options, Copy(sv))
end

local function Changes(ns)
	local seen = {}
	ns.On("SETTING_CHANGED", function(key)
		seen[#seen + 1] = key
	end)
	return seen
end

test("profiles: an install from before keeps its settings as the Default profile", function()
	local w, ns = load(nil, {
		schema = 1,
		hold = 5,
		killFeed = true,
		x = 40,
		rules = { { event = "buffGained", spells = { 10060 }, text = "PI!" } },
		craft = { schema = 2, settings = { listOverlay = true, sortMode = "profit" } },
	})
	local saved = w.env.TimmyUIDB
	local profile = saved.profiles.Default
	eq(ns.Profiles.Current(), "Default")
	eq(profile.hold, 5)
	eq(profile.killFeed, true)
	eq(profile.x, 40)
	eq(#profile.rules, 1, "its messages")
	eq(profile.rules[1].text, "PI!")
	same({ saved.hold, saved.killFeed, saved.rules }, {}, "the account keeps none of them")
	eq(ns.db.hold, 5, "everything reads them as before")
	eq(ns.Feed.Root().points[1][4], 40, "the feed where it was")
	eq(ns.Craft.Database.Get("sortMode"), "profit", "the Professions settings too")
	eq(profile.craft.sortMode, "profit", "now in the profile")
	eq(profile.craft.listOverlay, true)
	eq(saved.craft.settings, nil, "not kept twice")
	eq(saved.setupDone, true, "no setup wizard")
	local characters = ns.Profiles.Characters()
	eq(#characters, 1)
	same({ characters[1].name, characters[1].realm, characters[1].class }, { "Tim", "Forever", "MAGE" })
	ok(characters[1].me)
	eq(#w.errors, 0)
end)

test("profiles: the Professions settings join the profile whichever part loads first", function()
	for _, reverse in ipairs({ false, true }) do
		local w, ns = load({ reverseEvents = reverse }, {
			schema = 1,
			craft = { schema = 2, settings = { sortMode = "profit" } },
		})
		eq(ns.Craft.Database.Get("sortMode"), "profit", reverse and "the other order" or "one order")
		eq(w.env.TimmyUIDB.profiles.Default.craft.sortMode, "profit")
		eq(w.env.TimmyUIDB.craft.settings, nil)
		ns.Craft.Database.Set("sortMode", "category")
		eq(w.env.TimmyUIDB.profiles.Default.craft.sortMode, "category", "changes go to the profile")
		local again, ns2 = load({ reverseEvents = not reverse }, Copy(w.env.TimmyUIDB))
		eq(ns2.Craft.Database.Get("sortMode"), "category", "kept")
		eq(again.env.TimmyUIDB.craft.settings, nil, "the part's own not made again")
	end
end)

test("profiles: New copies the profile in use under this character's name, and this character uses it", function()
	local w, ns = load()
	ns.Set("hold", 6)
	eq(ns.Profiles.New(), "Tim")
	eq(ns.Profiles.Current(), "Tim")
	eq(w.env.TimmyUIDB.profileKeys[w.playerGUID], "Tim")
	eq(ns.db.hold, 6, "a copy: the same settings")
	ns.Set("hold", 2)
	ns.AddRule({ event = "buffGained", spells = { 10060 }, text = "PI" })
	ns.Craft.Database.Set("sortMode", "profit")
	local default = ns.Profiles.Get("Default")
	eq(default.hold, 6, "the copy's changes stay in it")
	eq(#default.rules, 2, "its messages too")
	eq(default.craft.sortMode, "category", "and its Professions settings")
	eq(ns.Profiles.New(), "Tim 2", "a free name")
	eq(ns.Profiles.New("  Raid  |cffff0000night|r  "), "Raid night", "names are cleaned")
	same(ns.Profiles.Names(), { "Default", "Raid night", "Tim", "Tim 2" })
end)

test("profiles: switching applies every setting, frame and message at once", function()
	local w, ns = load()
	ns.Profiles.New("Healer")
	ns.Set("xpBar", false)
	ns.Set("killFeed", true)
	ns.Set("x", 100)
	ns.Set("font", "game:ARIALN")
	ns.UpdateRule(1, { enabled = false })
	ns.Craft.Database.Set("pricesTab", true)
	ns.Profiles.Use("Default")
	local seen = Changes(ns)
	local crafted = {}
	ns.Craft.Events.On("CF_SETTINGS_CHANGED", function(key)
		crafted[#crafted + 1] = key
	end)
	local profileChanged
	ns.On("PROFILE_CHANGED", function(name)
		profileChanged = name
	end)
	ok(ns.Profiles.Use("Healer"))
	table.sort(seen)
	same(seen, { "font", "killFeed", "x", "xpBar" }, "only what differs")
	same(crafted, { "pricesTab" })
	eq(profileChanged, "Healer")
	eq(ns.Feed.Root().points[1][4], 100, "the feed moved")
	ok(ns.KillFeed.Frame():IsShown(), "the kill feed came")
	eq(w.fonts.TimmyUIFont.path, "Fonts\\ARIALN.TTF", "the font")
	w:EnterCombat()
	same(w:FeedTexts(), {}, "+Combat is off in this profile")
	w:LeaveCombat()
	w:Advance(5)
	OpenTab(w, "alerts", "messages")
	local row = ns.MessagesPage.Rows()[1]
	ok(not row.enabled:GetChecked(), "the Messages tab shows this profile's")
	ok(ns.Profiles.Use("Default"))
	ok(row.enabled:GetChecked(), "and follows the switch")
	ns.Window.Close()
	w:EnterCombat()
	same(w:FeedTexts(), { "+Combat" }, "and on in the other")
	w:LeaveCombat()
	ok(not ns.KillFeed.Frame():IsShown())
	eq(ns.Feed.Root().points[1][4], 0)
	eq(#w.errors, 0)
end)

test("profiles: each character keeps its own; new characters use the profile for new characters", function()
	local w, ns = load()
	ns.Profiles.New("Mage")
	ns.Set("hold", 9)
	local sv = w.env.TimmyUIDB
	local w2, ns2 = As(ALT, "Alchy", sv)
	eq(ns2.Profiles.Current(), "Default", "a new character")
	eq(ns2.db.hold, 3)
	local names = {}
	for _, info in ipairs(ns2.Profiles.Characters()) do
		names[#names + 1] = info.name .. "=" .. info.profile
	end
	same(names, { "Alchy=Default", "Tim=Mage" }, "this character first")
	ok(ns2.Profiles.Assign(w.playerGUID, "Default"), "another character's pick")
	ok(ns2.Profiles.SetDefault("Mage"))
	local _, ns3 = As(w.playerGUID, "Tim", w2.env.TimmyUIDB)
	eq(ns3.Profiles.Current(), "Default", "picked for it while away")
	local _, ns4 = As(OTHER, "Bob", w2.env.TimmyUIDB)
	eq(ns4.Profiles.Current(), "Mage", "the new profile for new characters")
	eq(ns4.db.hold, 9)
	ok(ns4.Profiles.Forget(ALT))
	eq(#ns4.Profiles.Characters(), 2, "forgotten")
	ok(not ns4.Profiles.Forget(OTHER), "not this one")
end)

test("profiles: on WoW Forever, characters by first name and surname; no realm", function()
	local w, ns = load({ surname = "Ashvale" })
	eq(ns.Profiles.PlayerName(), "Tim", "outside Forever the second name is a realm")
	w.env.RegionalUniqueNamesEnabled = function()
		return true
	end
	eq(ns.Profiles.PlayerName(), "Tim Ashvale")
	ns.Profiles.Login()
	local me = ns.Profiles.Characters()[1]
	same({ me.name, me.realm }, { "Tim Ashvale", nil })
	eq(ns.Profiles.New(), "Tim Ashvale", "a new profile has the full name")
end)

test("profiles: the game doesn't say who the character is yet: its profile at login", function()
	local w, ns = load()
	ns.Profiles.New("Mage")
	ns.Set("killFeed", true)
	local w2, ns2 = load({ guidLate = true }, Copy(w.env.TimmyUIDB))
	eq(ns2.Profiles.Current(), "Mage")
	eq(ns2.db.killFeed, true)
	ok(ns2.KillFeed.Frame():IsShown(), "the parts start with it")
	eq(#w2.errors, 0)
end)

test("profiles: rename, delete, copy from and reset", function()
	local w, ns = load()
	ns.Profiles.New("Tank")
	ns.Set("hold", 7)
	ns.Profiles.Use("Default")
	eq(ns.Profiles.Rename("Default", "Main"), "Main")
	eq(ns.Profiles.Current(), "Main")
	eq(w.env.TimmyUIDB.profileKeys[w.playerGUID], "Main", "the characters' picks follow")
	eq(ns.Profiles.DefaultName(), "Main", "new characters' too")
	same({ ns.Profiles.Rename("Main", "tank") }, { nil, "TAKEN" }, "names differ in more than case")
	same({ ns.Profiles.Rename("Main", "   ") }, { nil, "EMPTY" })
	eq(ns.Profiles.Rename("Main", "main"), "main", "its own name in another case")
	ns.Profiles.Rename("main", "Main")
	same({ ns.Profiles.Delete("Main") }, { false, "DEFAULT" }, "not the one new characters use")
	ok(ns.Profiles.CopyFrom("Tank"))
	eq(ns.db.hold, 7, "Tank's settings")
	ns.Set("hold", 4)
	eq(ns.Profiles.Get("Tank").hold, 7, "a copy")
	ns.Profiles.Use("Tank")
	ok(ns.Profiles.Delete("Tank"))
	eq(ns.Profiles.Current(), "Main", "back to the profile for new characters")
	eq(ns.db.hold, 4)
	eq(w.env.TimmyUIDB.profileKeys[w.playerGUID], nil, "its pick gone with it")
	ns.Set("xpBar", true)
	ok(ns.Profiles.Reset())
	eq(ns.db.xpBar, false, "every feature off")
	eq(ns.db.hold, 3)
	ok(not ns.Rules()[1].enabled, "the combat messages off")
	eq(#w.errors, 0)
end)

test("profiles: not in combat", function()
	local w, ns = load()
	ns.Profiles.New("Two")
	w:EnterCombat()
	same({ ns.Profiles.Use("Default") }, { false, "COMBAT" })
	same({ ns.Profiles.New() }, { nil, "COMBAT" })
	same({ ns.Profiles.Reset() }, { false, "COMBAT" })
	same({ ns.Profiles.CopyFrom("Default") }, { false, "COMBAT" })
	eq(ns.Profiles.Current(), "Two")
	w.printed = {}
	w:Slash("profile default")
	eq(w.printed[1], "|cff4fb3ffGrey Tools|r: Profiles switch after combat.")
end)

test("profiles: /grey profile lists them and switches", function()
	local w, ns = load()
	ns.Profiles.New("Healer")
	w.printed = {}
	w:Slash("profile")
	eq(
		w.printed[1],
		"|cff4fb3ffGrey Tools|r: Profile: Healer. Profiles: Default, Healer. /grey profile <name> switches."
	)
	w:Slash("profile default")
	eq(ns.Profiles.Current(), "Default", "any case")
	eq(w.printed[2], '|cff4fb3ffGrey Tools|r: Now using profile "Default".')
	w:Slash("profile Nope")
	eq(w.printed[3], '|cff4fb3ffGrey Tools|r: No profile named "Nope".')
end)

test("profiles: saved ones are checked as TimmyUI loads", function()
	local _, ns = load(nil, {
		schema = 2,
		profiles = {
			Default = { hold = 99, rules = "junk" },
			["  Spaced  "] = { killFeed = true },
			spaced = { killFeed = false },
			Broken = "nope",
		},
		defaultProfile = "Missing",
		profileKeys = { ["Player-4372-00000001"] = "Gone", [ALT] = "Spaced", [5] = "Default" },
		characters = { [ALT] = { name = "Alchy", class = 3 }, bad = "x" },
	})
	same(ns.Profiles.Names(), { "Default", "Spaced" }, "names cleaned, one per name")
	eq(ns.Profiles.DefaultName(), "Default")
	eq(ns.Profiles.Current(), "Default", "a pick of a profile that's gone: the default")
	eq(ns.db.hold, 10, "clamped")
	eq(#ns.Rules(), 2, "the two combat messages")
	eq(ns.Profiles.For(ALT), "Spaced")
	local alchy
	for _, info in ipairs(ns.Profiles.Characters()) do
		if info.guid == ALT then
			alchy = info
		end
	end
	eq(alchy.class, nil, "a bad class dropped")
	eq(#ns.Profiles.Characters(), 2)
end)

------------------------------------------------------------------------------
-- The Profiles page

local function Page(w, ns)
	OpenTab(w, "profiles")
	return ns.ProfilesPage.Controls()
end

test("profiles page: the sidebar's Profiles row, the profile in use named under TimmyUI", function()
	local _, ns = load()
	ns.Window.Open()
	local rows = ns.Window.FixedRows()
	eq(rows[3].text:GetText(), "Profiles")
	rows[3]:Click()
	eq(ns.Window.Current(), "profiles")
	ok(rows[3].bar:IsShown(), "picked")
	local frame = ns.Window.Frame()
	local line
	for _, region in ipairs({ frame:GetChildren() }) do
		for _, text in ipairs({ region:GetRegions() }) do
			if text.text == "Profile: Default" then
				line = text
			end
		end
	end
	ok(line, "the sidebar says which profile")
	ns.Profiles.New("Mage")
	eq(line.text, "Profile: Mage")
end)

test("profiles page: switch, New, rename; the window shows the profile's values", function()
	local w, ns = load()
	ns.Profiles.New("Mage")
	ns.Set("hold", 8)
	ns.Profiles.Use("Default")
	local controls = Page(w, ns)
	eq(controls.uses:GetText(), "Tim uses")
	eq(controls.profile:GetText(), "Default")
	eq(controls.used:GetText(), "Used by Tim.")
	controls.profile:Pick("Mage")
	eq(ns.Profiles.Current(), "Mage")
	eq(controls.name:GetText(), "Mage")
	eq(controls.used:GetText(), "Used by Tim.")
	ok(controls.delete:IsEnabled(), "Mage can be deleted")
	local hold = Option(w, "alerts", "hold")
	eq(hold.box:GetText(), "8.0 s", "the settings show Mage's")
	ns.Profiles.Use("Default")
	eq(hold.box:GetText(), "3.0 s", "and follow a switch")
	controls = Page(w, ns)
	controls.new:Click()
	eq(ns.Profiles.Current(), "Tim")
	ok(controls.name:HasFocus(), "its name ready to change")
	controls.name:SetText("Leveling")
	controls.name:ClearFocus()
	eq(ns.Profiles.Current(), "Leveling")
	controls.name:SetFocus()
	controls.name:SetText("mage")
	controls.name:ClearFocus()
	eq(ns.Profiles.Current(), "Leveling", "a name that's taken")
	eq(controls.name:GetText(), "Leveling")
	eq(ns.ProfilesPage.Status(), 'There is already a profile named "mage".')
end)

test("profiles page: Copy from, Reset and Delete ask first", function()
	local w, ns = load()
	ns.Profiles.New("Mage")
	ns.Set("hold", 8)
	ns.Profiles.Use("Default")
	local controls = Page(w, ns)
	ok(not controls.delete:IsEnabled(), "not the profile for new characters")
	controls.copy:Click()
	local entries = ns.Widgets.MenuEntries()
	eq(#entries, 1, "the other profiles")
	ns.Widgets.ClickMenu("Mage")
	local cover = ns.Window.Frame().confirmCover
	ok(cover:IsShown(), "asks")
	eq(cover.title:GetText(), 'Copy from "Mage"?')
	eq(ns.db.hold, 3, "nothing yet")
	cover.cancel:Click()
	eq(ns.db.hold, 3, "cancelled")
	controls.copy:Click()
	ns.Widgets.ClickMenu("Mage")
	cover.ok:Click()
	eq(ns.db.hold, 8, "copied")
	controls.reset:Click()
	eq(cover.title:GetText(), 'Reset "Default"?')
	cover:Click()
	ok(not cover:IsShown(), "a click beside it cancels")
	eq(ns.db.hold, 8)
	controls.reset:Click()
	cover.ok:Click()
	eq(ns.db.hold, 3, "reset")
	controls.profile:Pick("Mage")
	ok(controls.delete:IsEnabled())
	controls.delete:Click()
	eq(cover.title:GetText(), 'Delete "Mage"?')
	cover.ok:Click()
	eq(ns.Profiles.Get("Mage"), nil)
	eq(ns.Profiles.Current(), "Default")
	controls.reset:Click()
	ns.Window.Close()
	ns.Window.Open()
	ok(not cover:IsShown(), "no question left open")
	eq(ns.db.hold, 3)
end)

test("profiles page: the other characters, each with its profile; new characters' profile", function()
	local w, ns = load()
	ns.Profiles.New("Mage")
	local w2, ns2 = As(ALT, "Alchy", w.env.TimmyUIDB, { class = "PRIEST" })
	local controls, rows = Page(w2, ns2)
	eq(#rows, 1, "the other character")
	eq(rows[1].name:GetText(), "|cff3fc7ebTim|r", "in its class colour")
	eq(rows[1].profile:GetText(), "Mage")
	rows[1].profile:Pick("Default")
	eq(ns2.Profiles.For(w.playerGUID), "Default")
	eq(ns2.Profiles.Current(), "Default", "this character didn't change")
	eq(controls.default:GetText(), "Default")
	controls.default:Pick("Mage")
	eq(ns2.Profiles.DefaultName(), "Mage")
	rows[1].forget:Click()
	ok(not rows[1]:IsShown(), "forgotten")
	eq(#w2.errors, 0)
end)

test("profiles: an alt's profession cooldowns saved with a first name take the full name the profiles know", function()
	local alt = "Player-1-0000BBBB"
	local _, ns = load({ surname = "Ashvale" }, {
		characters = { [alt] = { name = "Ana Brindle", class = "PRIEST" } },
		craft = {
			schema = 2,
			cooldowns = {
				[alt] = { name = "Ana", realm = "Realm", class = "PRIEST", ready = { transmute = 1 }, told = {} },
			},
		},
	})
	local names = {}
	for _, entry in ipairs(ns.Craft.Cooldowns.Characters()) do
		names[#names + 1] = entry.name
	end
	same(names, { "Ana Brindle" })
end)
