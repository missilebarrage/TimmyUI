-- The loot council (LootCouncil/): test clients linked in one raid (World.LinkClients). Corin leads the
-- raid and master loots, Brenna sits on the council, Wren raids.
local CLIENTS = {
	{ name = "Corin", surname = "Pell", class = "WARRIOR", guid = "Player-4372-0C000001" },
	{ name = "Brenna", surname = "Vale", class = "PRIEST", guid = "Player-4372-0C000002" },
	{
		name = "Wren",
		surname = "Holt",
		class = "MAGE",
		guid = "Player-4372-0C000003",
		-- Star of Mystaria (61), Magister's Boots (59), Maiden's Circle and Eye of Orgrimmar (63).
		equipped = { [2] = 12103, [8] = 16682, [11] = 13001, [12] = 12545 },
	},
}
local ML, COUNCIL, RAIDER = CLIENTS[1].guid, CLIENTS[2].guid, CLIENTS[3].guid
local BOOTS, CHOKER, BAND, BELT, RARE = 16800, 17109, 19140, 16802, 16682
local CORPSE = "Creature-0-4372-409-12-12118-000001"
local PREFIX = "|cff4fb3ffTimmyUI|r: "

local checked -- the clients a test made (buses and worlds), for their addon errors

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

local function councilTest(name, fn)
	test("loot council: " .. name, function()
		checked = {}
		fn()
		for _, each in ipairs(checked) do
			local errors = each.Errors and each:Errors() or each.errors
			if #errors > 0 then
				error("addon error: " .. tostring(errors[1]), 0)
			end
		end
	end)
end

-- A client's options: CLIENTS[index] with `extra`.
local function Options(index, extra)
	local options = Copy(CLIENTS[index])
	for key, value in pairs(extra or {}) do
		options[key] = value
	end
	return options
end

-- Only Corin runs the loot council; the others keep the defaults (popups on, running one off).
local function Defaults(w)
	if w.playerGUID ~= ML then
		w.ns.Set("lootCouncilRun", false)
	end
end

-- The first `count` clients (all three unless given) in a group of `kind` ("raid" unless given) with
-- `others`, members without TimmyUI; `extra`, options for every client. Corin leads, master loots at
-- epic and runs the loot council.
local function Raid(count, others, kind, extra)
	local worlds = {}
	for index = 1, count or #CLIENTS do
		worlds[index] = World.new(Options(index, extra))
	end
	local raid = World.LinkClients(worlds, kind or "raid", others)
	raid:SetLeader(ML)
	raid:SetMasterLoot(ML, 4)
	for _, w in ipairs(worlds) do
		w:Load(ROOT)
		Defaults(w)
	end
	checked[#checked + 1] = raid
	raid:Advance(5) -- everyone's hello
	return raid, worlds[1], worlds[2], worlds[3]
end

-- A client on its own (not in the raid), with the addon loaded.
local function Solo(options, sv)
	local w = World.new(options or {})
	w:Load(ROOT, sv)
	checked[#checked + 1] = w
	return w, w.ns
end

-- Client `index` (CLIENTS) on its own, with the defaults, to join a raid later.
local function Client(index)
	local w = Solo(Options(index))
	Defaults(w)
	return w
end

-- Client `index` of `raid` reloads (`hold`: the new one isn't loaded yet; call w:Load(ROOT, saved)): in the
-- group from the start, with what it had saved. Returns it (and, held, its saved data).
local function Reload(raid, index, hold)
	local old = raid.worlds[index]
	local saved = Copy(old.env.TimmyUIDB)
	local options = Copy(old.options)
	options.reload = true
	local w = World.new(options)
	raid:Join(w, index)
	if hold then
		return w, saved
	end
	w:Load(ROOT, saved)
	raid:Advance(5)
	return w
end

-- A message as `from` (a client, or { playerName = name } for a member without TimmyUI) sends it: the
-- fields, tab-separated.
local function Forge(raid, from, ...)
	raid.pending[#raid.pending + 1] = {
		from = from,
		prefix = "TimmyUILC",
		text = table.concat({ ... }, "\t"),
		channel = raid.kind == "party" and "PARTY" or "RAID",
	}
	raid:Flush()
end

-- How many messages of `kind` client `w` sent.
local function Count(w, kind)
	local count = 0
	for _, message in ipairs(w.addonSent) do
		count = count + (message.text:match("^%d+\t(%a)\t") == kind and 1 or 0)
	end
	return count
end

-- The last message of `kind` client `w` sent: its text.
local function Last(w, kind)
	for index = #w.addonSent, 1, -1 do
		local text = w.addonSent[index].text
		if text:match("^%d+\t(%a)\t") == kind then
			return text
		end
	end
	return nil
end

-- Corin loots a corpse (`source`, CORPSE unless given) of items `ids`.
local function Loot(raid, ml, ids, source)
	local items = {}
	for index, id in ipairs(ids) do
		items[index] = { id, source = source or CORPSE }
	end
	ml:OpenLoot(items)
	ml:CloseLoot()
	raid:Advance(1)
end

local function Session(w)
	return w.ns.LootSession.Current()
end

-- `w` ticks raid member `guid` in the council menu (or unticks them).
local function Tick(w, guid)
	w.menu = nil
	w.ns.LootBoard.CouncilMenu(w.UIParent)
	assert(w.menu, "no council menu")
	for _, box in ipairs(w.menu.checkboxes) do
		if box.data == guid then
			box.setSelected(box.data)
			return box
		end
	end
	error("no " .. guid .. " in the council menu")
end

-- `w`'s window row for item `index` (the window opened, or turned, at its drop).
local function Row(w, index)
	w.ns.LootAnswer.ShowItem(index)
	for _, row in ipairs(w.ns.LootAnswer.Shown().rows) do
		if row.index == index then
			return row
		end
	end
	return nil
end

-- `w` answers item `index` "need", "os" or "pass", with `note`, in its window, and submits.
local function Answer(w, index, answer, note)
	local row = assert(Row(w, index), "no row for item " .. index)
	row.note:SetText(note or "")
	row.frame[answer]:Click()
	w.ns.LootAnswer.Shown().submit:Click()
end

-- `w`'s council window, item `index` picked.
local function Board(w, index)
	local board = w.ns.LootBoard
	if not board.IsShown() then
		board.Show()
	end
	if index then
		for _, item in ipairs(board.Shown().items) do
			if item.index == index then
				item.frame:Click("LeftButton")
			end
		end
		eq(board.Shown().picked, index, "item " .. index .. " picked")
	end
	return board.Shown()
end

-- The raider named `name` on a board.
local function Raider(shown, name)
	for _, raider in ipairs(shown.raiders) do
		if raider.name:find(name, 1, true) then
			return raider
		end
	end
	return nil
end

-- Corin's right-click on raider `guid` for item `index`: Award (or `clear`: Clear award).
local function Award(w, index, guid, clear)
	for _, raider in ipairs(Board(w, index).raiders) do
		if raider.guid == guid then
			w.menu = nil
			raider.frame:Click("RightButton")
			assert(w.menu, "no award menu")
			local wanted = clear and w.ns.L.LC_CLEAR_AWARD or w.ns.L.LC_AWARD
			for _, button in ipairs(w.menu.buttons) do
				if button.text == wanted then
					button.callback()
					return
				end
			end
			error("no " .. wanted .. " in the menu")
		end
	end
	error("no row for " .. guid)
end

local function Colored(w, name, class)
	return w.ns.ClassColored(name, class)
end

------------------------------------------------------------------------------

councilTest("the master looter's corpse: its epics go to the raid, each once", function()
	local raid, ml, _, raider = Raid()
	Loot(raid, ml, { BOOTS, CHOKER, RARE })
	for _, w in ipairs(raid.worlds) do
		local session = Session(w)
		ok(session ~= nil, w.playerName .. " follows the session")
		eq(#session.items, 2, w.playerName .. ": the two epics, not the rare under the threshold")
		eq(session.ml, ML)
		eq(session.mlName, "Corin")
		eq(w.ns.LootSession.ItemID(session.items[1].link), BOOTS)
		eq(session.items[2].quality, 4)
	end
	local shown = raider.ns.LootAnswer.Shown()
	ok(shown.shown, "the raider's window opened")
	same({ shown.rows[1].index, shown.rows[2].index }, { 1, 2 }, "a drop's items in the order they dropped")
	eq(shown.where, "1 / 1  ·  Elwynn Forest", "the first drop of one; no boss: where it dropped")
	eq(shown.subtitle, "Corin")
	ok(ml.ns.LootAnswer.IsShown(), "the master looter may want one too")
	Loot(raid, ml, { BOOTS, CHOKER, RARE })
	eq(#Session(raider).items, 2, "the same corpse again adds nothing")
	Loot(raid, ml, { BOOTS }, "Creature-0-4372-409-12-12118-000002")
	eq(#Session(raider).items, 3, "another corpse's boots are new")
	-- A raider's own corpse (not the master looter): nothing.
	raider:OpenLoot({ { BELT, source = "Creature-0-4372-409-12-11982-000003" } })
	raider:CloseLoot()
	raid:Advance(1)
	eq(#Session(ml).items, 3)
end)

councilTest("without corpse GUIDs, the same items again within 10 minutes are the same corpse", function()
	local raid, ml, _, raider = Raid()
	for _, w in ipairs(raid.worlds) do
		w.noLootSources = true
	end
	Loot(raid, ml, { BOOTS, CHOKER })
	Loot(raid, ml, { BOOTS, CHOKER })
	eq(#Session(raider).items, 2)
	raid:Advance(11 * 60, 1)
	Loot(raid, ml, { BOOTS, CHOKER })
	eq(#Session(raider).items, 4, "later: another corpse")
end)

councilTest("the boss: items looted after a kill are named after it", function()
	local raid, ml, _, raider = Raid()
	ml:Fire("ENCOUNTER_END", 663, "Lucifron", 9, 40, 1)
	raid:Advance(2)
	Loot(raid, ml, { BOOTS })
	eq(Session(raider).items[1].from, "Lucifron")
	ml:Fire("ENCOUNTER_END", 664, "Magmadar", 9, 40, 0) -- a wipe
	raid:Advance(16 * 60, 1)
	Loot(raid, ml, { CHOKER }, "Creature-0-4372-409-12-11982-000002")
	eq(Session(raider).items[2].from, nil, "15 minutes on, from no boss")
end)

councilTest("answers: Need or Pass with a note and gear; the council sees them all, a raider only theirs", function()
	local raid, ml, council, raider = Raid()
	Tick(ml, COUNCIL)
	raid:Advance(1)
	Loot(raid, ml, { BOOTS, CHOKER, BAND })
	ok(council.ns.LootSession.IsCouncil(), "Brenna is on the council")
	ok(not raider.ns.LootSession.IsCouncil())
	Board(council, 1)
	Answer(raider, 1, "need", "Big upgrade, 2nd set piece")
	ok(Row(raider, 1).need, "Need picked at once")
	Answer(raider, 3, "need")
	raid:Advance(3)
	eq(Raider(council.ns.LootBoard.Shown(), "Wren").answer, "Need", "the open window keeps up")
	Answer(raider, 1, "pass")
	raid:Advance(1)
	eq(Raider(council.ns.LootBoard.Shown(), "Wren").answer, "Pass", "a Pass too (it has no roll)")
	Answer(raider, 1, "need", "Big upgrade, 2nd set piece")
	raid:Advance(3)
	local row = Row(raider, 1)
	ok(row.need and not row.pass, "Need picked")
	eq(row.gear[1].text, "59 " .. raider.ns.LootAnswer.Difference(66, 59), "what Wren wears there")
	-- The council's board.
	local shown = Board(council, 1)
	eq(shown.head.name, Session(council).items[1].link)
	local wren = Raider(shown, "Wren")
	eq(wren.guid, RAIDER)
	eq(wren.name, Colored(council, "Wren", "MAGE"))
	eq(wren.answer, "Need")
	eq(wren.note, "Big upgrade, 2nd set piece")
	ok(tonumber(wren.roll) ~= nil, "a roll for ties")
	eq(#wren.gear, 1)
	eq(wren.gear[1].text, "59 " .. council.ns.LootAnswer.Difference(66, 59))
	eq(wren.gear[1].link, "item:16682::::::::60")
	eq(Raider(shown, "Brenna").answer, "No answer")
	eq(Raider(shown, "Corin").answer, "No answer")
	-- The full note on hover.
	council.tooltip = {}
	wren.frame.scripts.OnEnter(wren.frame)
	local said = {}
	for _, call in ipairs(council.tooltip) do
		said[#said + 1] = call[1] .. ":" .. tostring(call[2])
	end
	ok(table.concat(said, " "):find("AddLine:Big upgrade, 2nd set piece", 1, true), "the note in the tooltip")
	-- Both rings for a ring.
	wren = Raider(Board(council, 3), "Wren")
	eq(#wren.gear, 2)
	eq(wren.gear[1].text, "63 " .. council.ns.LootAnswer.Difference(71, 63))
	eq(wren.gear[2].text, "61 " .. council.ns.LootAnswer.Difference(71, 61))
	-- The master looter sees the same, with the same roll.
	eq(Raider(Board(ml, 1), "Wren").roll, Raider(Board(council, 1), "Wren").roll)
	-- Wren keeps only her own answers; /tui council shows her own items.
	eq(next(Session(raider).items[1].answers), nil)
	eq(Session(raider).mine[1].note, "Big upgrade, 2nd set piece")
	raider.printed = {}
	raider.env.SlashCmdList.TIMMYUI("council")
	ok(not raider.ns.LootBoard.IsShown())
	eq(raider.printed[1], PREFIX .. raider.ns.L.LC_NOT_COUNCIL)
	ok(raider.ns.LootAnswer.IsShown())
end)

councilTest("a note added after answering goes with the answer on Submit", function()
	local raid, ml, _, raider = Raid()
	Loot(raid, ml, { BOOTS })
	Answer(raider, 1, "pass")
	raid:Advance(3)
	local row = Row(raider, 1)
	ok(row.pass, "your answer shows")
	row.note:SetText("Offspec only")
	raider.ns.LootAnswer.Shown().submit:Click()
	raid:Advance(3)
	local answer = Session(ml).items[1].answers[RAIDER]
	eq(answer.answer, "pass")
	eq(answer.note, "Offspec only")
end)

councilTest("rolls: the master looter's, one per raider and item; a changed answer keeps it", function()
	local raid, ml, council, raider = Raid()
	Tick(ml, COUNCIL)
	Loot(raid, ml, { BOOTS })
	Answer(raider, 1, "need")
	Answer(council, 1, "need", "me too")
	Answer(ml, 1, "need")
	raid:Advance(3)
	local shown = Board(council, 1)
	local first = Raider(shown, "Wren").roll
	-- Needs, high rolls first.
	local rolls = {}
	for index = 1, 3 do
		eq(shown.raiders[index].answer, "Need")
		rolls[index] = tonumber(shown.raiders[index].roll)
	end
	ok(rolls[1] >= rolls[2] and rolls[2] >= rolls[3], "by roll")
	Answer(raider, 1, "pass")
	raid:Advance(3)
	shown = Board(council, 1)
	eq(Raider(shown, "Wren").answer, "Pass")
	eq(Raider(shown, "Wren").roll, "", "no roll for a Pass")
	eq(shown.raiders[3].answer, "Pass", "a Pass after the Needs")
	Answer(raider, 1, "need")
	raid:Advance(3)
	eq(Raider(Board(council, 1), "Wren").roll, first, "the same roll as before")
	eq(Raider(Board(ml, 1), "Wren").roll, first)
end)

councilTest("awards: the master looter's right-click; the raid sees the winner, who is told", function()
	local raid, ml, council, raider = Raid()
	Tick(ml, COUNCIL)
	Loot(raid, ml, { BOOTS, CHOKER })
	Answer(raider, 1, "need")
	raid:Advance(3)
	raider.printed, council.printed = {}, {}
	Award(ml, 1, RAIDER)
	raid:Advance(1)
	local L = raider.ns.L
	eq(ml.ns.LootBoard.Shown().head.award, L.LC_AWARDED:format(Colored(ml, "Wren", "MAGE")), "the open window")
	eq(#council.printed, 0, "only the winner is told")
	eq(Row(raider, 1).winner, L.LC_AWARDED:format(L.LC_YOU))
	ok(not Row(raider, 1).open, "no answering once awarded")
	eq(raider.printed[1], PREFIX .. L.LC_WON:format(Session(raider).items[1].link))
	ok(not raider.ns.LootSession.Answer(1, "pass", ""))
	eq(Row(council, 1).winner, L.LC_AWARDED:format(Colored(council, "Wren", "MAGE")))
	local shown = Board(council, 1)
	ok(Raider(shown, "Wren").awarded)
	ok(not Raider(shown, "Brenna").awarded)
	eq(shown.head.award, L.LC_AWARDED:format(Colored(council, "Wren", "MAGE")))
	ok(shown.items[1].detail:find("Wren", 1, true), "the item's line names the winner")
	-- Only the master looter's right-click awards.
	council.menu = nil
	Raider(shown, "Wren").frame:Click("RightButton")
	eq(council.menu, nil)
	-- To the master looter himself: no chat line for him.
	ml.printed = {}
	Award(ml, 2, ML)
	raid:Advance(1)
	eq(#ml.printed, 0)
	eq(Session(raider).items[2].award, ML)
	-- To someone who didn't answer, and cleared.
	Award(ml, 2, COUNCIL)
	raid:Advance(1)
	eq(Session(raider).items[2].awardName, "Brenna")
	eq(Session(raider).items[2].awardClass, "PRIEST")
	Award(ml, 2, COUNCIL, true)
	raid:Advance(1)
	eq(Session(raider).items[2].award, nil)
	ok(Row(raider, 2).open)
end)

councilTest("trust: items, rolls, awards and the end only from the master looter", function()
	local raid, ml, council, raider = Raid()
	Tick(ml, COUNCIL)
	Loot(raid, ml, { BOOTS })
	local id, link = Session(ml).id, Session(ml).items[1].link
	local Comm = raider.ns.LootComm
	Comm.Send("A", id, 1, RAIDER)
	Comm.Send("I", id, 2, 4, "", link)
	Comm.Send("L", id, 1, RAIDER .. "=100")
	Comm.Send("C", id, 1, 1, RAIDER)
	Comm.Send("E", id)
	raid:Advance(2)
	for _, w in ipairs({ ml, council }) do
		local session = Session(w)
		ok(session ~= nil, w.playerName .. ": not ended")
		eq(#session.items, 1, w.playerName .. ": no item from a raider")
		eq(session.items[1].award, nil, w.playerName .. ": no award from a raider")
		eq(session.council[RAIDER], nil, w.playerName .. ": no council from a raider")
	end
	-- One that says it is the master looter's, sent by someone else: dropped.
	Forge(raid, raider, 1, "A", ML, id, 1, RAIDER)
	eq(Session(council).items[1].award, nil, "a forged award")
	-- From someone outside the group, another version or another session: dropped.
	Forge(raid, raider, 1, "R", "Player-4372-0DEAD000", id, 1, "N", "", "", "")
	eq(next(Session(ml).items[1].answers), nil)
	Forge(raid, raider, 2, "R", RAIDER, id, 1, "N", "", "", "")
	eq(next(Session(ml).items[1].answers), nil, "another protocol version")
	Forge(raid, raider, 1, "R", RAIDER, "999", 1, "N", "", "", "")
	eq(next(Session(ml).items[1].answers), nil, "another session")
	-- A raider's answer is fine.
	Forge(raid, raider, 1, "R", RAIDER, id, 1, "N", "", "", "hi")
	eq(Session(ml).items[1].answers[RAIDER].note, "hi")
	-- Sync only for the council.
	Forge(raid, raider, 1, "Q", RAIDER, id)
	raid:Advance(1)
	eq(Count(ml, "W"), 0, "not for a raider")
	Forge(raid, council, 1, "Q", COUNCIL, id)
	raid:Advance(1)
	eq(Count(ml, "W"), 1, "for the council")
	-- A raider's TimmyUI doesn't award, remove, end or pick the council, here or anywhere.
	local Own = raider.ns.LootSession
	Own.Award(1, RAIDER)
	Own.Remove(1)
	Own.End()
	ok(not Own.SetCouncil({ guid = RAIDER, name = "Wren" }, true))
	ok(not Own.Answer(1, "maybe", ""), "no such answer")
	raid:Advance(3)
	for _, w in ipairs({ ml, council, raider }) do
		local item = Session(w).items[1]
		ok(item.award == nil and not item.removed, w.playerName)
		eq(Session(w).council[RAIDER], nil, w.playerName)
	end
	eq(Session(raider).mine[1], nil)
	raider.printed = {}
	raider.ns.LootBoard.CouncilMenu(raider.UIParent)
	eq(raider.printed[1], PREFIX .. raider.ns.L.LC_COUNCIL_NOT_LEADER, "not during a session either")
end)

councilTest("the council: the raid leader or the master looter picks it; it goes with the session", function()
	local raid, ml, council, raider = Raid()
	raid:SetLeader(RAIDER) -- Wren leads, Corin master loots
	raid:Advance(1)
	council.printed = {}
	council.ns.LootBoard.CouncilMenu(council.UIParent)
	eq(council.printed[1], PREFIX .. council.ns.L.LC_COUNCIL_NOT_LEADER, "Brenna may not")
	local box = Tick(raider, COUNCIL)
	ok(box.isSelected(box.data), "ticked")
	raid:Advance(3) -- ticks go out together, 2 seconds on
	eq(ml.ns.LootSession.Council()[COUNCIL], "Brenna", "the master looter's next session gets it")
	Loot(raid, ml, { BOOTS })
	ok(council.ns.LootSession.IsCouncil(), "Brenna sees the answers")
	ok(not raider.ns.LootSession.IsCouncil(), "the leader picks it without being on it")
	Answer(raider, 1, "need")
	raid:Advance(3)
	eq(Session(council).items[1].answers[RAIDER].answer, "need")
	-- Off again, during the session.
	Tick(raider, COUNCIL)
	raid:Advance(3)
	ok(not council.ns.LootSession.IsCouncil())
	eq(ml.ns.LootSession.Council()[COUNCIL], nil)
	-- A raid of 40 scrolls.
	eq(raider.menu.scrollExtent, 400)
	-- The next session keeps the leader's last pick: off, then on again.
	ml.ns.LootSession.End()
	raid:Advance(1)
	Loot(raid, ml, { CHOKER }, "Creature-0-4372-409-12-11982-000004")
	ok(not council.ns.LootSession.IsCouncil(), "still off")
	Tick(raider, COUNCIL)
	raid:Advance(3)
	ok(council.ns.LootSession.IsCouncil(), "on again")
	ml.ns.LootSession.End()
	raid:Advance(1)
	Loot(raid, ml, { BAND }, "Creature-0-4372-409-12-11982-000005")
	ok(council.ns.LootSession.IsCouncil(), "and on in the next session")
	-- Unticked between sessions: off in the list kept for the next one.
	ml.ns.LootSession.End()
	raid:Advance(1)
	Tick(raider, COUNCIL)
	eq(raider.ns.LootSession.Council()[COUNCIL], nil)
	raid:Advance(3)
	eq(ml.ns.LootSession.Council()[COUNCIL], nil, "the master looter's too")
end)

councilTest("a boss fight: messages wait through its lockdown, then go", function()
	local raid, ml, _, raider = Raid()
	Loot(raid, ml, { BOOTS })
	raider.addonLockdown = true
	Answer(raider, 1, "need", "now")
	raid:Advance(5)
	eq(Session(ml).items[1].answers[RAIDER], nil, "held")
	eq(raider.ns.LootComm.Pending(), 1)
	raider.addonLockdown = false
	raider:Fire("ADDON_RESTRICTION_STATE_CHANGED", 1, 0)
	raid:Advance(3)
	eq(Session(ml).items[1].answers[RAIDER].note, "now")
	eq(raider.ns.LootComm.Pending(), 0)
	-- In a fight the window waits for its end.
	ok(not raider.ns.LootAnswer.IsShown(), "Submit closed it")
	raider:EnterCombat()
	Loot(raid, ml, { CHOKER })
	ok(not raider.ns.LootAnswer.IsShown(), "not in a fight")
	raider:LeaveCombat()
	ok(raider.ns.LootAnswer.IsShown(), "after it")
end)

councilTest("the game's allowance: a burst of items goes out a message a second past the first ones", function()
	local raid, ml, _, raider = Raid()
	local link = ml:ItemLinkOf(BOOTS)
	for _ = 1, 14 do
		ml.ns.LootSession.AddItem(link, 4, nil)
	end
	raid:Flush()
	local first = #Session(raider).items
	ok(first > 0 and first < 14, "some at once: " .. first)
	raid:Advance(4)
	ok(#Session(raider).items < 14, "the rest a second each")
	raid:Advance(10)
	eq(#Session(raider).items, 14)
	eq(ml.addonThrottled, nil, "never over the game's allowance")
end)

councilTest("a /reload: the session stays, and what was missed meanwhile comes again", function()
	local raid, ml, _, raider = Raid()
	Tick(ml, COUNCIL)
	Loot(raid, ml, { BOOTS, CHOKER })
	Answer(raider, 1, "need", "first")
	raid:Advance(3)
	local roll = Session(ml).items[1].answers[RAIDER].roll
	-- Corin reloads; Wren answers meanwhile.
	local saved = Copy(ml.env.TimmyUIDB)
	local options = Copy(CLIENTS[1])
	options.reload = true
	local again = World.new(options)
	raid:Join(again, 1)
	Answer(raider, 2, "need", "while you were away")
	raid:Advance(2)
	again:Load(ROOT, saved)
	raid:Advance(6)
	local session = Session(again)
	ok(session ~= nil, "the session after the /reload")
	eq(#session.items, 2)
	eq(session.items[1].answers[RAIDER].roll, roll, "the saved answer and roll")
	eq(session.items[2].answers[RAIDER].note, "while you were away", "sent again after the hello")
	ok(session.items[2].answers[RAIDER].roll ~= nil, "rolled now")
	ok(again.ns.LootSession.IsMine(), "still the master looter's")
	-- Wren reloads: her answers stay.
	saved = Copy(raider.env.TimmyUIDB)
	options = Copy(CLIENTS[3])
	options.reload = true
	local wren = World.new(options)
	raid:Join(wren, 3)
	wren:Load(ROOT, saved)
	raid:Advance(5)
	wren.ns.LootAnswer.Show()
	ok(not wren.ns.LootAnswer.Shown().forward:IsEnabled(), "the newest drop: nothing new after a /reload")
	ok(Row(wren, 1).need, "her Need after a /reload")
	eq(Row(wren, 2).note:GetText(), "while you were away")
end)

councilTest("Sync: a council member gets every answer on items not awarded yet", function()
	local raid, ml, council, raider = Raid()
	Loot(raid, ml, { BAND, CHOKER })
	Answer(raider, 1, "need", "boots please")
	Answer(raider, 2, "pass")
	raid:Advance(3)
	Award(ml, 2, RAIDER)
	Tick(ml, COUNCIL)
	raid:Advance(3)
	eq(next(Session(council).items[1].answers), nil, "on the council after the answers")
	local shown = Board(council, 1)
	ok(shown.buttons.sync, "Sync for a council member")
	eq(Board(ml).buttons.sync, nil, "not for the master looter")
	council.printed = {}
	shown.buttons.sync:Click()
	eq(council.printed[1], PREFIX .. council.ns.L.LC_SYNCING)
	raid:Advance(3)
	local answer = Session(council).items[1].answers[RAIDER]
	eq(answer.note, "boots please")
	eq(answer.roll, Session(ml).items[1].answers[RAIDER].roll)
	eq(answer.name, "Wren")
	eq(answer.class, "MAGE")
	same(answer.gear, { "item:13001::::::::60", "item:12545::::::::60" }, "both rings")
	eq(Session(council).items[2].answers[RAIDER], nil, "an awarded item's are left out")
	eq(next(Session(raider).items[1].answers), nil, "a raider off the council ignores them")
end)

councilTest("joining late: the open items come, with the window", function()
	local raid, ml = Raid(2)
	Loot(raid, ml, { BOOTS, CHOKER })
	local wren = Client(3)
	ok(Session(wren) == nil)
	raid:Join(wren)
	raid:Advance(4)
	eq(#Session(wren).items, 2)
	ok(wren.ns.LootAnswer.IsShown())
	local wrenRow = Raider(Board(ml, 1), "Wren")
	ok(wrenRow, "Wren on the board")
	eq(wrenRow.answer, "No answer", "without an answer yet")
end)

councilTest("trading: a winner's items go in the trade window; once gone, traded", function()
	local raid, ml = Raid()
	Loot(raid, ml, { BOOTS, CHOKER })
	ml:AddBagItem(BOOTS, 7200)
	ml:AddBagItem(CHOKER, 7200)
	Award(ml, 1, RAIDER)
	Award(ml, 2, COUNCIL)
	raid:Advance(1)
	ml.printed = {}
	ml:OpenTrade(RAIDER)
	raid:Advance(0.5)
	eq(ml.trade.items[1].id, BOOTS, "Wren's boots")
	eq(ml.trade.items[2], nil, "only hers")
	eq(ml.printed[1], PREFIX .. ml.ns.L.LC_TRADE_PLACED:format(Session(ml).items[1].link))
	ml:FinishTrade(true)
	raid:Advance(1.5)
	ok(Session(ml).items[1].traded)
	local shown = Board(ml, 1)
	ok(shown.items[1].faded and shown.items[1].detail:find(ml.ns.L.LC_TRADED, 1, true), "shown as traded")
	ml:OpenTrade(RAIDER)
	raid:Advance(0.5)
	eq(next(ml.trade.items), nil, "nothing more for her")
	ml:FinishTrade(false)
	-- Cancelled: not traded.
	ml:OpenTrade(COUNCIL)
	raid:Advance(0.5)
	eq(ml.trade.items[1].id, CHOKER)
	ml:FinishTrade(false)
	raid:Advance(1.5)
	ok(not Session(ml).items[2].traded)
	-- Someone with nothing awarded: nothing.
	ml:OpenTrade("Player-4372-0C0000FF")
	raid:Advance(0.5)
	eq(next(ml.trade.items), nil)
	ml:FinishTrade(false)
	raid:Advance(1.5)
end)

councilTest("the holder's trade times, and Add from bags", function()
	local raid, ml, _, raider = Raid()
	Loot(raid, ml, { BOOTS })
	ml:AddBagItem(BOOTS, 2 * 3600 + 5 * 60)
	ml:AddBagItem(BELT, 20 * 60) -- looted before the session ran
	ml:AddBagItem(RARE, 3600) -- under the threshold
	raid:Advance(1)
	local shown = Board(ml)
	eq(shown.items[1].time, "2h 4m")
	ml.printed = {}
	shown.buttons.add:Click()
	eq(ml.printed[1], PREFIX .. ml.ns.L.LC_ADDED_ONE)
	raid:Advance(1)
	eq(#Session(raider).items, 2)
	eq(raider.ns.LootSession.ItemID(Session(raider).items[2].link), BELT)
	shown = Board(ml)
	eq(shown.items[2].time, "19m")
	ml.printed = {}
	shown.buttons.add:Click()
	eq(ml.printed[1], PREFIX .. ml.ns.L.LC_ADDED_NONE)
	eq(Board(raider).buttons.add, nil, "only the master looter's")
	eq(Board(raider).items[1].time, "", "only the holder's times")
end)

councilTest("Remove: an item out of the session for everyone, and back", function()
	local raid, ml, council, raider = Raid()
	Tick(ml, COUNCIL)
	Loot(raid, ml, { BOOTS, CHOKER })
	local shown = Board(ml)
	ml.menu = nil
	shown.items[2].frame:Click("RightButton")
	eq(ml.menu.buttons[1].text, ml.ns.L.LC_REMOVE)
	ml.menu.buttons[1].callback()
	raid:Advance(1)
	eq(#raider.ns.LootAnswer.Shown().rows, 1, "gone from the raider's window")
	eq(#Board(council).items, 1, "and the council's")
	shown = Board(ml)
	eq(#shown.items, 2, "the master looter still sees it, to put it back")
	ok(shown.items[2].faded)
	ok(not raider.ns.LootSession.Answer(2, "need", ""), "no answer to it")
	shown.items[2].frame:Click("RightButton")
	eq(ml.menu.buttons[1].text, ml.ns.L.LC_PUT_BACK)
	ml.menu.buttons[1].callback()
	raid:Advance(1)
	eq(#raider.ns.LootAnswer.Shown().rows, 2)
	council.menu = nil
	Board(council).items[1].frame:Click("RightButton")
	eq(council.menu, nil, "only the master looter's")
end)

councilTest("End session: two clicks end it for the whole raid", function()
	local raid, ml, council, raider = Raid()
	Tick(ml, COUNCIL)
	Loot(raid, ml, { BOOTS })
	local shown = Board(ml)
	eq(Board(council).buttons.finish, nil, "only the master looter's")
	shown.buttons.finish:Click()
	ok(Session(ml) ~= nil, "one click asks")
	eq(shown.buttons.finish.text:GetText(), ml.ns.L.LC_END_SURE)
	raid:Advance(4)
	eq(shown.buttons.finish.text:GetText(), ml.ns.L.LC_END, "the question goes")
	shown.buttons.finish:Click()
	shown.buttons.finish:Click()
	raid:Advance(1)
	for _, w in ipairs(raid.worlds) do
		eq(Session(w), nil, w.playerName)
	end
	eq(Board(ml).empty, ml.ns.L.LC_NO_SESSION)
	eq(raider.ns.LootAnswer.Shown().empty, raider.ns.L.LC_NO_ITEMS)
	-- The next corpse starts another.
	Loot(raid, ml, { CHOKER })
	eq(#Session(raider).items, 1)
end)

councilTest("the board: Need by roll, then Pass, then those who haven't answered (TimmyUI or not)", function()
	local raid, ml, council, raider = Raid(3, { { name = "Thandor", surname = "Ashby", class = "DRUID" } })
	Loot(raid, ml, { BOOTS })
	Answer(raider, 1, "need")
	Answer(council, 1, "pass", "not for me")
	raid:Advance(3)
	local shown = Board(ml, 1)
	local order = {}
	for _, row in ipairs(shown.raiders) do
		order[#order + 1] = row.answer
	end
	same(order, { "Need", "Pass", "No answer", "No answer" })
	eq(shown.raiders[1].guid, RAIDER)
	eq(shown.raiders[2].note, "not for me")
	eq(Raider(shown, "Thandor").answer, "No answer")
	eq(shown.subtitle, "Corin")
	ok(shown.buttons.council and shown.buttons.add and shown.buttons.finish, "the master looter's buttons")
end)

councilTest("settings: popups off, no window; Run the loot council off, no session", function()
	local raid, ml, _, raider = Raid()
	raider.ns.Set("lootCouncil", false)
	Loot(raid, ml, { BOOTS })
	ok(not raider.ns.LootAnswer.IsShown(), "no popup")
	eq(#Session(raider).items, 1, "the session is still followed")
	ml.ns.Set("lootCouncilRun", false)
	Loot(raid, ml, { CHOKER }, "Creature-0-4372-409-12-11982-000002")
	eq(#Session(ml).items, 1, "no more items")
	eq(Option(raider, "loot", "lootCouncil"):GetValue(), false)
	eq(Option(ml, "loot", "lootCouncilRun"):GetValue(), false)
	raider.ns.Window.Close()
	ml.ns.Window.Close()
end)

councilTest("new installs: popups on, running one off", function()
	local _, ns = Solo({ fresh = true })
	eq(ns.db.lootCouncil, true)
	eq(ns.db.lootCouncilRun, false)
end)

councilTest("saved: a session older than 12 hours is gone at login, a test session too", function()
	local w = World.new({})
	local now = w.env.time()
	local function Saved(started, test)
		return {
			lootSession = {
				council = { [COUNCIL] = "Brenna", [7] = "bad" },
				session = {
					id = tostring(started),
					ml = ML,
					mlName = "Corin",
					started = started,
					test = test,
					council = {},
					items = {
						{ link = "item:16800", quality = 4, answers = { [RAIDER] = { answer = "need", roll = 7 } } },
					},
					mine = {},
				},
			},
		}
	end
	w:Load(ROOT, Saved(now - 13 * 3600))
	checked[#checked + 1] = w
	eq(w.ns.LootSession.Current(), nil, "too old")
	same({ w.ns.LootSession.Council()[COUNCIL], w.ns.LootSession.Council()[7] }, { "Brenna", nil }, "the council stays")
	local _, ns = Solo({}, Saved(now - 3600))
	eq(ns.LootSession.Current().items[1].answers[RAIDER].roll, 7, "a recent one stays")
	_, ns = Solo({}, Saved(now - 60, true))
	eq(ns.LootSession.Current(), nil, "a test isn't kept")
end)

councilTest("/tui council test: a sample session only on your screen", function()
	local w, ns = Solo()
	local L = ns.L
	w.printed = {}
	w.env.SlashCmdList.TIMMYUI("council test")
	eq(w.printed[1], PREFIX .. L.LC_TEST_STARTED)
	local shown = ns.LootBoard.Shown()
	ok(shown.shown)
	eq(#shown.items, 5)
	eq(shown.subtitle, L.LC_TEST)
	eq(shown.filter.text, "All instances (5)", "two instances to filter by")
	eq(#shown.raiders, 5, "the made-up raiders, answered or not")
	eq(shown.raiders[1].answer, "Need")
	local answers = {}
	for _, raider in ipairs(Board(w, 2).raiders) do
		answers[raider.answer] = true
	end
	ok(answers.Need and answers.OS and answers.Pass, "Need, OS and Pass among them")
	Board(w, 1)
	ok(shown.buttons.finish and not shown.buttons.sync and not shown.buttons.add)
	-- Answering it yourself.
	w.env.SlashCmdList.TIMMYUI("loot")
	Answer(w, 1, "need", "mine")
	w:Advance(1)
	ok(Raider(Board(w, 1), "Tim"), "your own answer on the board")
	-- Awarding a made-up raider (one who didn't answer).
	Award(w, 1, "Test-3")
	w:Advance(1)
	eq(Board(w, 1).head.award, L.LC_AWARDED:format(Colored(w, "Thandor Ashby", "DRUID")))
	eq(#w.addonSent, 0, "nothing sent")
	-- Another test while one is on: a new one; End session ends it.
	shown = Board(w)
	shown.buttons.finish:Click()
	shown.buttons.finish:Click()
	eq(ns.LootSession.Current(), nil)
	w.env.SlashCmdList.TIMMYUI("council")
	eq(Board(w).empty, L.LC_NO_SESSION)
end)

councilTest("/tui council test: not while a real session is on", function()
	local raid, ml, council = Raid(2)
	Loot(raid, ml, { BOOTS })
	council.printed = {}
	council.env.SlashCmdList.TIMMYUI("council test")
	eq(council.printed[1], PREFIX .. council.ns.L.LC_TEST_BUSY)
	ok(not Session(council).test)
end)

councilTest("the settings page: the council, the windows and a test session", function()
	local raid, ml = Raid(2)
	ml.menu = nil
	PageButton(ml, "loot", ml.ns.L.BUTTON_LC_COUNCIL):Click()
	ok(ml.menu and #ml.menu.checkboxes == 2, "Corin and Brenna to pick from")
	PageButton(ml, "loot", ml.ns.L.BUTTON_LC_OPEN):Click()
	ok(ml.ns.LootBoard.IsShown())
	ml.ns.LootBoard.Hide()
	local w, ns = Solo()
	PageButton(w, "loot", ns.L.BUTTON_LC_TEST):Click()
	ok(ns.LootBoard.IsShown() and ns.LootSession.Current().test)
	raid:Advance(1)
end)

councilTest("the session stays its master looter's when the loot method changes", function()
	local raid, ml, council = Raid(2)
	Loot(raid, ml, { BOOTS, CHOKER })
	Answer(council, 1, "need")
	raid:Advance(3)
	raid:SetMasterLoot(nil) -- group loot for the trash, or after the last boss
	raid:Advance(1)
	ok(ml.ns.LootSession.IsMine(), "still Corin's")
	local shown = Board(ml, 1)
	ok(shown.buttons.finish and shown.buttons.add and shown.buttons.council, "with its buttons")
	Award(ml, 1, COUNCIL)
	raid:Advance(1)
	eq(Session(council).items[1].award, COUNCIL, "awarded under group loot")
	-- Wren joins now: Corin (the leader) still sends her the session.
	local wren = Client(3)
	raid:Join(wren)
	raid:Advance(4)
	eq(#Session(wren).items, 2)
	Answer(wren, 2, "need")
	raid:Advance(3)
	ok(Session(ml).items[2].answers[RAIDER].roll, "rolled by Corin")
	-- Master loot to Brenna: her corpse starts her own session; Corin's is no longer followed.
	raid:SetLeader(COUNCIL)
	raid:SetMasterLoot(COUNCIL)
	Loot(raid, council, { BAND }, "Creature-0-4372-409-12-11982-000009")
	eq(Session(council).ml, ML, "not with Run the loot council off")
	council.ns.Set("lootCouncilRun", true)
	Loot(raid, council, { BAND }, "Creature-0-4372-409-12-11982-000010")
	for _, w in ipairs(raid.worlds) do
		eq(Session(w).ml, COUNCIL, w.playerName)
		eq(#Session(w).items, 1, w.playerName)
	end
	ml.ns.LootComm.Send("A", Session(wren).id, 1, RAIDER)
	raid:Advance(1)
	eq(Session(wren).items[1].award, nil, "Corin can't award in Brenna's session")
end)

councilTest("a test session left on: the next corpse starts a real one", function()
	local raid, ml, _, raider = Raid()
	ml.env.SlashCmdList.TIMMYUI("council test")
	ok(Session(ml).test)
	Loot(raid, ml, { BOOTS })
	ok(not Session(ml).test, "a real session")
	eq(#Session(ml).items, 1)
	eq(#Session(raider).items, 1, "the raid has it")
end)

councilTest("a party works too: master loot, answers, rolls and awards", function()
	local party, ml, council, raider = Raid(3, nil, "party")
	Tick(ml, COUNCIL)
	Loot(party, ml, { BOOTS })
	eq(#Session(raider).items, 1)
	eq(ml.addonSent[#ml.addonSent].channel, "PARTY")
	Answer(raider, 1, "need")
	party:Advance(3)
	local roll = Session(ml).items[1].answers[RAIDER].roll
	ok(roll ~= nil)
	eq(Session(council).items[1].answers[RAIDER].roll, roll)
	eq(#Board(ml, 1).raiders, 3, "Corin too")
	Award(ml, 1, RAIDER)
	party:Advance(1)
	eq(Session(raider).items[1].award, RAIDER)
end)

councilTest("long messages: a note on long gear is cut to fit 255 letters, never lost", function()
	local raid, ml, _, raider = Raid()
	-- Rings with an enchant, a suffix and a unique ID: long item strings.
	raider.equippedLinks = {
		[11] = "|cff1eff00|Hitem:13001:1883:0:0:0:0:-1234:1234567890:60:0:0:0:0:0:0:0:0:0|h[Maiden's Circle]|h|r",
		[12] = "|cff1eff00|Hitem:12545:1883:0:0:0:0:-1235:1234567891:60:0:0:0:0:0:1:2:3:4:5:6:7|h[Eye of Orgrimmar]|h|r",
	}
	Loot(raid, ml, { BAND })
	local note = string.rep("é", 50) -- 100 bytes
	raider.ns.LootSession.Answer(1, "need", note)
	raid:Advance(3)
	local sent = Last(raider, "R")
	ok(#sent <= 255 and #sent > 245, "at most 255 letters, and no shorter than it must be: " .. #sent)
	local fields = {}
	for field in (sent .. "\t"):gmatch("(.-)\t") do
		fields[#fields + 1] = field
	end
	eq(raider.ns.LootComm.Length(fields[2], unpack(fields, 4)), #sent, "Length counts it right")
	local answer = Session(ml).items[1].answers[RAIDER]
	ok(answer ~= nil, "it arrived")
	eq(#answer.gear, 2, "both rings")
	ok(#answer.note < #note and note:sub(1, #answer.note) == answer.note, "the note's start")
	eq(#answer.note % 2, 0, "whole letters")
	-- An item with a long link, from a boss with a long name: the name goes, then the link's text.
	local Session_ = ml.ns.LootSession
	Session_.AddItem(ml:ItemLinkOf(CHOKER), 4, string.rep("Boss ", 50))
	local long = "|cffa335ee|Hitem:16800::::::::60:::::|h[" .. string.rep("X", 240) .. "]|h|r"
	Session_.AddItem(long, 4, "Ragnaros")
	raid:Advance(3)
	local items = Session(raider).items
	eq(items[2].link, ml:ItemLinkOf(CHOKER))
	eq(items[2].from, nil, "too long a name: left out")
	eq(items[3].link, "item:16800::::::::60", "too long a link: its item string")
	ok(#Last(ml, "I") <= 255)
	-- Gear that doesn't fit even without a note: the second item goes.
	local huge = ":" .. string.rep("1234567890", 13)
	raider.equippedLinks = {
		[11] = "|cff1eff00|Hitem:13001" .. huge .. "|h[Maiden's Circle]|h|r",
		[12] = "|cff1eff00|Hitem:12545" .. huge .. "|h[Eye of Orgrimmar]|h|r",
	}
	Loot(raid, ml, { BAND }, "Creature-0-4372-409-12-11982-000006")
	raider.ns.LootSession.Answer(4, "need", "")
	raid:Advance(3)
	same(Session(ml).items[4].answers[RAIDER].gear, { "item:13001" .. huge }, "the first ring")
end)

councilTest("the game refusing a message: tried again until it goes, or dropped when it never can", function()
	local raid, ml, _, raider = Raid()
	Loot(raid, ml, { BOOTS, CHOKER, BAND })
	local Comm = raider.ns.LootComm
	-- A passing error: tried again every 2 seconds.
	raider.addonResult = World.ADDON_RESULT.GeneralError
	raider.ns.LootSession.Answer(1, "need", "one")
	raid:Advance(5)
	eq(Comm.Pending(), 1)
	raider.addonResult = nil
	raid:Advance(2.5)
	eq(Comm.Pending(), 0)
	eq(Session(ml).items[1].answers[RAIDER].note, "one")
	-- One that never goes: dropped after 10 tries.
	raider.addonResult = World.ADDON_RESULT.GeneralError
	raider.ns.LootSession.Answer(2, "need", "two")
	raid:Advance(25)
	eq(Comm.Pending(), 0, "given up")
	raider.addonResult = nil
	raid:Advance(3)
	eq(Session(ml).items[2].answers[RAIDER], nil)
	-- Not in a group, as the game says: dropped at once.
	raider.addonResult = World.ADDON_RESULT.NotInGroup
	raider.ns.LootSession.Answer(3, "pass")
	eq(Comm.Pending(), 0)
	raider.addonResult = nil
	-- The game's allowance used up (by another addon): it waits for it.
	raider.addonTokens, raider.addonFilled = 0, raider.now
	raider.ns.LootSession.Answer(3, "need", "three")
	eq(Comm.Pending(), 1, "waits")
	raid:Advance(2)
	eq(Comm.Pending(), 0)
	eq(Session(ml).items[3].answers[RAIDER].note, "three")
	eq(raider.addonThrottled, 1, "one try the game refused, then it waited")
	-- Out of the group meanwhile: dropped, not sent to the next group.
	raider.addonLockdown = true
	raider.ns.LootSession.Answer(1, "pass", "gone")
	raider:SetGroup("none")
	raid:Advance(3)
	eq(Comm.Pending(), 0)
	raider.addonLockdown = false
	raid:Relink()
	raid:Advance(5)
	eq(Session(ml).items[1].answers[RAIDER].note, "one", "never sent")
end)

councilTest("a boss fight: messages wait through its lockdown however long, and go when it ends", function()
	local raid, ml, _, raider = Raid()
	Loot(raid, ml, { BOOTS, CHOKER, BAND, BELT })
	local Comm = raider.ns.LootComm
	-- Three minutes; the end comes with ADDON_RESTRICTION_STATE_CHANGED.
	raider.addonLockdown = true
	raider.ns.LootSession.Answer(1, "need", "first")
	raid:Advance(180, 0.5)
	raid:Advance(1)
	eq(Comm.Pending(), 1, "held")
	raider.addonLockdown = false
	raider:Fire("ADDON_RESTRICTION_STATE_CHANGED", 1, 0)
	raid:Advance(0.7)
	eq(Session(ml).items[1].answers[RAIDER].note, "first", "sent as it ended")
	raid:Advance(3) -- the tries left over end
	-- The end with ENCOUNTER_END.
	raider.addonLockdown = true
	raider.ns.LootSession.Answer(2, "need", "second")
	raid:Advance(6.2)
	raider.addonLockdown = false
	raider:Fire("ENCOUNTER_END", 663, "Lucifron", 9, 40, 1)
	raid:Advance(1.3)
	eq(Session(ml).items[2].answers[RAIDER].note, "second")
	raid:Advance(3)
	-- An end the game doesn't tell: the next try.
	raider.addonLockdown = true
	raider.ns.LootSession.Answer(3, "need", "third")
	raid:Advance(3)
	raider.addonLockdown = false
	raid:Advance(1.2)
	eq(Session(ml).items[3].answers[RAIDER].note, "third")
	-- Longer than 15 minutes: dropped.
	raider.addonLockdown = true
	raider.ns.LootSession.Answer(4, "need", "fourth")
	raid:Advance(16 * 60, 1)
	eq(Comm.Pending(), 0)
	raider.addonLockdown = false
	raid:Advance(3)
	eq(Session(ml).items[4].answers[RAIDER], nil)
end)

councilTest("a /reload keeps all of it: winners, removed and traded items, the corpses looted", function()
	local raid, ml, council, raider = Raid()
	Tick(ml, COUNCIL)
	ml:Fire("ENCOUNTER_END", 663, "Lucifron", 9, 40, 1)
	Loot(raid, ml, { BOOTS, CHOKER, BAND })
	ml:AddBagItem(BOOTS, 7200)
	Answer(raider, 1, "need", "boots")
	raid:Advance(3)
	Award(ml, 1, RAIDER)
	Award(ml, 2, COUNCIL)
	ml.ns.LootSession.Remove(3)
	raid:Advance(1)
	ml:OpenTrade(RAIDER)
	raid:Advance(0.5)
	ml:FinishTrade(true)
	raid:Advance(1.5)
	local before = Copy(Session(ml))
	local again = Reload(raid, 1)
	local after = Session(again)
	for _, key in ipairs({ "id", "ml", "mlName", "started" }) do
		eq(after[key], before[key], key)
	end
	eq(after.council[COUNCIL], "Brenna")
	for index, item in ipairs(before.items) do
		for _, key in ipairs({
			"link",
			"quality",
			"from",
			"place",
			"added",
			"removed",
			"award",
			"awardName",
			"awardClass",
		}) do
			eq(after.items[index][key], item[key], index .. ": " .. key)
		end
		eq(after.items[index].source, CORPSE, index .. ": its corpse")
	end
	ok(after.items[1].traded, "traded")
	eq(after.items[1].from, "Lucifron")
	local answer, was = after.items[1].answers[RAIDER], before.items[1].answers[RAIDER]
	for _, key in ipairs({ "answer", "note", "roll", "at", "name", "class" }) do
		eq(answer[key], was[key], "answer: " .. key)
	end
	eq(answer.gear[1], was.gear[1])
	-- The same corpse again: nothing new.
	Loot(raid, again, { BOOTS, CHOKER, BAND })
	eq(#Session(again).items, 3)
	-- The council's copy after its /reload.
	local brenna = Reload(raid, 2)
	eq(Session(brenna).items[1].answers[RAIDER].note, "boots")
	ok(brenna.ns.LootSession.IsCouncil())
	eq(council.playerName, "Brenna")
end)

councilTest("saved data that isn't right is cleaned at login", function()
	local w = World.new({})
	local now = w.env.time()
	w:Load(ROOT, {
		lootSession = {
			council = "nope",
			session = {
				id = "1",
				ml = ML,
				started = now,
				council = { [COUNCIL] = 5 },
				items = {
					{
						link = "item:16800",
						quality = "4",
						from = 5,
						added = "x",
						removed = "yes",
						award = 7,
						awardName = {},
						awardClass = 3,
						source = 1,
						traded = 1,
						answers = {
							[RAIDER] = {
								answer = "need",
								note = 5,
								gear = { "item:1", 7 },
								roll = "9",
								at = "x",
								name = 3,
								class = {},
							},
							[5] = { answer = "need" },
							[COUNCIL] = { answer = "maybe" },
						},
					},
					{ link = 5 },
					{ link = "item:2" },
				},
				mine = { [1] = { answer = "pass", gear = "x", at = 1 }, [9] = { answer = "need" } },
			},
		},
	})
	checked[#checked + 1] = w
	local session = w.ns.LootSession.Current()
	eq(#session.items, 1, "up to the first item that isn't one")
	local item = session.items[1]
	for _, key in ipairs({ "quality", "from", "removed", "award", "awardName", "awardClass", "source", "traded" }) do
		eq(item[key], nil, key)
	end
	eq(item.added, 0)
	eq(session.council[COUNCIL], "?")
	local answer = item.answers[RAIDER]
	same(
		{ answer.answer, answer.note, answer.roll, answer.at, answer.name, answer.class },
		{ "need", nil, nil, 0, "?", nil }
	)
	same(answer.gear, { "item:1" })
	eq(item.answers[5], nil)
	eq(item.answers[COUNCIL], nil, "not an answer")
	same(session.mine[1].gear, {})
	eq(session.mine[9], nil, "no such item")
	eq(next(w.env.TimmyUIDB.lootSession.council), nil, "your council: not a list")
	local _, ns = Solo({}, { lootSession = { session = { id = "2", ml = ML, started = now, items = "x" } } })
	eq(ns.LootSession.Current(), nil, "no items: no session")
end)

councilTest("a council of more than 8 goes out in parts", function()
	local others = {}
	for index = 1, 12 do
		others[index] = { name = "Member" .. index, class = "PALADIN" }
	end
	local raid, ml, council = Raid(2, others)
	Tick(ml, COUNCIL)
	for _, other in ipairs(raid.others) do
		Tick(ml, other.guid)
	end
	raid:Advance(3)
	eq(Count(ml, "C"), 2, "13 ticks in a row: sent once, in two parts")
	Loot(raid, ml, { BOOTS })
	raid:Advance(3)
	local count = 0
	for _ in pairs(Session(council).council) do
		count = count + 1
	end
	eq(count, 13)
	ok(council.ns.LootSession.IsCouncil())
	eq(Session(council).council[raid.others[12].guid], "Member12")
end)

councilTest("rolls: later answers get theirs too, and a crowd's rolls all reach the council", function()
	local others = {}
	for index = 1, 12 do
		others[index] = { name = "Member" .. index, class = "PALADIN" }
	end
	local raid, ml, council, raider = Raid(3, others)
	Tick(ml, COUNCIL)
	Loot(raid, ml, { BOOTS, CHOKER })
	Answer(raider, 1, "need")
	raid:Advance(3)
	Answer(raider, 2, "need")
	raid:Advance(3)
	ok(Session(council).items[2].answers[RAIDER].roll, "a second batch")
	-- Twelve more Needs on the boots (as if they all ran TimmyUI).
	local id = Session(ml).id
	for _, other in ipairs(raid.others) do
		Forge(raid, { playerName = other.name }, 1, "R", other.guid, id, 1, "N", "", "", "")
	end
	raid:Advance(5)
	local rolled = 0
	for guid, answer in pairs(Session(council).items[1].answers) do
		ok(answer.roll, guid .. " has a roll")
		eq(answer.roll, Session(ml).items[1].answers[guid].roll, guid)
		rolled = rolled + 1
	end
	eq(rolled, 13)
	eq(Count(ml, "L"), 4, "each roll sent once: two batches, then the crowd's in two messages")
end)

councilTest("a council member's /reload: answers given meanwhile come again, with their rolls", function()
	local raid, ml, council, raider = Raid()
	Tick(ml, COUNCIL)
	Loot(raid, ml, { BOOTS, CHOKER })
	Answer(ml, 2, "pass")
	local brenna, saved = Reload(raid, 2, true)
	Answer(raider, 1, "need", "meanwhile")
	raid:Advance(3)
	brenna:Load(ROOT, saved)
	raid:Advance(6)
	local answer = Session(brenna).items[1].answers[RAIDER]
	eq(answer.note, "meanwhile")
	eq(answer.roll, Session(ml).items[1].answers[RAIDER].roll)
	eq(council.playerName, "Brenna")
end)

councilTest("after a /reload only recent answers on open items go again", function()
	local raid, ml, _, raider = Raid()
	Loot(raid, ml, { BOOTS, CHOKER, BAND })
	Answer(raider, 1, "need")
	Answer(raider, 2, "need")
	raid:Advance(3)
	Award(ml, 2, RAIDER)
	raid:Advance(6 * 60, 1)
	Answer(raider, 3, "pass")
	raid:Advance(40)
	local sent = Count(raider, "R")
	local again = Reload(raid, 1)
	raid:Advance(3)
	eq(Count(raider, "R"), sent + 1, "only the boots' answer of a minute ago")
	again.ns.LootSession.Hello()
	raid:Advance(3)
	eq(Count(raider, "R"), sent + 1, "not again within 30 seconds")
end)

councilTest("notes: one line, no escape codes, at most 100 letters' worth", function()
	local raid, ml, _, raider = Raid()
	Loot(raid, ml, { BOOTS, CHOKER })
	raider.ns.LootSession.Answer(1, "need", "|cffff0000red|r\nline  two")
	raider.ns.LootSession.Answer(2, "need", string.rep("ab", 80))
	raid:Advance(3)
	eq(Session(ml).items[1].answers[RAIDER].note, "cffff0000red r line two")
	eq(Session(ml).items[2].answers[RAIDER].note, string.rep("ab", 50))
end)

councilTest("joining late: awards and the council come too; joiners close together get the session once", function()
	local raid, ml = Raid(1, { { name = "Thandor", class = "DRUID" } })
	Loot(raid, ml, { BOOTS, CHOKER })
	Award(ml, 1, raid.others[1].guid)
	ml.ns.LootSession.SetCouncil({ guid = COUNCIL, name = "Brenna" }, true)
	raid:Advance(20)
	local brenna, wren = Client(2), Client(3)
	raid:Join(brenna)
	raid:Join(wren)
	raid:Advance(5)
	eq(Session(wren).items[1].awardName, "Thandor")
	eq(Session(wren).items[1].awardClass, "DRUID")
	ok(brenna.ns.LootSession.IsCouncil(), "the council came")
	eq(Count(ml, "S"), 2, "at its start, and once for the two")
	-- A roster change after joining: no hello again.
	local hellos = Count(wren, "H")
	raid:Relink()
	wren:LoadingScreen()
	raid:Advance(4)
	eq(Count(wren, "H"), hellos, "no hello for a roster change or a loading screen")
	-- Wren's /reload: she has the session, so it isn't sent again.
	raid:Advance(20)
	local states = Count(ml, "S")
	Reload(raid, 3)
	eq(Count(ml, "S"), states)
end)

councilTest("Forever names: first name and surname on every window", function()
	local raid, ml, council, raider = Raid(3, nil, nil, { regional = true })
	Tick(ml, COUNCIL)
	Loot(raid, ml, { BOOTS })
	eq(Session(raider).mlName, "Corin Pell")
	eq(Session(ml).mlName, "Corin Pell")
	eq(raider.ns.LootAnswer.Shown().subtitle, "Corin Pell")
	Answer(raider, 1, "need")
	raid:Advance(3)
	eq(Raider(Board(council, 1), "Wren").name, Colored(council, "Wren Holt", "MAGE"))
	Award(ml, 1, RAIDER)
	raid:Advance(1)
	eq(Session(council).items[1].awardName, "Wren Holt")
end)

councilTest("new drops pop up on their own, nothing picked; Submit sends the picks and notes, and closes", function()
	local raid, ml, _, raider = Raid()
	Loot(raid, ml, { BOOTS, CHOKER })
	local shown = raider.ns.LootAnswer.Shown()
	ok(shown.shown)
	eq(#shown.rows, 2)
	ok(not shown.submit:IsEnabled(), "nothing picked yet")
	Row(raider, 1).note:SetText("BiS")
	Row(raider, 1).frame.need:Click()
	Row(raider, 2).frame.pass:Click()
	ok(Row(raider, 1).need and Row(raider, 2).pass, "picked")
	ok(shown.submit:IsEnabled())
	raid:Advance(3)
	eq(next(Session(ml).items[1].answers), nil, "nothing sent before Submit")
	shown.submit:Click()
	ok(not raider.ns.LootAnswer.IsShown(), "Submit closes it")
	raid:Advance(3)
	eq(Session(ml).items[1].answers[RAIDER].answer, "need")
	eq(Session(ml).items[1].answers[RAIDER].note, "BiS")
	eq(Session(ml).items[2].answers[RAIDER].answer, "pass")
	-- The next corpse: only its drop, cleared.
	Loot(raid, ml, { BELT }, "Creature-0-4372-409-12-11982-000007")
	shown = raider.ns.LootAnswer.Shown()
	ok(shown.shown)
	eq(#shown.rows, 1, "only the new drop")
	local belt = shown.rows[1]
	eq(belt.index, 3)
	ok(not belt.need and not belt.pass, "nothing picked")
	eq(belt.note:GetText(), "", "no note")
	ok(not shown.submit:IsEnabled())
end)

councilTest("closing without Submit sends nothing; those items don't pop up again, /tui loot has them", function()
	local raid, ml, _, raider = Raid()
	Loot(raid, ml, { BOOTS })
	local row = Row(raider, 1)
	row.note:SetText("only a note")
	ok(not raider.ns.LootAnswer.Shown().submit:IsEnabled(), "a note alone isn't an answer")
	row.frame.need:Click()
	raider.ns.LootAnswer.Shown().frame:Hide() -- its X, or Escape
	raid:Advance(3)
	eq(Session(ml).items[1].answers[RAIDER], nil, "nothing sent")
	Loot(raid, ml, { CHOKER }, "Creature-0-4372-409-12-11982-000007")
	local shown = raider.ns.LootAnswer.Shown()
	eq(#shown.rows, 1)
	eq(shown.rows[1].index, 2, "only the new drop pops up")
	shown.frame:Hide()
	raider.env.SlashCmdList.TIMMYUI("loot")
	shown = raider.ns.LootAnswer.Shown()
	eq(shown.rows[1].index, 2, "/tui loot: the newest drop")
	ok(shown.back:IsEnabled() and not shown.forward:IsEnabled())
	shown.back:Click()
	shown = raider.ns.LootAnswer.Shown()
	eq(shown.rows[1].index, 1, "Back: the drop before")
	ok(not shown.rows[1].need, "the pick not sent is gone")
	eq(shown.rows[1].note:GetText(), "")
end)

councilTest("a note being typed stays with its item when another drop comes in", function()
	local raid, ml, _, raider = Raid()
	Loot(raid, ml, { BOOTS })
	local box = Row(raider, 1).note
	box:SetFocus()
	box:SetText("for the boots")
	Loot(raid, ml, { CHOKER }, "Creature-0-4372-409-12-11982-000007")
	local shown = raider.ns.LootAnswer.Shown()
	eq(#shown.rows, 1, "the window stays on its drop")
	eq(shown.rows[1].note:GetText(), "for the boots")
	ok(shown.forward.active, "Next lights up: a new drop")
	eq(Row(raider, 2).note:GetText(), "", "the new drop's note is empty")
	eq(Row(raider, 1).note:GetText(), "for the boots", "the boots keep theirs")
	Row(raider, 1).frame.need:Click()
	raider.ns.LootAnswer.Shown().submit:Click()
	raid:Advance(3)
	eq(Session(ml).items[1].answers[RAIDER].note, "for the boots")
	eq(Session(ml).items[2].answers[RAIDER], nil, "no pick, nothing sent")
end)

councilTest("/tui loot shows your answers; Submit sends only what changed", function()
	local raid, ml, _, raider = Raid()
	Loot(raid, ml, { BOOTS, CHOKER })
	Answer(raider, 1, "need", "boots")
	Answer(raider, 2, "need")
	raid:Advance(3)
	local sent = Count(raider, "R")
	raider.env.SlashCmdList.TIMMYUI("loot")
	ok(Row(raider, 1).need and Row(raider, 2).need)
	eq(Row(raider, 1).note:GetText(), "boots")
	Row(raider, 2).frame.pass:Click()
	raider.ns.LootAnswer.Shown().submit:Click()
	raid:Advance(3)
	eq(Count(raider, "R"), sent + 1, "only the changed one")
	eq(Session(ml).items[2].answers[RAIDER].answer, "pass")
	eq(Session(ml).items[1].answers[RAIDER].note, "boots")
	-- Escape in a note puts back what it said.
	raider.env.SlashCmdList.TIMMYUI("loot")
	local box = Row(raider, 1).note
	box:SetFocus()
	box:SetText("oops")
	box.scripts.OnEscapePressed(box)
	eq(box:GetText(), "boots")
	-- An item awarded meanwhile: its winner, nothing to send.
	Row(raider, 2).frame.need:Click()
	Award(ml, 2, ML)
	raid:Advance(1)
	ok(not Row(raider, 2).open, "awarded")
	raider.ns.LootAnswer.Shown().submit:Click()
	raid:Advance(3)
	eq(Session(ml).items[2].answers[RAIDER].answer, "pass", "not changed after the award")
end)

councilTest("OS: off-spec answers come after Need, with their own rolls; the item line counts them", function()
	local raid, ml, council, raider = Raid(3, { { name = "Thandor", class = "DRUID" } })
	Tick(ml, COUNCIL)
	Loot(raid, ml, { BOOTS })
	eq(Row(raider, 1).frame.os.text:GetText(), "OS", "a third button")
	Answer(ml, 1, "need")
	Answer(council, 1, "os", "offspec heals")
	Answer(raider, 1, "os")
	raid:Advance(3)
	local shown = Board(ml, 1)
	local order = {}
	for _, row in ipairs(shown.raiders) do
		order[#order + 1] = row.answer
	end
	same(order, { "Need", "OS", "OS", "No answer" })
	ok(tonumber(shown.raiders[2].roll) >= tonumber(shown.raiders[3].roll), "OS by roll")
	eq(Raider(shown, "Brenna").note, "offspec heals")
	ok(shown.items[1].detail:find("1 Need  ·  2 OS", 1, true), "the item's line: " .. shown.items[1].detail)
	-- A changed answer keeps its roll.
	local roll = Raider(shown, "Wren").roll
	Answer(raider, 1, "need")
	raid:Advance(3)
	eq(Raider(Board(ml, 1), "Wren").roll, roll, "Need: the same roll")
	Answer(raider, 1, "pass")
	raid:Advance(3)
	eq(Raider(Board(ml, 1), "Wren").roll, "", "none shown for a Pass")
	Answer(raider, 1, "os")
	raid:Advance(3)
	eq(Raider(Board(council, 1), "Wren").roll, roll, "OS again: the same roll, on the council's too")
	local row = Row(raider, 1)
	ok(row.os and not row.need and not row.pass, "her window shows OS")
	-- Kept over a /reload, and relayed by Sync.
	local brenna = Reload(raid, 2)
	eq(Session(brenna).items[1].answers[RAIDER].answer, "os")
	Session(brenna).items[1].answers = {}
	Board(brenna, 1).buttons.sync:Click()
	raid:Advance(3)
	eq(Session(brenna).items[1].answers[RAIDER].answer, "os", "Sync")
	eq(Session(brenna).items[1].answers[COUNCIL].note, "offspec heals")
end)

councilTest("the council's window is called Loot Council, and filters items by where they dropped", function()
	local raid, ml, council, raider = Raid()
	Tick(ml, COUNCIL)
	eq(Board(council).title, "Loot Council")
	ml:Zone({ name = "Molten Core", type = "raid", map = 409 })
	Loot(raid, ml, { BOOTS, CHOKER })
	ml:Zone({ name = "Onyxia's Lair", type = "raid", map = 249 })
	Loot(raid, ml, { BAND }, "Creature-0-4372-249-12-10184-000001")
	ml:Zone(nil)
	ml.zoneText = "Mount Hyjal"
	Loot(raid, ml, { BELT }, "Creature-0-4372-1-12-6109-000001")
	ml:AddBagItem(BOOTS, 7200)
	ml:AddBagItem(BOOTS, 7200)
	Board(ml).buttons.add:Click()
	raid:Advance(3)
	-- Every copy knows where each item dropped.
	local places = {}
	for index, item in ipairs(Session(raider).items) do
		places[index] = item.place or "-"
	end
	same(places, { "Molten Core", "Molten Core", "Onyxia's Lair", "Mount Hyjal", "-" })
	-- The filter: every place with its count, then those added from bags.
	local shown = Board(council)
	eq(shown.filter.text, "All instances (5)")
	council.menu = nil
	shown.filter.button:Click()
	local entries = {}
	for _, radio in ipairs(council.menu.radios) do
		entries[#entries + 1] = radio.text
	end
	same(entries, { "All instances (5)", "Molten Core (2)", "Onyxia's Lair (1)", "Mount Hyjal (1)", "Other (1)" })
	ok(council.menu.radios[1].isSelected(council.menu.radios[1].value), "all, to begin with")
	council.menu.radios[2].setSelected(council.menu.radios[2].value)
	shown = council.ns.LootBoard.Shown()
	eq(shown.filter.text, "Molten Core (2)")
	same({ shown.items[1].index, shown.items[2].index }, { 1, 2 })
	eq(#shown.items, 2)
	ok(shown.picked == 1 or shown.picked == 2, "an item shown is picked")
	ok(shown.head.detail:find("Molten Core", 1, true), "the picked item says where it dropped")
	council.menu.radios[5].setSelected(council.menu.radios[5].value)
	shown = council.ns.LootBoard.Shown()
	eq(#shown.items, 1)
	eq(shown.items[1].index, 5, "Other: the one added from bags")
	-- New items elsewhere don't show under the filter; the count does.
	council.menu.radios[3].setSelected(council.menu.radios[3].value)
	ml:Zone({ name = "Onyxia's Lair", type = "raid", map = 249 })
	Loot(raid, ml, { CHOKER }, "Creature-0-4372-249-12-10184-000002")
	raid:Advance(1)
	shown = council.ns.LootBoard.Shown()
	eq(shown.filter.text, "Onyxia's Lair (2)")
	eq(#shown.items, 2)
	-- Another session: every item again.
	ml.ns.LootSession.End()
	raid:Advance(1)
	ml:Zone({ name = "Barrows Deep", type = "party", map = 1 })
	Loot(raid, ml, { BOOTS }, "Creature-0-4372-1-12-1-000003")
	raid:Advance(1)
	shown = Board(council)
	eq(shown.filter.text, "All instances (1)")
	eq(#shown.items, 1)
	eq(Session(raider).items[1].place, "Barrows Deep")
end)

councilTest("/timmy lc opens and closes the Loot Council window; /timmy lc test, a sample session", function()
	local raid, ml, _, raider = Raid()
	Loot(raid, ml, { BOOTS })
	ml.env.SlashCmdList.TIMMYUISETTINGS("lc")
	ok(ml.ns.LootBoard.IsShown(), "open")
	eq(ml.ns.LootBoard.Shown().title, "Loot Council")
	ml.env.SlashCmdList.TIMMYUISETTINGS(" LC ")
	ok(not ml.ns.LootBoard.IsShown(), "closed again")
	ml.env.SlashCmdList.TIMMYUI("lc")
	ok(ml.ns.LootBoard.IsShown(), "/tui lc too")
	-- A raider off the council: their own items, as with /tui council.
	raider.printed = {}
	raider.env.SlashCmdList.TIMMYUISETTINGS("lc")
	ok(not raider.ns.LootBoard.IsShown())
	eq(raider.printed[1], PREFIX .. raider.ns.L.LC_NOT_COUNCIL)
	ok(raider.ns.LootAnswer.IsShown())
	-- On your own: a sample session.
	local w, ns = Solo()
	w.env.SlashCmdList.TIMMYUISETTINGS("lc test")
	ok(ns.LootBoard.IsShown() and ns.LootSession.Current().test)
end)

councilTest("nothing to turn on: a new install's raiders get the popups; only the master looter runs it", function()
	local raid, ml, council, raider = Raid(3, nil, nil, { fresh = true })
	for _, w in ipairs({ council, raider }) do
		eq(w.ns.db.setupDone, false, w.playerName .. ": not even the setup wizard done")
		eq(w.ns.db.lootCouncil, true, w.playerName .. ": popups on")
	end
	eq(ml.ns.db.lootCouncilRun, false, "running one: the master looter's one step")
	ml.ns.Set("lootCouncilRun", true)
	Loot(raid, ml, { BOOTS })
	for _, w in ipairs({ council, raider }) do
		ok(w.ns.LootAnswer.IsShown(), w.playerName .. "'s popup")
		eq(#w.ns.LootAnswer.Shown().rows, 1)
	end
	-- After a /reload too: the drop left open before it first, then the new one.
	local wren = Reload(raid, 3)
	Loot(raid, ml, { CHOKER }, "Creature-0-4372-409-12-11982-000007")
	ok(wren.ns.LootAnswer.IsShown(), "the next drop's popup")
	local shown = wren.ns.LootAnswer.Shown()
	eq(shown.rows[1].index, 1, "the drop never closed")
	ok(shown.forward.active)
	shown.forward:Click()
	eq(wren.ns.LootAnswer.Shown().rows[1].index, 2)
end)

councilTest("an install from before the loot council gets the popups too", function()
	local worlds = { World.new(Options(1)), World.new(Options(3)) }
	local raid = World.LinkClients(worlds, "raid")
	raid:SetLeader(ML)
	raid:SetMasterLoot(ML, 4)
	worlds[1]:Load(ROOT)
	-- 0.1.8's saved data: a profile without the loot council's settings.
	worlds[2]:Load(ROOT, { schema = 4, setupDone = true, profiles = { Default = { lootRolls = true } } })
	checked[#checked + 1] = raid
	raid:Advance(5)
	local ml, raider = worlds[1], worlds[2]
	eq(raider.ns.db.lootCouncil, true, "on, by default")
	eq(raider.ns.db.lootRolls, true, "its own settings as they were")
	Loot(raid, ml, { BOOTS })
	ok(raider.ns.LootAnswer.IsShown(), "the popup")
end)

councilTest("an update installed while the game ran: chat says to restart, nothing breaks", function()
	local missing = {}
	for _, file in ipairs({ "Comm", "Session", "Loot", "Answer", "Board" }) do
		missing["LootCouncil\\" .. file .. ".lua"] = true
	end
	local w = World.new({ missingFiles = missing, reload = true })
	w:Load(ROOT)
	checked[#checked + 1] = w
	local line = PREFIX .. w.ns.L.RESTART_NEEDED
	ok(table.concat(w.printed, "\n"):find(line, 1, true), "at login")
	w.printed = {}
	w.env.SlashCmdList.TIMMYUI("council")
	w.env.SlashCmdList.TIMMYUISETTINGS("lc")
	w.env.SlashCmdList.TIMMYUI("loot")
	PageButton(w, "loot", w.ns.L.BUTTON_LC_OPEN):Click()
	same(w.printed, { line, line, line, line })
	-- A start with every file says nothing of the kind.
	local fine = Solo()
	ok(not table.concat(fine.printed, "\n"):find(line, 1, true))
end)

councilTest("Back and Next: a drop a page, your answers to the earlier ones, to change", function()
	local raid, ml, _, raider = Raid()
	local function Kill(boss)
		ml:Fire("ENCOUNTER_END", 600, boss, 9, 40, 1)
		raid:Advance(1)
	end
	Kill("Lucifron")
	Loot(raid, ml, { BOOTS, CHOKER }, "Creature-0-4372-409-12-12118-000011")
	local shown = raider.ns.LootAnswer.Shown()
	eq(shown.where, "1 / 1  ·  Lucifron")
	ok(not shown.back:IsEnabled() and not shown.forward:IsEnabled(), "one drop: no arrows")
	shown.rows[1].note:SetText("boots!")
	shown.rows[1].frame.need:Click()
	shown.rows[2].frame.pass:Click()
	shown.submit:Click()
	ok(not raider.ns.LootAnswer.IsShown(), "nothing new left: closed")
	Kill("Magmadar")
	Loot(raid, ml, { BAND }, "Creature-0-4372-409-12-11982-000012")
	shown = raider.ns.LootAnswer.Shown()
	eq(shown.where, "2 / 2  ·  Magmadar", "the new drop")
	eq(#shown.rows, 1)
	ok(shown.back:IsEnabled() and not shown.forward:IsEnabled())
	shown.back:Click()
	shown = raider.ns.LootAnswer.Shown()
	eq(shown.where, "1 / 2  ·  Lucifron", "Back")
	ok(shown.rows[1].need and shown.rows[2].pass, "your answers")
	eq(shown.rows[1].note:GetText(), "boots!")
	ok(not shown.back:IsEnabled() and shown.forward:IsEnabled())
	ok(not shown.forward.active, "nothing unseen ahead: the new drop was shown")
	-- Change one there, answer the new drop, Submit both at once.
	local sent = Count(raider, "R")
	shown.rows[2].frame.os:Click()
	shown.forward:Click()
	shown = raider.ns.LootAnswer.Shown()
	eq(shown.where, "2 / 2  ·  Magmadar", "Next")
	shown.rows[1].frame.need:Click()
	shown.submit:Click()
	raid:Advance(3)
	eq(Count(raider, "R"), sent + 2, "the change and the new answer, nothing else")
	eq(Session(ml).items[2].answers[RAIDER].answer, "os")
	eq(Session(ml).items[3].answers[RAIDER].answer, "need")
	eq(Session(ml).items[1].answers[RAIDER].note, "boots!", "untouched")
	-- An item awarded meanwhile shows its winner on its page.
	Award(ml, 1, RAIDER)
	raid:Advance(1)
	raider.env.SlashCmdList.TIMMYUI("loot")
	raider.ns.LootAnswer.Shown().back:Click()
	eq(raider.ns.LootAnswer.Shown().rows[1].winner, raider.ns.L.LC_AWARDED:format(raider.ns.L.LC_YOU))
end)

councilTest("several new drops: the first one shows, Next lights up, Submit goes on to the next", function()
	local raid, ml, _, raider = Raid()
	raider:EnterCombat()
	Loot(raid, ml, { BOOTS }, "Creature-0-4372-409-12-12118-000021")
	Loot(raid, ml, { CHOKER, BAND }, "Creature-0-4372-409-12-11982-000022")
	ok(not raider.ns.LootAnswer.IsShown(), "not in the fight")
	raider:LeaveCombat()
	local shown = raider.ns.LootAnswer.Shown()
	eq(shown.where:match("^1 / 2"), "1 / 2", "the first new drop")
	ok(shown.forward.active, "Next lit: another new drop")
	shown.rows[1].frame.need:Click()
	shown.submit:Click()
	shown = raider.ns.LootAnswer.Shown()
	ok(shown.shown, "Submit went on")
	eq(shown.where:match("^2 / 2"), "2 / 2")
	eq(#shown.rows, 2)
	ok(not shown.forward.active)
	shown.rows[1].frame.pass:Click()
	shown.rows[2].frame.os:Click()
	shown.submit:Click()
	ok(not raider.ns.LootAnswer.IsShown(), "then closed")
	raid:Advance(3)
	same({
		Session(ml).items[1].answers[RAIDER].answer,
		Session(ml).items[2].answers[RAIDER].answer,
		Session(ml).items[3].answers[RAIDER].answer,
	}, { "need", "pass", "os" })
	-- Two new drops again, the window closed on the first: the second pops up with the next one.
	raider:EnterCombat()
	Loot(raid, ml, { BELT }, "Creature-0-4372-409-12-12118-000023")
	Loot(raid, ml, { BOOTS }, "Creature-0-4372-409-12-12118-000024")
	raider:LeaveCombat()
	eq(raider.ns.LootAnswer.Shown().rows[1].index, 4)
	raider.ns.LootAnswer.Shown().frame:Hide()
	Loot(raid, ml, { CHOKER }, "Creature-0-4372-409-12-12118-000025")
	shown = raider.ns.LootAnswer.Shown()
	eq(shown.rows[1].index, 5, "the drop not shown yet")
	ok(shown.forward.active)
end)

councilTest("a master looter's TimmyUI that doesn't mark drops: items grouped by boss and place", function()
	local raid, ml, _, raider = Raid()
	Loot(raid, ml, { BOOTS })
	local id = Session(ml).id
	local link = ml:ItemLinkOf(CHOKER)
	-- As 0.1.11 sends them: no drop at the end.
	Forge(raid, ml, 1, "I", ML, id, 2, 4, "Lucifron", link, "Molten Core")
	Forge(raid, ml, 1, "I", ML, id, 3, 4, "Lucifron", link, "Molten Core")
	Forge(raid, ml, 1, "I", ML, id, 4, 4, "Magmadar", link, "Molten Core")
	raid:Advance(1)
	raider.ns.LootAnswer.ShowItem(2)
	local shown = raider.ns.LootAnswer.Shown()
	same({ shown.rows[1].index, shown.rows[2].index }, { 2, 3 }, "Lucifron's two")
	eq(shown.where, "2 / 3  ·  Lucifron")
	shown.forward:Click()
	eq(raider.ns.LootAnswer.Shown().where, "3 / 3  ·  Magmadar")
end)

local MOLTEN_CORE = { name = "Molten Core", type = "raid", map = 409 }

councilTest("the raid leader entering a raid is asked once a play session to run the loot council", function()
	local raid, ml = Raid(2)
	ml.ns.Set("lootCouncilRun", false)
	local Reminder = ml.ns.LootReminder
	ok(not Reminder.IsShown(), "not outside the raid")
	ml:Zone(MOLTEN_CORE)
	raid:Advance(3)
	local shown = Reminder.Shown()
	ok(shown.shown, "asked")
	eq(shown.subtitle, "Molten Core")
	eq(shown.on, false, "the switch as the setting is")
	shown.toggle:Click()
	eq(ml.ns.db.lootCouncilRun, true, "switched on")
	eq(Option(ml, "loot", "lootCouncilRun"):GetValue(), true, "the settings page's too")
	ml.ns.Window.Close()
	shown.row.scripts.OnMouseUp(shown.row)
	eq(ml.ns.db.lootCouncilRun, false, "a click on its name flips it")
	shown.row.scripts.OnMouseUp(shown.row)
	eq(Reminder.Shown().on, true)
	shown.done:Click()
	ok(not Reminder.IsShown(), "Done closes it")
	-- Out and back in, another raid, a /reload: not again this play session.
	ml:Zone(nil)
	ml:Zone(MOLTEN_CORE)
	ml:Zone({ name = "Onyxia's Lair", type = "raid", map = 249 })
	raid:Advance(3)
	ok(not Reminder.IsShown(), "once a play session")
	local again, saved = Reload(raid, 1, true)
	again.instance = MOLTEN_CORE
	again:Load(ROOT, saved)
	raid:Advance(4)
	ok(not again.ns.LootReminder.IsShown(), "nor after a /reload")
	-- Logging in again: another play session.
	local relog = World.new(Copy(CLIENTS[1]))
	raid:Join(relog, 1)
	relog.instance = MOLTEN_CORE
	relog:Load(ROOT, Copy(again.env.TimmyUIDB))
	raid:Advance(4)
	ok(relog.ns.LootReminder.IsShown(), "asked again after logging in")
	eq(relog.ns.LootReminder.Shown().on, true, "the switch on, as it was left")
end)

councilTest("a raider isn't asked; made the raid's leader inside the raid, they are", function()
	local raid, _, _, raider = Raid()
	raider:Zone(MOLTEN_CORE)
	raid:Advance(3)
	ok(not raider.ns.LootReminder.IsShown(), "not the leader")
	raid:SetLeader(RAIDER)
	raid:Advance(1)
	ok(raider.ns.LootReminder.IsShown(), "the new leader")
end)

councilTest("the master looter, when not the raid leader, is asked too", function()
	local raid, _, council = Raid()
	council:Zone(MOLTEN_CORE)
	raid:Advance(3)
	ok(not council.ns.LootReminder.IsShown())
	raid:SetMasterLoot(COUNCIL)
	raid:Advance(1)
	ok(council.ns.LootReminder.IsShown(), "master loot to Brenna")
end)

councilTest("no reminder in a dungeon, out in the world, or without a raid", function()
	local raid, ml = Raid(2)
	ml:Zone({ name = "The Deadmines", type = "party", map = 36 })
	raid:Advance(3)
	ok(not ml.ns.LootReminder.IsShown(), "a dungeon")
	ml:Zone(nil)
	raid:Advance(3)
	ok(not ml.ns.LootReminder.IsShown(), "out in the world")
	local w = Solo()
	w:Zone(MOLTEN_CORE)
	w:Advance(3)
	ok(not w.ns.LootReminder.IsShown(), "alone in a raid instance")
end)
