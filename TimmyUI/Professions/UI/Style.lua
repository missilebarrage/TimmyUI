local _, timmyUI = ...
local ns = timmyUI.Craft

--- Fonts, textures and sizes shared by the UI, copied from the Professions window's own
--- look (fonts, atlases) so the list blends in. The fonts keep the game's sizes and outlines
--- but use TimmyUI's font (General > Font), following it when it changes.
---@class CraftStyle
local Style = ns.Style
local Database = ns.Database

Style.ATLAS = {
	selected = "Professions_Recipe_Active",
	hover = "Professions_Recipe_Hover",
	skillHigh = "Professions-Icon-Skill-High",
	skillMedium = "Professions-Icon-Skill-Medium",
	skillLow = "Professions-Icon-Skill-Low",
	dropdownArrow = "auctionhouse-ui-dropdown-arrow-down",
}

-- Category headers are Blizzard's own (25 px, 15 pt text), made smaller to suit the rows.
Style.CATEGORY_HEIGHT = { [16] = 18, [20] = 22 }
local HEADER_TEXT_SIZE = { [16] = 12, [20] = 13 }
local COLLAPSE_SCALE = { [16] = 0.7, [20] = 0.85 }
Style.LIST_HEADER_HEIGHT = 16
Style.LIST_INDENT = 10

local fonts = {}
local sized = {} -- font object -> { size, flags } it keeps under TimmyUI's font

--- Gives `font` TimmyUI's font at `size` and `flags`, and keeps it following that font. The
--- Professions part's own tests run without TimmyUI's core: there it takes the game's `path`.
local function Follow(font, path, size, flags)
	sized[font] = { size, flags }
	if timmyUI.Fonts then
		timmyUI.Fonts.Set(font, size, flags)
	elseif path then
		font:SetFont(path, size, flags or "")
	end
end

if timmyUI.On then
	timmyUI.On("SETTING_CHANGED", function(key)
		if key == "font" then
			for font, spec in pairs(sized) do
				timmyUI.Fonts.Set(font, spec[1], spec[2])
			end
		end
	end)
end

--- The list's row font: Blizzard's recipe font, one point smaller in compact rows.
---@return table
function Style.RowFont()
	local height = Database.Get("rowHeight")
	local font = fonts[height]
	if not font then
		font = CreateFont(height == 16 and "TimmyUICraftFontRow" or "TimmyUICraftFontRowNormal")
		font:CopyFontObject(GameFontHighlight_NoShadow)
		local path, size, flags = GameFontHighlight_NoShadow:GetFont()
		if size then
			Follow(font, path, height == 16 and size - 1 or size, flags)
		end
		fonts[height] = font
	end
	return font
end

--- The category headers' font: gold with a shadow like Blizzard's headers, but smaller.
---@return table
function Style.HeaderFont()
	local height = Database.Get("rowHeight")
	local key = "header" .. height
	local font = fonts[key]
	if not font then
		font = CreateFont(height == 16 and "TimmyUICraftFontHeader" or "TimmyUICraftFontHeaderNormal")
		font:CopyFontObject(GameFontNormal)
		local path, _, flags = GameFontNormal:GetFont()
		Follow(font, path, HEADER_TEXT_SIZE[height] or 12, flags)
		fonts[key] = font
	end
	return font
end

--- How much the headers' collapse (+/-) button is scaled down.
---@return number
function Style.CollapseScale()
	return COLLAPSE_SCALE[Database.Get("rowHeight")] or 1
end

--- A small font for captions and values.
---@return table
function Style.SmallFont()
	local font = fonts.small
	if not font then
		font = CreateFont("TimmyUICraftFontSmall")
		font:CopyFontObject(GameFontHighlightSmall)
		local path, size, flags = GameFontHighlightSmall:GetFont()
		if size then
			Follow(font, path, size, flags)
		end
		fonts.small = font
	end
	return font
end

--- A title's font: the item's name on its price page.
---@return table
function Style.TitleFont()
	local font = fonts.title
	if not font then
		font = CreateFont("TimmyUICraftFontTitle")
		font:CopyFontObject(GameFontHighlight_NoShadow)
		local path, _, flags = GameFontHighlight_NoShadow:GetFont()
		Follow(font, path, 16, flags)
		fonts.title = font
	end
	return font
end

---@return integer
function Style.RowHeight()
	return Database.Get("rowHeight")
end

---@return integer
function Style.CategoryHeight()
	return Style.CATEGORY_HEIGHT[Database.Get("rowHeight")] or 25
end

--- Sets a texture to an atlas, scaled to the texture's size (never the atlas's own size).
---@param texture table
---@param atlas string
function Style.SetAtlas(texture, atlas)
	texture:SetAtlas(atlas, false)
end
