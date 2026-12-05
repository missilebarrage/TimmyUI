-- Tooltips > Show IDs: a line with the game's ID at the bottom of tooltips, such as
-- "Item ID: 2589" on an item, "Spell ID: 10060" on a spell or a buff (the ID the Alerts
-- messages want), "NPC ID: 446" on a creature, and the quest, currency, achievement, mount
-- and object IDs, plus any other kind of tooltip the game gives an ID. Each kind can be
-- switched off. Off until switched on (/timmy > Tooltips).
--
-- The game builds most tooltips from data (TooltipDataProcessor): an addon's callback runs
-- after the lines are in and before the tooltip is shown and sized, isolated so it can't
-- taint the tooltip. The ID comes from that data; a creature's from its GUID. IDs the game
-- keeps secret (in combat in restricted content, a creature's GUID in an instance) are left
-- out. While the TooltipID addon is loaded it adds these lines itself, so TimmyUI doesn't.
local _, ns = ...
local L = ns.L

local TooltipIDs = {}
ns.TooltipIDs = TooltipIDs

local OTHER_ADDON = "TooltipID"
local GOLD = "ffd200"

-- The kinds of tooltip with a switch each: the game's tooltip data types they cover and their
-- line's label. Every other type is "other", labeled with its own name.
local KINDS = {
	{ setting = "tipItem", types = { "Item", "Toy" }, label = "TIP_ITEM" },
	{ setting = "tipSpell", types = { "Spell", "PetAction" }, label = "TIP_SPELL" },
	{ setting = "tipAura", types = { "UnitAura" }, label = "TIP_SPELL" },
	{ setting = "tipNPC", types = { "Unit" }, label = "TIP_NPC" },
	{ setting = "tipQuest", types = { "Quest", "QuestPartyProgress" }, label = "TIP_QUEST" },
	{ setting = "tipCurrency", types = { "Currency" }, label = "TIP_CURRENCY" },
	{ setting = "tipAchievement", types = { "Achievement" }, label = "TIP_ACHIEVEMENT" },
	{ setting = "tipMount", types = { "Mount" }, label = "TIP_MOUNT" },
	{ setting = "tipObject", types = { "Object" }, label = "TIP_OBJECT" },
}
TooltipIDs.KINDS = KINDS
local OTHER = { setting = "tipOther" }

local byType = {} -- tooltip data type name -> its kind
for _, kind in ipairs(KINDS) do
	for _, name in ipairs(kind.types) do
		byType[name] = kind
	end
end

local function Secret(value)
	return issecretvalue ~= nil and issecretvalue(value)
end

-- `value` if it is readable and of type `kind`.
local function Plain(value, kind)
	if Secret(value) or type(value) ~= kind then
		return nil
	end
	return value
end

-- Whether the TooltipID addon is loaded (it adds these lines itself).
function TooltipIDs.OtherAddonLoaded()
	if not (C_AddOns and C_AddOns.IsAddOnLoaded) then
		return false
	end
	local ok, loaded = pcall(C_AddOns.IsAddOnLoaded, OTHER_ADDON)
	return ok and loaded == true
end

-- A creature's ID from its GUID (nil for players, or when the game hides the GUID).
local function CreatureID(guid)
	guid = Plain(guid, "string")
	if not (guid and C_CreatureInfo and C_CreatureInfo.GetCreatureID) then
		return nil
	end
	local ok, id = pcall(C_CreatureInfo.GetCreatureID, guid)
	return ok and Plain(id, "number") or nil
end

-- The ID line for a tooltip of data type `typeName`, or nil: "Item ID: 2589".
function TooltipIDs.Line(typeName, data)
	if not (ns.db.tipIDs and type(data) == "table") then
		return nil
	end
	local kind = byType[typeName] or OTHER
	if not ns.db[kind.setting] then
		return nil
	end
	local id
	if typeName == "Unit" then
		id = CreatureID(data.guid)
	else
		id = Plain(data.id, "number")
	end
	if not id or id <= 0 then
		return nil
	end
	local label = kind.label and L[kind.label] or L.TIP_OTHER:format(typeName)
	return ("|cff%s%s:|r %d"):format(GOLD, label, id)
end

local function OnTooltip(typeName, tooltip, data)
	local line = TooltipIDs.Line(typeName, data)
	if line then
		tooltip:AddLine(line, 1, 1, 1)
	end
end

function TooltipIDs.Init()
	if TooltipIDs.OtherAddonLoaded() then
		if ns.db.tipIDs then
			ns.Print(L.TIP_OTHER_ADDON)
		end
		return
	end
	local processor = TooltipDataProcessor
	local types = Enum and Enum.TooltipDataType
	if type(processor) ~= "table" or type(processor.AddTooltipPostCall) ~= "function" or type(types) ~= "table" then
		return
	end
	for typeName, value in pairs(types) do
		processor.AddTooltipPostCall(value, function(tooltip, data)
			OnTooltip(typeName, tooltip, data)
		end)
	end
end
