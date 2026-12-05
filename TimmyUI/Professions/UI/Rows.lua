local _, timmyUI = ...
local ns = timmyUI.Craft

--- The list's row frames. Recipe rows are plain Buttons built on first use with the native
--- row's pieces (label, craftable count, selection and hover atlases) plus a profit column.
--- Category rows use Blizzard's own category template.
---@class CraftRows
local Rows = ns.Rows
local Style = ns.Style
local Format = ns.Format
local Database = ns.Database

Rows.CATEGORY_TEMPLATE = "ProfessionsRecipeListCategoryTemplate"

-- Enum.TradeskillRelativeDifficulty: Optimal, Medium, Easy, Trivial.
local BAND = { [0] = "orange", [1] = "yellow", [2] = "green", [3] = "gray" }

local SKILL_ICONS = {
	orange = Style.ATLAS.skillHigh,
	yellow = Style.ATLAS.skillMedium,
	green = Style.ATLAS.skillLow,
}

local function Build(button)
	button:RegisterForClicks("LeftButtonUp", "RightButtonUp")
	local selected = button:CreateTexture(nil, "OVERLAY", nil, 2)
	selected:SetPoint("TOPLEFT", 0, 0)
	selected:SetPoint("BOTTOMRIGHT", 0, 0)
	Style.SetAtlas(selected, Style.ATLAS.selected)
	selected:Hide()
	button.SelectedOverlay = selected
	local highlight = button:CreateTexture(nil, "HIGHLIGHT")
	highlight:SetPoint("TOPLEFT", 0, 0)
	highlight:SetPoint("BOTTOMRIGHT", 0, 0)
	Style.SetAtlas(highlight, Style.ATLAS.hover)
	highlight:SetAlpha(0.5)
	button.HighlightOverlay = highlight
	local icon = button:CreateTexture(nil, "OVERLAY")
	icon:SetSize(13, 15)
	icon:SetPoint("LEFT", 2, 0)
	icon:Hide()
	button.SkillIcon = icon
	local value = button:CreateFontString(nil, "OVERLAY")
	value:SetFontObject(Style.SmallFont())
	value:SetJustifyH("RIGHT")
	value:SetPoint("RIGHT", -4, 0)
	button.Value = value
	local label = button:CreateFontString(nil, "OVERLAY")
	label:SetJustifyH("LEFT")
	label:SetWordWrap(false)
	label:SetPoint("LEFT", 4, 0)
	button.Label = label
	local count = button:CreateFontString(nil, "OVERLAY")
	count:SetJustifyH("LEFT")
	count:SetPoint("LEFT", label, "RIGHT", 0, 0)
	button.Count = count
	button.cfBuilt = true
end

--- A recipe's difficulty as the game reports it ("orange", "yellow", "green", "gray"), or nil.
---@param row CraftRow
---@return string?
function Rows.Band(row)
	return BAND[row.recipeInfo and ns.Num(row.recipeInfo.relativeDifficulty) or -1]
end

--- The profit column's text for a row ("+1g 20s", "-35s", "?").
---@param row CraftRow
---@return string
function Rows.ValueText(row)
	local evaluation = row.evaluation
	if not (evaluation and Database.Get("showProfit")) then
		return ""
	end
	if not evaluation.profit then
		return Format.Unknown()
	end
	if evaluation.stale then
		return Format.Color(Format.Money(evaluation.profit, { compact = true, signed = true }), "a0a0a0")
	end
	return Format.Profit(evaluation.profit, true)
end

local function LabelColor(row)
	local band = Rows.Band(row)
	if band and Database.Get("colorByDifficulty") and not Database.Get("skillUpIcons") then
		if band == "orange" then
			return DIFFICULT_DIFFICULTY_COLOR
		elseif band == "yellow" then
			return FAIR_DIFFICULTY_COLOR
		elseif band == "green" then
			return EASY_DIFFICULTY_COLOR
		end
		return HIGHLIGHT_FONT_COLOR -- gray in Classic: no skill-up, shown in plain white
	end
	return PROFESSION_RECIPE_COLOR
end

--- Fills a recipe row. `state` carries the list-wide facts (selection, craftable counts).
---@param button table
---@param row CraftRow
---@param state table
function Rows.InitRecipe(button, row, state)
	if not button.cfBuilt then
		Build(button)
	end
	local font = Style.RowFont()
	button.Label:SetFontObject(font)
	button.Count:SetFontObject(font)
	button.row = row
	local color = LabelColor(row)
	button.labelColor = color
	button.Label:SetText(row.name)
	button.Label:SetTextColor(color:GetRGB())
	button.Count:SetTextColor(color:GetRGB())
	local showIcon = Database.Get("skillUpIcons")
		and row.recipeInfo
		and row.recipeInfo.canSkillUp
		and SKILL_ICONS[Rows.Band(row) or ""]
	if showIcon then
		Style.SetAtlas(button.SkillIcon, showIcon)
		button.SkillIcon:Show()
		button.Label:SetPoint("LEFT", 17, 0)
	else
		button.SkillIcon:Hide()
		button.Label:SetPoint("LEFT", 4, 0)
	end
	local count = state.CraftableCount and state.CraftableCount(row.spell) or 0
	if count > 0 then
		button.Count:SetFormattedText(" [%d]", count)
		button.Count:Show()
	else
		button.Count:SetText("")
		button.Count:Hide()
	end
	button.Value:SetText(Rows.ValueText(row))
	Rows.SetSelected(button, state.selectedSpell ~= nil and state.selectedSpell == row.spell)
	-- Keep the label clear of the profit column.
	local width = (button:GetWidth() or 0) - 12 - (button.Value:GetStringWidth() or 0)
	local countWidth = count > 0 and (button.Count:GetStringWidth() or 0) or 0
	button.Label:SetWidth(math.max(40, width - countWidth - (showIcon and 13 or 0)))
end

function Rows.SetSelected(button, selected)
	if button.SelectedOverlay then
		button.SelectedOverlay:SetShown(selected)
		button.HighlightOverlay:SetShown(not selected)
	end
end

--- Fills a category row: Blizzard's own header (its Init reads node:GetData().categoryInfo),
--- with a smaller font and collapse button to suit the compact rows (the list sets its height).
---@param button table
---@param node table
function Rows.InitCategory(button, node)
	local font = Style.HeaderFont()
	button:SetNormalFontObject(font)
	button:SetHighlightFontObject(font)
	local collapse = rawget(button, "CollapseButton")
	if collapse then
		collapse:SetScale(Style.CollapseScale())
	end
	button:Init(node)
end
