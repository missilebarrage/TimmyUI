-- A fake WoW Forever client, just big enough to run TimmyUI offline.
--
-- It models what matters for this addon: frames, visibility and alpha, fonts that must be
-- set before text, alpha animations on a clock, events and timers, the player's auras and
-- when they are secret, the game's options page, and Blizzard's custom aura container: aura groups
-- with spell-ID filters, buttons built in initializeFrame, assigned-aura animations, full
-- refreshes that replay them, and the rule that addon code may not touch an aura button (or
-- anything inside it) while aura data is secret, except while the button is being created.
local World = {}
World.__index = World

local ADDON = "TimmyUI"
local SECRET = setmetatable({}, {
	__tostring = function()
		return "<secret>"
	end,
})

local function copy(t)
	if type(t) ~= "table" then
		return t
	end
	local out = {}
	for k, v in pairs(t) do
		out[k] = copy(v)
	end
	return out
end

------------------------------------------------------------------------------
-- Widgets

local Region = {}

-- Methods of restricted objects (aura buttons and their contents) check the rule first.
local function Index(class)
	return function(obj, key)
		local m = class[key]
		if type(m) == "function" and rawget(obj, "restricted") then
			return function(self, ...)
				local w = rawget(self, "world")
				if w.aurasSecret and not w.creationWindow then
					error("aura button access refused while auras are secret (" .. key .. ")", 2)
				end
				return m(self, ...)
			end
		end
		return m
	end
end

local function New(world, class, kind, parent)
	local obj = {
		world = world,
		kind = kind,
		parent = parent,
		shown = true,
		alpha = 1,
		points = {},
		w = 0,
		h = 0,
		scale = 1,
		scripts = {},
		hooks = {},
		children = {},
	}
	if parent and (rawget(parent, "restricted") or rawget(parent, "auraButton")) then
		obj.restricted = true
	end
	if parent then
		table.insert(parent.children, obj)
	end
	return setmetatable(obj, { __index = Index(class) })
end

function Region:GetObjectType()
	return self.kind
end

function Region:IsObjectType(kind)
	return self.kind == kind or kind == "Region" or (kind == "Frame" and self.isFrame)
end

function Region:GetParent()
	return self.parent
end

function Region:GetName()
	return self.name
end

-- Moves the region under another parent (it shows with its new parent).
function Region:SetParent(parent)
	local old = self.parent
	if old == parent then
		return
	end
	if old then
		for index, child in ipairs(old.children) do
			if child == self then
				table.remove(old.children, index)
				break
			end
		end
	end
	self.parent = parent
	if parent then
		table.insert(parent.children, self)
	end
	self.world:VisibilityChanged()
end

function Region:SetPoint(point, rel, relPoint, x, y)
	if type(rel) == "number" then
		rel, relPoint, x, y = nil, nil, rel, relPoint
	end
	assert(type(point) == "string", "SetPoint needs a point")
	for _, v in ipairs({ x or 0, y or 0 }) do
		assert(type(v) == "number" and v == v and v ~= math.huge and v ~= -math.huge, "bad offset")
	end
	table.insert(self.points, { point, rel or self.parent, relPoint or point, x or 0, y or 0 })
end

function Region:GetPoint(i)
	local p = self.points[i or 1]
	if p then
		return p[1], p[2], p[3], p[4], p[5]
	end
end

function Region:GetNumPoints()
	return #self.points
end

function Region:ClearAllPoints()
	self.points = {}
	self.center = nil
end

function Region:SetAllPoints(rel)
	self:ClearAllPoints()
	self.allPoints = rel or self.parent
end

function Region:SetSize(w, h)
	assert(type(w) == "number" and type(h) == "number", "bad size")
	self.w, self.h = w, h
end

function Region:SetWidth(w)
	self.w = w
end

function Region:SetHeight(h)
	self.h = h
end

function Region:GetWidth()
	return self.allPoints and self.allPoints:GetWidth() or self.w
end

function Region:GetHeight()
	return self.allPoints and self.allPoints:GetHeight() or self.h
end

function Region:GetSize()
	return self:GetWidth(), self:GetHeight()
end

function Region:SetShown(shown)
	if rawget(self, "protected") and self.world.combatLockdown and not self.world.secureExecution then
		error("protected frame shown or hidden in combat", 2)
	end
	shown = shown and true or false
	if self.shown ~= shown then
		self.shown = shown
		self.world:VisibilityChanged()
	end
end

function Region:Show()
	self:SetShown(true)
end

function Region:Hide()
	self:SetShown(false)
end

function Region:IsShown()
	return self.shown
end

function Region:IsVisible()
	local r = self
	while r do
		if not r.shown then
			return false
		end
		r = r.parent
	end
	return true
end

function Region:SetAlpha(a)
	assert(type(a) == "number", "bad alpha")
	self.alpha = a
end

function Region:GetAlpha()
	if self.readSecret then
		return World.SECRET_VALUE
	end
	return self.alpha
end

function Region:SetScale(s)
	self.scale = s
end

function Region:GetEffectiveScale()
	local s, r = 1, self
	while r do
		s = s * (r.scale or 1)
		r = r.parent
	end
	return s
end

function Region:SetFrameStrata(strata)
	self.strata = strata
end

function Region:GetFrameStrata()
	return self.strata or (self.parent and self.parent:GetFrameStrata()) or "MEDIUM"
end

function Region:SetFrameLevel(level)
	self.level = level
end

function Region:GetFrameLevel()
	return self.level or 1
end

-- The frame's centre in UIParent coordinates: anchored to UIParent by its CENTER, its TOP (to
-- UIParent's CENTER) or its TOPLEFT (to UIParent's BOTTOMLEFT), or where a drag left it.
function Region:GetCenter()
	if self.center then
		return self.center[1], self.center[2]
	end
	local p = self.points[1]
	local ui = self.world.UIParent
	if p and p[2] == ui and p[1] == "CENTER" and p[3] == "CENTER" then
		return ui.w / 2 + p[4], ui.h / 2 + p[5]
	end
	if p and p[2] == ui and p[1] == "TOP" and p[3] == "CENTER" then
		return ui.w / 2 + p[4], ui.h / 2 + p[5] - (self:GetHeight() or 0) / 2
	end
	if p and p[2] == ui and p[1] == "TOPLEFT" and p[3] == "BOTTOMLEFT" then
		return p[4] + (self:GetWidth() or 0) / 2, p[5] - (self:GetHeight() or 0) / 2
	end
	if self == ui then
		return ui.w / 2, ui.h / 2
	end
	return nil
end

-- The frame's edges in UIParent coordinates, where its centre is known.
function Region:GetLeft()
	local x = self:GetCenter()
	return x and x - (self:GetWidth() or 0) / 2
end

function Region:GetRight()
	local x = self:GetCenter()
	return x and x + (self:GetWidth() or 0) / 2
end

function Region:GetTop()
	local _, y = self:GetCenter()
	return y and y + (self:GetHeight() or 0) / 2
end

-- Textures
function Region:SetTexture(path)
	self.texture = path
	self.atlas = nil
	return true
end

function Region:GetTexture()
	return self.texture
end

function Region:SetColorTexture(r, g, b, a)
	self.texture = "color"
	self.color = { r, g, b, a or 1 }
end

function Region:SetTexCoord(...)
	self.texCoord = { ... }
end

function Region:SetVertexColor(r, g, b, a)
	self.color = { r, g, b, a or 1 }
end

function Region:GetVertexColor()
	return unpack(self.color or { 1, 1, 1, 1 })
end

function Region:SetDesaturated(v)
	self.desaturated = v and true or false
end

function Region:IsDesaturated()
	return self.desaturated == true
end

function Region:SetBlendMode(mode)
	self.blendMode = mode
end

function Region:GetBlendMode()
	return self.blendMode or "BLEND"
end

function Region:SetRotation(radians)
	assert(type(radians) == "number", "SetRotation needs a number")
	self.rotation = radians
end

function Region:GetRotation()
	return self.rotation or 0
end

function Region:SetRotation(radians)
	self.rotation = radians
end

-- A gradient over a texture's colour: { orientation, min colour, max colour }.
function Region:SetGradient(orientation, minColor, maxColor)
	self.gradient = { orientation, minColor, maxColor }
end

function Region:SetAtlas(name)
	self.atlas = name
	self.texture = nil
	return true
end

function Region:GetAtlas()
	return self.atlas
end

function Region:SetDrawLayer(layer, sublevel)
	self.layer, self.sublevel = layer, sublevel
end

function Region:GetDrawLayer()
	return self.layer, self.sublevel or 0
end

function Region:SetSnapToPixelGrid(v)
	self.snapToPixelGrid = v
end

function Region:SetTexelSnappingBias(v)
	self.texelSnappingBias = v
end

function Region:CreateAnimationGroup()
	return self.world:NewAnimationGroup(self)
end

-- Font strings: the font object a string inherits from (its template or SetFontObject) and
-- the font it shows, which SetFont changes without changing the font object.
function Region:SetFontObject(font)
	assert(type(font) == "table" and font.isFont, "SetFontObject needs a font object")
	self.font = font
	self.fontObject = font
end

function Region:GetFontObject()
	return self.fontObject
end

function Region:SetFont(path, size, flags)
	self.font = { isFont = true, path = path, size = size, flags = flags }
	return true
end

function Region:GetFont()
	local font = self.font
	if font then
		return font.path, font.size, font.flags
	end
end

function Region:SetShadowOffset(x, y)
	self.shadowOffset = { x, y }
end

function Region:GetShadowOffset()
	return unpack(self.shadowOffset or { 0, 0 })
end

function Region:SetShadowColor(r, g, b, a)
	self.shadowColor = { r, g, b, a or 1 }
end

function Region:GetShadowColor()
	return unpack(self.shadowColor or { 0, 0, 0, 0 })
end

function Region:SetText(text)
	if self.kind == "FontString" and not self.font then
		error("Font not set", 2)
	end
	assert(text == nil or type(text) == "string" or type(text) == "number", "SetText needs text")
	self.text = text and tostring(text) or ""
	if self.kind == "EditBox" then
		self.world:TextChanged(self, false)
	end
end

function Region:GetText()
	return self.text or ""
end

function Region:SetTextColor(r, g, b, a)
	self.textColor = { r, g, b, a or 1 }
end

function Region:GetTextColor()
	return unpack(self.textColor or { 1, 1, 1, 1 })
end

-- A rough width: 0.6 of the font size per character.
function Region:GetStringWidth()
	local size = self.font and self.font.size or 12
	local _, count = (self.text or ""):gsub("[%z\1-\127\194-\244][\128-\191]*", "")
	return count * size * 0.6
end

-- Whether a text set to one line is cut off at its width.
function Region:IsTruncated()
	return (self.w or 0) > 0 and self:GetStringWidth() > self.w
end

function Region:GetStringHeight()
	return self.font and self.font.size or 12
end

function Region:SetWordWrap(v)
	self.wordWrap = v
end

function Region:SetJustifyH(v)
	self.justifyH = v
end

function Region:GetJustifyH()
	return self.justifyH or "CENTER"
end

function Region:SetJustifyV(v)
	self.justifyV = v
end

------------------------------------------------------------------------------
-- Frames

local Frame = setmetatable({}, { __index = Region })

function Frame:CreateTexture(_, layer)
	local t = New(self.world, Region, "Texture", self)
	t.layer = layer
	return t
end

function Frame:CreateFontString(_, layer, template)
	local fs = New(self.world, Region, "FontString", self)
	fs.layer = layer
	if template then
		local font = self.world.fonts[template]
		assert(font, "unknown font template " .. tostring(template))
		fs.font = font
		fs.fontObject = font
	end
	return fs
end

-- The textures and font strings made by this frame, and the frames made with it as parent.
function Frame:GetRegions()
	local regions = {}
	for _, child in ipairs(self.children) do
		if not child.isFrame then
			regions[#regions + 1] = child
		end
	end
	return unpack(regions)
end

function Frame:GetChildren()
	local frames = {}
	for _, child in ipairs(self.children) do
		if child.isFrame then
			frames[#frames + 1] = child
		end
	end
	return unpack(frames)
end

-- Tests point the mouse at a frame with w:Hover(frame).
function Frame:IsMouseOver()
	return self.world.hovered == self
end

function Frame:SetMouseMotionEnabled(v)
	self.mouseMotion = v
end

function Frame:SetMouseClickEnabled(v)
	self.mouseClick = v
end

-- A button's state textures: SetNormalTexture(file) makes the texture (or takes a texture
-- object), Get... returns it.
local BUTTON_TEXTURES = {
	Normal = "ARTWORK",
	Pushed = "ARTWORK",
	Disabled = "ARTWORK",
	Highlight = "HIGHLIGHT",
}
for state, layer in pairs(BUTTON_TEXTURES) do
	local key = state:lower() .. "Texture"
	Frame["Set" .. state .. "Texture"] = function(self, asset, blendMode)
		if type(asset) == "table" then
			self[key] = asset
		elseif asset == nil or asset == "" then
			if self[key] then
				self[key]:SetTexture(nil)
			end
			return
		else
			self[key] = self[key] or self:CreateTexture(nil, layer)
			self[key]:SetTexture(asset)
		end
		self[key].blendMode = blendMode or self[key].blendMode
	end
	Frame["Get" .. state .. "Texture"] = function(self)
		return self[key]
	end
	Frame["Set" .. state .. "Atlas"] = function(self, atlas)
		self[key] = self[key] or self:CreateTexture(nil, layer)
		self[key]:SetAtlas(atlas)
	end
end

-- BackdropTemplate's backdrop: its info table and the colors of its middle and its edge.
local Backdrop = {}

function Backdrop:SetBackdrop(info)
	if info == self.backdropInfo then
		return
	end
	self.backdropInfo = info
	if info then
		self.backdropColor, self.backdropBorderColor = { 1, 1, 1, 1 }, { 1, 1, 1, 1 }
	end
end

function Backdrop:GetBackdrop()
	return self.backdropInfo
end

function Backdrop:SetBackdropColor(r, g, b, a)
	if self.backdropInfo then
		self.backdropColor = { r, g, b, a or 1 }
	end
end

function Backdrop:GetBackdropColor()
	if self.backdropInfo then
		return unpack(self.backdropColor)
	end
end

function Backdrop:SetBackdropBorderColor(r, g, b, a)
	if self.backdropInfo then
		self.backdropBorderColor = { r, g, b, a or 1 }
	end
end

function Backdrop:GetBackdropBorderColor()
	if self.backdropInfo then
		return unpack(self.backdropBorderColor)
	end
end

function Frame:CreateAnimationGroup()
	return self.world:NewAnimationGroup(self)
end

function Frame:SetScript(name, fn)
	self.scripts[name] = fn
end

function Frame:GetScript(name)
	return self.scripts[name]
end

function Frame:HookScript(name, fn)
	self.hooks[name] = self.hooks[name] or {}
	table.insert(self.hooks[name], fn)
end

function Frame:RegisterEvent(event)
	assert(self.world.knownEvents[event], "unknown event " .. event)
	local w = self.world
	if not w.listeners[self] then
		w.listeners[self] = true
		table.insert(w.listenerOrder, self)
	end
	self.events = self.events or {}
	self.events[event] = true
end

function Frame:RegisterUnitEvent(event, unit)
	self:RegisterEvent(event)
	self.unitEvents = self.unitEvents or {}
	self.unitEvents[event] = unit
end

function Frame:UnregisterEvent(event)
	if self.events then
		self.events[event] = nil
	end
end

function Frame:IsEventRegistered(event)
	return self.events ~= nil and self.events[event] == true
end

function Frame:EnableMouse(v)
	self.mouse = v and true or false
end

function Frame:IsMouseEnabled()
	return self.mouse == true
end

function Frame:EnableKeyboard(v)
	if self.world.combatLockdown then
		error("EnableKeyboard is protected in combat", 2)
	end
	self.keyboard = v and true or false
end

function Frame:SetPropagateKeyboardInput(v)
	if self.world.combatLockdown then
		error("SetPropagateKeyboardInput is protected in combat", 2)
	end
	self.propagate = v and true or false
end

function Frame:EnableMouseWheel(v)
	self.mouseWheel = v
end

function Frame:RegisterForDrag(...)
	self.dragButtons = { ... }
end

function Frame:RegisterForClicks(...)
	self.clickButtons = { ... }
end

function Frame:SetMovable(v)
	self.movable = v
end

function Frame:SetClampedToScreen(v)
	self.clamped = v
end

function Frame:SetToplevel(v)
	self.toplevel = v
end

function Frame:SetDontSavePosition(v)
	self.dontSave = v
end

function Frame:StartMoving()
	assert(self.movable, "StartMoving on a frame that isn't movable")
	self.moving = true
end

function Frame:StopMovingOrSizing()
	self.moving = false
end

-- OnEnable / OnDisable run (with their hooks) when the state changes.
function Frame:SetEnabled(v)
	if rawget(self, "protected") and self.world.combatLockdown then
		error("protected button enabled or disabled in combat", 2)
	end
	local before = self.enabled ~= false
	self.enabled = v
	local now = v ~= false and v ~= nil
	if before ~= now then
		local name = now and "OnEnable" or "OnDisable"
		if self.scripts[name] then
			self.scripts[name](self)
		end
		for _, hook in ipairs(self.hooks[name] or {}) do
			hook(self)
		end
	end
end

function Frame:SetAttribute(key, value)
	if rawget(self, "protected") and self.world.combatLockdown then
		error("attribute of a protected frame set in combat", 2)
	end
	self.attributes = self.attributes or {}
	self.attributes[key] = value
end

function Frame:GetAttribute(key)
	return self.attributes and self.attributes[key]
end

function Frame:GetFontString()
	return self.Text
end

-- A button's text goes to the font string it was given (Button:SetFontString).
function Frame:SetFontString(fs)
	self.Text = fs
	self.ownFontString = true
end

function Frame:SetText(text)
	Region.SetText(self, text)
	if rawget(self, "ownFontString") and self.Text then
		self.Text:SetText(text)
	end
end

function Frame:SetHitRectInsets(...)
	self.hitRectInsets = { ... }
end

-- In front of the frames of its strata: the last one raised has the highest w.raised.
function Frame:Raise()
	self.world.raised = (self.world.raised or 0) + 1
	self.raised = self.world.raised
end

function Frame:Enable()
	self:SetEnabled(true)
end

function Frame:Disable()
	self:SetEnabled(false)
end

function Frame:IsEnabled()
	return self.enabled ~= false
end

-- Buttons
function Frame:Click(button)
	if self.kind == "CheckButton" then
		self.checked = not self.checked
	end
	if self.scripts.OnClick then
		self.scripts.OnClick(self, button or "LeftButton", true)
	end
end

function Frame:SetChecked(v)
	self.checked = v and true or false
end

-- Test helper: a mouse click with `mouse` ("LeftButton" unless given) on button `self`, as the game
-- sends it: OnClick and its hooks run for each half the button is registered for (press, then
-- release) with (self, mouse, down). A secure action button acts on the release of a mouse
-- click: its "*type<n>" (or "type<n>", "type") attribute's action goes to w.secureActions (a
-- macro: its text). PreClick and PostClick run around them. An InsecureActionButtonTemplate button
-- acts out of combat only, on the press unless its "useOnKeyDown" attribute is false: type "click"
-- clicks its "clickbutton" as the game does.
function Frame:Press(mouse)
	mouse = mouse or "LeftButton"
	local w = self.world
	local function Registered(down)
		for _, name in ipairs(self.clickButtons or { "LeftButtonUp" }) do
			if name == (down and "AnyDown" or "AnyUp") or name == mouse .. (down and "Down" or "Up") then
				return true
			end
		end
		return false
	end
	local number = ({ LeftButton = 1, RightButton = 2, MiddleButton = 3 })[mouse]
	for _, down in ipairs({ true, false }) do
		if Registered(down) then
			if self.scripts.PreClick then
				self.scripts.PreClick(self, mouse, down)
			end
			if rawget(self, "template") == "InsecureActionButtonTemplate" and not w.combatLockdown then
				local attr = self.attributes or {}
				assert(attr.type == "click", "only clicks are modelled")
				if down == (attr.useOnKeyDown ~= false) and attr.clickbutton then
					w.secureExecution = true
					attr.clickbutton:Click(mouse)
					w.secureExecution = false
				end
			end
			if rawget(self, "protected") and not down then
				local attr = self.attributes or {}
				local kind = attr["*type" .. number] or attr["type" .. number] or attr.type
				if kind == "macro" then
					table.insert(
						w.secureActions,
						attr["*macrotext" .. number] or attr["macrotext" .. number] or attr.macrotext
					)
				elseif kind then
					table.insert(w.secureActions, kind)
				end
			end
			if self.scripts.OnClick then
				self.scripts.OnClick(self, mouse, down)
			end
			for _, hook in ipairs(self.hooks.OnClick or {}) do
				hook(self, mouse, down)
			end
			if self.scripts.PostClick then
				self.scripts.PostClick(self, mouse, down)
			end
		end
	end
end

-- Cooldown frames (CooldownFrameTemplate): what they show, in seconds (cooldown.shown = { start,
-- duration } or nil).
function Frame:SetCooldown(start, duration)
	assert(type(start) == "number" and type(duration) == "number", "SetCooldown(start, duration)")
	self.shownCooldown = { start, duration }
end

function Frame:Clear()
	self.shownCooldown = nil
end

function Frame:GetCooldownTimes()
	local cd = self.shownCooldown
	if not cd then
		return 0, 0
	end
	return cd[1] * 1000, cd[2] * 1000
end

function Frame:SetDrawEdge(v)
	self.drawEdge = v
end

function Frame:SetDrawBling(v)
	self.drawBling = v
end

function Frame:SetHideCountdownNumbers(v)
	self.hideNumbers = v
end

function Frame:SetSwipeColor(...)
	self.swipeColor = { ... }
end

function Frame:SetNumeric(v)
	self.numeric = v and true or false
end

function Frame:GetChecked()
	return self.checked == true
end

-- Edit boxes
function Frame:SetAutoFocus(v)
	self.autoFocus = v
end

function Frame:SetMaxLetters(n)
	self.maxLetters = n
end

function Frame:SetFocus()
	local was = self.focused
	self.world.focus = self
	self.focused = true
	if not was then
		if self.scripts.OnEditFocusGained then
			self.scripts.OnEditFocusGained(self)
		end
		for _, hook in ipairs(self.hooks.OnEditFocusGained or {}) do
			hook(self)
		end
	end
end

function Frame:HasFocus()
	return self.focused == true
end

function Frame:ClearFocus()
	if self.focused then
		self.focused = false
		if self.world.focus == self then
			self.world.focus = nil
		end
		if self.scripts.OnEditFocusLost then
			self.scripts.OnEditFocusLost(self)
		end
	end
end

function Frame:SetMultiLine(v)
	self.multiLine = v and true or false
end

function Frame:IsMultiLine()
	return self.multiLine == true
end

-- What is highlighted: { start, stop } (0, -1 = all of it), nil for nothing.
function Frame:HighlightText(start, stop)
	self.highlight = { start or 0, stop or -1 }
end

function Frame:SetCursorPosition(position)
	self.cursorPosition = position
end

function Frame:GetCursorPosition()
	return self.cursorPosition or 0
end

function Frame:SetTextInsets(...)
	self.textInsets = { ... }
end

-- Scroll frames
function Frame:SetScrollChild(child)
	self.scrollChild = child
end

function Frame:GetVerticalScrollRange()
	return 0
end

function Frame:SetVerticalScroll(v)
	self.verticalScroll = v
end

function Frame:GetVerticalScroll()
	return self.verticalScroll or 0
end

-- Sliders: a value within min-max, OnValueChanged(self, value, userInput) when it changes.
function Frame:SetOrientation(v)
	self.orientation = v
end

function Frame:SetMinMaxValues(lo, hi)
	self.minValue, self.maxValue = lo, hi
end

function Frame:GetMinMaxValues()
	return self.minValue, self.maxValue
end

function Frame:SetValueStep(step)
	self.valueStep = step
end

function Frame:GetValueStep()
	return self.valueStep
end

function Frame:SetObeyStepOnDrag(v)
	self.obeyStep = v
end

function Frame:SetThumbTexture(texture)
	self.thumbTexture = texture
end

function Frame:GetThumbTexture()
	return self.thumbTexture
end

function Frame:SetValue(v, userInput)
	assert(type(v) == "number", "SetValue needs a number")
	if self.minValue then
		v = math.max(self.minValue, math.min(self.maxValue, v))
	end
	if self.value ~= v then
		self.value = v
		if self.scripts.OnValueChanged then
			self.scripts.OnValueChanged(self, v, userInput == true)
		end
	end
end

function Frame:GetValue()
	return self.value
end

-- Test helper: the player drags slider `self` to `v`.
function Frame:Drag(v)
	self:SetValue(v, true)
end

-- Dropdowns (WowStyle1DropdownTemplate)
function Frame:SetupMenu(generator)
	self.generator = generator
	self:GenerateMenu()
end

function Frame:GenerateMenu()
	local radios = {}
	local root = {}
	function root.CreateRadio(_, text, isSelected, setSelected, value)
		table.insert(radios, { text = text, isSelected = isSelected, setSelected = setSelected, value = value })
	end
	function root.CreateTitle() end
	function root.CreateDivider() end
	self.generator(self, root)
	self.radios = radios
	for _, radio in ipairs(radios) do
		if radio.isSelected(radio.value) then
			self.selectedText = radio.text
		end
	end
end

function Frame:IsMenuOpen()
	return false
end

-- Test helper: picks the menu entry with `value`.
function Frame:Pick(value)
	for _, radio in ipairs(self.radios) do
		if radio.value == value then
			radio.setSelected(value)
			self:GenerateMenu()
			return
		end
	end
	error("no menu entry " .. tostring(value))
end

------------------------------------------------------------------------------
-- Animations

function World:NewAnimationGroup(parent)
	local w = self
	local group = { parent = parent, animations = {}, scripts = {}, playing = false, elapsed = 0, world = w }
	group.restricted = rawget(parent, "restricted") or rawget(parent, "auraButton")
	-- Animations inside an aura button follow the button's access rule.
	local function guard(what)
		if group.restricted and w.aurasSecret and not w.creationWindow then
			error("aura button access refused while auras are secret (" .. what .. ")", 3)
		end
	end
	local G = {}
	function G:CreateAnimation(kind)
		guard("CreateAnimation")
		assert(kind == "Alpha" or kind == "Translation", "only alpha and translation animations are modelled")
		assert(not self.registered, "AddAnimations is forbidden once registered")
		local anim = { kind = kind, duration = 0, order = 1, from = 1, to = 1, offsetX = 0, offsetY = 0 }
		local A = {}
		-- Translation: how far it moves its target over its duration.
		function A:SetOffset(x, y)
			assert(self.kind == "Translation", "SetOffset is a translation's")
			self.offsetX, self.offsetY = x, y
		end
		function A:GetOffset()
			return self.offsetX, self.offsetY
		end
		function A:SetSmoothing(v)
			self.smoothing = v
		end
		function A:SetFromAlpha(v)
			guard("SetFromAlpha")
			self.from = v
		end
		function A:SetToAlpha(v)
			guard("SetToAlpha")
			self.to = v
		end
		function A:SetDuration(v)
			guard("SetDuration")
			assert(type(v) == "number" and v >= 0, "bad duration")
			self.duration = v
		end
		function A:GetDuration()
			return self.duration
		end
		function A:SetOrder(v)
			guard("SetOrder")
			self.order = v
		end
		function A:SetTarget(target)
			guard("SetTarget")
			assert(not group.registered, "ChangeAnimationTarget is forbidden once registered")
			self.target = target
		end
		function A:GetTarget()
			return self.target or group.parent
		end
		setmetatable(anim, { __index = A })
		table.insert(self.animations, anim)
		return anim
	end
	function G:SetToFinalAlpha(v)
		guard("SetToFinalAlpha")
		self.toFinal = v
	end
	function G:SetScript(name, fn)
		guard("SetScript")
		self.scripts[name] = fn
	end
	function G:Play()
		guard("Play")
		self.playing = true
		self.elapsed = 0
		w:ApplyAnimation(self)
	end
	function G:Stop()
		guard("Stop")
		self.playing = false
		-- What a translation moved goes back.
		for _, a in ipairs(self.animations) do
			if a.kind == "Translation" then
				local target = a.target or self.parent
				target.translationX, target.translationY = 0, 0
			end
		end
	end
	function G:IsPlaying()
		if self.registered then
			error("QueryAnimationProgress is forbidden once registered", 2)
		end
		return self.playing
	end
	function G:GetParent()
		return self.parent
	end
	setmetatable(group, { __index = G })
	table.insert(self.animationGroups, group)
	return group
end

local function Total(group)
	local byOrder = {}
	for _, a in ipairs(group.animations) do
		byOrder[a.order] = math.max(byOrder[a.order] or 0, a.duration)
	end
	local total = 0
	for _, length in pairs(byOrder) do
		total = total + length
	end
	return total
end

-- Sets each target's alpha (and how far translations have moved it: target.translationX/Y) for
-- the group's progress. Animations with the same order run together; orders run one after
-- another, and what earlier orders moved stays moved until the group ends.
function World:ApplyAnimation(group)
	local orders, byOrder = {}, {}
	for _, a in ipairs(group.animations) do
		if not byOrder[a.order] then
			byOrder[a.order] = {}
			table.insert(orders, a.order)
		end
		table.insert(byOrder[a.order], a)
	end
	table.sort(orders)
	local moved = {} -- [target] = { x, y }: what translations of the orders done moved it
	local function Moved(target)
		moved[target] = moved[target] or { 0, 0 }
		return moved[target]
	end
	local t = group.elapsed
	for i, order in ipairs(orders) do
		local length = 0
		for _, a in ipairs(byOrder[order]) do
			length = math.max(length, a.duration)
		end
		if t <= length or i == #orders then
			-- Translations of one order add up (an instant one and a slow one make a slide in).
			local now = {}
			for _, a in ipairs(byOrder[order]) do
				local f = a.duration > 0 and math.min(1, t / a.duration) or 1
				local target = a.target or group.parent
				if a.kind == "Translation" then
					local m = Moved(target)
					local at = now[target] or { m[1], m[2] }
					now[target] = { at[1] + a.offsetX * f, at[2] + a.offsetY * f }
				else
					target.alpha = a.from + (a.to - a.from) * f
				end
			end
			for target, at in pairs(now) do
				target.translationX, target.translationY = at[1], at[2]
			end
			return
		end
		for _, a in ipairs(byOrder[order]) do
			if a.kind == "Translation" then
				local m = Moved(a.target or group.parent)
				m[1], m[2] = m[1] + a.offsetX, m[2] + a.offsetY
			end
		end
		t = t - length
	end
end

-- Writes a button's duration text the way the game's binding does. A zero duration (an aura
-- without one) disables the binding: nothing is written.
function World:UpdateDurationText(button)
	local d = button.durationText
	if not d then
		return
	end
	local aura = button.aura
	if not aura or not aura.duration or aura.duration <= 0 then
		return
	end
	local elapsed = self.now - aura.start
	local remaining = math.max(0, aura.duration - elapsed)
	local input = ({ [0] = remaining, [2] = elapsed })[d.property]
	assert(input, "unmodelled duration property " .. tostring(d.property))
	d.fs.text = d.formatter:FormatNumber(remaining)
	self:ApplyBindingColor(d.fs, d.curve:Evaluate(input))
end

-- Where the game's binding puts a colour's alpha (options.fadeChannel: "alpha" (default),
-- "vertex", "text", "none", or "secret": applied like "alpha" but unreadable).
function World:ApplyBindingColor(fs, color)
	local r, g, b, a = color:GetRGBA()
	local channel = self.options.fadeChannel or "alpha"
	fs.textColor = { r, g, b, channel == "text" and a or 1 }
	if channel == "alpha" or channel == "secret" then
		fs.alpha = a
	elseif channel == "vertex" then
		fs.color = { 1, 1, 1, a }
	end
	fs.readSecret = channel == "secret"
end

function World:StepDurationTexts()
	for _, f in ipairs(self.frames) do
		if f.kind == "AuraContainer" then
			for _, group in ipairs(f.groups) do
				for _, button in ipairs(group.buttons) do
					if button.aura then
						self:UpdateDurationText(button)
					end
				end
			end
		end
	end
end

function World:StepAnimations(dt)
	for _, group in ipairs(self.animationGroups) do
		if group.playing then
			group.elapsed = group.elapsed + dt
			if group.elapsed >= Total(group) then
				group.playing = false
				group.elapsed = Total(group)
				if group.toFinal then
					self:ApplyAnimation(group)
				else
					for _, a in ipairs(group.animations) do
						if a.kind == "Alpha" then
							(a.target or group.parent).alpha = 1
						end
					end
				end
				-- A translation's move ends with the group.
				for _, a in ipairs(group.animations) do
					if a.kind == "Translation" then
						local target = a.target or group.parent
						target.translationX, target.translationY = 0, 0
					end
				end
				if group.scripts.OnFinished then
					group.scripts.OnFinished(group)
				end
			else
				self:ApplyAnimation(group)
			end
		end
	end
end

------------------------------------------------------------------------------
-- The custom aura container

local Container = setmetatable({}, { __index = Frame })

function Container:SetUnit(unit)
	self.unit = unit
end

function Container:SetEditModePreviewEnabled(v)
	self.editModePreview = v
end

function Container:SetFlowLayoutAxis(axis)
	self.axis = axis
end

function Container:SetFlowLayoutAnchorPoint(point)
	self.flowPoint = point
end

function Container:SetFlowLayoutGrowthDirection(h, v)
	self.growth = { h, v }
end

function Container:AddAuraGroup(key, filter, options)
	assert(type(key) == "string" and key ~= "", "groupKey must be a non-empty string.")
	assert(not self.groupsByKey[key], "aura group already exists with this key.")
	assert(filter == "HELPFUL" or filter == "HARMFUL", "bad filter")
	local w = self.world
	local group = {
		key = key,
		filter = filter,
		enabled = true,
		maxFrameCount = options.maxFrameCount or math.huge,
		candidateFilters = copy(options.candidateFilters),
		layout = copy(options.layout),
		buttons = {},
	}
	self.groupsByKey[key] = group
	table.insert(self.groups, group)
	for _ = 1, 10 do
		table.insert(group.buttons, w:NewAuraButton(self, options.initializeFrame))
	end
	self:FullRefresh()
end

function Container:SetAuraGroupCandidateFilters(key, filters)
	local group = assert(self.groupsByKey[key], "aura group not found")
	group.candidateFilters = copy(filters)
	self:FullRefresh()
end

function Container:SetAuraGroupEnabled(key, enabled)
	local group = assert(self.groupsByKey[key], "aura group not found")
	assert(type(enabled) == "boolean", "enabled must be a boolean.")
	group.enabled = enabled
	self:FullRefresh()
end

function Container:SetAuraGroupLayout(key, layout)
	local group = assert(self.groupsByKey[key], "aura group not found")
	group.layout = copy(layout)
end

local function Matches(group, aura)
	local include = group.candidateFilters and group.candidateFilters.includeSpellIDs
	if group.filter ~= "HELPFUL" or not aura.helpful then
		return false
	end
	return include == nil or include[aura.spellId] == true
end

-- What the game does to a button: show or hide it and play its animations. Not subject to
-- the addon restriction.
local function Assign(button, aura)
	button.aura = aura
	Region.SetShown(button, true)
	for _, group in ipairs(button.assignedAnimations) do
		group.playing = true
		group.elapsed = 0
		button.world:ApplyAnimation(group)
	end
	button.world:UpdateDurationText(button)
end

local function Clear(button)
	button.aura = nil
	Region.SetShown(button, false)
	for _, group in ipairs(button.assignedAnimations) do
		group.playing = false
	end
end

-- Matches auras to groups. `full` clears every assignment first (UpdateAllAuras), which
-- replays the animations of auras that are still there.
function Container:Refresh(full)
	if not Region.IsVisible(self) then
		return
	end
	for _, group in ipairs(self.groups) do
		local current = group.buttons[1].aura and group.buttons[1] or nil
		if full and current then
			Clear(current)
			current = nil
		end
		local match
		if group.enabled then
			for _, aura in ipairs(self.world.auras) do
				if Matches(group, aura) then
					match = aura
					break
				end
			end
		end
		if current and current.aura ~= match then
			Clear(current)
			current = nil
		elseif current then
			self.world:UpdateDurationText(current) -- the same aura updated (a refresh)
		end
		if match and not current then
			Assign(group.buttons[1], match)
		end
	end
end

function Container:FullRefresh()
	self:Refresh(true)
end

-- The lane line by line, the way the flow layout stacks it: one line per row with a buff
-- (groups by layoutIndex), holding its visible text or "" when it is faded out.
function Container:Lines()
	local w = self.world
	local order = {}
	for i, group in ipairs(self.groups) do
		order[#order + 1] = { group = group, i = i }
	end
	table.sort(order, function(a, b)
		local la = a.group.layout and a.group.layout.layoutIndex or math.huge
		local lb = b.group.layout and b.group.layout.layoutIndex or math.huge
		if la ~= lb then
			return la < lb
		end
		return a.i < b.i
	end)
	local lines = {}
	for _, entry in ipairs(order) do
		local button = entry.group.buttons[1]
		if entry.group.enabled and button.aura and Region.IsVisible(button) then
			local text = ""
			local function walk(obj)
				local colorAlpha = (obj.textColor and obj.textColor[4] or 1) * (obj.color and obj.color[4] or 1)
				if obj.kind == "FontString" and obj.shown and w:EffectiveAlpha(obj) * colorAlpha > 0.01 then
					text = obj.text or ""
				end
				for _, child in ipairs(obj.children) do
					walk(child)
				end
			end
			walk(button)
			lines[#lines + 1] = text
		end
	end
	return lines
end

-- Rows the player can see: shown buttons whose contents aren't faded out.
function Container:VisibleTexts()
	local out = {}
	local w = self.world
	local function walk(obj)
		local colorAlpha = (obj.textColor and obj.textColor[4] or 1) * (obj.color and obj.color[4] or 1)
		if
			obj.kind == "FontString"
			and obj.shown
			and w:EffectiveAlpha(obj) * colorAlpha > 0.01
			and (obj.text or "") ~= ""
		then
			table.insert(out, obj.text)
		end
		for _, child in ipairs(obj.children) do
			walk(child)
		end
	end
	for _, group in ipairs(self.groups) do
		for _, button in ipairs(group.buttons) do
			if Region.IsVisible(button) then
				walk(button)
			end
		end
	end
	return out
end

function World:NewAuraButton(container, initializeFrame)
	local button = New(self, Frame, "Button", container)
	button.isFrame = true
	button.auraButton = true
	button.shown = false
	button.mouse = true
	button.assignedAnimations = {}
	local w = self
	local function register(list)
		return function(btn, group)
			assert(rawget(group, "parent") and w:IsDescendant(group.parent, btn), "animation must belong to the button")
			for _, a in ipairs(group.animations) do
				local target = a.target or group.parent
				assert(
					target.kind == "FontString" or target.kind == "Texture",
					"bad object in function call (expected object type 'Region', got '" .. target.kind .. "')"
				)
				assert(w:IsDescendant(target, btn), "animation target must be in the button")
			end
			for _, g in ipairs(list) do
				assert(g ~= group, "Display element has already been added.")
			end
			group.registered = true
			table.insert(list, group)
		end
	end
	button.AddAuraAssignedAnimation = not self.options.noAnimationAPI and register(button.assignedAnimations) or nil
	-- Duration text: the game formats the text and colours it through the curve, from the
	-- assigned aura's duration, on every update.
	if not self.options.noDurationText then
		button.SetDurationText = function(btn, fs, options)
			if w.aurasSecret and not w.creationWindow then
				error("aura button access refused while auras are secret (SetDurationText)", 2)
			end
			assert(
				fs.kind == "FontString" and w:IsDescendant(fs, btn),
				"duration text must be a font string in the button"
			)
			assert(options.binding and options.binding.isBinding, "binding expected")
			assert(options.textFormatter and options.textFormatter.isFormatter, "formatter expected")
			local color = options.textColor
			assert(color and color.curve and color.curve.isColorCurve, "colour curve expected")
			assert(type(color.property) == "number", "property expected")
			btn.durationText =
				{ fs = fs, formatter = options.textFormatter, curve = color.curve, property = color.property }
			fs.secretText = true
			w:UpdateDurationText(btn)
		end
	end
	if initializeFrame then
		self.creationWindow = true
		local ok, err = pcall(initializeFrame, button)
		self.creationWindow = false
		if not ok then
			table.insert(self.errors, err)
		end
	end
	button.restricted = true
	return button
end

------------------------------------------------------------------------------
-- The world

local SPELLS = {
	[10060] = { "Power Infusion", 135939 },
	[1459] = { "Arcane Intellect", 135932 },
	[10157] = { "Arcane Intellect", 135932 },
	[23028] = { "Arcane Brilliance", 135869 },
	[1248808] = { "Revelation", 135913 },
	[1126] = { "Mark of the Wild", 136078 },
	[460939] = { "Might of Stormwind", 236351 },
	[22783] = { "Mage Armor", 135991 },
	[12051] = { "Evocation", 136075 },
	[1953] = { "Blink", 135736 },
	[10149] = { "Fireball", 135812 },
	[116] = { "Frostbolt", 135846 },
	[2136] = { "Fire Blast", 135807 },
	[75] = { "Auto Shot", 132369 },
	[2061] = { "Flash Heal", 135907 },
	[755] = { "Health Funnel", 136168 },
	[5143] = { "Arcane Missiles", 136096 },
	[1283391] = { "Campfire Nearby", 135805 },
	[1229739] = { "Welcoming Campfire", 135805 },
	[1289723] = { "Welcoming Campfire", 135805 },
	[1229741] = { "Camp Benefits", 7808144 },
	[1230587] = { "Boosted Mana Regeneration", 237551 },
	[1229513] = { "Boosted Intellect", 135740 },
	[1230124] = { "Boosted Stamina", 136077 },
	-- Class buffs (Buffs): a few ranks of each, with Forever's IDs.
	[1460] = { "Arcane Intellect", 135932 },
	[1243] = { "Power Word: Fortitude", 135987 },
	[10938] = { "Power Word: Fortitude", 135987 },
	[21562] = { "Prayer of Fortitude", 135941 },
	[21564] = { "Prayer of Fortitude", 135941 },
	[14752] = { "Divine Spirit", 135898 },
	[27841] = { "Divine Spirit", 135898 },
	[27681] = { "Prayer of Spirit", 135946 },
	[976] = { "Shadow Protection", 136121 },
	[27683] = { "Prayer of Shadow Protection", 135945 },
	[9885] = { "Mark of the Wild", 136078 },
	[21849] = { "Gift of the Wild", 136038 },
	[21850] = { "Gift of the Wild", 136038 },
	[467] = { "Thorns", 136104 },
	[20217] = { "Blessing of Kings", 135995 },
	[25898] = { "Greater Blessing of Kings", 135993 },
	[1213408] = { "Blessing of Kings", 135995 }, -- an NPC's copy, same name
	[19742] = { "Blessing of Wisdom", 135970 },
	[25290] = { "Blessing of Wisdom", 135970 },
	[25894] = { "Greater Blessing of Wisdom", 135912 },
	[19740] = { "Blessing of Might", 135906 },
	[25291] = { "Blessing of Might", 135906 },
	[25782] = { "Greater Blessing of Might", 135908 },
	[6673] = { "Battle Shout", 132333 },
	[25289] = { "Battle Shout", 132333 },
	[19506] = { "Trueshot Aura", 132329 },
	[6307] = { "Blood Pact", 136168 },
	[24907] = { "Moonkin Aura", 136036 },
	[24932] = { "Leader of the Pack", 136112 },
	[1008] = { "Amplify Magic", 135907 },
	[604] = { "Dampen Magic", 136006 },
	-- Consumables: the buffs and the items' own spells.
	[17539] = { "Greater Arcane Elixir", 134805 },
	[17628] = { "Supreme Power", 134821 },
	[1249513] = { "Nutritious Food", 133906 },
	[1249516] = { "Nutritious Food", 133906 },
	[1249906] = { "Nutritious Drink", 132794 },
	[1249520] = { "Well Fed", 136000 },
	[1248421] = { "Well Fed", 136000 },
	[25660] = { "Food", 133906 },
	[25661] = { "Increased Stamina", 136000 },
	[25804] = { "Rumsey Rum Black Label", 132791 },
	[25122] = { "Brilliant Wizard Oil", 134727 },
	[25123] = { "Brilliant Mana Oil", 134722 },
	[17543] = { "Fire Protection", 135806 },
	[1131] = { "Food", 133906 },
	[1225771] = { "Food", 133906 },
	[1225779] = { "Well Fed", 136000 },
	[11340] = { "Instant Poison VI", 132273 },
	[1237159] = { "Spellstone", 134131 },
	[1302310] = { "Imbue Precision", 134937 },
	[1302303] = { "Cat Familiar", 132599 },
	[12176] = { "Intellect", 135932 }, -- Scrolls of Intellect IV, Spirit IV, Protection IV
	[12177] = { "Spirit", 135898 },
	[12175] = { "Armor", 135987 },
	[8232] = { "Windfury Weapon", 136018 }, -- a shaman's weapon spells: imbues on the weapon
	[16362] = { "Windfury Weapon", 136018 },
	[16316] = { "Rockbiter Weapon", 136086 },
	[22888] = { "Rallying Cry of the Dragonslayer", 134153 },
	-- Trinkets' "Use:" spells
	[24658] = { "Unstable Power", 136006 },
	[25891] = { "Earthstrike", 136028 },
	[24427] = { "Diamond Flask", 134106 },
	[15646] = { "Burst of Knowledge", 135740 },
	[5579] = { "Insignia of the Alliance", 133452 },
	[23725] = { "Gift of Life", 135928 },
}
World.SPELLS = SPELLS
-- Spell ranges in yards (C_Spell.GetSpellInfo, IsSpellInRange): max, min, and whether a spell is
-- for enemies (harmful) or friends (helpful). Spells not listed have no range.
local SPELL_RANGES = {
	[116] = { max = 30, harmful = true }, -- Frostbolt
	[10149] = { max = 35, harmful = true }, -- Fireball
	[2136] = { max = 20, harmful = true }, -- Fire Blast
	[75] = { max = 35, min = 8, harmful = true }, -- Auto Shot: too close counts as out of range
	[1459] = { max = 30, helpful = true }, -- Arcane Intellect
	[2061] = { max = 40, helpful = true }, -- Flash Heal
	-- Spells that answer "in range" whatever the target's distance (`liar`): Health Funnel answers
	-- for the warlock's pet; Arcane Missiles stands in for any other odd one.
	[755] = { max = 20, harmful = true, liar = true },
	[5143] = { max = 25, harmful = true, liar = true },
}
World.SPELL_RANGES = SPELL_RANGES

-- Items the game knows: `category`: items sharing a cooldown (the potions); `gcd`: the item
-- reads as on the global cooldown while one runs (as some items do); `uncached`: its name
-- isn't in the item cache until asked for.
-- `spell`: the item's own spell (C_Item.GetItemSpell); `class`/`subclass`: its item class
-- (Consumable/Potion unless given: 2 is a weapon, 4 armour).
local ITEMS = {
	[13446] = { name = "Major Healing Potion", category = "potion" },
	[3928] = { name = "Superior Healing Potion", category = "potion" },
	[18820] = { name = "Talisman of Ephemeral Power", gcd = true },
	[20748] = { name = "Brilliant Mana Oil", uncached = true, spell = 25123 },
	-- Consumables (Buffs)
	[13454] = { name = "Greater Arcane Elixir", spell = 17539, subclass = 2 },
	[13512] = { name = "Flask of Supreme Power", spell = 17628, subclass = 3 },
	[13931] = { name = "Nightfin Soup", spell = 1249513, subclass = 5 },
	[13935] = { name = "Baked Salmon", spell = 1249516, subclass = 5 },
	[21023] = { name = "Dirge's Kickin' Chimaerok Chops", spell = 25660, subclass = 5 },
	[21151] = { name = "Rumsey Rum Black Label", spell = 25804, subclass = 5 },
	[20749] = { name = "Brilliant Wizard Oil", spell = 25122, subclass = 8 },
	[13457] = { name = "Greater Fire Protection Potion", uncached = true, spell = 17543, subclass = 1 },
	[238638] = { name = "Filet o' Flank", spell = 1225771, subclass = 5 },
	[8928] = { name = "Instant Poison VI", spell = 11340, subclass = 8 },
	[13603] = { name = "Major Spellstone", spell = 1237159, class = 4, subclass = 0 },
	[277502] = { name = "Scroll of Imbue Precision", spell = 1302310, subclass = 4 },
	[277493] = { name = "Scroll of Cat Familiar", spell = 1302303, subclass = 4 },
	[10308] = { name = "Scroll of Intellect IV", spell = 12176, subclass = 4 },
	[10306] = { name = "Scroll of Spirit IV", spell = 12177, subclass = 4 },
	[10305] = { name = "Scroll of Protection IV", spell = 12175, subclass = 4 },
	[12404] = { name = "Dense Sharpening Stone", subclass = 8 },
	[12643] = { name = "Dense Weightstone", subclass = 8 },
	-- Potions and runes (a buff list's potions)
	[250937] = { name = "Major Spellblasting Potion", subclass = 1 },
	[250936] = { name = "Superior Spellblasting Potion", subclass = 1 },
	[13444] = { name = "Major Mana Potion", subclass = 1 },
	[13443] = { name = "Superior Mana Potion", subclass = 1 },
	[20520] = { name = "Dark Rune", subclass = 8 },
	[12662] = { name = "Demonic Rune", subclass = 8 },
	-- Gear for the weapon slots
	[18842] = { name = "Staff of Dominance", class = 2, subclass = 10 },
	[18878] = { name = "Sorcerous Dagger", class = 2, subclass = 15 },
	[19309] = { name = "Tome of Shadow Force", class = 4, subclass = 0 },
	-- Trinkets (Trinkets/*.lua): `equip`, where it is worn; `spell`, its "Use:"; `bind`, 1 when
	-- picked up, 2 when equipped.
	[19950] = {
		name = "Zandalarian Hero Charm",
		equip = "INVTYPE_TRINKET",
		spell = 24658,
		bind = 1,
		class = 4,
		subclass = 0,
	},
	[21180] = { name = "Earthstrike", equip = "INVTYPE_TRINKET", spell = 25891, bind = 1, class = 4, subclass = 0 },
	[20130] = { name = "Diamond Flask", equip = "INVTYPE_TRINKET", spell = 24427, bind = 1, class = 4, subclass = 0 },
	[11832] = {
		name = "Burst of Knowledge",
		equip = "INVTYPE_TRINKET",
		spell = 15646,
		bind = 1,
		class = 4,
		subclass = 0,
	},
	[11815] = { name = "Hand of Justice", equip = "INVTYPE_TRINKET", bind = 1, class = 4, subclass = 0 },
	[19120] = { name = "Rune of the Guard Captain", equip = "INVTYPE_TRINKET", bind = 2, class = 4, subclass = 0 },
	[18854] = {
		name = "Insignia of the Alliance",
		equip = "INVTYPE_TRINKET",
		spell = 5579,
		bind = 1,
		class = 4,
		subclass = 0,
	},
	[19341] = {
		name = "Lifegiving Gem",
		equip = "INVTYPE_TRINKET",
		spell = 23725,
		bind = 1,
		class = 4,
		subclass = 0,
		uncached = true,
	},
	-- Raid drops and what raiders wear (the loot council): `quality` (3 unless given) and `level`
	-- (60 unless given), as GetItemInfo gives them.
	[16800] = { name = "Arcanist Boots", equip = "INVTYPE_FEET", quality = 4, level = 66, class = 4, subclass = 1 },
	[16802] = { name = "Arcanist Belt", equip = "INVTYPE_WAIST", quality = 4, level = 66, class = 4, subclass = 1 },
	[17109] = {
		name = "Choker of Enlightenment",
		equip = "INVTYPE_NECK",
		quality = 4,
		level = 65,
		class = 4,
		subclass = 0,
	},
	[19140] = { name = "Cauterizing Band", equip = "INVTYPE_FINGER", quality = 4, level = 71, class = 4, subclass = 0 },
	[18814] = {
		name = "Choker of the Fire Lord",
		equip = "INVTYPE_NECK",
		quality = 4,
		level = 78,
		class = 4,
		subclass = 0,
	},
	[16682] = { name = "Magister's Boots", equip = "INVTYPE_FEET", quality = 3, level = 59, class = 4, subclass = 1 },
	[12103] = { name = "Star of Mystaria", equip = "INVTYPE_NECK", quality = 3, level = 61, class = 4, subclass = 0 },
	[13001] = { name = "Maiden's Circle", equip = "INVTYPE_FINGER", quality = 3, level = 63, class = 4, subclass = 0 },
	[12545] = { name = "Eye of Orgrimmar", equip = "INVTYPE_FINGER", quality = 3, level = 61, class = 4, subclass = 0 },
	-- The BiS Tracker: a mage's lists, the token that buys a raid set's piece, and items of either side.
	[280455] = { name = "Manaflare Crown", equip = "INVTYPE_HEAD", quality = 4, level = 65, uncached = true },
	[279031] = { name = "Corrupted Helm of the Warden", quality = 4, level = 65 },
	[226935] = { name = "Sorcerer's Crown", equip = "INVTYPE_HEAD", quality = 4, level = 66 },
	[22267] = { name = "Spellweaver's Turban", equip = "INVTYPE_HEAD", quality = 3, level = 63 },
	[10250] = { name = "Master's Hat", equip = "INVTYPE_HEAD", quality = 2, level = 65 },
	[278270] = { name = "Decayer's Drape", equip = "INVTYPE_CLOAK", quality = 4, level = 65 },
	[278229] = { name = "Soulrip Staff", equip = "INVTYPE_2HWEAPON", quality = 4, level = 70, class = 2 },
	[17067] = { name = "Ancient Cornerstone Grimoire", equip = "INVTYPE_HOLDABLE", quality = 4, level = 69 },
	[272406] = { name = "Channeler's Ring", equip = "INVTYPE_FINGER", quality = 3, level = 65 },
	[278395] = { name = "Band of the Bound Wyrm", equip = "INVTYPE_FINGER", quality = 4, level = 68 },
	[12543] = { name = "Songstone of Ironforge", equip = "INVTYPE_FINGER", quality = 3, level = 63 },
	[13968] = { name = "Eye of the Beast", equip = "INVTYPE_TRINKET", quality = 3, level = 63 },
}

-- Quests' titles, which the game has once they are asked for.
local QUEST_TITLES = { [5102] = "General Drakkisath's Demise", [4974] = "For The Horde!" }
World.ITEMS = ITEMS

-- Item link colours by quality.
local QUALITY_HEX = { [0] = "9d9d9d", [1] = "ffffff", [2] = "1eff00", [3] = "0070dd", [4] = "a335ee", [5] = "ff8000" }
World.QUALITY_HEX = QUALITY_HEX

local KNOWN_EVENTS = {
	ADDON_LOADED = true,
	PLAYER_LOGIN = true,
	PLAYER_LOGOUT = true,
	UI_SCALE_CHANGED = true,
	DISPLAY_SIZE_CHANGED = true,
	PLAYER_ENTERING_WORLD = true,
	PLAYER_LEAVING_WORLD = true,
	PLAYER_REGEN_DISABLED = true,
	PLAYER_REGEN_ENABLED = true,
	UNIT_AURA = true,
	ADDON_RESTRICTION_STATE_CHANGED = true,
	PARTY_KILL = true,
	QUEST_DETAIL = true,
	QUEST_ACCEPTED = true,
	GOSSIP_SHOW = true,
	QUEST_GREETING = true,
	QUEST_PROGRESS = true,
	QUEST_COMPLETE = true,
	UNIT_SPELLCAST_SUCCEEDED = true,
	ADDON_ACTION_BLOCKED = true,
	ADDON_ACTION_FORBIDDEN = true,
	CHAT_MSG_SYSTEM = true,
	SPELL_UPDATE_COOLDOWN = true,
	BAG_UPDATE_COOLDOWN = true,
	ITEM_DATA_LOAD_RESULT = true,
	QUEST_DATA_LOAD_RESULT = true,
	LOOT_BIND_CONFIRM = true,
	LOOT_CLOSED = true,
	LOOT_OPENED = true,
	LOOT_READY = true,
	LOOT_SLOT_CLEARED = true,
	UNIT_LOOT = true,
	CHAT_MSG_LOOT = true,
	START_LOOT_ROLL = true,
	CHAT_MSG_ADDON = true,
	TRADE_SHOW = true,
	TRADE_CLOSED = true,
	PARTY_LOOT_METHOD_CHANGED = true,
	PARTY_LEADER_CHANGED = true,
	ENCOUNTER_END = true,
	CONFIRM_LOOT_ROLL = true,
	CANCEL_LOOT_ROLL = true,
	LOOT_HISTORY_UPDATE_DROP = true,
	LOOT_HISTORY_UPDATE_ENCOUNTER = true,
	LOOT_HISTORY_CLEAR_HISTORY = true,
	MODIFIER_STATE_CHANGED = true,
	GROUP_ROSTER_UPDATE = true,
	UNIT_CONNECTION = true,
	UNIT_LEVEL = true,
	BAG_UPDATE_DELAYED = true,
	UNIT_INVENTORY_CHANGED = true,
	PLAYER_EQUIPMENT_CHANGED = true,
	SPELLS_CHANGED = true,
	UI_ERROR_MESSAGE = true,
	UNIT_SPELLCAST_FAILED = true,
	UNIT_SPELLCAST_FAILED_QUIET = true,
	PLAYER_TARGET_CHANGED = true,
	PLAYER_STARTED_MOVING = true,
	PLAYER_STOPPED_MOVING = true,
	PLAYER_XP_UPDATE = true,
	PLAYER_LEVEL_UP = true,
	UPDATE_EXHAUSTION = true,
	PLAYER_UPDATE_RESTING = true,
	QUEST_LOG_UPDATE = true,
	TIME_PLAYED_MSG = true,
	ENABLE_XP_GAIN = true,
	DISABLE_XP_GAIN = true,
}

-- Class colours (RRGGBB) for the fake C_ClassColor.
local CLASS_HEX = {
	MAGE = "3fc7eb",
	WARRIOR = "c69b6d",
	PRIEST = "ffffff",
	ROGUE = "fff468",
	HUNTER = "aad372",
	PALADIN = "f48cba",
	DRUID = "ff7c0a",
	WARLOCK = "8788ee",
	SHAMAN = "0070dd",
}
World.CLASS_HEX = CLASS_HEX

-- Class names and IDs, as UnitClass gives them.
local CLASSES = {
	WARRIOR = { "Warrior", 1 },
	PALADIN = { "Paladin", 2 },
	HUNTER = { "Hunter", 3 },
	ROGUE = { "Rogue", 4 },
	PRIEST = { "Priest", 5 },
	SHAMAN = { "Shaman", 7 },
	MAGE = { "Mage", 8 },
	WARLOCK = { "Warlock", 9 },
	DRUID = { "Druid", 11 },
}

function World.new(options)
	local self = setmetatable({}, World)
	self.options = options or {}
	self.now = self.options.now or 1000 -- a /reload goes on with the clock (options.reload)
	self.timers = {}
	self.listeners = {}
	-- Frames get events in the order they first registered one (options.reverseEvents: the
	-- other way round, as the game promises no order).
	self.listenerOrder = {}
	self.frames = {}
	self.animationGroups = {}
	self.errors = {}
	self.printed = {}
	self.auras = {}
	self.aurasSecret = false
	self.combatLockdown = false
	self.neverSecret = self.options.neverSecret or {}
	self.knownEvents = copy(KNOWN_EVENTS)
	if self.options.unknownEvents then
		for _, e in ipairs(self.options.unknownEvents) do
			self.knownEvents[e] = nil
		end
	end
	self.callbacks = {}
	self.settings = { categories = {} }
	self.fonts = {}

	local env = setmetatable({}, { __index = _G })
	env._G = env -- the game's _G is its global table
	env.wipe = function(t)
		for k in pairs(t) do
			t[k] = nil
		end
		return t
	end
	self.env = env
	local w = self

	self.badFonts = {}
	local function NewFont(name)
		local font = { isFont = true, name = name }
		function font.SetFont(f, path, size, flags)
			assert(type(path) == "string" and type(size) == "number", "bad font")
			if w.badFonts[path] then
				return false -- the file didn't load; the font keeps what it had
			end
			f.path, f.size, f.flags = path, size, flags
			return true
		end
		function font.GetFont(f)
			return f.path, f.size, f.flags
		end
		function font.SetShadowColor() end
		function font.SetShadowOffset() end
		return font
	end
	for name, size in pairs({
		GameFontNormal = 12,
		GameFontNormalSmall = 10,
		GameFontNormalLarge = 16,
		GameFontHighlight = 12,
		GameFontHighlightSmall = 10,
		GameFontDisableSmall = 10,
	}) do
		self.fonts[name] = NewFont(name)
		self.fonts[name].path, self.fonts[name].size, self.fonts[name].flags = "Fonts\\FRIZQT__.TTF", size, ""
		env[name] = self.fonts[name]
	end

	env.print = function(...)
		local parts = {}
		for i = 1, select("#", ...) do
			parts[i] = tostring(select(i, ...))
		end
		table.insert(w.printed, table.concat(parts, " "))
	end
	env.securecallfunction = function(fn, ...)
		local ok, err = pcall(fn, ...)
		if not ok then
			table.insert(w.errors, err)
		end
	end
	local function DefaultHandler(err)
		table.insert(w.errors, err)
	end
	w.errorHandler = DefaultHandler
	w.DefaultErrorHandler = DefaultHandler
	env.geterrorhandler = function()
		return w.errorHandler
	end
	env.seterrorhandler = function(fn)
		assert(type(fn) == "function", "seterrorhandler needs a function")
		w.errorHandler = fn
	end
	-- Secret values: World.SECRET, and any value listed in w.secretValues (a secret string, as
	-- the game's are still strings).
	env.issecretvalue = function(v)
		return v == SECRET or (w.secretValues ~= nil and v ~= nil and w.secretValues[v] == true)
	end
	env.GetTime = function()
		return w.now
	end
	env.InCombatLockdown = function()
		return w.combatLockdown
	end
	env.IsPlayerMoving = function()
		return w.moving == true
	end
	env.IsShiftKeyDown = function()
		return w.shift == true
	end
	-- A click on an item with Shift held (w:Shift) links it in chat: w.linked.
	env.IsModifiedClick = function()
		return w.shift == true
	end
	env.HandleModifiedItemClick = function(link)
		assert(type(link) == "string", "an item link expected")
		if w.shift then
			w.linked = link
			return true
		end
		return false
	end
	env.STANDARD_TEXT_FONT = "Fonts\\FRIZQT__.TTF"
	-- The screen (options.screen, 3440x1440 unless given) and Blizzard's PixelUtil (PixelUtil.lua) on it.
	self.screen = self.options.screen or { 3440, 1440 }
	env.GetPhysicalScreenSize = function()
		return w.screen[1], w.screen[2]
	end
	env.Round = function(value)
		return math.floor(value + 0.5)
	end
	env.PixelUtil = {
		GetPixelToUIUnitFactor = function()
			return 768.0 / w.screen[2]
		end,
	}
	-- Atlases the game has (name -> width, height); options.noAtlases: none.
	self.atlases = self.options.noAtlases and {}
		or {
			["bag-main"] = { 48, 48 },
			["lootroll-icon-checkmark"] = { 15, 13 },
			["RedButton-Exit"] = { 24, 24 },
			["uitools-icon-close"] = { 16, 16 },
			["uitools-icon-refresh"] = { 20, 20 },
		}
	env.C_Texture = {
		GetAtlasInfo = function(name)
			local size = w.atlases[name]
			if size then
				return { width = size[1], height = size[2], file = 1 }
			end
			return nil
		end,
	}
	env.PixelUtil.GetNearestPixelSize = function(uiUnitSize, layoutScale, minPixels)
		if uiUnitSize == 0 and (not minPixels or minPixels == 0) then
			return 0
		end
		local factor = env.PixelUtil.GetPixelToUIUnitFactor()
		local pixels = env.Round((uiUnitSize * layoutScale) / factor)
		if minPixels and pixels < minPixels then
			pixels = minPixels
		end
		return pixels * factor / layoutScale
	end
	-- Secure state drivers: w.stateDrivers[frame][state] = condition.
	self.stateDrivers = {}
	env.RegisterStateDriver = function(frame, state, condition)
		w.stateDrivers[frame] = w.stateDrivers[frame] or {}
		w.stateDrivers[frame][state] = condition
		w:RunStateDrivers()
	end
	env.UnregisterStateDriver = function(frame, state)
		if w.combatLockdown then
			error("UnregisterStateDriver is protected in combat", 2)
		end
		if w.stateDrivers[frame] then
			w.stateDrivers[frame][state] = nil
		end
	end
	env.CreateFont = function(name)
		local font = NewFont(name)
		w.fonts[name] = font
		env[name] = font
		return font
	end
	env.CreateFrame = function(kind, name, parent, template)
		local frame = w:CreateFrame(kind, name, parent, template)
		frame.byAddon = true
		return frame
	end
	env.C_AddOns = {
		GetAddOnMetadata = function(name, field)
			assert(name == ADDON and field == "Version")
			return w.options.version or "0.1.0-test"
		end,
	}
	env.C_Timer = {
		After = function(sec, fn)
			w.timerCount = (w.timerCount or 0) + 1
			table.insert(w.timers, { at = w.now + sec, fn = fn, order = w.timerCount })
		end,
	}
	-- The daily reset: at w.resetAt on the world's clock and every 24 hours after; at the start
	-- options.resetIn seconds away (12 hours unless given, so other tests never meet it).
	-- w.resetAt = nil: the game doesn't say.
	self.resetAt = self.now + (self.options.resetIn or 12 * 3600)
	env.C_DateAndTime = {
		GetSecondsUntilDailyReset = function()
			return w.resetAt and math.floor((w.resetAt - w.now) % 86400 + 1e-6) or nil
		end,
	}
	-- Console variables: w.cvars[name] = true for those switched on (options.cvars at the start).
	self.cvars = copy(self.options.cvars or {})
	env.GetCVarBool = function(name)
		return w.cvars[name] == true
	end
	env.Enum = {
		AddOnRestrictionState = { Inactive = 0, Activating = 1, Active = 2 },
		AddOnRestrictionType = { Combat = 0, Encounter = 1, ChallengeMode = 2, PvPMatch = 3, Map = 4, Chat = 5 },
		UnitAuraSoundTrigger = { Added = 0, ApplicationsIncreased = 1, Removed = 2 },
	}
	env.AnchorUtil = {
		FlowLayoutAxis = { Horizontal = 0, Vertical = 1 },
		FlowDirection = { Left = -1, Right = 1, Up = 1, Down = -1 },
	}
	env.C_Secrets = {
		ShouldAurasBeSecret = function()
			return w.aurasSecret
		end,
		ShouldSpellAuraBeSecret = function(id)
			return w.aurasSecret and not w.neverSecret[id]
		end,
	}
	-- Cooldowns: w.cooldowns[id] = { start, duration } (a real cooldown) and w.gcd, the global
	-- cooldown every cast starts. As on the live client, isActive and isOnGCD are never secret,
	-- isOnGCD is only right inside SPELL_UPDATE_COOLDOWN (a global cooldown reads as a real one
	-- outside it), and the times are secret while cooldowns are restricted (in combat).
	self.cooldowns = {}
	for id, duration in pairs(self.options.cooldowns or {}) do
		self.cooldowns[id] = { start = self.now, duration = duration }
	end
	local function SpellCooldown(id)
		if not SPELLS[id] then
			return nil
		end
		local cd, gcd = w.cooldowns[id], w.gcd
		local cdLeft = cd and cd.start + cd.duration - w.now or 0
		local gcdLeft = gcd and gcd.start + gcd.duration - w.now or 0
		local info = { isEnabled = true, modRate = 1 }
		if cdLeft > 0 and cdLeft >= gcdLeft then
			info.isActive, info.isOnGCD, info.startTime, info.duration = true, false, cd.start, cd.duration
		elseif gcdLeft > 0 then
			info.isActive, info.isOnGCD, info.startTime, info.duration =
				true, w.inCooldownEvent == true, gcd.start, gcd.duration
		else
			info.isActive, info.startTime, info.duration = false, 0, 0
		end
		if w.aurasSecret then
			info.startTime, info.duration = SECRET, SECRET
		end
		return info
	end
	-- A spell as C_Spell.GetSpellInfo takes it: an ID, or a name.
	local function SpellID(spell)
		if type(spell) == "number" then
			return SPELLS[spell] and spell or nil
		end
		for id, info in pairs(SPELLS) do
			if info[1] == spell then
				return id
			end
		end
		return nil
	end
	env.C_Spell = {
		GetSpellCooldown = SpellCooldown,
		GetSpellName = function(id)
			return SPELLS[id] and SPELLS[id][1] or nil
		end,
		GetSpellTexture = function(id)
			return SPELLS[id] and SPELLS[id][2] or nil
		end,
		GetSpellInfo = function(spell)
			local id = SpellID(spell)
			if not id then
				return nil
			end
			local range = SPELL_RANGES[id] or {}
			return {
				name = SPELLS[id][1],
				spellID = id,
				iconID = SPELLS[id][2],
				maxRange = range.max or 0,
				minRange = range.min or 0,
			}
		end,
		-- Whether the target (w:Target) is in range of the spell; nil without a target, for a
		-- spell without a range or one that isn't for that kind of target.
		IsSpellInRange = function(spell, unit)
			local range = SPELL_RANGES[SpellID(spell) or 0]
			local target = (unit == nil or unit == "target") and w.target or nil
			if not (range and target) or (target.hostile and not range.harmful) then
				return nil
			elseif not target.hostile and not range.helpful then
				return nil
			elseif range.liar then
				return true
			end
			local distance = w:TargetRange()
			return distance <= range.max and distance >= (range.min or 0)
		end,
		IsSpellHarmful = function(spell)
			return (SPELL_RANGES[SpellID(spell) or 0] or {}).harmful == true
		end,
		IsSpellHelpful = function(spell)
			return (SPELL_RANGES[SpellID(spell) or 0] or {}).helpful == true
		end,
	}
	-- The game's out-of-range errors (UI_ERROR_MESSAGE).
	env.LE_GAME_ERR_OUT_OF_RANGE = 362
	env.LE_GAME_ERR_SPELL_OUT_OF_RANGE = 363
	env.ERR_OUT_OF_RANGE = "Out of range."
	env.SPELL_FAILED_OUT_OF_RANGE = "Out of range"
	-- Action buttons: w.actions[slot] = spell ID. Using one out of range of the target errors in the
	-- middle of the call, as the game does (UseAction, CastSpellByName).
	self.actions = {}
	local function TryCast(id)
		if id and env.C_Spell.IsSpellInRange(id, "target") == false then
			w:Fire("UI_ERROR_MESSAGE", env.LE_GAME_ERR_SPELL_OUT_OF_RANGE, env.SPELL_FAILED_OUT_OF_RANGE)
		end
	end
	env.GetActionInfo = function(slot)
		if w.actions[slot] then
			return "spell", w.actions[slot], "spell"
		end
		return nil
	end
	env.UseAction = function(slot)
		TryCast(w.actions[slot])
	end
	env.CastSpellByName = function(name)
		TryCast(SpellID(name))
	end
	-- Sounds the game plays for auras (AddAuraSound): w.auraSounds[id] = { trigger, info }. Like
	-- the client, it refuses registrations while auras are secret (combat); options.noAuraSounds:
	-- a client without them.
	self.auraSounds, self.nextAuraSound = {}, 0
	env.C_UnitAuras = {
		AddAuraSound = not self.options.noAuraSounds
				and function(trigger, info)
					assert(type(trigger) == "number" and type(info) == "table", "trigger and sound info expected")
					if w.aurasSecret or w.combatLockdown then
						error("AddAuraSound is restricted")
					end
					w.nextAuraSound = w.nextAuraSound + 1
					w.auraSounds[w.nextAuraSound] = { trigger = trigger, info = copy(info) }
					return w.nextAuraSound
				end
			or nil,
		RemoveAuraSound = not self.options.noAuraSounds and function(id)
			w.auraSounds[id] = nil
		end or nil,
		GetPlayerAuraBySpellID = function(id)
			if w.aurasSecret and not w.neverSecret[id] then
				return nil -- RequiresNonSecretAura: nothing, even when it is there
			end
			for _, aura in ipairs(w.auras) do
				if aura.spellId == id then
					local duration = aura.duration or 0
					return {
						spellId = aura.spellId,
						name = aura.name,
						icon = SPELLS[id] and SPELLS[id][2],
						auraInstanceID = aura.instance,
						duration = duration,
						expirationTime = duration > 0 and (aura.start or w.now) + duration or 0,
					}
				end
			end
			return nil
		end,
		GetAuraDataByIndex = function(unit, index, filter)
			assert(unit == "player" and filter == "HELPFUL")
			local aura = w.auras[index]
			if not aura then
				return nil
			end
			-- Some buffs the game always keeps from addons (w.alwaysSecret[spell ID]).
			if w.aurasSecret or (w.alwaysSecret and w.alwaysSecret[aura.spellId]) then
				return {
					spellId = SECRET,
					name = SECRET,
					icon = SECRET,
					duration = SECRET,
					expirationTime = SECRET,
				}
			end
			local duration = aura.duration or 0
			return {
				spellId = aura.spellId,
				name = aura.name,
				icon = SPELLS[aura.spellId] and SPELLS[aura.spellId][2],
				duration = duration,
				expirationTime = duration > 0 and (aura.start or w.now) + duration or 0,
				applications = 0,
				sourceUnit = aura.source,
				isHelpful = true,
			}
		end,
	}
	env.CreateColor = function(r, g, b, a)
		return {
			r = r,
			g = g,
			b = b,
			a = a or 1,
			GetRGBA = function(c)
				return c.r, c.g, c.b, c.a
			end,
		}
	end
	env.C_CurveUtil = {
		CreateColorCurve = function()
			local curve = { isColorCurve = true, points = {} }
			function curve.SetType(c, t)
				assert(t == 0 or t == 1, "curve type")
				c.type = t
			end
			function curve.AddPoint(c, x, color)
				assert(type(x) == "number" and type(color) == "table" and color.GetRGBA, "AddPoint(x, color)")
				for _, p in ipairs(c.points) do
					assert(p.x ~= x, "duplicate curve point")
				end
				table.insert(c.points, { x = x, color = color })
				table.sort(c.points, function(a, b)
					return a.x < b.x
				end)
			end
			function curve.Evaluate(c, x)
				local pts = c.points
				if x <= pts[1].x then
					return pts[1].color
				end
				for i = 2, #pts do
					local a, b = pts[i - 1], pts[i]
					if x <= b.x then
						local f = (x - a.x) / (b.x - a.x)
						local ar, ag, ab, aa = a.color:GetRGBA()
						local br, bg, bb, ba = b.color:GetRGBA()
						return env.CreateColor(
							ar + (br - ar) * f,
							ag + (bg - ag) * f,
							ab + (bb - ab) * f,
							aa + (ba - aa) * f
						)
					end
				end
				return pts[#pts].color
			end
			return curve
		end,
	}
	env.C_StringUtil = {
		CreateNumericRuleFormatter = function()
			local formatter = { isFormatter = true, rules = {} }
			function formatter.SetBreakpoints(f, rules)
				for _, rule in ipairs(rules) do
					assert(type(rule.threshold) == "number" and type(rule.format) == "string", "breakpoint")
					local _, specifiers = rule.format:gsub("%%%%", ""):gsub("%%", "")
					assert(specifiers <= 1, "at most one numeric format specifier")
				end
				f.rules = rules
			end
			function formatter.FormatNumber(f, v)
				local best
				for _, rule in ipairs(f.rules) do
					if v >= rule.threshold and (not best or rule.threshold > best.threshold) then
						best = rule
					end
				end
				return best and string.format(best.format, v) or ""
			end
			return formatter
		end,
	}
	env.C_DurationUtil = {
		CreateDuration = function()
			local d = { isDuration = true }
			function d.SetTimeFromStart(o, start, total, rate)
				assert(type(start) == "number" and type(total) == "number", "SetTimeFromStart")
				o.start, o.total, o.rate = start, total, rate
			end
			return d
		end,
		CreateDurationTextBinding = function()
			local binding = { isBinding = true }
			function binding.SetUpdateInterval(b, v)
				b.interval = v
			end
			function binding.SetFontString(b, fs)
				b.fs = fs
			end
			function binding.SetDuration(b, d)
				assert(d.isDuration, "duration object expected")
				b.duration = d
			end
			function binding.SetFormatter(b, f)
				b.formatter = f
			end
			function binding.SetTextColorCurve(b, curve, property)
				b.curve, b.property = curve, property
			end
			function binding.SetEnabled(b, v)
				b.enabled = v
			end
			function binding.UpdateFontString(b)
				local elapsed = w.now - b.duration.start
				local input = b.property == 2 and elapsed or (b.duration.total - elapsed)
				b.fs.text = b.formatter:FormatNumber(b.duration.total - elapsed)
				w:ApplyBindingColor(b.fs, b.curve:Evaluate(input))
			end
			return binding
		end,
	}
	env.Enum.LuaCurveType = { Linear = 0, Step = 1 }
	env.Enum.DurationTextBindingProperty = { RemainingDuration = 0, RemainingPercent = 1, ElapsedDuration = 2 }
	env.EventRegistry = {
		RegisterCallback = function(_, event, fn, owner)
			w.callbacks[event] = w.callbacks[event] or {}
			table.insert(w.callbacks[event], { fn = fn, owner = owner })
		end,
	}
	env.Settings = w:NewSettings()
	if self.options.brokenSettings then
		env.Settings.RegisterCanvasLayoutCategory = function()
			error("settings unavailable")
		end
	end
	-- The game's options window (Esc > Options), open while w.settingsPanelShown.
	env.SettingsPanel = {
		IsShown = function()
			return w.settingsPanelShown == true
		end,
	}
	env.HideUIPanel = function(frame)
		if frame == env.SettingsPanel then
			w.settingsPanelShown = false
		end
	end
	-- Reloading: only counted (addon code may do it inside a click).
	w.reloads = 0
	env.ReloadUI = function()
		w.reloads = w.reloads + 1
	end
	env.ColorPickerFrame = {
		SetupColorPickerAndShow = function(picker, info)
			picker.info = info
		end,
		GetColorRGB = function()
			return unpack(w.pickedColor or { 1, 1, 1 })
		end,
	}
	-- The tooltip records its calls (method name and arguments) in w.tooltip.
	self.tooltip = {}
	-- w.tooltipShown and w.tooltipOwner answer IsShown and GetOwner; its first line is
	-- GameTooltipTextLeft1 (w.tooltipTitle).
	env.GameTooltip = setmetatable({}, {
		__index = function(_, method)
			if method == "IsShown" then
				return function()
					return w.tooltipShown == true
				end
			elseif method == "GetOwner" then
				return function()
					return w.tooltipOwner
				end
			end
			return function(_, ...)
				table.insert(w.tooltip, { method, ... })
			end
		end,
	})
	env.GameTooltipTextLeft1 = {
		GetText = function()
			return w.tooltipTitle
		end,
	}
	env.GameTooltip_Hide = function()
		table.insert(w.tooltip, { "Hide" })
	end
	self.cursor = { 500, 400 }
	env.GetCursorPosition = function()
		return w.cursor[1], w.cursor[2]
	end
	env.SlashCmdList = {}

	-- Blizzard frames and state the features hook or read.
	self.internalEvents = { ADDON_ACTION_BLOCKED = true, ADDON_ACTION_FORBIDDEN = true }
	env.GameEvent = {
		UnregisterInternalEvent = function(event)
			w.internalEvents[event] = nil
		end,
	}
	self.knownEvents.LUA_WARNING = true
	self.ScriptErrorsFrame = self:CreateFrame("Frame", "ScriptErrorsFrame")
	self.ScriptErrorsFrame:RegisterEvent("LUA_WARNING")
	-- The general chat window: it prints /played's answer (w.chatPlayed: { total, level } each).
	self.chatPlayed = {}
	self.ChatFrame1 = self:CreateFrame("Frame", "ChatFrame1")
	self.ChatFrame1:RegisterEvent("TIME_PLAYED_MSG")
	self.ChatFrame1:SetScript("OnEvent", function(_, _, total, level)
		table.insert(self.chatPlayed, { total, level })
	end)
	env.ChatFrame1 = self.ChatFrame1
	env.NUM_CHAT_WINDOWS = 10
	self:BuildStatusBars()
	self:BuildQuestFrames()
	self:BuildTaxiFrame()
	self:BuildGroupContent()
	self:BuildItems()
	self:BuildAddons()
	self:BuildTooltips()
	self:BuildPopups()
	self:BuildMailbox()

	-- The player, their pet and the players they meet (by GUID). options.guid, options.name and
	-- options.realm make another character; options.guidLate: the game doesn't say the player's
	-- GUID until PLAYER_LOGIN (World:Load).
	self.playerGUID = self.options.guid or "Player-4372-00000001"
	self.playerName = self.options.name or "Tim"
	self.realm = self.options.realm or "Forever"
	env.GetRealmName = function()
		return w.realm
	end
	self.petGUID = nil
	-- The player's class and level (options.class, a class file name; MAGE unless given).
	self.class = self.options.class or "MAGE"
	self.level = self.options.level or 60
	-- Experience: w.xp of w.xpMax (the level's, Classic's numbers), w.rested (nil: none),
	-- w.xpDisabled; w:GainXP levels up as the game does. The level cap is 60.
	self.xp = self.options.xp or 0
	self.xpMax = self.options.xpMax or World.XP_TO_LEVEL[self.level] or 1000
	self.rested = self.options.rested
	env.UnitXP = function(unit)
		assert(unit == "player", "only the player")
		return w.xp
	end
	env.UnitXPMax = function(unit)
		assert(unit == "player", "only the player")
		return w.level >= 60 and 0 or w.xpMax
	end
	env.GetXPExhaustion = function()
		return w.rested
	end
	env.IsXPUserDisabled = function()
		return w.xpDisabled == true
	end
	env.GetMaxPlayerLevel = function()
		return 60
	end
	-- /played: the server answers TIME_PLAYED_MSG a moment later (never with
	-- options.noPlayedAnswer); this level started options.levelTime seconds ago (an hour unless
	-- given).
	self.playedRequests = 0
	self.levelStarted = self.now - (self.options.levelTime or 3600)
	env.RequestTimePlayed = function()
		w.playedRequests = w.playedRequests + 1
		if w.options.noPlayedAnswer then
			return
		end
		env.C_Timer.After(0.3, function()
			w:Fire("TIME_PLAYED_MSG", w.now - 1000 + 86400, w.now - w.levelStarted)
		end)
	end
	self.players = { [self.playerGUID] = { name = self.playerName, class = self.class } }
	-- The group (w:SetGroup): w.members = { { name, class, level, online, subgroup, guid } },
	-- the player's own subgroup in w.subgroup.
	self.members, self.subgroup = {}, 1
	env.UnitGUID = function(unit)
		if unit == "target" then
			return w.target and w.target.guid or nil
		elseif unit == "player" then
			if w.guidHidden then
				return nil
			end
			return w.playerGUID
		elseif unit == "pet" then
			return w.petGUID
		elseif unit == "questnpc" then
			return w.dialog and w.dialog.giver or "Creature-0-4372-0-1-1-0000000001"
		end
		local member = w:Member(unit)
		return member and member.guid or nil
	end
	env.UnitName = function(unit)
		if unit == "player" then
			return w.playerName, w.options.surname
		end
		local member = w:Member(unit)
		if not member then
			return nil
		end
		return member.name, member.surname
	end
	env.UnitClass = function(unit)
		local class = unit == "player" and w.class or (w:Member(unit) or {}).class
		if not class then
			return nil
		end
		return CLASSES[class][1], class, CLASSES[class][2]
	end
	env.UnitLevel = function(unit)
		if unit == "player" then
			return w.level
		end
		local member = w:Member(unit)
		return member and (member.level or 60) or 0
	end
	env.UnitExists = function(unit)
		if unit == "target" then
			return w.target ~= nil
		end
		return unit == "player" or w:Member(unit) ~= nil
	end
	-- The target (w:Target): an enemy unless `hostile` is false.
	env.UnitCanAttack = function(_, unit)
		return unit == "target" and w.target ~= nil and w.target.hostile == true
	end
	-- Measured only for a target in your group (`member`), as the game does.
	env.UnitDistanceSquared = function(unit)
		if unit == "target" and w.target and w.target.member then
			return (w:TargetRange() + World.REACH) ^ 2, true -- centre to centre
		end
		return 0, false
	end
	env.UnitIsConnected = function(unit)
		if unit == "player" then
			return true
		end
		local member = w:Member(unit)
		return member ~= nil and member.online ~= false
	end
	env.UnitIsUnit = function(a, b)
		local function Who(unit)
			local member = unit ~= "player" and w:Member(unit)
			if unit == "player" or (member and member.isPlayer) then
				return "player"
			end
			return member or nil
		end
		local x, y = Who(a), Who(b)
		return x ~= nil and x == y
	end
	env.GetNumGroupMembers = function()
		return w.group == "none" and 0 or #w.members + 1
	end
	env.GetNumSubgroupMembers = function()
		if w.group == "party" then
			return #w.members
		elseif w.group == "raid" then
			local n = 0
			for _, member in ipairs(w.members) do
				n = n + ((member.subgroup or 1) == w.subgroup and 1 or 0)
			end
			return n
		end
		return 0
	end
	-- name, rank, subgroup, level, class, fileName, zone, online, isDead, role, isML
	env.GetRaidRosterInfo = function(index)
		if w.group ~= "raid" then
			return nil
		end
		if index == 1 then
			return w.playerName, 0, w.subgroup, w.level, CLASSES[w.class][1], w.class, "", true, false, nil, false
		end
		local m = w.members[index - 1]
		if not m then
			return nil
		end
		local online = m.online ~= false
		return m.name, 0, m.subgroup or 1, m.level or 60, CLASSES[m.class][1], m.class, "", online, false, nil, false
	end
	self.faction = "Alliance"
	env.UnitFactionGroup = function(unit)
		assert(unit == "player", "only the player is modelled")
		return w.faction, w.faction
	end
	env.GetPlayerInfoByGUID = function(guid)
		local p = w.players[guid]
		if not p then
			return nil
		end
		return p.class:lower(), p.class, "Human", "Human", 2, p.name, p.realm or "", 60
	end
	env.C_PlayerInfo = {
		GUIDIsPlayer = function(guid)
			return guid:match("^Player%-") ~= nil
		end,
	}
	env.C_ClassColor = {
		GetClassColor = function(class)
			local hex = CLASS_HEX[class]
			if not hex then
				return nil
			end
			return {
				WrapTextInColorCode = function(_, text)
					return "|cff" .. hex .. text .. "|r"
				end,
			}
		end,
	}
	env.CreateAtlasMarkup = function(atlas, width, height, x, y)
		return ("|A:%s:%d:%d:%d:%d|a"):format(atlas, height or 0, width or 0, x or 0, y or 0)
	end

	-- EllesmereUI's public font functions, when the test installs it.
	if self.options.eui then
		self.euiFont = copy(self.options.eui)
		env.EllesmereUI = {
			GetFontPath = function(addonKey)
				assert(addonKey == nil, "main font only")
				return w.euiFont.path
			end,
			GetFontName = function()
				return w.euiFont.name
			end,
		}
	end
	-- EllesmereUI's alert sound catalogue: options.euiSounds = { { key, name, file }... }.
	if self.options.euiSounds then
		env.EllesmereUI = env.EllesmereUI or {}
		env.EllesmereUI.BuildAlertSoundTables = function()
			local paths, names, order = {}, { none = "None" }, { "none" }
			for _, sound in ipairs(w.options.euiSounds) do
				order[#order + 1] = sound[1]
				names[sound[1]] = sound[2]
				paths[sound[1]] = "Interface\\AddOns\\EllesmereUI\\media\\sounds\\" .. sound[3]
			end
			return paths, names, order
		end
	end
	-- LibSharedMedia-3.0 behind LibStub, when the test lists fonts (options.lsm) or sounds
	-- (options.lsmSounds) for it. Its sounds always include "None", as the library's do.
	if self.options.lsm or self.options.lsmSounds then
		self.lsmFonts = copy(self.options.lsm or {})
		self.lsmSounds = copy(self.options.lsmSounds or {})
		self.lsmSounds.None = 1
		local lib = {}
		local function Media(mediatype)
			assert(mediatype == "font" or mediatype == "sound", "fonts and sounds only")
			return mediatype == "font" and w.lsmFonts or w.lsmSounds
		end
		function lib.List(_, mediatype)
			local names = {}
			for name in pairs(Media(mediatype)) do
				names[#names + 1] = name
			end
			table.sort(names)
			return names
		end
		function lib.Fetch(_, mediatype, key, noDefault)
			assert(noDefault == true)
			return Media(mediatype)[key]
		end
		env.LibStub = setmetatable({}, {
			__call = function(_, name, silent)
				if name == "LibSharedMedia-3.0" then
					return lib
				end
				assert(silent, "library not found: " .. tostring(name))
			end,
		})
	end

	self.UIParent = self:CreateFrame("Frame", "UIParent")
	self.UIParent:SetSize(1920, 1080)
	env.UIParent = self.UIParent
	-- DungeonJournal loads before TimmyUI (OptionalDeps).
	if self.options.dungeonJournal then
		self:InstallDungeonJournal()
	end
	self:BuildMaps()
	if not self.options.worldMapLater then
		self:BuildWorldMap()
	end
	self:BuildTrinkets()
	self:BuildMinimap()
	self:BuildLoot()
	self:BuildLootCouncil()
	if self.options.guild then
		self:BuildGuild()
	end
	return self
end

-- Loads Blizzard_WorldMap now (with options.worldMapLater).
function World:LoadWorldMap()
	self:BuildWorldMap()
	self:Fire("ADDON_LOADED", "Blizzard_WorldMap")
end

-- The game's options (Esc > Options): TimmyUI registers one canvas page there, with a button that
-- opens its own window. w.settings.categories lists the registered pages.
function World:NewSettings()
	local w = self
	local S = {}
	function S.RegisterCanvasLayoutCategory(frame, name)
		local cat = { name = name, frame = frame, id = #w.settings.categories + 1 }
		function cat.GetID(c)
			return c.id
		end
		table.insert(w.settings.categories, cat)
		return cat
	end
	function S.RegisterAddOnCategory(cat)
		cat.registered = true
	end
	function S.OpenToCategory(id)
		w.openedCategory = id
	end
	return S
end

function World:IsDescendant(obj, ancestor)
	local r = obj
	while r do
		if r == ancestor then
			return true
		end
		r = r.parent
	end
	return false
end

function World:EffectiveAlpha(obj)
	local a, r = 1, obj
	while r do
		a = a * (r.alpha or 1)
		r = r.parent
	end
	return a
end

function World:CreateFrame(kind, name, parent, template)
	local class = Frame
	if kind == "AuraContainer" then
		if self.options.noContainer or template ~= "CustomAuraContainerTemplate" then
			error("unknown frame type or template", 2)
		end
		class = Container
	end
	local f = New(self, class, kind, parent or self.UIParent)
	if name == "UIParent" then
		f.parent = nil
	end
	f.isFrame = true
	f.name = name
	f.template = template
	if kind == "AuraContainer" then
		f.groups, f.groupsByKey = {}, {}
	end
	if template == "InputBoxInstructionsTemplate" then
		f.Instructions = f:CreateFontString(nil, "ARTWORK", "GameFontDisableSmall")
	end
	-- InputScrollFrameTemplate (InputBoxTemplates.xml): a scroll frame around a multi-line edit
	-- box, with a character count.
	if template == "InputScrollFrameTemplate" then
		f.EditBox = self:CreateFrame("EditBox", nil, f)
		f.EditBox:SetMultiLine(true)
		f.EditBox.Instructions = f.EditBox:CreateFontString(nil, "ARTWORK", "GameFontDisableSmall")
		f.CharCount = f:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
		f:SetScrollChild(f.EditBox)
	end
	-- Secure templates make protected frames; Blizzard's button template has a text.
	if type(template) == "string" and template:find("Secure") then
		f.protected = true
	end
	-- SecureHandlerBaseTemplate: a snippet run as the game's own code, out of combat only
	-- (w.snippets counts them).
	if template == "SecureHandlerBaseTemplate" then
		local refs = {}
		function f.GetFrameRef(_, label)
			return refs[label]
		end
		function f.SetFrameRef(_, label, frame)
			assert(not self.combatLockdown, "Cannot use SecureHandlers API during combat")
			refs[label] = frame
		end
		function f.Execute(_, body)
			assert(not self.combatLockdown, "Cannot use SecureHandlers API during combat")
			local chunk = assert(loadstring(body))
			setfenv(chunk, { self = f })
			self.snippets = (self.snippets or 0) + 1
			self.secureExecution = true
			local ok, err = pcall(chunk)
			self.secureExecution = false
			if not ok then
				table.insert(self.errors, err)
			end
		end
	end
	if type(template) == "string" and template:find("UIPanelButtonTemplate") then
		f.Text = f:CreateFontString(nil, "OVERLAY", "GameFontNormal")
	end
	-- A tab on a window's right side: its art, then the icon on it.
	if template == "RightSideTabTemplate" then
		f:SetSize(32, 32)
		f:CreateTexture(nil, "BORDER"):SetTexture("Interface\\SpellBook\\SpellBook-SkillLineTab")
		f.Icon = f:CreateTexture(nil, "ARTWORK")
		f.Icon:SetSize(30, 30)
		f.Icon:SetPoint("CENTER")
		f.IconOverlay = f:CreateTexture(nil, "ARTWORK")
		f.IconOverlay:Hide()
		f:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
	end
	if type(template) == "string" and template:find("BackdropTemplate") then
		for method, fn in pairs(Backdrop) do
			f[method] = fn
		end
	end
	-- A tooltip of an addon's own: its lines in f.lines, the first as <name>TextLeft1.
	if template == "GameTooltipTemplate" then
		f.lines = {}
		function f.SetOwner(tip, owner, anchor)
			tip.owner, tip.anchor, tip.lines = owner, anchor, {}
		end
		function f.GetOwner(tip)
			return tip.owner
		end
		if name then
			self.env[name .. "TextLeft1"] = {
				GetText = function()
					return f.lines[1]
				end,
			}
		end
		function f.SetText(tip, text)
			tip.lines = { text }
		end
		function f.AddLine(tip, text)
			table.insert(tip.lines, text)
		end
		f:Hide()
	end
	-- UIPanelCloseButton (SharedUIPanelTemplates.xml): 24x24, the red X atlases.
	if template == "UIPanelCloseButton" then
		f:SetSize(24, 24)
		f:SetDisabledAtlas("RedButton-Exit-Disabled")
		f:SetNormalAtlas("RedButton-Exit")
		f:SetPushedAtlas("RedButton-exit-pressed")
		f:SetHighlightAtlas("RedButton-Highlight")
	end
	if name and name ~= "UIParent" then
		self.env[name] = f
	end
	table.insert(self.frames, f)
	f.wasVisible = Region.IsVisible(f)
	return f
end

-- Runs OnShow/OnHide for frames whose visibility changed; containers that became
-- visible refresh fully (as the real one does in OnShow).
function World:VisibilityChanged()
	-- The game's own bookkeeping: not subject to the aura-button rule.
	for _, f in ipairs(self.frames) do
		local visible = Region.IsVisible(f)
		if visible ~= f.wasVisible then
			f.wasVisible = visible
			local name = visible and "OnShow" or "OnHide"
			-- An addon's frame, even when the game's own code shows or hides what it is on.
			local secure = self.secureExecution
			self.secureExecution = secure and not f.byAddon
			if f.scripts[name] then
				f.scripts[name](f)
			end
			for _, hook in ipairs(f.hooks[name] or {}) do
				hook(f)
			end
			self.secureExecution = secure
			if visible and f.kind == "AuraContainer" then
				f:FullRefresh()
			end
		end
	end
end

function World:Fire(event, ...)
	-- Snapshot first: a handler may create frames and register events while this runs (adding
	-- keys to a table during pairs() is undefined in Lua, and skipped other frames at random).
	local frames = {}
	for _, frame in ipairs(self.listenerOrder) do
		frames[#frames + 1] = frame
	end
	if self.options.reverseEvents then
		for i = 1, math.floor(#frames / 2) do
			frames[i], frames[#frames + 1 - i] = frames[#frames + 1 - i], frames[i]
		end
	end
	for _, frame in ipairs(frames) do
		if frame.events and frame.events[event] then
			local unit = frame.unitEvents and frame.unitEvents[event]
			if not unit or unit == ... then
				local handler = frame.scripts.OnEvent
				if handler then
					local ok, err = pcall(handler, frame, event, ...)
					if not ok then
						table.insert(self.errors, err)
					end
				end
			end
		end
	end
end

function World:Trigger(callbackEvent, ...)
	for _, cb in ipairs(self.callbacks[callbackEvent] or {}) do
		local ok, err = pcall(cb.fn, cb.owner, ...)
		if not ok then
			table.insert(self.errors, err)
		end
	end
end

-- Moves the clock on, running timers and animations in small steps.
function World:Advance(seconds, step)
	step = step or 0.05
	local target = self.now + seconds
	while self.now < target - 1e-9 do
		local dt = math.min(step, target - self.now)
		self.now = self.now + dt
		self:StepAnimations(dt)
		self:StepDurationTexts()
		local due = {}
		for i = #self.timers, 1, -1 do
			if self.timers[i].at <= self.now + 1e-9 then
				table.insert(due, 1, table.remove(self.timers, i))
			end
		end
		-- Timers due together run in the order they were set, as in the game.
		table.sort(due, function(a, b)
			if a.at ~= b.at then
				return a.at < b.at
			end
			return (a.order or 0) < (b.order or 0)
		end)
		for _, t in ipairs(due) do
			local ok, err = pcall(t.fn)
			if not ok then
				table.insert(self.errors, err)
			end
		end
	end
end

-- The features that start off on a new install (Core.lua's defaults) and the two combat messages:
-- a test world's player has them on, as an install from before they went off does, unless
-- options.fresh (a new install, with the setup wizard).
local FEATURES = {
	"flightLabels",
	"announceFlights",
	"sitButton",
	"dailyReset",
	"tipIDs",
	"announceReset",
	"djTracker",
	"lootRolls",
	"lootPrice",
	"rememberBinds",
	"waypoints",
	"mailSkipPlayers",
	"buffs",
	"xpBar",
	"lootCouncilRun",
}
World.FEATURES = FEATURES

local function ExistingInstall(sv)
	sv = sv or {}
	if sv.schema == nil then
		sv.schema = 1
	end
	for _, key in ipairs(FEATURES) do
		if sv[key] == nil then
			sv[key] = true
		end
	end
	if sv.rules == nil then
		sv.rules = {
			{ event = "combatStart", text = "+Combat", enabled = true },
			{ event = "combatEnd", text = "-Combat", enabled = true },
		}
	end
	return sv
end

function World:Load(root, sv)
	if not self.options.fresh then
		sv = ExistingInstall(sv)
	end
	self.env.TimmyUIDB = sv
	self.guidHidden = self.options.guidLate == true
	self.ns = {}
	local toc = io.open(root .. "/" .. ADDON .. "/" .. ADDON .. ".toc")
	assert(toc, "TOC not found")
	-- options.missingFiles = { [TOC line] = true }: files the game doesn't load (added by an update installed
	-- while the game ran: it sees new files only after a restart).
	local missingFiles = self.options.missingFiles or {}
	for line in toc:lines() do
		line = line:gsub("\r", "")
		if line ~= "" and not line:match("^#") and not missingFiles[line] then
			local path = root .. "/" .. ADDON .. "/" .. line:gsub("\\", "/")
			local chunk = assert(loadfile(path))
			setfenv(chunk, self.env)
			chunk(ADDON, self.ns)
		end
	end
	toc:close()
	self:Fire("ADDON_LOADED", ADDON)
	self.guidHidden = false
	self:Fire("PLAYER_LOGIN")
	if self.options.reload then
		self:Fire("PLAYER_ENTERING_WORLD", false, true)
	else
		self:EnterWorld(true)
	end
	return self.ns
end

-- The game's status bars (Blizzard_StatusTrackingBar): two holders, each showing one bar
-- (shownBarIndex): the main one the XP bar, the second the reputation bar. Each holder has its
-- frame art, divider ticks (a pool: UpdateDividers makes them again, at full alpha) and a bar of
-- each kind (the XP bar with its rested tick), hidden but the one it shows; its methods do what
-- the game's do to them.
function World:BuildStatusBars()
	local env = self.env
	local bars = { None = 0, Reputation = 1, Honor = 2, Artifact = 3, Experience = 4, Azerite = 5, HouseFavor = 6 }
	env.StatusTrackingBarInfo = { BarsEnum = bars }
	local manager = self:CreateFrame("Frame", "StatusTrackingBarManager")
	manager.barContainers = {}
	for index, name in ipairs({ "MainStatusTrackingBarContainer", "SecondaryStatusTrackingBarContainer" }) do
		local holder = self:CreateFrame("Frame", name, manager)
		holder.BarFrameTexture = holder:CreateTexture(nil, "OVERLAY")
		holder.bars = {}
		for _, kind in ipairs({ bars.Reputation, bars.Experience }) do
			local bar = self:CreateFrame("Frame", nil, holder)
			bar:EnableMouse(true)
			if kind == bars.Experience then
				bar.ExhaustionTick = self:CreateFrame("Button", nil, bar)
				bar.ExhaustionTick:EnableMouse(true)
			end
			bar:Hide()
			holder.bars[kind] = bar
		end
		local dividers = {}
		holder.HorizontalDividersPool = {
			EnumerateActive = function()
				return pairs(dividers)
			end,
		}
		function holder.UpdateDividers(container, segments)
			for divider in pairs(dividers) do
				divider:Hide()
			end
			dividers = {}
			for _ = 1, segments - 1 do
				dividers[self:CreateFrame("Frame", nil, container)] = true
			end
		end
		-- As the game: the old bar hides and the new one shows before shownBarIndex says so.
		function holder.ApplyPendingBarToShow(container)
			if not container.pendingBarToShowIndex then
				return
			end
			local old = container.bars[container.shownBarIndex]
			if old then
				old:Hide()
			end
			local new = container.bars[container.pendingBarToShowIndex]
			if new then
				new:Show()
			end
			container.shownBarIndex = container.pendingBarToShowIndex
			container.pendingBarToShowIndex = nil
		end
		function holder.UpdateShownState(container)
			container:SetShown(container.shownBarIndex ~= bars.None or container.isInEditMode == true)
		end
		holder:UpdateDividers(20)
		holder.shownBarIndex = index == 1 and bars.Experience or bars.Reputation
		holder.bars[holder.shownBarIndex]:Show()
		manager.barContainers[index] = holder
	end
	env.StatusTrackingBarManager = manager
	env.MainStatusTrackingBarContainer = manager.barContainers[1]
	env.SecondaryStatusTrackingBarContainer = manager.barContainers[2]
end

-- XP the level takes, by level (Classic's).
World.XP_TO_LEVEL = { [18] = 19400, [19] = 21300, [20] = 23200, [21] = 25200 }

--- Gains `amount` XP as the game does: past the level's end it levels up, firing PLAYER_LEVEL_UP
--- while UnitLevel still says the old level (with the new level's XP), then PLAYER_XP_UPDATE.
function World:GainXP(amount)
	local xp = self.xp + amount
	while xp >= self.xpMax do
		xp = xp - self.xpMax
		local level = self.level + 1
		self.xp, self.xpMax = xp, World.XP_TO_LEVEL[level] or self.xpMax
		self.levelStarted = self.now
		self:Fire("PLAYER_LEVEL_UP", level)
		self.level = level
	end
	self.xp = xp
	self:Fire("PLAYER_XP_UPDATE", "player")
end

-- The quest log's last line: a quest's or a heading's.
local function LastLogIndex(w)
	local last = 0
	for _, quest in pairs(w.questLog) do
		last = math.max(last, quest.index or 0)
	end
	for index in pairs(w.questHeaders) do
		last = math.max(last, index)
	end
	return last
end

--- A quest in the log worth `xp`, done (`complete`) or not, under the last heading added.
function World:AddQuest(id, xp, complete)
	self.questLog[id] = { index = LastLogIndex(self) + 1, xp = xp, complete = complete == true }
	self:Fire("QUEST_LOG_UPDATE")
end

--- A heading in the quest log (a zone), over the quests added after it; `collapsed`: folded in the
--- quest log. As on WoW Forever, C_QuestLog still lists a collapsed heading's quests (its map's
--- quest log hides them itself).
function World:AddQuestHeader(title, collapsed)
	self.questHeaders[LastLogIndex(self) + 1] = { title = title, collapsed = collapsed == true }
	self:Fire("QUEST_LOG_UPDATE")
end

function World:CompleteQuest(id)
	self.questLog[id].complete = true
	self:Fire("QUEST_LOG_UPDATE")
end

--- Hands quest `id` in: it leaves the log (the rest close up) and its XP comes.
function World:TurnInQuest(id)
	local quest = self.questLog[id]
	self.questLog[id] = nil
	for _, other in pairs(self.questLog) do
		if other.index > quest.index then
			other.index = other.index - 1
		end
	end
	local headers = {}
	for index, header in pairs(self.questHeaders) do
		headers[index > quest.index and index - 1 or index] = header
	end
	self.questHeaders = headers
	self:GainXP(quest.xp)
	self:Fire("QUEST_LOG_UPDATE")
end

--- You type /played.
function World:TypePlayed()
	self.env.RequestTimePlayed()
end

function World:EnterWorld(initial)
	self:Fire("PLAYER_ENTERING_WORLD", initial == true, false)
end

function World:LoadingScreen()
	self:Fire("PLAYER_LEAVING_WORLD")
	self:EnterWorld(false)
end

local nextInstance = 100

local function AurasChanged(self)
	for _, f in ipairs(self.frames) do
		if f.kind == "AuraContainer" then
			f:Refresh(false)
		end
	end
	self:Fire("UNIT_AURA", "player", { isFullUpdate = false })
end

-- Puts aura `id` on the player (duration in seconds, default 15; 0 = no duration), cast by
-- unit `source` (optional). Gaining one you have refreshes it: its duration starts again.
function World:GainAura(id, duration, source)
	for _, aura in ipairs(self.auras) do
		if aura.spellId == id then
			aura.start = self.now
			AurasChanged(self)
			return
		end
	end
	nextInstance = nextInstance + 1
	table.insert(self.auras, {
		spellId = id,
		name = SPELLS[id] and SPELLS[id][1] or "?",
		instance = nextInstance,
		helpful = true,
		start = self.now,
		duration = duration or 15,
		source = source,
	})
	AurasChanged(self)
end

-- The container rebuilds every row on UNIT_FLAGS / UNIT_FACTION for the player (combat
-- state, stuns, PvP flag), as the real one does when spell-ID filters are in use.
function World:UnitFlags()
	for _, f in ipairs(self.frames) do
		if f.kind == "AuraContainer" then
			f:FullRefresh()
		end
	end
end

function World:LoseAura(id)
	for i, aura in ipairs(self.auras) do
		if aura.spellId == id then
			table.remove(self.auras, i)
			AurasChanged(self)
			return
		end
	end
end

-- You start or stop moving (walking, running, swimming, falling), as the game announces it.
function World:StartMoving()
	self.moving = true
	self:Fire("PLAYER_STARTED_MOVING")
end

function World:StopMoving()
	self.moving = false
	self:Fire("PLAYER_STOPPED_MOVING")
end

-- Combat as the game sequences it: the restriction is announced while aura data is still
-- readable, then auras turn secret; at the end the restriction lifts before it is announced.
function World:EnterCombat()
	self:Fire("ADDON_RESTRICTION_STATE_CHANGED", 0, 1)
	self.aurasSecret = true
	self:Fire("PLAYER_REGEN_DISABLED")
	self.combatLockdown = true
	self:RunStateDrivers()
	self:UnitFlags() -- the in-combat unit flag
end

function World:LeaveCombat()
	self.combatLockdown = false
	self:RunStateDrivers()
	self:Fire("PLAYER_REGEN_ENABLED")
	self.aurasSecret = false
	self:Fire("ADDON_RESTRICTION_STATE_CHANGED", 0, 0)
	self:UnitFlags()
end

-- Secure state drivers. "visibility" with "[combat] hide; show": the game shows or hides the
-- frame itself, also in combat. Any other state with "[combat] A; B": the frame's
-- "state-<name>" attribute becomes A or B, and its "_onstate-<name>" snippet (of a
-- SecureHandlerStateTemplate) runs as secure code, with `self` and `newstate`.
function World:RunStateDrivers()
	for frame, drivers in pairs(self.stateDrivers) do
		for state, condition in pairs(drivers) do
			if state == "visibility" then
				local shown
				if condition:find("^%[combat%] hide; show$") then
					shown = not self.combatLockdown
				else
					assert(condition:find("^%[combat%] show; hide$"), "unsupported visibility rule " .. condition)
					shown = self.combatLockdown
				end
				if frame.shown ~= shown then
					frame.shown = shown and true or false
					self:VisibilityChanged()
				end
			else
				local inCombat, outOfCombat = condition:match("^%[combat%]%s*([^;]*);%s*(.-)%s*$")
				assert(inCombat, "unsupported state driver condition " .. condition)
				local value = self.combatLockdown and inCombat or outOfCombat
				frame.attributes = frame.attributes or {}
				if frame.attributes["state-" .. state] ~= value then
					frame.attributes["state-" .. state] = value
					local snippet = frame.attributes["_onstate-" .. state]
					if snippet then
						local chunk = assert(loadstring(snippet))
						setfenv(chunk, { self = frame, newstate = value, stateid = state })
						self.secureExecution = true
						local ok, err = pcall(chunk)
						self.secureExecution = false
						if not ok then
							table.insert(self.errors, err)
						end
					end
				end
			end
		end
	end
end

-- Casts spell `id`: the global cooldown starts, and the spell's own cooldown of `cooldown`
-- seconds if it has one; SPELL_UPDATE_COOLDOWN fires then and as the global cooldown ends.
function World:Cast(id, cooldown)
	self.gcd = { start = self.now, duration = 1.5 }
	if cooldown then
		self.cooldowns[id] = { start = self.now, duration = cooldown }
	end
	self:CooldownEvent(id)
	self.env.C_Timer.After(1.5, function()
		self:CooldownEvent()
	end)
end

function World:CooldownEvent(id)
	self.inCooldownEvent = true
	self:Fire("SPELL_UPDATE_COOLDOWN", id)
	self.inCooldownEvent = false
end

-- A killing blow: PARTY_KILL from `attacker` (a GUID; the player's by default) on `victim`.
function World:Kill(victim, attacker)
	self:Fire("PARTY_KILL", attacker or self.playerGUID, victim)
end

-- Meets another player: returns their GUID.
function World:NewPlayer(name, class, realm)
	nextInstance = nextInstance + 1
	local guid = ("Player-4372-%08d"):format(nextInstance)
	self.players[guid] = { name = name, class = class, realm = realm }
	return guid
end

------------------------------------------------------------------------------
-- The group, the spellbook, bags, gear and weapon enchants (Buffs)

-- The group member behind `unit` ("party1".."party4", "raid1".."raid40"; in a raid, raid1 is
-- the player, as w:Me()), or nil.
function World:Member(unit)
	if type(unit) ~= "string" then
		return nil
	end
	local party = tonumber(unit:match("^party(%d+)$"))
	if party then
		return self.group == "party" and self.members[party] or nil
	end
	local raid = tonumber(unit:match("^raid(%d+)$"))
	if raid and self.group == "raid" then
		if raid == 1 then
			return self:Me()
		end
		return self.members[raid - 1]
	end
	return nil
end

-- The player as a raid member.
function World:Me()
	self.me = self.me or {}
	self.me.name, self.me.class, self.me.level = self.playerName, self.class, self.level
	self.me.guid, self.me.surname = self.playerGUID, self.options.surname
	self.me.subgroup, self.me.online, self.me.isPlayer = self.subgroup, true, true
	return self.me
end

-- The player joins a group: `kind` "party" or "raid" ("none" leaves it); `members` = { { name,
-- class, level (60), online (true), subgroup (1) } } besides the player, who is in `subgroup`.
function World:SetGroup(kind, members, subgroup)
	self.group = kind or "none"
	self.members = {}
	for _, m in ipairs(members or {}) do
		local member = copy(m)
		member.guid = member.guid or self:NewPlayer(member.name, member.class)
		self.members[#self.members + 1] = member
	end
	self.subgroup = subgroup or 1
	self:Fire("GROUP_ROSTER_UPDATE")
end

local function MemberUnit(self, name)
	for i, member in ipairs(self.members) do
		if member.name == name then
			return member, (self.group == "raid" and "raid" .. (i + 1) or "party" .. i)
		end
	end
	error("no group member " .. tostring(name))
end

function World:SetOnline(name, online)
	local member, unit = MemberUnit(self, name)
	member.online = online
	self:Fire("UNIT_CONNECTION", unit, online)
end

function World:SetMemberLevel(name, level)
	local member, unit = MemberUnit(self, name)
	member.level = level
	self:Fire("UNIT_LEVEL", unit)
end

-- The player learns spell `id`.
function World:Learn(id)
	self.knownSpells[id] = true
	self:Fire("SPELLS_CHANGED")
end

-- Targets a unit `distance` yards away: an enemy unless `hostile` is false; `member`: in your
-- group (the game measures the distance). nil clears the target.
function World:Target(info)
	if info then
		info = copy(info)
		info.guid = info.guid or "Creature-0-4372-0-1-" .. (info.npc or 1) .. "-0000000001"
		if info.hostile == nil then
			info.hostile = true
		end
	end
	self.target = info
	self:Fire("PLAYER_TARGET_CHANGED")
end

function World:MoveTarget(distance)
	self.target.distance = distance
end

-- The game's range answers flip this far past a range: a unit's size (measured on Forever).
World.REACH = 2.25

-- How far the target is as ranges count it (to its edge): from positions (w:StandAt and the
-- target's x, y, centre to centre less REACH), else its `distance`.
function World:TargetRange()
	local target, at = self.target, self.standAt
	if target.x and at then
		local dx, dy = target.x - at.x, target.y - at.y
		return math.sqrt(dx * dx + dy * dy) - World.REACH
	end
	return target.distance
end

-- Stands you at (x, y) yards in the world (UnitPosition), nil to clear it.
function World:StandAt(x, y)
	self.standAt = x and { x = x, y = y } or nil
end

-- A cast of `spell` the game turned down for being out of range: UNIT_SPELLCAST_FAILED and the
-- error, the error first when `errorFirst`.
function World:CastOutOfRange(spell, errorFirst)
	local function Error()
		self:Fire("UI_ERROR_MESSAGE", self.env.LE_GAME_ERR_SPELL_OUT_OF_RANGE, self.env.SPELL_FAILED_OUT_OF_RANGE)
	end
	if errorFirst then
		Error()
	end
	self:Fire("UNIT_SPELLCAST_FAILED", "player", "Cast-3-4372-0-1-" .. spell .. "-0000000001", spell)
	if not errorFirst then
		Error()
	end
end

-- The bags now hold `count` of item `id`.
function World:SetBags(id, count)
	self.bags[id] = count
	self:Fire("BAG_UPDATE_DELAYED")
end

-- Puts item `id` in inventory slot `slot` (16 main hand, 17 off hand; nil empties it).
function World:Equip(slot, id)
	self.equipped[slot] = id
	self:Fire("PLAYER_EQUIPMENT_CHANGED", slot, id ~= nil)
end

-- An enchant on weapon slot `slot` ("main" or "off") for `seconds` (nil removes it), of enchant
-- `id`, of `kind` (Enum.ItemEnchantType: 2 an oil or stone unless given, 3 an imbue beside it).
function World:WeaponEnchant(slot, seconds, id, kind)
	local index = slot == "off" and 1 or 0
	kind = kind or 2
	self.weaponEnchants[index] = self.weaponEnchants[index] or {}
	self.weaponEnchants[index][kind] = seconds and { ends = self.now + seconds, id = id } or nil
	self:Fire("UNIT_INVENTORY_CHANGED", "player")
end

-- An edit box's text changed: its OnTextChanged script, then its hooks.
function World:TextChanged(box, userInput)
	if box.scripts.OnTextChanged then
		box.scripts.OnTextChanged(box, userInput)
	end
	for _, hook in ipairs(box.hooks.OnTextChanged or {}) do
		hook(box, userInput)
	end
end

-- The player types (or pastes) `text` into edit box `box`.
function World:Type(box, text)
	box.text = text
	self:TextChanged(box, true)
end

-- The export stand-in's layers: a Lua literal for CBOR, "Z" for compression, hex for base64.
function World.Serialize(value)
	local kind = type(value)
	if kind == "string" then
		return string.format("%q", value)
	elseif kind == "number" or kind == "boolean" then
		return tostring(value)
	elseif kind == "table" then
		local keys = {}
		for key in pairs(value) do
			keys[#keys + 1] = key
		end
		table.sort(keys, function(a, b)
			if type(a) ~= type(b) then
				return type(a) < type(b)
			end
			return a < b
		end)
		local parts = {}
		for _, key in ipairs(keys) do
			parts[#parts + 1] = "[" .. World.Serialize(key) .. "]=" .. World.Serialize(value[key])
		end
		return "{" .. table.concat(parts, ",") .. "}"
	end
	error("can't serialize a " .. kind)
end

function World.Deserialize(text)
	local chunk = type(text) == "string" and loadstring("return " .. text)
	if not chunk then
		error("not CBOR")
	end
	setfenv(chunk, {})
	return chunk()
end

function World.Hex(text)
	return (text:gsub(".", function(c)
		return string.format("%02x", c:byte())
	end))
end

function World.Unhex(text)
	if type(text) ~= "string" or #text % 2 == 1 or text:find("[^%x]") then
		return nil
	end
	return (text:gsub("%x%x", function(pair)
		return string.char(tonumber(pair, 16))
	end))
end

-- An export string carrying `value`, as Buffs writes them.
function World.ShareString(value)
	return "!TUIB1!" .. World.Hex("Z" .. World.Serialize(value))
end

------------------------------------------------------------------------------
-- Quests: NPC dialogs and the party

function World:BuildQuestFrames()
	local env, w = self.env, self
	self.calls = {}
	local function Record(name)
		return function(...)
			table.insert(w.calls, { name, ... })
			if w.onCall then
				w.onCall(name, ...)
			end
		end
	end
	for _, name in ipairs({
		"GossipFrame",
		"QuestFrameDetailPanel",
		"QuestFrameProgressPanel",
		"QuestFrameRewardPanel",
		"QuestFrameGreetingPanel",
	}) do
		local f = self:CreateFrame("Frame", name)
		f:Hide()
	end
	for _, name in ipairs({
		"AcceptQuest",
		"CompleteQuest",
		"GetQuestReward",
		"SelectActiveQuest",
		"SelectAvailableQuest",
		"QuestLogPushQuest",
	}) do
		env[name] = Record(name)
	end
	self.dialog = {}
	local d = self.dialog
	env.IsQuestCompletable = function()
		return d.completable == true
	end
	env.GetNumQuestChoices = function()
		return d.choices or 0
	end
	env.GetQuestMoneyToGet = function()
		return d.money or 0
	end
	env.GetQuestID = function()
		return d.questID or 0
	end
	env.GetNumActiveQuests = function()
		return #(d.active or {})
	end
	env.GetActiveTitle = function(i)
		local q = d.active[i]
		return q.title or "Quest", q.isComplete
	end
	env.GetActiveQuestID = function(i)
		return d.active[i].questID
	end
	env.GetNumAvailableQuests = function()
		return #(d.available or {})
	end
	env.GetAvailableQuestInfo = function(i)
		return false, 0, false, false, d.available[i].questID
	end
	env.C_GossipInfo = {
		GetActiveQuests = function()
			return d.active or {}
		end,
		GetAvailableQuests = function()
			return d.available or {}
		end,
		SelectActiveQuest = Record("C_GossipInfo.SelectActiveQuest"),
		SelectAvailableQuest = Record("C_GossipInfo.SelectAvailableQuest"),
	}
	self.questLog = {} -- quest ID -> { index, pushable, xp (its reward), complete }
	self.questHeaders = {} -- log index -> a heading: { title (a zone), collapsed }
	env.GetQuestLogRewardXP = function(id)
		local quest = w.questLog[id]
		return quest and quest.xp or 0
	end
	env.C_QuestLog = {
		GetNumQuestLogEntries = function()
			local count, quests = 0, 0
			for _, quest in pairs(w.questLog) do
				count = math.max(count, quest.index or 0)
				quests = quests + 1
			end
			for index in pairs(w.questHeaders) do
				count = math.max(count, index)
			end
			return count, quests
		end,
		GetInfo = function(index)
			local header = w.questHeaders[index]
			if header then
				return {
					title = header.title,
					questID = 0,
					isHeader = true,
					isCollapsed = header.collapsed,
					isHidden = false,
				}
			end
			for id, quest in pairs(w.questLog) do
				if quest.index == index then
					return { questID = id, title = "Quest " .. id, isHeader = false, isHidden = false }
				end
			end
			return nil
		end,
		IsComplete = function(id)
			return w.questLog[id] ~= nil and w.questLog[id].complete == true
		end,
		GetLogIndexForQuestID = function(id)
			return w.questLog[id] and w.questLog[id].index or nil
		end,
		IsPushableQuest = function(id)
			return w.questLog[id] ~= nil and w.questLog[id].pushable ~= false
		end,
		SetSelectedQuest = Record("C_QuestLog.SetSelectedQuest"),
		-- A quest's title comes from the "server" a moment after it is asked for.
		GetTitleForQuestID = function(id)
			return w.questTitles[id]
		end,
		RequestLoadQuestByID = function(id)
			w.questRequests[#w.questRequests + 1] = id
			env.C_Timer.After(0.3, function()
				w.questTitles[id] = QUEST_TITLES[id]
				w:Fire("QUEST_DATA_LOAD_RESULT", id, QUEST_TITLES[id] ~= nil)
			end)
		end,
	}
	self.questTitles, self.questRequests = {}, {}
	self.group = "none" -- "none", "party" or "raid"
	env.IsInGroup = function()
		return w.group ~= "none"
	end
	env.IsInRaid = function()
		return w.group == "raid"
	end
end

-- Opens an NPC dialog: `kind` is the event (GOSSIP_SHOW, QUEST_DETAIL, ...); `options` set
-- what the dialog shows (active/available quest lists, choices, money, completable, questID,
-- giver = a GUID for UnitGUID("questnpc")).
function World:Dialog(kind, options)
	for k in pairs(self.dialog) do
		self.dialog[k] = nil
	end
	for k, v in pairs(options or {}) do
		self.dialog[k] = v
	end
	local panels = {
		GOSSIP_SHOW = "GossipFrame",
		QUEST_GREETING = "QuestFrameGreetingPanel",
		QUEST_DETAIL = "QuestFrameDetailPanel",
		QUEST_PROGRESS = "QuestFrameProgressPanel",
		QUEST_COMPLETE = "QuestFrameRewardPanel",
	}
	for event, name in pairs(panels) do
		self.env[name]:SetShown(event == kind)
	end
	self:Fire(kind)
end

function World:CloseDialogs()
	for _, name in ipairs({
		"GossipFrame",
		"QuestFrameDetailPanel",
		"QuestFrameProgressPanel",
		"QuestFrameRewardPanel",
		"QuestFrameGreetingPanel",
	}) do
		self.env[name]:Hide()
	end
end

-- Names of the dialog functions called so far.
function World:CallNames()
	local out = {}
	for i, call in ipairs(self.calls) do
		out[i] = call[1]
			.. "("
			.. table.concat(
				(function()
					local args = {}
					for j = 2, #call do
						args[#args + 1] = tostring(call[j])
					end
					return args
				end)(),
				","
			)
			.. ")"
	end
	return out
end

------------------------------------------------------------------------------
-- Group content: instance resets, party chat, loot rolls

-- The game's text for reset messages (GlobalStrings, build 71037).
local RESET_STRINGS = {
	INSTANCE_RESET_SUCCESS = "%s has been reset.",
	INSTANCE_RESET_FAILED = "Cannot reset %s.  There are players still inside the instance.",
	INSTANCE_RESET_FAILED_OFFLINE = "Cannot reset %s.  There are players offline in your party.",
	INSTANCE_RESET_FAILED_ZONING = "Cannot reset %s.  There are players in your party attempting to zone into an instance.",
}

local ROLL_STATE = { NeedMainSpec = 0, NeedOffSpec = 1, Transmog = 2, Greed = 3, NoRoll = 4, Pass = 5 }
World.ROLL_STATE = ROLL_STATE

function World:BuildGroupContent()
	local env, w = self.env, self
	for key, text in pairs(RESET_STRINGS) do
		env[key] = text
	end
	-- hooksecurefunc([table,] name, fn): fn runs after the original with the same arguments, as addon
	-- code whatever called the original.
	env.hooksecurefunc = function(a, b, c)
		local t, name, fn = env, a, b
		if type(a) == "table" then
			t, name, fn = a, b, c
		end
		local original = t[name]
		assert(type(original) == "function", "hooksecurefunc(): " .. tostring(name) .. " is not a function")
		t[name] = function(...)
			local results = { original(...) }
			local secure = w.secureExecution
			w.secureExecution = false
			fn(...)
			w.secureExecution = secure
			return unpack(results)
		end
	end
	self.resets = 0
	env.ResetInstances = function()
		w.resets = w.resets + 1
	end
	-- Group chat: what was sent, unless the game refuses (chatRestricted: dropped quietly). An addon error: in a
	-- chat lockdown (w.chatLockdown), over 255 letters, or where you can't say it (a raid warning without being
	-- the raid's leader or an assistant).
	self.sent = {}
	env.C_ChatInfo = {
		SendChatMessage = function(message, chatType)
			assert(type(message) == "string" and message ~= "", "message expected")
			assert(type(chatType) == "string", "chat type expected")
			if w.chatRestricted then
				return
			end
			local raid = chatType == "RAID" or chatType == "RAID_WARNING"
			local officer = env.UnitIsGroupLeader("player") or env.UnitIsGroupAssistant("player")
			if w.chatLockdown or #message > 255 then
				table.insert(w.errors, "SendChatMessage refused: " .. message)
			elseif (raid and w.group ~= "raid") or (chatType == "RAID_WARNING" and not officer) then
				table.insert(w.errors, "can't say in " .. chatType .. ": " .. message)
			else
				table.insert(w.sent, chatType .. ": " .. message)
			end
		end,
		InChatMessagingLockdown = function()
			return w.chatLockdown == true
		end,
	}
	-- A boss fight (w.encounter).
	env.IsEncounterInProgress = function()
		return w.encounter == true
	end
	-- Loot history: drops by "encounterID:lootListKey"; the encounters they came from, in the
	-- order they began (w.encounterNames[encounterID] names one).
	self.drops = {}
	self.encounters = {}
	self.encounterNames = {}
	env.Enum.EncounterLootDropRollState = copy(ROLL_STATE)
	env.UISpecialFrames = {}
	-- Instances: w.instance = { name, type, map } while in one (World:Zone).
	env.IsInInstance = function()
		if w.instance then
			return true, w.instance.type
		end
		return false, "none"
	end
	env.GetInstanceInfo = function()
		local i = w.instance
		if i then
			return i.name, i.type, 1, "Normal", 5, 0, false, i.map
		end
		return "Eastern Kingdoms", "none", 0, "", 0, 0, false, 0
	end
	-- Context menus (MenuUtil): the last one opened, as w.menu = { owner, buttons = { { text,
	-- callback } }, radios = { { text, isSelected, setSelected, value } }, checkboxes = { { text,
	-- isSelected, setSelected, data } }, titles, dividers (a count), items = every entry in order as
	-- { kind, text }, scrollExtent }.
	-- A button's own entries make it a submenu (button.buttons, .radios, ...).
	local function MenuLevel(level)
		level.buttons, level.radios, level.titles, level.dividers, level.items = {}, {}, {}, 0, {}
		level.checkboxes = {}
		function level.CreateButton(_, text, callback)
			local button = MenuLevel({ text = text, callback = callback, enabled = true })
			function button.SetEnabled(b, enabled)
				b.enabled = enabled
			end
			function button.SetTooltip(b, fn)
				b.tooltip = fn
			end
			level.buttons[#level.buttons + 1] = button
			level.items[#level.items + 1] = { kind = "button", text = text }
			return button
		end
		function level.CreateRadio(_, text, isSelected, setSelected, value)
			local radio = { text = text, isSelected = isSelected, setSelected = setSelected, value = value }
			level.radios[#level.radios + 1] = radio
			level.items[#level.items + 1] = { kind = "radio", text = text }
			return radio
		end
		function level.CreateTitle(_, text)
			level.titles[#level.titles + 1] = text
			level.items[#level.items + 1] = { kind = "title", text = text }
		end
		function level.CreateCheckbox(_, text, isSelected, setSelected, data)
			local box = { text = text, isSelected = isSelected, setSelected = setSelected, data = data }
			level.checkboxes[#level.checkboxes + 1] = box
			level.items[#level.items + 1] = { kind = "checkbox", text = text }
			return box
		end
		function level.SetScrollMode(_, extent)
			level.scrollExtent = extent
		end
		function level.CreateDivider()
			level.dividers = level.dividers + 1
			level.items[#level.items + 1] = { kind = "divider" }
		end
		return level
	end
	env.MenuUtil = {
		CreateContextMenu = function(owner, generator)
			local menu = MenuLevel({ owner = owner })
			generator(owner, menu)
			w.menu = menu
		end,
	}
	env.C_LootHistory = {
		GetSortedInfoForDrop = function(encounterID, lootListKey)
			assert(type(encounterID) == "number" and type(lootListKey) == "number", "numbers expected")
			return copy(w.drops[encounterID .. ":" .. lootListKey])
		end,
		GetAllEncounterInfos = function()
			return copy(w.encounters)
		end,
		GetSortedDropsForEncounter = function(encounterID)
			assert(type(encounterID) == "number", "number expected")
			local out = {}
			for key, drop in pairs(w.drops) do
				if tonumber(key:match("^(%d+):")) == encounterID then
					out[#out + 1] = copy(drop)
				end
			end
			table.sort(out, function(a, b)
				return a.lootListKey < b.lootListKey
			end)
			return out
		end,
	}
	env.C_Item = {
		GetItemIconByID = function(item)
			local id = type(item) == "number" and item or tonumber(tostring(item):match("item:(%d+)"))
			return id and 100000 + id or nil
		end,
		-- Items in w.itemInfo[id] ({ sell, bind }) are in the item cache; the rest aren't.
		GetItemInfo = function(item)
			local id = type(item) == "number" and item or tonumber(tostring(item):match("item:(%d+)"))
			local info = id and w.itemInfo[id]
			if not info or (ITEMS[id] and not w.itemCache[id]) then
				return nil -- not in the item cache (yet)
			end
			return "Item " .. id, nil, 2, 20, 1, "", "", 1, "", 100000 + id, info.sell, 4, 0, info.bind or 2
		end,
	}
	self.itemInfo = {}
end

-- Item cooldowns and names. w.itemCooldowns[category or ID] = { start, duration, hold } (hold:
-- the cooldown waits, as one that starts only once something ends; w:ReleaseItem starts it).
-- Never secret, as on the live client, unless w.itemCooldownsSecret.
function World:BuildItems()
	local env, w = self.env, self
	self.itemCooldowns = {}
	for id, duration in pairs(self.options.itemCooldowns or {}) do
		self.itemCooldowns[ITEMS[id].category or id] = { start = self.now, duration = duration }
	end
	self.itemCache, self.itemRequests = {}, {}
	for id, item in pairs(ITEMS) do
		self.itemCache[id] = not item.uncached or nil
	end
	local function Cooldown(id)
		local item = ITEMS[id]
		if not item then
			return -- no such item
		end
		local cd, gcd = w.itemCooldowns[item.category or id], w.gcd
		if cd and cd.hold then
			return w.now, cd.duration, 0
		elseif cd and cd.start + cd.duration > w.now then
			return cd.start, cd.duration, 1
		elseif item.gcd and gcd and gcd.start + gcd.duration > w.now then
			return gcd.start, gcd.duration, 1
		end
		return 0, 0, 1
	end
	env.C_Container = {
		GetItemCooldown = function(id)
			assert(type(id) == "number", "item ID expected")
			local start, duration, enable = Cooldown(id)
			if start and w.itemCooldownsSecret then
				return SECRET, SECRET, SECRET
			end
			return start, duration, enable
		end,
	}
	env.C_Item.GetItemNameByID = function(id)
		assert(type(id) == "number", "item ID expected")
		return ITEMS[id] and w.itemCache[id] and ITEMS[id].name or nil
	end
	env.C_Item.GetItemQualityByID = function(id)
		assert(type(id) == "number", "item ID expected")
		return ITEMS[id] and w.itemCache[id] and (ITEMS[id].quality or 3) or nil
	end
	env.C_Item.IsItemDataCachedByID = function(id)
		return not (ITEMS[id] and not w.itemCache[id])
	end
	env.C_Item.GetItemInfoInstant = function(id)
		assert(type(id) == "number", "item ID expected")
		local item = ITEMS[id]
		if item then
			return id, "Consumable", "Potion", item.equip or "", 100000 + id, item.class or 0, item.subclass or 1
		end
	end
	-- The item's own spell: its name and ID, once the item is in the cache.
	env.C_Item.GetItemSpell = function(item)
		local id = type(item) == "number" and item or tonumber(tostring(item):match("item:(%d+)"))
		local info = id and ITEMS[id]
		if not (info and info.spell and w.itemCache[id]) then
			return nil
		end
		return SPELLS[info.spell] and SPELLS[info.spell][1], info.spell
	end
	-- Bags: w.bags[itemID] = how many (options.bags; w:SetBags changes them); w.bank and
	-- w.accountBank (the Warbank) the same (options.bank, options.accountBank).
	self.bags = copy(self.options.bags or {})
	self.bank = copy(self.options.bank or {})
	self.accountBank = copy(self.options.accountBank or {})
	env.C_Item.GetItemCount = function(item, bank, _, _, accountBank)
		local id = type(item) == "number" and item or tonumber(tostring(item):match("item:(%d+)"))
		if not id then
			return 0
		end
		return (w.bags[id] or 0) + (bank and w.bank[id] or 0) + (accountBank and w.accountBank[id] or 0)
	end
	-- Gear: w.equipped[inventory slot] = item ID (options.equipped; w:Equip changes it).
	self.equipped = copy(self.options.equipped or {})
	env.GetInventoryItemID = function(unit, slot)
		assert(unit == "player", "only the player's gear is modelled")
		return w.equipped[slot]
	end
	-- Weapon enchants: w.weaponEnchants[Enum.WeaponSlot][kind] = { ends, id } (kind 2: an oil or
	-- stone, 3: an imbue beside it), set with w:WeaponEnchant. options.noWeaponEnchants: a client
	-- without the API.
	self.weaponEnchants = {}
	env.Enum.WeaponSlot = { MainHand = 0, OffHand = 1, Ranged = 2 }
	env.Enum.ItemEnchantType = { None = 0, Permanent = 1, Temporary = 2, Imbue = 3 }
	if not self.options.noWeaponEnchants then
		env.C_Item.GetWeaponEnchantInfo = function(slot)
			assert(type(slot) == "number", "a weapon slot expected")
			local out = {}
			for _, kind in ipairs({ 2, 3 }) do
				local enchant = (w.weaponEnchants[slot] or {})[kind]
				if enchant and enchant.ends > w.now then
					out[#out + 1] = {
						hasEnchant = true,
						enchantType = kind,
						timeLeft = math.floor((enchant.ends - w.now) * 1000),
						charges = 0,
						enchantID = enchant.id or 0,
						enchantIconID = 0,
					}
				end
			end
			return out
		end
	end
	-- The spellbook: w.knownSpells[id] = true (options.knownSpells: a list; w:Learn adds one).
	self.knownSpells = {}
	for _, id in ipairs(self.options.knownSpells or {}) do
		self.knownSpells[id] = true
	end
	-- The spellbook in one skill line, its spells by ID.
	local function Book()
		local ids = {}
		for id in pairs(w.knownSpells) do
			ids[#ids + 1] = id
		end
		table.sort(ids)
		return ids
	end
	env.C_SpellBook = {
		IsSpellKnown = function(id)
			return w.knownSpells[id] == true
		end,
		GetNumSpellBookSkillLines = function()
			return 1
		end,
		GetSpellBookSkillLineInfo = function(line)
			return line == 1 and { name = "General", itemIndexOffset = 0, numSpellBookItems = #Book() } or nil
		end,
		GetSpellBookItemInfo = function(index, bank)
			assert(bank == 0, "the player's spellbook")
			local id = Book()[index]
			return id and { spellID = id, itemType = 1, isPassive = false } or nil
		end,
	}
	env.Enum.SpellBookSpellBank = { Player = 0, Pet = 1 }
	env.Enum.SpellBookItemType = { None = 0, Spell = 1, FutureSpell = 2, PetAction = 3, Flyout = 4 }
	-- Export strings (C_EncodingUtil): a deterministic stand-in that round-trips, decodes
	-- nothing from text it didn't make and errors on data it can't read, as the game's does.
	-- options.noEncoding: a client without it.
	if not self.options.noEncoding then
		env.Enum.CompressionMethod = { Deflate = 0, Zlib = 1, Gzip = 2 }
		env.C_EncodingUtil = {
			SerializeCBOR = function(value)
				return World.Serialize(value)
			end,
			DeserializeCBOR = function(text)
				return World.Deserialize(text)
			end,
			CompressString = function(text, method)
				assert(method == nil or method == 0, "Deflate expected")
				return "Z" .. text
			end,
			DecompressString = function(text, method)
				assert(method == nil or method == 0, "Deflate expected")
				if type(text) ~= "string" or text:sub(1, 1) ~= "Z" then
					return nil
				end
				return text:sub(2)
			end,
			EncodeBase64 = function(text)
				return World.Hex(text)
			end,
			DecodeBase64 = function(text)
				return World.Unhex(text)
			end,
		}
	end
	-- Items with a fixed range (Range alerts): whether the target is within it, by its range in
	-- ns.RangeItems. On a friend in combat the game protects the call: blocked (w.blocked), no
	-- answer. A corpse answers "out" to every item (corpse = true), or "in" to the 5 and 10 yard
	-- ones and "out" to the rest (corpse = "near"); w.itemsSilent: no item answers.
	self.blocked = {}
	local itemRanges
	env.C_Item.IsItemInRange = function(item, unit)
		local target = unit == "target" and w.target or nil
		if not target then
			return nil
		end
		if not target.hostile and w.combatLockdown then
			table.insert(w.blocked, "IsItemInRange")
			return nil
		end
		if not itemRanges then
			itemRanges = {}
			for _, kind in pairs(w.ns.RangeItems or {}) do
				for range, items in pairs(kind) do
					for _, id in ipairs(items) do
						itemRanges[id] = range
					end
				end
			end
		end
		local range = itemRanges[item]
		if not range or w.itemsSilent then
			return nil
		elseif target.corpse == "near" then
			return range <= 10
		elseif target.corpse then
			return false
		end
		return w:TargetRange() <= range
	end
	-- The duel (3) and follow (4) distances: they flip at fixed centre distances. Protected on
	-- friends in combat, like items.
	env.CheckInteractDistance = function(unit, index)
		local target = unit == "target" and w.target or nil
		if not target then
			return false
		end
		if not target.hostile and w.combatLockdown then
			table.insert(w.blocked, "CheckInteractDistance")
			return nil
		end
		local edge = ({ [3] = 9.85, [4] = 29.9 })[index]
		return edge ~= nil and w:TargetRange() + World.REACH <= edge
	end
	-- The name arrives from the "server" a moment later.
	env.C_Item.RequestLoadItemDataByID = function(id)
		assert(type(id) == "number", "item ID expected")
		table.insert(w.itemRequests, id)
		env.C_Timer.After(0.3, function()
			if ITEMS[id] then
				w.itemCache[id] = true
			end
			w:Fire("ITEM_DATA_LOAD_RESULT", id, ITEMS[id] ~= nil)
		end)
	end
end

-- Installed addons: w.addons = list of { name, title, notes, loaded, reason, kb } (default:
-- TimmyUI alone). GetAddOnMemoryUsage reports what the last UpdateAddOnMemoryUsage counted
-- (w.memoryScans: how many counts), as the game does; addons that aren't loaded use none.
function World:BuildAddons()
	local env, w = self.env, self
	self.addons = self.options.addons or { { name = ADDON, title = ADDON, loaded = true, kb = 1500 } }
	self.memoryScans = 0
	local counted = {}
	local function Find(addon)
		if type(addon) == "number" then
			return w.addons[addon]
		end
		for _, a in ipairs(w.addons) do
			if a.name == addon then
				return a
			end
		end
	end
	env.C_AddOns.GetNumAddOns = function()
		return #w.addons
	end
	env.C_AddOns.GetAddOnInfo = function(addon)
		local a = assert(Find(addon), "no such addon")
		return a.name, a.title or a.name, a.notes or "", a.reason == nil, a.reason, "INSECURE"
	end
	env.C_AddOns.IsAddOnLoaded = function(addon)
		local a = Find(addon)
		local loaded = a ~= nil and a.loaded == true
		return loaded, loaded
	end
	env.UpdateAddOnMemoryUsage = function()
		w.memoryScans = w.memoryScans + 1
		for _, a in ipairs(w.addons) do
			counted[a.name] = a.loaded and a.kb or 0
		end
	end
	env.GetAddOnMemoryUsage = function(addon)
		local a = assert(Find(addon), "no such addon")
		return counted[a.name] or 0
	end
	-- The game's words for why an addon isn't loaded (GetAddOnInfo's reason).
	env.ADDON_DISABLED = "Disabled"
	env.ADDON_DEMAND_LOADED = "Only loadable on demand"
	env.ADDON_INTERFACE_VERSION = "Out of date"
end

-- Tooltips built from data (TooltipDataProcessor): addons' post-calls by tooltip data type, run
-- by w:TooltipData. A creature's ID comes from its GUID ("Creature-0-server-0-zone-ID-spawn");
-- the game refuses a secret GUID from addon code.
local TOOLTIP_TYPES = {
	"Item",
	"Spell",
	"Unit",
	"Corpse",
	"Object",
	"Currency",
	"BattlePet",
	"UnitAura",
	"AzeriteEssence",
	"CompanionPet",
	"Mount",
	"PetAction",
	"Achievement",
	"EnhancedConduit",
	"EquipmentSet",
	"InstanceLock",
	"PvPBrawl",
	"RecipeRankInfo",
	"Totem",
	"Toy",
	"CorruptionCleanser",
	"MinimapMouseover",
	"Flyout",
	"Quest",
	"QuestPartyProgress",
	"Macro",
	"Debug",
	"Outfit",
}

function World:BuildTooltips()
	local env, w = self.env, self
	env.Enum.TooltipDataType = {}
	for i, name in ipairs(TOOLTIP_TYPES) do
		env.Enum.TooltipDataType[name] = i - 1
	end
	self.tooltipPostCalls = {}
	env.TooltipDataProcessor = {
		AllTypes = "ALL",
		AddTooltipPostCall = function(tooltipType, fn)
			assert(tooltipType ~= nil and type(fn) == "function", "type and function expected")
			w.tooltipPostCalls[tooltipType] = w.tooltipPostCalls[tooltipType] or {}
			table.insert(w.tooltipPostCalls[tooltipType], fn)
		end,
	}
	env.C_CreatureInfo = {
		GetCreatureID = function(guid)
			if guid == SECRET then
				error("secret argument from tainted code")
			end
			assert(type(guid) == "string", "GUID expected")
			return tonumber(guid:match("^Creature%-%d+%-%d+%-%d+%-%d+%-(%d+)%-"))
		end,
	}
end

-- The game shows a tooltip built from `data` (a table with .id, .guid...) of data type
-- `typeName`: its own line, then what addons' post-calls add. Returns the added lines.
function World:TooltipData(typeName, data)
	local tooltip = { lines = {} }
	function tooltip.AddLine(_, text)
		table.insert(tooltip.lines, text)
	end
	data.type = self.env.Enum.TooltipDataType[typeName]
	for _, key in ipairs({ "ALL", data.type }) do
		for _, fn in ipairs(self.tooltipPostCalls[key] or {}) do
			fn(tooltip, data)
		end
	end
	return tooltip.lines
end

-- Uses item `id`: its cooldown of `cooldown` seconds starts for it and the items sharing it
-- (with `hold`, only at w:ReleaseItem), and BAG_UPDATE_COOLDOWN fires.
function World:UseItem(id, cooldown, hold)
	local item = assert(ITEMS[id], "unknown item")
	self.itemCooldowns[item.category or id] = { start = self.now, duration = cooldown, hold = hold or nil }
	self:Fire("BAG_UPDATE_COOLDOWN")
end

-- The held cooldown of item `id` starts now (what it waited for has ended).
function World:ReleaseItem(id)
	local item = assert(ITEMS[id], "unknown item")
	local cd = assert(self.itemCooldowns[item.category or id], "no cooldown")
	cd.start, cd.hold = self.now, nil
	self:Fire("BAG_UPDATE_COOLDOWN")
end

-- Bind-on-pickup prompts: the game's LOOT_BIND dialog, popups on screen, the loot window's
-- slots (w.lootSlots[slot] = item link) and the slots confirmed.
function World:BuildPopups()
	local env, w = self.env, self
	self.popups, self.confirmed, self.lootSlots = {}, {}, {}
	-- Confirming loots the item: the slot is empty afterwards. w.confirmRefused: the game
	-- refuses it unless you clicked (w.clicking).
	self.lootNames = {}
	env.ConfirmLootSlot = function(slot)
		if w.confirmRefused and not w.clicking then
			error("ConfirmLootSlot refused", 2)
		end
		table.insert(w.confirmed, slot)
		w.lootSlots[slot] = nil
		w.lootNames[slot] = nil
	end
	env.GetLootSlotLink = function(slot)
		return w.lootSlots[slot]
	end
	-- texture, name, quantity, currencyID, quality: the name from the slot's link (or
	-- w.lootNames for an item the game gives no link for).
	env.GetLootSlotInfo = function(slot)
		local link = w.lootSlots[slot]
		local name = w.lootNames[slot] or (link and link:match("%[(.-)%]"))
		if not name then
			return nil
		end
		return 134400, name, 1, nil, (w.lootQuality or {})[slot] or 2, (w.lootLocked or {})[slot] == true
	end
	env.StaticPopupDialogs = {
		LOOT_BIND = {
			OnAccept = function(_, slot)
				env.ConfirmLootSlot(slot)
			end,
		},
		CONFIRM_LOOT_ROLL = {
			OnAccept = function(_, rollID, rollType)
				env.ConfirmLootRoll(rollID, rollType)
			end,
		},
	}
	-- Group loot rolls: w.rolls[rollID] = item link, w.rollInfo[rollID] = { count, quality,
	-- bop } (bind on pickup unless bop = false); confirmed rolls in w.rollsConfirmed.
	self.rolls, self.rollInfo, self.rollsConfirmed = {}, {}, {}
	env.GetLootRollItemLink = function(rollID)
		return w.rolls[rollID]
	end
	env.GetLootRollItemInfo = function(rollID)
		local link, info = w.rolls[rollID], w.rollInfo[rollID] or {}
		return 134400, link and link:match("%[(.-)%]"), info.count or 1, info.quality or 2, info.bop ~= false
	end
	-- Blizzard's loot roll popups (GroupLootFrame1-4): opening one fills its item in
	-- GroupLootFrame_SetupItemDisplay, looked up when called, as GroupLootFrame_OnShow does.
	env.GroupLootFrame_SetupItemDisplay = function(popup)
		local _, name = env.GetLootRollItemInfo(popup.rollID)
		if not name then
			return false
		end
		popup.Name:SetText(name)
		return true
	end
	for i = 1, 4 do
		local popup = self:CreateFrame("Frame", "GroupLootFrame" .. i, env.UIParent)
		popup.Background = popup:CreateTexture(nil, "BACKGROUND")
		popup.Name = popup:CreateFontString(nil, "ARTWORK", "GameFontNormal")
		popup.Name:SetSize(125, 30)
		-- Where GroupLootFrameBaseTemplate puts it: level with the item's icon.
		popup.Name:SetPoint("TOPLEFT", popup.Background, "TOPLEFT", 60, -15)
		popup:SetScript("OnShow", function(frame)
			env.GroupLootFrame_SetupItemDisplay(frame)
		end)
		popup:Hide()
	end
	-- The game's money text, as in colorblind mode: "1g 23s 45c".
	env.GetMoneyString = function(money)
		local gold, silver, copper = math.floor(money / 10000), math.floor(money / 100) % 100, money % 100
		local parts = {}
		if gold > 0 then
			parts[#parts + 1] = gold .. "g"
		end
		if silver > 0 then
			parts[#parts + 1] = silver .. "s"
		end
		if copper > 0 or #parts == 0 then
			parts[#parts + 1] = copper .. "c"
		end
		return table.concat(parts, " ")
	end
	env.ConfirmLootRoll = function(rollID, rollType)
		if w.confirmRefused and not w.clicking then
			error("ConfirmLootRoll refused", 2)
		end
		table.insert(w.rollsConfirmed, rollID .. ":" .. rollType)
	end
	-- The game's own: the prompt, its data set after it shows.
	env.ConfirmLootRollDialog_Show = function(rollID, rollType)
		local dialog = env.StaticPopup_Show("CONFIRM_LOOT_ROLL", "item")
		dialog.data, dialog.data2 = rollID, rollType
	end
	env.StaticPopup_Show = function(which, _, _, data)
		assert(env.StaticPopupDialogs[which], "Dialog " .. which .. " does not exist.")
		local dialog = { which = which, data = data, shown = true }
		table.insert(w.popups, dialog)
		return dialog
	end
	self.rawStaticPopupShow = env.StaticPopup_Show
	env.StaticPopup_Hide = function(which, data)
		for _, dialog in ipairs(w.popups) do
			if dialog.which == which and (data == nil or data == dialog.data) then
				dialog.shown = false
			end
		end
	end
end

-- Looting bind-on-pickup item `item` (a link, or { name = ... } for one without a link)
-- from `slot`: the game asks (LOOT_BIND_CONFIRM, its own handler opening the prompt).
-- options.promptFirst: the prompt opens before addons hear the event; options.unhookedPrompt:
-- the game's handler reaches StaticPopup_Show some way addon hooks don't see.
function World:LootBind(slot, item)
	if type(item) == "table" then
		self.lootNames[slot] = item.name
	else
		self.lootSlots[slot] = item
	end
	local show = self.options.unhookedPrompt and self.rawStaticPopupShow or self.env.StaticPopup_Show
	if self.options.promptFirst then
		show("LOOT_BIND", "item", nil, slot)
		self:Fire("LOOT_BIND_CONFIRM", slot)
	else
		self:Fire("LOOT_BIND_CONFIRM", slot)
		show("LOOT_BIND", "item", nil, slot)
	end
	for i = #self.popups, 1, -1 do
		if self.popups[i].which == "LOOT_BIND" then
			return self.popups[i]
		end
	end
end

-- Clicks Need, Greed (...) on bind-on-pickup item `link` in roll `rollID`: the game asks
-- (CONFIRM_LOOT_ROLL, its own handler opening the prompt; options.promptFirst as for LootBind).
-- Returns the prompt.
function World:RollBind(rollID, rollType, link)
	self.rolls[rollID] = link
	if self.options.promptFirst then
		self.env.ConfirmLootRollDialog_Show(rollID, rollType)
		self:Fire("CONFIRM_LOOT_ROLL", rollID, rollType, "")
	else
		self:Fire("CONFIRM_LOOT_ROLL", rollID, rollType, "")
		self.env.ConfirmLootRollDialog_Show(rollID, rollType)
	end
	for i = #self.popups, 1, -1 do
		if self.popups[i].which == "CONFIRM_LOOT_ROLL" then
			return self.popups[i]
		end
	end
end

-- Clicks Okay (true) or Cancel on a prompt still on screen.
function World:Answer(dialog, okay)
	assert(dialog.shown, "the prompt isn't on screen")
	if okay then
		self.clicking = true
		self.env.StaticPopupDialogs[dialog.which].OnAccept(dialog, dialog.data, dialog.data2)
		self.clicking = false
	end
	dialog.shown = false
end

-- The loot window closes.
function World:CloseLoot()
	self.lootSlots = {}
	self.lootOpen = false
	self:Fire("LOOT_CLOSED")
end

-- An item link as the game writes it.
function World.ItemLink(id, name, hex)
	return ("|cff%s|Hitem:%d::::::::60:::::|h[%s]|h|r"):format(hex or "0070dd", id, name)
end

-- A roll starts on item `id` for `players` ({ name, class, self? }...): returns the drop.
function World:Drop(encounterID, lootListKey, id, name, players)
	local drop = {
		lootListKey = lootListKey,
		itemHyperlink = World.ItemLink(id, name),
		playerRollState = ROLL_STATE.NoRoll,
		allPassed = false,
		isTied = false,
		rollInfos = {},
		startTime = self.now,
		duration = 60,
	}
	for _, p in ipairs(players) do
		table.insert(drop.rollInfos, {
			playerName = p[1],
			playerClass = p[2],
			playerGUID = "Player-4372-" .. p[1],
			isSelf = p[3] == true,
			state = ROLL_STATE.NoRoll,
			isWinner = false,
		})
	end
	self.drops[encounterID .. ":" .. lootListKey] = drop
	local known = false
	for _, encounter in ipairs(self.encounters) do
		known = known or encounter.encounterID == encounterID
	end
	if not known then
		table.insert(self.encounters, {
			encounterID = encounterID,
			encounterName = self.encounterNames[encounterID] or ("Encounter " .. encounterID),
			startTime = self.now,
			duration = 0,
		})
		self:Fire("LOOT_HISTORY_UPDATE_ENCOUNTER", encounterID)
	end
	self:Fire("LOOT_HISTORY_UPDATE_DROP", encounterID, lootListKey)
	return drop
end

--- The character goes into an instance ({ name, type = "party"/"raid"/..., map }) or, with
--- none, out to the world: a loading screen (PLAYER_ENTERING_WORLD).
function World:Zone(instance)
	self.instance = instance
	self:Fire("PLAYER_ENTERING_WORLD", false, false)
end

--- The game forgets its loot history (a new instance).
function World:ClearLootHistory()
	self.drops, self.encounters = {}, {}
	self:Fire("LOOT_HISTORY_CLEAR_HISTORY")
end

-- `name` picks `state` ("Need", "Greed", ...) and, once rolled, gets `roll`.
function World:Choose(encounterID, lootListKey, name, state, roll)
	local drop = assert(self.drops[encounterID .. ":" .. lootListKey], "no such drop")
	for _, info in ipairs(drop.rollInfos) do
		if info.playerName == name then
			info.state = assert(ROLL_STATE[state], "roll state")
			info.roll = roll
		end
	end
	self:Fire("LOOT_HISTORY_UPDATE_DROP", encounterID, lootListKey)
end

-- The roll ends: `name` wins, or everyone passed (no name).
function World:EndRoll(encounterID, lootListKey, name)
	local drop = assert(self.drops[encounterID .. ":" .. lootListKey], "no such drop")
	if name then
		for _, info in ipairs(drop.rollInfos) do
			if info.playerName == name then
				info.isWinner = true
				drop.winner = copy(info)
			end
		end
	else
		drop.allPassed = true
	end
	self:Fire("LOOT_HISTORY_UPDATE_DROP", encounterID, lootListKey)
end

-- A group loot roll starts: the game opens a popup for it (the first free GroupLootFrameN),
-- which it returns. `info`: { count, quality, bop } (see w.rollInfo).
function World:StartRoll(rollID, link, info)
	self.rolls[rollID] = link
	self.rollInfo[rollID] = info or {}
	for i = 1, 4 do
		local popup = self.env["GroupLootFrame" .. i]
		if not popup:IsShown() then
			popup.rollID = rollID
			popup:Show()
			self:Fire("START_LOOT_ROLL", rollID, 60, rollID)
			return popup
		end
	end
	error("no free roll popup")
end

-- Auctionator, with prices by item ID: w.auctionPrices, or for an item whose data is still
-- loading w.basePrices (the plain item's price, as Auctionator gives for random-suffix gear
-- until it can read the item's name).
-- Its shopping searches (MultiSearchAdvanced) go to w.auctionSearches as { caller, terms = { searchString,
-- ... } }; as Auctionator does, it refuses (an error) with the auction house closed, without a search
-- string, or with one of its separators (; ^ or quotes around it) in a term.
function World:InstallAuctionator(prices, basePrices)
	local w = self
	self.auctionPrices, self.basePrices, self.auctionSearches = prices or {}, basePrices or {}, {}
	self.env.Auctionator = {
		API = {
			v1 = {
				GetAuctionPriceByItemLink = function(callerID, link)
					assert(type(callerID) == "string" and callerID ~= "", "caller ID expected")
					assert(type(link) == "string", "item link expected")
					local id = tonumber(link:match("item:(%d+)"))
					if ITEMS[id] and not w.itemCache[id] then
						return w.basePrices[id]
					end
					return w.auctionPrices[id]
				end,
				MultiSearchAdvanced = function(callerID, terms)
					assert(type(callerID) == "string" and callerID ~= "", "caller ID expected")
					if not (w.env.AuctionHouseFrame and w.env.AuctionHouseFrame:IsShown()) then
						error("Auction house is not open", 2)
					end
					for index, term in ipairs(terms) do
						local text = term.searchString
						if type(text) ~= "string" or text:find("[;^]") or text:match('^".*"$') then
							error("bad search term " .. index, 2)
						end
					end
					table.insert(w.auctionSearches, { caller = callerID, terms = copy(terms) })
				end,
			},
		},
	}
end

------------------------------------------------------------------------------
-- The auction house opens (its window, AUCTION_HOUSE_SHOW) or closes.
function World:OpenAuctionHouse()
	if not self.env.AuctionHouseFrame then
		self:CreateFrame("Frame", "AuctionHouseFrame")
	end
	self.env.AuctionHouseFrame:Show()
	self:Fire("AUCTION_HOUSE_SHOW")
end

function World:CloseAuctionHouse()
	self.env.AuctionHouseFrame:Hide()
	self:Fire("AUCTION_HOUSE_CLOSED")
end

------------------------------------------------------------------------------
-- DungeonJournal (the ForeverDungeonJournal addon, someone else's): its namespace and its
-- Dungeon Tracker, built the way its Systems/RunLogUI.lua builds it (BuildTracker,
-- PortraitButton, the loot and group rows, the right-click menu) and redrawn by
-- UpdateRunTracker, which the tracker's OnUpdate calls every second. w.dj holds what it shows:
-- bosses ({ name, killed, group }), completed, groupOpen, locked, hidden.

function World:InstallDungeonJournal()
	local env, w = self.env, self
	table.insert(self.addons, { name = "ForeverDungeonJournal", title = "DungeonJournal", loaded = true, kb = 9000 })
	for name, size in pairs({
		ForeverDJ_GameFontNormal = 12,
		ForeverDJ_GameFontNormalSmall = 10,
		ForeverDJ_GameFontNormalLarge = 16,
		ForeverDJ_GameFontHighlight = 12,
		ForeverDJ_GameFontHighlightSmall = 10,
		ForeverDJ_GameFontHighlightLarge = 16,
	}) do
		env.CreateFont(name):SetFont("Fonts\\FRIZQT__.TTF", size, "")
	end
	local BACKDROP = {
		bgFile = "Interface\\Buttons\\WHITE8X8",
		edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
		edgeSize = 12,
		insets = { left = 4, right = 4, top = 4, bottom = 4 },
	}
	local MUTED = { 0.68, 0.62, 0.52 }
	local FDJ = {}
	env.ForeverDungeonJournal_NS = FDJ
	self.dj = { FDJ = FDJ, bosses = { { name = "Rhahk'Zor" }, { name = "Sneed" } }, updates = 0 }
	local tracker

	local function Portrait(parent, size)
		local f = env.CreateFrame("Frame", nil, parent)
		f:SetSize(size, size)
		f.tex = f:CreateTexture(nil, "ARTWORK")
		f.tex:SetAllPoints()
		f.dim = f:CreateTexture(nil, "OVERLAY")
		f.dim:SetAllPoints()
		f.dim:SetTexture("Interface\\CHARACTERFRAME\\TempPortraitAlphaMask")
		f.dim:SetVertexColor(0, 0, 0, 0.55)
		f.x = f:CreateTexture(nil, "OVERLAY", nil, 2)
		f.x:SetTexture("Interface\\RaidFrame\\ReadyCheck-NotReady")
		f.x:SetPoint("CENTER")
		f.x:SetSize(math.floor(size * 0.7), math.floor(size * 0.7))
		f.ring = f:CreateTexture(nil, "OVERLAY", nil, 1)
		f.ring:Hide()
		return f
	end

	local function SetPortrait(f, boss)
		f.boss = boss
		f.tex:SetTexture("Interface\\TargetingFrame\\UI-TargetingFrame-Skull")
		local killed = boss.killed and true or false
		f.tex:SetDesaturated(killed)
		f.dim:SetShown(killed)
		f.x:SetShown(killed)
	end

	local function Build()
		local t = env.CreateFrame("Frame", "ForeverDungeonJournalRunTracker", env.UIParent, "BackdropTemplate")
		tracker = t
		t:SetSize(236, 100)
		t:SetBackdrop(BACKDROP)
		t:SetBackdropColor(0.07, 0.065, 0.06, 0.88)
		t:SetBackdropBorderColor(0.48, 0.40, 0.27, 1)
		t:SetPoint("TOPRIGHT", env.UIParent, "TOPRIGHT", -260, -220)
		-- The top band (drag, right-click) and the rest of the tracker each open the menu.
		t.handle = env.CreateFrame("Frame", nil, t)
		t.handle:SetHeight(70)
		local function MenuOnRightClick(_, button)
			if button == "RightButton" then
				FDJ.ShowTrackerMenu(t)
			end
		end
		t.handle:SetScript("OnMouseUp", MenuOnRightClick)
		t:SetScript("OnMouseUp", MenuOnRightClick)
		t.logo = t:CreateTexture(nil, "ARTWORK")
		t.logo:SetTexture("Interface\\Icons\\INV_Misc_Book_09")
		t.logo:SetSize(16, 16)
		t.title = t:CreateFontString(nil, "OVERLAY", "ForeverDJ_GameFontNormal")
		t.title:SetTextColor(1.00, 0.78, 0.20)
		local reset = env.CreateFrame("Button", nil, t)
		reset:SetSize(27, 27)
		reset:SetNormalTexture("Interface\\Buttons\\UI-SquareButton-Up")
		reset:SetPushedTexture("Interface\\Buttons\\UI-SquareButton-Down")
		reset:SetDisabledTexture("Interface\\Buttons\\UI-SquareButton-Disabled")
		reset:SetHighlightTexture("Interface\\Buttons\\UI-Common-MouseHilight", "ADD")
		reset.Icon = reset:CreateTexture(nil, "ARTWORK", nil, 5)
		reset.Icon:SetTexture("Interface\\Buttons\\UI-RefreshButton")
		reset.Icon:SetSize(13, 13)
		reset:SetScript("OnEnter", function()
			env.GameTooltip:SetText("Reset")
		end)
		reset:SetScript("OnLeave", function()
			env.GameTooltip:Hide()
		end)
		reset:Hide()
		t.reset = reset
		local close = env.CreateFrame("Button", nil, t, "UIPanelCloseButton")
		close:SetSize(22, 22)
		close:SetPoint("TOPRIGHT", -2, -2)
		close:SetScript("OnClick", function()
			w.dj.hidden = true
			FDJ.UpdateRunTracker()
		end)
		t.close = close
		for _, key in ipairs({ "time", "xp", "gold" }) do
			t[key .. "Label"] = t:CreateFontString(nil, "OVERLAY", "ForeverDJ_GameFontNormalSmall")
			t[key .. "Label"]:SetTextColor(MUTED[1], MUTED[2], MUTED[3])
			t[key] = t:CreateFontString(nil, "OVERLAY", "ForeverDJ_GameFontHighlightLarge")
		end
		t.line = t:CreateTexture(nil, "ARTWORK")
		t.line:SetColorTexture(0.54, 0.39, 0.17, 0.6)
		t.line:SetHeight(1)
		t.raresLabel = t:CreateFontString(nil, "OVERLAY", "ForeverDJ_GameFontNormalSmall")
		t.raresLabel:SetTextColor(1.0, 0.82, 0.0)
		t.raresLabel:Hide()
		local grip = env.CreateFrame("Button", nil, t)
		grip:SetSize(14, 14)
		grip:SetNormalTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Up")
		grip:SetHighlightTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Highlight")
		grip:SetPushedTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Down")
		t.grip = grip
		t.sizeText = t:CreateFontString(nil, "OVERLAY", "ForeverDJ_GameFontHighlightSmall")
		t.sizeText:Hide()
		t.portraits = {}
		t:Hide()
		return t
	end

	function FDJ.TrackerGroupPlus(f)
		if not f.group then
			if f.plus then
				f.plus:Hide()
			end
			return
		end
		if not f.plus then
			f.plus = env.CreateFrame("Button", nil, f)
			f.plus:SetSize(14, 14)
			f.plus:SetHighlightTexture("Interface\\Buttons\\UI-PlusButton-Hilight", "ADD")
		end
		local art = w.dj.groupOpen and "Interface\\Buttons\\UI-MinusButton-" or "Interface\\Buttons\\UI-PlusButton-"
		f.plus:SetNormalTexture(art .. "Up")
		f.plus:SetPushedTexture(art .. "Down")
		f.plus:Show()
	end

	function FDJ.TrackerGroupRow(t, _, frames, y)
		local f
		for _, x in ipairs(frames) do
			if x.group and w.dj.groupOpen then
				f = x
			end
		end
		local row = t.groupRow
		if not f then
			if row then
				row:Hide()
			end
			return y
		end
		if not row then
			row = env.CreateFrame("Frame", nil, t, "BackdropTemplate")
			row:SetBackdrop(BACKDROP)
			row:SetBackdropColor(0.07, 0.065, 0.06, 0.96)
			row:SetBackdropBorderColor(0.48, 0.40, 0.27, 1)
			row.portraits = {}
			t.groupRow = row
		end
		for i, child in ipairs(f.group) do
			local p = row.portraits[i] or Portrait(row, 32)
			row.portraits[i] = p
			SetPortrait(p, child)
			p:Show()
		end
		for i = #f.group + 1, #row.portraits do
			row.portraits[i]:Hide()
		end
		row:SetSize(10 + #f.group * 37, 42)
		row:Show()
		return y + 50
	end

	function FDJ.TrackerLootIcon(row)
		local b = env.CreateFrame("Button", nil, row, "BackdropTemplate")
		b:SetSize(24, 24)
		b:SetBackdrop({ edgeFile = "Interface\\Buttons\\WHITE8X8", edgeSize = 1 })
		b.icon = b:CreateTexture(nil, "ARTWORK")
		b.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
		b:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
		return b
	end

	function FDJ.TrackerLootToggle(f)
		local t = tracker
		local row = t.lootRow
		if row and row:IsShown() and row.portrait == f then
			row:Hide()
			return
		end
		if not row then
			row = env.CreateFrame("Frame", nil, t, "BackdropTemplate")
			row:SetBackdrop(BACKDROP)
			row:SetBackdropColor(0.07, 0.065, 0.06, 0.96)
			row:SetBackdropBorderColor(0.48, 0.40, 0.27, 1)
			row.icons = {}
			t.lootRow = row
		end
		for i = 1, 3 do
			local b = row.icons[i] or FDJ.TrackerLootIcon(row)
			row.icons[i] = b
			b.icon:SetTexture("Interface\\Icons\\INV_Sword_04")
			b:SetBackdropBorderColor(0.12, 1, 0, 1)
			b:Show()
		end
		row.portrait = f
		row:Show()
	end

	local menu
	function FDJ.ShowTrackerMenu()
		if not menu then
			menu = env.CreateFrame("Frame", "ForeverDungeonJournalTrackerMenu", env.UIParent, "BackdropTemplate")
			menu:SetBackdrop({
				bgFile = "Interface\\Buttons\\WHITE8X8",
				edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
				edgeSize = 12,
				insets = { left = 3, right = 3, top = 3, bottom = 3 },
			})
			menu:SetBackdropColor(0.055, 0.05, 0.043, 0.98)
			menu:SetBackdropBorderColor(0.57, 0.43, 0.20, 1)
			menu.item = env.CreateFrame("Button", nil, menu)
			menu.item:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight", "ADD")
			menu.item.text = menu.item:CreateFontString(nil, "OVERLAY", "ForeverDJ_GameFontHighlight")
		end
		menu.item.text:SetText("Options")
		menu:Show()
	end

	function FDJ.UpdateRunTracker()
		local dj = w.dj
		dj.updates = dj.updates + 1
		if dj.hidden then
			if tracker and tracker:IsShown() then
				tracker:Hide()
			end
			return
		end
		local t = tracker or Build()
		t.close:SetShown(not dj.locked)
		t.grip:SetShown(not dj.locked)
		t.title:SetText("The Deadmines")
		t.reset:SetShown(not dj.completed)
		t.timeLabel:SetText("Time")
		t.xpLabel:SetText("Mobs XP")
		t.goldLabel:SetText("Loot")
		t.time:SetText("12:34")
		if dj.completed then
			t.time:SetTextColor(0.25, 1.0, 0.35)
		else
			t.time:SetTextColor(1, 1, 1)
		end
		t.xp:SetText("1,234")
		t.gold:SetText("5g")
		local frames = {}
		for i, boss in ipairs(dj.bosses) do
			local f = t.portraits[i]
			if not f then
				f = Portrait(t, 38)
				f.glow = f:CreateTexture(nil, "OVERLAY", nil, 6)
				f.glow:SetTexture("Interface\\CHARACTERFRAME\\TempPortraitAlphaMask")
				f.glow:Hide()
				t.portraits[i] = f
			end
			SetPortrait(f, boss)
			f.ring:Hide()
			f.group = boss.group
			FDJ.TrackerGroupPlus(f)
			f:Show()
			frames[#frames + 1] = f
		end
		for i = #dj.bosses + 1, #t.portraits do
			t.portraits[i]:Hide()
		end
		local y = FDJ.TrackerGroupRow(t, nil, frames, 78 + math.ceil(#dj.bosses / 5) * 44)
		t:SetHeight(y + 4)
		if not t:IsShown() then
			t:Show()
		end
	end
end

------------------------------------------------------------------------------
-- Maps and places: a small Azeroth on Forever's map IDs (wago UiMap, build 71091) with each map's
-- rectangle in the world (yards; north and west of its top left corner, then its height and
-- width), the player's place and facing,
-- Blizzard's map pin (C_Map user waypoint) and the world map with its canvas and zoom.
-- MAPS[id] = { name, type (Enum.UIMapType), parent, continent, north, west, height, width }.

local MAPS = {
	[946] = { "Cosmic", 0, 0 },
	[947] = { "Azeroth", 1, 946 },
	[1415] = { "Eastern Kingdoms", 2, 947, 0, 5000, 4000, 10000, 8000 },
	[1414] = { "Kalimdor", 2, 947, 1, 10000, 6000, 12000, 8000 },
	[1429] = { "Elwynn Forest", 3, 1415, 0, 0, 0, 1000, 1500 },
	[1453] = { "Stormwind City", 3, 1415, 0, 300, 200, 400, 400 },
	[1426] = { "Dun Morogh", 3, 1415, 0, 2000, -1000, 1000, 1500 },
	[1436] = { "Westfall", 3, 1415, 0, -1000, 1500, 1000, 1500 },
	[1423] = { "Eastern Plaguelands", 3, 1415, 0, 4000, -2000, 1000, 1500 },
	[1416] = { "Alterac Mountains", 3, 1415, 0, 3000, 1000, 800, 1000 },
	[1424] = { "Hillsbrad Foothills", 3, 1415, 0, 2200, 1500, 900, 1200 },
	[1417] = { "Arathi Highlands", 3, 1415, 0, 2800, -1200, 1000, 1200 },
	[1439] = { "Darkshore", 3, 1414, 1, 8000, 4000, 1000, 1000 },
	[1413] = { "The Barrens", 3, 1414, 1, 6000, 2000, 1500, 1000 },
	[1450] = { "Moonglade", 3, 1414, 1, 9500, 1000, 500, 500 },
	-- Battlegrounds (Orphan) sit under a zone, each on its own world.
	[1459] = { "Alterac Valley", 6, 1424, 30, 1000, 1000, 1000, 1000 },
	[1461] = { "Arathi Basin", 6, 1417, 529, 1000, 1000, 600, 600 },
	[1460] = { "Warsong Gulch", 6, 1413, 489, 1000, 1000, 600, 400 },
	-- Forever has no cave (Micro) maps; this made-up one keeps that path tested.
	[90001] = { "Fargodeep Mine", 5, 1429, 0, -500, -300, 100, 100 },
}
World.MAPS = MAPS

function World:BuildMaps()
	local env, w = self.env, self
	self.player = { map = 1429, x = 0.5, y = 0.5 }
	self.facing = 0
	self.sounds = {}
	env.Enum.UIMapType = { Cosmic = 0, World = 1, Continent = 2, Zone = 3, Dungeon = 4, Micro = 5, Orphan = 6 }
	local function Vector(x, y)
		return {
			x = x,
			y = y,
			GetXY = function(v)
				return v.x, v.y
			end,
		}
	end
	env.CreateVector2D = Vector
	local function Info(id)
		local m = MAPS[id]
		if m then
			return { mapID = id, name = m[1], mapType = m[2], parentMapID = m[3] }
		end
	end
	-- The world position of map point (x, y): continent, north, west.
	local function WorldPos(id, x, y)
		local m = MAPS[id]
		if not (m and m[4]) then
			return nil
		end
		return m[4], m[5] - y * m[7], m[6] - x * m[8]
	end
	local function PlayerWorld()
		local p = w.player
		if p.instance then
			return nil
		end
		return WorldPos(p.map, p.x, p.y)
	end
	local function Under(id, top)
		local m = MAPS[id]
		while m do
			if m[3] == top then
				return true
			end
			m = MAPS[m[3]]
		end
		return false
	end
	env.C_Map = {
		GetMapInfo = function(id)
			return Info(id)
		end,
		GetBestMapForUnit = function(unit)
			assert(unit == "player", "only the player")
			return w.player.map
		end,
		GetMapChildrenInfo = function(id, mapType, all)
			local list = {}
			for child, m in pairs(MAPS) do
				if (all and Under(child, id) or m[3] == id) and (mapType == nil or m[2] == mapType) then
					list[#list + 1] = Info(child)
				end
			end
			table.sort(list, function(a, b)
				return a.mapID < b.mapID
			end)
			return list
		end,
		GetWorldPosFromMapPos = function(id, position)
			local continent, north, west = WorldPos(id, position.x, position.y)
			if continent then
				return continent, Vector(north, west)
			end
		end,
		GetPlayerMapPosition = function(id, unit)
			assert(unit == "player", "only the player")
			local m = MAPS[id]
			local continent, north, west = PlayerWorld()
			if not (m and m[4] and continent == m[4]) then
				return nil
			end
			return Vector((m[6] - west) / m[8], (m[5] - north) / m[7])
		end,
		GetMapRectOnMap = function(id, top)
			local c, p = MAPS[id], MAPS[top]
			if not (c and p and c[4] and p[4] and c[4] == p[4]) then
				return nil
			end
			return (p[6] - c[6]) / p[8],
				(p[6] - (c[6] - c[8])) / p[8],
				(p[5] - c[5]) / p[7],
				(p[5] - (c[5] - c[7])) / p[7]
		end,
		GetUserWaypoint = function()
			return w.userWaypoint
		end,
		OpenWorldMap = function(id)
			if w.combatLockdown then
				error("C_Map.OpenWorldMap is blocked in combat", 2)
			end
			w.openedMap = id
		end,
	}
	-- In a phased copy of a zone (w.player.phase: its own world ID), the same places.
	env.UnitPosition = function(unit)
		assert(unit == "player", "only the player")
		if w.standAt and not w.player.instance then
			return w.standAt.y, w.standAt.x, 0, 0
		end
		local continent, north, west = PlayerWorld()
		if continent then
			return north, west, 0, w.player.phase or continent
		end
		return nil
	end
	env.GetPlayerFacing = function()
		if w.player.instance then
			return nil
		end
		return w.facing
	end
	env.PlaySound = function(id)
		table.insert(w.sounds, id)
	end
	-- Sound files played: { path, channel }.
	self.soundFiles = {}
	env.PlaySoundFile = function(path, channel)
		table.insert(w.soundFiles, { path, channel })
	end
	-- The child map at a point of a map (a continent's zone), as the world map's navigation finds it.
	env.C_Map.GetMapInfoAtPosition = function(id, x, y)
		for child, m in pairs(MAPS) do
			if m[3] == id then
				local minX, maxX, minY, maxY = env.C_Map.GetMapRectOnMap(child, id)
				if minX and x >= minX and x <= maxX and y >= minY and y <= maxY then
					return Info(child)
				end
			end
		end
		return nil
	end
	-- Modifier keys, the frame under the mouse, typing in chat.
	env.IsControlKeyDown = function()
		return w.ctrl == true
	end
	env.IsAltKeyDown = function()
		return w.alt == true
	end
	env.GetMouseFoci = function()
		return w.mouseFoci or { w.mouseFocus }
	end
	env.ChatFrameUtil = {
		GetActiveWindow = function()
			return w.chatWindow
		end,
	}
	-- Death: w.corpse = { map, x, y } (0-1) once you released, w.ghost while you are a ghost.
	env.UnitIsGhost = function(unit)
		assert(unit == "player", "only the player")
		return w.ghost == true
	end
	env.C_DeathInfo = {
		GetCorpseMapPosition = function(id)
			local corpse = w.corpse
			if not corpse then
				return nil
			end
			if id == corpse.map then
				return Vector(corpse.x, corpse.y)
			end
			local minX, maxX, minY, maxY = env.C_Map.GetMapRectOnMap(corpse.map, id)
			if not minX or not Under(corpse.map, id) then
				return nil
			end
			return Vector(minX + corpse.x * (maxX - minX), minY + corpse.y * (maxY - minY))
		end,
	}
	self.knownEvents.USER_WAYPOINT_UPDATED = true
	self.knownEvents.GLOBAL_MOUSE_DOWN = true
	self.knownEvents.GLOBAL_MOUSE_UP = true
	self.knownEvents.GUILD_ROSTER_UPDATE = true
	self.knownEvents.PLAYER_GUILD_UPDATE = true
	self.knownEvents.GUILD_EVENT_LOG_UPDATE = true
	self.knownEvents.PLAYER_DEAD = true
	self.knownEvents.PLAYER_ALIVE = true
	self.knownEvents.PLAYER_UNGHOST = true
end

-- You die where you stand.
function World:Die()
	self.dead = true
	self:Fire("PLAYER_DEAD")
end

-- You release your spirit: a ghost at a graveyard (map `id`, x, y), your corpse where you died
-- (or nowhere the game says yet: `hidden`).
function World:Release(id, x, y, hidden)
	local p = self.player
	self.corpse = not hidden and { map = p.map, x = p.x, y = p.y } or nil
	self.ghost = true
	self.dead = false
	self:PlacePlayer(id or p.map, x or p.x, y or p.y)
	self:Fire("PLAYER_ALIVE")
end

-- Alive again at your corpse (or a spirit healer).
function World:Revive()
	self.ghost, self.dead, self.corpse = false, false, nil
	self:Fire("PLAYER_UNGHOST")
end

-- Brought back by someone before you released.
function World:Resurrected()
	self.dead = false
	self:Fire("PLAYER_ALIVE")
end

-- Puts the player at (x, y) on map `id` (0-1), facing `facing` (radians, 0 = north).
function World:PlacePlayer(id, x, y, facing)
	self.player = { map = id, x = x, y = y }
	if facing then
		self.facing = facing
	end
end

-- Blizzard's map pin (Ctrl+click on the world map) at (x, y) on map `id`, or none (nil).
function World:SetUserWaypoint(id, x, y)
	if id then
		self.userWaypoint = { uiMapID = id, position = self.env.CreateVector2D(x, y) }
	else
		self.userWaypoint = nil
	end
	self:Fire("USER_WAYPOINT_UPDATED")
end

-- The world map (WorldMapFrame), with its canvas (ScrollContainer.Child) and zoom.
-- The canvas sits in the map's scroll frame (ScrollContainer) and is scaled by the zoom; its
-- top left corner is at canvasLeft, canvasTop on the screen (UIParent units, scale 1), and its
-- GetLeft/GetTop answer in its own (zoomed) units, as the game's do.
function World:BuildWorldMap()
	local w = self
	local map = self:CreateFrame("Frame", "WorldMapFrame", self.env.UIParent)
	map:Hide()
	local scroll = self:CreateFrame("Frame", nil, map)
	map.ScrollContainer = scroll
	local canvas = self:CreateFrame("Frame", nil, scroll)
	canvas:SetSize(1000, 700)
	self.canvasScale = 1
	self.canvasLeft, self.canvasTop = 400, 900
	function canvas.GetLeft()
		return w.canvasLeft / w.canvasScale
	end
	function canvas.GetTop()
		return w.canvasTop / w.canvasScale
	end
	function map.GetCanvas()
		return canvas
	end
	function map.GetMapID()
		return w.shownMap
	end
	function map.GetCanvasScale()
		return w.canvasScale
	end
	function map.OnMapChanged() end
	function map.OnCanvasScaleChanged() end
end

-- Shift+clicks (or with `keys`: { shift, ctrl, alt, button, drag = UIParent units moved before
-- the release }) the open world map at (x, y) of the canvas (0-1), on `focus` (an icon there,
-- or a list of frames under the mouse, topmost first) or on the map itself (its scroll frame).
function World:ClickMap(x, y, focus, keys)
	keys = keys or { shift = true }
	local px, py = self:CanvasToScreen(x, y)
	self.cursor = { px, py }
	local foci = type(focus) == "table" and focus[1] and focus or { focus or self.env.WorldMapFrame.ScrollContainer }
	self.mouseFoci = foci
	self.mouseFocus = foci[1]
	self.shift, self.ctrl, self.alt = keys.shift, keys.ctrl, keys.alt
	local button = keys.button or "LeftButton"
	self:Fire("GLOBAL_MOUSE_DOWN", button)
	if keys.drag then
		self.cursor = { px + keys.drag, py }
	end
	self:Fire("GLOBAL_MOUSE_UP", button)
	self.shift, self.ctrl, self.alt = false, false, false
end

-- An icon on the open world map at (x, y) of the canvas (0-1), `size` units wide, scaled with
-- the map's zoom; with `pin`, a map pin of the game's kind: counter-scaled against the zoom and
-- knowing its place (GetPosition).
function World:MapIcon(x, y, size, pin)
	local w = self
	local canvas = self.env.WorldMapFrame:GetCanvas()
	local icon = self:CreateFrame("Button", nil, canvas)
	icon:SetSize(size or 16, size or 16)
	local px, py = self:CanvasToScreen(x, y)
	if pin then
		icon:SetScale(1 / self.canvasScale)
		icon.center = { px, py }
		icon.owningMap = self.env.WorldMapFrame
		function icon.GetPosition()
			return x, y
		end
	else
		icon.center = { px / w.canvasScale, py / w.canvasScale }
	end
	return icon
end

-- Opens the world map on map `id`, zoomed in `zoom` times (1 by default).
function World:ShowWorldMap(id, zoom)
	local map = self.env.WorldMapFrame
	self.shownMap = id
	map:Show()
	map:OnMapChanged()
	if (zoom or 1) ~= self.canvasScale then
		self.canvasScale = zoom or 1
		map:GetCanvas():SetScale(self.canvasScale)
		map:OnCanvasScaleChanged()
	end
end

-- Where (x, y) of the canvas (0-1) is on the screen.
function World:CanvasToScreen(x, y)
	return self.canvasLeft + x * 1000 * self.canvasScale, self.canvasTop - y * 700 * self.canvasScale
end

-- Holds Shift down (true) or lets go.
function World:Shift(down)
	self.shift = down
	self:Fire("MODIFIER_STATE_CHANGED", "LSHIFT", down and 1 or 0)
end

-- Points the mouse at `frame` (nil: at nothing): OnLeave for the one it leaves, then OnEnter,
-- each script followed by its hooks.
function World:Hover(frame)
	local function Run(f, name)
		if f.scripts[name] then
			f.scripts[name](f)
		end
		for _, hook in ipairs(f.hooks[name] or {}) do
			hook(f)
		end
	end
	local before = self.hovered
	if before == frame then
		return
	end
	self.hovered = frame
	if before then
		Run(before, "OnLeave")
	end
	if frame then
		Run(frame, "OnEnter")
	end
end

------------------------------------------------------------------------------
-- The mailbox: the inbox (w.inbox: { sender, money, items, canReply, cod, gm }...) and
-- Blizzard's Open All button, whose skip check is the real one's (GM and cash-on-delivery mail)
-- and whose loop asks it mail by mail, as OpenAllMailMixin does. Taking a mail's gold and items
-- records its sender in w.taken; a taken mail from the game is then gone.

function World:BuildMailbox()
	local env, w = self.env, self
	self.inbox, self.taken = {}, {}
	env.GetInboxNumItems = function()
		return #w.inbox
	end
	-- packageIcon, stationeryIcon, sender, subject, money, CODAmount, daysLeft, itemCount,
	-- wasRead, wasReturned, textCreated, canReply, isGM
	env.GetInboxHeaderInfo = function(index)
		local m = w.inbox[index]
		if not m then
			return nil
		end
		local items = m.items or 0
		return items > 0 and 133784 or nil,
			134324,
			m.sender,
			"",
			m.money or 0,
			m.cod or 0,
			m.daysLeft or 30,
			items,
			false,
			false,
			false,
			m.canReply == true,
			m.gm == true
	end
	if not self.options.mailLater then
		self:LoadMailbox()
	end
end

-- Loads the mailbox's addon (at once, or later with options.mailLater).
function World:LoadMailbox()
	local env, w = self.env, self
	local button = self:CreateFrame("Button", "OpenAllMail")
	function button.ShouldSkipCurrentMail(b)
		local _, _, _, _, _, cod, _, _, _, _, _, _, isGM = env.GetInboxHeaderInfo(b.mailIndex)
		return isGM or cod > 0
	end
	function button.StartOpening(b)
		b.opening = true
	end
	function button.StopOpening(b)
		b.opening = false
	end
	button:SetScript("OnClick", function(b)
		b:StartOpening()
		local index = 1
		while index <= #w.inbox do
			b.mailIndex = index
			local m = w.inbox[index]
			if b:ShouldSkipCurrentMail() then
				index = index + 1
			else
				table.insert(w.taken, m.sender)
				m.money, m.items = 0, 0
				if m.canReply then
					index = index + 1
				else
					table.remove(w.inbox, index)
				end
			end
		end
		b:StopOpening()
	end)
	if self.options.mailLater then
		self:Fire("ADDON_LOADED", "Blizzard_MailFrame")
	end
end

------------------------------------------------------------------------------
-- Flight masters

function World:BuildTaxiFrame()
	local env, w = self.env, self
	self.taxiNodes = {}
	self.taxiRoutes = {}
	local taxi = self:CreateFrame("Frame", "TaxiFrame")
	taxi:Hide()
	self:CreateFrame("Frame", "TaxiRouteMap", taxi)
	env.NumTaxiNodes = function()
		return #w.taxiNodes
	end
	env.TaxiNodeName = function(i)
		return w.taxiNodes[i] and w.taxiNodes[i].name or ""
	end
	env.TaxiNodeGetType = function(i)
		return w.taxiNodes[i] and w.taxiNodes[i].type or "NONE"
	end
	-- Routes: w.taxiRoutes[slot] lists the slots a flight passes (start and end included);
	-- without one, the flight goes straight from the current node.
	local function Path(slot)
		if w.taxiRoutes[slot] then
			return w.taxiRoutes[slot]
		end
		for i, node in ipairs(w.taxiNodes) do
			if node.type == "CURRENT" then
				return i ~= slot and { i, slot } or { slot }
			end
		end
		return { slot }
	end
	env.GetNumRoutes = function(slot)
		return #Path(slot) - 1
	end
	env.TaxiGetNodeSlot = function(slot, leg, isSource)
		local path = Path(slot)
		return isSource and path[leg] or path[leg + 1]
	end
	env.GetTaxiMapID = function()
		return 1415
	end
	env.C_TaxiMap = {
		GetAllTaxiNodes = function(mapID)
			assert(mapID == 1415, "the taxi map's ID")
			local out = {}
			for i, node in ipairs(w.taxiNodes) do
				out[#out + 1] = { nodeID = node.id or 0, slotIndex = i, name = node.name }
			end
			return out
		end,
	}
	-- Taking a flight: the flight starts half a second later, unless the game refuses it
	-- (w.taxiRefused).
	self.flights = {}
	env.TakeTaxiNode = function(slot)
		table.insert(w.flights, slot)
		if not w.taxiRefused then
			w.takeoffAt = w.now + 0.5
		end
	end
	env.UnitOnTaxi = function(unit)
		assert(unit == "player")
		return w.takeoffAt ~= nil and w.now >= w.takeoffAt - 1e-9
	end
	-- The local clock: 22:29:00 when the world starts.
	self.epoch = os.time({ year = 2026, month = 11, day = 21, hour = 22, min = 29, sec = 0 })
	env.time = function()
		return w.epoch + math.floor(w.now - 1000)
	end
	env.date = os.date
	env.Enum.FlightPathState = { Current = 0, Reachable = 1, Unreachable = 2 }
	-- What TaxiFrame_OnShow does: one button per node, shown unless distant.
	taxi:SetScript("OnShow", function()
		for i, node in ipairs(w.taxiNodes) do
			local button = env["TaxiButton" .. i] or w:CreateFrame("Button", "TaxiButton" .. i, env.TaxiRouteMap)
			button:SetSize(16, 16)
			button.center = node.x and { node.x, node.y } or nil
			button:SetShown(node.type ~= "DISTANT" and node.type ~= "NONE")
		end
		for i = #w.taxiNodes + 1, 40 do
			if env["TaxiButton" .. i] then
				env["TaxiButton" .. i]:Hide()
			end
		end
	end)
end

-- Opens the node map with `nodes` ({ name, type?, x?, y?, id = flight point ID }...; x, y:
-- the node's centre on screen) and `routes` (see Path above).
function World:OpenTaxi(nodes, routes)
	self.taxiNodes = {}
	self.taxiRoutes = routes or {}
	for i, node in ipairs(nodes) do
		self.taxiNodes[i] = { name = node[1], type = node[2] or "REACHABLE", x = node[3], y = node[4], id = node.id }
	end
	self.env.TaxiFrame:Hide()
	self.env.TaxiFrame:Show()
end

-- Loads the zoomable flight map (Blizzard_FlightMap) and opens it with `nodes` ({ name,
-- kind? ("transition" or "current"), x?, y?, id = flight point ID }...).
function World:OpenFlightMap(nodes)
	local env, w = self.env, self
	if not env.FlightMapFrame then
		local map = self:CreateFrame("Frame", "FlightMapFrame")
		map:Hide()
		local canvas = self:CreateFrame("Frame", nil, map)
		map.pins = {}
		function map.GetCanvas()
			return canvas
		end
		function map.EnumeratePinsByTemplate(_, template)
			assert(template == "FlightMap_FlightPointPinTemplate", "pin template")
			local i = 0
			return function()
				i = i + 1
				return map.pins[i]
			end
		end
		self:Fire("ADDON_LOADED", "Blizzard_FlightMap")
	end
	local map = env.FlightMapFrame
	for _, pin in ipairs(map.pins) do
		pin:Hide()
	end
	map.pins = {}
	for i, node in ipairs(nodes) do
		local pin = w:CreateFrame("Button", nil, map:GetCanvas())
		pin:SetSize(20, 20)
		pin.center = node[3] and { node[3], node[4] } or nil
		pin.taxiNodeData = {
			name = node[1],
			slotIndex = i,
			isMapLayerTransition = node[2] == "transition",
			state = node[2] == "current" and 0 or 1,
			nodeID = node.id,
		}
		map.pins[i] = pin
	end
	map:Hide()
	map:Show()
end

-- Texts of shown labels on a window (TaxiFrame or FlightMapFrame), in node order.
function World:LabelsOn(frame)
	local out = {}
	local function walk(obj)
		if obj.kind == "FontString" and obj:IsVisible() and obj.points[1] then
			local p = obj.points[1]
			out[#out + 1] = { anchor = p[2], text = obj.text, point = p[1], color = obj.textColor }
		end
		for _, child in ipairs(obj.children) do
			walk(child)
		end
	end
	walk(frame)
	return out
end

function World:Slash(text)
	self.env.SlashCmdList.TIMMYUI(text)
end

-- /grey (and /timmy, its old name)
function World:Timmy(text)
	self.env.SlashCmdList.TIMMYUISETTINGS(text)
end

-- Visible event-lane messages (newest first).
function World:FeedTexts()
	local out = {}
	for _, text in ipairs(self.ns.Feed.ActiveMessages()) do
		table.insert(out, text)
	end
	return out
end

function World:Container()
	for _, f in ipairs(self.frames) do
		if f.kind == "AuraContainer" then
			return f
		end
	end
end

function World:GainedTexts()
	local c = self:Container()
	return c and c:VisibleTexts() or {}
end

function World:GainedLines()
	local c = self:Container()
	return c and c:Lines() or {}
end

------------------------------------------------------------------------------
-- Trinkets: bag slots, the cursor, equipping, casting, death, totems, keys and macros.
--
-- w.containers[bag][slot] = { id, bound, locked } (bag 0 has 16 slots, the others none:
-- w.bagSizes); w.equipped[slot] the gear (BuildItems). An item picked up goes on the cursor
-- (w.cursorItem = { id, bag, slot } or { id, inv }) and stays where it was until dropped: on its
-- own place it goes back; on an inventory slot it is equipped, what was there going where it came
-- from, unless the game refuses (in combat, dead, casting, a slot it doesn't fit, w.refuseEquip):
-- then it stays on the cursor. Equipping a trinket with a "Use:" puts 30 s on it. One that binds
-- when equipped, put on by name, asks first (w.bindPrompts; w:ConfirmBind answers). Dropping such
-- an item on a slot is an error here: the game would ask, and addons must not do it.
-- options.bagItems: { id or { id, bound = true } ... } in bag 0's first slots.
function World:BuildTrinkets()
	local env, w = self.env, self
	self.containers = { [0] = {} }
	self.bagSizes = { [0] = 16 }
	self.lockedSlots = {}
	self.secureActions = {}
	self.bindPrompts = {}
	self.bindings = {}
	self.macros = {}
	self.totems = {}
	self.insertedLinks = {}
	for _, event in ipairs({
		"UNIT_SPELLCAST_STOP",
		"UNIT_SPELLCAST_CHANNEL_STOP",
		"UNIT_SPELLCAST_INTERRUPTED",
		"UPDATE_BINDINGS",
		"ACTIONBAR_SLOT_CHANGED",
		"UPDATE_MACROS",
		"EQUIP_BIND_CONFIRM",
	}) do
		self.knownEvents[event] = true
	end
	for index, entry in ipairs(self.options.bagItems or {}) do
		local id = type(entry) == "table" and entry[1] or entry
		self.containers[0][index] = { id = id, bound = type(entry) == "table" and entry.bound or nil }
	end
	local function Link(id)
		local item = ITEMS[id]
		return World.ItemLink(id, item and item.name or ("Item " .. id), QUALITY_HEX[item and item.quality])
	end
	self.ItemLinkOf = function(_, id)
		return Link(id)
	end
	local function Fits(id, slot)
		return ITEMS[id] ~= nil and ITEMS[id].equip == "INVTYPE_TRINKET" and (slot == 13 or slot == 14)
	end
	local function Refused(id, slot)
		local dead = (w.dead or w.ghost) and not w.feign -- hunters swap gear while feigning death
		return w.combatLockdown or dead or w.casting ~= nil or w.refuseEquip or not Fits(id, slot)
	end
	local function EquipCooldown(id)
		local item = ITEMS[id]
		if item and item.spell then
			local key = item.category or id
			local cd = w.itemCooldowns[key]
			if not (cd and not cd.hold and cd.start + cd.duration > w.now + 30) then
				w.itemCooldowns[key] = { start = w.now, duration = 30 }
			end
		end
	end
	-- Drops the cursor's item on inventory slot `slot`.
	local function DropOn(slot)
		local held = w.cursorItem
		if held.inv == slot then
			w.cursorItem = nil -- back where it was
			return
		end
		if Refused(held.id, slot) then
			return -- it stays on the cursor
		end
		local worn = w.equipped[slot]
		if held.bag then
			local entry = w.containers[held.bag][held.slot]
			assert(not (ITEMS[held.id].bind == 2 and not entry.bound), "a bind-on-equip item dropped on a slot")
			w.containers[held.bag][held.slot] = worn and { id = worn, bound = true } or nil
			w.equipped[slot] = held.id
			w.cursorItem = nil
			EquipCooldown(held.id)
			w:Fire("PLAYER_EQUIPMENT_CHANGED", slot, true)
			w:Fire("BAG_UPDATE_DELAYED")
		else
			w.equipped[held.inv], w.equipped[slot] = worn, held.id
			w.cursorItem = nil
			EquipCooldown(held.id)
			if worn then
				EquipCooldown(worn)
			end
			w:Fire("PLAYER_EQUIPMENT_CHANGED", held.inv, worn ~= nil)
			w:Fire("PLAYER_EQUIPMENT_CHANGED", slot, true)
		end
		w:Fire("BAG_UPDATE_COOLDOWN")
	end
	self.DropOnSlot = function(_, slot)
		DropOn(slot)
	end
	env.GetCursorInfo = function()
		local held = w.cursorItem
		if held then
			return "item", held.id, Link(held.id)
		end
		return nil
	end
	env.CursorHasItem = function()
		return w.cursorItem ~= nil
	end
	env.ClearCursor = function()
		w.cursorItem = nil
	end
	env.PickupInventoryItem = function(slot)
		if w.cursorItem then
			DropOn(slot)
			return
		end
		local id = w.equipped[slot]
		if id then
			w.cursorItem = { id = id, inv = slot }
		end
	end
	env.C_Container.PickupContainerItem = function(bag, slot)
		local held = w.cursorItem
		if held then
			assert(held.bag == bag and held.slot == slot, "only putting an item back is modelled")
			w.cursorItem = nil
			return
		end
		local entry = (w.containers[bag] or {})[slot]
		if entry then
			w.cursorItem = { id = entry.id, bag = bag, slot = slot }
		end
	end
	env.C_Container.GetContainerNumSlots = function(bag)
		return w.bagSizes[bag] or 0
	end
	env.C_Container.GetContainerItemID = function(bag, slot)
		local entry = (w.containers[bag] or {})[slot]
		return entry and entry.id or nil
	end
	env.C_Container.GetContainerItemInfo = function(bag, slot)
		local entry = (w.containers[bag] or {})[slot]
		if not entry then
			return nil
		end
		local item = ITEMS[entry.id] or {}
		local held = w.cursorItem
		return {
			itemID = entry.id,
			iconFileID = 100000 + entry.id,
			hyperlink = Link(entry.id),
			isBound = entry.bound == true,
			isLocked = entry.locked == true or (held ~= nil and held.bag == bag and held.slot == slot),
			stackCount = 1,
			quality = item.quality or 3,
			itemName = item.name,
		}
	end
	env.GetInventoryItemCooldown = function(unit, slot)
		assert(unit == "player", "only the player's gear is modelled")
		local id = w.equipped[slot]
		if not id then
			return 0, 0, 0
		end
		return env.C_Container.GetItemCooldown(id)
	end
	env.GetInventoryItemTexture = function(unit, slot)
		assert(unit == "player", "only the player's gear is modelled")
		local id = w.equipped[slot]
		return id and 100000 + id or nil
	end
	-- w.equippedLinks[slot]: the link the game gives for that slot's item instead (an enchant, a suffix...).
	env.GetInventoryItemLink = function(unit, slot)
		assert(unit == "player", "only the player's gear is modelled")
		local id = w.equipped[slot]
		return id and (w.equippedLinks and w.equippedLinks[slot] or Link(id)) or nil
	end
	env.IsInventoryItemLocked = function(slot)
		local held = w.cursorItem
		return w.lockedSlots[slot] == true or (held ~= nil and held.inv == slot)
	end
	local itemInfo = env.C_Item.GetItemInfo
	env.C_Item.GetItemInfo = function(item)
		local id = type(item) == "number" and item or tonumber(tostring(item):match("item:(%d+)"))
		local entry = id and ITEMS[id]
		if entry and entry.equip and not w.itemInfo[id] then
			if not w.itemCache[id] then
				return nil
			end
			-- name, link, quality, level, min level, type, subtype, stack, equip location, icon,
			-- sell price, class, subclass, bind type
			return entry.name,
				Link(id),
				entry.quality or 3,
				entry.level or 60,
				50,
				"Armor",
				"Miscellaneous",
				1,
				entry.equip,
				100000 + id,
				1000,
				4,
				0,
				entry.bind or 1
		end
		return itemInfo(item)
	end
	env.C_Item.EquipItemByName = function(item, slot)
		local id = type(item) == "number" and item or tonumber(tostring(item):match("item:(%d+)"))
		for bag, slots in pairs(w.containers) do
			for index, entry in pairs(slots) do
				if entry.id == id then
					if Refused(id, slot) then
						return
					end
					if ITEMS[id].bind == 2 and not entry.bound then
						table.insert(w.bindPrompts, { id = id, slot = slot, bag = bag, bagSlot = index })
						w:Fire("EQUIP_BIND_CONFIRM", slot)
						return
					end
					w.cursorItem = { id = id, bag = bag, slot = index }
					DropOn(slot)
					w.cursorItem = nil
					return
				end
			end
		end
	end
	env.C_PaperDollInfo = {
		GetInventorySlotInfo = function(name)
			local slots = { TRINKET0SLOT = 13, TRINKET1SLOT = 14 }
			return slots[name], "Interface\\PaperDoll\\UI-PaperDoll-Slot-Trinket", false
		end,
	}
	env.UnitCastingInfo = function(unit)
		return unit == "player" and w.casting or nil
	end
	env.UnitChannelInfo = function(unit)
		return unit == "player" and w.channeling or nil
	end
	env.SpellIsTargeting = function()
		return w.targeting == true
	end
	env.UnitIsDeadOrGhost = function(unit)
		assert(unit == "player", "only the player")
		return w.dead == true or w.ghost == true
	end
	env.UnitIsFeignDeath = function(unit)
		assert(unit == "player", "only the player")
		return w.feign == true
	end
	-- Totems: w.totems[index] = { start, duration, name }.
	env.MAX_TOTEMS = 4
	env.GetTotemInfo = function(index)
		local totem = w.totems[index]
		if totem then
			if w.totemsSecret then
				return SECRET, SECRET, SECRET, SECRET, SECRET
			end
			return true, totem.name or "Totem", totem.start, totem.duration, 0
		end
		return false, "", 0, 0, 0
	end
	env.NUM_BAG_SLOTS = 4
	-- Keys: w.bindings[command] = key; macros: w.macros[index] = { name, body }.
	env.GetBindingKey = function(command)
		return w.bindings[command]
	end
	env.GetBindingText = function(key)
		return key
	end
	env.GetMacroInfo = function(index)
		local macro = w.macros[index]
		if macro then
			return macro.name, 0, macro.body
		end
		return nil
	end
	local actionInfo = env.GetActionInfo
	env.GetActionInfo = function(slot)
		local action = w.actions[slot]
		if type(action) == "table" then
			return action[1], action[2], action[1]
		end
		return actionInfo(slot)
	end
	env.GameTooltip_SetDefaultAnchor = function(_, owner)
		table.insert(w.tooltip, { "SetDefaultAnchor", owner })
	end
	env.ChatFrameUtil.InsertLink = function(link)
		if w.chatWindow then
			table.insert(w.insertedLinks, link)
			return true
		end
		return false
	end
end

-- Puts item `id` in the first free slot of bag `bag` (0 unless given); `bound`: bound to you.
-- Returns the bag and the slot.
function World:PutInBag(id, bound, bag)
	bag = bag or 0
	self.containers[bag] = self.containers[bag] or {}
	for slot = 1, self.bagSizes[bag] or 0 do
		if not self.containers[bag][slot] then
			self.containers[bag][slot] = { id = id, bound = bound }
			self:Fire("BAG_UPDATE_DELAYED")
			return bag, slot
		end
	end
	error("bag full")
end

-- Where item `id` is in the bags: bag, slot (nil when it isn't).
function World:InBags(id)
	for bag, slots in pairs(self.containers) do
		for slot, entry in pairs(slots) do
			if entry.id == id then
				return bag, slot
			end
		end
	end
	return nil
end

-- Takes item `id` out of the bags (sold, banked).
function World:TakeFromBags(id)
	local bag, slot = self:InBags(id)
	assert(bag, "not in the bags")
	self.containers[bag][slot] = nil
	self:Fire("BAG_UPDATE_DELAYED")
end

-- Starts casting `name` (the player); w:StopCast ends it.
function World:StartCast(name)
	self.casting = name or "Frostbolt"
end

function World:StopCast()
	self.casting = nil
	self:Fire("UNIT_SPELLCAST_STOP", "player", "Cast-3-4372-0-1-116-0000000001", 116)
end

-- Answers the game's question about equipping an item that binds: Okay.
function World:ConfirmBind()
	local prompt = assert(table.remove(self.bindPrompts), "no bind question")
	local entry = self.containers[prompt.bag][prompt.bagSlot]
	entry.bound = true
	self.cursorItem = { id = prompt.id, bag = prompt.bag, slot = prompt.bagSlot }
	self:DropOnSlot(prompt.slot)
	self.cursorItem = nil
end

-- Binds key `key` to command `command` (nil unbinds).
function World:Bind(command, key)
	self.bindings[command] = key
	self:Fire("UPDATE_BINDINGS")
end

-- A totem in totem slot `index` for `duration` seconds from now (nil removes it).
function World:Totem(index, duration, name)
	self.totems[index] = duration and { start = self.now, duration = duration, name = name } or nil
end

------------------------------------------------------------------------------
-- The auction house's and the mailbox's events, and the minimap (Minimap, MinimapCluster).
function World:BuildMinimap()
	for _, event in ipairs({
		"AUCTION_HOUSE_SHOW",
		"AUCTION_HOUSE_CLOSED",
		"MAIL_SHOW",
		"MAIL_INBOX_UPDATE",
		"MAIL_CLOSED",
	}) do
		self.knownEvents[event] = true
	end
	local minimap = self:CreateFrame("Frame", "Minimap")
	minimap:SetSize(140, 140)
	self:CreateFrame("Frame", "MinimapCluster")
end

World.SECRET = SECRET
World.SECRET_VALUE = SECRET

------------------------------------------------------------------------------
-- Key bindings: the auto loot key (GetModifiedClick "AUTOLOOTTOGGLE", options.autoLootKey or Shift)
-- in w.modifiedClicks, and the console's SetCVar.
function World:BuildLoot()
	local env, w = self.env, self
	self.modifiedClicks = { AUTOLOOTTOGGLE = self.options.autoLootKey or "SHIFT" }
	env.GetModifiedClick = function(action)
		return w.modifiedClicks[action]
	end
	env.SetModifiedClick = function(action, key)
		w.modifiedClicks[action] = key
	end
	env.SetCVar = function(name, value)
		w.cvars[name] = value == "1" or value == 1 or value == true
	end
end

------------------------------------------------------------------------------
-- The guild window (Blizzard_Communities), with options.guild = the members in the roster's order:
-- { name, level, classID, race, zone, guildRank, memberNote, presence (1 online unless given), role,
-- lastOnlineDay... }, w.guild. Its member list has the game's rules: rows only for the members in
-- view (more when it is taller), made by whatever code lays it out; only the game's own code may
-- place, size, show or script it (anything else fails the test). A click on a row goes to
-- w.guild.clicks as "button name", with " (blocked)" when addon code had a hand in the row or the
-- click: the game then refuses rank changes and notes.
-- Its pages are the game's display modes: SetDisplayMode (the game's code only) shows a mode's parts and hides the
-- others, and UpdateCommunitiesTabs the tabs at the window's right (Info and the one below it for a guild).
-- options.guildLater: the window's addon loads with w:LoadGuildWindow().
--
-- The same members are what the game's roster functions give, without the window (GetGuildRosterInfo:
-- names with a realm; a member's guid is its own or made of its name). C_GuildInfo.GuildRoster asks the
-- server (w.guild.asked counts) and GUILD_ROSTER_UPDATE(false) follows; nothing is there before the
-- first with options.rosterLater. w.guild.events is the game's guild log, the oldest first: { kind, name,
-- other name, hours ago (or { years, months, days, hours }) }; QueryGuildEventLog asks for it
-- (w.guild.queries), and it can be read once GUILD_EVENT_LOG_UPDATE followed. w.afk: you are away.
local GUILD_CLASSES = { [1] = "WARRIOR", [4] = "ROGUE", [5] = "PRIEST", [8] = "MAGE", [9] = "WARLOCK", [11] = "DRUID" }

function World:BuildGuild()
	local env, w = self.env, self
	self.guild = {
		members = self.options.guild,
		name = "Lantern Watch",
		clubId = 77,
		selected = 77,
		clicks = {},
		messages = {},
		events = {},
		asked = 0,
		queries = 0,
	}
	self:BuildGuildRoster()
	env.C_Club = {
		GetGuildClubId = function()
			return w.guild.clubId
		end,
	}
	env.C_CreatureInfo = {
		GetClassInfo = function(id)
			local file = GUILD_CLASSES[id]
			return file and { classFile = file, className = file:sub(1, 1) .. file:sub(2):lower(), classID = id }
		end,
		GetRaceInfo = function(id)
			return id == 7 and { raceName = "Gnome" } or { raceName = "Human" }
		end,
	}
	env.CLASS_ICON_TCOORDS, env.RAID_CLASS_COLORS = {}, {}
	for index, file in pairs(GUILD_CLASSES) do
		local hex = CLASS_HEX[file]
		env.CLASS_ICON_TCOORDS[file] = { index / 100, index / 100 + 0.25, 0, 0.25 }
		env.RAID_CLASS_COLORS[file] = {
			r = tonumber(hex:sub(1, 2), 16) / 255,
			g = tonumber(hex:sub(3, 4), 16) / 255,
			b = tonumber(hex:sub(5, 6), 16) / 255,
		}
	end
	env.TimeUtil = {
		GetRecentTimeDate = function(year, month, day, hour)
			assert(type(year) == "number" and type(month) == "number", "numbers expected")
			return day > 0 and day .. " days" or hour .. " hr"
		end,
	}
	env.COMMUNITIES_PRESENCE_OFFLINE = "Offline"
	env.COMMUNITIES_PRESENCE_MOBILE_CHAT = "Mobile Chat"
	env.UIErrorsFrame = env.UIErrorsFrame or {}
	env.UIErrorsFrame.AddMessage = function(_, text)
		table.insert(w.guild.messages, text)
	end
	env.issecurevariable = function(frame, key)
		assert(key == "memberInfo", "only the rows' member info is modelled")
		if frame.clean then
			return true, nil
		end
		return false, "TimmyUI"
	end
	if not self.options.guildLater then
		self:LoadGuildWindow()
	end
end

function World:BuildGuildRoster()
	local env, w, guild = self.env, self, self.guild
	local here, log = not self.options.rosterLater, {}
	env.IsInGuild = function()
		return guild.clubId ~= nil
	end
	env.GetGuildInfo = function(unit)
		assert(unit == "player", "only yours is modelled")
		if guild.clubId then
			return guild.name, "Initiate", 4, nil
		end
	end
	env.GetNumGuildMembers = function()
		if not (here and guild.clubId) then
			return 0, 0, 0
		end
		local online = 0
		for _, member in ipairs(guild.members) do
			online = online + (member.presence ~= 3 and 1 or 0)
		end
		return #guild.members, online, online
	end
	env.GetGuildRosterInfo = function(index)
		local m = here and guild.members[index]
		if not m then
			return nil
		end
		local name = w.chatLockdown and SECRET or m.name and m.name .. "-Forever12"
		local file = GUILD_CLASSES[m.classID]
		local guid = m.guid or m.name and "Player-" .. m.name:gsub(" ", "")
		return name,
			m.guildRank,
			4,
			m.level,
			file,
			m.zone,
			m.memberNote or "",
			"officers only",
			m.presence ~= 3,
			0,
			file,
			0,
			0,
			false,
			false,
			4,
			guid
	end
	env.C_GuildInfo = {
		GuildRoster = function()
			guild.asked = guild.asked + 1
			env.C_Timer.After(0.3, function()
				here = true
				w:Fire("GUILD_ROSTER_UPDATE", false)
			end)
		end,
	}
	env.QueryGuildEventLog = function()
		guild.queries = guild.queries + 1
		env.C_Timer.After(0.3, function()
			log = guild.events
			w:Fire("GUILD_EVENT_LOG_UPDATE")
		end)
	end
	env.GetNumGuildEvents = function()
		return #log
	end
	env.GetGuildEventInfo = function(index)
		local kind, one, two, ago = unpack(log[index], 1, 4)
		local years, months, days, hours = 0, 0, 0, ago
		if type(ago) == "table" then
			years, months, days, hours = unpack(ago)
		end
		return kind, one, two, "Initiate", years, months, days, hours
	end
	env.Ambiguate = function(name, context)
		assert(context == "guild", "as guild chat has it")
		return (name:gsub("%-.*$", ""))
	end
	env.UnitIsAFK = function(unit)
		assert(unit == "player")
		return w.afk == true
	end
end

-- Runs fn as the game's own code.
function World:AsGame(fn, ...)
	local before = self.secureExecution
	self.secureExecution = true
	local results = { fn(...) }
	self.secureExecution = before
	return unpack(results)
end

local GUILD_ROW = 20
-- What only the game's code may call on its member list.
local GUILD_GUARDED = {
	"SetPoint",
	"ClearAllPoints",
	"SetAllPoints",
	"SetSize",
	"SetWidth",
	"SetHeight",
	"SetScale",
	"SetParent",
	"SetFrameLevel",
	"SetShown",
	"Show",
	"Hide",
	"SetScript",
	"HookScript",
	"SetAttribute",
}

function World:LoadGuildWindow()
	local env, w, guild = self.env, self, self.guild
	local frame = self:CreateFrame("Frame", "CommunitiesFrame")
	env.CommunitiesFrame = frame
	frame:SetSize(814, 426)
	frame:Hide()
	function frame.GetSelectedClubId()
		return guild.selected
	end
	frame.GuildMemberListDropdown = self:CreateFrame("Button", nil, frame)
	frame.GuildMemberListDropdown:Hide()
	frame.CommunitiesList = self:CreateFrame("Frame", nil, frame)
	local list = self:CreateFrame("Frame", nil, frame)
	frame.MemberList = list
	list:SetSize(592, 315)
	list:SetFrameLevel(3)
	list:Hide()
	list.showOfflinePlayers, list.expandedDisplay = true, false
	list.ScrollBar = self:CreateFrame("Frame", nil, list)
	list.InsetFrame = self:CreateFrame("Frame", nil, list)
	list.InsetFrame:SetFrameLevel(100)
	-- Show Offline Members.
	local offline = self:CreateFrame("CheckButton", nil, list)
	list.ShowOfflineButton = offline
	offline:SetSize(32, 32)
	offline:SetPoint("BOTTOMLEFT", list, "TOPLEFT", 0, 26)
	offline:SetChecked(true)
	offline:SetScript("OnClick", function(button)
		assert(w.secureExecution, "Show Offline Members pressed by addon code")
		list.showOfflinePlayers = button:GetChecked()
		list:UpdateMemberList()
	end)

	-- The scrolling part: w.guild.top is the first member in view; w.guild.most, the most rows it had.
	local box = self:CreateFrame("Frame", nil, list)
	list.ScrollBox = box
	local data, frames, pool, dirty = {}, {}, {}, false
	guild.top, guild.most = 1, 0
	box.points = { { "TOPLEFT", list, "TOPLEFT", 0, 0 }, { "BOTTOMRIGHT", list, "BOTTOMRIGHT", 0, 0 } }
	local function Height()
		return list.h - box.points[2][5]
	end
	local function Row()
		local row = table.remove(pool) or w:CreateFrame("Button", nil, box)
		row.clean = w.secureExecution == true
		row:SetScript("OnClick", function(r, button)
			local clean = w.secureExecution and r.clean
			table.insert(guild.clicks, button .. " " .. r.memberInfo.name .. (clean and "" or " (blocked)"))
		end)
		return row
	end
	local function Layout()
		dirty = false
		while #frames > 0 do
			table.insert(pool, table.remove(frames))
		end
		local room = math.ceil(Height() / GUILD_ROW)
		local top = room >= #data and 1 or guild.top
		for index = top, math.min(#data, top + room - 1) do
			local row = Row()
			row.memberInfo = data[index]
			frames[#frames + 1] = row
		end
		guild.most = math.max(guild.most, #frames)
	end
	function box.SetPoint(_, point, relative, relativePoint, x, y)
		relative = relative == "$parent" and list or relative
		assert(point == "BOTTOMRIGHT" and relative == list and relativePoint == point, "another corner moved")
		box.points[2] = { point, relative, relativePoint, x, y }
		dirty = true
	end
	function box.GetHeight()
		if dirty then
			Layout() -- the game tells its list about its new size as it is measured
		end
		return Height()
	end
	function box.ForEachFrame(_, fn)
		for _, row in ipairs(frames) do
			local result = fn(row, { memberInfo = row.memberInfo })
			if result then
				return result
			end
		end
		return nil
	end
	function box.GetDataProviderSize()
		return #data
	end
	function box.GetScrollPercentage()
		return (guild.top - 1) / #data
	end

	function list.RefreshListDisplay(l)
		w:AsGame(function()
			data = l.sortedMemberList
			Layout()
		end)
	end
	function list.UpdateMemberList(l)
		l.allMemberList, l.sortedMemberList = {}, {}
		for index, member in ipairs(guild.members) do
			local info = { memberId = index, presence = 1, role = 4, isSelf = false }
			for key, value in pairs(member) do
				info[key] = value
			end
			info = setmetatable({}, {
				__index = info,
				__newindex = function()
					error("the game's member info changed by addon code", 2)
				end,
			})
			l.allMemberList[index] = info
			if info.presence ~= 3 or l.showOfflinePlayers or not l.expandedDisplay then
				table.insert(l.sortedMemberList, info)
			end
		end
		l:RefreshListDisplay()
	end
	function list.SetExpandedDisplay(l, expanded)
		w:AsGame(function()
			l.expandedDisplay = expanded
			l:UpdateMemberList()
		end)
	end
	local guards = { list, box, list.ScrollBar, offline }
	self:BuildGuildPages(frame, guards)
	for _, guarded in ipairs(guards) do
		for _, method in ipairs(GUILD_GUARDED) do
			local original = guarded[method]
			guarded[method] = function(...)
				assert(w.secureExecution, method .. " on the game's guild window by addon code")
				return original(...)
			end
		end
	end
	if self.options.guildLater then
		self:Fire("ADDON_LOADED", "Blizzard_Communities")
	end
end

-- The window's pages and its tabs; those only the game may touch go into `guards`.
function World:BuildGuildPages(frame, guards)
	local w, guild = self, self.guild
	local modes = {
		CHAT = { "CommunitiesList", "MemberList", "Chat", "ChatEditBox", "CommunitiesControlFrame" },
		ROSTER = { "CommunitiesList", "MemberList", "CommunitiesControlFrame" },
		GUILD_APPLICANT_LIST = { "CommunitiesList", "ApplicantList", "CommunitiesControlFrame" },
		GUILD_INFO = { "CommunitiesList", "GuildDetailsFrame", "GuildLogButton", "CommunitiesControlFrame" },
		GUILD_PREFERRED_PLAY_SETTINGS = {
			"CommunitiesList",
			"GuildPreferredPlaySettingsFrame",
			"CommunitiesControlFrame",
		},
		MINIMIZED = { "Chat", "ChatEditBox" },
	}
	self.env.COMMUNITIES_FRAME_DISPLAY_MODES = modes
	local parts = {}
	for _, mode in pairs(modes) do
		for _, name in ipairs(mode) do
			if not frame[name] then
				frame[name] = self:CreateFrame("Frame", nil, frame)
				frame[name]:Hide()
				guards[#guards + 1] = frame[name]
			end
			parts[name] = frame[name]
		end
	end
	local tabs, above = {}, nil
	for _, tab in ipairs({
		{ "ChatTab", modes.CHAT },
		{ "RosterTab", modes.ROSTER },
		{ "GuildInfoTab", modes.GUILD_INFO },
		{ "GuildPreferredPlaySettingsTab", modes.GUILD_PREFERRED_PLAY_SETTINGS },
	}) do
		local button = self:CreateFrame("CheckButton", nil, frame, "RightSideTabTemplate")
		frame[tab[1]], button.displayMode, tabs[#tabs + 1] = button, tab[2], button
		button:SetFrameLevel(510)
		if above then
			button:SetPoint("TOPLEFT", above, "BOTTOMLEFT", 0, -20)
		else
			button:SetPoint("TOPLEFT", frame, "TOPRIGHT", 0, -36)
		end
		button:SetScript("OnClick", function(each)
			each:SetChecked(true)
			frame:SetDisplayMode(each.displayMode)
		end)
		button:Hide()
		above = button
		if tab[1] ~= "GuildPreferredPlaySettingsTab" then -- that one may be moved
			guards[#guards + 1] = button
		end
	end
	function frame.GetDisplayMode(f)
		return f.displayMode
	end
	function frame.IsShowingApplicantList(f)
		return f.displayMode == modes.GUILD_APPLICANT_LIST
	end
	function frame.UpdateCommunitiesTabs(f)
		local full = f.displayMode ~= nil and f.displayMode ~= modes.MINIMIZED
		for _, tab in ipairs(tabs) do
			local forGuild = tab == f.GuildInfoTab or tab == f.GuildPreferredPlaySettingsTab
			tab:SetShown(full and (not forGuild or (guild.selected ~= nil and guild.selected == guild.clubId)))
			tab:SetChecked(tab.displayMode == f.displayMode or (tab == f.RosterTab and f:IsShowingApplicantList()))
		end
	end
	local function Members(f)
		if f.MemberList:IsShown() then
			f.MemberList:SetExpandedDisplay(f.displayMode == modes.ROSTER)
		end
	end
	function frame.SetDisplayMode(f, mode)
		assert(w.secureExecution, "the guild window's page switched by addon code")
		if f.displayMode == mode then
			return
		end
		f.displayMode = mode
		for name, part in pairs(parts) do
			local shown = false
			for _, each in ipairs(mode) do
				shown = shown or each == name
			end
			part:SetShown(shown)
		end
		Members(f)
		f:UpdateCommunitiesTabs()
	end
	frame:SetScript("OnShow", function(f)
		Members(f)
		f:UpdateCommunitiesTabs()
	end)
end

local GUILD_PAGES = {
	roster = "ROSTER",
	chat = "CHAT",
	info = "GUILD_INFO",
	applicants = "GUILD_APPLICANT_LIST",
	minimized = "MINIMIZED",
}

-- The guild window opens on its roster, or another page ("chat": the members beside it; "info" and
-- "applicants": no member list; "minimized": the chat alone), or goes (nil).
function World:GuildTab(tab)
	local frame = self.env.CommunitiesFrame
	self:AsGame(function()
		frame:SetShown(tab ~= nil)
		if tab then
			frame:SetDisplayMode(self.env.COMMUNITIES_FRAME_DISPLAY_MODES[GUILD_PAGES[tab]])
		end
	end)
end

-- The player clicks one of the window's tabs ("RosterTab", "GuildInfoTab"...).
function World:ClickGuildTab(name)
	local tab = self.env.CommunitiesFrame[name]
	assert(tab:IsVisible(), name .. " isn't there")
	self:AsGame(tab.Click, tab, "LeftButton")
end

-- The player ticks Show Offline Members, or unticks it.
function World:ShowOffline(shown)
	local button = self.env.CommunitiesFrame.MemberList.ShowOfflineButton
	if button:GetChecked() ~= shown then
		self:AsGame(button.Click, button, "LeftButton")
	end
end

-- The roster changed (the server said so, or the player picked an order).
function World:GuildUpdate()
	self:AsGame(self.env.CommunitiesFrame.MemberList.UpdateMemberList, self.env.CommunitiesFrame.MemberList)
end

------------------------------------------------------------------------------
-- The loot council (LootCouncil/): master loot, a loot window's items, addon messages (between test
-- clients linked into one group: World.LinkClients), a trade window, the trade time on bag tooltips.

local ADDON_RESULT = {
	Success = 0,
	InvalidPrefix = 1,
	InvalidMessage = 2,
	AddonMessageThrottle = 3,
	InvalidChatType = 4,
	NotInGroup = 5,
	TargetRequired = 6,
	InvalidChannel = 7,
	ChannelThrottle = 8,
	GeneralError = 9,
	NotInGuild = 10,
	AddOnMessageLockdown = 11,
	TargetOffline = 12,
}
World.ADDON_RESULT = ADDON_RESULT
local TRADE_LINE = 36 -- Enum.TooltipDataLineType.TradeTimeRemaining

-- "1 hour 45 min", as the game writes a trade time.
local function TradeTimeText(seconds)
	local hours, minutes = math.floor(seconds / 3600), math.floor(seconds % 3600 / 60)
	if hours > 0 then
		return ("%d %s %d min"):format(hours, hours == 1 and "hour" or "hours", minutes)
	elseif minutes > 0 then
		return ("%d min"):format(minutes)
	end
	return ("%d sec"):format(math.floor(seconds))
end

-- Master loot: w.lootMethod = { method (Enum.LootMethod), ml = the master looter's GUID } (w:SetMasterLoot),
-- its threshold w.lootThreshold (2 unless set); w.leader, the group leader's GUID, and w.assistants.
-- The loot window (w:OpenLoot): w.lootSlots, w.lootQuality and w.lootSources (the corpse's GUID,
-- unless w.noLootSources) by slot.
-- Addon messages: w.addonSent = { { prefix, text, channel, at } } that this client sent. The game's
-- allowance, 10 at once then one a second (AddonMessageThrottle past it); w.addonLockdown: refused
-- with AddOnMessageLockdown (a boss fight); w.addonResult: that answer to every message instead.
-- A message over 255 letters is an addon error.
-- Trade (w:OpenTrade, w:PutInTrade as the player does, w:FinishTrade): w.trade = { partner (GUID), items =
-- { { id, bag, slot } ... } }. An addon putting something in the trade window is an addon error.
-- Bag tooltips (C_TooltipInfo.GetBagItem): an item put in the bags with a trade time
-- (w:AddBagItem) tells what is left of it.
function World:BuildLootCouncil()
	local env, w = self.env, self
	-- WoW Forever's region-wide names, a first name and a surname (options.regional).
	if self.options.regional then
		env.RegionalUniqueNamesEnabled = function()
			return true
		end
	end
	env.Enum.SendAddonMessageResult = copy(ADDON_RESULT)
	env.Enum.LootMethod =
		{ Freeforall = 0, Roundrobin = 1, Masterlooter = 2, Group = 3, Needbeforegreed = 4, Personal = 5 }
	env.Enum.LootSlotType = { None = 0, Item = 1, Money = 2, Currency = 3 }
	env.Enum.TooltipDataLineType = { None = 0, TradeTimeRemaining = TRADE_LINE }
	self.lootMethod, self.lootThreshold = { method = 3 }, 2
	env.C_PartyInfo = {
		GetLootMethod = function()
			local method, ml = w.lootMethod.method, w.lootMethod.ml
			if method ~= 2 or w.group == "none" then
				return method, nil, nil
			end
			if ml == w.playerGUID then
				return method, 0, w.group == "raid" and 1 or nil
			end
			for index, member in ipairs(w.members) do
				if member.guid == ml then
					if w.group == "raid" then
						return method, nil, index + 1
					end
					return method, index, nil
				end
			end
			return method, nil, nil
		end,
		-- The group's leader only, as the game's Loot Method menu: master loot to the member (or the player)
		-- named as that menu names them ("First Surname" on Forever), on every client of the bus. Each call
		-- is kept in w.lootMethodCalls ({ method, name }); w.lootMethodRefused: the game says no.
		SetLootMethod = function(method, name)
			w.lootMethodCalls = w.lootMethodCalls or {}
			w.lootMethodCalls[#w.lootMethodCalls + 1] = { method = method, name = name }
			if w.lootMethodRefused or w.group == "none" or w.leader ~= w.playerGUID then
				return false
			end
			-- As the game names a group member: "First Surname" with Forever's names, else "Name-Realm" (the
			-- harness's surname standing for a realm) or "Name".
			local regional = env.RegionalUniqueNamesEnabled and env.RegionalUniqueNamesEnabled()
			local guid
			local function Named(first, surname, id)
				local full = first
				if surname and surname ~= "" then
					full = first .. (regional and " " or "-") .. surname
				end
				if name == full then
					guid = id
				end
			end
			Named(w.playerName, w.options.surname, w.playerGUID)
			for _, member in ipairs(w.members) do
				Named(member.name, member.surname, member.guid)
			end
			if method == 2 and not guid then
				return false
			end
			local ml = method == 2 and guid or nil
			if w.bus then
				w.bus:SetMasterLoot(ml, w.lootThreshold)
			else
				w:SetMasterLoot(ml, w.lootThreshold)
			end
			return true
		end,
	}
	-- "Everyone is an assistant" (the raid's option): w.everyoneAssistant.
	env.IsEveryoneAssistant = function()
		return w.group == "raid" and w.everyoneAssistant == true
	end
	env.GetLootThreshold = function()
		return w.lootThreshold
	end
	-- The zone you are in: w.zoneText, else the instance's name (w:Zone), else Elwynn Forest.
	env.GetRealZoneText = function()
		return w.zoneText or (w.instance and w.instance.name) or "Elwynn Forest"
	end
	env.UnitIsGroupLeader = function(unit)
		local guid = env.UnitGUID(unit)
		return w.group ~= "none" and guid ~= nil and guid == w.leader
	end
	-- The raid's assistants: w.assistants = { [GUID] = true } (bus:SetAssistants).
	self.assistants = {}
	env.UnitIsGroupAssistant = function(unit)
		local guid = env.UnitGUID(unit)
		return w.group == "raid" and guid ~= nil and w.assistants[guid] == true
	end
	-- The loot window.
	self.lootQuality, self.lootSources = {}, {}
	env.GetNumLootItems = function()
		local count = 0
		for slot in pairs(w.lootSlots) do
			count = math.max(count, slot)
		end
		return count
	end
	env.GetLootSlotType = function(slot)
		return w.lootSlots[slot] and 1 or 0
	end
	-- What corpses have for you: w.corpses = { [GUID] = true or false } (World:Corpse), w.corpseNames their names;
	-- one that isn't there is out of the game's sight: CanLootUnit gives nothing. options.noCorpses: a client
	-- without either.
	self.corpses, self.corpseNames = {}, {}
	if not self.options.noCorpses then
		env.CanLootUnit = function(guid)
			local has = w.corpses[guid]
			if has == nil then
				return
			end
			return has, has
		end
		env.UnitNameFromGUID = function(guid)
			return w.corpseNames[guid] or "", ""
		end
	end
	env.GetLootSourceInfo = function(slot)
		local source = not w.noLootSources and w.lootSources[slot]
		if source then
			return source, 1
		end
		return nil
	end
	-- Addon messages.
	self.addonSent, self.addonPrefixes = {}, {}
	self.addonTokens, self.addonFilled = 10, self.now
	env.C_ChatInfo.RegisterAddonMessagePrefix = function(prefix)
		assert(type(prefix) == "string" and #prefix <= 16, "a prefix of 16 letters at most")
		w.addonPrefixes[prefix] = true
		return true
	end
	env.C_ChatInfo.SendAddonMessage = function(prefix, text, channel)
		if type(text) ~= "string" or #text > 255 or text:find("\0", 1, true) then
			table.insert(w.errors, "bad addon message: " .. tostring(text))
			return ADDON_RESULT.InvalidMessage
		end
		if w.addonResult then
			return w.addonResult
		elseif w.addonLockdown then
			return ADDON_RESULT.AddOnMessageLockdown
		elseif channel == "GUILD" then
			if not (env.IsInGuild and env.IsInGuild()) then
				return ADDON_RESULT.NotInGuild
			end
		elseif w.group == "none" then
			return ADDON_RESULT.NotInGroup
		elseif channel ~= (w.group == "raid" and "RAID" or "PARTY") then
			return ADDON_RESULT.InvalidChatType
		end
		w.addonTokens = math.min(10, w.addonTokens + (w.now - w.addonFilled))
		w.addonFilled = w.now
		if w.addonTokens < 1 then
			w.addonThrottled = (w.addonThrottled or 0) + 1
			return ADDON_RESULT.AddonMessageThrottle
		end
		w.addonTokens = w.addonTokens - 1
		table.insert(w.addonSent, { prefix = prefix, text = text, channel = channel, at = w.now })
		if w.bus then
			table.insert(w.bus.pending, { from = w, prefix = prefix, text = text, channel = channel })
		end
		return ADDON_RESULT.Success
	end
	-- Trade.
	local unitGUID = env.UnitGUID
	env.UnitGUID = function(unit)
		if unit == "NPC" then
			return w.trade and w.trade.partner or nil
		end
		return unitGUID(unit)
	end
	env.ClickTradeButton = function()
		table.insert(w.errors, "an addon used the trade window")
	end
	-- Bag tooltips.
	env.C_TooltipInfo = {
		GetBagItem = function(bag, slot)
			local entry = (w.containers[bag] or {})[slot]
			if not entry then
				return nil
			end
			local lines = { { type = 0, leftText = (ITEMS[entry.id] or {}).name or "?" } }
			local left = entry.tradeUntil and entry.tradeUntil - w.now
			if left and left > 0 then
				lines[#lines + 1] = {
					type = TRADE_LINE,
					leftText = ("You may trade this item with players that were also eligible to loot this item for the next %s."):format(
						TradeTimeText(left)
					),
				}
			end
			return { lines = lines }
		end,
	}
end

-- Master loot to the group member (or the player) with GUID `guid`, at threshold `threshold` (4, epic,
-- unless given); nil `guid`: group loot.
function World:SetMasterLoot(guid, threshold)
	self.lootMethod = guid and { method = 2, ml = guid } or { method = 3 }
	self.lootThreshold = threshold or 4
	self:Fire("PARTY_LOOT_METHOD_CHANGED")
end

-- Corpse `guid` has something for you now (`has`), or nothing any more.
function World:Corpse(guid, has)
	self.corpses[guid] = has
	self:Fire("UNIT_LOOT", guid, has)
end

-- A boss fight ends, won unless `lost`; `creatures`: its boss units, { { creature ID, name } ... }.
function World:EndFight(id, name, creatures, lost)
	local units = {}
	for index, creature in ipairs(creatures or {}) do
		units[index] =
			{ creatureID = creature[1], creatureName = creature[2], remainingHealthPercent = lost and 50 or 0 }
	end
	self:Fire("ENCOUNTER_END", id, name, 1, 5, lost and 0 or 1, units)
end

-- You take what is in slot `slot` of the open loot window.
function World:TakeLoot(slot)
	self.lootSlots[slot] = nil
	self:Fire("LOOT_SLOT_CLEARED", slot)
end

-- The loot window opens on `items` = { id or { id, source = the corpse's GUID, quality, locked (yours to roll for,
-- or the master looter's to give) } ... }.
function World:OpenLoot(items)
	self.lootSlots, self.lootQuality, self.lootSources, self.lootLocked = {}, {}, {}, {}
	for slot, item in ipairs(items) do
		local id = type(item) == "table" and item[1] or item
		local entry = ITEMS[id] or {}
		self.lootSlots[slot] = self:ItemLinkOf(id)
		self.lootQuality[slot] = type(item) == "table" and item.quality or entry.quality or 2
		self.lootSources[slot] = type(item) == "table" and item.source or nil
		self.lootLocked[slot] = type(item) == "table" and item.locked or nil
	end
	self.lootOpen = true
	self:Fire("LOOT_OPENED", false, false)
end

-- Item `id` in bag 0's first free slot; with `tradeSeconds`, tradeable that long. Returns the slot.
function World:AddBagItem(id, tradeSeconds)
	local bag = self.containers[0]
	for slot = 1, self.bagSizes[0] do
		if not bag[slot] then
			bag[slot] = { id = id, tradeUntil = tradeSeconds and self.now + tradeSeconds or nil }
			self:Fire("BAG_UPDATE_DELAYED")
			return slot
		end
	end
	error("bag 0 is full")
end

-- A trade window opens with the player of GUID `partner`.
function World:OpenTrade(partner)
	self.trade = { partner = partner, items = {} }
	self:Fire("TRADE_SHOW")
end

-- You put item `id` from your bags in the open trade window.
function World:PutInTrade(id)
	local items = assert(self.trade, "no trade window open").items
	for bag, slots in pairs(self.containers) do
		for slot, item in pairs(slots) do
			local there = false
			for _, put in ipairs(items) do
				there = there or put.bag == bag and put.slot == slot
			end
			if item.id == id and not there then
				items[#items + 1] = { id = id, bag = bag, slot = slot }
				return
			end
		end
	end
	error("no item " .. id .. " in your bags")
end

-- The trade window closes: `accepted`, the items in it leave your bags.
function World:FinishTrade(accepted)
	local trade = assert(self.trade, "no trade window open")
	self.trade = nil
	if accepted then
		for _, item in pairs(trade.items) do
			self.containers[item.bag][item.slot] = nil
		end
		self:Fire("BAG_UPDATE_DELAYED")
	end
	self:Fire("TRADE_CLOSED")
end

-- Test clients in one group: what one sends over the addon channel reaches them all (itself too,
-- as the game echoes it), in order, as the bus delivers it (bus:Flush, or bus:Advance).
local Bus = {}
Bus.__index = Bus

--- Puts test clients `worlds` in a group of `kind` ("raid" unless "party"; "none": in no group, as guildmates
--- with options.guild) with `others` ({ name, class, surname } ...: members without the addon; one GUID each on
--- every client). Each sees the rest as its members. Returns the bus: { worlds, others (with their GUIDs),
--- pending, kind }. Link clients before they load the addon to have them in the group from the start (a /reload).
function World.LinkClients(worlds, kind, others)
	local bus = setmetatable({ worlds = worlds, pending = {}, others = {}, kind = kind or "raid" }, Bus)
	for _, other in ipairs(others or {}) do
		local member = copy(other)
		nextInstance = nextInstance + 1
		member.guid = member.guid or ("Player-4372-%08d"):format(nextInstance)
		bus.others[#bus.others + 1] = member
	end
	bus:Relink()
	return bus
end

-- Every client's members again, from the bus's clients and others (GROUP_ROSTER_UPDATE on each);
-- the master looter and the leader set on the bus (bus:SetMasterLoot, bus:SetLeader) on them all.
function Bus:Relink()
	for _, w in ipairs(self.worlds) do
		local members = {}
		for _, other in ipairs(self.worlds) do
			if other ~= w then
				members[#members + 1] = {
					name = other.playerName,
					surname = other.options.surname,
					class = other.class,
					guid = other.playerGUID,
				}
			end
		end
		for _, other in ipairs(self.others) do
			members[#members + 1] = copy(other)
		end
		w.bus = self
		w.leader = self.leader
		w.assistants = self.assistants or {}
		if self.masterLoot then
			w.lootMethod = self.masterLoot.guid and { method = 2, ml = self.masterLoot.guid } or { method = 3 }
			w.lootThreshold = self.masterLoot.threshold
		end
		for _, member in ipairs(members) do
			w.players[member.guid] = { name = member.name, class = member.class }
		end
		w:SetGroup(self.kind, self.kind ~= "none" and members or {})
	end
end

-- Client `w` takes the place of client `index` (a /reload: the same character) or (no index) joins.
-- Its clock goes to the others'.
function Bus:Join(w, index)
	local old = index and self.worlds[index]
	if old then
		old.bus = nil
		self.retired = self.retired or {}
		self.retired[#self.retired + 1] = old
	end
	w.now = (old or self.worlds[1]).now
	self.worlds[index or #self.worlds + 1] = w
	self:Relink()
end

-- Master loot to `guid` at `threshold` (4 unless given) on every client; nil `guid`: group loot.
function Bus:SetMasterLoot(guid, threshold)
	self.masterLoot = { guid = guid, threshold = threshold or 4 }
	for _, w in ipairs(self.worlds) do
		w:SetMasterLoot(guid, threshold)
	end
end

-- The group's leader, `guid`, on every client (PARTY_LEADER_CHANGED).
function Bus:SetLeader(guid)
	self.leader = guid
	for _, w in ipairs(self.worlds) do
		w.leader = guid
		w:Fire("PARTY_LEADER_CHANGED")
	end
end

-- The raid's assistants on every client, `guids`.
function Bus:SetAssistants(guids)
	self.assistants = {}
	for _, guid in ipairs(guids) do
		self.assistants[guid] = true
	end
	for _, w in ipairs(self.worlds) do
		w.assistants = self.assistants
		w:Fire("GROUP_ROSTER_UPDATE")
	end
end

-- Delivers what was sent, in order, and what that brings on, until nothing is left. Returns how many.
function Bus:Flush()
	local count = 0
	while #self.pending > 0 do
		count = count + 1
		assert(count < 20000, "addon messages never stop")
		local message = table.remove(self.pending, 1)
		local sender = message.from.playerName .. "-Forever12"
		for _, w in ipairs(self.worlds) do
			-- A guild's messages reach those in one (options.guild: the bus's clients share it), a group's its members.
			local reached = message.channel == "GUILD" and w.guild ~= nil and w.guild.clubId ~= nil
				or message.channel ~= "GUILD" and w.group ~= "none"
			if reached and w.addonPrefixes[message.prefix] then
				w:Fire(
					"CHAT_MSG_ADDON",
					message.prefix,
					message.text,
					message.channel,
					sender,
					w.playerName,
					0,
					0,
					"",
					0
				)
			end
		end
	end
	return count
end

-- Moves every client's clock on `seconds` together, `step` at a time (0.05 s unless given), delivering
-- messages as they go.
function Bus:Advance(seconds, step)
	local done = 0
	while done < seconds - 1e-9 do
		local dt = math.min(step or 0.05, seconds - done)
		for _, w in ipairs(self.worlds) do
			w:Advance(dt)
		end
		self:Flush()
		done = done + dt
	end
	self:Flush()
end

-- Addon errors on any client this bus has had.
function Bus:Errors()
	local errors = {}
	for _, list in ipairs({ self.worlds, self.retired or {} }) do
		for _, w in ipairs(list) do
			for _, err in ipairs(w.errors) do
				errors[#errors + 1] = w.playerName .. ": " .. tostring(err)
			end
		end
	end
	return errors
end

return World
