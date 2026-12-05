-- Quests: accept, complete and share quests for you. Each is off until switched on (/timmy >
-- Quests). Hold Shift while talking to an NPC to answer it yourself.
--
-- * Auto accept: takes quests offered by NPCs and shared by party members.
-- * Auto complete: hands in finished quests. A reward choice of two or more, or a quest that
--   costs money, is left to you.
-- * Auto share: shares each quest you accept with your party (not in raids), one at a time,
--   but not a quest a party member just shared with you.
--
-- Every step waits one frame and only goes ahead if the dialog is still open, so another addon
-- that answered first (RestedXP, TimmyTools, Quest Together) isn't doubled. A quest the game
-- won't take (bags full, say) isn't picked again for a while, so nothing loops.
local _, ns = ...
local L = ns.L

local Quests = {}
ns.Quests = Quests

local RETRY_SECONDS = 10
local SHARE_DELAY = 1 -- after accepting, before sharing
local SHARE_GAP = 2 -- between two shares (members answer one at a time)

local picked = {} -- list entry -> GetTime() it was last picked
local sharedWithYou = {} -- quest ID -> true for quests a party member shared
local shareQueue = {}
local sharing = false
local shareBlocked = false

local function Secret(value)
	return issecretvalue ~= nil and issecretvalue(value)
end

local function ValidID(id)
	return type(id) == "number" and not Secret(id) and id > 0 and id == math.floor(id)
end

local function Paused()
	return IsShiftKeyDown()
end

local function Visible(frame)
	return frame ~= nil and frame:IsVisible()
end

local function Later(fn)
	C_Timer.After(0, fn)
end

-- Picks a list entry unless it was picked moments ago (the game didn't take it).
local function Pick(key, choose, ...)
	local last = picked[key]
	if last and GetTime() - last < RETRY_SECONDS then
		return false
	end
	picked[key] = GetTime()
	choose(...)
	return true
end

------------------------------------------------------------------------------
-- NPC dialogs

-- Gossip: finished quests first, then new ones.
local function OnGossipShow()
	if Paused() then
		return
	end
	Later(function()
		if not Visible(GossipFrame) then
			return
		end
		if ns.db.questComplete then
			for _, quest in ipairs(C_GossipInfo.GetActiveQuests() or {}) do
				if quest.isComplete and ValidID(quest.questID) then
					if Pick("active" .. quest.questID, C_GossipInfo.SelectActiveQuest, quest.questID) then
						return
					end
				end
			end
		end
		if ns.db.questAccept then
			for _, quest in ipairs(C_GossipInfo.GetAvailableQuests() or {}) do
				if
					ValidID(quest.questID)
					and Pick("new" .. quest.questID, C_GossipInfo.SelectAvailableQuest, quest.questID)
				then
					return
				end
			end
		end
	end)
end

-- A quest list without gossip (QuestFrameGreetingPanel).
local function OnQuestGreeting()
	if Paused() then
		return
	end
	Later(function()
		if not Visible(QuestFrameGreetingPanel) then
			return
		end
		if ns.db.questComplete then
			for i = 1, GetNumActiveQuests() do
				local _, isComplete = GetActiveTitle(i)
				local id = GetActiveQuestID(i)
				if isComplete and ValidID(id) and Pick("active" .. id, SelectActiveQuest, i) then
					return
				end
			end
		end
		if ns.db.questAccept then
			for i = 1, GetNumAvailableQuests() do
				local id = select(5, GetAvailableQuestInfo(i))
				if Pick("new" .. (ValidID(id) and id or ("slot" .. i)), SelectAvailableQuest, i) then
					return
				end
			end
		end
	end)
end

-- Remembers quests offered by a party member (they aren't shared back).
local function NoteSharer()
	local guid = UnitGUID("questnpc")
	local id = GetQuestID()
	if type(guid) == "string" and not Secret(guid) and guid:find("^Player%-") and guid ~= UnitGUID("player") then
		if ValidID(id) then
			sharedWithYou[id] = true
		end
	end
end

local function OnQuestDetail()
	NoteSharer()
	if not ns.db.questAccept or Paused() then
		return
	end
	Later(function()
		if Visible(QuestFrameDetailPanel) then
			AcceptQuest()
		end
	end)
end

local function OnQuestProgress()
	if not ns.db.questComplete or Paused() then
		return
	end
	Later(function()
		if not Visible(QuestFrameProgressPanel) or not IsQuestCompletable() then
			return
		end
		if (GetQuestMoneyToGet() or 0) > 0 then
			return -- costs money: your call
		end
		CompleteQuest()
	end)
end

local function OnQuestComplete()
	if not ns.db.questComplete or Paused() then
		return
	end
	Later(function()
		if not Visible(QuestFrameRewardPanel) then
			return
		end
		local choices = GetNumQuestChoices()
		if choices > 1 or (GetQuestMoneyToGet() or 0) > 0 then
			return -- a reward to choose, or money to pay: your call
		end
		GetQuestReward(choices == 1 and 1 or 0)
	end)
end

------------------------------------------------------------------------------
-- Sharing

local function ShareNext()
	if shareBlocked or not ns.db.questShare or not IsInGroup() or IsInRaid() then
		wipe(shareQueue)
		sharing = false
		return
	end
	local questID = table.remove(shareQueue, 1)
	if not questID then
		sharing = false
		return
	end
	local index = C_QuestLog.GetLogIndexForQuestID(questID)
	if index and C_QuestLog.IsPushableQuest(questID) then
		C_QuestLog.SetSelectedQuest(questID)
		QuestLogPushQuest(index)
	end
	C_Timer.After(SHARE_GAP, ShareNext)
end

local function OnQuestAccepted(questID)
	if not ns.db.questShare or shareBlocked or not ValidID(questID) then
		return
	end
	if sharedWithYou[questID] then
		sharedWithYou[questID] = nil
		return
	end
	if not IsInGroup() or IsInRaid() then
		return
	end
	shareQueue[#shareQueue + 1] = questID
	if not sharing then
		sharing = true
		C_Timer.After(SHARE_DELAY, ShareNext)
	end
end

-- The game refused one of this addon's calls: stop that part for the session and say so.
local function OnBlocked(addon, func)
	if Secret(addon) or addon ~= ns.ADDON or Secret(func) or type(func) ~= "string" then
		return
	end
	if func:find("QuestLogPushQuest", 1, true) and not shareBlocked then
		shareBlocked = true
		wipe(shareQueue)
		ns.Print(L.QUEST_SHARE_BLOCKED)
	end
end

function Quests.Init()
	ns.RegisterEvent("GOSSIP_SHOW", OnGossipShow)
	ns.RegisterEvent("QUEST_GREETING", OnQuestGreeting)
	ns.RegisterEvent("QUEST_DETAIL", OnQuestDetail)
	ns.RegisterEvent("QUEST_PROGRESS", OnQuestProgress)
	ns.RegisterEvent("QUEST_COMPLETE", OnQuestComplete)
	ns.RegisterEvent("QUEST_ACCEPTED", OnQuestAccepted)
	ns.RegisterEvent("ADDON_ACTION_BLOCKED", OnBlocked)
	ns.RegisterEvent("ADDON_ACTION_FORBIDDEN", OnBlocked)
end
