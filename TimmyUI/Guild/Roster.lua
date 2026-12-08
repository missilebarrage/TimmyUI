-- Guild > Roster search and filters, on the guild window's roster, on the line of Show Offline Members: at the
-- right a search box (part of a name), and at the left, in that box's place, a Filters button. It opens
-- a panel: everyone, who's online or who's offline, and the guild's classes to tick (none: all of them),
-- each with how many there are. The members that fit are listed in the roster's own columns and order.
-- Clicking one is clicking that member in the roster: the game's detail window (rank, notes, removal),
-- or with the right button its menu. Leaving the roster empties the search; the filters stay until
-- they're cleared, or a /reload. Off until switched on (/timmy > Guild).
--
-- Everyone and Online are the game's own Show Offline Members, pressed for you under the Filters button
-- that covers it: the game remembers it, and without another filter the roster is the game's own list.
--
-- Addon code never filters, scrolls or resizes the game's list: rows the game makes with an addon's values
-- in play can't change ranks or notes any more, until a /reload. So the matches are rows of our own over
-- the list, which only turns see-through meanwhile, and what runs in the game's own flow is post-hooks
-- (no scripts on its frames).
--
-- A click reaches the member's own row through the game's secure code: ours are buttons that may act
-- for the game out of combat (InsecureActionButtonTemplate) and press that row. The game's list only has
-- rows for the members in view, so a secure snippet stretches it for the click, down to the member,
-- and puts it back right after. None of that is allowed in combat: the matches show, but a click has
-- to wait.
--
-- The game keeps guild names from addons during boss fights (its chat lockdown): no search then.
local ADDON, ns = ...
local L = ns.L
local Popover = ns.Popover

local GuildRoster = {}
ns.GuildRoster = GuildRoster

local GAME_ADDON = "Blizzard_Communities"
local BOX_WIDTH, FILTERS_WIDTH = 170, 120
local HEIGHT = 20 -- the box's and the button's
local LINE = 42 -- their middle over the list's top, as Show Offline Members'
local COVER = 6 -- how much higher and lower that check box is: the Filters button covers it
local PANEL, PAD = 280, 10
local CLASS_ROW = 22
local ROW = 20
local WHEEL = 3 -- rows a mouse wheel notch scrolls
local BAR = 24 -- the game's scroll bar, right of its list: covered too
local LEVEL = 20 -- frame levels over the game's list
-- The roster's columns: where each starts in a row, and how wide it is (the last one to the row's end).
local COLUMNS = { level = { 4, 40 }, class = { 52, 16 }, name = { 86, 95 }, zone = { 189, 90 }, rank = { 286, 75 } }
local NOTE = 369
-- The roster's own art: a row's band, its glow under the mouse, the class icons.
local BAND, BAND_COORDS = "Interface\\GuildFrame\\GuildFrame", { 0.36230469, 0.38183594, 0.95898438, 0.99804688 }
local GLOW = "Interface\\FriendsFrame\\UI-FriendsFrame-HighlightBar"
local CLASSES = "Interface\\Glues\\CharacterCreate\\UI-CharacterCreate-Classes"
local MAGNIFIER = "common-search-magnifyingglass"
local FILL, EDGE, EDGE_HOVER = { 0, 0, 0, 0.45 }, { 1, 1, 1, 0.15 }, { 1, 1, 1, 0.35 }
local SEGMENT, SEGMENT_ON = { 1, 1, 1, 0.04 }, { 1, 1, 1, 0.14 }
local GREY = { 0.5, 0.5, 0.5 } -- offline
local RED = { 1, 0.1, 0.1 } -- the game's error text

local PRESENCE = Enum and Enum.ClubMemberPresence or { Unknown = 0, OnlineMobile = 2, Offline = 3, Away = 4, Busy = 5 }
local ROLE = Enum and Enum.ClubRoleIdentifier or { Owner = 1, Leader = 2, Moderator = 3 }
local PRESENCE_ICONS = {
	[PRESENCE.Away] = "Interface\\FriendsFrame\\StatusIcon-Away",
	[PRESENCE.Busy] = "Interface\\FriendsFrame\\StatusIcon-DnD",
	[PRESENCE.OnlineMobile] = "Interface\\ChatFrame\\UI-ChatIcon-ArmoryChat",
}
local ROLE_ICONS = {
	[ROLE.Owner] = "Interface\\GroupFrame\\UI-Group-LeaderIcon",
	[ROLE.Leader] = "Interface\\GroupFrame\\UI-Group-LeaderIcon",
	[ROLE.Moderator] = "Interface\\GroupFrame\\UI-Group-AssistantIcon",
}

-- Run by the game's secure code: the bottom of its list to where the attributes say. Reading the
-- height lays the list out at once: its rows are there when this returns.
local STRETCH = [[
	local box = self:GetFrameRef("box")
	box:SetPoint("BOTTOMRIGHT", "$parent", "BOTTOMRIGHT", self:GetAttribute("x"), self:GetAttribute("y"))
	box:GetHeight()
]]

local list, scroll -- the game's member list, and its scrolling part
local box, filters -- the search box, and the button
local panel, statuses, classRows = nil, {}, {} -- what Filters opens
local picked = {} -- the classes to show (class ID -> true); none: all of them
local offlineOnly = false
local results, empty, track, thumb -- the matches over the list
local rows = {}
local matches -- the members found, nil while not searching
local offset = 0 -- matches scrolled past
local handler -- runs STRETCH
local stretched = false
local tainted = false -- the game took rows made this way for an addon's: not again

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

-- Whether `t` is a table the game lets addons read.
local function Readable(t)
	return Plain(t, "table") ~= nil and (not canaccesstable or canaccesstable(t))
end

------------------------------------------------------------------------------
-- The search

-- Whether your guild's roster is on screen.
local function OnRoster()
	if not (list and list.expandedDisplay and list:IsVisible()) then
		return false
	end
	local guild, shown = C_Club.GetGuildClubId(), CommunitiesFrame:GetSelectedClubId()
	return guild ~= nil and not Secret(guild) and not Secret(shown) and shown == guild
end

-- Whether it can be searched and filtered: switched on, and the game lets addons read its names.
local function Searchable()
	if C_ChatInfo and C_ChatInfo.InChatMessagingLockdown and C_ChatInfo.InChatMessagingLockdown() then
		return false
	end
	return ns.db.guildSearch and OnRoster()
end

-- The search as typed: lower case, without spaces around it.
local function Query()
	return (box:GetText():gsub("^%s+", ""):gsub("%s+$", ""):lower())
end

-- Whether the game lists a member with the offline ones.
local function Offline(info)
	local presence = Plain(info.presence, "number")
	return presence == PRESENCE.Offline or presence == PRESENCE.Unknown
end

-- Who shows: "all", "online" (the game leaves the others out itself) or "offline".
local function Status()
	if offlineOnly then
		return "offline"
	end
	return list.showOfflinePlayers and "all" or "online"
end

-- Those of `members` with `query` in their name that the filters let through, in the same order.
local function Matches(members, query)
	local found = {}
	for _, info in ipairs(Readable(members) and members or {}) do
		local name = Readable(info) and Plain(info.name, "string")
		if
			name
			and name:lower():find(query, 1, true)
			and (next(picked) == nil or picked[Plain(info.classID, "number")])
			and (not offlineOnly or Offline(info))
		then
			found[#found + 1] = info
		end
	end
	return found
end

------------------------------------------------------------------------------
-- A click

local function Say(text)
	if UIErrorsFrame then
		UIErrorsFrame:AddMessage(text, RED[1], RED[2], RED[3])
	end
end

-- The member's row in the game's list, or nil: only the members in view have one.
local function GameRow(memberId)
	return scroll:ForEachFrame(function(frame)
		local info = frame.memberInfo
		return info and not frame.isInvitation and info.memberId == memberId and frame or nil
	end)
end

-- Where the bottom right corner of the game's list is held, or nil when that isn't as the game made it.
local function Corner()
	for index = 1, scroll:GetNumPoints() do
		local point, relative, relativePoint, x, y = scroll:GetPoint(index)
		if point == "BOTTOMRIGHT" and relativePoint == point and relative == list then
			return x, y
		end
	end
	return nil
end

local function Unstretch()
	if stretched and not InCombatLockdown() then
		stretched = false
		handler:SetAttribute("y", handler:GetAttribute("home"))
		handler:Execute(STRETCH)
	end
end

-- How many rows the game's list needs for the member's: all down to it from the top; everyone's when the
-- list is scrolled (its top moves as it grows).
local function RowsTo(memberId)
	if scroll:GetScrollPercentage() == 0 then
		for index, info in ipairs(list.sortedMemberList) do
			if info.memberId == memberId then
				return index
			end
		end
	end
	return scroll:GetDataProviderSize()
end

-- Stretches the game's list so that the member has a row (out of combat).
local function Stretch(memberId)
	local x, y = Corner()
	if not x or tainted then
		return
	end
	if not handler then
		handler = CreateFrame("Frame", nil, UIParent, "SecureHandlerBaseTemplate")
		handler:SetFrameRef("box", scroll)
	end
	handler:SetAttribute("x", x)
	handler:SetAttribute("home", y)
	handler:SetAttribute("y", y - ROW * RowsTo(memberId))
	stretched = true
	handler:Execute(STRETCH)
	C_Timer.After(0, Unstretch) -- should the click end in an error, PostClick isn't called
end

-- Before a click on `row`: which row of the game's it presses.
local function PreClick(row)
	row:SetAttribute("clickbutton", nil)
	if InCombatLockdown() then
		return
	end
	local id = row.info.memberId
	local target = GameRow(id)
	if not target then
		Stretch(id)
		target = GameRow(id)
	end
	if target and issecurevariable then
		local secure, by = issecurevariable(target, "memberInfo")
		if not secure and by == ADDON then
			tainted, target = true, nil
		end
	end
	row:SetAttribute("clickbutton", target)
end

local function PostClick(row)
	if InCombatLockdown() then
		Say(L.GUILD_SEARCH_COMBAT)
	elseif not row:GetAttribute("clickbutton") then
		Say(L.GUILD_SEARCH_NO_ROW)
	end
	Unstretch()
end

------------------------------------------------------------------------------
-- The matches

local function Text(row, x, width)
	local text = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	text:SetPoint("LEFT", row, "LEFT", x, 0)
	if width then
		text:SetWidth(width)
	end
	text:SetJustifyH("LEFT")
	text:SetWordWrap(false)
	return text
end

-- Where a member is: the zone, or how long ago they were online.
local function Where(info, presence)
	if presence == PRESENCE.OnlineMobile then
		return COMMUNITIES_PRESENCE_MOBILE_CHAT or ""
	elseif presence == PRESENCE.Offline then
		local year = Plain(info.lastOnlineYear, "number")
		if year and TimeUtil and TimeUtil.GetRecentTimeDate then
			return TimeUtil.GetRecentTimeDate(year, info.lastOnlineMonth, info.lastOnlineDay, info.lastOnlineHour)
		end
		return COMMUNITIES_PRESENCE_OFFLINE or ""
	end
	return Plain(info.zone, "string") or ""
end

-- As the game's: only when a text of the row is cut off.
local function ShowTooltip(row)
	local info = row.info
	if not (row.name:IsTruncated() or row.zone:IsTruncated() or row.rank:IsTruncated() or row.note:IsTruncated()) then
		return
	end
	GameTooltip:SetOwner(row, "ANCHOR_RIGHT")
	GameTooltip:SetText(row.name:GetText(), row.name:GetTextColor())
	GameTooltip:AddLine(row.rank:GetText())
	local race = Plain(info.race, "number") and C_CreatureInfo.GetRaceInfo(info.race)
	if race and row.className then
		GameTooltip:AddLine(L.GUILD_SEARCH_LEVEL:format(row.level:GetText(), race.raceName, row.className), 1, 1, 1)
	end
	GameTooltip:AddLine(row.zone:GetText(), 1, 1, 1)
	if row.note:GetText() ~= "" then
		GameTooltip:AddLine(L.GUILD_SEARCH_NOTE:format(row.note:GetText()), nil, nil, nil, true)
	end
	GameTooltip:Show()
end

--- The look of the game's rows on `row`: the band behind its texts, and the glow under the mouse.
function GuildRoster.Band(row)
	local band = row:CreateTexture(nil, "BACKGROUND")
	band:SetAllPoints()
	band:SetTexture(BAND)
	band:SetTexCoord(unpack(BAND_COORDS))
	local glow = row:CreateTexture(nil, "HIGHLIGHT")
	glow:SetAllPoints()
	glow:SetTexture(GLOW)
	glow:SetBlendMode("ADD")
end

local function NewRow(index)
	local row = CreateFrame("Button", nil, results, "InsecureActionButtonTemplate")
	row:SetHeight(ROW)
	row:SetPoint("TOPLEFT", results, "TOPLEFT", 0, -(index - 1) * ROW)
	row:SetPoint("TOPRIGHT", results, "TOPRIGHT", -BAR, -(index - 1) * ROW)
	row:RegisterForClicks("LeftButtonUp", "RightButtonUp")
	row:SetAttribute("useOnKeyDown", false) -- act on the click's release
	row:SetAttribute("type", "click")
	row:SetScript("PreClick", PreClick)
	row:SetScript("PostClick", PostClick)
	row:SetScript("OnEnter", ShowTooltip)
	row:SetScript("OnLeave", GameTooltip_Hide)
	GuildRoster.Band(row)
	row.level = Text(row, unpack(COLUMNS.level))
	row.class = row:CreateTexture(nil, "ARTWORK")
	row.class:SetSize(COLUMNS.class[2], COLUMNS.class[2])
	row.class:SetPoint("LEFT", row, "LEFT", COLUMNS.class[1], 0)
	row.class:SetTexture(CLASSES)
	row.presence = row:CreateTexture(nil, "ARTWORK")
	row.presence:SetSize(16, 16)
	row.presence:SetPoint("LEFT", row, "LEFT", COLUMNS.name[1], 0)
	row.name = Text(row, unpack(COLUMNS.name))
	row.role = row:CreateTexture(nil, "ARTWORK")
	row.role:SetSize(12, 12)
	row.zone = Text(row, unpack(COLUMNS.zone))
	row.rank = Text(row, unpack(COLUMNS.rank))
	row.note = Text(row, NOTE)
	row.note:SetPoint("RIGHT", row, "RIGHT", -4, 0)
	rows[index] = row
	return row
end

-- The name in its column, between the away or busy icon and the leader's or officer's crown.
local function FillName(row, info, presence)
	local status, role = PRESENCE_ICONS[presence], ROLE_ICONS[Plain(info.role, "number")]
	row.presence:SetShown(status ~= nil)
	row.presence:SetTexture(status)
	row.role:SetShown(role ~= nil)
	row.role:SetTexture(role)
	local x, width = unpack(COLUMNS.name)
	if status then
		x, width = x + 16, width - 20
	end
	if role then
		width = width - (status and 20 or 25)
	end
	row.name:ClearAllPoints()
	row.name:SetPoint("LEFT", row, "LEFT", x, 0)
	row.name:SetWidth(width)
	row.name:SetText(info.name)
	row.role:ClearAllPoints()
	row.role:SetPoint("LEFT", row, "LEFT", x + math.min(width, row.name:GetStringWidth()), 0)
end

local function Fill(row, info)
	local presence = Plain(info.presence, "number")
	local class = Plain(info.classID, "number") and C_CreatureInfo.GetClassInfo(info.classID)
	row.info, row.className = info, class and class.className
	local coords = class and CLASS_ICON_TCOORDS[class.classFile]
	row.class:SetShown(coords ~= nil)
	if coords then
		row.class:SetTexCoord(unpack(coords))
	end
	row.level:SetText(tostring(Plain(info.level, "number") or ""))
	FillName(row, info, presence)
	row.zone:SetText(Where(info, presence))
	row.rank:SetText(Plain(info.guildRank, "string") or "")
	row.note:SetText(Plain(info.memberNote, "string") or "")
	local offline = presence == PRESENCE.Offline
	for _, text in ipairs({ row.level, row.name, row.zone, row.rank, row.note }) do
		if offline then
			text:SetTextColor(GREY[1], GREY[2], GREY[3])
		else
			text:SetTextColor(1, 1, 1)
		end
	end
	local color = class and not offline and RAID_CLASS_COLORS[class.classFile]
	if color then
		row.name:SetTextColor(color.r, color.g, color.b)
	end
end

-- How many rows fit.
local function Room()
	return math.max(1, math.floor(list:GetHeight() / ROW))
end

-- The matches from `offset` on, and the scroll bar when there are more than fit.
local function Layout()
	local room = Room()
	local range = math.max(0, #matches - room)
	offset = math.max(0, math.min(offset, range))
	for index = 1, math.max(room, #rows) do
		local info = index <= room and matches[offset + index]
		if info then
			local row = rows[index] or NewRow(index)
			Fill(row, info)
			row:Show()
		elseif rows[index] then
			rows[index]:Hide()
		end
	end
	track:SetShown(range > 0)
	thumb:SetShown(range > 0)
	if range > 0 then
		local height = room * ROW
		local length = math.max(16, height * room / #matches)
		track:SetHeight(height)
		thumb:SetHeight(length)
		thumb:ClearAllPoints()
		thumb:SetPoint("TOP", track, "TOP", 0, -(height - length) * offset / range)
	end
end

local function OnWheel(_, delta)
	offset = offset - delta * WHEEL
	Layout()
	for _, row in ipairs(rows) do -- another member is under the mouse now
		if row:IsShown() and row:IsMouseOver() then
			GameTooltip:Hide()
			ShowTooltip(row)
		end
	end
end

local function CreateResults()
	results = CreateFrame("Frame", nil, list)
	results:SetPoint("TOPLEFT", list, "TOPLEFT", 0, 0)
	results:SetPoint("BOTTOMRIGHT", list, "BOTTOMRIGHT", BAR, 0)
	results:SetFrameLevel(list:GetFrameLevel() + LEVEL)
	results:EnableMouse(true) -- nothing for the rows under it
	results:EnableMouseWheel(true)
	results:SetScript("OnMouseWheel", OnWheel)
	results:Hide()
	empty = results:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
	empty:SetPoint("TOP", results, "TOP", -BAR / 2, -24)
	track = results:CreateTexture(nil, "ARTWORK")
	track:SetColorTexture(unpack(Popover.COLORS.track))
	track:SetWidth(Popover.BAR)
	track:SetPoint("TOPRIGHT", results, "TOPRIGHT", -12, 0)
	thumb = results:CreateTexture(nil, "OVERLAY")
	thumb:SetColorTexture(unpack(Popover.COLORS.thumb))
	thumb:SetWidth(Popover.BAR)
end

-- Shows `found` over the game's list, or that list again (nil). `note` is for when there are none.
local function Show(found, note)
	matches = found
	if found and not results then
		CreateResults()
	end
	if results then
		results:SetShown(found ~= nil)
		local alpha = found and 0 or 1
		scroll:SetAlpha(alpha)
		list.ScrollBar:SetAlpha(alpha)
	end
	if found then
		empty:SetText(#found == 0 and note or "")
		Layout()
	end
end

------------------------------------------------------------------------------
-- The filters' panel

local Update

-- The guild's classes, by name: { id, name, file, count }, counting the members the status shows.
local function Classes()
	local status, byID, out = Status(), {}, {}
	for _, info in ipairs(Readable(list.allMemberList) and list.allMemberList or {}) do
		local id = Readable(info) and Plain(info.classID, "number")
		local class = id and byID[id]
		if id and not class then
			local known = C_CreatureInfo.GetClassInfo(id)
			if known then
				class = { id = id, name = known.className, file = known.classFile, count = 0 }
				byID[id], out[#out + 1] = class, class
			end
		end
		if class and (status == "all" or (status == "offline") == Offline(info)) then
			class.count = class.count + 1
		end
	end
	table.sort(out, function(a, b)
		return a.name < b.name
	end)
	return out
end

-- Before a click on a status: whether the game's Show Offline Members has to change for it.
local function StatusPreClick(button)
	button.press = (button.status ~= "online") ~= (list.showOfflinePlayers == true)
	button:SetAttribute("clickbutton", button.press and list.ShowOfflineButton or nil)
end

local function StatusPostClick(button)
	if button.press and InCombatLockdown() then
		Say(L.GUILD_SEARCH_COMBAT)
		return
	end
	offlineOnly = button.status == "offline"
	if button.clears then
		picked = {}
	end
	offset = 0
	Update()
end

-- A button that picks `status`: it may act for the game out of combat, as the matches' rows.
local function StatusButton(status, text)
	local button = CreateFrame("Button", nil, panel, "InsecureActionButtonTemplate")
	button.status = status
	button:RegisterForClicks("LeftButtonUp")
	button:SetAttribute("useOnKeyDown", false)
	button:SetAttribute("type", "click")
	button:SetScript("PreClick", StatusPreClick)
	button:SetScript("PostClick", StatusPostClick)
	button.text = button:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	button.text:SetPoint("CENTER", button, "CENTER", 0, 0)
	button.text:SetText(text)
	return button
end

local function ClassRow(index)
	local row = CreateFrame("Button", nil, panel)
	local column, line = (index - 1) % 2, math.floor((index - 1) / 2)
	local width = (PANEL - 2 * PAD) / 2
	row:SetSize(width, CLASS_ROW)
	row:SetPoint("TOPLEFT", panel, "TOPLEFT", PAD + column * width, -(PAD + HEIGHT + 8 + line * CLASS_ROW))
	local glow = row:CreateTexture(nil, "HIGHLIGHT")
	glow:SetAllPoints()
	glow:SetColorTexture(1, 1, 1, 0.06)
	row.check = Popover.CheckBox(row, 12)
	row.check:SetPoint("LEFT", row, "LEFT", 4, 0)
	row.icon = row:CreateTexture(nil, "ARTWORK")
	row.icon:SetSize(14, 14)
	row.icon:SetPoint("LEFT", row, "LEFT", 23, 0)
	row.icon:SetTexture(CLASSES)
	row.name = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	row.name:SetPoint("LEFT", row, "LEFT", 42, 0)
	row.count = row:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
	row.count:SetPoint("RIGHT", row, "RIGHT", -10, 0)
	row:SetScript("OnClick", function()
		picked[row.class.id] = not picked[row.class.id] or nil
		offset = 0
		Update()
	end)
	classRows[index] = row
	return row
end

local function FillPanel()
	local status = Status()
	for _, button in ipairs(statuses) do
		local on = button.status == status
		button.fill:SetColorTexture(unpack(on and SEGMENT_ON or SEGMENT))
		if on then
			button.text:SetTextColor(Popover.Accent())
		else
			button.text:SetTextColor(1, 1, 1)
		end
	end
	local classes = Classes()
	for index, class in ipairs(classes) do
		local row = classRows[index] or ClassRow(index)
		row.class = class
		row.check.tick:SetShown(picked[class.id] == true)
		local coords, color = CLASS_ICON_TCOORDS[class.file], RAID_CLASS_COLORS[class.file]
		row.icon:SetShown(coords ~= nil)
		if coords then
			row.icon:SetTexCoord(unpack(coords))
		end
		row.name:SetText(class.name)
		if color then
			row.name:SetTextColor(color.r, color.g, color.b)
		end
		row.count:SetText(tostring(class.count))
		row:Show()
	end
	for index = #classes + 1, #classRows do
		classRows[index]:Hide()
	end
	panel.clear:SetShown(status ~= "all" or next(picked) ~= nil)
	panel:SetHeight(PAD + HEIGHT + 8 + math.ceil(#classes / 2) * CLASS_ROW + 4 + HEIGHT + 4)
end

local function CreatePanel()
	panel = CreateFrame("Frame", nil, list)
	panel:SetWidth(PANEL)
	panel:SetPoint("TOPLEFT", filters, "BOTTOMLEFT", 0, -4)
	-- Over the matches, and over the line the game draws around its list.
	local inset = list.InsetFrame
	panel:SetFrameLevel(math.max(list:GetFrameLevel() + 2 * LEVEL, inset and inset:GetFrameLevel() + 10 or 0))
	panel:EnableMouse(true)
	panel:Hide()
	Popover.Fill(panel, Popover.COLORS.panel)
	Popover.Border(panel, EDGE)
	local width = (PANEL - 2 * PAD - 8) / 3
	for index, status in ipairs({
		{ "all", L.GUILD_FILTER_ALL },
		{ "online", L.GUILD_FILTER_ONLINE },
		{ "offline", L.GUILD_FILTER_OFFLINE },
	}) do
		local button = StatusButton(status[1], status[2])
		button:SetSize(width, HEIGHT)
		button:SetPoint("TOPLEFT", panel, "TOPLEFT", PAD + (index - 1) * (width + 4), -PAD)
		button.fill = Popover.Fill(button, SEGMENT)
		local glow = button:CreateTexture(nil, "HIGHLIGHT")
		glow:SetAllPoints()
		glow:SetColorTexture(1, 1, 1, 0.06)
		statuses[index] = button
	end
	panel.clear = StatusButton("all", L.GUILD_FILTER_CLEAR)
	panel.clear.clears = true
	panel.clear:SetSize(60, HEIGHT)
	panel.clear:SetPoint("BOTTOMRIGHT", panel, "BOTTOMRIGHT", -PAD, 4)
	panel.clear.text:ClearAllPoints()
	panel.clear.text:SetPoint("RIGHT", panel.clear, "RIGHT", 0, 0)
	panel.clear:SetAlpha(Popover.GLYPH_ALPHA)
	panel.clear:SetScript("OnEnter", function(self)
		self:SetAlpha(1)
	end)
	panel.clear:SetScript("OnLeave", function(self)
		self:SetAlpha(Popover.GLYPH_ALPHA)
	end)
end

------------------------------------------------------------------------------
-- The line over the roster

local function Recolor(edges, ...)
	for _, edge in ipairs(edges) do
		edge:SetColorTexture(...)
	end
end

local function CreateFilters()
	filters = CreateFrame("Button", nil, list)
	filters:SetSize(FILTERS_WIDTH, HEIGHT)
	filters:SetPoint("LEFT", list, "TOPLEFT", 0, LINE)
	filters:SetFrameLevel(list:GetFrameLevel() + LEVEL)
	filters:SetHitRectInsets(0, 0, -COVER, -COVER) -- the game's check box under it isn't clicked
	Popover.Fill(filters, FILL)
	local edges = Popover.Border(filters, EDGE)
	filters.text = filters:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	filters.text:SetPoint("LEFT", filters, "LEFT", 8, 0)
	filters.text:SetPoint("RIGHT", filters, "RIGHT", -22, 0)
	filters.text:SetJustifyH("LEFT")
	filters.text:SetWordWrap(false)
	ns.Widgets.Chevron(filters, "down", 0.6):SetPoint("RIGHT", filters, "RIGHT", -8, 0)
	filters:SetScript("OnEnter", function()
		Recolor(edges, unpack(EDGE_HOVER))
	end)
	filters:SetScript("OnLeave", function()
		Recolor(edges, unpack(EDGE))
	end)
	filters:SetScript("OnClick", function()
		panel:SetShown(not panel:IsShown())
		Update()
	end)
	CreatePanel()
end

-- What the Filters button says: the filters in use, in the accent colour, or its name.
local function NameFilters()
	local status, parts, classes, only = Status(), {}, 0, nil
	if status ~= "all" then
		parts[1] = status == "online" and L.GUILD_FILTER_ONLINE or L.GUILD_FILTER_OFFLINE
	end
	for id in pairs(picked) do
		classes, only = classes + 1, id
	end
	if classes == 1 then
		local class = C_CreatureInfo.GetClassInfo(only)
		parts[#parts + 1] = class and class.className
	elseif classes > 1 then
		parts[#parts + 1] = L.GUILD_FILTER_CLASSES:format(classes)
	end
	if #parts > 0 then
		filters.text:SetText(table.concat(parts, ", "))
		filters.text:SetTextColor(Popover.Accent())
	else
		filters.text:SetText(L.GUILD_FILTERS)
		filters.text:SetTextColor(1, 1, 1)
	end
end

local function CreateBox()
	box = CreateFrame("EditBox", nil, list)
	box:SetSize(BOX_WIDTH, HEIGHT)
	box:SetFrameLevel(list:GetFrameLevel() + LEVEL)
	box:SetAutoFocus(false)
	box:SetMaxLetters(40)
	box:SetFontObject(GameFontHighlightSmall)
	box:SetTextInsets(22, 20, 0, 0)
	Popover.Fill(box, FILL)
	local edges = Popover.Border(box, EDGE)
	local icon = box:CreateTexture(nil, "OVERLAY")
	icon:SetSize(10, 10)
	icon:SetPoint("LEFT", box, "LEFT", 7, 0)
	if Popover.HasAtlas(MAGNIFIER) then
		icon:SetAtlas(MAGNIFIER)
		icon:SetVertexColor(0.6, 0.6, 0.6)
	end
	box.hint = box:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
	box.hint:SetPoint("LEFT", box, "LEFT", 22, 0)
	box.hint:SetText(L.GUILD_SEARCH_HINT)
	box.clear = CreateFrame("Button", nil, box)
	box.clear:SetSize(18, 18)
	box.clear:SetPoint("RIGHT", box, "RIGHT", -1, 0)
	Popover.CloseGlyph(box.clear)
	box.clear:SetScript("OnClick", GuildRoster.Clear)
	box.clear:Hide()
	box:SetScript("OnTextChanged", function()
		offset = 0
		Update()
	end)
	box:SetScript("OnEnterPressed", box.ClearFocus)
	box:SetScript("OnEscapePressed", GuildRoster.Clear)
	box:SetScript("OnEditFocusGained", function()
		Recolor(edges, Popover.Accent())
	end)
	box:SetScript("OnEditFocusLost", function()
		Recolor(edges, unpack(EDGE))
	end)
end

-- The box at the roster's top right, left of the game's own dropdown when it shows one there.
local function PlaceBox()
	local dropdown = CommunitiesFrame.GuildMemberListDropdown
	box:ClearAllPoints()
	if dropdown and dropdown:IsShown() then
		box:SetPoint("RIGHT", dropdown, "LEFT", -8, 0)
	else
		box:SetPoint("RIGHT", list, "TOPRIGHT", 0, LINE)
	end
end

-- Follows the roster, the search and the filters: after each change of one.
function Update()
	local searchable = list ~= nil and Searchable()
	if searchable and not box then
		CreateBox()
		CreateFilters()
	end
	if not box then
		return
	end
	box:SetShown(searchable)
	filters:SetShown(searchable)
	if list.ShowOfflineButton then
		list.ShowOfflineButton:SetAlpha(searchable and 0 or 1) -- Filters is in its place
	end
	if not searchable then
		panel:Hide()
		if box:GetText() ~= "" then
			box:SetText("")
		end
		Show(nil)
		return
	end
	PlaceBox()
	box.hint:SetShown(box:GetText() == "")
	box.clear:SetShown(box:GetText() ~= "")
	NameFilters()
	if panel:IsShown() then
		FillPanel()
	end
	local query = Query()
	local whole = query == "" and not offlineOnly and next(picked) == nil
	if whole or not scroll:IsShown() then -- hidden while the game fetches the members
		Show(nil)
		return
	end
	local found = Matches(list.sortedMemberList, query)
	local offline = #found == 0 and #Matches(list.allMemberList, query) > 0
	Show(found, offline and L.GUILD_SEARCH_OFFLINE or L.GUILD_SEARCH_NONE)
end

--- Empties the search, and closes the filters' panel (they stay as they are).
function GuildRoster.Clear()
	if box then
		panel:Hide()
		box:SetText("")
		box:ClearFocus()
		Update()
	end
end

-- The guild window's addon may load with the game or on the window's first opening.
local function Attach()
	local members = CommunitiesFrame and CommunitiesFrame.MemberList
	if
		list
		or not ns.db.guildSearch
		or not (members and members.ScrollBox and members.RefreshListDisplay and members.SetExpandedDisplay)
	then
		return
	end
	list, scroll = members, members.ScrollBox
	hooksecurefunc(list, "SetExpandedDisplay", function() -- the roster opened, or another tab
		GuildRoster.Clear()
		Update()
	end)
	hooksecurefunc(list, "RefreshListDisplay", Update)
end

function GuildRoster.Init()
	Attach()
	ns.RegisterEvent("ADDON_LOADED", function(name)
		if name == GAME_ADDON then
			Attach()
		end
	end)
	-- Names become secret, or readable again (announced a moment before it applies).
	ns.RegisterEvent("ADDON_RESTRICTION_STATE_CHANGED", function()
		C_Timer.After(0, Update)
	end)
	-- A click elsewhere closes the filters' panel.
	ns.RegisterEvent("GLOBAL_MOUSE_DOWN", function()
		if panel and panel:IsShown() and not (panel:IsMouseOver() or filters:IsMouseOver()) then
			panel:Hide()
		end
	end)
	ns.On("SETTING_CHANGED", function(key)
		if key == "guildSearch" then
			if not ns.db.guildSearch then
				picked, offlineOnly = {}, false
			end
			Attach()
			Update()
		end
	end)
end

--- For tests: { box, filters, panel, statuses, classes = its rows shown, results (frames), shown (the
--- matches), empty (text), rows = those shown, offset, track, thumb }.
function GuildRoster.Shown()
	local out = { box = box, filters = filters, panel = panel, statuses = statuses, results = results }
	out.shown, out.offset, out.rows, out.classes = results ~= nil and results:IsShown(), offset, {}, {}
	if out.shown then
		out.empty, out.track, out.thumb = empty:GetText(), track, thumb
	end
	for from, into in pairs({ [rows] = out.rows, [classRows] = out.classes }) do
		for _, row in ipairs(from) do
			if row:IsVisible() then
				into[#into + 1] = row
			end
		end
	end
	return out
end
