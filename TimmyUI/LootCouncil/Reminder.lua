-- Loot council reminders for the raid's leaders.
--
-- Running it: the first time in a play session (since logging in) that you are in a raid instance as the
-- raid's leader, or as its master looter, a small window asks whether to run the loot council: Run the loot
-- council's switch, as on the settings page. Once a play session: a /reload or another raid doesn't ask
-- again; becoming the leader or the master looter inside the raid does, if it hasn't yet.
--
-- Master loot: in a raid instance where the loot council is run, the raid's leader and its assistants (not
-- when everyone is one) are warned while master loot is off: as they come in, as the loot method changes, as
-- they become leader or assistant, as someone starts running it, and at the end of a fight once 5 minutes
-- have gone by since the warning last closed. Never during a fight: after it. The leader's warning turns
-- master loot on, with whoever runs the loot council as master looter. Who runs it: you (Run the loot council
-- on); else a raid member whose TimmyUI says so; else the master looter of the session you follow, unless
-- their TimmyUI said it stopped (an older TimmyUI says nothing).
--
-- Message U, between the group's TimmyUIs: "1" mine runs the loot council (as I join the group, log in, or
-- switch it on), "0" it stopped (after a "1"), "?" who runs it (as one becomes leader or assistant): those
-- who run it answer, a moment later, once for all who asked meanwhile.
local _, ns = ...
if not (ns.LootComm and ns.LootSession) then
	return -- their files didn't load (an update installed while the game ran): chat says to restart
end
local L = ns.L
local Popover = ns.Popover
local Widgets = ns.Widgets
local Comm = ns.LootComm
local Session = ns.LootSession
local Plain = Comm.Plain

local Reminder = {}
ns.LootReminder = Reminder

local WIDTH = 300
local ROW = 30
local FOOTER = 36 -- under the switch or the text: the buttons
local SETTLE = 2 -- seconds after a loading screen, for the group's leader and loot method to be known
local TOP = -200 -- where the windows open, under the top of the screen
local WARNING_WIDTH = 320
local LINE = 32 -- the warning's text: room for two lines, for a long name
local AGAIN = 5 * 60 -- seconds after the warning closed before the end of a fight brings it back
local ANSWER = 2 -- seconds before saying you run the loot council to those who asked, for the next ones too
local SAY_LATER = 3 -- seconds after logging in or a /reload before saying you run it

local fonts
local popover, row, toggle, done -- running it
local warning, line, turnOn, notNow, okay -- master loot
local runners = {} -- [GUID] = true: their TimmyUI runs the loot council; false: it stopped
local said = false -- you told the group you run it
local answering = false -- telling those who asked is due
local wasInGroup, wasRunning, wasOfficer = false, false, false
local pending = false -- the warning waits for the end of a fight
local closedAt -- GetTime() the warning last closed
local moved = false -- the warning was dragged: it opens where it was put

local function Fonts()
	fonts = fonts or Popover.NewFonts("TimmyUILootReminder")
	return fonts
end

local function InRaidInstance()
	local inside, kind = IsInInstance()
	return inside and kind == "raid" and IsInRaid()
end

local function InstanceName()
	local name = GetInstanceInfo()
	return type(name) == "string" and not (issecretvalue and issecretvalue(name)) and name or ""
end

------------------------------------------------------------------------------
-- Running it

-- Whether you're the one to ask: in a raid instance with your raid, its leader or its master looter.
local function Due()
	return InRaidInstance() and (UnitIsGroupLeader("player") == true or Session.IsMasterLooter())
end

local function Create()
	popover = Popover.New({
		name = "TimmyUILootReminder",
		title = L.LOOT_COUNCIL,
		fonts = Fonts(),
		wheelStep = function()
			return ROW
		end,
	})
	-- Run the loot council and its switch, as on the settings page; a click on its name flips it too.
	row = CreateFrame("Frame", nil, popover.list)
	row:SetSize(WIDTH, ROW)
	row:SetPoint("TOPLEFT", popover.list, "TOPLEFT", 0, 0)
	row:EnableMouse(true)
	row.label = Popover.Text(row, fonts.body)
	row.label:SetPoint("LEFT", row, "LEFT", 2, 0)
	row.label:SetText(L.OPTION_LC_RUN)
	toggle = Widgets.Toggle(row, function()
		return ns.db.lootCouncilRun
	end, function(on)
		ns.Set("lootCouncilRun", on)
	end)
	toggle:SetPoint("RIGHT", row, "RIGHT", -2, 0)
	row:SetScript("OnMouseUp", function()
		toggle:SetValue(not toggle.on)
	end)
	row:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
		GameTooltip:SetText(L.OPTION_LC_RUN, 1, 1, 1)
		GameTooltip:AddLine(L.OPTION_LC_RUN_TOOLTIP, nil, nil, nil, true)
		GameTooltip:Show()
	end)
	row:SetScript("OnLeave", GameTooltip_Hide)
	done = Popover.Button(popover.frame, L.LC_DONE, 90, 24, fonts.body)
	done:SetPoint("BOTTOMRIGHT", popover.frame, "BOTTOMRIGHT", -Popover.PAD, 12)
	done:SetScript("OnClick", function()
		popover.frame:Hide()
	end)
	popover:Size(WIDTH, ROW, ROW)
	popover.frame:SetHeight(popover.frame:GetHeight() + FOOTER)
	popover:Window()
	popover.frame:SetPoint("TOP", UIParent, "TOP", 0, TOP)
end

--- Opens the window: the switch as it is now, the instance's name beside the title.
function Reminder.Show()
	if not popover then
		Create()
	end
	popover.subtitle:SetText(InstanceName())
	toggle:Refresh()
	popover.frame:Show()
	popover.frame:Raise()
end

function Reminder.IsShown()
	return popover ~= nil and popover.frame:IsShown()
end

-- Asks, if you're the one to ask and haven't been this play session (TimmyUIDB.lootCouncilAsked: the GUID
-- of the character asked since logging in).
local function AskRun()
	local me = Comm.Me()
	if me and ns.db.lootCouncilAsked ~= me and Due() then
		ns.db.lootCouncilAsked = me
		Reminder.Show()
	end
end

------------------------------------------------------------------------------
-- Master loot

-- Whether master loot is on (or the game doesn't say: nothing to warn about).
local function MasterLootOn()
	if not (C_PartyInfo and C_PartyInfo.GetLootMethod) then
		return true
	end
	local method = Plain(C_PartyInfo.GetLootMethod(), "number")
	local master = Enum and Enum.LootMethod and Enum.LootMethod.Masterlooter or 2
	return method == nil or method == master
end

-- Whether you're one to warn: the raid's leader, or one of its assistants (unless everyone is one).
local function Officer()
	if UnitIsGroupLeader("player") == true then
		return true
	end
	if IsEveryoneAssistant and IsEveryoneAssistant() == true then
		return false
	end
	return UnitIsGroupAssistant ~= nil and UnitIsGroupAssistant("player") == true
end

--- Who runs the loot council in your group, a GUID, or nil: you, with Run the loot council on; else a member
--- whose TimmyUI says it does (the leader first); else the master looter of the session you follow, unless
--- their TimmyUI said it stopped.
function Reminder.Runner()
	local me = Comm.Me()
	if ns.db.lootCouncilRun and me then
		return me
	end
	local found
	for guid, on in pairs(runners) do
		local member = on and Comm.Member(guid)
		if member then
			if UnitIsGroupLeader(member.unit) == true then
				return guid
			end
			if not found or guid < found then
				found = guid
			end
		end
	end
	if found then
		return found
	end
	local session = Session.Live()
	if session and session.ml ~= me and runners[session.ml] ~= false and Comm.Member(session.ml) then
		return session.ml
	end
	return nil
end

-- Whether to warn: you the raid's leader or an assistant in a raid instance, the loot council run in your
-- raid, master loot off.
local function WarningDue()
	return ns.db.lootCouncilMasterWarn
		and InRaidInstance()
		and Officer()
		and not MasterLootOn()
		and Reminder.Runner() ~= nil
end

local function LeaderName()
	for _, member in ipairs(Comm.Members()) do
		if UnitIsGroupLeader(member.unit) == true then
			return member.name
		end
	end
	return nil
end

-- `unit`'s name as the game's own Loot Method menu gives it for master loot: "First Surname" on Forever.
local function LooterName(unit)
	local name, second = UnitName(unit)
	name, second = Plain(name, "string"), Plain(second, "string")
	if not (name and second and second ~= "") then
		return name
	end
	local separators = Constants and Constants.CharacterNameSeparatorConsts or {}
	if Comm.Regional() then
		return name .. (separators.CHARACTERNAME_SURNAME_SEPARATOR or " ") .. second
	end
	return name .. (separators.CHARACTERNAME_REALMNAME_SEPARATOR or "-") .. second
end

-- Master loot, with whoever runs the loot council as master looter; the game may refuse (in a fight).
local function TurnOn()
	local runner = Reminder.Runner()
	local unit = runner == Comm.Me() and "player" or (Comm.Member(runner) or {}).unit
	local name = unit and LooterName(unit)
	local master = Enum and Enum.LootMethod and Enum.LootMethod.Masterlooter
	local ok, set
	if name and master and C_PartyInfo and C_PartyInfo.SetLootMethod then
		ok, set = pcall(C_PartyInfo.SetLootMethod, master, name)
	end
	if ok and set ~= false then
		warning.frame:Hide()
	else
		ns.Print(L.LC_MASTER_FAILED)
	end
end

local function CreateWarning()
	warning = Popover.New({
		name = "TimmyUILootMasterWarning",
		title = L.LC_MASTER_OFF,
		fonts = Fonts(),
		wheelStep = function()
			return LINE
		end,
	})
	line = Popover.Text(warning.list, fonts.body)
	line:SetWordWrap(true)
	line:SetJustifyV("MIDDLE")
	line:SetSize(WARNING_WIDTH - 4, LINE)
	line:SetPoint("TOPLEFT", warning.list, "TOPLEFT", 2, 0)
	turnOn = Popover.Button(warning.frame, L.LC_TURN_ON, 90, 24, fonts.body)
	turnOn:SetPoint("BOTTOMRIGHT", warning.frame, "BOTTOMRIGHT", -Popover.PAD, 12)
	turnOn:SetScript("OnClick", TurnOn)
	notNow = Popover.Button(warning.frame, L.LC_NOT_NOW, 90, 24, fonts.body)
	notNow:SetPoint("RIGHT", turnOn, "LEFT", -8, 0)
	okay = Popover.Button(warning.frame, L.LC_OK, 90, 24, fonts.body)
	okay:SetPoint("BOTTOMRIGHT", warning.frame, "BOTTOMRIGHT", -Popover.PAD, 12)
	for _, button in ipairs({ notNow, okay }) do
		button:SetScript("OnClick", function()
			warning.frame:Hide()
		end)
	end
	warning:Size(WARNING_WIDTH, LINE, LINE)
	warning.frame:SetHeight(warning.frame:GetHeight() + FOOTER)
	warning:Window()
	warning.frame:HookScript("OnDragStop", function()
		moved = true
	end)
	warning.frame:HookScript("OnHide", function()
		closedAt = GetTime()
	end)
end

-- The warning's text and buttons for who you are: the leader turns master loot on, an assistant is told who
-- can.
local function Fill()
	local leader = UnitIsGroupLeader("player") == true
	if leader then
		local runner = Reminder.Runner()
		local who = runner == Comm.Me() and L.LC_YOU or (Comm.Member(runner) or {}).name or "?"
		line:SetText(L.LC_MASTER_ASK:format(who))
	else
		local name = LeaderName()
		line:SetText(name and L.LC_MASTER_TELL:format(name) or L.LC_MASTER_TELL_ANY)
	end
	turnOn:SetShown(leader)
	notNow:SetShown(leader)
	okay:SetShown(not leader)
	warning.subtitle:SetText(InstanceName())
end

--- Opens the master loot warning, under the run-it window when that's open.
function Reminder.ShowWarning()
	if not warning then
		CreateWarning()
	end
	Fill()
	if not moved then
		warning.frame:ClearAllPoints()
		if Reminder.IsShown() then
			warning.frame:SetPoint("TOP", popover.frame, "BOTTOM", 0, -8)
		else
			warning.frame:SetPoint("TOP", UIParent, "TOP", 0, TOP)
		end
	end
	warning.frame:Show()
	warning.frame:Raise()
end

function Reminder.WarningShown()
	return warning ~= nil and warning.frame:IsShown()
end

-- The warning: opened on an occasion (after the fight, during one), kept up to date while open, closed once
-- it's no longer due.
local function Check(occasion)
	if not WarningDue() then
		pending = false
		if Reminder.WarningShown() then
			warning.frame:Hide()
		end
	elseif Reminder.WarningShown() then
		Fill()
	elseif occasion then
		if InCombatLockdown() then
			pending = true
		else
			Reminder.ShowWarning()
		end
	end
end

-- After a change: becoming leader or assistant (asking who runs the loot council) or someone now running it
-- is an occasion for the warning too.
local function Update(occasion)
	local officer = Officer()
	if officer and not wasOfficer then
		Comm.Send("U", "?")
	end
	local running = Reminder.Runner() ~= nil
	occasion = occasion or (officer and not wasOfficer) or (running and not wasRunning)
	wasOfficer, wasRunning = officer, running
	Check(occasion)
end

-- Tells the group whether your TimmyUI runs the loot council: "1", or "0" once it has said "1".
local function Say()
	if not IsInGroup() then
		return
	end
	if ns.db.lootCouncilRun then
		said = true
		Comm.Send("U", "1")
	elseif said then
		said = false
		Comm.Send("U", "0")
	end
end

local function Heard(member, what)
	if what == "?" then
		if ns.db.lootCouncilRun and not answering then
			answering = true
			C_Timer.After(ANSWER, function()
				answering = false
				if ns.db.lootCouncilRun then
					Say()
				end
			end)
		end
	elseif what == "1" or what == "0" then
		runners[member.guid] = what == "1"
		Update(false)
	end
end

------------------------------------------------------------------------------

function Reminder.Init()
	ns.RegisterEvent("PLAYER_ENTERING_WORLD", function(login, reload)
		if login then
			ns.db.lootCouncilAsked = nil -- a new play session
		end
		C_Timer.After(SETTLE, function()
			AskRun()
			Update(true)
		end)
		if (login or reload) and IsInGroup() then
			C_Timer.After(SAY_LATER, Say)
		end
	end)
	ns.RegisterEvent("PARTY_LEADER_CHANGED", function()
		AskRun()
		Update(false)
	end)
	ns.RegisterEvent("PARTY_LOOT_METHOD_CHANGED", function()
		AskRun()
		Update(true)
	end)
	ns.RegisterEvent("GROUP_ROSTER_UPDATE", function()
		local inGroup = IsInGroup()
		if inGroup and not wasInGroup then
			C_Timer.After(1, Say) -- joined: you run it, if you do
		elseif not inGroup then
			said = false
		end
		wasInGroup = inGroup
		for guid in pairs(runners) do
			if not Comm.Member(guid) then
				runners[guid] = nil -- left: they say it again as they come back
			end
		end
		Update(false)
	end)
	ns.RegisterEvent("PLAYER_REGEN_ENABLED", function()
		if pending or not closedAt or GetTime() - closedAt >= AGAIN then
			pending = false
			Check(true)
		end
	end)
	ns.On("LOOT_COUNCIL_CHANGED", function(what)
		if what == "session" then
			Update(false)
		end
	end)
	Comm.On("U", Heard)
	ns.On("SETTING_CHANGED", function(key)
		if key == "lootCouncilRun" then
			if toggle then
				toggle:Refresh() -- the switch keeps up with the settings page
			end
			Say()
			Update(false)
		elseif key == "lootCouncilMasterWarn" then
			Update(true)
		elseif key == "font" and fonts then
			Popover.ApplyFonts(fonts)
		end
	end)
	wasInGroup = IsInGroup()
end

--- For tests: { shown, subtitle, on (the switch), toggle, row, done }.
function Reminder.Shown()
	local out = { shown = Reminder.IsShown() }
	if popover then
		out.subtitle, out.on, out.toggle, out.row, out.done = popover.subtitle:GetText(), toggle.on, toggle, row, done
	end
	return out
end

--- For tests: { shown, title, subtitle, text, turnOn, notNow, okay, frame }.
function Reminder.Warning()
	local out = { shown = Reminder.WarningShown() }
	if warning then
		out.title, out.subtitle, out.text = warning.title:GetText(), warning.subtitle:GetText(), line:GetText()
		out.turnOn, out.notNow, out.okay, out.frame = turnOn, notNow, okay, warning.frame
	end
	return out
end
