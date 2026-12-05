local _, timmyUI = ...
local ns = timmyUI.Craft

--- Makes the reagents in Blizzard's recipe panel clickable when the player can craft them: a
--- plain left-click on Bolt of Linen Cloth under Brown Linen Pants selects the Bolt of Linen
--- Cloth recipe. Blizzard resets a slot button's OnEnter/OnClick/OnMouseDown on every recipe,
--- but never OnMouseUp, so each pooled button is hooked once. Shift-click (link) and the
--- button's tooltip stay Blizzard's; the tooltip gets a hint line.
---@class CraftReagents
local Reagents = ns.Reagents
local Recipes = ns.Recipes
local L = ns.L

local slotsByButton = setmetatable({}, { __mode = "k" })
local installed = false

local function ReagentItem(slot)
	local schematic = slot and slot.GetReagentSlotSchematic and slot:GetReagentSlotSchematic()
	if type(schematic) ~= "table" or type(schematic.reagents) ~= "table" or #schematic.reagents ~= 1 then
		return nil
	end
	local basic = Enum and Enum.CraftingReagentType and Enum.CraftingReagentType.Basic or 1
	if schematic.reagentType ~= basic then
		return nil
	end
	return ns.Num(schematic.reagents[1].itemID)
end

--- The learned recipe that makes a reagent slot's item, while the compact list is active.
---@param slot table?
---@return integer?
function Reagents.RecipeFor(slot)
	if not ns.Integration.Current() then
		return nil
	end
	local item = ReagentItem(slot)
	return item and Recipes.MadeBy(item)
end

local function OnMouseUp(button, mouseButton)
	if mouseButton ~= "LeftButton" or (IsModifierKeyDown and IsModifierKeyDown()) then
		return
	end
	if not button:IsMouseOver() then
		return
	end
	local spell = Reagents.RecipeFor(slotsByButton[button])
	if spell and ns.Integration.SelectNative(spell) then
		ns.RecipeList.ScrollTo(spell)
	end
end

--- Hooks the reagent buttons of the form's current slots (new pooled buttons only).
---@param form table
function Reagents.HookSlots(form)
	local pool = form and form.reagentSlotPool
	if not (pool and pool.EnumerateActive) then
		return
	end
	for slot in pool:EnumerateActive() do
		local button = slot.Button
		if button and button.HookScript then
			if not slotsByButton[button] then
				button:HookScript("OnMouseUp", OnMouseUp)
			end
			slotsByButton[button] = slot
		end
	end
end

function Reagents.Install()
	if installed then
		return
	end
	installed = true
	if TooltipDataProcessor and TooltipDataProcessor.AddTooltipPostCall and Enum and Enum.TooltipDataType then
		TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Item, function(tooltip)
			if tooltip ~= GameTooltip then
				return
			end
			local owner = tooltip:GetOwner()
			local slot = owner and slotsByButton[owner]
			if slot and Reagents.RecipeFor(slot) then
				tooltip:AddLine(L.CLICK_REAGENT, 0.6, 0.8, 1, true)
			end
		end)
	end
end
