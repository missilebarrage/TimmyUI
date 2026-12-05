-- Guild: Invite to Guild in the menu of a player's name in chat.

local MENU = "MENU_UNIT_FRIEND"

local function InGuild(options)
	options = options or {}
	options.guild = options.guild or { canInvite = true }
	return load(options)
end

-- The menu of `name`'s link in chat (chat type `chatType`, SAY unless given): TimmyUI's buttons.
local function Menu(w, name, chatType, extra)
	local context = { name = name, chatType = chatType or "SAY", chatTarget = name }
	for key, value in pairs(extra or {}) do
		context[key] = value
	end
	return w:OpenGameMenu(MENU, context)
end

local function Button(menu)
	return menu.buttons[1]
end

test("guild: Invite to Guild on a name in chat sends the invite", function()
	local w = InGuild()
	local menu = Menu(w, "Grakkar")
	eq(menu.dividers, 1, "set apart from the game's entries")
	local button = Button(menu)
	eq(button.text, "Invite to Guild")
	ok(button.enabled)
	button.callback()
	same(w.guildInvites, { "Grakkar" })
end)

test("guild: the name the game's own invite uses (with a surname on WoW Forever)", function()
	local w = InGuild()
	w.env.UnitPopupSharedUtil = {
		GetFullPlayerName = function(context)
			return context.name .. "-" .. context.surname
		end,
	}
	Button(Menu(w, "Tim", "WHISPER", { surname = "Brindle" })).callback()
	same(w.guildInvites, { "Tim-Brindle" })
end)

test("guild: not when off, outside a guild, on your own name or a guild chat name", function()
	local w, ns = InGuild()
	ns.Set("guildInvite", false)
	eq(#Menu(w, "Grakkar").buttons, 0, "switched off")
	ns.Set("guildInvite", true)
	eq(#Menu(w, "Grakkar", "GUILD").buttons, 0, "from guild chat: already in it")
	eq(#Menu(w, "Grakkar", "OFFICER").buttons, 0)
	eq(#Menu(w, "Tim").buttons, 0, "your own name")
	eq(#Menu(w, "Grakkar", "SAY", { guid = w.playerGUID }).buttons, 0, "by GUID too")
	eq(#Menu(w, "Grakkar", "SAY", { guid = "Player-4372-00000099" }).buttons, 1)
	eq(#Menu(w, World.SECRET).buttons, 0, "a name the game hides from addons")
	w.secretValues = { Hidden = true }
	eq(#Menu(w, "Hidden").buttons, 0, "a secret name is still a string")
	w.guild = nil
	eq(#Menu(w, "Grakkar").buttons, 0, "outside a guild")
end)

test("guild: on WoW Forever, your own name with its surname is yours, another Tim's isn't", function()
	local w = InGuild({ surname = "Ashvale" })
	eq(#Menu(w, "Tim-Ashvale").buttons, 0, "you")
	eq(#Menu(w, "Tim-Brindle").buttons, 1, "another character named Tim")
	eq(#Menu(w, "TimAshvale").buttons, 1, "a name without the separator is someone else's")
end)

test("guild: greyed out when your rank can't invite, saying why", function()
	local w = InGuild({ guild = { canInvite = false } })
	local button = Button(Menu(w, "Grakkar"))
	eq(button.enabled, false)
	local tooltip = {}
	button.tooltip(tooltip)
	same(tooltip.lines, { "Invite to Guild", "Your guild rank can't invite players." })
end)

test("guild: a Guild page under Social; off on a new install; in the setup wizard", function()
	local w, ns = InGuild()
	eq(Option(w, "guild", "guildInvite").kind, "toggle")
	ok(ns.Window.SidebarRow("guild"))
	local _, fresh = load({ fresh = true, guild = { canInvite = true } })
	eq(fresh.db.guildInvite, false)
end)
