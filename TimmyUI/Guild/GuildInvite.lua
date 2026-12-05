-- Guild > Invite to Guild: right-click a player's name in chat and its menu ends with Invite to
-- Guild, which sends them your guild's invite (the game says in chat that it went, or why not).
-- Off until switched on (/timmy > Guild). The entry shows while you are in a guild, greyed out
-- when your rank can't invite; not on your own name or a name from your guild's own chat, and
-- not while the game hides the name from addons (chat names can be secret in instances).
--
-- The game's menus take an addon's entries through Menu.ModifyMenu; the chat's name menu is the
-- unit menu "FRIEND". The name is the one the game's own Invite (to a group) uses: the link's
-- name, with the surname on WoW Forever.
local _, ns = ...
local L = ns.L

local GuildInvite = {}
ns.GuildInvite = GuildInvite

local MENU = "MENU_UNIT_FRIEND" -- a player's name in chat
local GUILD_CHATS = { GUILD = true, OFFICER = true }

local hooked = false

local function Secret(value)
	return issecretvalue ~= nil and issecretvalue(value)
end

--- The name to invite for the menu's player, or nil when there is none the game lets addons use.
function GuildInvite.NameFor(contextData)
	if type(contextData) ~= "table" then
		return nil
	end
	local name = contextData.name
	local util = UnitPopupSharedUtil
	if util and util.GetFullPlayerName then
		local ok, full = pcall(util.GetFullPlayerName, contextData)
		if ok and full ~= nil then
			name = full
		end
	end
	if Secret(name) or type(name) ~= "string" or name == "" then
		return nil
	end
	return name
end

-- Whether `name` is this character's: by its GUID when the menu has one, else by its name (on WoW
-- Forever the first name and the surname, with the game's separator between them).
local function IsMe(contextData, name)
	local guid = contextData.guid
	if type(guid) == "string" and not Secret(guid) then
		return guid == UnitGUID("player")
	end
	local first, surname = UnitName("player")
	if name == first then
		return true
	end
	return type(first) == "string"
		and type(surname) == "string"
		and surname ~= ""
		and #name > #first + #surname
		and name:sub(1, #first) == first
		and name:sub(-#surname) == surname
end

function GuildInvite.CanInvite()
	return CanGuildInvite ~= nil and CanGuildInvite() == true
end

local function AddEntry(_, rootDescription, contextData)
	if not (ns.db.guildInvite and IsInGuild and IsInGuild()) then
		return
	end
	contextData = contextData or {}
	if GUILD_CHATS[contextData.chatType] then
		return -- a name from your guild's chat is already in it
	end
	local name = GuildInvite.NameFor(contextData)
	if not name or IsMe(contextData, name) then
		return
	end
	rootDescription:CreateDivider()
	local button = rootDescription:CreateButton(L.GUILD_INVITE, function()
		C_GuildInfo.Invite(name)
	end)
	if not GuildInvite.CanInvite() then
		button:SetEnabled(false)
		button:SetTooltip(function(tooltip)
			GameTooltip_SetTitle(tooltip, L.GUILD_INVITE)
			GameTooltip_AddErrorLine(tooltip, L.GUILD_INVITE_RANK)
		end)
	end
end

function GuildInvite.Init()
	if hooked or not (Menu and Menu.ModifyMenu) then
		return
	end
	hooked = true
	Menu.ModifyMenu(MENU, AddEntry)
end
