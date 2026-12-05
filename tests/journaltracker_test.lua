-- Dungeons > Dungeon Journal: DungeonJournal's Dungeon Tracker in TimmyUI's (EllesmereUI's) style.

local TICK = "Interface\\RaidFrame\\ReadyCheck-Ready"
local RED_X = "Interface\\RaidFrame\\ReadyCheck-NotReady"
local PIXEL = 768 / 1440 -- one screen pixel at scale 1 (the harness's screen is 1440 high)

-- DungeonJournal redraws its tracker (as its OnUpdate does every second); returns the tracker.
local function Redraw(w)
	w.dj.FDJ.UpdateRunTracker()
	return w.env.ForeverDungeonJournalRunTracker
end

local function Alpha(...)
	return (select(4, ...))
end

-- A mouse button let go over `frame`: its script, then the hooks on it.
local function MouseUp(frame, button)
	frame.scripts.OnMouseUp(frame, button)
	for _, hook in ipairs(frame.hooks.OnMouseUp or {}) do
		hook(frame, button)
	end
end

test("dungeon journal tracker: DungeonJournal's tracker gets the modern look as it is drawn", function()
	local w, ns = load({ dungeonJournal = true })
	local t = Redraw(w)
	local r, _, _, a = t:GetBackdropColor()
	eq(a, 0, "its own backdrop hidden")
	near(r, 0.07, "its colour kept, for switching back")
	eq(Alpha(t:GetBackdropBorderColor()), 0, "and its gold edge")
	local pieces = ns.JournalTracker.Pieces(t)
	ok(pieces and pieces.bg:IsShown(), "TimmyUI's background")
	eq(pieces.bg.color[4], 0, "see-through by default")
	ok(not pieces.edge, "no frame round the tracker")
	local top = pieces.lines.top
	ok(top:IsShown(), "an accent line along the top")
	near(top.color[1], 0.863, "in the accent colour")
	near(top:GetHeight(), PIXEL, "one pixel high")
	eq(top.snapToPixelGrid, false, "not moved to the pixel grid")
	eq(t.title.font.path, ns.Fonts.Path(), "TimmyUI's font")
	eq(t.title.font.size, 12, "at DungeonJournal's size")
	eq(t.title.font.flags, "", "no outline")
	near(t.title.textColor[1], 0.863, "the title in the accent colour")
	eq(t.time.font.size, 16)
	same(t.time.textColor, { 1, 1, 1, 1 }, "values keep DungeonJournal's colours")
	local label = t.timeLabel.textColor
	ok(label[1] == label[2] and label[2] == label[3], "column names in plain gray")
	for _, texture in ipairs({
		t.close:GetNormalTexture(),
		t.close:GetPushedTexture(),
		t.close:GetHighlightTexture(),
		t.reset:GetNormalTexture(),
		t.reset:GetHighlightTexture(),
	}) do
		eq(texture:GetAlpha(), 0, "the buttons' own art hidden")
	end
	local x = ns.JournalTracker.Pieces(t.close).x
	eq(x:GetAtlas(), "uitools-icon-close", "EllesmereUI's thin X")
	eq(x:GetAlpha(), 0.7, "dim until pointed at")
	ok(t.reset.Icon:IsDesaturated(), "the reset arrows, white")
	eq(t.reset.Icon:GetAlpha(), 0.7)
	eq(t.line:GetAlpha(), 0, "the gold line hidden")
	local divider = pieces.lines.divider
	ok(divider:IsShown(), "a faint line instead")
	local _, along = divider:GetPoint(1)
	eq(along, t.line, "along DungeonJournal's line")
	near(divider:GetHeight(), PIXEL, "one pixel high")
	same(divider.color, { 1, 1, 1, 0.15 })
	ok(t.grip:GetNormalTexture():IsDesaturated(), "a gray size grip")
	for _, edge in ipairs(pieces.logo.edges) do
		ok(edge:IsShown(), "a black edge round the book icon")
		same(edge.color, { 0, 0, 0, 1 })
	end
	eq(#w.errors, 0)
end)

test("dungeon journal tracker: bosses, a group's row and the loot row are styled as they appear", function()
	local w, ns = load({ dungeonJournal = true })
	local t = Redraw(w)
	w.dj.bosses[3] = { name = "Gilnid", killed = true }
	w.dj.bosses[1].group = { { name = "Mr. Smite", killed = true }, { name = "Cookie" } }
	w.dj.groupOpen = true
	Redraw(w)
	local x = t.portraits[3].x
	eq(x:GetTexture(), TICK, "a killed boss gets a tick")
	ok(x:IsShown())
	eq((x:GetPoint(1)), "BOTTOMRIGHT", "in its corner")
	eq(x:GetWidth(), 15)
	local row = t.groupRow
	eq(Alpha(row:GetBackdropColor()), 0, "the group's row")
	local rowPieces = ns.JournalTracker.Pieces(row)
	ok(rowPieces.bg:IsShown(), "a flat dark row")
	for _, edge in ipairs(rowPieces.edge.edges) do
		ok(edge:IsShown(), "with a faint edge")
	end
	eq(row.portraits[1].x:GetTexture(), TICK)
	eq(row.portraits[1].x:GetWidth(), 13, "a smaller tick on a smaller portrait")
	w.dj.FDJ.TrackerLootToggle(t.portraits[2])
	eq(Alpha(t.lootRow:GetBackdropColor()), 0, "the loot row, as it opens")
	ok(ns.JournalTracker.Pieces(t.lootRow).bg:IsShown())
end)

test("dungeon journal tracker: without EllesmereUI's X, the game's own close button stays", function()
	local w = load({ dungeonJournal = true, noAtlases = true })
	local t = Redraw(w)
	eq(t.close:GetNormalTexture():GetAlpha(), 1)
	eq(Alpha(t:GetBackdropColor()), 0, "the rest is styled")
end)

test("dungeon journal tracker: switched off, DungeonJournal's own look comes back", function()
	local w, ns = load({ dungeonJournal = true })
	w.dj.bosses[2].killed = true
	local t = Redraw(w)
	w.dj.FDJ.TrackerLootToggle(t.portraits[1])
	ns.Set("djTracker", false)
	same({ t:GetBackdropColor() }, { 0.07, 0.065, 0.06, 0.88 })
	same({ t:GetBackdropBorderColor() }, { 0.48, 0.40, 0.27, 1 })
	same({ t.lootRow:GetBackdropColor() }, { 0.07, 0.065, 0.06, 0.96 })
	eq(t.title:GetFontObject(), w.env.ForeverDJ_GameFontNormal, "its own font object")
	same({ t.title:GetFont() }, { "Fonts\\FRIZQT__.TTF", 12, "" }, "and its own face, size and flags")
	same({ t.time:GetFont() }, { "Fonts\\FRIZQT__.TTF", 16, "" })
	same(t.title.textColor, { 1.00, 0.78, 0.20, 1 }, "its gold title")
	same(t.timeLabel.textColor, { 0.68, 0.62, 0.52, 1 })
	eq(t.close:GetNormalTexture():GetAlpha(), 1, "the red X")
	eq(t.reset:GetNormalTexture():GetAlpha(), 1)
	ok(not t.reset.Icon:IsDesaturated())
	eq(t.reset.Icon:GetAlpha(), 1)
	eq(t.line:GetAlpha(), 1, "the gold line")
	ok(not t.grip:GetNormalTexture():IsDesaturated())
	eq(t.grip:GetNormalTexture():GetAlpha(), 1)
	local x = t.portraits[2].x
	eq(x:GetTexture(), RED_X, "the killed boss's red X")
	eq(x:GetWidth(), 26)
	eq((x:GetPoint(1)), "CENTER")
	local pieces = ns.JournalTracker.Pieces(t)
	ok(not pieces.bg:IsShown() and not pieces.lines.top:IsShown(), "TimmyUI's pieces hidden")
	ok(not pieces.lines.divider:IsShown())
	ok(not ns.JournalTracker.Pieces(t.close).x:IsShown())
	for _, edge in ipairs(pieces.logo.edges) do
		ok(not edge:IsShown())
	end
	Redraw(w)
	eq(Alpha(t:GetBackdropColor()), 0.88, "not styled again while off")
	ns.Set("djTracker", true)
	eq(Alpha(t:GetBackdropColor()), 0, "on again: styled at once")
	eq(t.portraits[2].x:GetTexture(), TICK)
	eq(t.title.font.path, ns.Fonts.Path())
	ok(pieces.lines.top:IsShown())
end)

test("dungeon journal tracker: the background's opacity is a setting", function()
	local w, ns = load({ dungeonJournal = true })
	local t = Redraw(w)
	ns.Set("djTrackerBg", 60)
	local pieces = ns.JournalTracker.Pieces(t)
	near(pieces.bg.color[4], 0.6, "60%")
	same({ pieces.bg.color[1], pieces.bg.color[2], pieces.bg.color[3] }, { 0.035, 0.035, 0.035 })
	ns.Set("djTrackerBg", 0)
	eq(pieces.bg.color[4], 0)
	ok(Option(w, "dungeons", "djTracker") and Option(w, "dungeons", "djTrackerBg"), "on the Dungeons page")
end)

test("dungeon journal tracker: follows TimmyUI's font", function()
	local w, ns = load({ dungeonJournal = true })
	local t = Redraw(w)
	ns.Set("font", "game:ARIALN")
	eq(t.title.font.path, "Fonts\\ARIALN.TTF")
	eq(t.time.font.path, "Fonts\\ARIALN.TTF")
	eq(t.time.font.size, 16, "each keeps its size")
	eq(t.timeLabel.font.size, 10)
end)

test("dungeon journal tracker: its lines stay one screen pixel when the tracker is resized", function()
	local w, ns = load({ dungeonJournal = true })
	local t = Redraw(w)
	w.dj.FDJ.TrackerLootToggle(t.portraits[1])
	local top = ns.JournalTracker.Pieces(t).lines.top
	local edge = ns.JournalTracker.Pieces(t.lootRow).edge.edges[3]
	near(top:GetHeight(), PIXEL, "one pixel at scale 1")
	t:SetScale(1.5) -- DungeonJournal's size grip
	Redraw(w)
	near(top:GetHeight() * 1.5, PIXEL, "still one pixel")
	near(edge:GetWidth() * 1.5, PIXEL, "the loot row's edge too")
end)

test("dungeon journal tracker: DungeonJournal loading after TimmyUI is picked up", function()
	local w, ns = load()
	ok(not ns.JournalTracker.Available(), "no DungeonJournal: nothing to style")
	w:InstallDungeonJournal()
	w:Fire("ADDON_LOADED", "ForeverDungeonJournal")
	ok(ns.JournalTracker.Available())
	eq(Alpha(Redraw(w):GetBackdropColor()), 0)
end)

test("dungeon journal tracker: a hidden tracker is styled when it shows", function()
	local w, ns = load({ dungeonJournal = true })
	w.dj.hidden = true
	Redraw(w)
	ok(not w.env.ForeverDungeonJournalRunTracker, "not built while hidden")
	ns.Set("djTrackerBg", 30)
	w.dj.hidden = false
	local t = Redraw(w)
	near(ns.JournalTracker.Pieces(t).bg.color[4], 0.3)
end)

test("dungeon journal tracker: EllesmereUI's accent and outline, followed live", function()
	local w, ns = load()
	local accent, callbacks = { 0.25, 0.78, 0.92 }, {}
	w.env.EllesmereUI = {
		GetAccentColor = function()
			return accent[1], accent[2], accent[3]
		end,
		GetFontOutlineFlag = function()
			return "OUTLINE, SLUG"
		end,
		RegAccent = function(entry)
			callbacks[#callbacks + 1] = entry
		end,
	}
	w:InstallDungeonJournal()
	w:Fire("ADDON_LOADED", "ForeverDungeonJournal")
	local t = Redraw(w)
	near(t.title.textColor[1], 0.25, "EllesmereUI's accent")
	eq(t.title.font.flags, "OUTLINE, SLUG", "and its outline")
	eq(#callbacks, 1, "a callback for accent changes")
	eq(callbacks[1].type, "callback")
	accent = { 1, 0.35, 0.12 }
	callbacks[1].fn(1, 0.35, 0.12)
	near(t.title.textColor[2], 0.35, "the title follows")
	near(ns.JournalTracker.Pieces(t).lines.top.color[2], 0.35, "and the top line")
	ns.Set("djTracker", false)
	callbacks[1].fn(0, 1, 0)
	same(t.title.textColor, { 1.00, 0.78, 0.20, 1 }, "switched off: untouched")
end)

test("dungeon journal tracker: an error while styling is reported once, not every second", function()
	local w, ns = load({ dungeonJournal = true })
	local t = Redraw(w)
	local Set = ns.Fonts.Set
	ns.Fonts.Set = function()
		error("font trouble")
	end
	ns.Set("djTrackerBg", 40)
	eq(#w.errors, 1, "reported")
	forgetErrors(w)
	Redraw(w)
	Redraw(w)
	eq(#w.errors, 0, "once")
	eq(Alpha(t:GetBackdropColor()), 0.88, "DungeonJournal's own look back")
	ns.Fonts.Set = Set
	ns.Set("djTracker", false)
	ns.Set("djTracker", true)
	eq(Alpha(t:GetBackdropColor()), 0, "switching it on again tries again")
end)

test("dungeon journal tracker: the right-click menu is styled as it opens", function()
	local w, ns = load({ dungeonJournal = true })
	local t = Redraw(w)
	MouseUp(t, "RightButton")
	local menu = w.env.ForeverDungeonJournalTrackerMenu
	ok(menu:IsShown())
	eq(Alpha(menu:GetBackdropColor()), 0)
	ok(ns.JournalTracker.Pieces(menu).bg:IsShown())
	eq(menu.item:GetHighlightTexture():GetAlpha(), 0, "the game's gold highlight")
	ok(ns.JournalTracker.Pieces(menu.item).highlight:IsShown(), "a faint one of TimmyUI's")
	eq(menu.item.text.font.path, ns.Fonts.Path())
end)

test("dungeon journal tracker: the X and the reset arrows brighten under the mouse", function()
	local w, ns = load({ dungeonJournal = true })
	local t = Redraw(w)
	local x = ns.JournalTracker.Pieces(t.close).x
	w:Hover(t.close)
	eq(x:GetAlpha(), 1)
	w:Hover(t.reset)
	eq(x:GetAlpha(), 0.7, "back when the mouse leaves")
	eq(t.reset.Icon:GetAlpha(), 1)
	w:Hover(nil)
	eq(t.reset.Icon:GetAlpha(), 0.7)
	ns.Set("djTracker", false)
	w:Hover(t.reset)
	eq(t.reset.Icon:GetAlpha(), 1, "switched off: the game's own button")
	w:Hover(nil)
	eq(t.reset.Icon:GetAlpha(), 1)
end)

test("dungeon journal tracker: a boss killed later, and a portrait reused for another boss", function()
	local w = load({ dungeonJournal = true })
	local t = Redraw(w)
	local x = t.portraits[1].x
	ok(not x:IsShown(), "alive: no tick")
	w.dj.bosses[1].killed = true
	Redraw(w)
	ok(x:IsShown(), "killed after its portrait was styled")
	eq(x:GetTexture(), TICK)
	eq((x:GetPoint(1)), "BOTTOMRIGHT")
	w.dj.bosses = { { name = "Captain Greenskin", killed = true }, { name = "Edwin VanCleef" } }
	Redraw(w)
	eq(t.portraits[1].boss.name, "Captain Greenskin", "the same portrait, another boss")
	eq(t.portraits[1].x:GetTexture(), TICK)
	ok(t.portraits[1].x:IsShown())
	ok(not t.portraits[2].x:IsShown())
end)

test("dungeon journal tracker: redraws of a styled tracker change nothing", function()
	local w, ns = load({ dungeonJournal = true })
	Redraw(w)
	local Set, calls = ns.Fonts.Set, 0
	ns.Fonts.Set = function(...)
		calls = calls + 1
		return Set(...)
	end
	for _ = 1, 20 do
		Redraw(w)
	end
	eq(calls, 0, "no fonts set again on every redraw")
	ns.Fonts.Set = Set
end)

test("dungeon journal tracker: switching off puts the right-click menu back too", function()
	local w, ns = load({ dungeonJournal = true })
	local t = Redraw(w)
	MouseUp(t.handle, "RightButton") -- the top band
	local menu = w.env.ForeverDungeonJournalTrackerMenu
	eq(Alpha(menu:GetBackdropColor()), 0, "styled as it opens from the top band")
	ns.Set("djTracker", false)
	same({ menu:GetBackdropColor() }, { 0.055, 0.05, 0.043, 0.98 })
	eq(menu.item:GetHighlightTexture():GetAlpha(), 1)
	same({ menu.item.text:GetFont() }, { "Fonts\\FRIZQT__.TTF", 12, "" })
	ok(not ns.JournalTracker.Pieces(menu).bg:IsShown())
	ok(not ns.JournalTracker.Pieces(menu.item).highlight:IsShown())
end)

test("dungeon journal tracker: Lock Tracker hides the close X and the grip, styled or not", function()
	local w, ns = load({ dungeonJournal = true })
	w.dj.locked = true
	local t = Redraw(w)
	ok(not t.close:IsShown() and not t.grip:IsShown(), "DungeonJournal hides them")
	ok(not ns.JournalTracker.Pieces(t.close).x:IsVisible(), "and TimmyUI's X with the button")
	w.dj.locked = false
	Redraw(w)
	ok(ns.JournalTracker.Pieces(t.close).x:IsVisible())
end)

test("dungeon journal tracker: switched off, DungeonJournal redraws at once (its colours, its widths)", function()
	local w, ns = load({ dungeonJournal = true })
	local t = Redraw(w)
	w.dj.completed = true -- the time turns green on the next redraw
	local updates = w.dj.updates
	ns.Set("djTracker", false)
	eq(w.dj.updates, updates + 1, "redrawn")
	same(t.time.textColor, { 0.25, 1.0, 0.35, 1 }, "the finished run's green time")
	same(t.title.textColor, { 1.00, 0.78, 0.20, 1 }, "its gold title")
end)

test("dungeon journal tracker: after an error, the mouse leaves DungeonJournal's buttons alone", function()
	local w, ns = load({ dungeonJournal = true })
	local t = Redraw(w)
	local Set = ns.Fonts.Set
	ns.Fonts.Set = function()
		error("font trouble")
	end
	ns.Set("djTrackerBg", 40)
	forgetErrors(w)
	ns.Fonts.Set = Set
	eq(t.reset.Icon:GetAlpha(), 1, "its own arrows back")
	w:Hover(t.reset)
	eq(t.reset.Icon:GetAlpha(), 1, "not dimmed or brightened")
	w:Hover(nil)
	eq(t.reset.Icon:GetAlpha(), 1)
end)
