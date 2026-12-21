-- Loot rolls: a small see-through panel with a row per group loot roll: the item, and on its right
-- how many picked each choice ("1x [Need] 3x [Greed] 1x [Pass]", the game's roll icons); once the
-- roll is over, who won it just left of those (a green check and their name in their class color).
-- Click a row to open (or close) who rolled what under it: each player's choice and roll, the
-- winner ticked, and who is still choosing; "Show all rolls" opens every row. New rows go below the
-- others or above them (Grow direction). A row leaves the panel a set time after its roll ends (20
-- seconds unless changed, /timmy > Loot). Hover a row for the item's tooltip; Shift-drag
-- to move the panel. Only the rows take the mouse. A dice button sits above the rows, empty or
-- not (at the top of a panel that grows down, the rows under it; on the newest row of one that
-- grows up): a click opens this instance's loot rolls (LootHistory.lua).
--
-- The rolls come from the game's loot history, the data of its own Loot History window:
-- LOOT_HISTORY_UPDATE_DROP(encounterID, lootListKey) fires on every choice and roll, and a
-- roll has ended once its drop has a winner or everyone passed.
local _, ns = ...
local L = ns.L
local Feed = ns.Feed

local LootRolls = {}
ns.LootRolls = LootRolls

local GAP = 4 -- between a line's left and right parts
local WINNER_GAP = 8 -- between an item's winner and its counts
local ITEM_GAP = 2
local FADE = 1 -- an item fades out over the last second of its time
local MAX_ITEMS = 8
local STALE = 300 -- a roll that never ends (the group broke up) leaves after this long without news
local CLICK_SLOP = 5 -- how far the cursor may move during a click (screen pixels)
local BUTTON = 24 -- the dice button's size
local DICE_GAP = 4 -- between the dice button and the rows
local DICE_ALPHA, DICE_HOVER_ALPHA = 0.5, 1 -- the dice button, and under the mouse
local REENTER = 15 * 60 -- back in the same dungeon within this long (a run back after a wipe): the same run

local STATE = Enum and Enum.EncounterLootDropRollState or {}
local NEED_MAIN = STATE.NeedMainSpec or 0
local NEED_OFF = STATE.NeedOffSpec or 1
local TRANSMOG = STATE.Transmog or 2
local GREED = STATE.Greed or 3
local NO_ROLL = STATE.NoRoll or 4
local PASS = STATE.Pass or 5

local NEED_ICON = "lootroll-icon-need"
local TRANSMOG_ICON = "lootroll-icon-transmog"
local GREED_ICON = "lootroll-icon-greed"
local PASS_ICON = "lootroll-icon-pass"
local ICONS = {
	[NEED_MAIN] = NEED_ICON,
	[NEED_OFF] = NEED_ICON,
	[TRANSMOG] = TRANSMOG_ICON,
	[GREED] = GREED_ICON,
	[PASS] = PASS_ICON,
}
local ORDER = { NEED_ICON, TRANSMOG_ICON, GREED_ICON, PASS_ICON } -- better choices first
local RANK = { [NEED_ICON] = 1, [TRANSMOG_ICON] = 2, [GREED_ICON] = 3, [PASS_ICON] = 4 }
local TICK = "lootroll-icon-checkmark" -- 15 x 13
local GOLD = "ffd200"
local GRAY = "9d9d9d"

-- The samples (Test, the mover): item ID for the icon, locale key of its name, who rolled
-- what (nil = you), and whether the sample is shown open.
local SAMPLES = {
	{
		id = 5191, -- Cruel Barb
		name = "SAMPLE_LOOT_ITEM",
		rolls = { { NEED_MAIN, nil, 87, true }, { GREED, 1, 45 }, { PASS, 2 } },
	},
	{
		id = 5193, -- Cape of the Brotherhood
		name = "SAMPLE_LOOT_ITEM_2",
		rolls = { { GREED, 1, 72, true }, { GREED, nil, 30 }, { PASS, 2 } },
		open = true,
	},
}

local anchor -- placed by lootX/lootY; the panel hangs from its top
local panel -- holds the items
local dice -- the dice button, above the rows
local font
local items = {} -- on screen, oldest first
local byKey = {}
local pool = {}
local dragging = false
local pressedAt -- cursor position when a row was pressed
local tooltipOwner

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

-- Sizes follow the Text size setting (lootTextSize, 14 by default): lines 2 pixels taller than
-- the text, and an item's rolls indented past its icon. The panel is as wide as the Width
-- setting (lootWidth, 340 pixels by default).
local function TextSize()
	return ns.db.lootTextSize
end

local function LineHeight()
	return ns.db.lootTextSize + 2
end

local function Width()
	return ns.db.lootWidth
end

local function Indent()
	return ns.db.lootTextSize + 3
end

local function ApplyFont()
	ns.Fonts.Set(font, TextSize(), "OUTLINE")
	font:SetShadowColor(0, 0, 0, 1)
	font:SetShadowOffset(1, -1)
end

------------------------------------------------------------------------------
-- Reading the game's loot history

local function ItemIcon(item)
	if not (C_Item and C_Item.GetItemIconByID) then
		return nil
	end
	local ok, icon = pcall(C_Item.GetItemIconByID, item)
	if ok and not Secret(icon) and (type(icon) == "number" or type(icon) == "string") then
		return icon
	end
	return nil
end

local function SortRolls(a, b)
	local ra, rb = RANK[ICONS[a.state]], RANK[ICONS[b.state]]
	if ra ~= rb then
		return ra < rb
	end
	if (a.roll or -1) ~= (b.roll or -1) then
		return (a.roll or -1) > (b.roll or -1)
	end
	return a.name < b.name
end

-- Who won a drop: the winner's roll, else what the drop itself says of them; nil while nobody
-- has, or when the game hides their name.
local function Winner(rolls, winner, winnerName)
	for _, roll in ipairs(rolls) do
		if roll.winner then
			return roll
		end
	end
	if winnerName and winnerName ~= "" then
		return { name = winnerName, class = Plain(winner.playerClass, "string") }
	end
	return nil
end

-- What the panel shows of a drop, or nil: { link, icon, ended, allPassed, winner, rolls = {
-- { state, name, class, roll, winner }... } (who has chosen, best first), waiting = { names } }.
-- `winner` is one of those rolls (or just { name, class }).
local function ReadDrop(encounterID, lootListKey)
	local ok, drop = pcall(C_LootHistory.GetSortedInfoForDrop, encounterID, lootListKey)
	if not ok or type(drop) ~= "table" then
		return nil
	end
	local link = Plain(drop.itemHyperlink, "string")
	if not link then
		return nil
	end
	local out = { link = link, icon = ItemIcon(link), rolls = {}, waiting = {} }
	out.allPassed = Plain(drop.allPassed, "boolean") == true
	local winner = Plain(drop.winner, "table")
	out.ended = out.allPassed or winner ~= nil
	local winnerName = winner and Plain(winner.playerName, "string")
	for _, info in ipairs(Plain(drop.rollInfos, "table") or {}) do
		local state = Plain(info.state, "number")
		local name = Plain(info.playerName, "string")
		if state and name and name ~= "" then
			if ICONS[state] then
				out.rolls[#out.rolls + 1] = {
					state = state,
					name = name,
					class = Plain(info.playerClass, "string"),
					roll = Plain(info.roll, "number"),
					winner = Plain(info.isWinner, "boolean") == true or name == winnerName,
				}
			elseif state == NO_ROLL then
				out.waiting[#out.waiting + 1] = name
			end
		end
	end
	table.sort(out.rolls, SortRolls)
	table.sort(out.waiting)
	out.winner = Winner(out.rolls, winner, winnerName)
	return out
end

------------------------------------------------------------------------------
-- Text

local function Icon(atlas)
	return CreateAtlasMarkup(atlas, TextSize(), TextSize())
end

local function Colored(hex, text)
	return "|cff" .. hex .. text .. "|r"
end

-- The game's green check, for the winner (the atlas is 15 x 13).
local function Tick()
	return CreateAtlasMarkup(TICK, math.floor(TextSize() * 15 / 13 + 0.5), TextSize())
end

local function ItemText(item)
	if item.icon then
		return ("|T%s:%d:%d:0:0:64:64:5:59:5:59|t %s"):format(item.icon, TextSize(), TextSize(), item.link)
	end
	return item.link
end

local function PlayerText(roll)
	return Icon(ICONS[roll.state]) .. " " .. ns.ClassColored(roll.name, roll.class)
end

-- The right side of an item's row: how many picked each choice so far, such as
-- "1x [Need] 3x [Greed] 1x [Pass]"; "..." until someone chooses.
local function Counts(item)
	local counts = {}
	for _, roll in ipairs(item.rolls) do
		local atlas = ICONS[roll.state]
		counts[atlas] = (counts[atlas] or 0) + 1
	end
	local parts = {}
	for _, atlas in ipairs(ORDER) do
		if counts[atlas] then
			parts[#parts + 1] = counts[atlas] .. "x" .. Icon(atlas)
		end
	end
	return #parts > 0 and table.concat(parts, " ") or Colored(GRAY, "...")
end

-- A name without its realm ("Tim-Realm": "Tim").
local function Short(name)
	return (name:gsub("%-.*$", ""))
end

-- Who won an item, once its roll is over: a green check and their name. Not their choice: that
-- is always the best one picked, the counts' first. Nil before that, or when nobody won.
local function WinnerText(item)
	local winner = item.ended and item.winner
	if not winner then
		return nil
	end
	return Tick() .. " " .. ns.ClassColored(Short(winner.name), winner.class)
end

-- An open item's lines: everyone's choice and roll (the winner ticked), then who is still
-- choosing.
local function Details(item)
	local out = {}
	for _, roll in ipairs(item.rolls) do
		local number = roll.roll and tostring(roll.roll) or ""
		if roll.winner then
			number = Tick() .. " " .. Colored(GOLD, number)
		end
		out[#out + 1] = { PlayerText(roll), number }
	end
	if not item.ended and #item.waiting > 0 then
		out[#out + 1] = { Colored(GRAY, L.LOOT_WAITING:format(table.concat(item.waiting, ", "))), "" }
	end
	return out
end

local function IsOpen(item)
	if item.open ~= nil then
		return item.open
	end
	return ns.db.lootDetails
end

------------------------------------------------------------------------------
-- Drawing

local function Text(parent, justify)
	local text = parent:CreateFontString(nil, "OVERLAY")
	text:SetFontObject(font)
	text:SetWordWrap(false)
	text:SetJustifyH(justify)
	text:SetTextColor(1, 1, 1, 1)
	return text
end

-- One line of an item: a left and a right part.
local function Row(block)
	return Text(block, "LEFT"), Text(block, "RIGHT")
end

-- Puts detail line `i` of a block in place, indented past the item's icon: the left part takes
-- the room the right part leaves.
local function Position(block, left, right, i)
	local y = -i * LineHeight()
	right:ClearAllPoints()
	right:SetPoint("TOPRIGHT", block, "TOPRIGHT", 0, y)
	right:SetHeight(LineHeight())
	left:ClearAllPoints()
	left:SetPoint("TOPLEFT", block, "TOPLEFT", Indent(), y)
	left:SetPoint("TOPRIGHT", right, "TOPLEFT", -GAP, 0)
	left:SetHeight(LineHeight())
end

-- An item's own row: its counts at the right edge, its winner (once there is one) just left of
-- them, and the item in the room they leave.
local function PositionRow(block, hasWinner)
	local name, winner, counts = block.name, block.winner, block.result
	counts:ClearAllPoints()
	counts:SetPoint("TOPRIGHT", block, "TOPRIGHT", 0, 0)
	counts:SetHeight(LineHeight())
	winner:ClearAllPoints()
	winner:SetPoint("TOPRIGHT", counts, "TOPLEFT", -WINNER_GAP, 0)
	winner:SetHeight(LineHeight())
	winner:SetShown(hasWinner)
	name:ClearAllPoints()
	name:SetPoint("TOPLEFT", block, "TOPLEFT", 0, 0)
	name:SetPoint("TOPRIGHT", hasWinner and winner or counts, "TOPLEFT", -GAP, 0)
	name:SetHeight(LineHeight())
end

local function Line(block, i)
	local line = block.lines[i]
	if not line then
		line = {}
		line.left, line.right = Row(block)
		block.lines[i] = line
	end
	return line
end

-- Writes `item` (see ReadDrop) into its block and returns how many lines it takes.
local function Fill(item)
	local block = item.block
	local winner = WinnerText(item)
	PositionRow(block, winner ~= nil)
	block.name:SetText(ItemText(item))
	block.winner:SetText(winner or "")
	block.result:SetText(Counts(item))
	local details = IsOpen(item) and Details(item) or {}
	for i, texts in ipairs(details) do
		local line = Line(block, i)
		Position(block, line.left, line.right, i)
		line.left:SetText(texts[1])
		line.right:SetText(texts[2])
	end
	for i, line in ipairs(block.lines) do
		line.left:SetShown(i <= #details)
		line.right:SetShown(i <= #details)
	end
	block:SetSize(Width(), (#details + 1) * LineHeight())
	return #details + 1
end

------------------------------------------------------------------------------
-- The mouse: click a row to open it, hover for the item, Shift-drag to move the panel

local function HideTooltip()
	if tooltipOwner then
		tooltipOwner = nil
		GameTooltip_Hide()
	end
end

local function ShowTooltip(block)
	local item = block.item
	if not item or dragging then
		return
	end
	tooltipOwner = block
	-- Towards the middle of the screen, where there is room for it.
	GameTooltip:SetOwner(block, ns.db.lootX < 0 and "ANCHOR_RIGHT" or "ANCHOR_LEFT")
	if item.link:find("|Hitem:", 1, true) then
		GameTooltip:SetHyperlink(item.link)
	else
		GameTooltip:SetText(item.link) -- a sample
	end
	GameTooltip:AddLine(L.LOOT_HINT, 0.6, 0.6, 0.6, true)
	GameTooltip:Show()
end

local function StartDrag()
	if IsShiftKeyDown() then
		dragging = true
		pressedAt = nil
		HideTooltip()
		anchor:StartMoving()
	end
end

local function StopDrag()
	if not dragging then
		return
	end
	dragging = false
	anchor:StopMovingOrSizing()
	Feed.SaveFramePosition(anchor, "lootX", "lootY")
end

------------------------------------------------------------------------------
-- The dice button hidden until the next dungeon or raid (its right-click menu)

-- This character's hiding, { map = the dungeon or raid it was hidden in, left = when the
-- character left it }, or nil; and the character's GUID.
local function DiceHidden()
	local guid = Plain(UnitGUID("player"), "string")
	local all = ns.db.lootDiceHidden
	local hidden = guid and type(all) == "table" and all[guid]
	return type(hidden) == "table" and hidden or nil, guid
end

-- The dungeon or raid the character is in (its map ID), or nil outside one.
local function DungeonOrRaid()
	local kind, map = ns.GroupInstance()
	return kind and map or nil
end

-- After a loading screen: the dice comes back in the next dungeon or raid. Back in the one it
-- was hidden in within REENTER (a run back after a wipe) is still the same run.
local function CheckDice()
	local hidden, guid = DiceHidden()
	if not hidden then
		return
	end
	local map = DungeonOrRaid()
	if map then
		local sameRun = hidden.map == map and (not hidden.left or time() - hidden.left <= REENTER)
		if sameRun then
			hidden.left = nil
		else
			ns.db.lootDiceHidden[guid] = nil
			LootRolls.Layout()
		end
	elseif hidden.map and not hidden.left then
		hidden.left = time()
	end
end

--- Hides the dice button until the next dungeon or raid.
function LootRolls.HideDice()
	local _, guid = DiceHidden()
	if guid then
		ns.db.lootDiceHidden[guid] = { map = DungeonOrRaid() }
		LootRolls.Layout()
	end
end

local function DiceMenu(owner)
	if not (MenuUtil and MenuUtil.CreateContextMenu) then
		return
	end
	MenuUtil.CreateContextMenu(owner, function(_, root)
		root:CreateButton(L.LOOT_DICE_HIDE, LootRolls.HideDice)
	end)
end

-- Whether the dice button shows (its option, and not hidden until the next dungeon or raid).
local function DiceShown()
	return ns.db.lootHistoryButton == true and not DiceHidden()
end

-- Grows up: the panel rises from its position, each new row above the others. Grows down:
-- it hangs from its position, each new row below. Either way rows already there stay put.
local function GrowsUp()
	return ns.db.lootGrow == "UP"
end

-- Stacks the rows from the panel's anchored edge, oldest first, with the dice button above them:
-- growing down, it keeps the top and the rows start under it; growing up, it rides on the newest
-- row (on the empty panel, where the first row will show).
function LootRolls.Layout()
	local up = GrowsUp()
	local edge = up and "BOTTOM" or "TOP"
	local diceShown = dice ~= nil and DiceShown()
	panel:ClearAllPoints()
	panel:SetPoint(edge, anchor, edge, 0, (not up and diceShown) and -(BUTTON + DICE_GAP) or 0)
	local y = 0
	for _, item in ipairs(items) do
		local block = item.block
		block:ClearAllPoints()
		if up then
			block:SetPoint("BOTTOMLEFT", panel, "BOTTOMLEFT", 0, y)
		else
			block:SetPoint("TOPLEFT", panel, "TOPLEFT", 0, -y)
		end
		y = y + block:GetHeight() + ITEM_GAP
	end
	panel:SetSize(Width(), math.max(1, y - ITEM_GAP))
	panel:SetShown(#items > 0)
	if dice then
		dice:ClearAllPoints()
		if up and #items > 0 then
			dice:SetPoint("BOTTOM", panel, "TOP", 0, DICE_GAP)
		else
			dice:SetPoint(edge, anchor, edge, 0, 0)
		end
		dice:SetShown(diceShown)
	end
end

local function Remove(item)
	if byKey[item.key] ~= item then
		return
	end
	byKey[item.key] = nil
	for i, other in ipairs(items) do
		if other == item then
			table.remove(items, i)
			break
		end
	end
	local block = item.block
	if tooltipOwner == block then
		HideTooltip()
	end
	block.anim:Stop()
	block:Hide()
	block.item = nil
	pool[#pool + 1] = block
	LootRolls.Layout()
end

-- A click (the cursor barely moved, so not a drag) opens or closes the row.
local function OnMouseDown(_, button)
	if button == "LeftButton" then
		pressedAt = { GetCursorPosition() }
	end
end

local function OnMouseUp(block, button)
	local from = pressedAt
	pressedAt = nil
	local item = block.item
	if button ~= "LeftButton" or not from or not item or dragging then
		return
	end
	local x, y = GetCursorPosition()
	if math.abs(x - from[1]) > CLICK_SLOP or math.abs(y - from[2]) > CLICK_SLOP then
		return
	end
	item.open = not IsOpen(item)
	Fill(item)
	local relayout = block.relayout or LootRolls.Layout
	relayout()
end

-- An item's frame: its row, then (when open) one line per player. It fades out at the end
-- of its time. `interactive`: it answers the mouse (the panel's rows, not the mover's).
-- `relayout`: what lays its list out again after a click opened or closed it (another list
-- than the panel's: its rows don't move the panel either).
local function NewBlock(parent, interactive, relayout)
	local block = CreateFrame("Frame", nil, parent)
	block.relayout = relayout
	block:SetSize(Width(), LineHeight())
	block.name, block.result = Row(block)
	block.winner = Text(block, "RIGHT")
	block.lines = {}
	block.anim, block.hold, block.fade = Feed.NewFadeAnimation(block)
	block.anim:SetScript("OnFinished", function()
		if block.item then
			Remove(block.item)
		end
	end)
	if interactive then
		block:EnableMouse(true)
		block:SetScript("OnMouseDown", OnMouseDown)
		block:SetScript("OnMouseUp", OnMouseUp)
		block:SetScript("OnEnter", ShowTooltip)
		block:SetScript("OnLeave", HideTooltip)
		if not relayout then
			block:RegisterForDrag("LeftButton")
			block:SetScript("OnDragStart", StartDrag)
			block:SetScript("OnDragStop", StopDrag)
		end
	end
	return block
end

------------------------------------------------------------------------------
-- Items coming and going

-- The roll has ended: the item stays for the time set, its last second fading out.
local function StartTimer(item)
	local total = ns.db.lootHide
	local fade = math.min(FADE, total)
	local block = item.block
	block.anim:Stop()
	block.hold:SetDuration(total - fade)
	block.fade:SetDuration(fade)
	block:SetAlpha(1)
	block.anim:Play()
end

local function CheckStale(item)
	if byKey[item.key] ~= item or item.ended then
		return
	end
	local idle = GetTime() - item.updated
	if idle >= STALE - 0.01 then
		Remove(item)
	else
		C_Timer.After(STALE - idle, function()
			CheckStale(item)
		end)
	end
end

-- Room for one more: the oldest item goes, an ended one if there is one.
local function MakeRoom()
	if #items < MAX_ITEMS then
		return
	end
	for _, item in ipairs(items) do
		if item.ended then
			Remove(item)
			return
		end
	end
	Remove(items[1])
end

-- Shows (or updates) the item under `key` with `drop` (see ReadDrop).
local function Show(key, drop)
	local item = byKey[key]
	if not item then
		MakeRoom()
		item = { key = key, block = table.remove(pool) or NewBlock(panel, true) }
		item.block.item = item
		byKey[key] = item
		items[#items + 1] = item
		C_Timer.After(STALE, function()
			CheckStale(item)
		end)
		item.block:SetAlpha(1)
		item.block:Show()
	end
	item.link, item.icon, item.rolls, item.waiting = drop.link, drop.icon, drop.rolls, drop.waiting or {}
	item.allPassed, item.winner = drop.allPassed, drop.winner
	if drop.open ~= nil then
		item.open = drop.open
	end
	item.updated = GetTime()
	local ending = drop.ended and not item.ended
	if ending then
		item.ended = true
	end
	Fill(item)
	if ending then
		StartTimer(item)
	end
	LootRolls.Layout()
end

local function OnDropUpdate(encounterID, lootListKey)
	if not ns.db.lootRolls then
		return
	end
	encounterID, lootListKey = Plain(encounterID, "number"), Plain(lootListKey, "number")
	if not (encounterID and lootListKey) then
		return
	end
	local drop = ReadDrop(encounterID, lootListKey)
	if drop then
		Show(encounterID .. ":" .. lootListKey, drop)
	end
end

local function Clear()
	while items[1] do
		Remove(items[1])
	end
end

local function Refill()
	for _, item in ipairs(items) do
		Fill(item)
	end
	LootRolls.Layout()
end

------------------------------------------------------------------------------
-- For the loot history (LootHistory.lua): the same rows, read the same way

LootRolls.ReadDrop = ReadDrop
LootRolls.LineHeight = LineHeight
LootRolls.Width = Width
LootRolls.ItemGap = ITEM_GAP

--- A row like the panel's in `parent`: its item, winner and counts, and who rolled what when
--- open. A click opens or closes it, then calls `relayout`.
---@param parent table
---@param relayout function
function LootRolls.NewRow(parent, relayout)
	return NewBlock(parent, true, relayout)
end

--- Writes an item (fields as ReadDrop's, its row as .block) into its row; returns its lines.
LootRolls.FillRow = Fill

function LootRolls.Font()
	return font
end

------------------------------------------------------------------------------
-- Samples, position

local function Sample(spec)
	local you, yourClass = UnitName("player"), select(2, UnitClass("player"))
	local link
	if C_Item and C_Item.GetItemInfo then
		local ok, _, itemLink = pcall(C_Item.GetItemInfo, spec.id)
		link = ok and Plain(itemLink, "string") or nil
	end
	local sample = {
		link = link or ("|cff0070dd[" .. L[spec.name] .. "]|r"),
		icon = ItemIcon(spec.id),
		ended = true,
		open = spec.open,
		rolls = {},
		waiting = {},
	}
	for _, r in ipairs(spec.rolls) do
		local other = r[2] and L.SAMPLE_KILLS[r[2]]
		sample.rolls[#sample.rolls + 1] = {
			state = r[1],
			name = other and other[1] or you,
			class = other and other[2] or yourClass,
			roll = r[3],
			winner = r[4] == true,
		}
		if r[4] then
			sample.winner = sample.rolls[#sample.rolls]
		end
	end
	return sample
end

-- Two sample rolls (the second one open), for the Test button and /grey test.
function LootRolls.Test()
	if not ns.db.lootRolls then
		return
	end
	for i, spec in ipairs(SAMPLES) do
		local key = "sample" .. i
		if byKey[key] then
			Remove(byKey[key])
		end
		Show(key, Sample(spec))
	end
end

-- What the panel shows, oldest item first: { name, winner (nil until there is one), result (the
-- counts), lines = { { left, right }... }, alpha, y (offset from the panel's top), frame }.
function LootRolls.Shown()
	local out = {}
	for _, item in ipairs(items) do
		local block = item.block
		local entry = {
			name = block.name:GetText(),
			winner = block.winner:IsShown() and block.winner:GetText() or nil,
			result = block.result:GetText(),
			lines = {},
			alpha = block:GetAlpha(),
			y = select(5, block:GetPoint(1)),
			frame = block,
		}
		for _, line in ipairs(block.lines) do
			if line.left:IsShown() then
				entry.lines[#entry.lines + 1] = { line.left:GetText(), line.right:GetText() }
			end
		end
		out[#out + 1] = entry
	end
	return out
end

function LootRolls.Frame()
	return anchor
end

function LootRolls.Panel()
	return panel
end

function LootRolls.ResetPosition()
	Feed.ResetFramePosition(anchor, "lootX", "lootY")
end

-- The dice button: the game's Need dice alone, centred above the rows (LootRolls.Layout), shown
-- with or without rolls; half see-through until the mouse is on it (no tooltip). A click opens the
-- loot history; a right-click offers to hide it until the next dungeon or raid; Shift-drag moves
-- the panel like its rows do.
function LootRolls.CreateButton()
	dice = CreateFrame("Button", "TimmyUILootHistoryButton", anchor)
	dice:SetSize(BUTTON, BUTTON)
	dice:RegisterForClicks("LeftButtonUp", "RightButtonUp")
	dice:SetAlpha(DICE_ALPHA)
	dice.icon = dice:CreateTexture(nil, "ARTWORK")
	dice.icon:SetAllPoints()
	dice.icon:SetAtlas(NEED_ICON)
	dice:RegisterForDrag("LeftButton")
	dice:SetScript("OnDragStart", StartDrag)
	dice:SetScript("OnDragStop", StopDrag)
	dice:SetScript("OnClick", function(self, mouseButton)
		if dragging then
			return
		end
		if mouseButton == "RightButton" then
			DiceMenu(self)
		elseif ns.LootHistory then
			ns.LootHistory.Toggle(self)
		end
	end)
	dice:SetScript("OnEnter", function(self)
		self:SetAlpha(DICE_HOVER_ALPHA)
	end)
	dice:SetScript("OnLeave", function(self)
		self:SetAlpha(DICE_ALPHA)
	end)
	dice:Hide()
end

function LootRolls.Button()
	return dice
end

-- The mover's box: the samples, as the panel would show them there.
local function MoverLayout(box)
	local up = GrowsUp()
	local diceSpace = DiceShown() and BUTTON + DICE_GAP or 0 -- over the rows, as on the panel
	local y = up and 0 or diceSpace
	for _, sample in ipairs(box.samples) do
		local lines = Fill(sample)
		sample.block:ClearAllPoints()
		if up then
			sample.block:SetPoint("BOTTOMLEFT", anchor, "BOTTOM", -Width() / 2, y)
		else
			sample.block:SetPoint("TOPLEFT", anchor, "TOP", -Width() / 2, -y)
		end
		y = y + lines * LineHeight() + ITEM_GAP
	end
	if up then
		y = y + diceSpace
	end
	box:SetSize(Width() + 8, y - ITEM_GAP + 8)
	box:ClearAllPoints()
	if up then
		box:SetPoint("BOTTOM", anchor, "BOTTOM", 0, -4)
	else
		box:SetPoint("TOP", anchor, "TOP", 0, 4)
	end
end

function LootRolls.Init()
	if not C_LootHistory then
		return
	end
	font = CreateFont("TimmyUILootFont")
	ApplyFont()
	anchor = CreateFrame("Frame", "TimmyUILootRolls", UIParent)
	anchor:SetFrameStrata("MEDIUM")
	anchor:SetSize(Width(), 1)
	anchor:SetMovable(true)
	anchor:SetClampedToScreen(true)
	anchor:SetDontSavePosition(true)
	Feed.PlaceFrame(anchor, "lootX", "lootY")
	anchor:SetShown(ns.db.lootRolls)
	panel = CreateFrame("Frame", nil, anchor)
	panel:SetSize(Width(), 1)
	panel:Hide()
	LootRolls.CreateButton()
	LootRolls.Layout()

	local box = ns.Mover.Add({
		target = anchor,
		label = L.LOOT_ROLLS,
		xKey = "lootX",
		yKey = "lootY",
		layout = MoverLayout,
		enabled = function()
			return ns.db.lootRolls
		end,
	})
	box.samples = {}
	for i, spec in ipairs(SAMPLES) do
		box.samples[i] = Sample(spec)
		box.samples[i].block = NewBlock(box, false)
	end
	ns.Mover.Update()

	ns.RegisterEvent("LOOT_HISTORY_UPDATE_DROP", OnDropUpdate)
	-- Letting go of Shift mid-drag ends the drag where the panel is.
	ns.RegisterEvent("MODIFIER_STATE_CHANGED", function(key)
		if (key == "LSHIFT" or key == "RSHIFT") and not IsShiftKeyDown() then
			StopDrag()
		end
	end)
	-- Other addons' fonts are all registered by now.
	ns.RegisterEvent("PLAYER_ENTERING_WORLD", ApplyFont)
	ns.RegisterEvent("PLAYER_ENTERING_WORLD", CheckDice)
	ns.On("SETTING_CHANGED", function(key)
		if key == "lootRolls" then
			anchor:SetShown(ns.db.lootRolls)
			if not ns.db.lootRolls then
				Clear()
			end
		elseif key == "lootDetails" then
			Refill()
		elseif key == "lootGrow" or key == "lootHistoryButton" then
			LootRolls.Layout()
		elseif key == "lootX" or key == "lootY" then
			Feed.PlaceFrame(anchor, "lootX", "lootY")
		elseif key == "font" then
			ApplyFont()
		elseif key == "lootTextSize" then
			ApplyFont()
			Refill()
		elseif key == "lootWidth" then
			anchor:SetSize(Width(), 1)
			Refill()
		end
	end)
end
