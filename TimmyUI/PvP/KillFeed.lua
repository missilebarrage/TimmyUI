-- The kill feed: a frame of its own listing your killing blows on other players as
-- "[class icon] You [crossed swords] Victim", names in their class colours. The oldest kill
-- is at the top and each new one goes right below the last; each line fades like any other
-- message. Off until switched on (/timmy > PvP).
--
-- The combat log is closed to addons on this client. PARTY_KILL(attackerGUID, targetGUID)
-- reports every killing blow by you or your group. Its GUIDs are only hidden for victims
-- that aren't player-controlled (NPCs in restricted content), so player kills stay readable,
-- battlegrounds included. Your pet's killing blows count as yours.
local _, ns = ...
local L = ns.L
local Feed = ns.Feed

local KillFeed = {}
ns.KillFeed = KillFeed

local SWORDS = "pvptalents-warmode-swords" -- War Mode's crossed swords, 46 x 43
local LINES = 3 -- the mover shows room for this many

local frame, stack

local function Secret(value)
	return issecretvalue ~= nil and issecretvalue(value)
end

local function IsPlayerGUID(guid)
	if C_PlayerInfo and C_PlayerInfo.GUIDIsPlayer then
		local ok, isPlayer = pcall(C_PlayerInfo.GUIDIsPlayer, guid)
		if ok and not Secret(isPlayer) then
			return isPlayer == true
		end
	end
	return guid:match("^Player%-") ~= nil
end

local function ClassIcon(class)
	if type(class) ~= "string" or class == "" then
		return ""
	end
	local size = ns.db.fontSize
	return CreateAtlasMarkup("classicon-" .. class:lower(), size, size) .. " "
end

-- The line for one kill: the killer's class icon and name, the swords, the victim's name.
function KillFeed.Text(killer, killerClass, victim, victimClass)
	local size = ns.db.fontSize
	local swords = CreateAtlasMarkup(SWORDS, math.floor(size * 46 / 43 + 0.5), size)
	local killerPart = ClassIcon(killerClass) .. ns.ClassColored(killer, killerClass)
	return killerPart .. " " .. swords .. " " .. ns.ClassColored(victim, victimClass)
end

local function Player()
	local _, class = UnitClass("player")
	return UnitName("player"), class
end

local function Show(victim, victimClass)
	if not stack then
		return
	end
	local name, class = Player()
	stack:Show({ text = KillFeed.Text(name, class, victim, victimClass), r = 1, g = 1, b = 1 })
end

local function OnKill(attackerGUID, targetGUID)
	if not ns.db.killFeed then
		return
	end
	if Secret(attackerGUID) or Secret(targetGUID) or type(attackerGUID) ~= "string" or type(targetGUID) ~= "string" then
		return -- an NPC in restricted content: not a player kill
	end
	if attackerGUID ~= UnitGUID("player") and attackerGUID ~= UnitGUID("pet") then
		return
	end
	if not IsPlayerGUID(targetGUID) then
		return
	end
	local _, victimClass, _, _, _, victim = GetPlayerInfoByGUID(targetGUID)
	if type(victim) ~= "string" or victim == "" or Secret(victim) then
		return
	end
	Show(victim, not Secret(victimClass) and victimClass or nil)
end

-- Sample kills, for the Test button and /stf test.
function KillFeed.Test()
	if not ns.db.killFeed then
		return
	end
	for _, sample in ipairs(L.SAMPLE_KILLS) do
		Show(sample[1], sample[2])
	end
end

-- The lines on screen, oldest (top) first.
function KillFeed.Lines()
	local out = {}
	local newestFirst = stack and stack:Messages() or {}
	for i = #newestFirst, 1, -1 do
		out[#out + 1] = newestFirst[i]
	end
	return out
end

function KillFeed.Frame()
	return frame
end

function KillFeed.ResetPosition()
	Feed.ResetFramePosition(frame, "killX", "killY")
end

-- The mover's box: room for a few lines below the frame's top, two of them samples.
local function MoverLayout(box)
	local height = Feed.LineHeight()
	box:SetSize(Feed.WIDTH, LINES * height + 4)
	box:ClearAllPoints()
	box:SetPoint("TOP", frame, "TOP", 0, 2)
	local name, class = Player()
	for i, row in ipairs(box.rows) do
		local sample = L.SAMPLE_KILLS[i]
		row:ClearAllPoints()
		row:SetSize(Feed.WIDTH, height)
		row:SetPoint("TOP", frame, "TOP", 0, -(i - 1) * height)
		Feed.FillRow(row, row.text, row.icon, {
			text = KillFeed.Text(name, class, sample[1], sample[2]),
			r = 1,
			g = 1,
			b = 1,
		})
	end
end

function KillFeed.Init()
	frame = CreateFrame("Frame", "TimmyUIKillFeed", UIParent)
	frame:SetFrameStrata("HIGH")
	frame:SetSize(Feed.WIDTH, 1)
	frame:SetMovable(true)
	frame:SetClampedToScreen(true)
	frame:SetDontSavePosition(true)
	Feed.PlaceFrame(frame, "killX", "killY")
	frame:SetShown(ns.db.killFeed)
	stack = Feed.NewStack(frame, "TOP", {
		up = function()
			return false
		end,
		newestNearest = false,
	})

	local box = ns.Mover.Add({
		target = frame,
		label = L.KILL_FEED,
		xKey = "killX",
		yKey = "killY",
		layout = MoverLayout,
		enabled = function()
			return ns.db.killFeed
		end,
	})
	box.rows = { ns.Mover.SampleRow(box), ns.Mover.SampleRow(box) }
	ns.Mover.Update()

	ns.RegisterEvent("PARTY_KILL", OnKill)
	ns.On("SETTING_CHANGED", function(key)
		if key == "killFeed" then
			frame:SetShown(ns.db.killFeed)
		elseif key == "killX" or key == "killY" then
			Feed.PlaceFrame(frame, "killX", "killY")
		elseif key == "fontSize" or key == "outline" or key == "font" then
			stack:Layout()
		end
	end)
end
