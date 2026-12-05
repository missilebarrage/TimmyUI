-- Trinkets > ready alerts: when a worn trinket's cooldown ends, its icon pulses in the middle of the
-- screen, a sound plays (from the same list as Alerts > Messages; none unless picked), a chat line
-- can say so, and its button on the bar flashes. "Soon" warns a set number of seconds earlier,
-- fainter and without a sound.
--
-- Only a cooldown of 5 s or more of a trinket with a "Use:" counts: shooting or using a wand puts
-- every item on a short lock, and that is no news. Swapping trinkets is no news either: only the
-- same trinket counting down and then ready is.
local _, ns = ...
local L = ns.L
local Items = ns.TrinketItems
local Theme = ns.Theme

local Alerts = {}
ns.TrinketAlerts = Alerts

local READY_MIN = 5 -- seconds a cooldown must last to be worth an alert
local SOON_MARGIN = 5 -- "soon" only for a cooldown this much longer than its warning
local PULSE_SIZE = 76
local HOLD, FADE = 1.3, 0.6 -- the pulse: shown, then fading
local SOON_ALPHA = 0.55

local tracked = {} -- [slot] = { id, left, length }
local pulse

local function Pulse()
	if pulse then
		return pulse
	end
	pulse = CreateFrame("Frame", "TimmyUITrinketPulse", UIParent)
	pulse:SetSize(PULSE_SIZE, PULSE_SIZE)
	pulse:SetPoint("CENTER", UIParent, "CENTER", 0, 120)
	pulse:SetFrameStrata("HIGH")
	pulse.glow = pulse:CreateTexture(nil, "BACKGROUND")
	pulse.glow:SetDrawLayer("BACKGROUND", -1) -- under the black edge
	pulse.glow:SetPoint("TOPLEFT", -4, 4)
	pulse.glow:SetPoint("BOTTOMRIGHT", 4, -4)
	Theme.Fill(pulse, { 0, 0, 0, 1 })
	pulse.icon = pulse:CreateTexture(nil, "ARTWORK")
	pulse.icon:SetPoint("TOPLEFT", 1, -1)
	pulse.icon:SetPoint("BOTTOMRIGHT", -1, 1)
	pulse.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
	pulse.edges = Theme.Border(pulse, { 0, 0, 0, 1 })
	local group = pulse:CreateAnimationGroup()
	local hold = group:CreateAnimation("Alpha")
	hold:SetOrder(1)
	hold:SetDuration(HOLD)
	local fade = group:CreateAnimation("Alpha")
	fade:SetOrder(2)
	fade:SetDuration(FADE)
	fade:SetToAlpha(0)
	group:SetScript("OnFinished", function()
		pulse:Hide()
	end)
	pulse.group, pulse.hold, pulse.fade = group, hold, fade
	pulse:Hide()
	return pulse
end

--- Shows `icon` in the middle of the screen for a moment; `faint`: the "soon" look.
function Alerts.Pulse(icon, faint)
	local p = Pulse()
	local alpha = faint and SOON_ALPHA or 1
	local r, g, b = Theme.Accent()
	p.glow:SetColorTexture(r, g, b, faint and 0.25 or 0.6)
	p.icon:SetTexture(icon)
	p.hold:SetFromAlpha(alpha)
	p.hold:SetToAlpha(alpha)
	p.fade:SetFromAlpha(alpha)
	p.group:Stop()
	p:SetAlpha(alpha)
	p:Show()
	p.group:Play()
end

local function Icon(slot, id)
	return GetInventoryItemTexture("player", slot) or Items.Info(id).icon
end

local function Ready(slot, id)
	if ns.db.trinketChat then
		ns.Print(L.TRINKET_READY:format(Items.Name(id)))
	end
	if ns.db.trinketPulse then
		Alerts.Pulse(Icon(slot, id), false)
	end
	if ns.db.trinketSound ~= "none" then
		ns.Sounds.Play(ns.db.trinketSound)
	end
	if ns.db.trinketFlash then
		ns.TrinketBar.Flash(slot)
	end
end

local function Soon(slot, id, seconds)
	if ns.db.trinketChat then
		ns.Print(L.TRINKET_SOON:format(Items.Name(id), seconds))
	end
	if ns.db.trinketPulse then
		Alerts.Pulse(Icon(slot, id), true)
	end
end

--- Each tick, and as cooldowns change: a worn trinket that just got ready (or nearly) is announced.
function Alerts.Check()
	for _, slot in ipairs(Items.SLOTS) do
		local id = Items.Worn(slot)
		local start, duration = Items.SlotCooldown(slot)
		local left = Items.Remaining(start, duration)
		if left ~= nil then
			local was = tracked[slot]
			local same = was ~= nil and id ~= nil and was.id == id
			local length = left > 0 and duration or (same and was.length) or nil
			if same and was.left > 0 and left <= 0 and (was.length or 0) >= READY_MIN and Items.HasUse(id) then
				Ready(slot, id)
			end
			local soon = ns.db.trinketSoon
			if
				same
				and soon > 0
				and was.left > soon
				and left > 0
				and left <= soon
				and (was.length or 0) > soon + SOON_MARGIN
				and Items.HasUse(id)
			then
				Soon(slot, id, soon)
			end
			tracked[slot] = { id = id, left = left, length = length }
		end
	end
end

--- Forgets what was counting down (the feature went off: no alert for what happened meanwhile).
function Alerts.Reset()
	wipe(tracked)
end

--- The Test button: the alert for your top trinket (or any trinket icon), with everything that is on.
function Alerts.Test()
	local slot = Items.Worn(13) and 13 or (Items.Worn(14) and 14) or nil
	local id = slot and Items.Worn(slot)
	local icon = id and Icon(slot, id) or Items.EmptyTexture(13)
	ns.Print(L.TRINKET_READY:format(id and Items.Name(id) or L.TRINKET_TEST_NAME))
	Alerts.Pulse(icon, false)
	if ns.db.trinketSound ~= "none" then
		ns.Sounds.Play(ns.db.trinketSound)
	end
	if slot and ns.db.trinketFlash then
		ns.TrinketBar.Flash(slot)
	end
end

--- For tests: the pulse frame.
function Alerts.PulseFrame()
	return pulse
end
