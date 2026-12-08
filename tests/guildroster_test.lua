-- Guild > Search and filters: the search box and the Filters button on the guild window's roster, their
-- matches over the game's list, and clicks that reach the members' own rows. The harness fails a test whose
-- addon code places, sizes, shows or scripts the game's list, or changes its members.

-- A roster in the game's order: officers, then recruits, then (from 41) members who are offline.
local function Roster()
	local members = {
		{
			name = "Tim Ashvale",
			level = 60,
			classID = 8,
			race = 7,
			zone = "Stormwind City",
			guildRank = "Guild Master",
			role = 1,
			isSelf = true,
		},
		{
			name = "Ana Brindle",
			level = 60,
			classID = 5,
			race = 1,
			zone = "Azshara",
			guildRank = "Officer",
			role = 3,
			memberNote = "alt of Weaver",
		},
		{
			name = "Brenna Vale",
			level = 58,
			classID = 9,
			race = 1,
			zone = "Western Plaguelands",
			guildRank = "Initiate",
			presence = 4,
		},
	}
	for i = 4, 40 do
		members[i] =
			{ name = "Recruit Number" .. i, level = 60, classID = 1, zone = "Ironforge", guildRank = "Initiate" }
	end
	members[41] = {
		name = "Thandor Ashby",
		level = 47,
		classID = 11,
		race = 1,
		guildRank = "Initiate",
		presence = 3,
		lastOnlineYear = 0,
		lastOnlineMonth = 0,
		lastOnlineDay = 3,
		lastOnlineHour = 5,
	}
	members[42] = { name = "Old Friend", level = 12, classID = 4, guildRank = "Initiate", presence = 3 }
	return members
end

local function Guild(options, sv)
	options = options or {}
	options.guild = options.guild or Roster()
	local w, ns = load(options, sv or { guildSearch = true })
	return w, ns, ns.GuildRoster
end

-- Types `text` into the box (as a player does), or clears it.
local function Type(w, search, text)
	w:Type(search.Shown().box, text)
	return search.Shown()
end

local function Names(shown)
	local out = {}
	for i, row in ipairs(shown.rows) do
		out[i] = row.name:GetText()
	end
	return out
end

-- The game's list as it was: in place, its size, and visible (or see-through under the matches).
local function Untouched(w, alpha)
	local list = w.env.CommunitiesFrame.MemberList
	local box = list.ScrollBox
	eq(box:GetHeight(), 315, "the game's list as tall as it was")
	same({ box:GetPoint(1) }, { "TOPLEFT", list, "TOPLEFT", 0, 0 })
	same({ box:GetPoint(2) }, { "BOTTOMRIGHT", list, "BOTTOMRIGHT", 0, 0 })
	eq(box:GetAlpha(), alpha or 1)
	eq(list.ScrollBar:GetAlpha(), alpha or 1)
	box:ForEachFrame(function(row)
		ok(row.clean, row.memberInfo.name .. "'s row is the game's own")
	end)
end

test("guild search: off until switched on, then a box at the roster's top right", function()
	local w, ns, search = Guild(nil, {})
	eq(ns.db.guildSearch, false)
	w:GuildTab("roster")
	eq(search.Shown().box, nil)
	ns.Set("guildSearch", true)
	local box, list = search.Shown().box, w.env.CommunitiesFrame.MemberList
	ok(box and box:IsVisible(), "at once, the window open")
	same({ box:GetPoint(1) }, { "RIGHT", list, "TOPRIGHT", 0, 42 }, "on the line of Show Offline Members")
	ok(not box:HasFocus(), "it doesn't take the keyboard")
	eq(box.autoFocus, false)
	ok(box:GetFrameLevel() > list:GetFrameLevel())
	eq(box.hint:GetText(), "Search members")
	ok(box.hint:IsShown())
	ok(not box.clear:IsShown())
	Untouched(w)
	ns.Set("guildSearch", false)
	ok(not box:IsVisible())
end)

test("guild search: only on your guild's roster", function()
	local w, _, search = Guild()
	w:GuildTab("chat")
	eq(search.Shown().box, nil, "not beside the guild's chat")
	w:GuildTab("roster")
	local box = search.Shown().box
	ok(box:IsVisible())
	w:GuildTab("info")
	ok(not box:IsVisible(), "nor on the info tab")
	w:GuildTab("roster")
	w.guild.selected = 12
	w:GuildUpdate()
	ok(not box:IsVisible(), "nor for another community")
	w.guild.selected = 77
	w:GuildUpdate()
	ok(box:IsVisible())
	w.guild.clubId = nil
	w.guild.selected = nil
	w:GuildUpdate()
	ok(not box:IsVisible(), "no guild, nothing selected")
end)

test("guild search: left of the game's own dropdown when it shows one", function()
	local w, _, search = Guild()
	local dropdown = w.env.CommunitiesFrame.GuildMemberListDropdown
	dropdown:Show()
	w:GuildTab("roster")
	same({ search.Shown().box:GetPoint(1) }, { "RIGHT", dropdown, "LEFT", -8, 0 })
	dropdown:Hide()
	w:GuildUpdate()
	eq((select(2, search.Shown().box:GetPoint(1))), w.env.CommunitiesFrame.MemberList, "back at the top right")
end)

test("guild search: typing lists the members with it in their name, in the roster's order", function()
	local w, _, search = Guild()
	w:GuildTab("roster")
	local shown = Type(w, search, "ash")
	same(Names(shown), { "Tim Ashvale", "Thandor Ashby" }, "first names and surnames, any case")
	eq(shown.empty, "")
	ok(not shown.track:IsShown() and not shown.thumb:IsShown(), "they all fit")
	Untouched(w, 0)
	ok(not shown.box.hint:IsShown())
	ok(shown.box.clear:IsShown())
	local results, list = shown.results, w.env.CommunitiesFrame.MemberList
	same({ results:GetPoint(1) }, { "TOPLEFT", list, "TOPLEFT", 0, 0 }, "over the game's list")
	same({ results:GetPoint(2) }, { "BOTTOMRIGHT", list, "BOTTOMRIGHT", 24, 0 }, "and its scroll bar")
	ok(results.mouse, "its rows don't hear the mouse")
	ok(results:GetFrameLevel() > list:GetFrameLevel())
	same(Names(Type(w, search, "  TIM a ")), { "Tim Ashvale" }, "a first name with the surname's start")
	same(Names(Type(w, search, "number1")), {
		"Recruit Number10",
		"Recruit Number11",
		"Recruit Number12",
		"Recruit Number13",
		"Recruit Number14",
		"Recruit Number15",
		"Recruit Number16",
		"Recruit Number17",
		"Recruit Number18",
		"Recruit Number19",
	})
	same(Names(Type(w, search, "%a")), {}, "letters as they are, not a pattern")
	eq(search.Shown().empty, "No members found.")
	shown = Type(w, search, "   ")
	ok(not shown.shown, "only spaces: the roster")
	Untouched(w)
end)

test("guild search: a match looks as in the roster", function()
	local w, _, search = Guild()
	w:GuildTab("roster")
	local tim = Type(w, search, "ashvale").rows[1]
	same(
		{ tim.level:GetText(), tim.zone:GetText(), tim.rank:GetText(), tim.note:GetText() },
		{ "60", "Stormwind City", "Guild Master", "" }
	)
	local results = search.Shown().results
	same({ tim:GetPoint(1) }, { "TOPLEFT", results, "TOPLEFT", 0, 0 })
	same({ tim:GetPoint(2) }, { "TOPRIGHT", results, "TOPRIGHT", -24, 0 }, "as wide as the game's")
	eq(tim:GetHeight(), 20)
	local columns = {}
	for i, region in ipairs({ tim.level, tim.class, tim.name, tim.zone, tim.rank, tim.note }) do
		columns[i] = select(4, region:GetPoint(1))
	end
	same(columns, { 4, 52, 86, 189, 286, 369 }, "under the roster's column names")
	local r, g, b = tim.name:GetTextColor()
	near(r, 0x3f / 255, "mage blue")
	near(g, 0xc7 / 255)
	near(b, 0xeb / 255)
	same({ tim.zone:GetTextColor() }, { 1, 1, 1, 1 })
	same(tim.class.texCoord, w.env.CLASS_ICON_TCOORDS.MAGE)
	eq(tim.role:GetTexture(), "Interface\\GroupFrame\\UI-Group-LeaderIcon", "a crown")
	eq((select(4, tim.role:GetPoint(1))), 86 + 11 * 6, "right after the name")
	eq(tim.name:GetWidth(), 70, "room for it")
	ok(not tim.presence:IsShown())
	local ana = Type(w, search, "ana b").rows[1]
	eq(ana.role:GetTexture(), "Interface\\GroupFrame\\UI-Group-AssistantIcon")
	eq(ana.note:GetText(), "alt of Weaver")
	local number4 = Type(w, search, "number4").rows
	same({ number4[2]:GetPoint(1) }, { "TOPLEFT", results, "TOPLEFT", 0, -20 })
	same({ number4[2]:GetPoint(2) }, { "TOPRIGHT", results, "TOPRIGHT", -24, -20 })
	local brenna = Type(w, search, "brenna").rows[1]
	ok(not brenna.role:IsShown())
	eq(brenna.presence:GetTexture(), "Interface\\FriendsFrame\\StatusIcon-Away")
	same({ select(4, brenna.name:GetPoint(1)) }, { 102, 0 }, "the name after it")
	eq(brenna.name:GetWidth(), 75)
	local thandor = Type(w, search, "thandor").rows[1]
	eq(thandor.zone:GetText(), "3 days", "offline: how long ago")
	same({ thandor.name:GetTextColor() }, { 0.5, 0.5, 0.5, 1 }, "in grey")
	same({ thandor.level:GetTextColor() }, { 0.5, 0.5, 0.5, 1 })
	eq(Type(w, search, "old friend").rows[1].zone:GetText(), "Offline", "the game doesn't say since when")
	w.guild.members[2].presence, w.guild.members[2].role = 2, 2
	w:GuildUpdate()
	ana = Type(w, search, "ana").rows[1]
	same({ ana.zone:GetText(), ana.presence:GetTexture() }, {
		"Mobile Chat",
		"Interface\\ChatFrame\\UI-ChatIcon-ArmoryChat",
	})
	same({ ana.zone:GetTextColor() }, { 1, 1, 1, 1 }, "the same row, no longer grey")
	eq(ana.role:GetTexture(), "Interface\\GroupFrame\\UI-Group-LeaderIcon")
	eq(ana.name:GetWidth(), 55, "between both icons")
	eq((select(4, ana.role:GetPoint(1))), 102 + 55, "a name cut off there")
	w.guild.members[2].presence, w.guild.members[2].classID = 5, nil
	w:GuildUpdate()
	ana = search.Shown().rows[1]
	eq(ana.presence:GetTexture(), "Interface\\FriendsFrame\\StatusIcon-DnD")
	ok(not ana.class:IsShown(), "a class the game doesn't give")
	same({ ana.name:GetTextColor() }, { 1, 1, 1, 1 })
end)

test("guild search: with offline members hidden, it says when only they match", function()
	local w, _, search = Guild()
	w:GuildTab("roster")
	w:ShowOffline(false)
	local shown = Type(w, search, "ash")
	same(Names(shown), { "Tim Ashvale" })
	shown = Type(w, search, "thandor")
	same(Names(shown), {})
	eq(shown.empty, "Only offline members match.")
	eq(Type(w, search, "nobody").empty, "No members found.")
	Type(w, search, "thandor")
	w:ShowOffline(true)
	same(Names(search.Shown()), { "Thandor Ashby" }, "ticking Show Offline Members brings them")
end)

test("guild search: the matches follow the roster as it changes", function()
	local w, _, search = Guild()
	w:GuildTab("roster")
	Type(w, search, "ash")
	local members = w.guild.members
	members[41].zone, members[41].presence = "Duskwood", 1
	members[1], members[41] = members[41], members[1]
	w:GuildUpdate()
	local shown = search.Shown()
	same(Names(shown), { "Thandor Ashby", "Tim Ashvale" }, "the order picked in the roster")
	eq(shown.rows[1].zone:GetText(), "Duskwood")
	table.remove(members, 1)
	w:GuildUpdate()
	same(Names(search.Shown()), { "Tim Ashvale" }, "one left the guild")
	ok(not shown.rows[2]:IsShown())
end)

test("guild search: a click is a click on the member's own row", function()
	local w, _, search = Guild()
	w:GuildTab("roster")
	local row = Type(w, search, "ana").rows[1]
	row:Press("LeftButton")
	row:Press("RightButton")
	same(w.guild.clicks, { "LeftButton Ana Brindle", "RightButton Ana Brindle" }, "detail window, menu")
	eq(w.snippets, nil, "in view: the list isn't stretched for it")
	same(w.guild.messages, {})
	ok(search.Shown().shown, "the search stays")
	Untouched(w, 0)
end)

test("guild search: a member out of the roster's view is reached too, with nothing blocked", function()
	local w, _, search = Guild()
	w:GuildTab("roster")
	w.guild.top = 5
	w:GuildUpdate()
	local rows = Type(w, search, "ash").rows
	rows[2]:Press("LeftButton")
	rows[1]:Press("LeftButton")
	same(w.guild.clicks, { "LeftButton Thandor Ashby", "LeftButton Tim Ashvale" }, "below the view, and above it")
	same(w.guild.messages, {})
	eq(w.snippets, 4, "stretched and put back, for each")
	Untouched(w, 0)
	w:Advance(0.1)
	eq(w.snippets, 4, "once")
	Untouched(w, 0)
	Type(w, search, "")
	Untouched(w)
end)

test("guild search: the list is stretched only as far as the member, when it's at its top", function()
	local w, _, search = Guild()
	w:GuildTab("roster")
	Type(w, search, "number20").rows[1]:Press("LeftButton")
	same(w.guild.clicks, { "LeftButton Recruit Number20" })
	eq(w.guild.most, 16 + 20, "what fits, and down to the twentieth")
	w.guild.top = 25
	w:GuildUpdate()
	Type(w, search, "number20").rows[1]:Press("LeftButton")
	eq(#w.guild.clicks, 2, "scrolled past: everyone gets a row")
	eq(w.guild.most, 42)
	Untouched(w, 0)
end)

test("guild search: a click that can't find its row never presses another", function()
	local w, _, search = Guild()
	w:GuildTab("roster")
	local row = Type(w, search, "ana").rows[1]
	row:Press("LeftButton")
	ok(row:GetAttribute("clickbutton"))
	w.env.CommunitiesFrame.MemberList.ScrollBox.ForEachFrame = function()
		error("another addon's doing")
	end
	Type(w, search, "brenna") -- the same row of ours
	ok(not pcall(row.scripts.PreClick, row, "LeftButton", false))
	eq(row:GetAttribute("clickbutton"), nil, "not Ana's row for a click on Brenna")
end)

test("guild search: a click whose window fails still leaves the list as it was", function()
	local w, _, search = Guild()
	w:GuildTab("roster")
	local row = Type(w, search, "thandor").rows[1]
	row.scripts.PreClick(row, "LeftButton", false) -- then the game's code errs: no PostClick
	ok(w.env.CommunitiesFrame.MemberList.ScrollBox:GetHeight() > 315, "stretched for the click")
	w:Advance(0.05)
	Untouched(w, 0)
end)

test("guild search: in combat the matches show, but a click has to wait", function()
	local w, _, search = Guild()
	w:GuildTab("roster")
	w:EnterCombat()
	local row = Type(w, search, "thandor").rows[1]
	ok(row:IsVisible())
	row:Press("LeftButton")
	same(w.guild.clicks, {})
	same(w.guild.messages, { "Not in combat." })
	w:LeaveCombat()
	row:Press("LeftButton")
	same(w.guild.clicks, { "LeftButton Thandor Ashby" })
	eq(#w.guild.messages, 1)
end)

test("guild search: a list held another way isn't stretched; members in view still click", function()
	local w, _, search = Guild()
	w:GuildTab("roster")
	local list = w.env.CommunitiesFrame.MemberList
	list.ScrollBox.points[2] = { "BOTTOMRIGHT", w.env.CommunitiesFrame, "BOTTOMRIGHT", -26, 28 }
	local rows = Type(w, search, "ash").rows
	rows[2]:Press("LeftButton")
	same(w.guild.clicks, {})
	same(w.guild.messages, { "Clear the search and filters to click this member in the roster." })
	rows[1]:Press("LeftButton")
	same(w.guild.clicks, { "LeftButton Tim Ashvale" })
end)

test("guild search: should the game take a stretched row for an addon's, it isn't pressed, nor made again", function()
	local w, _, search = Guild()
	w:GuildTab("roster")
	local checks = 0
	w.env.issecurevariable = function()
		checks = checks + 1
		return false, "TimmyUI"
	end
	local row = Type(w, search, "thandor").rows[1]
	row:Press("LeftButton")
	same(w.guild.clicks, {}, "its window couldn't change ranks")
	same(w.guild.messages, { "Clear the search and filters to click this member in the roster." })
	row:Press("LeftButton")
	eq(checks, 1, "no second try")
	eq(#w.guild.messages, 2)
	w.env.issecurevariable = function()
		return false, "SomeAddon"
	end
	Type(w, search, "ana").rows[1]:Press("LeftButton")
	eq(#w.guild.clicks, 1, "another addon's doing: as a click in the roster")
end)

test("guild search: more matches than fit scroll with the wheel", function()
	local w, _, search = Guild()
	w:GuildTab("roster")
	local shown = Type(w, search, "recruit")
	eq(#shown.rows, 15, "as many as fit in 315")
	ok(shown.track:IsShown() and shown.thumb:IsShown())
	ok(shown.results.mouseWheel)
	eq(shown.rows[1].name:GetText(), "Recruit Number4")
	local function Wheel(delta)
		shown.results.scripts.OnMouseWheel(shown.results, delta)
		return search.Shown()
	end
	eq(Wheel(1).offset, 0, "not past the top")
	shown = Wheel(-1)
	eq(shown.offset, 3)
	eq(shown.rows[1].name:GetText(), "Recruit Number7")
	for _ = 1, 10 do
		shown = Wheel(-1)
	end
	eq(shown.offset, 22, "37 matches, 15 in view")
	eq(shown.track:GetHeight(), 300)
	near(shown.thumb:GetHeight(), 300 * 15 / 37)
	near(select(5, shown.thumb:GetPoint(1)), -(300 - 300 * 15 / 37), "the thumb at the bottom")
	eq(shown.rows[15].name:GetText(), "Recruit Number40", "to the last one")
	w:GuildUpdate()
	eq(search.Shown().offset, 22, "kept as the roster updates")
	shown.rows[15]:Press("LeftButton")
	same(w.guild.clicks, { "LeftButton Recruit Number40" })
	shown = Type(w, search, "recruit number")
	eq(shown.offset, 0, "from the top for another search")
	Wheel(-1)
	for i = #w.guild.members, 10, -1 do
		w.guild.members[i] = nil
	end
	w:GuildUpdate()
	shown = search.Shown()
	eq(shown.offset, 0, "fewer left than fit")
	eq(#shown.rows, 6)
	ok(not shown.track:IsShown() and not shown.thumb:IsShown())
end)

test("guild search: Escape and the X clear it, Enter keeps it", function()
	local w, _, search = Guild()
	w:GuildTab("roster")
	local box = search.Shown().box
	box:SetFocus()
	Type(w, search, "ana")
	box.scripts.OnEnterPressed(box)
	ok(not box:HasFocus())
	ok(search.Shown().shown, "still there after Enter")
	box:SetFocus()
	box.scripts.OnEscapePressed(box)
	ok(not box:HasFocus())
	eq(box:GetText(), "")
	ok(not search.Shown().shown)
	Untouched(w)
	Type(w, search, "ana")
	box.clear:Click()
	eq(box:GetText(), "")
	ok(not search.Shown().shown)
end)

test("guild search: leaving the roster empties it", function()
	local w, ns, search = Guild()
	w:GuildTab("roster")
	local box = search.Shown().box
	for _, tab in ipairs({ "chat", "info", "closed" }) do
		Type(w, search, "ana")
		ok(search.Shown().shown)
		w:GuildTab(tab ~= "closed" and tab or nil)
		w:GuildTab("roster")
		eq(box:GetText(), "", tab)
		ok(not search.Shown().shown)
		Untouched(w)
	end
	Type(w, search, "ana")
	w:GuildTab("chat")
	Untouched(w, 1) -- the same list, beside the guild's chat
	w:GuildTab("roster")
	Type(w, search, "ana")
	ns.Set("guildSearch", false)
	ok(not search.Shown().shown, "switched off while searching")
	Untouched(w)
end)

test("guild search: none while the game keeps names from addons", function()
	local w, _, search = Guild()
	w:GuildTab("roster")
	Type(w, search, "ana")
	w.chatLockdown = true
	w:Fire("ADDON_RESTRICTION_STATE_CHANGED", 5, 2)
	w:Advance(0.05)
	local box = search.Shown().box
	ok(not box:IsVisible())
	ok(not search.Shown().shown)
	Untouched(w)
	w.chatLockdown = false
	w:Fire("ADDON_RESTRICTION_STATE_CHANGED", 5, 0)
	w:Advance(0.05)
	ok(box:IsVisible(), "back after the fight")
	eq(box:GetText(), "")
	w.secretValues = { ["Ana Brindle"] = true }
	same(Names(Type(w, search, "br")), { "Brenna Vale" }, "a name it can't read is left out")
end)

test("guild search: the roster's loading spinner isn't covered", function()
	local w, _, search = Guild()
	w:GuildTab("roster")
	local scroll = w.env.CommunitiesFrame.MemberList.ScrollBox
	w:AsGame(scroll.Hide, scroll)
	ok(not Type(w, search, "ana").shown, "the game is still fetching the members")
	w:AsGame(scroll.Show, scroll)
	w:GuildUpdate()
	same(Names(search.Shown()), { "Ana Brindle" })
end)

test("guild search: a tooltip with what a row cuts off", function()
	local w, _, search = Guild()
	w:GuildTab("roster")
	w.tooltip = {}
	w:Hover(Type(w, search, "ana").rows[1])
	same(w.tooltip, {}, "nothing cut off")
	w.guild.members[2].zone = "Western Plaguelands"
	w:GuildUpdate()
	w:Hover(nil)
	w.tooltip = {}
	w:Hover(search.Shown().rows[1])
	local lines = {}
	for i = 2, #w.tooltip - 1 do
		lines[#lines + 1] = w.tooltip[i][2]
	end
	same(lines, { "Ana Brindle", "Officer", "Level 60 Human Priest", "Western Plaguelands", "Note: alt of Weaver" })
	local shown = Type(w, search, "recruit")
	for i = 4, 40 do
		w.guild.members[i].guildRank = "Initiate of the Order"
	end
	w:GuildUpdate()
	w:Hover(shown.rows[1])
	w.tooltip = {}
	shown.results.scripts.OnMouseWheel(shown.results, -1)
	local titles = {}
	for _, call in ipairs(w.tooltip) do
		titles[#titles + 1] = call[1] == "SetText" and call[2] or nil
	end
	same(titles, { "Recruit Number7" }, "the wheel brought another member under the mouse")
end)

test("guild search: the guild window's addon loading later is fine", function()
	local w, _, search = Guild({ guildLater = true })
	w:LoadGuildWindow()
	w:GuildTab("roster")
	same(Names(Type(w, search, "ana")), { "Ana Brindle" })
end)

------------------------------------------------------------------------------
-- Filters

-- The Filters panel, opened when it isn't: { statuses, classes } as "name count", the ones that are on
-- with a *.
local function Panel(search)
	if not (search.Shown().panel and search.Shown().panel:IsShown()) then
		search.Shown().filters:Press()
	end
	local shown, out = search.Shown(), { statuses = {}, classes = {} }
	for i, button in ipairs(shown.statuses) do
		local on = button.fill.color[4] > 0.1
		out.statuses[i] = button.text:GetText() .. (on and "*" or "")
	end
	for i, row in ipairs(shown.classes) do
		out.classes[i] = row.name:GetText() .. " " .. row.count:GetText() .. (row.check.tick:IsShown() and "*" or "")
	end
	return out
end

-- Presses the status or the class named `name` in the panel.
local function Pick(search, name)
	Panel(search)
	for _, button in ipairs(search.Shown().statuses) do
		if button.text:GetText() == name then
			button:Press()
			return
		end
	end
	for _, row in ipairs(search.Shown().classes) do
		if row.name:GetText() == name then
			row:Press()
			return
		end
	end
	error("no filter " .. name, 2)
end

local function Label(search)
	return search.Shown().filters.text:GetText()
end

test("guild filters: a button in place of Show Offline Members", function()
	local w, ns, search = Guild()
	local list = w.env.CommunitiesFrame.MemberList
	w:GuildTab("roster")
	local filters = search.Shown().filters
	ok(filters:IsVisible())
	eq(Label(search), "Filters")
	same({ filters.text:GetTextColor() }, { 1, 1, 1, 1 })
	same({ filters:GetPoint(1) }, { "LEFT", list, "TOPLEFT", 0, 42 }, "its middle where the check box's is")
	local top = filters:GetHeight() / 2 - filters.hitRectInsets[3]
	eq(top, 16, "as high as that box for the mouse: no click goes through to it")
	eq(filters:GetHeight() / 2 - filters.hitRectInsets[4], 16)
	ok(filters:GetWidth() >= 32 and filters:GetFrameLevel() > list.ShowOfflineButton:GetFrameLevel())
	eq(list.ShowOfflineButton:GetAlpha(), 0)
	w:GuildTab("chat")
	ok(not filters:IsVisible())
	eq(list.ShowOfflineButton:GetAlpha(), 1)
	w:GuildTab("roster")
	eq(list.ShowOfflineButton:GetAlpha(), 0)
	w.chatLockdown = true
	w:GuildUpdate()
	ok(not filters:IsVisible(), "names are secret")
	eq(list.ShowOfflineButton:GetAlpha(), 1, "the game's box meanwhile")
	w.chatLockdown = false
	w:GuildUpdate()
	ns.Set("guildSearch", false)
	ok(not filters:IsVisible())
	eq(list.ShowOfflineButton:GetAlpha(), 1)
	Untouched(w)
end)

test("guild filters: the panel has who shows, and the guild's classes with how many there are", function()
	local w, _, search = Guild()
	w:GuildTab("roster")
	local shown = search.Shown()
	ok(not shown.panel:IsShown())
	shown.filters:Press()
	ok(shown.panel:IsVisible())
	same({ shown.panel:GetPoint(1) }, { "TOPLEFT", shown.filters, "BOTTOMLEFT", 0, -4 })
	ok(shown.panel:GetFrameLevel() > 100, "over the line around the game's list")
	ok(shown.panel.mouse, "nothing under it is clicked")
	local panel = Panel(search)
	same(panel.statuses, { "Everyone*", "Online", "Offline" })
	same(panel.classes, { "Druid 1", "Mage 1", "Priest 1", "Rogue 1", "Warlock 1", "Warrior 37" })
	shown = search.Shown()
	ok(not shown.panel.clear:IsShown(), "nothing to clear")
	local druid, mage, priest = shown.classes[1], shown.classes[2], shown.classes[3]
	same({ select(4, druid:GetPoint(1)) }, { 10, -38 })
	same({ select(4, mage:GetPoint(1)) }, { 140, -38 }, "two columns")
	same({ select(4, priest:GetPoint(1)) }, { 10, -60 })
	eq(shown.panel:GetHeight(), 10 + 20 + 8 + 3 * 22 + 4 + 20 + 4)
	near((druid.name:GetTextColor()), 1, "druid orange")
	near((select(3, druid.name:GetTextColor())), 0x0a / 255)
	same(druid.icon.texCoord, w.env.CLASS_ICON_TCOORDS.DRUID)
	shown.filters:Press()
	ok(not shown.panel:IsShown(), "a second click closes it")
	Untouched(w)
end)

test("guild filters: a click elsewhere closes the panel, one in it doesn't", function()
	local w, _, search = Guild()
	w:GuildTab("roster")
	w:Fire("GLOBAL_MOUSE_DOWN", "LeftButton") -- no panel yet
	Panel(search)
	local shown = search.Shown()
	for _, frame in ipairs({ shown.panel, shown.filters }) do
		w:Hover(frame)
		w:Fire("GLOBAL_MOUSE_DOWN", "LeftButton")
		ok(shown.panel:IsShown())
	end
	w:Hover(shown.box)
	w:Fire("GLOBAL_MOUSE_DOWN", "LeftButton")
	ok(not shown.panel:IsShown())
end)

test("guild filters: Online is the game's own, and Everyone brings the others back", function()
	local w, _, search = Guild()
	local list = w.env.CommunitiesFrame.MemberList
	w:GuildTab("roster")
	Pick(search, "Online")
	eq(list.ShowOfflineButton:GetChecked(), false, "its check box pressed, so the game remembers it")
	eq(#list.sortedMemberList, 40)
	ok(not search.Shown().shown, "the game's own list")
	Untouched(w)
	eq(Label(search), "Online")
	same({ search.Shown().filters.text:GetTextColor() }, { 0.863, 0.655, 0.498, 1 }, "in the accent colour")
	local panel = Panel(search)
	same(panel.statuses, { "Everyone", "Online*", "Offline" })
	same(panel.classes, { "Druid 0", "Mage 1", "Priest 1", "Rogue 0", "Warlock 1", "Warrior 37" }, "those online")
	Pick(search, "Online")
	eq(list.ShowOfflineButton:GetChecked(), false, "a second click changes nothing")
	Pick(search, "Everyone")
	eq(#list.sortedMemberList, 42)
	eq(Label(search), "Filters")
	same({ search.Shown().filters.text:GetTextColor() }, { 1, 1, 1, 1 })
	same(w.guild.messages, {})
	Untouched(w)
end)

test("guild filters: it opens as the game's Show Offline Members is", function()
	local w, _, search = Guild()
	w:GuildTab("roster")
	w:ShowOffline(false)
	eq(Label(search), "Online")
	same(Panel(search).statuses, { "Everyone", "Online*", "Offline" })
	w:ShowOffline(true)
	same(Panel(search).statuses, { "Everyone*", "Online", "Offline" }, "the panel follows it")
end)

test("guild filters: Offline lists only those who are", function()
	local w, _, search = Guild()
	local list = w.env.CommunitiesFrame.MemberList
	w:GuildTab("roster")
	Pick(search, "Online")
	Pick(search, "Offline")
	eq(list.ShowOfflineButton:GetChecked(), true, "the game has to give them")
	same(Names(search.Shown()), { "Thandor Ashby", "Old Friend" })
	Untouched(w, 0)
	eq(Label(search), "Offline")
	local panel = Panel(search)
	same(panel.statuses, { "Everyone", "Online", "Offline*" })
	same(panel.classes, { "Druid 1", "Mage 0", "Priest 0", "Rogue 1", "Warlock 0", "Warrior 0" })
	search.Shown().rows[1]:Press("RightButton")
	same(w.guild.clicks, { "RightButton Thandor Ashby" }, "their menu")
	w.guild.members[3].presence = 0
	w:GuildUpdate()
	same(Names(search.Shown()), { "Brenna Vale", "Thandor Ashby", "Old Friend" }, "the game doesn't know: offline")
	Pick(search, "Everyone")
	ok(not search.Shown().shown)
	Untouched(w)
end)

test("guild filters: classes, one or several, in the roster's order", function()
	local w, _, search = Guild()
	w:GuildTab("roster")
	Pick(search, "Warlock")
	same(Names(search.Shown()), { "Brenna Vale" })
	Untouched(w, 0)
	eq(Label(search), "Warlock")
	Pick(search, "Druid")
	Pick(search, "Mage")
	same(Names(search.Shown()), { "Tim Ashvale", "Brenna Vale", "Thandor Ashby" })
	eq(Label(search), "3 classes")
	same(Panel(search).classes, { "Druid 1*", "Mage 1*", "Priest 1", "Rogue 1", "Warlock 1*", "Warrior 37" })
	ok(search.Shown().panel:IsShown(), "it stays open to pick more")
	Pick(search, "Online")
	same(Names(search.Shown()), { "Tim Ashvale", "Brenna Vale" })
	eq(Label(search), "Online, 3 classes")
	Pick(search, "Warlock")
	Pick(search, "Druid")
	eq(Label(search), "Online, Mage")
	Pick(search, "Mage")
	eq(Label(search), "Online")
	ok(not search.Shown().shown, "no class picked: all of them, in the game's list")
	Untouched(w)
end)

test("guild filters: the search looks among the members they let through", function()
	local w, _, search = Guild()
	w:GuildTab("roster")
	Pick(search, "Mage")
	same(Names(Type(w, search, "ash")), { "Tim Ashvale" })
	Pick(search, "Druid")
	same(Names(search.Shown()), { "Tim Ashvale", "Thandor Ashby" })
	Pick(search, "Online")
	Pick(search, "Mage")
	same(Names(search.Shown()), {})
	eq(search.Shown().empty, "Only offline members match.")
	same(Names(Type(w, search, "")), {}, "a druid, but offline")
	eq(search.Shown().empty, "Only offline members match.")
	eq(Type(w, search, "brenna").empty, "No members found.", "not a druid")
	Pick(search, "Offline")
	eq(search.Shown().empty, "No members found.", "they all count already")
end)

test("guild filters: Clear takes them all off", function()
	local w, _, search = Guild()
	w:GuildTab("roster")
	Pick(search, "Offline")
	Pick(search, "Druid")
	same(Names(search.Shown()), { "Thandor Ashby" })
	eq(Label(search), "Offline, Druid")
	local clear = search.Shown().panel.clear
	ok(clear:IsVisible())
	eq(clear.text:GetText(), "Clear")
	clear:Press()
	eq(Label(search), "Filters")
	ok(not search.Shown().shown)
	ok(not clear:IsShown())
	ok(search.Shown().panel:IsShown())
	Pick(search, "Online")
	ok(clear:IsShown())
	clear:Press()
	eq(w.env.CommunitiesFrame.MemberList.ShowOfflineButton:GetChecked(), true, "the offline members are back")
	Pick(search, "Mage")
	clear:Press()
	ok(not search.Shown().shown, "only a class")
	Untouched(w)
end)

test("guild filters: they stay as you leave the roster; the search and the panel don't", function()
	local w, ns, search = Guild()
	w:GuildTab("roster")
	Pick(search, "Priest")
	Type(w, search, "an")
	w:GuildTab(nil)
	w:GuildTab("roster")
	same(Names(search.Shown()), { "Ana Brindle" })
	eq(search.Shown().box:GetText(), "")
	eq(Label(search), "Priest")
	ok(not search.Shown().panel:IsShown())
	w:GuildTab("chat")
	Untouched(w, 1) -- the members beside the guild's chat: all of them
	w:GuildTab("roster")
	Pick(search, "Offline")
	ns.Set("guildSearch", false)
	Untouched(w)
	ok(not search.Shown().panel:IsVisible())
	ns.Set("guildSearch", true)
	eq(Label(search), "Filters", "switched off: they're gone")
	ok(not search.Shown().shown)
end)

test("guild filters: another filter starts at the top", function()
	local w, _, search = Guild()
	w:GuildTab("roster")
	Pick(search, "Warrior")
	local results = search.Shown().results
	results.scripts.OnMouseWheel(results, -1)
	eq(search.Shown().offset, 3)
	Pick(search, "Mage")
	eq(search.Shown().offset, 0)
	results.scripts.OnMouseWheel(results, -1)
	Pick(search, "Online")
	eq(search.Shown().offset, 0)
	results.scripts.OnMouseWheel(results, -1)
	w:GuildUpdate()
	eq(search.Shown().offset, 3, "kept as the roster updates")
end)

test("guild filters: in combat, what needs the game's check box has to wait", function()
	local w, _, search = Guild()
	local list = w.env.CommunitiesFrame.MemberList
	w:GuildTab("roster")
	Pick(search, "Mage")
	w:EnterCombat()
	Pick(search, "Online")
	eq(list.ShowOfflineButton:GetChecked(), true)
	same(w.guild.messages, { "Not in combat." })
	eq(Label(search), "Mage", "nothing changed")
	Pick(search, "Druid")
	same(Names(search.Shown()), { "Tim Ashvale", "Thandor Ashby" }, "classes are ours")
	Pick(search, "Offline")
	same(Names(search.Shown()), { "Thandor Ashby" }, "so is this: the game shows them already")
	Pick(search, "Everyone")
	eq(#w.guild.messages, 1)
	w:LeaveCombat()
	Pick(search, "Online")
	same(Names(search.Shown()), { "Tim Ashvale" })
	w:EnterCombat()
	search.Shown().panel.clear:Press()
	eq(Label(search), "Online, 2 classes", "Clear would need it too")
	eq(#w.guild.messages, 2)
end)

test("guild filters: a class the game has no name for isn't listed; secret ones aren't counted", function()
	local w, _, search = Guild()
	w.guild.members[4].classID = 99
	w.guild.members[5].classID = nil
	w:GuildTab("roster")
	same(Panel(search).classes, { "Druid 1", "Mage 1", "Priest 1", "Rogue 1", "Warlock 1", "Warrior 35" })
	for i = 1, 42 do
		w.guild.members[i].classID = 8
	end
	w:GuildUpdate()
	same(Panel(search).classes, { "Mage 42" }, "the panel follows the roster")
	eq(search.Shown().panel:GetHeight(), 10 + 20 + 8 + 22 + 4 + 20 + 4)
end)

test("guild search: on the Guild page, off by default", function()
	local w, ns = load()
	local option = Option(w, "guild", "guildSearch")
	eq(option:GetValue(), false)
	option:SetValue(true)
	eq(ns.db.guildSearch, true, "fine without the guild window")
end)
