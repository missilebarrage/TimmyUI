-- General > Minimap button: the GREY logo on the minimap's edge, opening the settings window.

local function Button(sv, options)
	local w, ns = load(options, sv)
	w.env.Minimap.center = { 1000, 600 }
	return w, ns, ns.MinimapButton.Button()
end

-- Drags the button until the mouse is at x, y (in the minimap's units).
local function Drag(w, button, x, y)
	button.scripts.OnDragStart(button, "LeftButton")
	w.cursor = { x, y }
	if button.scripts.OnUpdate then
		button.scripts.OnUpdate(button, 0.02)
	end
	button.scripts.OnDragStop(button)
end

-- Where the button's middle is from the minimap's.
local function Spot(button)
	local point, relative, relativePoint, x, y = button:GetPoint(1)
	eq(point .. " " .. relativePoint, "CENTER CENTER")
	eq(relative, button.world.env.Minimap)
	return x, y
end

-- EllesmereUI's group of addon buttons, by its minimap's rules. Apply: its pass over the map, at
-- login and when told (_EMM_ApplyMinimap): it takes the map's named buttons and hides them, and
-- from then on their Show and Hide say which are wanted. Open: its panel with those; their names.
local function Group(w)
	local panel = w:CreateFrame("Frame", nil, w.UIParent)
	panel:Hide()
	local buttons, wanted, hooked, quiet = {}, {}, {}, false
	local group = { passes = 0 }
	function group.Apply()
		group.passes = group.passes + 1
		buttons = {}
		for _, parent in ipairs({ w.env.Minimap, panel }) do
			for _, child in ipairs({ parent:GetChildren() }) do
				local name = child:GetName()
				if child:IsObjectType("Button") and name and not name:match("%d+$") and child:GetWidth() >= 20 then
					if wanted[child] == nil then
						wanted[child] = child:IsShown()
					end
					buttons[#buttons + 1] = child
				end
			end
		end
		quiet = true
		for _, button in ipairs(buttons) do
			button:Hide()
			button:SetAlpha(0)
			if not hooked[button] then
				hooked[button] = true
				for _, method in ipairs({ "Show", "Hide" }) do
					w.env.hooksecurefunc(button, method, function()
						if not quiet then
							wanted[button] = method == "Show"
							button:SetAlpha(0)
						end
					end)
				end
			end
		end
		quiet = false
		panel:Hide()
	end
	function group.Open()
		local names = {}
		panel:Show()
		quiet = true
		for index, button in ipairs(buttons) do
			if wanted[button] then
				names[#names + 1] = button:GetName()
				button:SetParent(panel)
				button:ClearAllPoints()
				button:SetPoint("TOPLEFT", panel, "TOPLEFT", 4 + (index - 1) * 28, -4)
				button:SetAlpha(1)
				button:Show()
			end
		end
		quiet = false
		return names
	end
	return group
end

test("minimap button: there from the start; the General page switches it off", function()
	local _, new = load({ fresh = true })
	ok(new.MinimapButton.Button():IsVisible(), "on a new install")
	local w, ns = load()
	local button = ns.MinimapButton.Button()
	ok(button:IsVisible(), "and after an update")
	local option = Option(w, "general", "minimapButton")
	eq(option:GetValue(), true)
	option:SetValue(false)
	ok(not button:IsShown())
	local _, again = load(nil, w.env.TimmyUIDB)
	ok(not again.MinimapButton.Button():IsShown(), "stays off")
	option:SetValue(true)
	ok(button:IsShown())
	eq(ns.MinimapButton.Button(), button, "the same one")
end)

test("minimap button: the first build's default, off, goes from every profile", function()
	local function Values(schema)
		local _, ns = load(nil, {
			schema = schema,
			profiles = { Default = { minimapButton = false }, Druid = { minimapButton = false } },
		})
		return { ns.Profiles.Get("Default").minimapButton, ns.Profiles.Get("Druid").minimapButton }
	end
	same(Values(3), { true, true })
	same(Values(4), { false, false }, "switched off since: it stays so")
end)

test("minimap button: in EllesmereUI's group at login, and as it is switched off and on", function()
	local w, ns, button = Button()
	local group = Group(w)
	w.env._EMM_ApplyMinimap = group.Apply
	group.Apply()
	ok(not button:IsVisible(), "not on the map")
	same(group.Open(), { "TimmyUIMinimapButton" })
	ok(button:IsVisible())
	ns.Set("minimapButton", false)
	eq(group.passes, 2, "told at once")
	same(group.Open(), {})
	ok(not button:IsVisible())
	ns.Set("minimapButton", true)
	ok(not button:IsVisible())
	same(group.Open(), { "TimmyUIMinimapButton" })
	ns.Set("minimapAngle", 10)
	eq(group.passes, 3, "only when it comes or goes")
end)

test("minimap button: off at login, switched on later: straight into EllesmereUI's group", function()
	local w, ns, button = Button({ minimapButton = false })
	local group = Group(w)
	group.Apply()
	same(group.Open(), {})
	-- Even if EllesmereUI can't be told: it listens to Show.
	ns.Set("minimapButton", true)
	eq(button:GetAlpha(), 0, "not on the map")
	same(group.Open(), { "TimmyUIMinimapButton" })
	eq(button:GetAlpha(), 1)
end)

test("minimap button: the logo in the game's ring, as addon buttons are made", function()
	local w, _, button = Button()
	eq(button:GetName(), "TimmyUIMinimapButton", "EllesmereUI calls it by what's before MinimapButton: TimmyUI")
	eq(button:GetParent(), w.env.Minimap)
	same({ button:GetSize() }, { 31, 31 })
	eq(button.icon:GetTexture(), "Interface\\AddOns\\TimmyUI\\Media\\Grey.tga")
	same({ button.icon:GetSize() }, { 20, 20 })
	same({ button.icon:GetPoint(1) }, { "CENTER", button, "TOPLEFT", 16.6, -16.2 }, "in the ring's opening")
	local ring
	for _, region in ipairs({ button:GetRegions() }) do
		if region:GetTexture() == "Interface\\Minimap\\MiniMap-TrackingBorder" then
			ring = region
		end
	end
	same({ ring:GetSize() }, { 53, 53 })
	eq(button:GetHighlightTexture():GetTexture(), "Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")
	local w2 = World.new()
	w2.env.WOW_PROJECT_ID, w2.env.WOW_PROJECT_MAINLINE = 1, 1
	local modern = w2:Load(ROOT).MinimapButton.Button()
	same({ modern.icon:GetPoint(1) }, { "CENTER", modern, "TOPLEFT", 15.5, -15.5 }, "the newer ring's is in the middle")
end)

test("minimap button: the picture is one the game can read, the AddOns list's icon too", function()
	local toc = assert(io.open("TimmyUI/TimmyUI.toc"))
	local icon = toc:read("*a"):match("\n## IconTexture: ([^\r\n]+)")
	toc:close()
	eq(icon, "Interface\\AddOns\\TimmyUI\\Media\\Grey.tga", "the same logo in the AddOns list")
	local file = assert(io.open("TimmyUI/Media/Grey.tga", "rb"))
	local data = file:read("*a")
	file:close()
	eq(data:byte(3), 2, "an uncompressed TGA")
	same({ data:byte(13) + 256 * data:byte(14), data:byte(15) + 256 * data:byte(16) }, { 64, 64 }, "a power of two")
	eq(data:byte(17), 32, "with an alpha channel")
	eq(#data, 18 + 64 * 64 * 4)
	local clear = 0
	for i = 18 + 4, #data, 4 do
		clear = clear + (data:byte(i) < 255 and 1 or 0)
	end
	eq(clear, 0, "none of it see-through")
end)

test("minimap button: a click opens the settings, another closes them; not in combat", function()
	local w, ns, button = Button()
	button:Press("LeftButton")
	ok(ns.Window.IsShown())
	button:Press("RightButton")
	ok(not ns.Window.IsShown(), "either mouse button")
	w:EnterCombat()
	button:Press("LeftButton")
	ok(not ns.Window.IsShown())
	ok(w.printed[#w.printed]:find(ns.L.OPTIONS_IN_COMBAT, 1, true), "it says why")
end)

test("minimap button: dragging moves it along the map's edge, kept in the profile", function()
	local w, ns, button = Button()
	local x, y = Spot(button)
	near(x, 75 * math.cos(math.rad(215)), "low on the left at first")
	near(y, 75 * math.sin(math.rad(215)))
	same(button.dragButtons, { "LeftButton" })
	button.scripts.OnDragStart(button, "LeftButton")
	w.cursor = { 1000, 300 }
	button.scripts.OnUpdate(button, 0.02)
	near(select(2, Spot(button)), -75, "with the mouse as it's dragged")
	eq(ns.db.minimapAngle, 215, "saved once let go")
	Drag(w, button, 1000, 900)
	x, y = Spot(button)
	near(x, 0, "above the map's middle")
	near(y, 75)
	eq(ns.db.minimapAngle, 90)
	eq(button.scripts.OnUpdate, nil, "let go")
	Drag(w, button, 1300, 599.99)
	eq(ns.db.minimapAngle, 359.9, "a hair under the right")
	Drag(w, button, 1100, 650)
	eq(ns.db.minimapAngle, 26.6, "to a tenth of a degree: no jump as it's let go")
	Drag(w, button, 700, 600)
	eq(ns.db.minimapAngle, 180)
	local _, again = load(nil, w.env.TimmyUIDB)
	near((Spot(again.MinimapButton.Button())), -75, "there after a reload")
	ns.Profiles.New("Druid")
	Drag(w, button, 1000, 100)
	near(select(2, Spot(button)), -75)
	ns.Profiles.Use("Default")
	near((Spot(button)), -75, "each profile its own")
end)

test("minimap button: on a square map it keeps to the sides", function()
	local w, _, button = Button()
	w.env.GetMinimapShape = function()
		return "SQUARE"
	end
	Drag(w, button, 1200, 700)
	local x, y = Spot(button)
	near(x, 75, "the right side")
	near(y, 37.5, nil, 0.1)
	Drag(w, button, 900, 700)
	x, y = Spot(button)
	near(x, -75, "a corner")
	near(y, 75)
end)

test("minimap button: the map's own scale counts", function()
	local w, ns, button = Button()
	w.env.Minimap:SetScale(2)
	Drag(w, button, 2000, 1800)
	eq(ns.db.minimapAngle, 90)
end)

test("minimap button: an addon that gathers buttons keeps it where it wants", function()
	local w, ns, button = Button()
	w.tooltip = {}
	w:Hover(button)
	local function Lines()
		local lines = {}
		for _, call in ipairs(w.tooltip) do
			if call[1] == "SetText" or call[1] == "AddLine" then
				lines[#lines + 1] = call[2]
			end
		end
		return lines
	end
	same(Lines(), { "Grey Tools", "Click to open the settings.", "Drag to move." })
	local group = w:CreateFrame("Frame", nil, w.UIParent)
	button:SetParent(group)
	button:ClearAllPoints()
	button:SetPoint("TOPLEFT", group, "TOPLEFT", 4, -4)
	Drag(w, button, 1000, 900)
	ns.Set("minimapAngle", 10)
	same({ button:GetPoint(1) }, { "TOPLEFT", group, "TOPLEFT", 4, -4 })
	w:Hover(nil)
	w.tooltip = {}
	w:Hover(button)
	same(Lines(), { "Grey Tools", "Click to open the settings." })
	button:Press("LeftButton")
	ok(ns.Window.IsShown(), "it still opens the settings")
	-- Such addons listen to Show and Hide.
	local calls = {}
	for _, method in ipairs({ "Show", "Hide" }) do
		w.env.hooksecurefunc(button, method, function()
			calls[#calls + 1] = method
		end)
	end
	ns.Set("minimapButton", false)
	ns.Set("minimapButton", true)
	same(calls, { "Hide", "Show" })
end)
