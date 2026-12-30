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
local PREFIX = "|cff4fb3ffGrey Tools|r: "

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

-- `w` answers item `index` "bis", "upgrade", "os" or "pass", with `note`, in its window, and submits.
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

-- `w`'s click (`mouse`, right unless given) on raider `guid` for item `index`: Award (or `clear`: Clear award).
local function Award(w, index, guid, clear, mouse)
	for _, raider in ipairs(Board(w, index).raiders) do
		if raider.guid == guid then
			w.menu = nil
			raider.frame:Press(mouse or "RightButton")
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

-- `days` days go by on every client of `raid`, with nothing happening.
local function Days(raid, days)
	for _, w in ipairs(raid.worlds) do
		w.epoch = w.epoch + days * 86400
	end
	raid:Advance(1)
end

-- What `w` has said in chat since the last look: { "RAID_WARNING: ..." ... }.
local function Said(w)
	local said = w.sent
	w.sent = {}
	return said
end

-- Who has item `index`, on each of `raid`'s clients: their GUID when all agree.
local function Winner(raid, index)
	local winner = Session(raid.worlds[1]).items[index].award
	for _, w in ipairs(raid.worlds) do
		eq(Session(w).items[index].award, winner, w.playerName .. " sees the same winner of item " .. index)
	end
	return winner
end

-- The log's items on `w`, the latest session first: "item ID winner answer" each.
local function Logged(w, query)
	local out = {}
	for _, session in ipairs(w.ns.LootLog.Sessions(query)) do
		for _, entry in ipairs(session.items) do
			out[#out + 1] = w.ns.LootSession.ItemID(entry.link) .. " " .. entry.name .. " " .. (entry.answer or "?")
		end
	end
	return out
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
	Answer(raider, 1, "upgrade", "Big upgrade, 2nd set piece")
	ok(Row(raider, 1).upgrade, "Need picked at once")
	Answer(raider, 3, "upgrade")
	raid:Advance(3)
	eq(Raider(council.ns.LootBoard.Shown(), "Wren").answer, "Upgrade", "the open window keeps up")
	Answer(raider, 1, "pass")
	raid:Advance(1)
	eq(Raider(council.ns.LootBoard.Shown(), "Wren").answer, "Pass", "a Pass too (it has no roll)")
	Answer(raider, 1, "upgrade", "Big upgrade, 2nd set piece")
	raid:Advance(3)
	local row = Row(raider, 1)
	ok(row.upgrade and not row.pass, "Need picked")
	eq(row.gear[1].text, "59 " .. raider.ns.LootAnswer.Difference(66, 59), "what Wren wears there")
	-- The council's board.
	local shown = Board(council, 1)
	eq(shown.head.name, Session(council).items[1].link)
	local wren = Raider(shown, "Wren")
	eq(wren.guid, RAIDER)
	eq(wren.name, Colored(council, "Wren", "MAGE"))
	eq(wren.answer, "Upgrade")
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
	-- Wren keeps only her own answers; /grey council shows her own items.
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
	Answer(raider, 1, "upgrade")
	Answer(council, 1, "upgrade", "me too")
	Answer(ml, 1, "upgrade")
	raid:Advance(3)
	local shown = Board(council, 1)
	local first = Raider(shown, "Wren").roll
	-- Needs, high rolls first.
	local rolls = {}
	for index = 1, 3 do
		eq(shown.raiders[index].answer, "Upgrade")
		rolls[index] = tonumber(shown.raiders[index].roll)
	end
	ok(rolls[1] >= rolls[2] and rolls[2] >= rolls[3], "by roll")
	Answer(raider, 1, "pass")
	raid:Advance(3)
	shown = Board(council, 1)
	eq(Raider(shown, "Wren").answer, "Pass")
	eq(Raider(shown, "Wren").roll, "", "no roll for a Pass")
	eq(shown.raiders[3].answer, "Pass", "a Pass after the Needs")
	Answer(raider, 1, "upgrade")
	raid:Advance(3)
	eq(Raider(Board(council, 1), "Wren").roll, first, "the same roll as before")
	eq(Raider(Board(ml, 1), "Wren").roll, first)
end)

councilTest("awards: the master looter's right-click; the raid sees the winner, who is told", function()
	local raid, ml, council, raider = Raid()
	Tick(ml, COUNCIL)
	Loot(raid, ml, { BOOTS, CHOKER })
	Answer(raider, 1, "upgrade")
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
	-- A raider off the council awards nothing, their council window open or not.
	raider.menu = nil
	Raider(Board(raider, 1), "Wren").frame:Click("RightButton")
	eq(raider.menu, nil)
	raider.ns.LootBoard.Hide()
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

councilTest("a council member awards with a click on a raider: everyone sees the winner, who is told", function()
	local raid, ml, council, raider = Raid()
	Tick(ml, COUNCIL)
	Loot(raid, ml, { BOOTS, CHOKER })
	Answer(raider, 1, "upgrade", "2nd piece")
	raid:Advance(3)
	raider.printed, council.printed, ml.printed = {}, {}, {}
	local L = council.ns.L
	-- The raider's tooltip says what a click does, under their note.
	local function Tip(name)
		council.tooltip = {}
		local frame = Raider(Board(council, 1), name).frame
		frame.scripts.OnEnter(frame)
		local out = {}
		for _, call in ipairs(council.tooltip) do
			out[#out + 1] = (call[1] == "AddLine" or call[1] == "SetText") and call[2] or nil
		end
		return out
	end
	local wren, brenna = Colored(council, "Wren", "MAGE"), Colored(council, "Brenna", "PRIEST")
	same(Tip("Wren"), { wren, "2nd piece", L.LC_CLICK_AWARD })
	same(Tip("Brenna"), { brenna, L.LC_CLICK_AWARD }, "without a note too")
	Award(council, 1, RAIDER, nil, "LeftButton")
	eq(Session(council).items[1].award, nil, "the master looter's TimmyUI gives it")
	raid:Advance(1)
	eq(Winner(raid, 1), RAIDER)
	eq(
		council.ns.LootBoard.Shown().head.award,
		L.LC_AWARDED:format(Colored(council, "Wren", "MAGE")),
		"in the open window"
	)
	same(raider.printed, { PREFIX .. L.LC_WON:format(Session(raider).items[1].link) }, "the winner is told once")
	eq(Row(raider, 1).winner, L.LC_AWARDED:format(L.LC_YOU))
	same(Tip("Wren"), { wren, "2nd piece", L.LC_CLICK_CLEAR })
	-- Another raider instead, then nobody.
	Award(council, 1, COUNCIL)
	raid:Advance(1)
	eq(Winner(raid, 1), COUNCIL)
	Award(council, 1, COUNCIL, true)
	raid:Advance(1)
	eq(Winner(raid, 1), nil)
	ok(Row(raider, 1).open, "open to answers again")
	-- The master looter awards as before, and two picks at once end up the same for all: the later one's.
	Award(ml, 1, RAIDER)
	Award(council, 1, ML)
	raid:Advance(1)
	eq(Winner(raid, 1), ML)
	-- A pick that is so already is answered too, however late.
	ml.addonLockdown = true
	ok(council.ns.LootSession.Award(1, ML), "hers to make")
	raid:Advance(1)
	eq(council.ns.LootBoard.Shown().head.award, L.LC_ASKING:format("Corin"))
	ml.addonLockdown = nil
	raid:Advance(3)
	eq(council.ns.LootBoard.Shown().head.award, L.LC_AWARDED:format(Colored(council, "Corin", "WARRIOR")))
	-- Off the council again: the window no longer awards.
	Tick(ml, COUNCIL)
	raid:Advance(3)
	council.menu = nil
	Raider(Board(council, 2), "Wren").frame:Click("LeftButton")
	eq(council.menu, nil)
	eq(#Tip("Corin"), 0, "nor says it does")
	raid:Advance(10)
	same(council.printed, { PREFIX .. L.LC_WON:format(Session(council).items[1].link) }, "only of the one she got")
end)

councilTest("the raid warning: once for each award, from who decided it, or from the master looter for them", function()
	local raid, ml, council, raider = Raid()
	Tick(ml, COUNCIL)
	Loot(raid, ml, { BOOTS, CHOKER, BAND })
	Answer(raider, 1, "upgrade")
	raid:Advance(3)
	local function Link(index)
		return Session(ml).items[index].link
	end
	-- Corin leads the raid: his own award, and one by Brenna, who may not send raid warnings.
	Award(ml, 1, RAIDER)
	raid:Advance(1)
	same(Said(ml), { "RAID_WARNING: Wren won " .. Link(1) })
	Award(council, 2, RAIDER)
	raid:Advance(1)
	same(Said(ml), { "RAID_WARNING: Wren won " .. Link(2) }, "for Brenna")
	same(Said(council), {})
	-- Brenna an assistant: hers.
	raid:SetAssistants({ COUNCIL })
	Award(council, 3, COUNCIL)
	raid:Advance(1)
	same(Said(council), { "RAID_WARNING: Brenna won " .. Link(3) })
	same(Said(ml), {})
	-- Someone else instead: the raid hears it was changed. Cleared: nothing to say; given again: said again.
	Award(council, 3, RAIDER)
	raid:Advance(1)
	same(Said(council), { "RAID_WARNING: Correction: Wren won " .. Link(3) })
	Award(council, 3, RAIDER, true)
	raid:Advance(1)
	same(Said(council), {})
	Award(council, 3, RAIDER)
	raid:Advance(1)
	same(Said(council), { "RAID_WARNING: Wren won " .. Link(3) })
	-- Neither may send raid warnings: raid chat.
	raid:SetAssistants({})
	raid:SetLeader(RAIDER)
	Award(council, 1, COUNCIL)
	raid:Advance(1)
	same(Said(council), { "RAID: Correction: Brenna won " .. Link(1) })
	Award(ml, 1, ML)
	raid:Advance(1)
	same(Said(ml), { "RAID: Correction: Corin won " .. Link(1) })
	same(Said(raider), {}, "never a raider's TimmyUI")
	-- Switched off by who decides: nothing said.
	council.ns.Set("lootCouncilAnnounce", false)
	Award(council, 1, RAIDER)
	raid:Advance(1)
	eq(Winner(raid, 1), RAIDER)
	same(Said(council), {})
	same(Said(ml), {})
end)

councilTest("the raid warning in a boss fight: after it, and only for awards that still stand", function()
	local raid, ml, _, raider = Raid()
	Loot(raid, ml, { BOOTS, CHOKER })
	for _, locked in ipairs({ "chatLockdown", "encounter" }) do
		ml[locked] = true
		Award(ml, 1, RAIDER)
		Award(ml, 2, COUNCIL)
		Award(ml, 2, COUNCIL, true)
		raid:Advance(60, 1)
		same(Said(ml), {}, locked .. ": quiet")
		eq(Winner(raid, 1), RAIDER, "awarded all the same")
		ml[locked] = nil
		raid:Advance(3)
		same(Said(ml), { "RAID_WARNING: Wren won " .. Session(ml).items[1].link })
		Award(ml, 1, RAIDER, true)
		raid:Advance(1)
	end
	-- The group left meanwhile: nobody to tell.
	ml.encounter = true
	Award(ml, 1, RAIDER)
	ml:SetGroup("none", {})
	ml.encounter = nil
	ml:Advance(3)
	same(Said(ml), {})
	eq(#raider.errors, 0)
end)

councilTest("a party's awards go to party chat; an item without its link is named", function()
	local raid, ml, council, raider = Raid(3, nil, "party")
	Loot(raid, ml, { BOOTS })
	Award(ml, 1, RAIDER)
	raid:Advance(1)
	same(Said(ml), { "PARTY: Wren won " .. Session(ml).items[1].link })
	-- The session has only an item string (its link was too long to send): the link again, when the game knows
	-- the item, else its number.
	local link = Session(ml).items[1].link
	Session(ml).items[1].link = "item:16800"
	Award(ml, 1, COUNCIL)
	raid:Advance(1)
	same(Said(ml), { "PARTY: Correction: Brenna won " .. link })
	ml.itemCache[16800] = nil
	Award(ml, 1, RAIDER)
	same(Said(ml), { "PARTY: Correction: Wren won [Item 16800]" })
	raid:Advance(1)
	same(Said(council), {})
	same(Said(raider), {})
end)

councilTest("a council member's pick: only theirs, only open items, only this raid's people", function()
	local raid, ml, council, raider = Raid()
	Tick(ml, COUNCIL)
	Loot(raid, ml, { BOOTS, CHOKER, BAND })
	raid:Advance(3)
	local id = Session(ml).id
	-- From a raider off the council, through their TimmyUI or a forged message: nothing.
	raider.ns.LootComm.Send("D", id, 1, RAIDER)
	Forge(raid, raider, 1, "D", COUNCIL, id, 1, RAIDER)
	ok(not raider.ns.LootSession.Award(1, RAIDER), "their own TimmyUI says no")
	raid:Advance(1)
	eq(Winner(raid, 1), nil)
	-- From the council: another session's, no such item, a stranger.
	council.ns.LootComm.Send("D", "999", 1, RAIDER)
	council.ns.LootComm.Send("D", id, 9, RAIDER)
	council.ns.LootComm.Send("D", id, 1, "Player-4372-0DEAD000")
	raid:Advance(1)
	eq(Winner(raid, 1), nil)
	-- An item taken out, or already handed over.
	ml.ns.LootSession.Remove(2)
	Award(ml, 3, RAIDER)
	raid:Advance(1)
	Board(ml, 3)
	Board(council, 3)
	ml.ns.LootSession.Traded(3)
	raid:Advance(1)
	for _, w in ipairs({ ml, council }) do
		ok(w.ns.LootBoard.Shown().head.award:find("(traded)", 1, true), w.playerName .. "'s open window says so")
	end
	council.ns.LootComm.Send("D", id, 2, RAIDER)
	council.ns.LootComm.Send("D", id, 3, COUNCIL)
	raid:Advance(1)
	eq(Winner(raid, 2), nil)
	eq(Winner(raid, 3), RAIDER)
	-- The council sees that it's handed over, and can't change it.
	ok(Session(council).items[3].traded)
	ok(Board(council, 3).items[2].detail:find("(traded)", 1, true))
	council.menu = nil
	Raider(Board(council, 3), "Brenna").frame:Click("LeftButton")
	eq(council.menu, nil)
	ok(not council.ns.LootSession.Award(3, COUNCIL))
	-- Who gave it isn't anyone's to claim: an award still comes from the master looter alone.
	council.ns.LootComm.Send("A", id, 1, COUNCIL, COUNCIL)
	council.ns.LootComm.Send("T", id, 1)
	council.ns.LootComm.Send("B", id, "1=" .. COUNCIL .. "+")
	raid:Advance(1)
	eq(Session(raider).items[1].award, nil)
	ok(not Session(raider).items[1].traded)
end)

councilTest("no word from the master looter's TimmyUI (an older one): the council member is told", function()
	local raid, ml, council = Raid()
	Tick(ml, COUNCIL)
	Loot(raid, ml, { BOOTS })
	raid:Advance(3)
	ml.ns.LootComm.On("D", nil) -- 0.1.16 and older
	council.printed = {}
	Award(council, 1, COUNCIL)
	raid:Advance(1)
	local L = council.ns.L
	eq(council.ns.LootBoard.Shown().head.award, L.LC_ASKING:format("Corin"))
	same(council.printed, {})
	raid:Advance(8)
	same(council.printed, { PREFIX .. L.LC_NO_REPLY:format("Corin") })
	eq(council.ns.LootBoard.Shown().head.award, "")
	eq(Winner(raid, 1), nil)
	raid:Advance(30)
	eq(#council.printed, 1, "once")
	-- A pick held back by a boss fight: told only once it's out and nothing came.
	council.addonLockdown = true
	Award(council, 1, COUNCIL)
	raid:Advance(60, 0.5)
	eq(#council.printed, 1)
	council.addonLockdown = nil
	raid:Advance(20)
	eq(#council.printed, 2)
	-- The session ends meanwhile: no complaint.
	Award(council, 1, COUNCIL)
	ml.ns.LootSession.End()
	raid:Advance(20)
	eq(#council.printed, 2)
end)

councilTest("a council member's pick in a boss fight waits for its end, without complaint", function()
	local raid, ml, council, raider = Raid()
	Tick(ml, COUNCIL)
	Loot(raid, ml, { BOOTS })
	raid:Advance(3)
	council.printed = {}
	for _, w in ipairs(raid.worlds) do
		w.addonLockdown = true
	end
	Award(council, 1, RAIDER)
	raid:Advance(120, 1)
	same(council.printed, {}, "it's only waiting")
	eq(Winner(raid, 1), nil)
	for _, w in ipairs(raid.worlds) do
		w.addonLockdown = nil
	end
	raid:Advance(5)
	eq(Winner(raid, 1), RAIDER)
	same(council.printed, {})
	eq(raider.printed[#raider.printed], PREFIX .. raider.ns.L.LC_WON:format(Session(raider).items[1].link))
end)

------------------------------------------------------------------------------
-- The log

councilTest("the log: who won what, kept when the session ends and over a /reload", function()
	local raid, ml, council, raider = Raid()
	Tick(ml, COUNCIL)
	for _, w in ipairs(raid.worlds) do
		w:Zone({ name = "Hyjal Summit", type = "raid", map = 2981 })
	end
	ml:Fire("ENCOUNTER_END", 663, "Lucifron", 9, 40, 1)
	raid:Advance(2)
	Loot(raid, ml, { BOOTS, CHOKER, BAND })
	Answer(raider, 1, "os", "later is fine")
	raid:Advance(3)
	same(Logged(council), {}, "nothing won yet")
	Award(council, 1, RAIDER)
	Award(ml, 3, COUNCIL)
	raid:Advance(1)
	same(Logged(council), { BOOTS .. " Wren os", BAND .. " Brenna ?" }, "in the order they dropped")
	same(Logged(ml), { BOOTS .. " Wren os", BAND .. " Brenna ?" })
	same(Logged(raider), { BOOTS .. " Wren ?", BAND .. " Brenna ?" }, "a raider doesn't see answers")
	local sessions = council.ns.LootLog.Sessions()
	local entry, answer = sessions[1].items[1], Session(council).items[1].answers[RAIDER]
	same(sessions[1].places, { "Hyjal Summit" })
	eq(sessions[1].started, Session(ml).started)
	same(
		{ entry.winner, entry.class, entry.from, entry.place, entry.quality, entry.roll, entry.by },
		{ RAIDER, "MAGE", "Lucifron", "Hyjal Summit", 4, answer.roll, "Brenna" }
	)
	eq(entry.link, Session(council).items[1].link)
	eq(sessions[1].items[2].by, "Corin")
	near(entry.at, council.env.time(), 5)
	-- A changed award changes its line; a cleared one, or an item taken out, has none.
	Award(council, 1, COUNCIL)
	Award(ml, 3, COUNCIL, true)
	raid:Advance(1)
	same(Logged(council), { BOOTS .. " Brenna ?" })
	ml.ns.LootSession.Remove(1)
	raid:Advance(1)
	for _, w in ipairs(raid.worlds) do
		same(Logged(w), {}, "taken out")
		eq(#w.env.TimmyUIDB.lootLog, 0, "no empty session left in " .. w.playerName .. "'s")
	end
	ml.ns.LootSession.Remove(1, false)
	Award(ml, 2, RAIDER)
	raid:Advance(1)
	same(Logged(raider), { BOOTS .. " Brenna ?", CHOKER .. " Wren ?" }, "put back")
	-- The session over: the log stays, also after a /reload. The next session has its own part, on top.
	ml.ns.LootSession.End()
	raid:Advance(1)
	for _, w in ipairs(raid.worlds) do
		eq(Session(w), nil)
		eq(#Logged(w), 2, w.playerName)
	end
	council = Reload(raid, 2)
	same(Logged(council), { BOOTS .. " Brenna ?", CHOKER .. " Wren ?" })
	Days(raid, 3)
	Loot(raid, ml, { BELT }, "Creature-0-4372-409-12-11982-000009")
	Award(ml, 1, RAIDER)
	raid:Advance(1)
	same(Logged(council), { BELT .. " Wren ?", BOOTS .. " Brenna ?", CHOKER .. " Wren ?" }, "the latest first")
	eq(#council.ns.LootLog.Sessions(), 2)
	eq(#council.env.TimmyUIDB.lootLog, 2, "saved")
end)

councilTest("awards missed during a /reload come with the next hello, for the log too", function()
	local raid, ml, council, raider = Raid()
	Tick(ml, COUNCIL)
	Loot(raid, ml, { BOOTS, CHOKER, BAND })
	Award(ml, 1, RAIDER)
	Award(ml, 3, COUNCIL)
	raid:Advance(1)
	Said(ml)
	-- Wren's client is gone while the council goes on: one more for her, one cleared, one handed over.
	local late, saved = Reload(raid, 3, true)
	Award(ml, 2, RAIDER)
	Award(ml, 3, COUNCIL, true)
	ml.ns.LootSession.Traded(1)
	raid:Advance(2)
	eq(#Said(ml), 1)
	council.printed = {}
	late:Load(ROOT, saved)
	raid:Advance(8)
	local session = Session(late)
	same({ session.items[1].award, session.items[2].award, session.items[3].award }, { RAIDER, RAIDER })
	ok(session.items[1].traded)
	same(Logged(late), { BOOTS .. " Wren ?", CHOKER .. " Wren ?" })
	local L = late.ns.L
	local won = {}
	for _, line in ipairs(late.printed) do
		won[#won + 1] = line:find(L.LC_WON:format(""):sub(1, 20), 1, true) and line or nil
	end
	same(won, { PREFIX .. L.LC_WON:format(session.items[2].link) }, "told of the one that's new to her")
	for _, w in ipairs(raid.worlds) do
		same(Said(w), {}, "nothing said in chat again")
	end
	same(council.printed, {})
	-- The winners of a long run, in as many messages as it takes.
	local many = {}
	for index = 1, 24 do
		many[index] = BELT
	end
	Loot(raid, ml, many, "Creature-0-4372-409-12-11982-000021")
	raid:Advance(40, 1)
	late, saved = Reload(raid, 3, true)
	for index = 4, 27 do
		ml.ns.LootSession.Award(index, index % 2 == 0 and COUNCIL or RAIDER)
	end
	raid:Advance(60, 1)
	local before = Count(ml, "B")
	late:Load(ROOT, saved)
	raid:Advance(20, 1)
	ok(Count(ml, "B") - before >= 2, "more than one message")
	for index = 4, 27 do
		eq(Session(late).items[index].award, index % 2 == 0 and COUNCIL or RAIDER, "item " .. index)
	end
	eq(#Logged(late), 26)
	eq(#raider.errors, 0)
end)

councilTest("joining late: the awards so far go into the log, with who decided, and nothing is said again", function()
	local raid, ml, council = Raid(2)
	Tick(ml, COUNCIL)
	Loot(raid, ml, { BOOTS, CHOKER })
	Award(council, 1, COUNCIL)
	raid:Advance(1)
	ml.ns.LootSession.Traded(1)
	ml = Reload(raid, 1)
	local late = Client(3)
	raid:Join(late)
	raid:Advance(8)
	same(Logged(late), { BOOTS .. " Brenna ?" })
	eq(late.ns.LootLog.Sessions()[1].items[1].by, "Brenna", "also after the master looter's /reload")
	ok(Session(late).items[1].traded)
	for _, w in ipairs(raid.worlds) do
		same(Said(w), {})
	end
	-- And that the item had a winner before.
	Award(ml, 2, COUNCIL)
	raid:Advance(1)
	ml = Reload(raid, 1)
	Award(ml, 2, RAIDER)
	raid:Advance(1)
	same(Said(ml), { "RAID_WARNING: Correction: Wren won " .. Session(ml).items[2].link })
	-- Brenna, an assistant now, comes back without her saved data: she doesn't announce her award again.
	raid:SetAssistants({ COUNCIL })
	local again = Client(2)
	raid:Join(again, 2)
	raid:Advance(20)
	eq(Session(again).items[1].award, COUNCIL)
	same(Said(again), {})
	-- She leaves; one who joins later sees no name for who awarded it, rather than a wrong one.
	table.remove(raid.worlds, 2)
	raid:Relink()
	local options = Options(3)
	options.name, options.guid = "Grakkar", "Player-4372-0C000009"
	local other = Solo(options)
	Defaults(other)
	raid:Join(other)
	raid:Advance(20)
	same(Logged(other), { BOOTS .. " Brenna ?", CHOKER .. " Wren ?" })
	eq(other.ns.LootLog.Sessions()[1].items[1].by, nil)
end)

councilTest("items dropped while a raider was gone come when they're back, winners and all", function()
	local raid, ml = Raid()
	Tick(ml, COUNCIL)
	Loot(raid, ml, { BOOTS, CHOKER })
	Award(ml, 1, COUNCIL)
	raid:Advance(1)
	local late, saved = Reload(raid, 3, true)
	Loot(raid, ml, { BAND, BELT }, "Creature-0-4372-409-12-11982-000041")
	Award(ml, 3, COUNCIL)
	ml.ns.LootSession.Remove(1)
	raid:Advance(1)
	late:Load(ROOT, saved)
	same(Logged(late), { BOOTS .. " Brenna ?" }, "as she left")
	late.ns.LootAnswer.ShowItem(1)
	eq(late.ns.LootAnswer.Shown().rows[1].index, 1)
	raid:Advance(6)
	ok(late.ns.LootAnswer.Shown().rows[1].index ~= 1, "gone from the open window")
	eq(#Session(late).items, 4)
	eq(Session(late).items[3].award, COUNCIL)
	ok(Session(late).items[1].removed, "taken out meanwhile")
	ok(late.ns.LootAnswer.IsShown(), "their popup")
	same(Logged(late), { BAND .. " Brenna ?" })
	-- Nothing missed: the items aren't sent again.
	local sent = Count(ml, "I")
	Reload(raid, 2)
	eq(Count(ml, "I"), sent)
	-- The next corpse shows on the one that was gone.
	Loot(raid, ml, { BOOTS }, "Creature-0-4372-409-12-11982-000042")
	ok(Row(late, 5) ~= nil)
	-- A hello that makes no sense: the whole session at most, and no error.
	for _, have in ipairs({ "-3", "2.5", "99", "nan", "x" }) do
		late.ns.LootComm.Send("H", Session(ml).id, have)
		raid:Advance(20, 0.5)
	end
end)

councilTest("an item taken out before someone joins leaves no hole in their list", function()
	local raid, ml = Raid(2)
	Loot(raid, ml, { BOOTS, CHOKER, BAND })
	ml.ns.LootSession.Remove(2)
	raid:Advance(1)
	local late = Client(3)
	raid:Join(late)
	raid:Advance(6)
	local shown = late.ns.LootAnswer.Shown()
	same({ shown.rows[1].index, shown.rows[2].index }, { 1, 3 })
	eq(Count(ml, "X"), 2, "said again on its own, for TimmyUI 0.1.16 and older")
	ml.ns.LootSession.Remove(2, false)
	raid:Advance(1)
	eq(#late.ns.LootAnswer.Shown().rows, 3, "put back")
	-- Only items taken out: no empty window pops up.
	raid, ml = Raid(2)
	Loot(raid, ml, { BOOTS })
	ml.ns.LootSession.Remove(1)
	late = Client(3)
	raid:Join(late)
	raid:Advance(6)
	ok(Session(late) ~= nil)
	ok(not late.ns.LootAnswer.IsShown())
end)

councilTest("two who join a few seconds apart both get the session", function()
	local raid, ml = Raid(1)
	Loot(raid, ml, { BOOTS, CHOKER })
	raid:Advance(20)
	local brenna, wren = Client(2), Client(3)
	raid:Join(brenna)
	raid:Advance(7)
	eq(#Session(brenna).items, 2)
	raid:Join(wren)
	raid:Advance(16)
	ok(Session(wren) ~= nil, "the second one too")
	eq(#Session(wren).items, 2)
	-- However many say hello: one answer for those of a moment, the next 15 seconds later at the earliest.
	raid:Advance(20, 0.5)
	Award(ml, 1, RAIDER)
	local from = #ml.addonSent
	for _ = 1, 6 do
		wren.ns.LootComm.Send("H", "")
		raid:Advance(2, 0.5)
	end
	raid:Advance(1)
	local kinds = {}
	for number = from + 1, #ml.addonSent do
		kinds[#kinds + 1] = ml.addonSent[number].text:match("^%d+\t(%a)\t")
	end
	eq(table.concat(kinds), "SCIAI", "the session, the council, each item with its winner")
	raid:Advance(20, 0.5)
	eq(Count(ml, "S"), 5, "its start, two joiners, the six hellos in two answers")
end)

councilTest("an item's message that never came: the raider's TimmyUI notices at the next item and asks", function()
	local raid, ml, _, raider = Raid()
	Loot(raid, ml, { BOOTS })
	raider.addonPrefixes.TimmyUILC = nil -- a moment without messages
	Loot(raid, ml, { CHOKER }, "Creature-0-4372-409-12-11982-000051")
	raider.addonPrefixes.TimmyUILC = true
	eq(#Session(raider).items, 1)
	Loot(raid, ml, { BAND }, "Creature-0-4372-409-12-11982-000052")
	raid:Advance(10)
	eq(#Session(raider).items, 3)
	eq(raider.ns.LootSession.ItemID(Session(raider).items[2].link), CHOKER)
	-- Nothing missing: no such question.
	local hellos = Count(raider, "H")
	Loot(raid, ml, { BELT }, "Creature-0-4372-409-12-11982-000053")
	raid:Advance(20)
	eq(Count(raider, "H"), hellos)
	-- Another one later: asked for too.
	raider.addonPrefixes.TimmyUILC = nil
	Loot(raid, ml, { BOOTS }, "Creature-0-4372-409-12-11982-000054")
	raider.addonPrefixes.TimmyUILC = true
	Loot(raid, ml, { BOOTS }, "Creature-0-4372-409-12-11982-000055")
	raid:Advance(20)
	eq(#Session(raider).items, 6)
	eq(Count(raider, "H"), hellos + 1)
end)

councilTest("a winner who has left the raid keeps their name for those who hear of it later", function()
	local raid, ml, council, raider = Raid()
	Tick(ml, COUNCIL)
	Loot(raid, ml, { BOOTS, CHOKER })
	Answer(raider, 1, "upgrade")
	raid:Advance(3)
	local late, saved = Reload(raid, 2, true)
	Award(ml, 1, RAIDER)
	raid:Advance(1)
	table.remove(raid.worlds, 3) -- Wren leaves
	raid:Relink()
	late:Load(ROOT, saved)
	raid:Advance(8)
	same(Logged(late), { BOOTS .. " Wren upgrade" })
	eq(Session(late).items[1].awardClass, "MAGE")
	-- One without TimmyUI wins and leaves while Wren's is gone: she had the item, and gets the name.
	local second, secondML = Raid(3, { { name = "Thandor", class = "DRUID" } })
	Loot(second, secondML, { BOOTS })
	local wren, hers = Reload(second, 3, true)
	Award(secondML, 1, second.others[1].guid)
	second:Advance(1)
	second.others = {}
	second:Relink()
	wren:Load(ROOT, hers)
	second:Advance(8)
	same(Logged(wren), { BOOTS .. " Thandor ?" })
	-- One who joins only now never saw her.
	local options = Options(3)
	options.name, options.surname, options.guid, options.class = "Grakkar", "Stone", "Player-4372-0C000009", "SHAMAN"
	local other = Solo(options)
	Defaults(other)
	raid:Join(other)
	raid:Advance(20)
	same(Logged(other), { BOOTS .. " Wren ?" })
	eq(Session(other).items[1].awardClass, "MAGE")
	eq(#council.errors, 0)
end)

councilTest("a council member with the popups off still hears what they missed", function()
	local raid, ml, council = Raid()
	Tick(ml, COUNCIL)
	council.ns.Set("lootCouncil", false)
	Loot(raid, ml, { BOOTS, CHOKER })
	raid:Advance(1)
	local late, saved = Reload(raid, 2, true)
	Award(ml, 1, RAIDER)
	raid:Advance(1)
	late:Load(ROOT, saved)
	raid:Advance(8)
	same(Logged(late), { BOOTS .. " Wren ?" })
	ok(not late.ns.LootAnswer.IsShown())
end)

councilTest("an award isn't held up by a long Sync, or by someone joining", function()
	local others = {}
	for number = 1, 20 do
		others[number] = { name = "Raider" .. string.char(64 + number), class = "ROGUE" }
	end
	local raid, ml, council, raider = Raid(3, others)
	Tick(ml, COUNCIL)
	local ids = {}
	for index = 1, 12 do
		ids[index] = index % 2 == 0 and BOOTS or BELT
	end
	Loot(raid, ml, ids)
	raid:Advance(20, 0.5)
	local id = Session(ml).id
	for _, other in ipairs(raid.others) do
		for index = 1, 4 do
			Forge(raid, { playerName = other.name }, 1, "R", other.guid, id, index, "N", "", "", "please")
		end
	end
	raid:Advance(30, 0.5)
	-- 80 answers to send again, about one a second: Brenna's pick is through in a moment all the same.
	ok(council.ns.LootSession.Sync())
	raid:Advance(10, 0.5)
	council.printed = {}
	Award(council, 1, RAIDER)
	raid:Advance(3)
	eq(Winner(raid, 1), RAIDER)
	same(council.printed, {}, "answered in time")
	local function Relayed(index)
		local count = 0
		for _, message in ipairs(ml.addonSent) do
			count = count + (message.text:match("^%d+\tW\t[^\t]+\t[^\t]+\t(%d+)\t") == tostring(index) and 1 or 0)
		end
		return count
	end
	local first = Relayed(1)
	ok(Count(ml, "W") < 40, "the Sync still under way")
	raid:Advance(90, 0.5)
	same({ Relayed(2), Relayed(3), Relayed(4) }, { 20, 20, 20 }, "the rest of it")
	eq(Relayed(1), first, "no more on the item awarded meanwhile")
	-- Someone joins: the session comes in over some seconds. Awards and a new corpse meanwhile are right on time
	-- for everyone, and right for the one who joined.
	local options = Options(3)
	options.name, options.surname, options.guid, options.class = "Grakkar", "Stone", "Player-4372-0C000009", "SHAMAN"
	local late = Solo(options)
	Defaults(late)
	raid:Join(late)
	raid:Advance(6, 0.5)
	ok(#Session(late).items < 12, "still coming in")
	Award(council, 2, COUNCIL)
	Award(ml, 11, RAIDER)
	Loot(raid, ml, { BAND }, "Creature-0-4372-409-12-11982-000061")
	raid:Advance(2)
	eq(Session(raider).items[2].award, COUNCIL)
	eq(Session(raider).items[11].award, RAIDER)
	ok(Session(raider).items[13] ~= nil)
	raid:Advance(60, 0.5)
	eq(#Session(late).items, 13)
	for index = 1, 13 do
		eq(Session(late).items[index].award, Session(ml).items[index].award, "item " .. index)
	end
	eq(#Logged(late), 3)
end)

councilTest("someone who joins as a corpse is looted: no empty window, then everything", function()
	local raid, ml = Raid(2)
	local ids = {}
	for index = 1, 15 do
		ids[index] = BOOTS
	end
	Loot(raid, ml, ids)
	raid:Advance(30, 0.5)
	local late = Client(3)
	raid:Join(late)
	Loot(raid, ml, { CHOKER }, "Creature-0-4372-409-12-11982-000071")
	ok(Session(late) ~= nil, "it heard of the new one")
	ok(not late.ns.LootAnswer.IsShown(), "nothing to show yet: the ones before it are missing")
	raid:Advance(40, 0.5)
	eq(#Session(late).items, 16)
	ok(late.ns.LootAnswer.IsShown())
	eq(Count(late, "H"), 1, "its first hello is enough: no more asking while they come in")
end)

councilTest("part of a long catch-up lost on the way: asked for again once it stops coming", function()
	local raid, ml = Raid(2)
	local ids = {}
	for index = 1, 25 do
		ids[index] = BOOTS
	end
	Loot(raid, ml, ids)
	raid:Advance(40, 0.5)
	local late = Client(3)
	raid:Join(late)
	Loot(raid, ml, { CHOKER }, "Creature-0-4372-409-12-11982-000091")
	raid:Advance(8)
	local had = late.ns.LootSession.Have()
	ok(had > 0 and had < 20, "some of it is in (" .. had .. ")")
	late.addonPrefixes.TimmyUILC = nil -- a moment without messages
	raid:Advance(5)
	late.addonPrefixes.TimmyUILC = true
	raid:Advance(3)
	ok(late.ns.LootSession.Have() < #Session(ml).items - 10, "a hole in it")
	raid:Advance(60, 0.5)
	eq(late.ns.LootSession.Have(), 26, "filled")
end)

councilTest("a session that ends with rolls still to send: none of them reach the next one", function()
	local raid, ml, council, raider = Raid()
	Tick(ml, COUNCIL)
	Loot(raid, ml, { BOOTS })
	raid:Advance(3)
	Answer(raider, 1, "upgrade")
	raid:Advance(0.2)
	ml.ns.LootSession.End()
	Loot(raid, ml, { CHOKER }, "Creature-0-4372-409-12-11982-000081")
	raid:Advance(5)
	eq(Count(ml, "L"), 0)
	eq(next(Session(council).items[1].answers), nil)
	-- Ended with none after it: nothing either, and no error.
	Answer(raider, 1, "upgrade")
	raid:Advance(0.2)
	ml.ns.LootSession.End()
	raid:Advance(5)
	eq(Count(ml, "L"), 0)
end)

councilTest("the log picks up what a saved session had awarded before there was one", function()
	local raid, ml = Raid()
	Loot(raid, ml, { BOOTS, CHOKER })
	Award(ml, 1, RAIDER)
	raid:Advance(1)
	local late, saved = Reload(raid, 1, true)
	saved.lootLog = nil -- as 0.1.16 saved it
	local alone = Solo(Options(3), Copy(saved)) -- a copy on one who has left the raid
	same(Logged(alone), { BOOTS .. " Wren ?" })
	eq(alone.ns.LootLog.Sessions()[1].items[1].by, "Corin")
	late:Load(ROOT, saved)
	raid:Advance(1)
	same(Logged(late), { BOOTS .. " Wren ?" })
	-- A session's items without a winner never take a line out of the log at login.
	late, saved = Reload(raid, 1, true)
	saved.lootSession.session.items[1].award = nil
	late:Load(ROOT, saved)
	raid:Advance(1)
	same(Logged(late), { BOOTS .. " Wren ?" })
end)

councilTest("the log's window: sessions under their day and instances; search; tooltip; Shift-click", function()
	local raid, ml, council, raider = Raid()
	Tick(ml, COUNCIL)
	local L = council.ns.L
	council.env.SlashCmdList.TIMMYUISETTINGS("lc log")
	local shown = council.ns.LootLogWindow.Shown()
	ok(shown.shown)
	same({ shown.title, shown.subtitle, shown.empty }, { "Loot Council Log", "", L.LC_LOG_EMPTY })
	for _, w in ipairs(raid.worlds) do
		w:Zone({ name = "Molten Core", type = "raid", map = 409 })
	end
	ml:Fire("ENCOUNTER_END", 663, "Lucifron", 9, 40, 1)
	raid:Advance(1)
	Loot(raid, ml, { BOOTS, CHOKER })
	Answer(raider, 1, "upgrade")
	raid:Advance(3)
	Award(council, 1, RAIDER)
	raid:Advance(1)
	shown = council.ns.LootLogWindow.Shown()
	eq(shown.subtitle, "1 item", "the open window keeps up")
	Award(council, 2, COUNCIL)
	for _, w in ipairs(raid.worlds) do
		w:Zone({ name = "Onyxia's Lair", type = "raid", map = 249 })
	end
	raid:Advance(16 * 60, 5)
	Loot(raid, ml, { BAND }, "Creature-0-4372-409-12-11982-000031")
	Award(council, 3, RAIDER)
	raid:Advance(1)
	local first = council.env.time()
	ml.ns.LootSession.End()
	Days(raid, 1)
	Loot(raid, ml, { BELT }, "Creature-0-4372-409-12-11982-000032")
	Award(ml, 1, COUNCIL)
	raid:Advance(1)
	shown = council.ns.LootLogWindow.Shown()
	local function Day(when)
		return (os.date("%A, %B ", when) .. tonumber(os.date("%d", when))):upper()
	end
	same(shown.titles, {
		Day(council.env.time()) .. "  ·  ONYXIA'S LAIR",
		Day(first) .. "  ·  MOLTEN CORE, ONYXIA'S LAIR",
	})
	eq(shown.subtitle, "4 items")
	eq(shown.empty, "")
	local function Rows()
		local out = {}
		for index, row in ipairs(council.ns.LootLogWindow.Shown().rows) do
			out[index] = row.item:match("%[(.-)%]") .. " | " .. row.from .. " | " .. row.winner .. " | " .. row.answer
		end
		return out
	end
	local wren, brenna = Colored(council, "Wren", "MAGE"), Colored(council, "Brenna", "PRIEST")
	same(Rows(), {
		"Arcanist Belt | Onyxia's Lair | " .. brenna .. " | ",
		"Arcanist Boots | Lucifron | " .. wren .. " | Upgrade",
		"Choker of Enlightenment | Lucifron | " .. brenna .. " | ",
		"Cauterizing Band | Onyxia's Lair | " .. wren .. " | ",
	})
	eq(shown.titles[1] ~= nil and shown.rows[1].y, -22, "each session under its title")
	same({ shown.rows[2].y, shown.rows[3].y }, { -(22 + 24 + 10 + 22), -(22 + 24 + 10 + 22 + 24) })
	-- The search: every word, in any of the item, the winner, the boss and the instance.
	local box = shown.box
	local function Search(text)
		box:SetText(text)
		return council.ns.LootLogWindow.Shown()
	end
	eq(Search("WREN").subtitle, "2 of 4")
	eq(#council.ns.LootLogWindow.Shown().titles, 1, "a session with nothing found goes")
	eq(Search("wren onyxia").subtitle, "1 of 4")
	eq(Search("lucifron boots").subtitle, "1 of 4")
	eq(Search("arcanist").subtitle, "2 of 4")
	eq(Search("(%a").empty, L.LC_LOG_NOTHING, "as typed, no patterns")
	eq(council.ns.LootLogWindow.Shown().subtitle, "0 of 4")
	eq(Search("  ").subtitle, "4 items")
	-- A row's tooltip: the item, the winner's answer and roll, who awarded it.
	local row = council.ns.LootLogWindow.Shown().rows[2].frame
	council.tooltip = {}
	council:Hover(row)
	local entry = council.ns.LootLog.Sessions()[2].items[1]
	same(council.tooltip[2], { "SetHyperlink", entry.link })
	same({ council.tooltip[4][2], council.tooltip[4][3] }, { wren, "Upgrade, rolled " .. entry.roll })
	local at = os.date("%A, %B ", entry.at) .. tonumber(os.date("%d", entry.at)) .. ", " .. council.ns.Clock(entry.at)
	same({ council.tooltip[5][2], council.tooltip[5][3] }, { L.LC_LOG_BY:format("Brenna"), at })
	eq(council.tooltip[6][1], "Show")
	same({ row.answer:GetTextColor() }, { 0.4, 0.86, 0.4, 1 }, "Upgrade in green")
	eq(row.icon:GetTexture(), council.ns.ItemIcon(BOOTS))
	row:Click("LeftButton")
	eq(council.linked, nil, "a plain click does nothing")
	council.shift = true
	row:Click("LeftButton")
	eq(council.linked, entry.link, "Shift-click links it")
	council.shift = nil
	-- Opened again: everything. The council window's Log opens and shuts it.
	box:SetText("wren")
	council.env.SlashCmdList.TIMMYUI("lc log")
	ok(not council.ns.LootLogWindow.IsShown())
	Board(council).buttons.log:Click()
	shown = council.ns.LootLogWindow.Shown()
	ok(shown.shown)
	same({ shown.subtitle, shown.box:GetText() }, { "4 items", "" })
	Board(council).buttons.log:Click()
	ok(not council.ns.LootLogWindow.IsShown())
	-- Between sessions the council window still has it, for a raider too.
	ml.ns.LootSession.End()
	raid:Advance(1)
	raider.env.SlashCmdList.TIMMYUI("lc")
	ok(raider.ns.LootBoard.Shown().buttons.log)
end)

councilTest("a long log: only the rows in view exist; another year's sessions say so", function()
	local log = {}
	for number = 1, 40 do
		local items = {}
		for index = 1, 25 do
			items[index] =
				{ link = "item:16800", quality = 4, name = "Raider " .. index, winner = "G" .. index, at = 0 }
		end
		log[number] = { id = tostring(number), ml = ML, started = 1700000000 + number * 86400, items = items }
	end
	local w, ns = Solo({}, { lootLog = log })
	ns.LootLogWindow.Show()
	local shown = ns.LootLogWindow.Shown()
	eq(shown.subtitle, "1000 items")
	eq(#shown.rows, 16, "what fits")
	ok(shown.titles[1]:find(", 2023$"), shown.titles[1])
	eq(shown.rows[1].winner, "Raider 1")
	local frame = shown.frame
	ok(frame ~= nil and shown.range > 0)
	w.env.TimmyUILootLog = nil
	ns.LootLogWindow.Show()
	-- Scrolled to the end: the oldest session's last raider.
	local scroll = shown.rows[1].frame.parent.parent
	for _ = 1, 400 do
		scroll.scripts.OnMouseWheel(scroll, -1)
	end
	shown = ns.LootLogWindow.Shown()
	eq(shown.offset, shown.range)
	eq(shown.rows[#shown.rows].winner, "Raider 25")
	ok(#shown.rows <= 17, "the same few rows")
	-- A search starts at the top; an item saved without its link is found by its name.
	shown.box:SetText("arcanist boots raider 13")
	shown = ns.LootLogWindow.Shown()
	eq(shown.offset, 0)
	eq(shown.subtitle, "40 of 1000")
	eq(shown.rows[1].item, "|cffa335ee[Arcanist Boots]|r")
	shown.box:SetText("")
	-- The box over the list, inside the window's edges.
	same({ shown.box:GetPoint(1) }, { "TOPLEFT", frame, "TOPLEFT", 14, -38 })
	same({ shown.box:GetWidth(), frame:GetWidth(), frame:GetHeight() }, { 640, 677, 38 + 36 + 384 + 14 })
end)

councilTest("a saved log that isn't right: what can be read shows, and nothing of it is dropped", function()
	local good = { link = "item:16800", name = "Ana Brindle", winner = "G", class = "PRIEST" }
	local log = {
		{
			id = "1",
			ml = ML,
			started = 1700000000,
			items = { good, "nonsense", { name = "no item" }, { link = "item:1" } },
		},
		"nonsense",
		{ id = "2", ml = ML },
		{
			items = {
				[40] = { link = "item:17109", name = "Brenna Vale" },
				[7] = good,
				[23] = { link = "item:16802", name = "Corin Pell" },
			},
		},
	}
	local w, ns = Solo({}, { lootLog = log })
	ns.LootLogWindow.Show()
	local shown = ns.LootLogWindow.Shown()
	eq(shown.subtitle, "4 items")
	same(Logged(w), {
		"16800 Ana Brindle ?",
		"16800 Ana Brindle ?",
		"16802 Corin Pell ?",
		"17109 Brenna Vale ?",
	}, "each session's in the order they dropped")
	same({ shown.rows[1].from, shown.rows[1].answer }, { "", "" })
	w:Hover(shown.rows[1].frame) -- no roll, nobody who awarded it, no time: no error
	eq(#w.env.TimmyUIDB.lootLog, 4)
	eq(#w.env.TimmyUIDB.lootLog[1].items, 4)
	-- No log at all in there: an empty one.
	w, ns = Solo({}, { lootLog = "nonsense" })
	ns.LootLogWindow.Show()
	eq(ns.LootLogWindow.Shown().empty, ns.L.LC_LOG_EMPTY)
	same(w.env.TimmyUIDB.lootLog, {})
end)

councilTest("a test session's awards: in the log's window while it's on, never saved, and said only to you", function()
	local w, ns = Solo()
	local L = ns.L
	w.env.SlashCmdList.TIMMYUI("council test")
	w.printed = {}
	Award(w, 1, "Test-3")
	w:Advance(1)
	local link = ns.LootSession.Current().items[1].link
	same(w.printed, { PREFIX .. L.LC_TEST_SAYS:format("Thandor Ashby won " .. link) })
	same(w.sent, {})
	ns.LootLogWindow.Show()
	local shown = ns.LootLogWindow.Shown()
	same(shown.titles, { "TEST  ·  MOLTEN CORE" }, "on top")
	eq(shown.rows[1].winner, Colored(w, "Thandor Ashby", "DRUID"))
	same(w.env.TimmyUIDB.lootLog, {}, "not kept")
	ns.LootSession.End()
	w:Advance(1)
	eq(ns.LootLogWindow.Shown().empty, L.LC_LOG_EMPTY, "gone with the session")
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
	Answer(raider, 1, "upgrade")
	raid:Advance(3)
	eq(Session(council).items[1].answers[RAIDER].answer, "upgrade")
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
	Answer(raider, 1, "upgrade", "now")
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
	Answer(raider, 1, "upgrade", "first")
	raid:Advance(3)
	local roll = Session(ml).items[1].answers[RAIDER].roll
	-- Corin reloads; Wren answers meanwhile.
	local saved = Copy(ml.env.TimmyUIDB)
	local options = Copy(CLIENTS[1])
	options.reload = true
	local again = World.new(options)
	raid:Join(again, 1)
	Answer(raider, 2, "upgrade", "while you were away")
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
	ok(Row(wren, 1).upgrade, "her Need after a /reload")
	eq(Row(wren, 2).note:GetText(), "while you were away")
end)

councilTest("Sync: a council member gets every answer on items not awarded yet", function()
	local raid, ml, council, raider = Raid()
	Loot(raid, ml, { BAND, CHOKER })
	Answer(raider, 1, "upgrade", "boots please")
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
	eq(answer.answer, "upgrade", "which need, relayed too")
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

councilTest("trading: the trade window is yours alone; what you hand its winner is marked as traded", function()
	local raid, ml = Raid()
	Loot(raid, ml, { BOOTS, CHOKER, BAND, BAND })
	for _, id in ipairs({ BOOTS, CHOKER, BAND, BAND }) do
		ml:AddBagItem(id, 7200)
	end
	Award(ml, 1, RAIDER)
	Award(ml, 2, COUNCIL)
	Award(ml, 3, RAIDER)
	Award(ml, 4, RAIDER)
	raid:Advance(1)
	ml.printed = {}
	-- A trade with `partner`: you put `items` in it, and it goes through unless `cancelled`.
	local function Trade(partner, items, cancelled)
		ml:OpenTrade(partner)
		raid:Advance(0.5)
		eq(#ml.trade.items, 0, "nothing goes in by itself")
		for _, id in ipairs(items) do
			ml:PutInTrade(id)
		end
		ml:FinishTrade(not cancelled)
		raid:Advance(1.5)
	end
	local function Traded()
		local out = {}
		for index, item in ipairs(Session(ml).items) do
			out[index] = item.traded == true
		end
		return out
	end
	Trade(RAIDER, { BOOTS }, true)
	same(Traded(), { false, false, false, false }, "cancelled")
	Trade(RAIDER, {})
	same(Traded(), { false, false, false, false }, "gold, or nothing")
	Trade(RAIDER, { CHOKER, BOOTS })
	same(Traded(), { true, false, false, false }, "her boots; the choker is Brenna's")
	local shown = Board(ml, 1)
	ok(shown.items[1].faded and shown.items[1].detail:find(ml.ns.L.LC_TRADED, 1, true), "shown as traded")
	Trade(RAIDER, { BAND })
	same(Traded(), { true, false, true, false }, "one of the two bands")
	ml:AddBagItem(BOOTS, 7200)
	Trade(RAIDER, { BAND, BOOTS })
	same(Traded(), { true, false, true, true }, "the other one")
	-- Someone with nothing awarded; and in a fight.
	ml:AddBagItem(CHOKER, 7200)
	Trade("Player-4372-0C0000FF", { CHOKER })
	same(Traded(), { true, false, true, true })
	ml:AddBagItem(CHOKER, 7200)
	ml:EnterCombat()
	Trade(COUNCIL, { CHOKER })
	same(Traded(), { true, true, true, true })
	ml:LeaveCombat()
	same(ml.printed, {}, "nothing in chat")
end)

councilTest("trading: both copies of an item handed over in one trade", function()
	local raid, ml = Raid()
	Loot(raid, ml, { BAND, BAND, BOOTS })
	for index, id in ipairs({ BAND, BAND, BOOTS }) do
		ml:AddBagItem(id, 7200)
		Award(ml, index, RAIDER)
	end
	raid:Advance(1)
	ml:OpenTrade(RAIDER)
	raid:Advance(0.5)
	ml:PutInTrade(BAND)
	ml:PutInTrade(BAND)
	ml:FinishTrade(true)
	raid:Advance(1.5)
	local items = Session(ml).items
	ok(items[1].traded and items[2].traded, "both bands")
	ok(not items[3].traded, "her boots are still in your bags")
end)

councilTest("trading: a trade opened right after another; the session ended before it was over", function()
	local raid, ml = Raid()
	Loot(raid, ml, { BOOTS, CHOKER })
	ml:AddBagItem(BOOTS, 7200)
	ml:AddBagItem(CHOKER, 7200)
	Award(ml, 1, RAIDER)
	Award(ml, 2, COUNCIL)
	raid:Advance(1)
	ml:OpenTrade(RAIDER)
	raid:Advance(0.5)
	ml:PutInTrade(BOOTS)
	ml:FinishTrade(true)
	ml:Fire("TRADE_CLOSED") -- the game can say it twice
	raid:Advance(0.3)
	ml:OpenTrade(COUNCIL)
	raid:Advance(1)
	ok(Session(ml).items[1].traded, "the first one's boots")
	ok(not Session(ml).items[2].traded)
	ml:PutInTrade(CHOKER)
	ml:FinishTrade(true)
	ml.ns.LootSession.End()
	raid:Advance(1.5)
	eq(Session(ml), nil)
	-- An ordinary trade, without a loot council.
	ml:AddBagItem(BOOTS)
	ml:OpenTrade(RAIDER)
	raid:Advance(0.5)
	ml:PutInTrade(BOOTS)
	ml:FinishTrade(true)
	raid:Advance(1.5)
	eq(#ml.errors, 0)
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

councilTest("the board: Upgrade by roll, then Pass, then those who haven't answered (TimmyUI or not)", function()
	local raid, ml, council, raider = Raid(3, { { name = "Thandor", surname = "Ashby", class = "DRUID" } })
	Loot(raid, ml, { BOOTS })
	Answer(raider, 1, "upgrade")
	Answer(council, 1, "pass", "not for me")
	raid:Advance(3)
	local shown = Board(ml, 1)
	local order = {}
	for _, row in ipairs(shown.raiders) do
		order[#order + 1] = row.answer
	end
	same(order, { "Upgrade", "Pass", "No answer", "No answer" })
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

councilTest("/grey council test: a sample session only on your screen", function()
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
	eq(shown.raiders[1].answer, "BiS", "BiS first")
	local answers = {}
	for _, raider in ipairs(Board(w, 2).raiders) do
		answers[raider.answer] = true
	end
	ok(answers.BiS and answers.Upgrade and answers.OS and answers.Pass, "BiS, Upgrade, OS and Pass among them")
	Board(w, 1)
	ok(shown.buttons.finish and not shown.buttons.sync and not shown.buttons.add)
	-- Answering it yourself.
	w.env.SlashCmdList.TIMMYUI("loot")
	Answer(w, 1, "upgrade", "mine")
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

councilTest("/grey council test: not while a real session is on", function()
	local raid, ml, council = Raid(2)
	Loot(raid, ml, { BOOTS })
	council.printed = {}
	council.env.SlashCmdList.TIMMYUI("council test")
	eq(council.printed[1], PREFIX .. council.ns.L.LC_TEST_BUSY)
	ok(not Session(council).test)
end)

councilTest("the log's files missing until a restart: awards work, the log catches up with the session", function()
	local worlds = {
		World.new(Options(
			1,
			{ missingFiles = {
				["LootCouncil\\Log.lua"] = true,
				["LootCouncil\\LogWindow.lua"] = true,
			} }
		)),
		World.new(Options(2)),
		World.new(Options(3)),
	}
	local raid = World.LinkClients(worlds, "raid")
	raid:SetLeader(ML)
	raid:SetMasterLoot(ML, 4)
	for _, w in ipairs(worlds) do
		w:Load(ROOT)
		Defaults(w)
	end
	worlds[1].ns.Set("lootCouncilRun", true)
	checked[#checked + 1] = raid
	raid:Advance(5)
	local ml = worlds[1]
	Loot(raid, ml, { BOOTS })
	Award(ml, 1, RAIDER)
	raid:Advance(1)
	eq(Winner(raid, 1), RAIDER)
	eq(#Said(ml), 1)
	local line = PREFIX .. ml.ns.L.RESTART_NEEDED
	ml.printed = {}
	Board(ml).buttons.log:Click()
	ml.env.SlashCmdList.TIMMYUISETTINGS("lc log")
	same(ml.printed, { line, line })
	-- The game started again: every file is there.
	worlds[1].options.missingFiles = nil
	ml = Reload(raid, 1)
	same(Logged(ml), { BOOTS .. " Wren ?" })
	ml.env.SlashCmdList.TIMMYUISETTINGS("lc log")
	ok(ml.ns.LootLogWindow.IsShown())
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
	Answer(council, 1, "upgrade")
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
	Answer(wren, 2, "upgrade")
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
	Answer(raider, 1, "upgrade")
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
	-- The ones behind it go on.
	raider.addonResult = World.ADDON_RESULT.GeneralError
	raider.ns.LootSession.Answer(2, "need", "lost")
	raider.ns.LootSession.Answer(2, "need", "behind it")
	local send = raider.env.C_ChatInfo.SendAddonMessage
	raider.env.C_ChatInfo.SendAddonMessage = function(prefix, text, channel)
		if text:find("behind it", 1, true) then
			raider.addonResult = nil
		end
		return send(prefix, text, channel)
	end
	raid:Advance(17)
	raider.env.C_ChatInfo.SendAddonMessage = send
	raider.addonResult = nil
	eq(Comm.Pending(), 0)
	eq(Session(ml).items[2].answers[RAIDER].note, "behind it", "sent as soon as the one before it is given up")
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
	Answer(raider, 1, "upgrade", "boots")
	raid:Advance(3)
	Award(ml, 1, RAIDER)
	Award(ml, 2, COUNCIL)
	ml.ns.LootSession.Remove(3)
	raid:Advance(1)
	ml:OpenTrade(RAIDER)
	raid:Advance(0.5)
	ml:PutInTrade(BOOTS)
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
	Answer(raider, 1, "upgrade")
	raid:Advance(3)
	Answer(raider, 2, "upgrade")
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
	Answer(raider, 1, "upgrade", "meanwhile")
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
	Answer(raider, 1, "upgrade")
	Answer(raider, 2, "upgrade")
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
	Answer(raider, 1, "upgrade")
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
	Row(raider, 1).frame.upgrade:Click()
	Row(raider, 2).frame.pass:Click()
	ok(Row(raider, 1).upgrade and Row(raider, 2).pass, "picked")
	ok(shown.submit:IsEnabled())
	raid:Advance(3)
	eq(next(Session(ml).items[1].answers), nil, "nothing sent before Submit")
	shown.submit:Click()
	ok(not raider.ns.LootAnswer.IsShown(), "Submit closes it")
	raid:Advance(3)
	eq(Session(ml).items[1].answers[RAIDER].answer, "upgrade")
	eq(Session(ml).items[1].answers[RAIDER].note, "BiS")
	eq(Session(ml).items[2].answers[RAIDER].answer, "pass")
	-- The next corpse: only its drop, cleared.
	Loot(raid, ml, { BELT }, "Creature-0-4372-409-12-11982-000007")
	shown = raider.ns.LootAnswer.Shown()
	ok(shown.shown)
	eq(#shown.rows, 1, "only the new drop")
	local belt = shown.rows[1]
	eq(belt.index, 3)
	ok(not belt.upgrade and not belt.pass, "nothing picked")
	eq(belt.note:GetText(), "", "no note")
	ok(not shown.submit:IsEnabled())
end)

councilTest("closing without Submit sends nothing; those items don't pop up again, /grey loot has them", function()
	local raid, ml, _, raider = Raid()
	Loot(raid, ml, { BOOTS })
	local row = Row(raider, 1)
	row.note:SetText("only a note")
	ok(not raider.ns.LootAnswer.Shown().submit:IsEnabled(), "a note alone isn't an answer")
	row.frame.upgrade:Click()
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
	eq(shown.rows[1].index, 2, "/grey loot: the newest drop")
	ok(shown.back:IsEnabled() and not shown.forward:IsEnabled())
	shown.back:Click()
	shown = raider.ns.LootAnswer.Shown()
	eq(shown.rows[1].index, 1, "Back: the drop before")
	ok(not shown.rows[1].upgrade, "the pick not sent is gone")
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
	Row(raider, 1).frame.upgrade:Click()
	raider.ns.LootAnswer.Shown().submit:Click()
	raid:Advance(3)
	eq(Session(ml).items[1].answers[RAIDER].note, "for the boots")
	eq(Session(ml).items[2].answers[RAIDER], nil, "no pick, nothing sent")
end)

councilTest("/grey loot shows your answers; Submit sends only what changed", function()
	local raid, ml, _, raider = Raid()
	Loot(raid, ml, { BOOTS, CHOKER })
	Answer(raider, 1, "upgrade", "boots")
	Answer(raider, 2, "upgrade")
	raid:Advance(3)
	local sent = Count(raider, "R")
	raider.env.SlashCmdList.TIMMYUI("loot")
	ok(Row(raider, 1).upgrade and Row(raider, 2).upgrade)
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
	Row(raider, 2).frame.upgrade:Click()
	Award(ml, 2, ML)
	raid:Advance(1)
	ok(not Row(raider, 2).open, "awarded")
	raider.ns.LootAnswer.Shown().submit:Click()
	raid:Advance(3)
	eq(Session(ml).items[2].answers[RAIDER].answer, "pass", "not changed after the award")
end)

councilTest("OS: off-spec answers come after the needs, with their own rolls; the item line counts them", function()
	local raid, ml, council, raider = Raid(3, { { name = "Thandor", class = "DRUID" } })
	Tick(ml, COUNCIL)
	Loot(raid, ml, { BOOTS })
	eq(Row(raider, 1).frame.os.text:GetText(), "OS", "a third button")
	Answer(ml, 1, "upgrade")
	Answer(council, 1, "os", "offspec heals")
	Answer(raider, 1, "os")
	raid:Advance(3)
	local shown = Board(ml, 1)
	local order = {}
	for _, row in ipairs(shown.raiders) do
		order[#order + 1] = row.answer
	end
	same(order, { "Upgrade", "OS", "OS", "No answer" })
	ok(tonumber(shown.raiders[2].roll) >= tonumber(shown.raiders[3].roll), "OS by roll")
	eq(Raider(shown, "Brenna").note, "offspec heals")
	ok(shown.items[1].detail:find("1 Upgrade  ·  2 OS", 1, true), "the item's line: " .. shown.items[1].detail)
	-- A changed answer keeps its roll.
	local roll = Raider(shown, "Wren").roll
	Answer(raider, 1, "upgrade")
	raid:Advance(3)
	eq(Raider(Board(ml, 1), "Wren").roll, roll, "Need: the same roll")
	Answer(raider, 1, "pass")
	raid:Advance(3)
	eq(Raider(Board(ml, 1), "Wren").roll, "", "none shown for a Pass")
	Answer(raider, 1, "os")
	raid:Advance(3)
	eq(Raider(Board(council, 1), "Wren").roll, roll, "OS again: the same roll, on the council's too")
	local row = Row(raider, 1)
	ok(row.os and not row.upgrade and not row.pass, "her window shows OS")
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
	ok(ml.ns.LootBoard.IsShown(), "/grey lc too")
	-- A raider off the council: their own items, as with /grey council.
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
	shown.rows[1].frame.upgrade:Click()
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
	ok(shown.rows[1].upgrade and shown.rows[2].pass, "your answers")
	eq(shown.rows[1].note:GetText(), "boots!")
	ok(not shown.back:IsEnabled() and shown.forward:IsEnabled())
	ok(not shown.forward.active, "nothing unseen ahead: the new drop was shown")
	-- Change one there, answer the new drop, Submit both at once.
	local sent = Count(raider, "R")
	shown.rows[2].frame.os:Click()
	shown.forward:Click()
	shown = raider.ns.LootAnswer.Shown()
	eq(shown.where, "2 / 2  ·  Magmadar", "Next")
	shown.rows[1].frame.upgrade:Click()
	shown.submit:Click()
	raid:Advance(3)
	eq(Count(raider, "R"), sent + 2, "the change and the new answer, nothing else")
	eq(Session(ml).items[2].answers[RAIDER].answer, "os")
	eq(Session(ml).items[3].answers[RAIDER].answer, "upgrade")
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
	shown.rows[1].frame.upgrade:Click()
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
	}, { "upgrade", "pass", "os" })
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

-- The master loot warning on client `w`: { shown, title, subtitle, text, turnOn, notNow, okay, frame }.
local function Warning(w)
	return w.ns.LootReminder.Warning()
end

councilTest("master loot off where the council runs: the leader is warned, Turn on gives it to them", function()
	local raid, ml = Raid(3, nil, nil, { regional = true })
	raid:SetMasterLoot(nil)
	raid:Advance(1)
	ok(not Warning(ml).shown, "not outside the raid")
	ml:Zone(MOLTEN_CORE)
	raid:Advance(3)
	local shown = Warning(ml)
	ok(shown.shown, "warned as they come in")
	eq(shown.title, "Master loot is off")
	eq(shown.subtitle, "Molten Core")
	eq(shown.text, "Turn it on, with you as master looter?")
	ok(shown.turnOn:IsShown() and shown.notNow:IsShown() and not shown.okay:IsShown(), "Turn on and Not now")
	local reminder = ml.ns.LootReminder.Shown()
	ok(reminder.shown, "asked to run it too, the first raid of the play session")
	local _, under = shown.frame:GetPoint()
	eq(under, reminder.done:GetParent(), "under that window")
	ml.ns.Set("lootCouncilRun", false)
	eq(ml.ns.LootReminder.Shown().on, false, "that window's switch keeps up with the setting")
	ok(not Warning(ml).shown, "nobody runs it now")
	ml.ns.Set("lootCouncilRun", true)
	ok(Warning(ml).shown, "running it again")
	shown.turnOn:Click()
	eq(#ml.lootMethodCalls, 1)
	eq(ml.lootMethodCalls[1].method, 2, "master loot")
	eq(ml.lootMethodCalls[1].name, "Corin Pell", "named as the game's own menu names them")
	ok(ml.ns.LootSession.IsMasterLooter(), "master loot, to them")
	ok(not Warning(ml).shown, "the warning goes")
	raid:SetMasterLoot(nil)
	ok(Warning(ml).shown, "off again: warned again")
	raid:SetMasterLoot(COUNCIL)
	ok(not Warning(ml).shown, "on, whoever master loots: gone")
end)

councilTest("assistants are told who can turn it on; raiders aren't; everyone assistant: the leader only", function()
	local raid, ml, council, raider = Raid(3, nil, nil, { regional = true })
	raid:SetAssistants({ COUNCIL })
	raid:SetMasterLoot(nil)
	for _, w in ipairs({ ml, council, raider }) do
		w:Zone(MOLTEN_CORE)
	end
	raid:Advance(3)
	local shown = Warning(council)
	ok(shown.shown, "the assistant")
	eq(shown.text, "Only the raid leader, Corin Pell, can turn it on.")
	ok(shown.okay:IsShown() and not shown.turnOn:IsShown() and not shown.notNow:IsShown(), "OK only")
	ok(not Warning(raider).shown, "not a raider")
	eq(Count(raider, "U"), 0, "a raider's TimmyUI, not running it, says nothing about it")
	shown.okay:Click()
	ok(not Warning(council).shown, "OK closes it")
	for _, w in ipairs(raid.worlds) do
		w.everyoneAssistant = true
	end
	raid:SetAssistants({ COUNCIL, RAIDER })
	raid:SetMasterLoot(ML)
	raid:SetMasterLoot(nil)
	ok(not Warning(raider).shown and not Warning(council).shown, "everyone an assistant: not every raider")
	ok(Warning(ml).shown, "the leader still")
end)

councilTest("who runs it: the leader hears it from that raider's TimmyUI and makes them master looter", function()
	local raid, ml, council = Raid(3, nil, nil, { regional = true })
	ml.ns.Set("lootCouncilRun", false)
	council.ns.Set("lootCouncilRun", true)
	raid:SetMasterLoot(nil)
	ml:Zone(MOLTEN_CORE)
	raid:Advance(3)
	eq(ml.ns.LootReminder.Runner(), COUNCIL, "Brenna's TimmyUI said so")
	local shown = Warning(ml)
	eq(shown.text, "Turn it on, with Brenna Vale as master looter?")
	shown.turnOn:Click()
	eq(ml.lootMethodCalls[1].name, "Brenna Vale")
	ok(council.ns.LootSession.IsMasterLooter(), "Brenna master loots")
	raid:SetAssistants({ RAIDER })
	eq(ml.ns.LootReminder.Runner(), COUNCIL, "still, after a change in the raid")
	-- She stops: nobody runs it, no warning; she starts again: a warning.
	council.ns.Set("lootCouncilRun", false)
	raid:Advance(1)
	eq(ml.ns.LootReminder.Runner(), nil)
	raid:SetMasterLoot(nil)
	ok(not Warning(ml).shown, "nobody runs it")
	council.ns.Set("lootCouncilRun", true)
	raid:Advance(1)
	ok(Warning(ml).shown, "running it again")
end)

councilTest("made assistants, newcomers ask who runs it: one answer for all who ask, and they're warned", function()
	local raid, ml = Raid(1)
	raid:SetMasterLoot(nil)
	local council, raider = Client(2), Client(3)
	raid:Join(council)
	raid:Join(raider)
	for _, w in ipairs(raid.worlds) do
		w:Zone(MOLTEN_CORE)
	end
	raid:Advance(3)
	eq(raider.ns.LootReminder.Runner(), nil, "a newcomer doesn't know")
	local before = Count(ml, "U")
	raid:SetAssistants({ COUNCIL, RAIDER })
	raid:Advance(3)
	eq(Count(ml, "U") - before, 1, "one answer for both")
	eq(raider.ns.LootReminder.Runner(), ML)
	ok(Warning(raider).shown and Warning(council).shown, "both warned")
	raid:SetAssistants({ COUNCIL })
	raid:SetAssistants({ COUNCIL, RAIDER })
	raid:Advance(3)
	eq(Count(ml, "U") - before, 2, "asked again later: answered again")
end)

councilTest("an older TimmyUI: its session's master looter runs it, unless they say they stopped", function()
	local raid, ml, council = Raid(2, { { name = "Odo", class = "ROGUE" } }, nil, { regional = true })
	local odo = raid.others[1]
	ml.ns.Set("lootCouncilRun", false)
	raid:SetLeader(odo.guid)
	raid:SetAssistants({ COUNCIL })
	raid:SetMasterLoot(nil)
	council:Zone(MOLTEN_CORE)
	raid:Advance(3)
	ok(not Warning(council).shown, "nobody known to run it")
	Forge(raid, { playerName = "Odo" }, 1, "S", odo.guid, tostring(council.env.time()))
	eq(council.ns.LootSession.Live().ml, odo.guid, "Odo's session, the raid leader's")
	ok(Warning(council).shown, "warned as it comes")
	eq(council.ns.LootReminder.Runner(), odo.guid)
	eq(Warning(council).text, "Only the raid leader, Odo, can turn it on.", "no surname: his name alone")
	Forge(raid, { playerName = "Odo" }, 1, "U", odo.guid, "0")
	ok(not Warning(council).shown, "he says he stopped")
	eq(council.ns.LootReminder.Runner(), nil)
end)

councilTest("the warning waits out a fight; closed, a fight's end brings it back 5 minutes on", function()
	local raid, ml = Raid(2)
	ml:Zone(MOLTEN_CORE)
	raid:Advance(3)
	ml:EnterCombat()
	raid:SetMasterLoot(nil)
	raid:Advance(1)
	ok(not Warning(ml).shown, "not in a fight")
	ml:LeaveCombat()
	ok(Warning(ml).shown, "after it")
	Warning(ml).notNow:Click()
	ok(not Warning(ml).shown, "Not now closes it")
	local function Fight()
		ml:EnterCombat()
		raid:Advance(10)
		ml:LeaveCombat()
	end
	raid:Advance(60)
	Fight()
	ok(not Warning(ml).shown, "a fight a minute on: not yet")
	raid:Advance(240)
	Fight()
	ok(Warning(ml).shown, "5 minutes on, at a fight's end: back")
	Warning(ml).notNow:Click()
	ml:EnterCombat()
	raid:SetMasterLoot(ML)
	raid:SetMasterLoot(nil)
	ml:LeaveCombat()
	ok(Warning(ml).shown, "closed, then the loot method changed in a fight: after it")
	Warning(ml).turnOn:Click()
	eq(ml.lootMethodCalls[1].name, "Corin-Pell", "outside Forever's names: Name-Realm, as the game's menu")
end)

councilTest("no warning: master loot on, out of a raid instance, nobody running it, switched off", function()
	local raid, ml = Raid(2)
	ml:Zone(MOLTEN_CORE)
	raid:Advance(3)
	ok(not Warning(ml).shown, "master loot is on")
	eq(Option(ml, "loot", "lootCouncilMasterWarn"):GetValue(), true, "on the Loot page, on")
	ml.ns.Window.Close()
	ml.ns.Set("lootCouncilMasterWarn", false)
	raid:SetMasterLoot(nil)
	ok(not Warning(ml).shown, "switched off")
	ml.ns.Set("lootCouncilMasterWarn", true)
	ok(Warning(ml).shown, "switched on: warned")
	ml:Zone({ name = "The Deadmines", type = "party", map = 36 })
	raid:Advance(3)
	ok(not Warning(ml).shown, "a dungeon")
	ml:Zone(nil)
	raid:Advance(3)
	ok(not Warning(ml).shown, "out in the world")
	ml.ns.Set("lootCouncilRun", false)
	ml:Zone(MOLTEN_CORE)
	raid:Advance(3)
	ok(not Warning(ml).shown, "nobody runs it")
	ml.ns.Set("lootCouncilRun", true)
	ok(Warning(ml).shown, "Run the loot council switched on: warned")
	local _, fresh = Solo({ fresh = true })
	eq(fresh.db.lootCouncilMasterWarn, true, "on for a new install too")
end)

councilTest("Turn on refused by the game: chat says what to do, the warning stays", function()
	local raid, ml = Raid(2)
	raid:SetMasterLoot(nil)
	ml:Zone(MOLTEN_CORE)
	raid:Advance(3)
	ml.lootMethodRefused = true
	ml.printed = {}
	Warning(ml).turnOn:Click()
	same(ml.printed, { PREFIX .. ml.ns.L.LC_MASTER_FAILED })
	ok(Warning(ml).shown, "still there")
	ok(not ml.ns.LootSession.IsMasterLooter())
	ml.env.C_PartyInfo.SetLootMethod = function()
		return true
	end
	Warning(ml).turnOn:Click()
	ok(not Warning(ml).shown, "the game's yes closes it, before the loot method changes")
end)

-- What client `w` said with message U, in order ("?1": who runs it, then mine does).
local function Us(w)
	local said = {}
	for _, message in ipairs(w.addonSent) do
		said[#said + 1] = message.text:match("^%d+\tU\t[^\t]+\t(.*)$")
	end
	return table.concat(said)
end

councilTest("one who runs it leaves the raid: forgotten until they're back and say so", function()
	local raid, ml, council = Raid(2)
	ml.ns.Set("lootCouncilRun", false)
	council.ns.Set("lootCouncilRun", true)
	raid:Advance(1)
	eq(ml.ns.LootReminder.Runner(), COUNCIL)
	table.remove(raid.worlds, 2)
	council:SetGroup("none", {})
	raid:Relink()
	eq(ml.ns.LootReminder.Runner(), nil, "gone")
	council.ns.Set("lootCouncilRun", false)
	raid:Join(council)
	raid:Advance(2)
	eq(ml.ns.LootReminder.Runner(), nil, "back, no longer running it: nothing stale")
	council.ns.Set("lootCouncilRun", true)
	raid:Advance(1)
	eq(ml.ns.LootReminder.Runner(), COUNCIL, "running it, and said so")
	eq(Us(council), "11", "nothing while away, nor as she came back")
	-- Out and back in again, running it: she says so as she joins.
	table.remove(raid.worlds, 2)
	council:SetGroup("none", {})
	raid:Relink()
	raid:Join(council)
	raid:Advance(2)
	eq(ml.ns.LootReminder.Runner(), COUNCIL, "said so as she joined")
	eq(Us(council), "111")
end)

councilTest("the warning, dragged elsewhere, opens there again", function()
	local raid, ml = Raid(2)
	raid:SetMasterLoot(nil)
	ml:Zone(MOLTEN_CORE)
	raid:Advance(3)
	ml.ns.LootReminder.Shown().done:Click()
	local frame = Warning(ml).frame
	frame.scripts.OnDragStart(frame)
	frame.center = { 960 + 300, 540 + 100 }
	frame.scripts.OnDragStop(frame)
	for _, hook in ipairs(frame.hooks.OnDragStop or {}) do
		hook(frame)
	end
	eq((frame:GetPoint()), "TOPLEFT", "held by its corner where it was put")
	Warning(ml).notNow:Click()
	raid:SetMasterLoot(ML)
	raid:SetMasterLoot(nil)
	ok(Warning(ml).shown)
	eq((frame:GetPoint()), "TOPLEFT", "opened there again")
end)

councilTest("after a /reload, the leader asks who runs it, then says theirs does", function()
	local raid = Raid(2)
	local again = Reload(raid, 1)
	eq(Us(again), "?1")
end)

councilTest("two run it: the raid leader's first, else the same one for everyone", function()
	local raid, ml, council, raider = Raid(3)
	ml.ns.Set("lootCouncilRun", false)
	council.ns.Set("lootCouncilRun", true)
	raider.ns.Set("lootCouncilRun", true)
	raid:Advance(1)
	eq(ml.ns.LootReminder.Runner(), COUNCIL, "neither leads")
	eq(raider.ns.LootReminder.Runner(), RAIDER, "your own first")
	raid:SetLeader(RAIDER)
	eq(ml.ns.LootReminder.Runner(), RAIDER, "the leader's")
end)

councilTest("Turn on for one named without a surname: their name alone", function()
	local raid, ml = Raid(2, { { name = "Odo", class = "ROGUE" } }, nil, { regional = true })
	local odo = raid.others[1]
	ml.ns.Set("lootCouncilRun", false)
	Forge(raid, { playerName = "Odo" }, 1, "U", odo.guid, "1")
	raid:SetMasterLoot(nil)
	ml:Zone(MOLTEN_CORE)
	raid:Advance(3)
	eq(Warning(ml).text, "Turn it on, with Odo as master looter?")
	Warning(ml).turnOn:Click()
	eq(ml.lootMethodCalls[1].name, "Odo")
	eq(ml.ns.LootSession.MasterLooter(), odo.guid)
end)

councilTest("the warning follows who you are: made leader, an assistant gets Turn on, a raider is warned", function()
	local raid, ml, council, raider = Raid(3, nil, nil, { regional = true })
	raid:SetAssistants({ COUNCIL })
	raid:SetMasterLoot(nil)
	for _, w in ipairs(raid.worlds) do
		w:Zone(MOLTEN_CORE)
	end
	raid:Advance(3)
	eq(Warning(council).text, "Only the raid leader, Corin Pell, can turn it on.")
	raid:SetLeader(COUNCIL)
	local shown = Warning(council)
	eq(shown.text, "Turn it on, with Corin Pell as master looter?", "now the leader")
	ok(shown.turnOn:IsShown() and not shown.okay:IsShown())
	ok(not Warning(ml).shown, "no longer leader, nor an assistant")
	raid:SetLeader(RAIDER)
	ok(Warning(raider).shown, "a raider made leader")
end)

councilTest("a closed warning stays closed through what isn't an occasion for it", function()
	local raid, ml, council, raider = Raid(3)
	raid:SetAssistants({ COUNCIL })
	raid:SetMasterLoot(nil)
	ml:Zone(MOLTEN_CORE)
	council:Zone(MOLTEN_CORE)
	raid:Advance(3)
	Warning(ml).notNow:Click()
	Warning(council).okay:Click()
	local function Closed(what)
		ok(not Warning(ml).shown and not Warning(council).shown, what)
	end
	raid:SetAssistants({ COUNCIL, RAIDER })
	raid:Advance(3)
	Closed("someone else made assistant, asking who runs it")
	raider.ns.Set("lootCouncilRun", true)
	raid:Advance(1)
	Closed("someone else runs it too")
	ml.ns.Set("lootCouncilRun", false)
	raid:Advance(1)
	Closed("Run the loot council off, still run by another")
	ml.ns.Set("lootCouncilRun", true)
	raid:Advance(1)
	Closed("and on again")
	for _, w in ipairs({ ml, council }) do
		w.ns.Fire("LOOT_COUNCIL_CHANGED", "session")
	end
	Closed("a change of session")
	raid:SetLeader(ML)
	Closed("the leader said again")
end)

councilTest("BiS and Upgrade: four answers in a raider's window; the board: BiS, Upgrade, OS, Pass, rolled", function()
	local raid, ml, council, raider = Raid()
	local L = raider.ns.L
	Loot(raid, ml, { BOOTS })
	local row = Row(raider, 1)
	for _, answer in ipairs({ "bis", "upgrade", "os", "pass" }) do
		ok(row.frame[answer]:IsShown(), answer)
	end
	same({ row.frame.bis.text:GetText(), row.frame.upgrade.text:GetText() }, { "BiS", "Upgrade" })
	same({ row.frame.bis.tooltip, row.frame.upgrade.tooltip }, { L.LC_BIS_TIP, L.LC_UPGRADE_TIP })
	eq(row.frame.pass.tooltip, nil)
	-- Side by side over the note, none over another, the note as wide as the four.
	local edge = 0
	for _, answer in ipairs({ "pass", "os", "upgrade", "bis" }) do
		local _, _, _, x = row.frame[answer]:GetPoint()
		ok(-x >= edge + 4, answer .. " clear of the one right of it")
		edge = -x + row.frame[answer]:GetWidth()
	end
	eq(row.frame.note:GetWidth(), edge - 4)
	row.frame.upgrade:Click()
	ok(row.frame.upgrade.active and not row.frame.bis.active, "lit at once")
	Answer(raider, 1, "bis", "best in slot")
	local picked = Row(raider, 1)
	ok(picked.bis and not picked.upgrade and not picked.os and not picked.pass, "changed before Submit: BiS alone")
	Answer(council, 1, "upgrade")
	Answer(ml, 1, "os")
	raid:Advance(5)
	local shown = Board(ml, 1)
	local order = {}
	for _, each in ipairs(shown.raiders) do
		order[#order + 1] = each.answer
		ok(tonumber(each.roll), each.answer .. " rolled")
	end
	same(order, { "BiS", "Upgrade", "OS" })
	ok(shown.items[1].detail:find("1 BiS  ·  1 Upgrade  ·  1 OS", 1, true), shown.items[1].detail)
	eq(Raider(shown, "Wren").note, "best in slot")
	Award(ml, 1, RAIDER)
	raid:Advance(3)
	local line = Board(ml, 1).items[1].detail
	ok(line:find("Wren", 1, true) and not line:find("BiS", 1, true), "awarded: the winner where the counts were")
	same(Logged(ml), { BOOTS .. " Wren bis" }, "the log has which need")
end)

councilTest("older versions: their Need shows as Need, after Upgrade; to them BiS and Upgrade are a Need", function()
	local raid, ml, council, raider = Raid(3, { { name = "Odo", class = "ROGUE" } })
	local odo = raid.others[1]
	Tick(ml, COUNCIL)
	Loot(raid, ml, { BOOTS })
	Answer(raider, 1, "bis", "mine")
	Answer(council, 1, "os")
	raid:Advance(3)
	-- What an older version reads: N, the gear and the note; which need comes after, in a field it doesn't know.
	local fields = {}
	for field in (Last(raider, "R") .. "\t"):gmatch("(.-)\t") do
		fields[#fields + 1] = field
	end
	same({ fields[6], fields[9], fields[10] }, { "N", "mine", "B" })
	-- An older version's Need: nothing after the note.
	Forge(raid, { playerName = "Odo" }, 1, "R", odo.guid, Session(ml).id, 1, "N", "", "", "need it")
	raid:Advance(3)
	local shown = Board(ml, 1)
	local order = {}
	for _, each in ipairs(shown.raiders) do
		order[#order + 1] = each.answer
	end
	same(order, { "BiS", "Need", "OS", "No answer" })
	ok(tonumber(Raider(shown, "Odo").roll), "rolled, as a need")
	ok(shown.items[1].detail:find("1 BiS  ·  1 Need  ·  1 OS", 1, true), shown.items[1].detail)
	-- An older master looter relays Wren's answer (a Sync) as a Need: the council keeps her BiS.
	eq(Session(council).items[1].answers[RAIDER].answer, "bis")
	Forge(raid, ml, 1, "W", ML, Session(ml).id, 1, RAIDER, "N", "50", "", "", "mine")
	eq(Session(council).items[1].answers[RAIDER].answer, "bis")
	eq(Session(council).items[1].answers[RAIDER].roll, 50)
end)
