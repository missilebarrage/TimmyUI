-- Flight Path > Announce flight departures: when you take a flight while in a group, party
-- chat hears where you are flying, how long it takes and when you land:
--   Flying to Booty Bay, Stranglethorn (~4:05, ETA 22:33).
-- The time adds up the legs of the route the game picked (FlightData.lua); the arrival is on
-- your own clock. A route with a leg not in the list is announced without them. Nothing is
-- said if the flight doesn't start (not enough money, say).
local _, ns = ...
local L = ns.L

local Departures = {}
ns.Departures = Departures

local WAIT = 3 -- seconds the flight may take to start
local STEP = 0.25

local function Secret(value)
	return issecretvalue ~= nil and issecretvalue(value)
end

-- How long the flight to `slot` takes (seconds), leg by leg; nil when a leg isn't known.
function Departures.Duration(slot)
	local legs = GetNumRoutes(slot)
	if type(legs) ~= "number" or legs < 1 then
		return nil
	end
	local ids = ns.FlightLabels.NodeIDs()
	local total = 0
	for leg = 1, legs do
		local from, to = ids[TaxiGetNodeSlot(slot, leg, true)], ids[TaxiGetNodeSlot(slot, leg, false)]
		local seconds = from and to and ns.FLIGHT_TIMES[from .. ":" .. to]
		if not seconds then
			return nil
		end
		total = total + seconds
	end
	return total
end

-- The announcement: with the flight time ("4:05") and the arrival ("22:33") when known.
function Departures.Text(name, seconds)
	if not seconds then
		return L.FLIGHT_DEPARTURE:format(name)
	end
	local clock = string.format("%d:%02d", math.floor(seconds / 60), seconds % 60)
	return L.FLIGHT_DEPARTURE_ETA:format(name, clock, date("%H:%M", time() + seconds))
end

local function AnnounceOnceAirborne(name, seconds, tries)
	if UnitOnTaxi("player") then
		if ns.db.announceFlights and IsInGroup() then
			-- Fails quietly where the game doesn't allow addon chat.
			pcall(C_ChatInfo.SendChatMessage, Departures.Text(name, seconds), "PARTY")
		end
	elseif tries > 0 then
		C_Timer.After(STEP, function()
			AnnounceOnceAirborne(name, seconds, tries - 1)
		end)
	end
end

local function OnTakeTaxi(slot)
	if not ns.db.announceFlights or not IsInGroup() or type(slot) ~= "number" then
		return
	end
	local name = TaxiNodeName(slot)
	if type(name) ~= "string" or name == "" or Secret(name) then
		return
	end
	-- The route is read now, while the flight map is still open.
	AnnounceOnceAirborne(name, Departures.Duration(slot), WAIT / STEP)
end

function Departures.Init()
	if type(TakeTaxiNode) ~= "function" or not (C_ChatInfo and C_ChatInfo.SendChatMessage) then
		return
	end
	hooksecurefunc("TakeTaxiNode", OnTakeTaxi)
end
