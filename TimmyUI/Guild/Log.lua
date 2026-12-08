-- Guild changelog: who joined your guild and who left it, also while you were offline. The guild's
-- members are saved with the account's data, and compared with the game's roster after each login and
-- /reload and as it changes while you play; everyone new or gone becomes an entry of that guild's log.
-- The game's own guild log, which knows the last hundred or so events, then tells how and about when:
-- who invited them, who removed them. Off until switched on (/timmy > Guild); Guild/LogWindow.lua
-- shows it.
--
-- TimmyUIDB.guildHistory[the game's ID for the guild] = { name, started, checked (time of the last look),
-- members = { [GUID] = { name, class, level, rank, note } }, log = { entry... }, the oldest first }.
-- An entry: { at (time), joined (or left), name, class, level, rank, note, since (you were away: the
-- time of the look before), about (`at` is the game's word, to the hour), by (who invited or removed
-- them), new (not seen in the window yet) }.
--
-- Members are told apart by GUID: a new name isn't a new member. The roster is read whole or not at
-- all (a moment later again, if it can't be), and when a big part of a guild seems gone at once it is
-- read again before that is believed.
local _, ns = ...

local Log = {}
ns.GuildLog = Log

local DELAY = 5 -- seconds after a login or /reload before the roster is asked for
local SETTLE = 1 -- seconds after the game's last word on it before it is read
local EVERY = 60 -- seconds at least between asking for it while you play
local AWAY = 120 -- seconds since the last look that count as having been away
local MANY, SHARE = 5, 0.2 -- more members gone at once, and a bigger part of the guild: doubtful
local AGAIN = 30 -- seconds until a roster that is doubtful, or can't be read yet, is read again
local MOST = 2000 -- entries kept for each guild
local HOUR = 3600
local SLACK = 2 * HOUR -- the game's log counts in whole hours

local started = false -- a look since login or /reload
local looked -- the guild it follows: looked at, and still yours
local queued = false
local asked -- when the roster was last asked for (GetTime)
local later, again = false, false -- it will be asked for: more news, another try
local doubt -- since when a big part of the guild seems gone (GetTime)
local unexplained = {} -- entries the game's log is asked about

local function Secret(value)
	return issecretvalue ~= nil and issecretvalue(value)
end

local function Plain(value, kind)
	if Secret(value) or type(value) ~= kind then
		return nil
	end
	return value
end

-- A text worth keeping, or nil.
local function Text(value)
	value = Plain(value, "string")
	return value ~= "" and value or nil
end

-- A character's name as guild chat has it, or nil.
local function Name(value)
	value = Text(value)
	return value and Ambiguate and Ambiguate(value, "guild") or value
end

------------------------------------------------------------------------------
-- The roster

-- The game's ID for your guild, as text; nil without a guild, or while the game doesn't say.
local function Key()
	if not (IsInGuild and IsInGuild() and C_Club and C_Club.GetGuildClubId) then
		return nil
	end
	local ok, id = pcall(C_Club.GetGuildClubId)
	if not ok or Secret(id) then
		return nil
	end
	return type(id) == "number" and ("%.0f"):format(id) or Text(id)
end

-- The guild's members as the game has them, by GUID; nil unless every one can be read (names are secret
-- during boss fights).
local function Read()
	local total = Plain(GetNumGuildMembers(), "number") or 0
	local members = {}
	for index = 1, total do
		local name, rank, _, level, _, _, note, _, _, _, class, _, _, _, _, _, guid = GetGuildRosterInfo(index)
		name, guid = Name(name), Text(guid)
		if not (name and guid) then
			return nil
		end
		members[guid] = {
			name = name,
			class = Text(class),
			level = Plain(level, "number"),
			rank = Text(rank),
			note = Text(note),
		}
	end
	return total > 0 and members or nil
end

local function Missing(from, members)
	local out = {}
	for guid in pairs(members) do
		if not from[guid] then
			out[#out + 1] = guid
		end
	end
	table.sort(out, function(a, b)
		return members[a].name .. a < members[b].name .. b
	end)
	return out
end

--- Who joined and who left between two rosters: two lists of GUIDs, by name.
function Log.Compare(before, now)
	return Missing(before, now), Missing(now, before)
end

-- Reads the roster again in half a minute.
local function Retry()
	if not again then
		again = true
		C_Timer.After(AGAIN, function()
			again = false
			Log.Ask()
		end)
	end
end

-- Whether so many gone (`left` of `before`) should be read again first. The same half a minute later is
-- believed.
local function Doubtful(left, before)
	local total = 0
	for _ in pairs(before) do
		total = total + 1
	end
	if left <= MANY or left <= total * SHARE then
		doubt = nil
		return false
	end
	doubt = doubt or GetTime()
	if GetTime() - doubt < AGAIN then
		Retry()
		return true
	end
	doubt = nil
	return false
end

------------------------------------------------------------------------------
-- The log

local function Sort(log)
	local order = {}
	for index, entry in ipairs(log) do
		order[entry] = index
	end
	table.sort(log, function(a, b)
		if a.at ~= b.at then
			return a.at < b.at
		end
		return order[a] < order[b]
	end)
end

-- Adds the members `guids` (as `members` has them) to the guild's log.
local function Add(guild, guids, members, joined, now, since, new)
	for _, guid in ipairs(guids) do
		local member = members[guid]
		local entry = {
			at = now,
			since = since,
			joined = joined or nil,
			name = member.name,
			class = member.class,
			level = member.level,
			rank = member.rank,
			note = member.note,
			new = new or nil,
		}
		guild.log[#guild.log + 1] = entry
		unexplained[#unexplained + 1] = entry
	end
end

-- Whether the game's log means `name` with `logged`: the whole name, or the first name alone.
local function Same(logged, name)
	if not logged then
		return false
	end
	logged, name = logged:gsub("\194\160", " "), name:gsub("\194\160", " ")
	return logged == name or logged == name:match("^(%S+) ")
end

-- What the game's log says of `entry`: when it happened, and who invited or removed them.
local function Find(entry, total)
	local from = (entry.since or entry.at) - SLACK
	local at, by
	for index = total, 1, -1 do -- the latest first
		local kind, one, two, _, years, months, days, hours = GetGuildEventInfo(index)
		kind, one, two = Plain(kind, "string"), Name(one), Name(two)
		local ago = ((Plain(years, "number") or 0) * 365 + (Plain(months, "number") or 0) * 30) * 24
		ago = ago + (Plain(days, "number") or 0) * 24 + (Plain(hours, "number") or 0)
		local when = time() - (ago + 0.5) * HOUR -- the middle of that hour
		if when >= from then
			if entry.joined then
				if kind == "join" and Same(one, entry.name) then
					at = at or when
				elseif kind == "invite" and Same(two, entry.name) then
					by = by or one
				end
			elseif not at and kind == "quit" and Same(one, entry.name) then
				at = when
			elseif not at and kind == "remove" and Same(two, entry.name) then
				at, by = when, one
			end
		end
	end
	return at, by
end

-- The game's log arrived: what it knows about the latest entries.
local function Explain()
	local total = #unexplained > 0 and GetNumGuildEvents and Plain(GetNumGuildEvents(), "number") or 0
	local key = Key()
	local guild = key and ns.db.guildHistory[key]
	if total == 0 or not guild then
		return
	end
	for _, entry in ipairs(unexplained) do
		local at, by = Find(entry, total)
		entry.by = by
		if at and entry.since then
			entry.at, entry.about = math.max(entry.since, math.min(entry.at, at)), true
		end
	end
	unexplained = {}
	Sort(guild.log)
	ns.Fire("GUILD_LOG_CHANGED")
end

-- Looks at the roster, and writes down what changed since the look before.
local function Look()
	queued = false
	if not ns.db.guildLog or InCombatLockdown() then
		return -- a fight's end looks again
	end
	local key = Key()
	local members = key and Read()
	if not members then
		if IsInGuild and IsInGuild() then
			Retry()
		else
			looked = nil
		end
		return
	end
	local now, guilds = time(), ns.db.guildHistory
	local guild = guilds[key]
	if not guild then
		guild = { started = now, checked = now, members = members, log = {} }
		guilds[key] = guild
	end
	local joined, left = Log.Compare(guild.members, members)
	if Doubtful(#left, guild.members) then
		return
	end
	local since = looked ~= key and now - guild.checked > AWAY and guild.checked or nil
	local new = since ~= nil or (UnitIsAFK ~= nil and Plain(UnitIsAFK("player"), "boolean") == true)
	Add(guild, left, guild.members, false, now, since, new)
	Add(guild, joined, members, true, now, since, new)
	while #guild.log > MOST do
		table.remove(guild.log, 1)
	end
	guild.name = Text((GetGuildInfo("player"))) or guild.name
	guild.members, guild.checked = members, now
	local login = not started
	started, looked = true, key
	if #joined + #left > 0 and QueryGuildEventLog then
		QueryGuildEventLog() -- GUILD_EVENT_LOG_UPDATE follows
	end
	ns.Fire("GUILD_LOG_CHANGED", login)
end

local function Queue()
	if not queued and ns.db.guildLog then
		queued = true
		C_Timer.After(SETTLE, Look)
	end
end

--- Asks the game for the roster (GUILD_ROSTER_UPDATE follows).
function Log.Ask()
	later = false
	if ns.db.guildLog and C_GuildInfo and C_GuildInfo.GuildRoster then
		asked = GetTime()
		C_GuildInfo.GuildRoster()
	end
	Queue() -- the roster may be there already, and the game say nothing
end

-- The game has something new: asked for it now, or once a minute has passed.
local function News()
	local wait = asked and asked + EVERY - GetTime() or 0
	if later or not ns.db.guildLog then
		return
	end
	later = true
	C_Timer.After(math.max(0, wait), Log.Ask)
end

------------------------------------------------------------------------------
-- For the window

--- Your guild's saved data (above), or nil.
function Log.Guild()
	local key = Key()
	return key and ns.db.guildHistory[key] or nil
end

--- How many entries you haven't seen in the window.
function Log.New()
	local guild, count = Log.Guild(), 0
	for _, entry in ipairs(guild and guild.log or {}) do
		count = count + (entry.new and 1 or 0)
	end
	return count
end

--- You have seen them all.
function Log.Seen()
	if Log.New() > 0 then
		for _, entry in ipairs(Log.Guild().log) do
			entry.new = nil
		end
		ns.Fire("GUILD_LOG_CHANGED")
	end
end

------------------------------------------------------------------------------
-- Saved data

local function CleanMember(raw)
	if type(raw) ~= "table" or not Text(raw.name) then
		return nil
	end
	return {
		name = raw.name,
		class = Text(raw.class),
		level = Plain(raw.level, "number"),
		rank = Text(raw.rank),
		note = Text(raw.note),
	}
end

local function CleanEntry(raw)
	local entry = CleanMember(raw)
	if not entry or type(raw.at) ~= "number" then
		return nil
	end
	entry.at, entry.since, entry.by = raw.at, Plain(raw.since, "number"), Text(raw.by)
	for _, key in ipairs({ "joined", "about", "new" }) do
		entry[key] = raw[key] == true or nil
	end
	return entry
end

--- Checks the saved guilds (at ADDON_LOADED): what doesn't hold up goes.
function Log.Load(db)
	local all = {}
	for key, raw in pairs(type(db.guildHistory) == "table" and db.guildHistory or {}) do
		if type(key) == "string" and type(raw) == "table" and type(raw.members) == "table" then
			local guild = { name = Text(raw.name), members = {}, log = {} }
			guild.started = Plain(raw.started, "number") or time()
			guild.checked = Plain(raw.checked, "number") or guild.started
			for guid, member in pairs(raw.members) do
				if type(guid) == "string" then
					guild.members[guid] = CleanMember(member)
				end
			end
			for _, entry in ipairs(type(raw.log) == "table" and raw.log or {}) do
				guild.log[#guild.log + 1] = CleanEntry(entry)
			end
			if next(guild.members) then -- without a roster there's nothing to compare with
				all[key] = guild
			end
		end
	end
	db.guildHistory = all
end

function Log.Init()
	ns.RegisterEvent("PLAYER_ENTERING_WORLD", function(login, reload)
		if login or reload then
			C_Timer.After(DELAY, Log.Ask)
		end
	end)
	ns.RegisterEvent("GUILD_ROSTER_UPDATE", function(more)
		if Plain(more, "boolean") then
			News()
		else
			Queue()
		end
	end)
	ns.RegisterEvent("PLAYER_GUILD_UPDATE", Queue)
	ns.RegisterEvent("PLAYER_REGEN_ENABLED", Queue)
	ns.RegisterEvent("GUILD_EVENT_LOG_UPDATE", Explain)
	-- What changes from here on does so while you're away.
	ns.RegisterEvent("PLAYER_LOGOUT", function()
		if ns.db.guildLog and looked and looked == Key() then
			Log.Guild().checked = time()
		end
	end)
	ns.On("SETTING_CHANGED", function(key)
		if key == "guildLog" and ns.db.guildLog then
			started, looked = true, nil -- off for a while is away too, but this isn't a login
			Log.Ask()
		end
	end)
end
