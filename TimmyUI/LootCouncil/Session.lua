-- Loot council: the session of a raid run, the same on every TimmyUI of the raid (each keeps its copy in
-- saved data, so a /reload keeps it). The master looter's TimmyUI runs it:
--   items   what dropped (Loot.lua adds them as the master looter opens a corpse), announced to the raid;
--   answers each raider's BiS, Upgrade, OS (off-spec) or Pass with a note and what they wear there, sent to
--           the raid;
--           the council and the master looter keep them, everyone else only their own;
--   rolls   the master looter's TimmyUI rolls 1-100 for a raider's first BiS, Upgrade or OS on an item (a
--           changed answer keeps it), for ties; the council sees them;
--   awards  who gets an item, for everyone to see, as the master looter or a council member decided: a
--           council member's pick goes to the master looter's TimmyUI, which gives the item, so that two
--           picks at once end up the same for all. Whoever decided tells the raid in a raid warning (who
--           can't: the master looter for them), and every TimmyUI writes it in its log (Log.lua);
--   council the raid members the master looter or the raid leader picked.
-- A session belongs to the master looter who started it: only they announce items, roll, give or end, also
-- once the loot method changes (group loot for trash, say). A new one needs the master looter (or the raid
-- leader). The council comes from its master looter or the raid leader. Anyone in the group may answer.
--
-- After a /reload (or joining late, or missing an item) a TimmyUI says hello, with how many items it has:
-- the master looter sends what it lacks, from the whole session to the winners so far; raiders send again
-- what they answered in the last 5 minutes (a master looter or council member may have missed it), and the
-- master looter the rolls of those. Sync (a council member) asks the master looter for every answer on
-- items not yet awarded.
--
-- TimmyUIDB.lootSession = { council = { [GUID] = name } (the council this account sets as master looter or
-- raid leader), session = { id, ml (GUID), mlName, started, test, council = { [GUID] = name }, items = {
-- { link, quality, from (the boss), place (the instance, or out in the world the zone, where it dropped), drop
-- (the index of the first item of its corpse: the items one corpse dropped share it), added, removed, award
-- (GUID), awardName, awardClass, awardBy (the GUID of who decided), source (the corpse's GUID, the master
-- looter's), traded, answers = { [GUID] = answer } } },
-- mine = { [index] = { answer, note, gear, at } }, seen (the items your window had shown when it last
-- closed: those after it are new) } }. An answer: { answer ("bis", "upgrade", "os" or "pass"; "need" from
-- versions 0.1.20 and older), note, gear (item strings), roll, at, name, class }.
local _, ns = ...
local L = ns.L
local Comm = ns.LootComm
local Plain = Comm.Plain

local Session = {}
ns.LootSession = Session

local KEEP = 12 * 3600 -- a session older than this is dropped
local RECENT = 5 * 60 -- answers sent again after someone's /reload
local AGAIN = 30 -- seconds at least between two such re-sends
local HELLO_BATCH = 2 -- seconds the answer to a hello waits, for the next ones' too
local STATE_AGAIN = 15 -- seconds at least between two such answers
local ROLL_BATCH = 2 -- seconds new rolls wait, to go out together
local COUNCIL_BATCH = 2 -- seconds a council change waits, for the next ticks to go with it
local REPLY = 8 -- seconds a council member's pick waits for the master looter's word
local GAP = 3 -- seconds an item that never came is waited for, before asking for it
Session.MAX_NOTE = 100
-- Answers as sent: N (a need), O (off-spec) or P (pass); with N, which need in a field of its own after the
-- note: B (best in slot) or U (an upgrade). Versions 0.1.20 and older take both for a Need and send their Need
-- without it ("need"); 0.1.10 and older know N and P only.
local ANSWERS = { N = "need", O = "os", P = "pass" }
local NEEDS = { B = "bis", U = "upgrade" }
local CODES = { bis = "N", upgrade = "N", need = "N", os = "O", pass = "P" }
local KINDS = { bis = "B", upgrade = "U" }
Session.ROLLED = { bis = true, upgrade = true, need = true, os = true } -- the answers that get a roll

-- The answer sent as `code` and `kind`, or nil.
local function Decode(code, kind)
	local answer = ANSWERS[code or ""]
	if answer == "need" then
		return NEEDS[kind or ""] or "need"
	end
	return answer
end

-- Where an item is worn (its equip location): the slots to compare it with.
local SLOTS = {
	INVTYPE_HEAD = { 1 },
	INVTYPE_NECK = { 2 },
	INVTYPE_SHOULDER = { 3 },
	INVTYPE_BODY = { 4 },
	INVTYPE_CHEST = { 5 },
	INVTYPE_ROBE = { 5 },
	INVTYPE_WAIST = { 6 },
	INVTYPE_LEGS = { 7 },
	INVTYPE_FEET = { 8 },
	INVTYPE_WRIST = { 9 },
	INVTYPE_HAND = { 10 },
	INVTYPE_FINGER = { 11, 12 },
	INVTYPE_TRINKET = { 13, 14 },
	INVTYPE_CLOAK = { 15 },
	INVTYPE_WEAPON = { 16, 17 },
	INVTYPE_2HWEAPON = { 16, 17 },
	INVTYPE_WEAPONMAINHAND = { 16 },
	INVTYPE_WEAPONOFFHAND = { 17 },
	INVTYPE_SHIELD = { 17 },
	INVTYPE_HOLDABLE = { 17 },
	INVTYPE_RANGED = { 18 },
	INVTYPE_RANGEDRIGHT = { 18 },
	INVTYPE_THROWN = { 18 },
	INVTYPE_RELIC = { 18 },
}

local data -- TimmyUIDB.lootSession
local rolls = {} -- the master looter's rolls waiting to go out: [index] = { [GUID] = roll }
local rollsDue = false
local councilDue, gapDue = false, false
local lacking -- the first item that someone who said hello lacks, while the answer is due (the master looter's)
local resent, stateSent = -AGAIN, -STATE_AGAIN -- GetTime of the last re-send, of the last answer to a hello
local wasInGroup = false

local function Changed(what, index)
	ns.Fire("LOOT_COUNCIL_CHANGED", what, index)
end

------------------------------------------------------------------------------
-- Items

--- The item string of `link` ("item:12345:..." without trailing empty fields), or nil.
function Session.ItemString(link)
	if type(link) ~= "string" then
		return nil
	end
	local text = link:match("|H(item:[^|]+)|h") or link:match("^(item:[%d:%-]*)$")
	return text and (text:gsub(":+$", "")) or nil
end

function Session.ItemID(link)
	return type(link) == "string" and tonumber(link:match("item:(%d+)")) or nil
end

--- The slots an item worn like `link` is compared with ({} for one that isn't worn).
function Session.Slots(link)
	local id = Session.ItemID(link)
	local equip = id and C_Item.GetItemInfoInstant and select(4, C_Item.GetItemInfoInstant(id))
	return SLOTS[equip] or {}
end

--- What you wear where `link` goes: item strings.
function Session.Gear(link)
	local gear = {}
	for _, slot in ipairs(Session.Slots(link)) do
		gear[#gear + 1] = Session.ItemString(GetInventoryItemLink("player", slot))
	end
	return gear
end

--- The item level of `item` (a link or an item string), or nil while the game doesn't know it.
function Session.ItemLevel(item)
	if type(item) ~= "string" then
		return nil
	end
	local level = C_Item.GetDetailedItemLevelInfo and C_Item.GetDetailedItemLevelInfo(item)
	if not Plain(level, "number") and C_Item.GetItemInfo then
		level = select(4, C_Item.GetItemInfo(item))
	end
	return Plain(level, "number")
end

------------------------------------------------------------------------------
-- Roles

--- The master looter's GUID, or nil (not master loot, or not in a group).
function Session.MasterLooter()
	if not (IsInGroup() and C_PartyInfo and C_PartyInfo.GetLootMethod) then
		return nil
	end
	local method, party, raid = C_PartyInfo.GetLootMethod()
	local master = Enum and Enum.LootMethod and Enum.LootMethod.Masterlooter or 2
	if method ~= master then
		return nil
	end
	local unit
	if IsInRaid() then
		unit = raid and "raid" .. raid
	elseif party then
		unit = party == 0 and "player" or "party" .. party
	end
	return unit and Plain(UnitGUID(unit), "string") or nil
end

function Session.IsMasterLooter()
	local me = Comm.Me()
	return me ~= nil and Session.MasterLooter() == me
end

local function IsLeader(member)
	return member ~= nil and UnitIsGroupLeader(member.unit) == true
end

--- Whether you may pick the council: the master looter (or the session's), or the group's leader.
function Session.CanManage()
	local session = Session.Current()
	local owner = session ~= nil and not session.test and session.ml == Comm.Me()
	return owner or Session.IsMasterLooter() or UnitIsGroupLeader("player") == true
end

--- The session you follow, or nil.
function Session.Current()
	return data and data.session or nil
end

--- The session you follow when it's a real one of the last 12 hours, or nil.
function Session.Live()
	local session = Session.Current()
	if session and not session.test and session.ml and time() - session.started < KEEP then
		return session
	end
	return nil
end

--- Whether you see everyone's answers: the session's master looter, or in its council.
function Session.IsCouncil()
	local session, me = Session.Current(), Comm.Me()
	return session ~= nil and (session.test or session.ml == me or (me ~= nil and session.council[me] ~= nil))
end

--- Whether the session is yours to run: you started it as master looter (or it's a test).
function Session.IsMine()
	local session = Session.Current()
	return session ~= nil and (session.test or (session.ml ~= nil and session.ml == Comm.Me()))
end

local function Send(kind, ...)
	local session = Session.Current()
	if not (session and session.test) then
		Comm.Send(kind, ...)
	end
end

-- `parts` to the group, joined by ";" after the fields `...`, in as many messages of `kind` as it takes.
local function SendList(parts, kind, ...)
	local fields = { ... }
	local last = #fields + 1
	for _, part in ipairs(parts) do
		local before = fields[last]
		fields[last] = before and before .. ";" .. part or part
		if before and Comm.Length(kind, unpack(fields)) > Comm.MAX then
			fields[last] = before
			Send(kind, unpack(fields))
			fields[last] = part
		end
	end
	if fields[last] then
		Send(kind, unpack(fields))
	end
end

------------------------------------------------------------------------------
-- The session

local function NewSession(id, ml, mlName)
	rolls = {} -- another session's
	data.session = {
		id = id,
		ml = ml,
		mlName = mlName,
		started = tonumber(id) or time(),
		council = {},
		items = {},
		mine = {},
	}
	return data.session
end

-- The council `council` to the group, for session `id` ("": the next one).
local function SendCouncil(id, council)
	local guids = {}
	for guid in pairs(council) do
		guids[#guids + 1] = guid
	end
	table.sort(guids)
	-- A few to a message (a GUID is some 20 letters).
	local parts = math.max(1, math.ceil(#guids / 8))
	for part = 1, parts do
		local chunk = {}
		for index = (part - 1) * 8 + 1, math.min(#guids, part * 8) do
			chunk[#chunk + 1] = guids[index]
		end
		Send("C", id, part, parts, table.concat(chunk, ","))
	end
end

-- An item to the group, shortened to fit if need be: without its boss, then its place, then with its item
-- string for its link. The place, the drop and whether it's taken out come last (older TimmyUIs don't read
-- them all).
local function SendItem(session, index)
	local item = session.items[index]
	local out = item.removed and 1 or ""
	local fields = { item.quality or "", item.from or "", item.link, item.place or "", item.drop or "", out }
	local function Fits()
		return Comm.Length("I", session.id, index, unpack(fields)) <= Comm.MAX
	end
	if not Fits() then
		fields[2] = ""
	end
	if not Fits() then
		fields[4] = ""
	end
	if not Fits() then
		fields[3] = Session.ItemString(item.link) or item.link
	end
	Send("I", session.id, index, unpack(fields))
end

-- Item `index`'s winner to the group, with who decided and (for one who doesn't find them in the group) the
-- winner's name and class. `known`: not new, sent for someone who missed it.
local function SendAward(session, index, known)
	local item = session.items[index]
	local by, name, class = item.awardBy or "", item.awardName or "", item.awardClass or ""
	Send("A", session.id, index, item.award or "", by, known and 1 or "", name, class)
end

-- All of item `index`, for someone who lacks it.
local function SendWhole(session, index)
	local item = session.items[index]
	SendItem(session, index)
	if item.award then
		SendAward(session, index, true)
	end
	if item.removed then
		Send("X", session.id, index, 1)
	end
	if item.traded then
		Send("T", session.id, index)
	end
end

-- How the items up to number `last` stand, for someone who has them, a few to a message: the winner (one who
-- has left the group by name, too), + once they have it, ! taken out.
local function SendStanding(session, last)
	local parts = {}
	for index = 1, last do
		local item = session.items[index]
		local marks = (item.traded and "+" or "") .. (item.removed and "!" or "")
		parts[index] = index .. "=" .. (item.award or "") .. marks
		if item.award and not Comm.Member(item.award) then
			SendAward(session, index, true)
		end
	end
	SendList(parts, "B", session.id)
end

-- Answers the hellos of the last moment: the council, the items from the first one that somebody lacks on,
-- and how those before it stand. Each as it is when its turn comes: what happens now goes first.
local function SendState()
	local first = lacking
	lacking = nil
	local session = Session.Current()
	if not (session and Session.IsMine()) then
		return
	end
	stateSent = GetTime()
	local function Soon(send, number)
		Comm.Idle(function()
			if session == Session.Current() then
				send(session, number)
			end
		end)
	end
	if first == 1 then
		Soon(function()
			Send("S", session.id)
		end)
	end
	Soon(function()
		SendCouncil(session.id, session.council)
	end)
	for index = first, #session.items do
		Soon(SendWhole, index)
	end
	Soon(SendStanding, first - 1)
end

-- Someone's hello: they lack the items from number `first` on.
local function StateLater(first)
	if not lacking then
		C_Timer.After(math.max(HELLO_BATCH, stateSent + STATE_AGAIN - GetTime()), SendState)
	end
	lacking = math.min(lacking or first, first)
end

--- Starts a session (the master looter, as the first item comes), with the council you set.
function Session.Start()
	local me = Comm.Me()
	local session = NewSession(tostring(time()), me, Comm.Member(me) and Comm.Member(me).name or UnitName("player"))
	for guid, name in pairs(data.council) do
		session.council[guid] = name
	end
	Send("S", session.id)
	SendCouncil(session.id, session.council)
	Changed("session")
	return session
end

--- Adds item `link` (quality `quality`, from `from`, a boss's name, at `place`, the instance or zone) to the
--- session, starting one if need be; `drop`: the index of the first item of its corpse (none: this one, the
--- first). Returns its index.
function Session.AddItem(link, quality, from, place, drop)
	local session = Session.Current()
	if not (session and Session.IsMine() and not session.test and time() - session.started < KEEP) then
		session = Session.Start()
	end
	local index = #session.items + 1
	session.items[index] = {
		link = link,
		quality = quality,
		from = from,
		place = place,
		drop = drop or index,
		added = time(),
		answers = {},
	}
	SendItem(session, index)
	Changed("item", index)
	ns.Fire("LOOT_COUNCIL_NEW", index) -- the master looter may want it too
	return index
end

------------------------------------------------------------------------------
-- Awards

-- A test session's made-up raider.
local function Rostered(session, guid)
	for _, member in ipairs(session.roster or {}) do
		if member.guid == guid then
			return member
		end
	end
	return nil
end

-- The name of the council member or master looter with GUID `guid`, in the group or no longer; nil: not known.
local function NameOf(session, guid)
	local member = guid and Comm.Member(guid)
	if member then
		return member.name
	end
	local name = guid and (guid == session.ml and session.mlName or session.council[guid])
	return name ~= "?" and name or nil -- "?": one who had left before you joined
end

-- Who has item `index` now, to the log (which is missing until a restart when it came with an update
-- installed while the game ran).
local function Record(session, index)
	if ns.LootLog then
		ns.LootLog.Keep(session, index, NameOf(session, session.items[index].awardBy))
	end
end

-- Item `index` goes to `guid` (nil: nobody yet), as `by` decided (a GUID; nil: not known); `name` and `class`
-- for a winner this TimmyUI doesn't know. Returns whether that is new, and whether someone else had it before.
local function SetAward(session, index, guid, by, name, class)
	local item = session.items[index]
	local asked = item.asked
	item.asked = nil
	if item.award == guid then
		if asked then
			Changed("award", index)
		end
		return false
	end
	local answer = guid and item.answers[guid]
	local member = guid and (Comm.Member(guid) or Rostered(session, guid)) or { name = name, class = class }
	item.award, item.awardBy = guid, guid and by or nil
	item.awardName = guid and (answer and answer.name or member.name or "?") or nil
	item.awardClass = guid and (answer and answer.class or member.class) or nil
	local before = item.told
	item.told = guid or before
	Record(session, index)
	Changed("award", index)
	return true, guid ~= nil and before ~= nil and before ~= guid
end

-- Whether `unit` may send raid warnings: the raid's leader, or an assistant.
local function MayWarn(unit)
	return Plain(UnitIsGroupLeader(unit), "boolean") == true or Plain(UnitIsGroupAssistant(unit), "boolean") == true
end

-- Whose TimmyUI tells the raid of an award `by` made: theirs, or the master looter's when only they may
-- send raid warnings.
local function Teller(session, by)
	for _, guid in ipairs({ by, session.ml }) do
		local member = Comm.Member(guid)
		if member and MayWarn(member.unit) then
			return guid
		end
	end
	return by
end

-- An item as chat takes it: its link, or its name while the game doesn't know the link.
local function ChatLink(link)
	if link:find("|h%[") then
		return link
	end
	local id = Session.ItemID(link)
	return Plain(select(2, C_Item.GetItemInfo(link)), "string")
		or "[" .. (id and (ns.ItemName(id) or L.UNKNOWN_ITEM:format(id)) or "?") .. "]"
end

-- Tells the raid who won `item`, when that's yours to do: in a raid warning, or in raid chat when neither
-- you nor the master looter may send one; a party in party chat. `corrects`: someone else had it before. A
-- test session's only to you.
local function Announce(session, item, by, corrects)
	if not ns.db.lootCouncilAnnounce then
		return
	end
	local winner = item.award
	local function Text()
		local text = L.LC_ANNOUNCE:format(item.awardName, ChatLink(item.link))
		return corrects and L.LC_CORRECTION:format(text) or text
	end
	if session.test then
		ns.Print(L.LC_TEST_SAYS:format(Text()))
	elseif Teller(session, by) == Comm.Me() then
		Comm.Say(function()
			-- A boss fight may have held it back: only if it still stands.
			if item.award ~= winner or item.removed or not IsInGroup() then
				return nil
			end
			return Text(), IsInRaid() and (MayWarn("player") and "RAID_WARNING" or "RAID") or "PARTY"
		end)
	end
end

-- The master looter's TimmyUI gives item `index` to `guid` (nil: to nobody yet), as `by` decided.
local function Give(session, index, guid, by)
	local new, corrects = SetAward(session, index, guid, by)
	SendAward(session, index)
	if new and guid then
		Announce(session, session.items[index], by, corrects)
	end
end

-- A council member's pick: to the master looter's TimmyUI, which gives the item. Without a word from it in a
-- few seconds (once the pick is out: a boss fight holds it back), you're told.
local function Ask(session, index, guid)
	local item = session.items[index]
	local asked = {}
	item.asked = asked
	Send("D", session.id, index, guid or "")
	local function Check()
		if item.asked ~= asked or session ~= Session.Current() then
			return
		elseif Comm.Pending() > 0 then
			C_Timer.After(REPLY, Check)
			return
		end
		item.asked = nil
		ns.Print(L.LC_NO_REPLY:format(session.mlName or "?"))
		Changed("award", index)
	end
	C_Timer.After(REPLY, Check)
	Changed("award", index)
end

--- Gives item `index` to the raider with GUID `guid` (nil: to nobody yet): the master looter, or a council
--- member through them (item.asked is set until they answer). Returns whether that's yours to do.
function Session.Award(index, guid)
	local session = Session.Current()
	local item = session and session.items[index]
	if not (item and Session.IsCouncil()) or item.removed or item.traded then
		return false
	end
	if Session.IsMine() then
		Give(session, index, guid, Comm.Me())
	else
		Ask(session, index, guid)
	end
	return true
end

--- Item `index` left your bags in a trade with its winner. The master looter tells everyone.
function Session.Traded(index)
	local session = Session.Current()
	local item = session and session.items[index]
	if item then
		item.traded = true
		if Session.IsMine() then
			Send("T", session.id, index)
		end
		Changed("award", index)
	end
end

--- Takes item `index` out of the session (`removed` false: puts it back).
function Session.Remove(index, removed)
	local session = Session.Current()
	local item = session and session.items[index]
	if item and Session.IsMine() then
		item.removed = removed ~= false or nil
		Send("X", session.id, index, item.removed and 1 or 0)
		Record(session, index)
		Changed("item", index)
	end
end

--- Ends the session for everyone.
function Session.End()
	local session = Session.Current()
	if session and Session.IsMine() then
		Send("E", session.id)
		data.session = nil
		Changed("session")
	end
end

------------------------------------------------------------------------------
-- Answers and rolls

-- The master looter's rolls go out together, a message for each item.
local function SendRolls()
	rollsDue = false
	local session = Session.Current()
	for index, list in pairs(session and rolls or {}) do
		local parts = {}
		for guid, roll in pairs(list) do
			parts[#parts + 1] = guid .. "=" .. roll
		end
		table.sort(parts)
		SendList(parts, "L", session.id, index)
	end
	rolls = {}
end

local function QueueRoll(index, guid, roll)
	rolls[index] = rolls[index] or {}
	rolls[index][guid] = roll
	if not rollsDue then
		rollsDue = true
		C_Timer.After(ROLL_BATCH, SendRolls)
	end
end

-- Keeps `answer` of the raid member `member` on item `index`; the master looter rolls for a first BiS,
-- Upgrade or OS.
local function Keep(session, index, member, answer, note, gear, roll)
	local item = session.items[index]
	if not (item and CODES[answer]) then
		return
	end
	local old = item.answers[member.guid] or {}
	-- A Need that doesn't say which (an older master looter's relay) leaves the BiS or Upgrade it stands for.
	if answer == "need" and KINDS[old.answer] then
		answer = old.answer
	end
	item.answers[member.guid] = {
		answer = answer,
		note = note ~= "" and note or nil,
		gear = gear,
		roll = roll or old.roll,
		at = time(),
		name = member.name,
		class = member.class,
	}
	local kept = item.answers[member.guid]
	if Session.ROLLED[answer] and not kept.roll and Session.IsMine() then
		kept.roll = math.random(1, 100)
		if not session.test then
			QueueRoll(index, member.guid, kept.roll)
		end
	end
	Changed("answer", index)
end

-- A note fit to send: one line, no escape codes, at most MAX_NOTE bytes (whole letters).
local function CleanNote(note)
	note = tostring(note or ""):gsub("[|%c]", " "):gsub("%s+", " "):gsub("^ ", "")
	return (ns.Truncate(note, Session.MAX_NOTE):gsub(" $", ""))
end

-- Your answer on item `index` to the raid: shortened to fit (the note's end, then the gear).
local function SendAnswer(session, index, mine)
	local gear = { mine.gear[1] or "", mine.gear[2] or "" }
	local note = mine.note or ""
	local function Length()
		return Comm.Length("R", session.id, index, CODES[mine.answer], gear[1], gear[2], note, KINDS[mine.answer])
	end
	while Length() > Comm.MAX and note ~= "" do
		note = ns.Truncate(note, #note - 10)
	end
	if Length() > Comm.MAX then
		gear[2] = ""
	end
	if Length() > Comm.MAX then
		gear[1] = ""
	end
	Send("R", session.id, index, CODES[mine.answer], gear[1], gear[2], note, KINDS[mine.answer])
end

--- Your window closed having shown the items up to `upTo` (every item so far, without it): those after it
--- are new.
function Session.MarkSeen(upTo)
	local session = Session.Current()
	if session then
		session.seen = math.max(session.seen or 0, math.min(upTo or #session.items, #session.items))
	end
end

--- Answers item `index`: "bis", "upgrade", "os" or "pass" ("need": as versions 0.1.20 and older do), with
--- note `note`. Until it is awarded.
function Session.Answer(index, answer, note)
	local session = Session.Current()
	local item = session and session.items[index]
	if not (item and CODES[answer]) or item.award or item.removed then
		return false
	end
	local mine = { answer = answer, note = CleanNote(note), gear = Session.Gear(item.link), at = time() }
	session.mine[index] = mine
	SendAnswer(session, index, mine)
	if Session.IsCouncil() then
		local me = Comm.Me()
		local member = me and Comm.Member(me) or { guid = me or "player", name = UnitName("player") }
		member.class = member.class or select(2, UnitClass("player"))
		Keep(session, index, member, answer, mine.note, mine.gear)
	end
	Changed("mine", index)
	return true
end

-- Sends again what you answered in the last 5 minutes (at most every 30 seconds).
local function Resend(session)
	if GetTime() - resent < AGAIN then
		return
	end
	resent = GetTime()
	for index, mine in pairs(session.mine) do
		if time() - mine.at <= RECENT and session.items[index] and not session.items[index].award then
			SendAnswer(session, index, mine)
		end
	end
	if Session.IsMine() then
		for index, item in ipairs(session.items) do
			for guid, answer in pairs(item.answers) do
				if answer.roll and time() - answer.at <= RECENT then
					QueueRoll(index, guid, answer.roll)
				end
			end
		end
	end
end

------------------------------------------------------------------------------
-- The council

--- The council: the session's, else the one you set (this account's, sent with your sessions): { [GUID] =
--- name }.
function Session.Council()
	local session = Session.Current()
	return session and not session.test and session.council or data.council
end

-- The council as it is now, to the group: the session's, or with none the one for the master looter's next.
local function SendCouncilNow()
	councilDue = false
	local session = Session.Current()
	if session and not session.test then
		SendCouncil(session.id, session.council)
	elseif not session then
		SendCouncil("", data.council)
	end
end

--- Puts the raid member `member` (Comm.Member) on the council, or off it: the session's (sent to the group a
--- moment later, with the next ticks), and the one you'll start sessions with.
function Session.SetCouncil(member, on)
	if not (member and Session.CanManage()) then
		return false
	end
	data.council[member.guid] = on and member.name or nil
	local session = Session.Current()
	if session and not session.test then
		session.council[member.guid] = on and member.name or nil
	end
	if not councilDue then
		councilDue = true
		C_Timer.After(COUNCIL_BATCH, SendCouncilNow)
	end
	Changed("council")
	return true
end

--- Asks the master looter for every answer on items not yet awarded (a council member).
function Session.Sync()
	local session = Session.Current()
	if session and not session.test and Session.IsCouncil() and not Session.IsMine() then
		Comm.Send("Q", session.id)
		return true
	end
	return false
end

--- How many items of the session you have, from the first on without a gap.
function Session.Have()
	local session = Session.Current()
	local have = 0
	while session and session.items[have + 1] do
		have = have + 1
	end
	return have
end

--- Says hello to the group (after a /reload, or joining it, or missing an item), with the session and how many
--- of its items you have: what the master looter needs to bring you up to date.
function Session.Hello()
	if not (ns.db.lootCouncil or ns.db.lootCouncilRun or Session.IsCouncil()) then
		return
	end
	local session = Session.Current()
	if session and not session.test then
		Comm.Send("H", session.id, Session.Have())
	else
		Comm.Send("H", "")
	end
end

------------------------------------------------------------------------------
-- Messages

-- Whether `member` may start a session: the master looter, or the group's leader.
local function MayStart(member)
	return member.guid == Session.MasterLooter() or IsLeader(member)
end

-- Session `id` of `member`: the one you follow, when it is theirs; or (`create`) a new one, when they may
-- start one (it replaces another).
local function From(member, id, create)
	if not (member and id and id ~= "") then
		return nil
	end
	local session = Session.Current()
	if session and session.id == id and session.ml == member.guid then
		return session
	end
	if create and MayStart(member) then
		return NewSession(id, member.guid, member.name)
	end
	return nil
end

local Handlers = {}

function Handlers.S(member, id)
	if From(member, id, true) then
		Changed("session")
	end
end

-- The council: for the session, from its master looter or the group's leader; or (id "") for the master
-- looter's next one, from the leader.
function Handlers.C(member, id, part, _, guids)
	local session = Session.Current()
	local council
	if id == "" then
		council = IsLeader(member) and Session.IsMasterLooter() and data.council or nil
	elseif session and session.id == id then
		council = (session.ml == member.guid or IsLeader(member)) and session.council or nil
	else
		council = From(member, id, true) and Session.Current().council or nil
	end
	if not council then
		return
	end
	if (tonumber(part) or 1) == 1 then
		wipe(council)
	end
	for guid in tostring(guids or ""):gmatch("[^,]+") do
		local known = Comm.Member(guid)
		council[guid] = known and known.name or "?"
	end
	-- The leader's pick for a session you run: yours from now on too.
	if council ~= data.council and session and session.ml ~= member.guid and Session.IsMine() and not session.test then
		wipe(data.council)
		for guid, name in pairs(council) do
			data.council[guid] = name
		end
	end
	Changed("council")
end

-- Asks (with a hello) for an item before number `last` that never came, unless it's still on its way: looked
-- at again as long as more come in.
local function AskMissing(session, last)
	local have = Session.Have()
	C_Timer.After(GAP, function()
		gapDue = false
		if session ~= Session.Current() or Session.Have() >= last then
			return
		elseif Session.Have() > have then
			gapDue = true
			AskMissing(session, last)
		else
			Session.Hello()
		end
	end)
end

function Handlers.I(member, id, index, quality, from, link, place, drop, removed)
	local session = From(member, id, true)
	index = tonumber(index)
	if not (session and index and link and link ~= "") then
		return
	end
	local had = Session.Have()
	local item = session.items[index] or { answers = {}, added = time() }
	item.link, item.quality, item.from = link, tonumber(quality), from ~= "" and from or nil
	item.place = place ~= "" and place or nil
	item.drop = tonumber(drop)
	item.removed = removed == "1" or nil
	session.items[index] = item
	Changed("item", index)
	-- New ones, up to the first that hasn't come yet: the window.
	for new = had + 1, Session.Have() do
		if not session.items[new].removed then
			ns.Fire("LOOT_COUNCIL_NEW", new)
			break
		end
	end
	if Session.Have() < index and not gapDue then
		gapDue = true
		AskMissing(session, index)
	end
end

function Handlers.X(member, id, index, removed)
	local session = From(member, id)
	index = tonumber(index)
	local item = session and session.items[index or 0]
	if item then
		item.removed = removed == "1" or nil
		Record(session, index)
		Changed("item", index)
	end
end

-- A message's field, nil when it's empty.
local function Field(text)
	return text ~= "" and text or nil
end

-- The master looter's TimmyUI gave item `index` to `guid` ("": to nobody yet), as `by` decided (TimmyUI
-- 0.1.16 and older doesn't say). Who decided may be the one to tell the raid, unless it's `known`: sent
-- again, for one who missed it.
local function Given(session, index, guid, by, known, name, class)
	guid, by = Field(guid), Field(by)
	local new, corrects = SetAward(session, index, guid, by, Field(name), Field(class))
	if not (new and guid) then
		return
	end
	if guid == Comm.Me() then
		ns.Print(L.LC_WON:format(session.items[index].link))
	end
	if by and not known then
		Announce(session, session.items[index], by, corrects)
	end
end

function Handlers.A(member, id, index, guid, by, known, name, class)
	local session = From(member, id)
	index = tonumber(index)
	if session and session.items[index or 0] then
		Given(session, index, guid, by, known == "1", name, class)
	end
end

-- How items stand, sent again for one who missed something: "index=winner", + once they have it, ! taken out.
function Handlers.B(member, id, list)
	local session = From(member, id)
	for index, guid, marks in tostring(list or ""):gmatch("(%d+)=([^+!;]*)([+!]*)") do
		index = tonumber(index)
		local item = session and session.items[index]
		if item then
			item.traded = item.traded or marks:find("+", 1, true) ~= nil or nil
			item.removed = marks:find("!", 1, true) ~= nil or nil
			Given(session, index, guid, nil, true)
			Record(session, index)
		end
	end
	if session then
		Changed("award")
	end
end

-- A council member's pick, for the master looter's TimmyUI: a raider who answered or is here, or ("") nobody.
function Handlers.D(member, id, index, guid)
	local session = Session.Current()
	index = tonumber(index)
	local item = session and session.id == id and session.items[index or 0]
	if not (item and Session.IsMine() and session.council[member.guid]) or item.removed or item.traded then
		return
	end
	guid = Field(guid)
	if not guid or item.answers[guid] or Comm.Member(guid) then
		Give(session, index, guid, member.guid)
	end
end

-- The winner has the item.
function Handlers.T(member, id, index)
	local session = From(member, id)
	index = tonumber(index)
	local item = session and session.items[index or 0]
	if item then
		item.traded = true
		Changed("award", index)
	end
end

function Handlers.E(member, id)
	if From(member, id) then
		data.session = nil
		Changed("session")
	end
end

function Handlers.R(member, id, index, code, gear1, gear2, note, kind)
	local session = Session.Current()
	index = tonumber(index)
	if not (session and session.id == id and index and Decode(code, kind)) then
		return
	end
	if Session.IsCouncil() then
		local gear = {}
		for _, worn in ipairs({ gear1, gear2 }) do
			gear[#gear + 1] = worn ~= "" and worn or nil
		end
		Keep(session, index, member, Decode(code, kind), CleanNote(note), gear)
	end
end

-- Answers the master looter relays (a Sync), with their rolls.
function Handlers.W(member, id, index, guid, code, roll, gear1, gear2, note, kind)
	local session = From(member, id)
	index = tonumber(index)
	if not (session and index and Session.IsCouncil() and Decode(code, kind) and session.items[index]) then
		return
	end
	local raider = Comm.Member(guid) or { guid = guid, name = "?" }
	local gear = {}
	for _, worn in ipairs({ gear1, gear2 }) do
		gear[#gear + 1] = worn ~= "" and worn or nil
	end
	Keep(session, index, raider, Decode(code, kind), CleanNote(note), gear, tonumber(roll))
end

function Handlers.L(member, id, index, list)
	local session = From(member, id)
	index = tonumber(index)
	local item = session and session.items[index or 0]
	if not item then
		return
	end
	for guid, roll in tostring(list or ""):gmatch("([^=;]+)=(%d+)") do
		local answer = item.answers[guid]
		if answer then
			answer.roll = tonumber(roll)
		elseif Session.IsCouncil() then
			-- The roll came first: the answer follows.
			local raider = Comm.Member(guid) or { guid = guid, name = "?" }
			item.answers[guid] = {
				answer = "need",
				roll = tonumber(roll),
				at = time(),
				name = raider.name,
				class = raider.class,
				gear = {},
			}
		end
	end
	Changed("answer", index)
end

function Handlers.H(member, id, have)
	local session = Session.Current()
	if not session or session.test then
		return
	end
	if Session.IsMine() then
		if id == session.id then
			-- One who has yours: what they missed (TimmyUI 0.1.16 and older doesn't say how many items it has).
			local has = math.floor(tonumber(have) or #session.items)
			StateLater(math.max(0, math.min(has, #session.items)) + 1)
		elseif Session.IsMasterLooter() or UnitIsGroupLeader("player") then
			-- One who lacks it: all of it, while you may still start one (others take it only then).
			StateLater(1)
		end
	end
	-- The master looter or a council member back from a /reload: what they may have missed.
	if member.guid == session.ml or session.council[member.guid] then
		Resend(session)
	end
end

function Handlers.Q(member, id)
	local session = Session.Current()
	if not (session and session.id == id and Session.IsMine() and session.council[member.guid]) then
		return
	end
	for index, item in ipairs(session.items) do
		for guid in pairs(item.award and {} or item.answers) do
			Comm.Idle(function()
				local answer = item.answers[guid]
				if session == Session.Current() and not (item.award or item.removed) then
					local gear, roll = answer.gear or {}, answer.roll or ""
					local code, note = CODES[answer.answer], answer.note or ""
					local kind = KINDS[answer.answer]
					Send("W", session.id, index, guid, code, roll, gear[1] or "", gear[2] or "", note, kind)
				end
			end)
		end
	end
end

------------------------------------------------------------------------------
-- A test session (/grey council test): made-up raiders, nothing sent

local TEST_ITEMS = { -- item, boss, place, the first item of its corpse
	{ 16800, "Lucifron", "Molten Core", 1 }, -- Arcanist Boots
	{ 18820, "Lucifron", "Molten Core", 1 }, -- Talisman of Ephemeral Power
	{ 17109, "Magmadar", "Molten Core", 3 }, -- Choker of Enlightenment
	{ 16802, "Gehennas", "Molten Core", 4 }, -- Arcanist Belt
	{ 18813, "Onyxia", "Onyxia's Lair", 5 }, -- Ring of Binding
}
local TEST_RAIDERS = {
	{ "Ana Brindle", "PRIEST" },
	{ "Brenna Vale", "WARLOCK" },
	{ "Thandor Ashby", "DRUID" },
	{ "Corin Pell", "MAGE" },
	{ "Wren Holt", "ROGUE" },
}
local TEST_GEAR = { 16682, 11832, 12103, 16685, 13001 }

function Session.Test()
	local session = Session.Current()
	if session and not session.test then
		return false
	end
	session = NewSession("test", Comm.Me() or "player", UnitName("player"))
	session.test = true
	session.roster = {}
	for number, raider in ipairs(TEST_RAIDERS) do
		session.roster[number] = { guid = "Test-" .. number, name = raider[1], class = raider[2] }
	end
	for index, entry in ipairs(TEST_ITEMS) do
		local link = select(2, C_Item.GetItemInfo(entry[1])) or ("item:" .. entry[1])
		session.items[index] = {
			link = link,
			quality = 4,
			from = entry[2],
			place = entry[3],
			drop = entry[4],
			added = time(),
			answers = {},
		}
		for number, raider in ipairs(TEST_RAIDERS) do
			if (number + index) % 4 ~= 0 then
				local guid = "Test-" .. number
				local answer = ({ [0] = "bis", "upgrade", "os", "pass", "upgrade" })[(number + index) % 5]
				local wants = answer ~= "pass"
				session.items[index].answers[guid] = {
					answer = answer,
					note = wants and L.LC_TEST_NOTES[(number + index) % #L.LC_TEST_NOTES + 1] or nil,
					gear = { "item:" .. TEST_GEAR[index] },
					roll = wants and math.random(1, 100) or nil,
					at = time(),
					name = raider[1],
					class = raider[2],
				}
			end
		end
	end
	Changed("session")
	return true
end

------------------------------------------------------------------------------
-- Saved data

local function CleanAnswer(raw)
	if type(raw) ~= "table" or not CODES[raw.answer] then
		return nil
	end
	local gear = {}
	for _, worn in ipairs(type(raw.gear) == "table" and raw.gear or {}) do
		gear[#gear + 1] = type(worn) == "string" and worn or nil
	end
	return {
		answer = raw.answer,
		note = type(raw.note) == "string" and raw.note or nil,
		gear = gear,
		roll = type(raw.roll) == "number" and raw.roll or nil,
		at = type(raw.at) == "number" and raw.at or 0,
		name = type(raw.name) == "string" and raw.name or "?",
		class = type(raw.class) == "string" and raw.class or nil,
	}
end

local function CleanSession(raw)
	if type(raw) ~= "table" or type(raw.id) ~= "string" or type(raw.items) ~= "table" then
		return nil
	end
	local started = type(raw.started) == "number" and raw.started or 0
	if raw.test or time() - started > KEEP then
		return nil -- a test, or too old
	end
	local session = NewSession(raw.id, raw.ml, raw.mlName)
	session.started = started
	for guid, name in pairs(type(raw.council) == "table" and raw.council or {}) do
		session.council[guid] = type(name) == "string" and name or "?"
	end
	for index, item in ipairs(raw.items) do
		if type(item) ~= "table" or type(item.link) ~= "string" then
			break
		end
		local clean = {
			link = item.link,
			quality = type(item.quality) == "number" and item.quality or nil,
			from = type(item.from) == "string" and item.from or nil,
			added = type(item.added) == "number" and item.added or 0,
			removed = item.removed == true or nil,
			award = type(item.award) == "string" and item.award or nil,
			awardName = type(item.awardName) == "string" and item.awardName or nil,
			awardClass = type(item.awardClass) == "string" and item.awardClass or nil,
			awardBy = type(item.awardBy) == "string" and item.awardBy or nil,
			source = type(item.source) == "string" and item.source or nil,
			place = type(item.place) == "string" and item.place or nil,
			drop = type(item.drop) == "number" and item.drop or nil,
			traded = item.traded == true or nil,
			answers = {},
		}
		clean.told = clean.award
		for guid, answer in pairs(type(item.answers) == "table" and item.answers or {}) do
			clean.answers[guid] = type(guid) == "string" and CleanAnswer(answer) or nil
		end
		session.items[index] = clean
	end
	for index, mine in pairs(type(raw.mine) == "table" and raw.mine or {}) do
		local clean = CleanAnswer(mine)
		if clean and session.items[index] then
			session.mine[index] = clean
		end
	end
	session.seen = type(raw.seen) == "number" and math.min(raw.seen, #session.items) or nil
	return session
end

--- Checks the saved loot council (at ADDON_LOADED).
function Session.Load(db)
	local raw = type(db.lootSession) == "table" and db.lootSession or {}
	data = { council = {}, session = nil }
	for guid, name in pairs(type(raw.council) == "table" and raw.council or {}) do
		if type(guid) == "string" and type(name) == "string" then
			data.council[guid] = name
		end
	end
	db.lootSession = data
	data.session = CleanSession(raw.session)
	-- What was awarded before there was a log, or while it was missing.
	for index, item in ipairs(data.session and data.session.items or {}) do
		if item.award then
			Record(data.session, index)
		end
	end
end

function Session.Init()
	if not data then
		Session.Load(TimmyUIDB)
	end
	for kind, handler in pairs(Handlers) do
		Comm.On(kind, handler)
	end
	-- After a /reload or a login, or as you join a group: hello.
	ns.RegisterEvent("PLAYER_ENTERING_WORLD", function(login, reload)
		if (login or reload) and IsInGroup() then
			C_Timer.After(3, Session.Hello)
		end
	end)
	ns.RegisterEvent("GROUP_ROSTER_UPDATE", function()
		local inGroup = IsInGroup()
		if inGroup and not wasInGroup then
			C_Timer.After(1, Session.Hello)
		end
		wasInGroup = inGroup
	end)
	wasInGroup = IsInGroup()
end
