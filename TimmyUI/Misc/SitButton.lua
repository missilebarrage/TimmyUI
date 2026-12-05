-- Misc > Sit button at campfires: while you have the "Campfire Nearby" buff, stand still and
-- aren't in combat, a Sit button shows; clicking it is the same as typing /sit. Off until
-- switched on (/timmy > Misc); move it with /tui move or in Edit Mode.
--
-- Sitting by a campfire gives "Welcoming Campfire" for a minute; when it ends, "Camp Benefits"
-- and a buff from each camp feature placed near the fire (Mana Well, Incense Candle...). While
-- that minute runs the button is disabled and counts it down. The game doesn't tell addons
-- which features are near a fire, so its buffs are known once you have sat there: from then
-- on, until you leave that fire, the tooltip lists them.
--
-- Sitting can't be done from addon code, so the button is a secure action button running the
-- /sit macro on your click. The game won't let an addon show or hide such a button in combat:
-- a secure visibility rule ("[combat] hide; show") on its holder hides it for the fight, and
-- this file only shows or hides the button out of combat, when the buff is readable (aura
-- data stays hidden from addons for a moment after combat ends).
local _, ns = ...
local L = ns.L
local Feed = ns.Feed

local SitButton = {}
ns.SitButton = SitButton

local CAMPFIRE_NEARBY = 1283391 -- "The pleasant smoke of a campfire drifts in the air from somewhere nearby."
local WELCOMING = { 1229739, 1289723 } -- a minute of sitting by the fire; Camp Benefits when it ends
local CAMP_BENEFITS = 1229741
-- The camp features' buffs, in the order Camp Benefits lists them: Mana Well, Sharpening Wheel,
-- Enchanted Lute, First Aid Kit, Fish Bowl, Incense Candle, Lodestone, Camp Chair, Faction Banner.
local BENEFITS = { 1230587, 1230172, 1230653, 1230124, 1230098, 1229513, 1230164, 1229519, 1229718 }
local TICK = 0.2 -- seconds between countdown updates
local WIDTH, HEIGHT = 90, 26

local anchor -- placed by sitX/sitY; the mover's box hangs on it
local holder -- secure: hidden in combat by its state driver
local button -- secure: runs /sit
-- The campfire you are at: since when (GetTime), and the buffs it gave you, once it has.
local camp
local ticking = false

local function Secret(value)
	return issecretvalue ~= nil and issecretvalue(value)
end

-- Your aura `id` (nil if you don't have it). Only called while auras are readable.
local function PlayerAura(id)
	local ok, aura = pcall(C_UnitAuras.GetPlayerAuraBySpellID, id)
	if ok and type(aura) == "table" and not Secret(aura) then
		return aura
	end
	return nil
end

local function Number(value)
	if Secret(value) or type(value) ~= "number" then
		return nil
	end
	return value
end

-- Whether you're moving (walking, running, swimming, falling). The game announces each start and
-- stop (PLAYER_STARTED_MOVING, PLAYER_STOPPED_MOVING).
local function Moving()
	local moving = IsPlayerMoving and IsPlayerMoving()
	return not Secret(moving) and moving == true
end

-- Whether you have the Campfire Nearby buff, or nil when the game won't say right now.
function SitButton.AtCampfire()
	if ns.AurasSecret() or not (C_UnitAuras and C_UnitAuras.GetPlayerAuraBySpellID) then
		return nil
	end
	local ok, aura = pcall(C_UnitAuras.GetPlayerAuraBySpellID, CAMPFIRE_NEARBY)
	if not ok or Secret(aura) then
		return nil
	end
	return aura ~= nil
end

-- Seconds left of the minute of sitting by the fire, or nil while you aren't sitting there.
function SitButton.SitLeft()
	for _, id in ipairs(WELCOMING) do
		local aura = PlayerAura(id)
		local expires = aura and Number(aura.expirationTime)
		if expires then
			return math.max(0, expires - GetTime())
		end
	end
	return nil
end

-- The camp features' buffs you have: { name, icon } each.
local function Benefits()
	local list = {}
	for _, id in ipairs(BENEFITS) do
		local aura = PlayerAura(id)
		local name = aura and not Secret(aura.name) and aura.name
		if type(name) == "string" then
			list[#list + 1] = { name = name, icon = not Secret(aura.icon) and aura.icon or nil }
		end
	end
	return list
end

-- Follows the campfire you are at: Camp Benefits gained since you got there are its buffs.
local function FollowCamp(atCampfire)
	if not atCampfire then
		camp = nil -- left it: another fire may give other buffs
		return
	end
	camp = camp or { since = GetTime() }
	local benefits = PlayerAura(CAMP_BENEFITS)
	local expires, duration = benefits and Number(benefits.expirationTime), benefits and Number(benefits.duration)
	if expires and duration and duration > 0 and expires - duration >= camp.since then
		camp.buffs = Benefits()
	end
end

-- The buffs the campfire you are at gave you (nil until you have sat there).
function SitButton.CampBuffs()
	return camp and camp.buffs
end

-- "0:42": minutes and seconds, rounded up (a hair over a whole second doesn't count).
local function Clock(seconds)
	seconds = math.max(0, math.ceil(seconds - 0.001))
	return ("%d:%02d"):format(math.floor(seconds / 60), seconds % 60)
end

local Countdown

local function Update()
	if not button or InCombatLockdown() then
		return -- the holder is hidden in combat; this runs again once it ends
	end
	local atCampfire = SitButton.AtCampfire()
	if atCampfire == nil then
		return -- can't tell yet: keep what shows
	end
	FollowCamp(atCampfire)
	button:SetShown(ns.db.sitButton and atCampfire and not Moving())
	local left = atCampfire and SitButton.SitLeft()
	if left then
		button:Disable()
		button:SetText(Clock(left))
		if not ticking then
			ticking = true
			C_Timer.After(TICK, Countdown)
		end
	else
		button:Enable()
		button:SetText(L.SIT)
	end
end

-- While you sit, the button's countdown goes down; when it ends, the auras change.
function Countdown()
	ticking = false
	if button and button:IsShown() and not InCombatLockdown() then
		local left = SitButton.SitLeft()
		if left then
			button:SetText(Clock(left))
			ticking = true
			C_Timer.After(TICK, Countdown)
		end
	end
end

local function ApplyFont()
	local text = button and button:GetFontString()
	if text then
		ns.Fonts.SetLike(text, GameFontNormal)
	end
end

-- "Sit", then the buffs this campfire gives, when known.
local function ShowTooltip(self)
	GameTooltip:SetOwner(self, "ANCHOR_TOP")
	GameTooltip:SetText(L.SIT)
	for _, buff in ipairs(SitButton.CampBuffs() or {}) do
		local icon = buff.icon and ("|T%s:16:16:0:0:64:64:5:59:5:59|t "):format(buff.icon) or ""
		GameTooltip:AddLine(icon .. buff.name, 1, 1, 1)
	end
	GameTooltip:Show()
end

local function MoverLayout(box)
	box:SetSize(WIDTH, HEIGHT)
	box:ClearAllPoints()
	box:SetPoint("CENTER", anchor, "CENTER", 0, 0)
end

-- Builds the frames (out of combat: secure frames can't be set up during a fight).
local function Build()
	anchor = CreateFrame("Frame", "TimmyUISitAnchor", UIParent)
	anchor:SetSize(WIDTH, HEIGHT)
	anchor:SetMovable(true)
	anchor:SetClampedToScreen(true)
	Feed.PlaceFrame(anchor, "sitX", "sitY")

	holder = CreateFrame("Frame", "TimmyUISitHolder", UIParent, "SecureHandlerStateTemplate")
	holder:SetSize(WIDTH, HEIGHT)
	holder:SetPoint("CENTER", anchor, "CENTER", 0, 0)
	RegisterStateDriver(holder, "visibility", "[combat] hide; show")

	button = CreateFrame("Button", "TimmyUISitButton", holder, "SecureActionButtonTemplate, UIPanelButtonTemplate")
	button:SetSize(WIDTH, HEIGHT)
	button:SetPoint("CENTER", holder, "CENTER", 0, 0)
	button:SetText(L.SIT)
	button:SetAttribute("type", "macro")
	button:SetAttribute("macrotext", "/sit")
	-- Act on the click's release, as buttons do (this client's default for addon buttons is the
	-- key-down half, which a mouse click registered for its release never reaches).
	button:SetAttribute("useOnKeyDown", false)
	button:RegisterForClicks("LeftButtonUp")
	button:SetScript("OnEnter", ShowTooltip)
	button:SetScript("OnLeave", GameTooltip_Hide)
	button:Hide()
	ApplyFont()

	ns.Mover.Add({
		target = anchor,
		label = L.SIT_MOVER,
		xKey = "sitX",
		yKey = "sitY",
		layout = MoverLayout,
		enabled = function()
			return ns.db.sitButton
		end,
	})
	ns.Mover.Update()

	ns.RegisterEvent("UNIT_AURA", Update, "player")
	ns.RegisterEvent("PLAYER_ENTERING_WORLD", Update)
	ns.RegisterEvent("PLAYER_REGEN_ENABLED", Update)
	ns.RegisterEvent("ADDON_RESTRICTION_STATE_CHANGED", Update)
	ns.RegisterEvent("PLAYER_STARTED_MOVING", Update)
	ns.RegisterEvent("PLAYER_STOPPED_MOVING", Update)
	ns.On("SETTING_CHANGED", function(key)
		if key == "sitButton" then
			Update()
		elseif key == "sitX" or key == "sitY" then
			if not InCombatLockdown() then
				Feed.PlaceFrame(anchor, "sitX", "sitY")
			end
		elseif key == "font" then
			ApplyFont()
		end
	end)
	Update()
end

function SitButton.ResetPosition()
	ns.Set("sitX", ns.DEFAULTS.sitX)
	ns.Set("sitY", ns.DEFAULTS.sitY)
end

-- For tests.
function SitButton.Button()
	return button
end

function SitButton.Init()
	if not InCombatLockdown() then
		Build()
		return
	end
	-- Logged in (or reloaded) in a fight: once it ends.
	local waiting = true
	ns.RegisterEvent("PLAYER_REGEN_ENABLED", function()
		if waiting then
			waiting = false
			Build()
		end
	end)
end
