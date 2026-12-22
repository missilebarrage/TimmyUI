-- Loot council: the log of who won what, for good. Every TimmyUI that follows a session writes each award
-- down as it's made (LootCouncil/Session.lua), and changes or takes out its line when the award changes or is
-- cleared, so the log outlives the session. LootCouncil/LogWindow.lua shows it.
--
-- TimmyUIDB.lootLog, the account's, a session each in the order of their first awards: { id, ml (the master
-- looter's GUID), mlName, started, items = { [the item's index in its session] = { link, quality, from (the
-- boss), place, winner (GUID), name, class, answer ("bis", "upgrade", "os", "pass"; "need" before 0.1.21) and
-- roll (the winner's, where you saw them: the council does), by (who awarded it), at } } }. Nothing in it is
-- ever dropped for its age or its shape: what can't be read is only left out of the list.
local _, ns = ...

local Log = {}
ns.LootLog = Log

local log = {} -- TimmyUIDB.lootLog

-- What the log has of `session`, and its place in the log; nil: nothing yet.
local function Find(session)
	for number = #log, 1, -1 do
		local kept = log[number]
		if type(kept) == "table" and type(kept.items) == "table" then
			if kept.id == session.id and kept.ml == session.ml then
				return kept, number
			end
		end
	end
	return nil
end

-- Item `index` of `session`, awarded by `by` (a name), as the log has it.
local function Entry(session, index, by)
	local item = session.items[index]
	local answer = item.answers[item.award] or {}
	return {
		link = item.link,
		quality = item.quality,
		from = item.from,
		place = item.place,
		winner = item.award,
		name = item.awardName,
		class = item.awardClass,
		answer = answer.answer,
		roll = answer.roll,
		by = by,
		at = time(),
	}
end

--- Writes down who has item `index` of `session` now, as `by` (a name) decided; with no winner, or taken out
--- of the session, its line goes. A test session isn't kept.
function Log.Keep(session, index, by)
	if session.test then
		return
	end
	local item = session.items[index]
	local kept, number = Find(session)
	if item.award and not item.removed then
		if not kept then
			kept = { id = session.id, ml = session.ml, mlName = session.mlName, started = session.started, items = {} }
			log[#log + 1] = kept
		end
		local before = kept.items[index]
		if type(before) == "table" and before.winner == item.award then
			return -- written down already
		end
		kept.items[index] = Entry(session, index, by)
	elseif kept and kept.items[index] then
		kept.items[index] = nil
		if next(kept.items) == nil then
			table.remove(log, number)
		end
	end
end

------------------------------------------------------------------------------
-- Reading it

local function Text(value)
	return type(value) == "string" and value ~= "" and value or nil
end

-- What a search looks through for `entry`: its item, winner, boss and place, in lower case.
local function Words(entry)
	local id = tonumber(entry.link:match("item:(%d+)"))
	local item = entry.link:match("|h%[(.-)%]|h") or (id and ns.ItemName(id)) or ""
	return table.concat({ item, Text(entry.name) or "", Text(entry.from) or "", Text(entry.place) or "" }, "\n"):lower()
end

-- The items of `kept` that have every word of `words`, in the order they dropped: { items, places = the names
-- of the instances they're from }; and how many there are in all.
local function Read(kept, words)
	local indexes, all = {}, 0
	for index, entry in pairs(type(kept) == "table" and type(kept.items) == "table" and kept.items or {}) do
		if type(index) == "number" and type(entry) == "table" and Text(entry.link) and Text(entry.name) then
			all = all + 1
			local looked, found = #words > 0 and Words(entry) or "", true
			for _, word in ipairs(words) do
				found = found and looked:find(word, 1, true) ~= nil
			end
			indexes[#indexes + 1] = found and index or nil
		end
	end
	table.sort(indexes)
	local items, places, seen = {}, {}, {}
	for _, index in ipairs(indexes) do
		local entry = kept.items[index]
		items[#items + 1] = entry
		local place = Text(entry.place)
		if place and not seen[place] then
			seen[place] = true
			places[#places + 1] = place
		end
	end
	return { items = items, places = places }, all
end

-- A test session's awards so far, as the log would have them; nil without one.
local function Sample()
	local session = ns.LootSession and ns.LootSession.Current()
	if not (session and session.test) then
		return nil
	end
	local items = {}
	for index, item in ipairs(session.items) do
		items[index] = item.award and not item.removed and Entry(session, index, session.mlName) or nil
	end
	return { items = items }
end

--- The sessions with their items, the latest first: { { started, places = { name... }, items = { entry... },
--- test } ... }; how many items these are, and how many the log has. `query`: only the items with each of its
--- words in their own, their winner's, their boss's or their instance's name. A test session's come first
--- while it's on.
function Log.Sessions(query)
	local words = {}
	for word in (query or ""):lower():gmatch("%S+") do
		words[#words + 1] = word
	end
	local out, found, total = {}, 0, 0
	local function Add(kept, order, test)
		local session, all = Read(kept, words)
		total = total + all
		if #session.items > 0 then
			found = found + #session.items
			session.started = type(kept.started) == "number" and kept.started or 0
			session.order, session.test = order, test
			out[#out + 1] = session
		end
	end
	for number, kept in ipairs(log) do
		Add(kept, number)
	end
	local sample = Sample()
	if sample then
		sample.started = math.huge
		Add(sample, #log + 1, true)
	end
	table.sort(out, function(a, b)
		if a.started ~= b.started then
			return a.started > b.started
		end
		return a.order > b.order
	end)
	return out, found, total
end

--- The saved log (at ADDON_LOADED).
function Log.Load(db)
	if type(db.lootLog) ~= "table" then
		db.lootLog = {}
	end
	log = db.lootLog
end
