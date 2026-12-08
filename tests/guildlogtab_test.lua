-- Guild > Changelog on the guild window: its tab below Info, and the page it lays over the game's
-- (Guild/LogTab.lua). The harness fails a test whose addon code switches the window's pages, or places, sizes,
-- shows or scripts the parts on them.

local TIM = { name = "Tim Ashvale", classID = 8, level = 60, guildRank = "Guild Master" }
local ANA = { name = "Ana Brindle", classID = 5, level = 60, guildRank = "Officer" }
local BRENNA = { name = "Brenna Vale", classID = 9, level = 58, guildRank = "Initiate" }

-- A world with the changelog on, after its first look; `joined`: Brenna joined since.
local function Play(options, sv, joined)
	options = options or {}
	options.guild = { TIM, ANA }
	local w, ns = load(options, sv or { guildLog = true })
	w:Advance(10)
	if joined then
		w.guild.members = { TIM, ANA, BRENNA }
		w:Fire("GUILD_ROSTER_UPDATE", false)
		w:Advance(2)
	end
	return w, ns, ns.GuildLogTab
end

-- The parts of the game's page that show, and those that are see-through.
local function Parts(w)
	local shown, clear = {}, {}
	local frame = w.env.CommunitiesFrame
	for _, name in ipairs({
		"CommunitiesList",
		"MemberList",
		"Chat",
		"ChatEditBox",
		"ApplicantList",
		"GuildDetailsFrame",
		"GuildLogButton",
		"CommunitiesControlFrame",
	}) do
		if frame[name]:IsShown() then
			table.insert(frame[name]:GetAlpha() > 0 and shown or clear, name)
		end
	end
	return shown, clear
end

-- The tabs that look picked.
local function Picked(w, log)
	local out = {}
	for _, name in ipairs({ "ChatTab", "RosterTab", "GuildInfoTab", "GuildPreferredPlaySettingsTab" }) do
		if w.env.CommunitiesFrame[name]:GetChecked() then
			out[#out + 1] = name
		end
	end
	if log.Shown().tab:GetChecked() then
		out[#out + 1] = "Changelog"
	end
	return out
end

local function Names(log)
	local out = {}
	for i, row in ipairs(log.Shown().rows) do
		out[i] = row.sign .. (row.name:match("|c%x%x%x%x%x%x%x%x(.-)|r"))
	end
	return out
end

test("guild changelog tab: below Info while the changelog is on; the game's next tab moves down", function()
	local w, ns, log = Play(nil, {})
	local frame = w.env.CommunitiesFrame
	local under = frame.GuildPreferredPlaySettingsTab
	w:GuildTab("roster")
	eq(log.Shown().tab, nil, "off")
	same({ under:GetPoint(1) }, { "TOPLEFT", frame.GuildInfoTab, "BOTTOMLEFT", 0, -20 })
	ns.Set("guildLog", true)
	local tab = log.Shown().tab
	ok(tab:IsVisible(), "at once, the window open")
	same({ tab:GetPoint(1) }, { "TOPLEFT", frame.GuildInfoTab, "BOTTOMLEFT", 0, -20 }, "as far as the others")
	same({ under:GetPoint(1) }, { "TOPLEFT", tab, "BOTTOMLEFT", 0, -20 })
	eq(under:GetNumPoints(), 1)
	same({ tab:GetSize() }, { 32, 32 })
	eq(tab:GetFrameLevel(), 510, "as the others")
	eq(tab.Icon:GetTexture(), "Interface\\Icons\\INV_Misc_Book_09")
	eq(tab:GetRegions():GetAlpha(), 1, "in the game's own look")
	eq(tab.box, nil)
	ok(not log.Shown().open)
	same(Picked(w, log), { "RosterTab" })
	ns.Set("guildLog", false)
	ok(not tab:IsShown())
	same({ under:GetPoint(1) }, { "TOPLEFT", frame.GuildInfoTab, "BOTTOMLEFT", 0, -20 }, "back in its place")
	ns.Set("guildLog", true)
	ok(tab:IsShown())
	eq(select(2, under:GetPoint(1)), tab)
end)

test("guild changelog tab: where Info is: a guild's pages, not other communities' nor the small window", function()
	local w, _, log = Play()
	w:GuildTab("chat")
	local tab = log.Shown().tab
	ok(tab:IsVisible())
	for _, page in ipairs({ "roster", "info", "applicants" }) do
		w:GuildTab(page)
		ok(tab:IsVisible(), page)
	end
	w:GuildTab("minimized")
	ok(not tab:IsVisible())
	w:GuildTab("roster")
	ok(tab:IsVisible())
	w.guild.selected = 12
	local frame = w.env.CommunitiesFrame
	w:AsGame(frame.UpdateCommunitiesTabs, frame)
	ok(not tab:IsVisible(), "another community")
end)

test("guild changelog tab: its page takes the place of the game's", function()
	local w, _, log = Play(nil, nil, true)
	local frame = w.env.CommunitiesFrame
	w:GuildTab("roster")
	w.sounds = {}
	log.Shown().tab:Press()
	local shown = log.Shown()
	ok(shown.open)
	same(w.sounds, { 856 }, "the tabs' click")
	eq(shown.title, "Changelog")
	eq(shown.since, "Since November 21")
	same(shown.titles, { "TODAY" })
	same(Names(log), { "+Brenna Vale" })
	same({ shown.rows[1].how, shown.rows[1].when }, { "joined", "10:29 PM" })
	local there, clear = Parts(w)
	same(there, { "CommunitiesList" }, "the communities at the left stay")
	same(clear, { "MemberList", "CommunitiesControlFrame" }, "the rest is there, but see-through")
	same(Picked(w, log), { "Changelog" })
	local page = shown.page
	same({ page:GetPoint(1) }, { "TOPLEFT", frame.CommunitiesList, "TOPRIGHT", 0, 0 })
	same({ page:GetPoint(2) }, { "BOTTOMRIGHT", frame, "BOTTOMRIGHT", 0, 0 })
	ok(page:GetFrameLevel() > 1200, "over the chat's edit box too")
	ok(page.mouse and page.mouseWheel, "what is under it doesn't hear the mouse")
	same({ page.title:GetPoint(1) }, { "LEFT", frame, "TOPLEFT", 196, -42 })
	same({ page.since:GetPoint(1) }, { "RIGHT", frame, "TOPLEFT", 788, -42 }, "over the list's right edge")
	same({ shown.scroll:GetPoint(1) }, { "TOPLEFT", frame, "TOPLEFT", 196, -66 })
	same({ shown.scroll:GetSize() }, { 592, 326 }, "down to the window's bottom bar")
	log.Shown().tab:Press()
	ok(log.Shown().open, "a second click changes nothing")
	same(Picked(w, log), { "Changelog" })
	same((select(2, Parts(w))), { "MemberList", "CommunitiesControlFrame" })
end)

test("guild changelog tab: any of the game's tabs brings the game's page back, also the one it was on", function()
	local w, _, log = Play(nil, nil, true)
	for _, case in ipairs({
		{ "roster", "RosterTab", { "CommunitiesList", "MemberList", "CommunitiesControlFrame" } },
		{ "chat", "RosterTab", { "CommunitiesList", "MemberList", "CommunitiesControlFrame" } },
		{ "info", "ChatTab", { "CommunitiesList", "MemberList", "Chat", "ChatEditBox", "CommunitiesControlFrame" } },
		{ "chat", "ChatTab", { "CommunitiesList", "MemberList", "Chat", "ChatEditBox", "CommunitiesControlFrame" } },
		{
			"applicants",
			"GuildInfoTab",
			{
				"CommunitiesList",
				"GuildDetailsFrame",
				"GuildLogButton",
				"CommunitiesControlFrame",
			},
		},
	}) do
		local from, tab, parts = unpack(case)
		w:GuildTab(from)
		log.Shown().tab:Press()
		ok(log.Shown().open, from)
		same(Picked(w, log), { "Changelog" }, from)
		w:ClickGuildTab(tab)
		ok(not log.Shown().open, from .. ", " .. tab)
		same(Picked(w, log), { tab })
		local shown, clear = Parts(w)
		same(shown, parts, from .. ", " .. tab)
		same(clear, {})
	end
end)

test("guild changelog tab: a part's own opacity comes back", function()
	local w, _, log = Play()
	w:GuildTab("roster")
	local control = w.env.CommunitiesFrame.CommunitiesControlFrame
	control:SetAlpha(0.4)
	log.Shown().tab:Press()
	eq(control:GetAlpha(), 0)
	w:ClickGuildTab("RosterTab")
	eq(control:GetAlpha(), 0.4)
	control:SetAlpha(0.7)
	log.Shown().tab:Press()
	w:ClickGuildTab("RosterTab")
	eq(control:GetAlpha(), 0.7, "as it was this time")
end)

test("guild changelog tab: the page stays as the game refreshes its tabs", function()
	local w, _, log = Play()
	local frame = w.env.CommunitiesFrame
	w:GuildTab("roster")
	log.Shown().tab:Press()
	w:AsGame(frame.UpdateCommunitiesTabs, frame)
	ok(log.Shown().open)
	same(Picked(w, log), { "Changelog" })
	w.guild.selected = 12
	w:AsGame(frame.UpdateCommunitiesTabs, frame)
	ok(not log.Shown().open, "another community picked at the left")
	same(Picked(w, log), { "RosterTab" })
	same((select(2, Parts(w))), {})
end)

test("guild changelog tab: closing the window, making it small or switching it off ends the page", function()
	local w, ns, log = Play()
	w:GuildTab("roster")
	log.Shown().tab:Press()
	w:GuildTab(nil)
	same((select(2, Parts(w))), {})
	w:AsGame(w.env.CommunitiesFrame.Show, w.env.CommunitiesFrame)
	ok(not log.Shown().open, "it opens on the game's page again")
	same(Picked(w, log), { "RosterTab" })
	log.Shown().tab:Press()
	w:GuildTab("minimized")
	ok(not log.Shown().open)
	same((select(2, Parts(w))), {})
	w:GuildTab("roster")
	log.Shown().tab:Press()
	ns.Set("guildLog", false)
	ok(not log.Shown().open)
	same((select(2, Parts(w))), {})
	same(Picked(w, log), { "RosterTab" })
end)

test("guild changelog tab: the game's mark for news until you have seen it", function()
	local w, ns, log = Play()
	w:GuildTab("roster")
	local tab = log.Shown().tab
	ok(not tab.mark:IsShown())
	eq(tab.mark:GetAtlas(), "communities-icon-notification")
	same({ tab.mark:GetPoint(1) }, { "CENTER", tab, "TOPRIGHT", 0, 0 })
	local function Tooltip()
		w:Hover(nil)
		w.tooltip = {}
		w:Hover(tab)
		local lines = {}
		for _, call in ipairs(w.tooltip) do
			if call[1] == "SetText" or call[1] == "AddLine" then
				lines[#lines + 1] = call[2]
			end
		end
		return lines
	end
	same(Tooltip(), { "Changelog" })
	w.afk = true
	w.guild.members = { TIM }
	w:Fire("GUILD_ROSTER_UPDATE", false)
	w:Advance(2)
	ok(tab.mark:IsShown())
	same(Tooltip(), { "Changelog", "1 new" })
	tab:Press()
	same(log.Shown().titles, { "WHILE YOU WERE AWAY" })
	ok(tab.mark:IsShown(), "while you look")
	w:ClickGuildTab("RosterTab")
	ok(not tab.mark:IsShown())
	eq(ns.GuildLog.New(), 0)
	tab:Press()
	same(log.Shown().titles, { "TODAY" })
end)

test("guild changelog tab: an open page follows the log, and says when there's nothing in it", function()
	local w, _, log = Play()
	w:GuildTab("roster")
	log.Shown().tab:Press()
	eq(log.Shown().empty, "No one has joined or left since November 21.")
	eq(log.Shown().since, "", "said already")
	w.guild.members = { TIM }
	w:Fire("GUILD_ROSTER_UPDATE", false)
	w:Advance(2)
	same(Names(log), { "–Ana Brindle" })
	eq(log.Shown().since, "Since November 21")
	eq(log.Shown().empty, "")
end)

test("guild changelog tab: rows in the roster's look, in columns, with their tooltip; it scrolls", function()
	local w, ns, log = Play()
	local entries, now = ns.GuildLog.Guild().log, w.env.time()
	for i = 1, 100 do
		entries[i] = { at = now - 1000 + i, joined = true, name = "Recruit " .. i, class = "MAGE" }
	end
	w:GuildTab("roster")
	log.Shown().tab:Press()
	local shown = log.Shown()
	local row = shown.rows[1].frame
	eq(row:GetWidth(), 592, "as wide as the roster's")
	local band, glow = row:GetRegions()
	eq(band:GetTexture(), "Interface\\GuildFrame\\GuildFrame")
	eq(glow:GetTexture(), "Interface\\FriendsFrame\\UI-FriendsFrame-HighlightBar")
	local columns = {}
	for i, text in ipairs({ row.sign, row.name, row.how, row.when }) do
		columns[i] = select(4, text:GetPoint(1))
	end
	same(columns, { 4, 18, 300, 480 })
	w.tooltip = {}
	w:Hover(row)
	eq(w.tooltip[2][2], "|cff3fc7ebRecruit 100|r")
	eq(shown.range, 22 + 100 * 20 - 326)
	shown.scroll.scripts.OnMouseWheel(shown.scroll, -1)
	eq(log.Shown().offset, 60)
	w:ClickGuildTab("RosterTab")
	log.Shown().tab:Press()
	eq(log.Shown().offset, 0, "opened again: from the top")
end)

test("guild changelog tab: the changelog's own window beside it has the same list", function()
	local w, ns, log = Play(nil, nil, true)
	w:GuildTab("roster")
	log.Shown().tab:Press()
	w:Slash("guild")
	ok(ns.GuildLogWindow.IsShown() and log.Shown().open)
	eq(#ns.GuildLogWindow.Shown().rows, 1)
	eq(#log.Shown().rows, 1)
	local window, tab = ns.GuildLogWindow.Shown().rows[1].frame, log.Shown().rows[1].frame
	ok(window ~= tab, "rows of its own")
	eq(window:GetWidth(), 480)
end)

test("guild changelog tab: flat where a skin took the art off the game's tabs", function()
	local w, _, log = Play()
	local frame = w.env.CommunitiesFrame
	w:GuildTab("roster")
	local tab = log.Shown().tab
	eq(tab.box, nil)
	for _, name in ipairs({ "ChatTab", "RosterTab", "GuildInfoTab" }) do -- as EllesmereUI's skin, a moment later
		frame[name]:GetRegions():SetAlpha(0)
	end
	w:Advance(0.05)
	ok(tab.box:IsVisible())
	same({ tab.box:GetPoint(1) }, { "TOPLEFT", tab.Icon, "TOPLEFT", -2, 2 }, "a box around the icon")
	same({ tab.box:GetPoint(2) }, { "BOTTOMRIGHT", tab.Icon, "BOTTOMRIGHT", 2, -2 })
	ok(tab.box:GetFrameLevel() < tab:GetFrameLevel())
	eq(tab:GetRegions():GetAlpha(), 0, "the game's art off")
	eq(tab:GetHighlightTexture():GetAlpha(), 0)
	eq(tab.Icon:GetAlpha(), 1)
	eq(tab.mark:GetAlpha(), 1)
	same(tab.Icon.texCoord, { 0.12, 0.88, 0.12, 0.88 })
	local box = tab.box
	w:GuildTab("info")
	eq(tab.box, box, "once")
	-- Or much later.
	w, _, log = Play()
	w:GuildTab("roster")
	w:Advance(5)
	w.env.CommunitiesFrame.GuildInfoTab:GetRegions():SetAlpha(0)
	w:GuildTab("info")
	ok(log.Shown().tab.box, "with the next page")
end)

test("guild changelog tab: with the roster's search and filters on too", function()
	local w, ns, log = Play(nil, { guildLog = true, guildSearch = true }, true)
	w:GuildTab("roster")
	w:Type(ns.GuildRoster.Shown().box, "ana")
	log.Shown().tab:Press()
	ok(log.Shown().page:GetFrameLevel() > ns.GuildRoster.Shown().panel:GetFrameLevel(), "over them")
	eq(w:EffectiveAlpha(ns.GuildRoster.Shown().box), 0, "see-through with the roster")
	w:ClickGuildTab("RosterTab")
	eq(#ns.GuildRoster.Shown().rows, 1, "the search as it was")
	ns.GuildRoster.Shown().rows[1]:Press("LeftButton")
	same(w.guild.clicks, { "LeftButton Ana Brindle" }, "and nothing blocked")
end)

test("guild changelog tab: in combat too; the guild window's addon loading later is fine", function()
	local w, _, log = Play({ guildLater = true }, nil, true)
	eq(log.Shown().tab, nil)
	w:LoadGuildWindow()
	w:GuildTab("chat")
	w:EnterCombat()
	log.Shown().tab:Press()
	same(Names(log), { "+Brenna Vale" })
	w:ClickGuildTab("ChatTab")
	ok(not log.Shown().open)
	w:LeaveCombat()
end)

test("guild changelog tab: a guild window without those tabs is left alone", function()
	local w = World.new({ guild = { TIM, ANA } })
	w.env.CommunitiesFrame.GuildInfoTab = nil
	local ns = w:Load(ROOT, { guildLog = true })
	w:Advance(10)
	eq(ns.GuildLogTab.Shown().tab, nil)
	ok(not ns.GuildLogTab.Shown().open)
	same(w.errors, {})
end)

test("guild changelog tab: without the tab below Info", function()
	local w = World.new({ guild = { TIM, ANA } })
	w.env.CommunitiesFrame.GuildPreferredPlaySettingsTab = nil
	local frame = w.env.CommunitiesFrame
	frame.UpdateCommunitiesTabs = function(f)
		f.GuildInfoTab:SetShown(true)
	end
	local ns = w:Load(ROOT, { guildLog = true })
	w:Advance(10)
	w:AsGame(frame.Show, frame)
	ok(ns.GuildLogTab.Shown().tab:IsVisible())
	same(w.errors, {})
end)
