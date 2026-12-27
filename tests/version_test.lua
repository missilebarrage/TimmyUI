-- Newer versions (Core/Version.lua): copies tell their guild and group their version; an older one hears of
-- the newest release in chat, once for each version.
local PREFIX = "|cff4fb3ffGrey Tools|r: "
local GUILD = {} -- options.guild: in one (its roster doesn't matter here)
local count = 0

local function Copy(version, extra)
	count = count + 1
	local options = { name = "Player" .. count, guid = ("Player-4372-0D%06d"):format(count), version = version }
	for key, value in pairs(extra or {}) do
		options[key] = value
	end
	return World.new(options)
end

-- Copies with versions `versions`, in a guild (unless `group` is "raid" or "party": in a group, no guild),
-- loaded, and past the moment they tell the guild and anyone is told of a newer version.
local function Clients(versions, group)
	local worlds = {}
	for index, version in ipairs(versions) do
		worlds[index] = Copy(version, { guild = not group and GUILD or nil })
	end
	local bus = World.LinkClients(worlds, group or "none")
	for _, w in ipairs(worlds) do
		w:Load(ROOT)
	end
	bus:Advance(30, 0.05)
	return bus, worlds
end

-- What `w` was told about newer versions.
local function Told(w)
	local out = {}
	for _, line in ipairs(w.printed) do
		local newer, yours = line:match("Grey Tools (%S+) is out; you have (%S+)%.")
		if newer then
			eq(line, PREFIX .. "Grey Tools " .. newer .. " is out; you have " .. yours .. ". Update it on CurseForge.")
			out[#out + 1] = newer .. " > " .. yours
		end
	end
	return out
end

-- How many version messages `w` sent to `channel`.
local function Sent(w, channel)
	local sent = 0
	for _, message in ipairs(w.addonSent) do
		sent = sent + ((message.prefix == "GreyTools" and message.channel == channel) and 1 or 0)
	end
	return sent
end

-- `w` reloads its interface: it says its version again.
local function Reload(bus, w)
	w:Fire("PLAYER_ENTERING_WORLD", false, true)
	bus:Advance(30, 0.05)
end

test("versions: a release, a test build and what isn't a version", function()
	local w = Copy()
	w:Load(ROOT)
	local Parse = w.ns.Version.Parse
	same(Parse("v0.1.21"), Parse("0.1.21"), "with or without the v")
	local numbers, release = Parse("v0.1.21")
	same(numbers, { 0, 1, 21 })
	eq(release, true)
	numbers, release = Parse("0.1.21-dev")
	same(numbers, { 0, 1, 21 })
	eq(release, false, "a development build")
	eq(select(2, Parse("v0.2.0-beta1")), false, "a test build")
	eq(Parse("@project-version@"), nil, "unpackaged")
	eq(Parse(nil), nil)
	same(Parse("v1.10.3"), { 1, 10, 3 }, "numbers, not text: 10 comes after 9")
end)

test("versions: at login the guild hears yours; an older copy is told of the newest, once", function()
	local bus, worlds = Clients({ "v0.1.21", "v0.1.22", "v0.1.9" })
	same(Told(worlds[1]), { "0.1.22 > 0.1.21" })
	same(Told(worlds[3]), { "0.1.22 > 0.1.9" }, "one line, the newest, though 0.1.21 came first")
	same(Told(worlds[2]), {}, "the newest is told nothing")
	-- Heard again (a /reload of the newest): nothing more.
	Reload(bus, worlds[2])
	same(Told(worlds[1]), { "0.1.22 > 0.1.21" })
	-- Not ours to read: a later protocol, another addon's prefix, no version. (In the game every addon's
	-- prefix comes to every listener.)
	worlds[1].addonPrefixes.OtherAddon = true
	for _, message in ipairs({ { "GreyTools", "2\t0.9.0" }, { "OtherAddon", "1\t0.9.0" }, { "GreyTools", "1\tsoon" } }) do
		bus.pending[#bus.pending + 1] = { from = worlds[2], prefix = message[1], text = message[2], channel = "GUILD" }
	end
	bus:Advance(30, 0.05)
	same(Told(worlds[1]), { "0.1.22 > 0.1.21" })
	eq(#worlds[1].errors, 0, tostring(worlds[1].errors[1]))
end)

test("versions: whoever comes online late hears it from one answer; at most one a minute", function()
	local bus, worlds = Clients({ "v0.1.22", "v0.1.22" })
	math.randomseed(7)
	local late = Copy("v0.1.21", { guild = GUILD })
	bus:Join(late)
	late:Load(ROOT)
	bus:Advance(30, 0.01)
	eq(Sent(worlds[1], "GUILD") + Sent(worlds[2], "GUILD"), 3, "the two at login, then one answer")
	same(Told(late), { "0.1.22 > 0.1.21" })
	-- Its /reload soon after: answered within the minute, so not again; a minute on, again.
	Reload(bus, late)
	eq(Sent(worlds[1], "GUILD") + Sent(worlds[2], "GUILD"), 3, "not again within the minute")
	bus:Advance(60, 0.05)
	Reload(bus, late)
	eq(Sent(worlds[1], "GUILD") + Sent(worlds[2], "GUILD"), 4, "a minute on: answered again")
	same(Told(late), { "0.1.22 > 0.1.21" }, "told once all the same")
	-- An even newer one comes online: told of it too, and so are the 0.1.22s.
	local newer = Copy("0.1.23", { guild = GUILD })
	bus:Join(newer)
	newer:Load(ROOT)
	bus:Advance(30, 0.01)
	same(Told(late), { "0.1.22 > 0.1.21", "0.1.23 > 0.1.21" })
	same(Told(worlds[1]), { "0.1.23 > 0.1.22" })
end)

test("versions: a test or development build doesn't make anyone update, and answers no one", function()
	local _, worlds = Clients({ "v0.1.21", "0.1.30-dev", "v0.2.0-beta1" })
	same(Told(worlds[1]), {}, "a dev build or a beta is no newer version")
	local _, others = Clients({ "0.1.21-dev", "v0.1.20" })
	same(Told(others[2]), {}, "nor does it answer an older release")
	eq(Sent(others[1], "GUILD"), 1, "it says its version")
	same(Told(others[1]), {}, "0.1.20 is older than its own 0.1.21")
end)

test("versions: a raid hears it as one logs in in it, and as one joins later; again after leaving", function()
	local bus, worlds = Clients({ "v0.1.22", "v0.1.21" }, "raid")
	eq(Sent(worlds[2], "RAID"), 1, "at login, already in the raid")
	same(Told(worlds[2]), { "0.1.22 > 0.1.21" })
	eq(Sent(worlds[1], "GUILD"), 0, "no guild")
	local joiner = Copy("v0.1.20")
	joiner:Load(ROOT)
	joiner:Advance(30)
	eq(#joiner.addonSent, 0, "nobody to tell yet")
	bus:Join(joiner)
	bus:Advance(30, 0.05)
	eq(Sent(joiner, "RAID"), 1, "said as it joined")
	same(Told(joiner), { "0.1.22 > 0.1.20" }, "the newest of the two answers")
	table.remove(bus.worlds, 3)
	joiner:SetGroup("none", {})
	bus:Relink()
	joiner:Advance(5)
	bus:Join(joiner)
	bus:Advance(30, 0.01)
	eq(Sent(joiner, "RAID"), 2, "said again as it came back")
end)

test("versions: a party too; the warning switched off", function()
	local bus, worlds = Clients({ "v0.1.22", "v0.1.21" }, "party")
	eq(Sent(worlds[2], "PARTY"), 1)
	same(Told(worlds[2]), { "0.1.22 > 0.1.21" })
	local quiet = Copy("v0.1.19")
	quiet:Load(ROOT)
	quiet.ns.Set("versionWarning", false)
	bus:Join(quiet)
	bus:Advance(30, 0.01)
	same(Told(quiet), {}, "switched off")
	eq(Option(quiet, "general", "versionWarning"):GetValue(), false, "on the General page")
	quiet.ns.Window.Close()
	quiet.ns.Set("versionWarning", true)
	local newest = Copy("v0.1.23")
	bus:Join(newest)
	newest:Load(ROOT)
	bus:Advance(30, 0.01)
	same(Told(quiet), { "0.1.23 > 0.1.19" }, "on again: told of what comes next")
end)

test("versions: one copy answers a player again a minute on; an unpackaged copy says nothing", function()
	local bus, worlds = Clients({ "v0.1.22", "v0.1.21" })
	eq(Sent(worlds[1], "GUILD"), 2, "said at login, and answered")
	bus:Advance(61, 0.05)
	Reload(bus, worlds[2])
	eq(Sent(worlds[1], "GUILD"), 3, "the same one answers again")
	local plain = Copy("@project-version@", { guild = GUILD })
	bus:Join(plain)
	plain:Load(ROOT)
	bus:Advance(30, 0.05)
	eq(#plain.addonSent, 0, "no version to say")
	eq(#plain.errors, 0)
end)

test("versions: logging in alone and joining a group at once: the group hears it once", function()
	local bus = Clients({ "v0.1.22" }, "raid")
	local quick = Copy("v0.1.21")
	quick:Load(ROOT)
	quick:Advance(3)
	bus:Join(quick)
	bus:Advance(30, 0.05)
	eq(Sent(quick, "RAID"), 1)
end)

-- The version window on `w`: "Section: name version" for each row, as people read it.
local function Window(w)
	local out = {}
	for _, section in ipairs(w.ns.VersionWindow.Shown().sections) do
		for _, row in ipairs(section.rows) do
			local name = (row.name or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
			out[#out + 1] = section.title .. ": " .. name .. (row.version ~= "" and " " .. row.version or "")
		end
	end
	return out
end

-- Copies named `names` with versions `versions` in a raid with `others` (no Grey Tools), past their logins.
local function Raid(names, versions, others)
	local worlds = {}
	for index, version in ipairs(versions) do
		worlds[index] = Copy(version, { name = names[index] })
	end
	local bus = World.LinkClients(worlds, "raid", others)
	for _, w in ipairs(worlds) do
		w:Load(ROOT)
	end
	bus:Advance(30, 0.05)
	return bus, worlds
end

test("version window: /grey version asks the raid; older first, then up to date, test builds, no answer", function()
	local bus, worlds = Raid(
		{ "Corin", "Brenna", "Wren", "Tim" },
		{ "v0.1.22", "v0.1.22", "v0.1.21", "0.1.23-dev" },
		{ { name = "Odo", class = "ROGUE" }, { name = "Zara", class = "PRIEST" } }
	)
	-- Zara's Grey Tools is from before the question: it only said its version as she joined.
	bus.pending[#bus.pending + 1] =
		{ from = { playerName = "Zara" }, prefix = "GreyTools", text = "1\t0.1.20", channel = "RAID" }
	bus:Advance(1, 0.05)
	local corin = worlds[1]
	corin:Slash("version")
	local shown = corin.ns.VersionWindow.Shown()
	ok(shown.shown, "a window, not chat")
	eq(shown.subtitle, "Asking your group...")
	ok(not shown.again:IsEnabled(), "Ask again waits for the answers")
	same(Window(corin), {
		"OLDER: Zara 0.1.20",
		"OLDER: Wren 0.1.21",
		"UP TO DATE: Brenna 0.1.22",
		"UP TO DATE: Corin 0.1.22",
		"TEST BUILDS: Tim 0.1.23-dev",
		"NO ANSWER: Odo ...",
	}, "at once, what each said as they logged in; Odo, none yet")
	bus:Advance(5, 0.05)
	shown = corin.ns.VersionWindow.Shown()
	eq(shown.subtitle, "5 of 6 answered")
	same(Window(corin), {
		"OLDER: Zara 0.1.20",
		"OLDER: Wren 0.1.21",
		"UP TO DATE: Brenna 0.1.22",
		"UP TO DATE: Corin 0.1.22",
		"TEST BUILDS: Tim 0.1.23-dev",
		"NO ANSWER: Odo",
	})
	same(shown.sections[1].rows[1].color, { 1, 0.55, 0.25, 1 }, "older in orange")
	same(shown.sections[2].rows[1].color, { 0.4, 0.86, 0.4, 1 }, "up to date in green")
	ok(shown.again:IsEnabled())
	same(corin.printed, {}, "nothing in chat")
	corin:Slash("version")
	ok(not corin.ns.VersionWindow.IsShown(), "again: shut")
end)

test("version window: Ask again asks once more; each copy answers each question once, a moment later", function()
	local bus, worlds = Raid({ "Corin", "Brenna", "Wren" }, { "v0.1.22", "v0.1.22", "v0.1.22" })
	local corin = worlds[1]
	local function Answers(w)
		local sent = 0
		for _, message in ipairs(w.addonSent) do
			sent = sent + (message.text:match("^2\t%d") and 1 or 0)
		end
		return sent
	end
	corin:Slash("version")
	bus:Advance(0.4, 0.05)
	eq(Answers(worlds[2]) + Answers(worlds[3]), 0, "not at once")
	corin.ns.Version.Ask()
	bus:Advance(4, 0.05)
	same({ Answers(worlds[2]), Answers(worlds[3]) }, { 1, 1 }, "once each, though asked twice")
	eq(Answers(corin), 0, "you don't answer yourself")
	corin.ns.VersionWindow.Shown().again:Click()
	eq(corin.ns.VersionWindow.Shown().subtitle, "Asking your group...")
	bus:Advance(5, 0.05)
	same({ Answers(worlds[2]), Answers(worlds[3]) }, { 2, 2 })
	eq(corin.ns.VersionWindow.Shown().subtitle, "3 of 3 answered")
end)

test("version window: out of a group, yours; in a boss fight, it can't ask", function()
	local solo = Copy("v0.1.22")
	solo:Load(ROOT)
	solo:Slash("version")
	eq(solo.ns.VersionWindow.Shown().subtitle, "Not in a group")
	same(Window(solo), { "UP TO DATE: " .. solo.playerName .. " 0.1.22" })
	local _, worlds = Raid({ "Corin", "Brenna" }, { "v0.1.22", "v0.1.22" })
	worlds[1].addonLockdown = true
	worlds[1]:Slash("version")
	eq(worlds[1].ns.VersionWindow.Shown().subtitle, "Can't ask now (a boss fight?)")
	ok(worlds[1].ns.VersionWindow.Shown().again:IsEnabled(), "to try again after it")
end)

test("version window: an answer in someone else's name is left out", function()
	local bus, worlds = Raid({ "Corin", "Brenna" }, { "v0.1.22", "v0.1.21" }, { { name = "Odo", class = "ROGUE" } })
	local corin, brenna = worlds[1], worlds[2]
	corin:Slash("version")
	bus.pending[#bus.pending + 1] = {
		from = { playerName = "Odo" },
		prefix = "GreyTools",
		text = "2\t0.1.30\t" .. brenna.playerGUID,
		channel = "RAID",
	}
	bus:Advance(5, 0.05)
	same(Window(corin), { "OLDER: Brenna 0.1.21", "UP TO DATE: Corin 0.1.22", "NO ANSWER: Odo" })
	same(Told(corin), {}, "nor is anyone told of 0.1.30")
end)

test(
	"version window: from the answers alone; questions to the guild, or again within seconds, aren't answered",
	function()
		local bus, worlds = Raid({ "Brenna", "Wren" }, { "v0.1.22", "v0.1.21" }, { { name = "Odo", class = "ROGUE" } })
		-- Corin comes along later: he heard nobody's login, so only answers can tell him.
		local corin = Copy("v0.1.22", { name = "Corin" })
		bus:Join(corin)
		corin:Load(ROOT)
		bus:Advance(30, 0.05)
		-- Brenna asks too, at the same moment: each answers the other.
		corin:Slash("version")
		worlds[1]:Slash("version")
		-- Corin's question again a second later (another addon's, or a fake): not answered twice.
		bus:Advance(1, 0.05)
		bus.pending[#bus.pending + 1] = { from = corin, prefix = "GreyTools", text = "2\t?", channel = "RAID" }
		bus:Advance(2.5, 0.05)
		eq(corin.ns.VersionWindow.Shown().subtitle, "Asking your group...")
		local filled =
			{ "OLDER: Wren 0.1.21", "UP TO DATE: Brenna 0.1.22", "UP TO DATE: Corin 0.1.22", "NO ANSWER: Odo ..." }
		same(Window(corin), filled, "filled in as they come")
		bus:Advance(2.5, 0.05)
		same(
			Window(corin),
			{ "OLDER: Wren 0.1.21", "UP TO DATE: Brenna 0.1.22", "UP TO DATE: Corin 0.1.22", "NO ANSWER: Odo" }
		)
		same(
			Window(worlds[1]),
			{ "OLDER: Wren 0.1.21", "UP TO DATE: Brenna 0.1.22", "UP TO DATE: Corin 0.1.22", "NO ANSWER: Odo" }
		)
		local function Answers(w)
			local sent = 0
			for _, message in ipairs(w.addonSent) do
				sent = sent + (message.text:match("^2\t%d") and 1 or 0)
			end
			return sent
		end
		same({ Answers(corin), Answers(worlds[1]), Answers(worlds[2]) }, { 1, 1, 2 }, "Wren answers each asker once")
		-- Odo leaves with the window open: his row goes.
		table.remove(bus.others, 1)
		bus:Relink()
		same(Window(corin), { "OLDER: Wren 0.1.21", "UP TO DATE: Brenna 0.1.22", "UP TO DATE: Corin 0.1.22" })
		local titles = 0
		for _ in pairs(corin.ns.VersionWindow.Shown().sections) do
			titles = titles + 1
		end
		eq(titles, 2, "No answer's heading gone with him")
		-- Two headings and three rows (20 each), the title strip (30 + 8), the edge (14) and Ask again's (36).
		eq(corin.ns.VersionWindow.Shown().frame:GetHeight(), 30 + 8 + 100 + 14 + 36)
		-- A question to the guild isn't one: nobody answers it.
		local guild = Copy("v0.1.22", { guild = GUILD })
		local other = Copy("v0.1.21", { guild = GUILD })
		local guildmates = World.LinkClients({ guild, other }, "none")
		guild:Load(ROOT)
		other:Load(ROOT)
		guildmates:Advance(30, 0.05)
		guildmates.pending[#guildmates.pending + 1] =
			{ from = guild, prefix = "GreyTools", text = "2\t?", channel = "GUILD" }
		guildmates:Advance(5, 0.05)
		eq(Answers(other), 0)
	end
)
