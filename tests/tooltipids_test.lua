-- Tooltips > Show IDs: the game's ID at the bottom of tooltips.

local function ID(label, id)
	return ("|cffffd200%s:|r %d"):format(label, id)
end

local NPC = "Creature-0-4372-0-1-446-0000ABCDEF"

test("tooltip IDs: items, spells, buffs, quests and more get their ID line", function()
	local w = load()
	same(w:TooltipData("Item", { id = 2589 }), { ID("Item ID", 2589) })
	same(w:TooltipData("Toy", { id = 54452 }), { ID("Item ID", 54452) })
	same(w:TooltipData("Spell", { id = 1953 }), { ID("Spell ID", 1953) })
	same(w:TooltipData("UnitAura", { id = 10060 }), { ID("Spell ID", 10060) }, "a buff: its spell ID")
	same(w:TooltipData("Quest", { id = 96390 }), { ID("Quest ID", 96390) })
	same(w:TooltipData("Currency", { id = 1792 }), { ID("Currency ID", 1792) })
	same(w:TooltipData("Achievement", { id = 6 }), { ID("Achievement ID", 6) })
	same(w:TooltipData("Mount", { id = 6 }), { ID("Mount ID", 6) })
	same(w:TooltipData("Object", { id = 1731 }), { ID("Object ID", 1731) })
	same(w:TooltipData("Macro", { id = 5 }), { ID("Macro ID", 5) }, "any other kind: its own name")
	same(w:TooltipData("MinimapMouseover", {}), {}, "no ID, no line")
	same(w:TooltipData("Item", { id = 0 }), {})
end)

test("tooltip IDs: an NPC's ID from its GUID; none for players or a hidden GUID", function()
	local w = load()
	same(w:TooltipData("Unit", { guid = NPC }), { ID("NPC ID", 446) })
	same(w:TooltipData("Unit", { guid = "Player-4372-00000001" }), {}, "players have none")
	same(w:TooltipData("Unit", { guid = World.SECRET }), {}, "hidden in an instance")
	same(w:TooltipData("Spell", { id = World.SECRET }), {}, "a secret ID is left out")
	eq(#w.errors, 0)
end)

test("tooltip IDs: each kind switches off on its own, all of them with the main switch", function()
	local w, ns = load()
	ns.Set("tipNPC", false)
	same(w:TooltipData("Unit", { guid = NPC }), {}, "no reload needed")
	same(w:TooltipData("Item", { id = 2589 }), { ID("Item ID", 2589) }, "the others stay")
	ns.Set("tipOther", false)
	same(w:TooltipData("Macro", { id = 5 }), {})
	ns.Set("tipIDs", false)
	same(w:TooltipData("Item", { id = 2589 }), {})
	eq(Option(w, "tooltips", "tipIDs").kind, "toggle", "a Tooltips page")
	for _, key in ipairs({ "tipItem", "tipSpell", "tipAura", "tipNPC", "tipOther" }) do
		eq(Option(w, "tooltips", key).kind, "check", key)
	end
	local npc = Option(w, "tooltips", "tipNPC")
	npc.cell.scripts.OnMouseUp(npc.cell, "LeftButton")
	eq(ns.db.tipNPC, true, "a click on its name ticks it too")
end)

test("tooltip IDs: while the TooltipID addon is loaded, TimmyUI leaves them to it", function()
	local w = load({
		addons = {
			{ name = "TimmyUI", loaded = true, kb = 1500 },
			{ name = "TooltipID", loaded = true, kb = 30 },
		},
	})
	same(w:TooltipData("Item", { id = 2589 }), {}, "no second ID line")
	local said = false
	for _, line in ipairs(w.printed) do
		said = said or line:find("TooltipID addon is loaded", 1, true) ~= nil
	end
	ok(said, "chat says so")
end)
