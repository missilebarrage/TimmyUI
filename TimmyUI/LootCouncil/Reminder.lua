-- Loot council, a reminder: the first time in a play session (since logging in) that you are in a raid
-- instance as the raid's leader, or as its master looter, a small window asks whether to run the loot council:
-- Run the loot council's switch, as on the settings page. Once a play session: a /reload or another raid
-- doesn't ask again; becoming the leader or the master looter inside the raid does, if it hasn't yet.
local _, ns = ...
local L = ns.L
local Popover = ns.Popover
local Widgets = ns.Widgets
local Session = ns.LootSession

local Reminder = {}
ns.LootReminder = Reminder

local WIDTH = 300
local ROW = 30
local FOOTER = 36 -- under the switch: Done
local SETTLE = 2 -- seconds after a loading screen, for the group's leader and loot method to be known

local popover, fonts, row, toggle, done

-- Whether you're the one to ask: in a raid instance with your raid, its leader or its master looter.
local function Due()
	local inside, kind = IsInInstance()
	if not (inside and kind == "raid" and IsInRaid()) then
		return false
	end
	return UnitIsGroupLeader("player") == true or Session.IsMasterLooter()
end

local function Create()
	fonts = Popover.NewFonts("TimmyUILootReminder")
	popover = Popover.New({
		name = "TimmyUILootReminder",
		title = L.LOOT_COUNCIL,
		fonts = fonts,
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
	popover.frame:SetPoint("TOP", UIParent, "TOP", 0, -200)
end

--- Opens the window: the switch as it is now, the instance's name beside the title.
function Reminder.Show()
	if not popover then
		Create()
	end
	local name = GetInstanceInfo()
	popover.subtitle:SetText(type(name) == "string" and not (issecretvalue and issecretvalue(name)) and name or "")
	toggle:Refresh()
	popover.frame:Show()
	popover.frame:Raise()
end

function Reminder.IsShown()
	return popover ~= nil and popover.frame:IsShown()
end

-- Asks, if you're the one to ask and haven't been this play session (TimmyUIDB.lootCouncilAsked: the GUID
-- of the character asked since logging in).
local function Check()
	local me = ns.LootComm.Me()
	if me and ns.db.lootCouncilAsked ~= me and Due() then
		ns.db.lootCouncilAsked = me
		Reminder.Show()
	end
end

function Reminder.Init()
	ns.RegisterEvent("PLAYER_ENTERING_WORLD", function(login)
		if login then
			ns.db.lootCouncilAsked = nil -- a new play session
		end
		C_Timer.After(SETTLE, Check)
	end)
	ns.RegisterEvent("PARTY_LEADER_CHANGED", Check)
	ns.RegisterEvent("PARTY_LOOT_METHOD_CHANGED", Check)
	-- The switch keeps up with the settings page.
	ns.On("SETTING_CHANGED", function(key)
		if key == "lootCouncilRun" and toggle then
			toggle:Refresh()
		elseif key == "font" and fonts then
			Popover.ApplyFonts(fonts)
		end
	end)
end

--- For tests: { shown, subtitle, on (the switch), toggle, row, done }.
function Reminder.Shown()
	local out = { shown = Reminder.IsShown() }
	if popover then
		out.subtitle, out.on, out.toggle, out.row, out.done = popover.subtitle:GetText(), toggle.on, toggle, row, done
	end
	return out
end
