-- Alerts > Range: items with a fixed range, by that range in yards. The game says whether a unit
-- is in range of each (C_Item.IsItemInRange), carried or not; on friends only out of combat.
-- From LibRangeCheck-3.0's Classic Era and Forever lists (MIT, see THIRD_PARTY_NOTICES), kept to
-- items in Forever's item tables, real ones first; the first of a range that answers is used.
local _, ns = ...

ns.RangeItems = {
	harm = {
		[5] = {
			8149, -- Voodoo Charm
			15826, -- Curative Animal Salve
			16308, -- Northridge Crowbar
			17117, -- Rat Catcher's Flute
			22259, -- Unbestowed Friendship Bracelet
			22432, -- Devilsaur Barb
		},
		[10] = {
			9606, -- Treant Muisek Vessel
			9618, -- Wildkin Muisek Vessel
			9619, -- Hippogryph Muisek Vessel
			9620, -- Faerie Dragon Muisek Vessel
			9621, -- Mountain Giant Muisek Vessel
			10699, -- Yeh'kinya's Bramble
		},
		[15] = {
			4559, -- CHU's QUEST ITEM
		},
		[20] = {
			1191, -- Bag of Marbles
			4388, -- Discombobulator Ray
			10645, -- Gnomish Death Ray
			13892, -- Kodo Kombobulator
			17757, -- Amulet of Spirits
			18209, -- Energized Sparkplug
		},
		[25] = {
			13289, -- Egan's Blaster
		},
		[30] = {
			835, -- Large Rope Net
			1434, -- Glowing Wax Stick
			2091, -- Magic Dust
			3434, -- Slumber Sand
			4479, -- Burning Charm
			4480, -- Thundering Charm
		},
		[35] = {
			1399, -- Magic Candle
			1402, -- Brimstone
			18904, -- Zorbin's Ultra-Shrinker
			1258, -- Bind On Use Test Item
			8688, -- Bind On Acquire Test Item
		},
		[40] = {
			4945, -- Faintly Glowing Skull
			8348, -- Helm of Fire
			191414, -- Skeletal Artifact
			208773, -- Fishing Harpoon
			208843, -- Battle Totem
			209047, -- Gnarled Harpoon
		},
		[45] = {
			221316, -- Premo's Poise-Demanding Uniform
		},
		[100] = {
			23715, -- Permanent Lung Juice Cocktail
			23718, -- Permanent Ground Scorpok Assay
			23719, -- Permanent Cerebral Cortex Compound
			23721, -- Permanent Gizzard Gum
			23722, -- Permanent R.O.I.D.S.
			227685, -- Modified Shadow Scalpel
		},
	},
	help = {
		[5] = {
			1970, -- Restoring Balm
			8149, -- Voodoo Charm
			15826, -- Curative Animal Salve
			16308, -- Northridge Crowbar
			16991, -- Triage Bandage
			17117, -- Rat Catcher's Flute
		},
		[10] = {
			17626, -- Frostwolf Muzzle
			17689, -- Stormpike Training Collar
			21267, -- Toasting Goblet
			23164, -- Bubbly Beverage
			226207, -- Echo of Anastari
			226208, -- Echo of Barthilas
		},
		[15] = {
			1251, -- Linen Bandage
			2581, -- Heavy Linen Bandage
			3530, -- Wool Bandage
			3531, -- Heavy Wool Bandage
			6450, -- Silk Bandage
			6451, -- Heavy Silk Bandage
		},
		[20] = {
			12450, -- Juju Flurry
			12451, -- Juju Power
			12455, -- Juju Ember
			12457, -- Juju Chill
			12458, -- Juju Guile
			12460, -- Juju Might
		},
		[25] = {
			13289, -- Egan's Blaster
		},
		[30] = {
			954, -- Scroll of Strength
			955, -- Scroll of Intellect
			1180, -- Scroll of Stamina
			1181, -- Scroll of Spirit
			1477, -- Scroll of Agility II
			1478, -- Scroll of Protection II
		},
		[35] = {
			18904, -- Zorbin's Ultra-Shrinker
		},
		[40] = {
			5205, -- Sprouted Frond
			5323, -- Everglow Lantern
			8346, -- Gauntlets of the Sea
			11562, -- Crystal Restore
			18640, -- Happy Fun Rock
			18662, -- Heavy Leather Ball
		},
		[45] = {
			221316, -- Premo's Poise-Demanding Uniform
		},
		[50] = {
			221315, -- Traveler's Symbols
		},
		[100] = {
			23715, -- Permanent Lung Juice Cocktail
			23718, -- Permanent Ground Scorpok Assay
			23719, -- Permanent Cerebral Cortex Compound
			23721, -- Permanent Gizzard Gum
			23722, -- Permanent R.O.I.D.S.
			227685, -- Modified Shadow Scalpel
		},
	},
}
