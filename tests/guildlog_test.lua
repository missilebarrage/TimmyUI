-- Guild > Changelog: the guild's members saved and compared at each login, /reload and while playing
-- (Guild/Log.lua), and the window that shows who joined and left (Guild/LogWindow.lua). The harness's
-- clock starts on November 21, 2026 at 10:29 PM.

local HOUR = 3600
local DAY = 24 * HOUR

local TIM = { name = "Tim Ashvale", classID = 8, level = 60, guildRank = "Guild Master" }
local ANA = { name = "Ana Brindle", classID = 5, level = 60, guildRank = "Officer", memberNote = "alt of Weaver" }
local BRENNA = { name = "Brenna Vale", classID = 9, level = 58, guildRank = "Initiate" }
local THANDOR = { name = "Thandor Ashby", classID = 11, level = 47, guildRank = "Initiate", presence = 3 }

-- A world whose guild has `members`, the changelog on, after its first look at them.
local function Play(members, options, sv)
	options = options or {}
	options.guild = members
	local w, ns = load(options, sv or { guildLog = true })
	w:Advance(10)
	return w, ns
end

-- Logs out, and in again `away` seconds later with the guild's `members` (options.reload: a /reload).
local function Again(w, away, members, options)
	w:Fire("PLAYER_LOGOUT")
	options = options or {}
	options.now = w.now + away
	return Play(members, options, w.env.TimmyUIDB)
end

local function Guild(ns)
	return ns.GuildLog.Guild()
end

-- The guild's log as "+name" and "-name", the oldest first.
local function Entries(ns)
	local out = {}
	for i, entry in ipairs(Guild(ns).log) do
		out[i] = (entry.joined and "+" or "-") .. entry.name
	end
	return out
end

-- The members change while you play: the game has news, and the look that follows.
local function Change(w, members)
	w.guild.members = members
	w:Fire("GUILD_ROSTER_UPDATE", true)
	w:Advance(62)
end

local function Plain(text)
	return (text:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""))
end

-- The window's rows as "+ name level rank / how / when".
local function Rows(ns)
	local out = {}
	for i, row in ipairs(ns.GuildLogWindow.Shown().rows) do
		out[i] = ("%s %s / %s / %s"):format(row.sign, Plain(row.name), row.how, row.when)
	end
	return out
end

local function Titles(ns)
	return ns.GuildLogWindow.Shown().titles
end

------------------------------------------------------------------------------
-- The log

test("guild changelog: off by default: nothing is read or kept", function()
	local w, ns = Play({ TIM, ANA }, nil, {})
	eq(ns.db.guildLog, false)
	eq(w.guild.asked, 0)
	w:Fire("GUILD_ROSTER_UPDATE", true)
	w:Fire("GUILD_ROSTER_UPDATE", false)
	w:Advance(70)
	w:Fire("PLAYER_LOGOUT")
	eq(w.guild.asked, 0)
	eq(next(w.env.TimmyUIDB.guildHistory), nil)
end)

test("guild changelog: the first look is the start, not news", function()
	local w, ns = Play({ TIM, ANA })
	eq(w.guild.asked, 1)
	local key, guild = next(w.env.TimmyUIDB.guildHistory)
	eq(key, "77", "by the game's ID for the guild")
	eq(guild, Guild(ns))
	eq(guild.name, "Lantern Watch")
	same(Entries(ns), {})
	eq(guild.started, guild.checked)
	near(guild.started, w.env.time(), nil, 5)
	local ana = guild.members["Player-AnaBrindle"]
	same(
		{ ana.name, ana.class, ana.level, ana.rank, ana.note },
		{ "Ana Brindle", "PRIEST", 60, "Officer", "alt of Weaver" }
	)
	eq(guild.members["Player-TimAshvale"].note, nil, "no note: none kept")
	ok(not ns.GuildLogWindow.IsShown())
	eq(w.guild.queries, 0, "nothing to ask the game's own log")
end)

test("guild changelog: who left and who joined while you were offline, shown at login", function()
	local w = Play({ TIM, ANA, BRENNA })
	local ns
	w, ns = Again(w, 8 * HOUR, { TIM, BRENNA, THANDOR })
	same(Entries(ns), { "-Ana Brindle", "+Thandor Ashby" })
	local left, joined = unpack(Guild(ns).log)
	same({ left.class, left.level, left.rank, left.note }, { "PRIEST", 60, "Officer", "alt of Weaver" }, "as they were")
	same({ joined.class, joined.level, joined.rank }, { "DRUID", 47, "Initiate" })
	eq(left.since, w.env.time() - (w.now - 1010), "since you logged out")
	ok(left.new and joined.new)
	ok(ns.GuildLogWindow.IsShown(), "by itself")
	eq(ns.GuildLogWindow.Shown().subtitle, "Lantern Watch")
	same(Titles(ns), { "WHILE YOU WERE AWAY, SINCE NOVEMBER 21, 10:29 PM" })
	same(Rows(ns), {
		"+ Thandor Ashby  47 Initiate / joined / ",
		"– Ana Brindle  60 Officer / left / ",
	}, "the latest first; the game doesn't say when")
	eq(Guild(ns).members["Player-AnaBrindle"], nil)
	ns = select(2, Again(w, 8 * HOUR, { TIM, BRENNA, THANDOR }))
	eq(#Entries(ns), 2, "once")
end)

test("guild changelog: the game's own log tells who removed or invited them, and about when", function()
	local w = Play({ TIM, ANA, BRENNA })
	w:Fire("PLAYER_LOGOUT")
	local members = { TIM, THANDOR, { name = "Wren Holt", classID = 4, level = 12, guildRank = "Initiate" } }
	local ns
	w, ns = load({ guild = members, now = w.now + 8 * HOUR }, w.env.TimmyUIDB)
	w.guild.events = {
		{ "quit", "Brenna Vale", nil, 900 }, -- long before: not this time
		{ "invite", "Brenna Vale", "Ana Brindle", 800 },
		{ "join", "Ana Brindle", nil, 800 },
		{ "invite", "Ana Brindle", "Thandor Ashby", 6 },
		{ "join", "Thandor Ashby", nil, 5 },
		{ "promote", "Tim Ashvale", "Ana Brindle", 5 },
		{ "remove", "Tim Ashvale", "Ana Brindle", 3 },
		{ "quit", "Brenna Vale", nil, 1 },
		{ "join", "Wren Holt", nil, 0 },
	}
	w:Advance(6.1)
	same(Entries(ns), { "-Ana Brindle", "-Brenna Vale", "+Thandor Ashby", "+Wren Holt" })
	w:Fire("GUILD_EVENT_LOG_UPDATE") -- with nothing in it yet
	w:Advance(4)
	eq(w.guild.queries, 1)
	same(Rows(ns), {
		"+ Wren Holt  12 Initiate / joined / ~6:00 AM",
		"– Brenna Vale  58 Initiate / left / ~5:00 AM",
		"– Ana Brindle  60 Officer / removed by Tim Ashvale / ~3:00 AM",
		"+ Thandor Ashby  47 Initiate / invited by Ana Brindle / ~1:00 AM",
	}, "the window follows as the game's log arrives")
	w.guild.events = { { "remove", "Wren Holt", "Brenna Vale", 0 } }
	w.env.QueryGuildEventLog()
	w:Advance(1)
	eq(Rows(ns)[2], "– Brenna Vale  58 Initiate / left / ~5:00 AM", "what was told stays")
	ns = select(2, Again(w, 20, members, { reload = true }))
	eq(Guild(ns).log[2].by, "Tim Ashvale", "saved")
end)

test("guild changelog: the game's log by first names, with realms, or with no-break spaces", function()
	local odd = { name = "Ana\194\160Brindle", classID = 5, level = 60, guildRank = "Officer" }
	for _, case in ipairs({
		{ ANA, "Ana" },
		{ ANA, "Ana Brindle-Forever12" },
		{ ANA, "Ana\194\160Brindle" },
		{ odd, "Ana Brindle" },
		{ odd, "Ana" },
	}) do
		local w = Play({ TIM, case[1] })
		w:Fire("PLAYER_LOGOUT")
		local ns
		w, ns = load({ guild = { TIM }, now = w.now + 8 * HOUR }, w.env.TimmyUIDB)
		w.guild.events = { { "remove", "Tim Ashvale-Forever12", case[2], 2 } }
		w:Advance(10)
		same({ Guild(ns).log[1].by, Guild(ns).log[1].about }, { "Tim Ashvale", true }, case[2])
	end
	local w = Play({ TIM, ANA })
	w:Fire("PLAYER_LOGOUT")
	local ns
	w, ns = load({ guild = { TIM }, now = w.now + 8 * HOUR }, w.env.TimmyUIDB)
	w.guild.events =
		{ { "quit", "Anabel", nil, 2 }, { "quit", "Ana Weaver", nil, 2 }, { "remove", "Tim Ashvale", nil, 1 } }
	w:Advance(10)
	eq(Guild(ns).log[1].about, nil, "others, and one the game doesn't name")
end)

test("guild changelog: the time it gives stays between the two looks", function()
	local w = Play({ TIM, ANA, BRENNA })
	w:Fire("PLAYER_LOGOUT")
	local ns
	w, ns = load({ guild = { TIM }, now = w.now + 10 * 60 }, w.env.TimmyUIDB)
	w.guild.events = { { "quit", "Ana Brindle", nil, 1 }, { "quit", "Brenna Vale", nil, { 0, 0, 0, 0 } } }
	w:Advance(10)
	for _, entry in ipairs(Guild(ns).log) do
		eq(entry.at, entry.since, "not before you logged out")
		eq(entry.about, true)
	end
	-- Years, months and days count too.
	w = Play({ TIM, ANA, BRENNA })
	w:Fire("PLAYER_LOGOUT")
	w, ns = load({ guild = { TIM }, now = w.now + 500 * DAY }, w.env.TimmyUIDB)
	w.guild.events = { { "quit", "Ana Brindle", nil, { 1, 1, 10, 4 } }, { "quit", "Brenna Vale", nil, { 0, 0, 2, 0 } } }
	w:Advance(10)
	near(Guild(ns).log[1].at, w.env.time() - 405 * DAY - 4.5 * HOUR, nil, 10)
	near(Guild(ns).log[2].at, w.env.time() - 2 * DAY - 0.5 * HOUR, nil, 10)
end)

test("guild changelog: while you play, with the time, and no window", function()
	local w, ns = Play({ TIM, ANA })
	w:Advance(3600)
	w.guild.events = { { "invite", "Tim Ashvale", "Brenna Vale", 0 }, { "join", "Brenna Vale", nil, 0 } }
	Change(w, { TIM, ANA, BRENNA })
	same(Entries(ns), { "+Brenna Vale" })
	local entry = Guild(ns).log[1]
	same({ entry.new == nil, entry.since == nil, entry.about == nil, entry.by }, { true, true, true, "Tim Ashvale" })
	ok(not ns.GuildLogWindow.IsShown(), "you were there")
	w:Slash("guild")
	same(Titles(ns), { "TODAY" })
	same(Rows(ns), { "+ Brenna Vale  58 Initiate / invited by Tim Ashvale / 11:29 PM" })
	Change(w, { TIM, BRENNA })
	same(Rows(ns), {
		"– Ana Brindle  60 Officer / left / 11:30 PM",
		"+ Brenna Vale  58 Initiate / invited by Tim Ashvale / 11:29 PM",
	}, "an open window follows")
	w.guild.members = { TIM }
	w:Fire("GUILD_ROSTER_UPDATE", false)
	w:Advance(1.1)
	eq(Entries(ns)[3], "-Brenna Vale", "a roster the game's own window asked for")
	local asked = w.guild.asked
	ns.Set("fontSize", 22)
	w:Advance(10)
	eq(w.guild.asked, asked)
end)

test("guild changelog: what happens while you're AFK waits for you", function()
	local w, ns = Play({ TIM, ANA })
	w.afk = true
	Change(w, { TIM })
	w.afk = false
	ok(not ns.GuildLogWindow.IsShown())
	eq(ns.GuildLog.New(), 1)
	w:Slash("guild")
	same(Titles(ns), { "WHILE YOU WERE AWAY" })
	same(Rows(ns), { "– Ana Brindle  60 Officer / left / 10:30 PM" })
	eq(ns.GuildLog.New(), 1, "while you look")
	w:Slash("guild")
	eq(ns.GuildLog.New(), 0, "seen as the window closes")
	w:Slash("guild")
	same(Titles(ns), { "TODAY" }, "with the others from then on")
end)

test("guild changelog: a /reload isn't being away, a long loading one is", function()
	local w = Play({ TIM, ANA })
	local ns
	w, ns = Again(w, 20, { TIM }, { reload = true })
	same(Entries(ns), { "-Ana Brindle" }, "compared at every reload")
	eq(Guild(ns).log[1].since, nil)
	ok(not ns.GuildLogWindow.IsShown())
	ns = select(2, Again(w, 200, { TIM, BRENNA }, { reload = true }))
	ok(Guild(ns).log[2].new)
	ok(ns.GuildLogWindow.IsShown())
end)

test("guild changelog: other loading screens don't ask for anything", function()
	local w = Play({ TIM, ANA })
	w:LoadingScreen()
	w:Advance(30)
	eq(w.guild.asked, 1)
end)

test("guild changelog: a new name isn't a new member", function()
	local ana = { name = "Ana Brindle", guid = "Player-12-0A", classID = 5, level = 60 }
	local w = Play({ TIM, ana })
	local ns
	w, ns = Again(w, 8 * HOUR, { TIM, { name = "Ana Weaver", guid = "Player-12-0A", classID = 5, level = 60 } })
	same(Entries(ns), {})
	ok(not ns.GuildLogWindow.IsShown())
	eq(Guild(ns).members["Player-12-0A"].name, "Ana Weaver")
	ns = select(2, Again(w, 8 * HOUR, { TIM }))
	same(Entries(ns), { "-Ana Weaver" }, "by the last name they had")
end)

test("guild changelog: several at once go by name", function()
	local w = Play({ TIM, THANDOR, BRENNA, ANA })
	w:Fire("PLAYER_LOGOUT")
	local ns
	w, ns = load({ guild = { TIM }, now = w.now + 8 * HOUR }, w.env.TimmyUIDB)
	w.guild.events = { { "promote", "Tim Ashvale", "Ana Brindle", 30 } } -- nothing about it
	w:Advance(10)
	same(Entries(ns), { "-Ana Brindle", "-Brenna Vale", "-Thandor Ashby" })
	same(Rows(ns), {
		"– Thandor Ashby  47 Initiate / left / ",
		"– Brenna Vale  58 Initiate / left / ",
		"– Ana Brindle  60 Officer / left / ",
	})
end)

-- A guild of `count`.
local function Crowd(count)
	local members = {}
	for i = 1, count do
		members[i] = { name = ("Recruit Number%02d"):format(i), classID = 1, level = 60, guildRank = "Initiate" }
	end
	return members
end

test("guild changelog: a big part of the guild gone at once is read again before it's believed", function()
	local w = Play(Crowd(30))
	w:Fire("PLAYER_LOGOUT")
	local saved = w.env.TimmyUIDB
	local ns
	w, ns = load({ guild = Crowd(20), now = w.now + 8 * HOUR }, saved)
	w:Advance(10)
	same(Entries(ns), {}, "ten of thirty: is the roster all there?")
	ok(not ns.GuildLogWindow.IsShown())
	w:Fire("GUILD_ROSTER_UPDATE", false)
	w:Advance(5)
	same(Entries(ns), {})
	eq(w.guild.asked, 1)
	w.guild.members = Crowd(29)
	w:Advance(25)
	eq(w.guild.asked, 2, "asked again half a minute later")
	same(Entries(ns), { "-Recruit Number30" }, "only one had left")
	ok(Guild(ns).log[1].new, "while you were away")
	ok(ns.GuildLogWindow.IsShown())
	w:Advance(60)
	eq(w.guild.asked, 2, "once is enough")
	w.guild.members = Crowd(10)
	w:Fire("GUILD_ROSTER_UPDATE", false)
	w:Advance(2)
	eq(#Entries(ns), 1, "another time: the same doubt")
end)

test("guild changelog: the same half a minute later is believed", function()
	local w = Play(Crowd(30))
	local ns
	w, ns = Again(w, 8 * HOUR, Crowd(20))
	same(Entries(ns), {})
	w:Advance(35)
	eq(#Entries(ns), 10)
	ok(Guild(ns).log[1].new)
	ok(ns.GuildLogWindow.IsShown())
	eq(w.guild.asked, 2)
	w:Advance(100)
	eq(w.guild.asked, 2, "settled")
	w.guild.members = Crowd(8)
	w:Fire("GUILD_ROSTER_UPDATE", false)
	w:Advance(2)
	eq(#Entries(ns), 10, "the next time it's checked again")
	w:Advance(35)
	eq(#Entries(ns), 22)
end)

test("guild changelog: a few of many, or most of a handful, need no second look", function()
	local _, ns = Again(Play(Crowd(6)), 8 * HOUR, Crowd(1))
	eq(#Entries(ns), 5)
	_, ns = Again(Play(Crowd(60)), 8 * HOUR, Crowd(48))
	eq(#Entries(ns), 12, "a fifth of the guild")
	_, ns = Again(Play(Crowd(60)), 8 * HOUR, Crowd(47))
	eq(#Entries(ns), 0, "more than a fifth")
end)

test("guild changelog: a roster that isn't all there yet is read later", function()
	local w = Play({ TIM, ANA, BRENNA })
	w:Fire("PLAYER_LOGOUT")
	local members = { TIM, { guid = "Player-AnaBrindle", classID = 5 }, THANDOR } -- one without a name yet
	local ns
	w, ns = load({ guild = members, now = w.now + 8 * HOUR, rosterLater = true }, w.env.TimmyUIDB)
	w:Fire("PLAYER_GUILD_UPDATE", "player")
	w:Advance(2)
	same(Entries(ns), {}, "not even their number")
	w:Advance(95)
	same(Entries(ns), {})
	members[2] = ANA
	w.secretValues = { ["Ana Brindle-Forever12"] = true }
	w:Advance(35)
	same(Entries(ns), {}, "nor a name it can't read")
	w.secretValues = {}
	w:Advance(35)
	same(Entries(ns), { "-Brenna Vale", "+Thandor Ashby" }, "it tries every half a minute")
	ok(ns.GuildLogWindow.IsShown())
end)

test("guild changelog: the game may not answer when it has the roster already", function()
	local w, ns = load({ guild = { TIM, ANA } }, { guildLog = true })
	w.env.C_GuildInfo.GuildRoster = function() end
	w:Advance(7)
	ok(Guild(ns))
end)

test("guild changelog: nothing is read during boss fights, when names are secret", function()
	local w, ns = Play({ TIM, ANA })
	w.chatLockdown = true
	Change(w, { TIM })
	same(Entries(ns), {})
	eq(Guild(ns).members["Player-AnaBrindle"].name, "Ana Brindle")
	w.chatLockdown = false
	w:Advance(32)
	same(Entries(ns), { "-Ana Brindle" })
end)

test("guild changelog: in combat it waits for the fight to end, the window too", function()
	local w = Play({ TIM, ANA })
	w:Fire("PLAYER_LOGOUT")
	local ns
	w, ns = load({ guild = { TIM }, now = w.now + 8 * HOUR }, w.env.TimmyUIDB)
	w:EnterCombat()
	w:Advance(20)
	same(Entries(ns), {})
	w:LeaveCombat()
	w:Advance(1.2)
	same(Entries(ns), { "-Ana Brindle" })
	ok(ns.GuildLogWindow.IsShown())
end)

test("guild changelog: the game's news is followed up once a minute at most", function()
	local w = Play({ TIM, ANA })
	eq(w.guild.asked, 1) -- at 5 seconds
	for _ = 1, 40 do
		w:Fire("GUILD_ROSTER_UPDATE", true)
		w:Advance(1)
	end
	eq(w.guild.asked, 1)
	w:Advance(16)
	eq(w.guild.asked, 2, "a minute after the last time")
	w:Advance(100)
	eq(w.guild.asked, 2, "no news, no questions")
	w:Fire("GUILD_ROSTER_UPDATE", true)
	w:Advance(0.1)
	eq(w.guild.asked, 3, "long ago: at once")
end)

test("guild changelog: each guild has its own", function()
	local w = Play({ TIM, ANA })
	w:Fire("PLAYER_LOGOUT")
	local saved = w.env.TimmyUIDB
	-- Another character, in another guild.
	local ns
	w, ns = load({ guild = { THANDOR, BRENNA }, now = w.now + HOUR }, saved)
	w.guild.clubId, w.guild.name = "812", "Ember Court"
	w:Advance(10)
	same(Entries(ns), {})
	eq(Guild(ns).name, "Ember Court")
	ok(saved.guildHistory["77"] and saved.guildHistory["812"])
	-- And in none.
	w:Fire("PLAYER_LOGOUT")
	w, ns = load({ guild = {}, now = w.now + HOUR }, saved)
	w.guild.clubId = nil
	w:Advance(100)
	eq(Guild(ns), nil)
	eq(ns.GuildLog.New(), 0)
	w, ns = Again(w, HOUR, { TIM, BRENNA })
	same(Entries(ns), { "-Ana Brindle", "+Brenna Vale" }, "the first guild goes on from its own")
	eq(Guild(ns).log[1].since, w.env.time() - (w.now - 1010), "the time since its last look")
end)

test("guild changelog: another guild as you play: what happened there since you last looked", function()
	local w, ns = Play({ TIM, ANA })
	w.guild.clubId = nil
	w:Fire("PLAYER_GUILD_UPDATE", "player")
	w:Advance(HOUR)
	w:Fire("PLAYER_LOGOUT")
	local guild = w.env.TimmyUIDB.guildHistory["77"]
	near(guild.checked, w.env.time() - HOUR, "not in it any more as you logged out", 10)
	w.guild.clubId, w.guild.members = 77, { TIM }
	w:Fire("PLAYER_GUILD_UPDATE", "player")
	w:Advance(2)
	same(Entries(ns), { "-Ana Brindle" })
	ok(guild.log[1].since and guild.log[1].new, "you weren't there")
	ok(not ns.GuildLogWindow.IsShown(), "but that isn't a login")
end)

test("guild changelog: without the game's ID for the guild it tries again", function()
	local w, ns = load({ guild = { TIM, ANA } }, { guildLog = true })
	local id = w.env.C_Club.GetGuildClubId
	w.env.C_Club.GetGuildClubId = function()
		return nil
	end
	w:Advance(10)
	eq(next(w.env.TimmyUIDB.guildHistory), nil)
	w.env.C_Club.GetGuildClubId = id
	w:Advance(30)
	ok(Guild(ns))
end)

test("guild changelog: switched on as you play, off for a while", function()
	local w, ns = Play({ TIM, ANA }, nil, {})
	ns.Set("guildLog", true)
	w:Advance(2)
	ok(Guild(ns), "it starts at once")
	ns.Set("guildLog", false)
	Change(w, { TIM })
	w:Fire("PLAYER_LOGOUT")
	same(Entries(ns), {})
	w:Advance(HOUR)
	ns.Set("guildLog", true)
	w:Advance(2)
	same(Entries(ns), { "-Ana Brindle" })
	near(Guild(ns).log[1].since, w.env.time() - HOUR, "some time since it went off", 70)
	eq(ns.GuildLog.New(), 1)
	ok(not ns.GuildLogWindow.IsShown(), "this isn't a login")
end)

test("guild changelog: the last 2000 are kept", function()
	local w, ns = Play({ TIM })
	local log = Guild(ns).log
	for i = 1, 1999 do
		log[i] = { at = i, name = "Recruit " .. i }
	end
	Change(w, { TIM, ANA, BRENNA })
	eq(#log, 2000)
	eq(log[1].name, "Recruit 2")
	eq(log[2000].name, "Brenna Vale")
end)

test("guild changelog: saved data that doesn't hold up goes", function()
	local w, ns = load({ guild = { TIM } }, {
		guildHistory = {
			["77"] = {
				name = 5,
				members = {
					["Player-1"] = { name = "Ana Brindle", level = "60", class = "PRIEST" },
					["Player-2"] = {},
					[3] = { name = "X" },
				},
				log = {
					{ at = 5, name = "Wren Holt", joined = true, new = "yes", since = 2, by = "", extra = 1 },
					{ name = "No Time" },
					{ at = 6 },
					"nonsense",
				},
			},
			["78"] = { members = {} },
			["79"] = "nonsense",
			[80] = { members = { ["Player-1"] = { name = "Ana Brindle" } } },
		},
	})
	local all = w.env.TimmyUIDB.guildHistory
	local keys = {}
	for key in pairs(all) do
		keys[#keys + 1] = key
	end
	same(keys, { "77" })
	local guild = all["77"]
	eq(guild.name, nil)
	eq(guild.started, w.env.time())
	eq(guild.checked, guild.started)
	eq(guild.members["Player-1"].class, "PRIEST")
	eq(guild.members["Player-1"].level, nil)
	eq(guild.members["Player-2"], nil)
	eq(guild.members[3], nil)
	same(Entries(ns), { "+Wren Holt" })
	local entry = guild.log[1]
	same({ entry.at, entry.since, entry.new == nil, entry.by == nil, entry.extra == nil }, { 5, 2, true, true, true })
	local _, again = load({ guild = { TIM } }, { guildHistory = "nonsense" })
	eq(next(again.db.guildHistory), nil)
end)

test("guild changelog: every profile's characters share it", function()
	local w, ns = Play({ TIM, ANA })
	ns.Profiles.New("Druid")
	ok(Guild(ns), "the account's, not a profile's")
	eq(w.env.TimmyUIDB.profiles.Druid.guildHistory, nil)
	eq(w.env.TimmyUIDB.profiles.Druid.guildLog, true, "but each profile has its own switch")
end)

------------------------------------------------------------------------------
-- The window

test("guild changelog window: not by itself when that's switched off", function()
	local _, ns = Again(Play({ TIM, ANA }, nil, { guildLog = true, guildLogLogin = false }), 8 * HOUR, { TIM })
	ok(not ns.GuildLogWindow.IsShown())
	eq(ns.GuildLog.New(), 1, "still to see")
end)

test("guild changelog window: unread news comes again at the next login, with what's new since", function()
	local w = Play({ TIM, ANA, BRENNA })
	local ns
	w, ns = Again(w, 8 * HOUR, { TIM, BRENNA })
	ok(ns.GuildLogWindow.IsShown()) -- and you log out with it open
	w, ns = Again(w, DAY, { TIM })
	same(Titles(ns), { "WHILE YOU WERE AWAY, SINCE NOVEMBER 21, 10:29 PM" })
	same(Rows(ns), { "– Brenna Vale  58 Initiate / left / ", "– Ana Brindle  60 Officer / left / " })
	ns.GuildLogWindow.Shown().close:Click()
	ok(not ns.GuildLogWindow.IsShown())
	w, ns = Again(w, DAY, { TIM })
	ok(not ns.GuildLogWindow.IsShown(), "seen, and nothing since")
	w:Slash("guild")
	same(Titles(ns), { "YESTERDAY", "NOVEMBER 22" })
end)

test("guild changelog window: by day, the latest first", function()
	local w, ns = Play({ TIM }, { now = 1000 + 100 * DAY })
	local now = w.env.time()
	Guild(ns).log = {
		{ at = now - 100 * DAY, joined = true, name = "Tim Ashvale", class = "MAGE", level = 12, rank = "Initiate" },
		{
			at = now - 3 * DAY,
			name = "Ana Brindle",
			class = "PRIEST",
			level = 60,
			rank = "Officer",
			by = "Tim Ashvale",
		},
		{ at = now - DAY - HOUR, since = now - 2 * DAY, joined = true, name = "Wren Holt", level = 12 },
		{ at = now - DAY, since = now - 2 * DAY, about = true, name = "Brenna Vale" },
		{ at = now - 2 * HOUR, joined = true, name = "Thandor Ashby", class = "DRUID", rank = "Initiate" },
		{ at = now - HOUR, name = "Thandor Ashby", class = "DRUID", rank = "Initiate" },
	}
	ns.GuildLogWindow.Show()
	same(Titles(ns), { "TODAY", "YESTERDAY", "FEBRUARY 26", "NOVEMBER 21, 2026" })
	same(Rows(ns), {
		"– Thandor Ashby  Initiate / left / 9:29 PM",
		"+ Thandor Ashby  Initiate / joined / 8:29 PM",
		"– Brenna Vale   / left / ~10:00 PM",
		"+ Wren Holt  12  / joined / ",
		"– Ana Brindle  60 Officer / removed by Tim Ashvale / 10:29 PM",
		"+ Tim Ashvale  12 Initiate / joined / 10:29 PM",
	})
	local rows = ns.GuildLogWindow.Shown().rows
	ok(rows[6].name:find("ff3fc7eb", 1, true), "names in their class colour")
	same({ rows[1].frame.sign:GetTextColor() }, { 1, 0.35, 0.35, 1 })
	same({ rows[2].frame.sign:GetTextColor() }, { 0.4, 0.86, 0.4, 1 })
	local tops = {}
	for i, row in ipairs(rows) do
		tops[i] = -select(5, row.frame:GetPoint(1))
	end
	same(tops, { 22, 42, 92, 112, 162, 212 }, "under each day's title")
	local row = rows[1].frame
	ok(row.mouse)
	local columns = {}
	for _, text in ipairs({ row.sign, row.name, row.how, row.when }) do
		columns[#columns + 1] = select(4, text:GetPoint(1))
		columns[#columns + 1] = select(4, text:GetPoint(2))
	end
	same(columns, { 4, 18, 18, 250, 258, 392, 400, 480 }, "in columns, a text too long cut at the next")
	eq(row:GetWidth(), 480)
end)

test("guild changelog window: what's new from another day says which", function()
	local w = Play({ TIM, ANA, BRENNA })
	w:Fire("PLAYER_LOGOUT")
	local ns
	w, ns = load({ guild = { TIM }, now = w.now + 3 * DAY }, w.env.TimmyUIDB)
	w.guild.events = { { "quit", "Ana Brindle", nil, { 0, 0, 1, 2 } }, { "quit", "Brenna Vale", nil, 4 } }
	w:Advance(10)
	same(Rows(ns), {
		"– Brenna Vale  58 Initiate / left / ~6:00 PM",
		"– Ana Brindle  60 Officer / left / November 23",
	})
end)

-- The tooltip of the window's row `index`: its lines.
local function Tooltip(w, ns, index)
	w:Hover(nil)
	w.tooltip = {}
	w:Hover(ns.GuildLogWindow.Shown().rows[index].frame)
	local lines = {}
	same({ w.tooltip[1][1], w.tooltip[1][3] }, { "SetOwner", "ANCHOR_RIGHT" })
	for _, call in ipairs(w.tooltip) do
		if call[1] == "SetText" or call[1] == "AddLine" then
			lines[#lines + 1] = Plain(call[2])
		end
	end
	return lines
end

test("guild changelog window: pointing at a row tells the rest", function()
	local w, ns = Play({ TIM })
	w.env.LOCALIZED_CLASS_NAMES_MALE = { PRIEST = "Priest", MAGE = "Mage" }
	local now = w.env.time()
	Guild(ns).log = {
		{ at = now - 60, joined = true, name = "Wren Holt", class = "MAGE" },
		{ at = now, since = now - 2 * DAY, name = "Brenna Vale", level = 58 },
		{
			at = now - HOUR,
			since = now - DAY,
			about = true,
			name = "Ana Brindle",
			class = "PRIEST",
			level = 60,
			rank = "Officer",
			note = "alt of Weaver",
			by = "Tim Ashvale",
		},
	}
	ns.GuildLogWindow.Show()
	same(Tooltip(w, ns, 1), {
		"Ana Brindle",
		"Level 60 Priest",
		"Officer",
		"Note: alt of Weaver",
		"removed by Tim Ashvale",
		"November 21, ~9:00 PM",
	})
	same(Tooltip(w, ns, 2), {
		"Brenna Vale",
		"left",
		"Between November 19, 10:29 PM and November 21, 10:29 PM",
	})
	same(Tooltip(w, ns, 3), { "Wren Holt", "joined", "November 21, 10:28 PM" })
end)

test("guild changelog window: a long log scrolls, with only the rows in view", function()
	local w, ns = Play({ TIM })
	local log, now = Guild(ns).log, w.env.time()
	for i = 1, 500 do
		log[i] = { at = now - 1000 + i, joined = true, name = "Recruit " .. i }
	end
	ns.GuildLogWindow.Show()
	local shown = ns.GuildLogWindow.Shown()
	eq(shown.range, 22 + 500 * 20 - 420)
	eq(#shown.rows, 20)
	eq(Plain(shown.rows[1].name), "Recruit 500  ")
	same(shown.titles, { "TODAY" })
	shown.scroll.scripts.OnMouseWheel(shown.scroll, -1)
	shown = ns.GuildLogWindow.Shown()
	eq(shown.offset, 60)
	eq(Plain(shown.rows[1].name), "Recruit 499  ", "cut by the top edge")
	eq(#shown.rows, 22)
	same(shown.titles, {}, "its title scrolled past")
	for _ = 1, 300 do
		shown.scroll.scripts.OnMouseWheel(shown.scroll, -1)
	end
	shown = ns.GuildLogWindow.Shown()
	eq(shown.offset, shown.range)
	eq(Plain(shown.rows[#shown.rows].name), "Recruit 1  ", "down to the first")
	eq(#shown.rows, 21)
	eq(shown.rows[1].frame:GetNumPoints(), 1)
	Change(w, { TIM, ANA })
	eq(ns.GuildLogWindow.Shown().offset, shown.offset, "news doesn't scroll it")
	ns.GuildLogWindow.Show()
	eq(ns.GuildLogWindow.Shown().offset, 0, "opened again: from the top")
	eq(#ns.GuildLogWindow.Shown().rows, 20)
end)

test("guild changelog window: beside the profession cooldowns' reminder when both open at login", function()
	local w = Play({ TIM, ANA })
	w:Fire("PLAYER_LOGOUT")
	local ns
	w, ns = load({ guild = { TIM }, now = w.now + 8 * HOUR }, w.env.TimmyUIDB)
	local reminder = w:CreateFrame("Frame", nil, w.UIParent)
	ns.Craft.CooldownReminder.Frame = function()
		return reminder
	end
	w:Advance(10)
	same({ ns.GuildLogWindow.Shown().frame:GetPoint(1) }, { "TOPLEFT", reminder, "TOPRIGHT", 10, 0 })
end)

test("guild changelog window: in TimmyUI's font, as it changes", function()
	local w, ns = Play({ TIM })
	ns.Set("font", "game:ARIALN")
	ns.GuildLogWindow.Show()
	eq((w.env.TimmyUIGuildLogBody:GetFont()), "Fonts\\ARIALN.TTF")
	ns.Set("font", "game:MORPHEUS")
	eq((w.env.TimmyUIGuildLogBody:GetFont()), "Fonts\\MORPHEUS.TTF")
end)

test("guild changelog window: what an empty one says", function()
	local w, ns = load()
	w:Slash("guild")
	eq(ns.GuildLogWindow.Shown().empty, "You're not in a guild.")
	w, ns = Play({ TIM }, nil, {})
	w:Slash("guild")
	eq(ns.GuildLogWindow.Shown().empty, "The changelog is off: switch it on in /timmy > Guild.")
	eq(ns.GuildLogWindow.Shown().subtitle, "")
	ns.Set("guildLog", true)
	w, ns = load({ guild = { TIM } }, { guildLog = true })
	w:Slash("guild")
	eq(ns.GuildLogWindow.Shown().empty, "Waiting for the guild roster...")
	w:Advance(10)
	eq(ns.GuildLogWindow.Shown().empty, "No one has joined or left since November 21.")
	same(Rows(ns), {})
	Change(w, { TIM, ANA })
	eq(ns.GuildLogWindow.Shown().empty, "")
	eq(#Rows(ns), 1)
end)

test("guild changelog window: /tui guild opens and closes it, Escape too; it can be dragged", function()
	local w, ns = Play({ TIM })
	w:Slash("guild")
	ok(ns.GuildLogWindow.IsShown())
	w:Slash("guild")
	ok(not ns.GuildLogWindow.IsShown())
	local special = false
	for _, name in ipairs(w.env.UISpecialFrames) do
		special = special or name == "TimmyUIGuildLog"
	end
	ok(special)
	local frame = ns.GuildLogWindow.Shown().frame
	same({ frame:GetPoint(1) }, { "TOP", w.UIParent, "TOP", 0, -160 })
	same(frame.dragButtons, { "LeftButton" })
end)

test("guild changelog window: opened on the Guild page, in front of the settings", function()
	local w, ns = Play({ TIM })
	PageButton(w, "guild", "View"):Click()
	ok(ns.GuildLogWindow.IsShown())
	ok(ns.Window.IsShown())
	eq(ns.GuildLogWindow.Shown().frame.raised, w.raised)
	ok(w.raised)
	PageButton(w, "guild", "View"):Click()
	ok(ns.GuildLogWindow.IsShown(), "View doesn't close it")
	eq(Option(w, "guild", "guildLog"):GetValue(), true)
	eq(Option(w, "guild", "guildLogLogin"):GetValue(), true, "on once the changelog is")
end)
