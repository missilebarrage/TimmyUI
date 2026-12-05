-- Quests: auto accept, auto complete, auto share.

local function On(options)
	local sv = {}
	for _, key in ipairs(options) do
		sv[key] = true
	end
	return load(nil, sv)
end

test("quests: everything off by default", function()
	local w, ns = load()
	eq(ns.db.questAccept, false)
	eq(ns.db.questComplete, false)
	eq(ns.db.questShare, false)
	w:Dialog("QUEST_DETAIL", { questID = 100 })
	w:Dialog("QUEST_PROGRESS", { completable = true })
	w:Dialog("QUEST_COMPLETE", { choices = 0 })
	w:Dialog("GOSSIP_SHOW", { available = { { questID = 101 } }, active = { { questID = 102, isComplete = true } } })
	w.group = "party"
	w.questLog[103] = { index = 3 }
	w:Fire("QUEST_ACCEPTED", 103)
	w:Advance(5)
	same(w:CallNames(), {})
end)

test("auto accept: takes the offered quest a frame later", function()
	local w = On({ "questAccept" })
	w:Dialog("QUEST_DETAIL", { questID = 100 })
	same(w:CallNames(), {}, "not at once")
	w:Advance(0.05)
	same(w:CallNames(), { "AcceptQuest()" })
end)

test("auto accept: not when another addon answered first, nor while Shift is held", function()
	local w = On({ "questAccept" })
	w:Dialog("QUEST_DETAIL", { questID = 100 })
	w:CloseDialogs() -- RestedXP accepted it in the same frame
	w:Advance(0.05)
	same(w:CallNames(), {})
	w.shift = true
	w:Dialog("QUEST_DETAIL", { questID = 100 })
	w:Advance(0.05)
	same(w:CallNames(), {})
end)

test("auto accept: picks new quests from gossip and quest lists, never in a loop", function()
	local w = On({ "questAccept" })
	w:Dialog("GOSSIP_SHOW", { available = { { questID = 101 }, { questID = 104 } } })
	w:Advance(0.05)
	same(w:CallNames(), { "C_GossipInfo.SelectAvailableQuest(101)" })
	w:Dialog("GOSSIP_SHOW", { available = { { questID = 101 }, { questID = 104 } } })
	w:Advance(0.05)
	same(
		w:CallNames(),
		{ "C_GossipInfo.SelectAvailableQuest(101)", "C_GossipInfo.SelectAvailableQuest(104)" },
		"the game didn't take 101 (log full?): not picked again at once"
	)
	w.calls = {}
	w:Dialog("QUEST_GREETING", { available = { { questID = 105 } } })
	w:Advance(0.05)
	same(w:CallNames(), { "SelectAvailableQuest(1)" })
end)

test("auto complete: hands in finished quests", function()
	local w = On({ "questComplete" })
	w:Dialog("QUEST_PROGRESS", { completable = true })
	w:Advance(0.05)
	w:Dialog("QUEST_COMPLETE", { choices = 0 })
	w:Advance(0.05)
	w:Dialog("QUEST_COMPLETE", { choices = 1 })
	w:Advance(0.05)
	same(w:CallNames(), { "CompleteQuest()", "GetQuestReward(0)", "GetQuestReward(1)" })
end)

test("auto complete: leaves reward choices, money and unfinished quests to you", function()
	local w = On({ "questComplete" })
	w:Dialog("QUEST_PROGRESS", { completable = false })
	w:Advance(0.05)
	w:Dialog("QUEST_PROGRESS", { completable = true, money = 500 })
	w:Advance(0.05)
	w:Dialog("QUEST_COMPLETE", { choices = 3 })
	w:Advance(0.05)
	w:Dialog("QUEST_COMPLETE", { choices = 1, money = 100 })
	w:Advance(0.05)
	same(w:CallNames(), {})
end)

test("auto complete: picks finished quests from gossip and quest lists first", function()
	local w = On({ "questComplete", "questAccept" })
	w:Dialog("GOSSIP_SHOW", {
		available = { { questID = 101 } },
		active = { { questID = 102, isComplete = false }, { questID = 103, isComplete = true } },
	})
	w:Advance(0.05)
	same(w:CallNames(), { "C_GossipInfo.SelectActiveQuest(103)" })
	w.calls = {}
	w:Dialog("QUEST_GREETING", { active = { { questID = 106, isComplete = true } }, available = { { questID = 107 } } })
	w:Advance(0.05)
	same(w:CallNames(), { "SelectActiveQuest(1)" })
end)

test("auto share: shares accepted quests with the party, one at a time", function()
	local w = On({ "questShare" })
	w.group = "party"
	w.questLog[200] = { index = 4 }
	w.questLog[201] = { index = 5 }
	w:Fire("QUEST_ACCEPTED", 200)
	w:Fire("QUEST_ACCEPTED", 201)
	same(w:CallNames(), {}, "after a moment")
	w:Advance(1.05)
	same(w:CallNames(), { "C_QuestLog.SetSelectedQuest(200)", "QuestLogPushQuest(4)" })
	w:Advance(2)
	same(w:CallNames(), {
		"C_QuestLog.SetSelectedQuest(200)",
		"QuestLogPushQuest(4)",
		"C_QuestLog.SetSelectedQuest(201)",
		"QuestLogPushQuest(5)",
	}, "the next one after the party could answer")
end)

test("auto share: not alone, not in raids, not unshareable quests, not back to who shared it", function()
	local w = On({ "questShare", "questAccept" })
	w.questLog[200] = { index = 4 }
	w:Fire("QUEST_ACCEPTED", 200)
	w.group = "raid"
	w:Fire("QUEST_ACCEPTED", 200)
	w.group = "party"
	w.questLog[201] = { index = 5, pushable = false }
	w:Fire("QUEST_ACCEPTED", 201)
	w:Advance(3)
	same(w:CallNames(), {})
	w:Dialog("QUEST_DETAIL", { questID = 202, giver = "Player-4372-00000099" })
	w:Advance(0.05)
	w.questLog[202] = { index = 6 }
	w:Fire("QUEST_ACCEPTED", 202)
	w:Advance(3)
	same(w:CallNames(), { "AcceptQuest()" }, "accepted, not shared back")
end)

test("auto share: stops for the session when the game blocks it", function()
	local w, ns = On({ "questShare" })
	w.group = "party"
	w.questLog[200] = { index = 4 }
	w:Fire("ADDON_ACTION_BLOCKED", "TimmyUI", "QuestLogPushQuest()")
	ok(w.printed[#w.printed]:find("blocked quest sharing", 1, true), "says so")
	w:Fire("QUEST_ACCEPTED", 200)
	w:Advance(3)
	same(w:CallNames(), {})
	eq(ns.db.questShare, true, "the setting itself stays")
end)

test("quests: the Quests page has the three switches", function()
	local w = load()
	for _, key in ipairs({ "questAccept", "questComplete", "questShare" }) do
		eq(Option(w, "quests", key).kind, "toggle", key)
	end
end)
