-- Alerts > "Range" messages: when a spell fails because its target is out of range, one line in
-- the feed shows the spell's icon and how far too far you are ("3 yd") and keeps saying it as you
-- move. It goes the moment the spell reaches; it fades when the target changes or goes, or 10
-- seconds after the last failed cast. Failing again while it shows updates the same line; its
-- sound plays only when it starts.
--
-- The game tells addons the exact distance only to party and raid members (UnitDistanceSquared,
-- where it measures it). For anyone else it only answers yes or no to "within N yards?" for items
-- (RangeData.lua), your spells, and the duel and follow distances. So while you have a target and
-- a Range message is on, its answers are read ten times a second and RangeEstimator.lua turns them,
-- with your position as you move, into a number: about half a yard off in the open world. Inside
-- instances the game hides your position, so there it's the ring the answers allow ("5-10 yd").
--
-- Quirks the checks keep out (found by Distance to Target): corpses and friendly NPCs answer "out" to
-- every item, so items count only when one says "in" and they agree; a few spells answer for your
-- pet (Health Funnel...), so pet spells are left out and a spell that contradicts the rest is
-- ignored after a few times. Items and the duel and follow checks on friends are protected in combat
-- and while the game restricts addons (a boss encounter, a keystone run, a PvP match): calling them
-- blocks the addon, so on friends they're read only when none of that is on.
--
-- Which spell failed: UNIT_SPELLCAST_FAILED, or else the action button or /cast (a macro's too)
-- just used. The game's error comes in the middle of that call, so the error is matched a frame
-- later.
local _, ns = ...
local L = ns.L
local E = ns.RangeEstimator

local Range = {}
ns.Range = Range

local KEY = "range" -- the feed's live line
local UNIT = "target"
local TICK = 0.1 -- seconds between rounds of answers while you have a target
local PAIR = 0.5 -- seconds between the error and the cast it's about
local TIMEOUT = 10 -- seconds after the last failed cast the line gives up
local TOLERANCE = 1.5 -- yards a spell may disagree with the items and interact checks (their edges vary)
local MAX_CONFLICTS = 5 -- disagreements after which a spell is ignored until the spellbook changes
-- Spells that answer for your pet, not your target (by name, every rank): Health Funnel, Mend Pet,
-- Feed Pet, Revive Pet, Eyes of the Beast.
local PET_SPELLS = { 755, 136, 6991, 982, 1002 }

local tracker
local spells -- { { id, inner, outer, helpOnly, conflicts } } by outer edge; nil: read the spellbook
local working = {} -- [kind][range] = the item of that range that answers
local live -- the line showing: { rule, spell, range, failedAt, guid }
local failed, used -- the latest cast that failed, and action or /cast used: { spell, at }
local generation = 0 -- of the tracking loop
local trackedGUID
local itemsAsked = false

local function Secret(value)
	return issecretvalue ~= nil and issecretvalue(value)
end

local function Plain(value, kind)
	if Secret(value) or type(value) ~= kind then
		return nil
	end
	return value
end

-- Whether UI_ERROR_MESSAGE's error is "Out of range".
local function OutOfRange(errorType, message)
	if Secret(errorType) or Secret(message) then
		return false
	end
	if errorType ~= nil and (errorType == LE_GAME_ERR_SPELL_OUT_OF_RANGE or errorType == LE_GAME_ERR_OUT_OF_RANGE) then
		return true
	end
	return type(message) == "string"
		and (message == SPELL_FAILED_OUT_OF_RANGE or message == ERR_OUT_OF_RANGE or message == ERR_SPELL_OUT_OF_RANGE)
end

-- Spell `spell`'s range: max, min (yards), or nil when it has none.
local function SpellRange(spell)
	if not (C_Spell and C_Spell.GetSpellInfo) then
		return nil
	end
	local ok, info = pcall(C_Spell.GetSpellInfo, spell)
	if not ok or type(info) ~= "table" then
		return nil
	end
	local max = Plain(info.maxRange, "number")
	if not max or max <= 0 then
		return nil
	end
	return max, Plain(info.minRange, "number") or 0
end

-- C_Spell.IsSpellInRange as true, false or nil (no answer).
local function InRange(spell, unit)
	local ok, inRange = pcall(C_Spell.IsSpellInRange, spell, unit)
	if not ok or Secret(inRange) or type(inRange) ~= "boolean" then
		return nil
	end
	return inRange
end

local function Rule()
	return ns.ActiveRules("range")[1]
end

------------------------------------------------------------------------------
-- The answers

local function Spellbook(each)
	local book = C_SpellBook
	if
		not (book and book.GetNumSpellBookSkillLines and book.GetSpellBookSkillLineInfo and book.GetSpellBookItemInfo)
	then
		return
	end
	local bank = Enum and Enum.SpellBookSpellBank and Enum.SpellBookSpellBank.Player or 0
	local spellType = Enum and Enum.SpellBookItemType and Enum.SpellBookItemType.Spell or 1
	for line = 1, Plain(book.GetNumSpellBookSkillLines(), "number") or 0 do
		local info = book.GetSpellBookSkillLineInfo(line)
		local offset = info and Plain(info.itemIndexOffset, "number") or 0
		local count = info and Plain(info.numSpellBookItems, "number") or 0
		for index = offset + 1, offset + count do
			local item = book.GetSpellBookItemInfo(index, bank)
			local spell = item and Plain(item.spellID, "number")
			if spell and item.itemType == spellType and not item.isPassive then
				each(spell)
			end
		end
	end
end

-- Your spells with a range, one per distinct range, by where they flip.
local function ReadSpells()
	local pets = {}
	for _, id in ipairs(PET_SPELLS) do
		local name = ns.SpellName(id)
		if name then
			pets[name] = true
		end
	end
	local list, seen = {}, {}
	Spellbook(function(spell)
		local name = ns.SpellName(spell)
		local max, min = SpellRange(spell)
		if not max or (name and pets[name]) then
			return
		end
		local helpful = C_Spell.IsSpellHelpful and C_Spell.IsSpellHelpful(spell) == true
		local harmful = C_Spell.IsSpellHarmful and C_Spell.IsSpellHarmful(spell) == true
		local helpOnly = helpful and not harmful
		local key = min .. "-" .. max .. (helpOnly and "h" or "")
		if not seen[key] then
			seen[key] = true
			list[#list + 1] = {
				id = spell,
				inner = min > 0 and E.Edge(min) or nil,
				outer = E.Edge(max),
				helpOnly = helpOnly,
				conflicts = 0,
			}
		end
	end)
	table.sort(list, function(a, b)
		return a.outer < b.outer
	end)
	return list
end

-- The item of `range` yards (`kind` "harm" or "help") the game answers for: in range, true or false,
-- or nil when none does.
local function ItemAnswer(kind, range, unit)
	if not (C_Item and C_Item.IsItemInRange) then
		return nil
	end
	local known = working[kind][range]
	for _, item in ipairs(known and { known } or ns.RangeItems[kind][range]) do
		local ok, inRange = pcall(C_Item.IsItemInRange, item, unit)
		if ok and not Secret(inRange) and type(inRange) == "boolean" then
			working[kind][range] = item
			return inRange
		end
	end
	working[kind][range] = nil
	return nil
end

-- The item answers this round: { { range, inRange } }, only when one says "in" and they agree
-- (every "out" is nearer than every "in"); otherwise none.
local function ItemAnswers(kind, unit)
	local answers, nearestIn = {}, math.huge
	for range in pairs(ns.RangeItems[kind]) do
		local inRange = ItemAnswer(kind, range, unit)
		if inRange ~= nil then
			answers[#answers + 1] = { range = range, inRange = inRange }
			if inRange and range < nearestIn then
				nearestIn = range
			end
		end
	end
	if nearestIn == math.huge then
		return {}
	end
	for _, answer in ipairs(answers) do
		if not answer.inRange and answer.range > nearestIn then
			return {}
		end
	end
	return answers
end

--- One round of answers about `unit`: the ring lo, hi in yards, centre to centre (hi math.huge:
--- nothing says it's within). `restricted`: in combat or under the game's addon restrictions,
--- when items and the interact checks are protected on friends.
function Range.Measure(unit, hostile, restricted)
	local lo, hi = 0, math.huge
	if hostile or not restricted then
		for _, answer in ipairs(ItemAnswers(hostile and "harm" or "help", unit)) do
			lo, hi = E.Narrow(lo, hi, nil, E.Edge(answer.range), answer.inRange)
		end
		if CheckInteractDistance then
			for index, edge in pairs(E.INTERACT) do
				local ok, inRange = pcall(CheckInteractDistance, unit, index)
				if ok and not Secret(inRange) then
					lo, hi = E.Narrow(lo, hi, nil, edge, inRange == true)
				end
			end
		end
	end
	spells = spells or ReadSpells()
	for _, spell in ipairs(spells) do
		if spell.conflicts < MAX_CONFLICTS and not (hostile and spell.helpOnly) then
			local inRange = InRange(spell.id, unit)
			if inRange ~= nil then
				local conflict
				if inRange then
					conflict = spell.outer < lo - TOLERANCE or (spell.inner ~= nil and spell.inner > hi + TOLERANCE)
				else
					conflict = spell.inner == nil and spell.outer > hi + TOLERANCE
				end
				if conflict then
					spell.conflicts = spell.conflicts + 1
				else
					lo, hi = E.Narrow(lo, hi, spell.inner, spell.outer, inRange)
				end
			end
		end
	end
	return lo, hi
end

-- The distance the game measured (centre to centre), for group members in the open world.
local function Measured(unit)
	if not UnitDistanceSquared then
		return nil
	end
	local ok, squared, checked = pcall(UnitDistanceSquared, unit)
	squared = ok and Plain(squared, "number")
	if squared and squared > 0 and Plain(checked, "boolean") then
		return math.sqrt(squared)
	end
	return nil
end

-- Your position in yards, or nil where the game hides it (instances).
local function Position()
	local ok, y, x = pcall(UnitPosition, "player")
	x, y = ok and Plain(x, "number"), ok and Plain(y, "number")
	if x and y then
		return x, y
	end
	return nil
end

local function Hostile()
	local ok, attackable = pcall(UnitCanAttack, "player", UNIT)
	return ok and Plain(attackable, "boolean") == true
end

local function TargetGUID()
	return Plain(UnitGUID(UNIT), "string")
end

------------------------------------------------------------------------------
-- The line

--- How far past `range` yards the target is, in words, from what the tracker knows (`state`: its
--- lo, hi and distance): "3 yd" (the game measured it, or the estimate), "under 5 yd" or "5-10 yd"
--- (the ring alone), "5+ yd" (nothing reaches further), or nil.
function Range.Shortfall(state, range)
	local edge = E.Edge(range)
	if state.distance then
		return L.RANGE_YARDS:format(math.max(1, math.floor(state.distance - edge + 0.5)))
	end
	if not state.lo then
		return nil
	end
	local from = math.max(0, math.floor(state.lo - edge + 0.5))
	local hi = state.hi
	if hi and hi ~= math.huge and hi - state.lo <= E.WIDE then
		local to = math.floor(hi - edge + 0.5)
		if to < 1 then
			return nil
		elseif from < 1 then
			return L.RANGE_UNDER:format(to)
		end
		return L.RANGE_BETWEEN:format(from, to)
	end
	if from >= 1 then
		return L.RANGE_OVER:format(from)
	end
	return nil
end

--- The line's words for how far too far (`shortfall`): those alone beside the spell's icon, or after
--- the message's own words (`text`) when no icon shows to say what they're about (none, or the
--- Show icons option off).
function Range.LineText(text, shortfall, icon)
	if icon and ns.db.icons then
		return shortfall
	end
	return L.RANGE_FORMAT:format(text, shortfall)
end

-- The line: the message's colour, the spell's icon, and the distance (the message's own words until
-- there's one to show).
local function Message()
	local message = ns.MessageFor(live.rule)
	message.icon = ns.SpellIcon(live.spell)
	local shortfall = Range.Shortfall(tracker, live.range)
	if shortfall then
		message.text = Range.LineText(message.text, shortfall, message.icon)
	end
	return message
end

-- Ends the line: it goes at once when the spell `reached`, otherwise its last words fade.
local function End(reached)
	if not live then
		return
	end
	live = nil
	if reached then
		ns.Feed.RemoveLive(KEY)
	else
		ns.Feed.EndLive(KEY)
	end
end

-- The line, after a round of answers: still out of range, in range, or over.
local function UpdateLine()
	if not live then
		return
	end
	if InRange(live.spell, UNIT) == true then
		End(true)
	elseif GetTime() - live.failedAt > TIMEOUT then
		End(false)
	else
		ns.Feed.ShowLive(KEY, Message())
	end
end

------------------------------------------------------------------------------
-- Tracking the target

-- One round: the target's answers into the tracker, then the line.
local function Track()
	if not UnitExists(UNIT) then
		return
	end
	local measured = Measured(UNIT)
	if measured then
		tracker:Exact(measured)
	else
		local x, y = Position()
		local lo, hi = Range.Measure(UNIT, Hostile(), InCombatLockdown() or ns.AurasSecret())
		tracker:Update(GetTime(), x, y, lo, hi)
	end
	UpdateLine()
end

-- Asks the game for the range items' data, so their answers come.
local function LoadItems()
	if itemsAsked or not (C_Item and C_Item.RequestLoadItemDataByID) then
		return
	end
	itemsAsked = true
	for _, kind in pairs(ns.RangeItems) do
		for _, items in pairs(kind) do
			for _, item in ipairs(items) do
				pcall(C_Item.RequestLoadItemDataByID, item)
			end
		end
	end
end

-- Starts or stops the rounds: they run while you have a target and a Range message is on.
local function Watch()
	local want = Rule() ~= nil and UnitExists(UNIT)
	local guid = want and TargetGUID() or nil
	if not want or guid ~= trackedGUID then
		tracker:Reset()
		End(false)
	end
	trackedGUID = guid
	generation = generation + 1
	if not want then
		return
	end
	LoadItems() -- once, the first time it's needed
	local mine = generation
	local function Round()
		if mine ~= generation then
			return
		end
		Track()
		C_Timer.After(TICK, Round)
	end
	Round()
end

-- A cast of `spell` (nil: unknown) failed for being out of range.
local function Failed(spell)
	local rule = Rule()
	if not rule then
		return
	end
	local range = spell and SpellRange(spell)
	if not (range and UnitExists(UNIT)) then
		End(false)
		ns.Feed.ShowRule(rule) -- nothing to measure: the message as it is, once
		return
	end
	local fresh = live == nil
	live = live or {}
	live.rule, live.spell, live.range, live.failedAt, live.guid = rule, spell, range, GetTime(), TargetGUID()
	if fresh and ns.Sounds then
		ns.Sounds.OnShown(rule)
	end
	ns.Feed.ShowLive(KEY, Message())
end

-- The cast an error at `at` is about: the failed cast, or the action or /cast used, nearest in
-- time (within PAIR seconds).
local function CastAt(at)
	local best, gap
	for _, cast in ipairs({ failed or false, used or false }) do
		local apart = cast and math.abs(at - cast.at)
		if apart and apart <= PAIR and (not gap or apart < gap) then
			best, gap = cast.spell, apart
		end
	end
	return best
end

local function Used(spell)
	spell = Plain(spell, "number")
	if spell then
		used = { spell = spell, at = GetTime() }
	end
end

local function HookCasts()
	-- Action buttons (secure ones call UseAction by name). A macro's /cast comes through
	-- CastSpellByName below.
	if type(UseAction) == "function" and type(GetActionInfo) == "function" then
		hooksecurefunc("UseAction", function(slot)
			local ok, kind, id = pcall(GetActionInfo, slot)
			if ok and kind == "spell" then
				Used(id)
			end
		end)
	end
	if type(CastSpellByName) == "function" and C_Spell and C_Spell.GetSpellInfo then
		hooksecurefunc("CastSpellByName", function(name)
			local ok, info = pcall(C_Spell.GetSpellInfo, name)
			Used(ok and type(info) == "table" and info.spellID or nil)
		end)
	end
	if type(CastSpellByID) == "function" then
		hooksecurefunc("CastSpellByID", Used)
	end
end

--- For tests: whether the line shows, and for which spell; the tracker.
function Range.Live()
	return live ~= nil, live and live.spell
end

function Range.Tracker()
	return tracker
end

function Range.Init()
	if not (C_Spell and C_Spell.IsSpellInRange and E and ns.RangeItems) then
		return
	end
	tracker = E.NewTracker()
	working = { harm = {}, help = {} }
	HookCasts()
	local function OnFailed(unit, _, spell)
		if unit == "player" then
			spell = Plain(spell, "number")
			if spell then
				failed = { spell = spell, at = GetTime() }
			end
		end
	end
	ns.RegisterEvent("UNIT_SPELLCAST_FAILED", OnFailed)
	ns.RegisterEvent("UNIT_SPELLCAST_FAILED_QUIET", OnFailed)
	ns.RegisterEvent("UI_ERROR_MESSAGE", function(errorType, message)
		if OutOfRange(errorType, message) and Rule() then
			local at = GetTime()
			C_Timer.After(0, function()
				Failed(CastAt(at))
			end)
		end
	end)
	ns.RegisterEvent("PLAYER_TARGET_CHANGED", Watch)
	ns.RegisterEvent("PLAYER_ENTERING_WORLD", function()
		End(false) -- a loading screen: start over
		Watch()
	end)
	ns.RegisterEvent("SPELLS_CHANGED", function()
		spells = nil
	end)
	ns.On("RULES_CHANGED", Watch)
	Watch()
end
