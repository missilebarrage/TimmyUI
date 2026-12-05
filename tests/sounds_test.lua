-- Alerts > Messages: a sound for each message.

local EUI = { { "airhorn", "Air Horn", "AirHorn.ogg" }, { "siren", "Warning Siren", "WarningSiren.ogg" } }
local AIRHORN = "Interface\\AddOns\\EllesmereUI\\media\\sounds\\AirHorn.ogg"
local SIREN = "Interface\\AddOns\\EllesmereUI\\media\\sounds\\WarningSiren.ogg"
local BELL = "Interface\\AddOns\\SharedMedia\\Bell.ogg"
local PI, INNERVATE = 10060, 29166

local function WithSounds(options)
	options = options or {}
	options.euiSounds = options.euiSounds or EUI
	return load(options)
end

-- The aura sounds registered with the game: "trigger unit spell file channel throttle".
local function Registered(w)
	local out = {}
	for _, entry in pairs(w.auraSounds) do
		local info = entry.info
		out[#out + 1] = table.concat({
			entry.trigger,
			info.unitToken,
			info.spellID,
			info.soundFileName or info.soundFileID,
			info.outputChannel,
			info.throttleSeconds,
		}, " ")
	end
	table.sort(out)
	return out
end

test("message sounds: none by default; a message keeps the sound picked for it", function()
	local _, ns = WithSounds()
	eq(ns.Rules()[1].sound, nil)
	ok(ns.UpdateRule(1, { sound = "eui:airhorn" }))
	eq(ns.Rules()[1].sound, "eui:airhorn")
	ns.UpdateRule(1, { sound = false })
	eq(ns.Rules()[1].sound, nil, "back to none")
	ns.UpdateRule(1, { sound = "nonsense" })
	eq(ns.Rules()[1].sound, nil, "not a sound")
	local index = ns.AddRule({ event = "buffGained", spells = { PI }, text = "PI!", sound = "lsm:Bell" })
	eq(ns.Rules()[index].sound, "lsm:Bell")
end)

test("message sounds: TimmyUI's own messages play theirs as they show, in combat too", function()
	local w, ns = WithSounds()
	ns.UpdateRule(1, { sound = "eui:airhorn" }) -- +Combat
	w.combatLockdown, w.aurasSecret = true, true
	w:Fire("PLAYER_REGEN_DISABLED")
	eq(#w.soundFiles, 1)
	same(w.soundFiles[1], { AIRHORN, "Master" }, "heard whatever the effects volume")
	local ready = ns.AddRule({ event = "cooldownReady", spells = { 12051 }, text = "Evocation", sound = "eui:siren" })
	ns.Feed.ShowRule(ns.Rules()[ready])
	same(w.soundFiles[2], { SIREN, "Master" }, "spell ready")
	ns.Feed.Test()
	eq(#w.soundFiles, 2, "the Test button shows the messages without their sounds")
end)

test("message sounds: buff messages' sounds go to the game, which plays them as the buff lands or leaves", function()
	local w, ns = WithSounds()
	local gained = ns.AddRule({ event = "buffGained", spells = { PI }, text = "PI!", sound = "eui:airhorn" })
	ns.AddRule({ event = "buffExpired", spells = { INNERVATE }, text = "Innervate over", sound = "eui:siren" })
	same(Registered(w), {
		"0 player " .. PI .. " " .. AIRHORN .. " Master 1",
		"2 player " .. INNERVATE .. " " .. SIREN .. " Master 1",
	}, "gained: when it lands on you; expired: when it leaves you")
	ns.Feed.ShowRule(ns.Rules()[gained])
	same(w.soundFiles, {}, "TimmyUI doesn't play it too")
	ns.UpdateRule(gained, { enabled = false })
	same(Registered(w), { "2 player " .. INNERVATE .. " " .. SIREN .. " Master 1" }, "a message switched off: no sound")
	ns.RemoveRule(gained + 1)
	same(Registered(w), {}, "a removed message: none")
end)

test("message sounds: a change during a fight reaches the game when it ends", function()
	local w, ns = WithSounds()
	local index = ns.AddRule({ event = "buffGained", spells = { PI }, text = "PI!", sound = "eui:airhorn" })
	w.combatLockdown, w.aurasSecret = true, true
	ns.UpdateRule(index, { sound = "eui:siren" })
	same(Registered(w), { "0 player " .. PI .. " " .. AIRHORN .. " Master 1" }, "the game refuses during a fight")
	eq(#w.errors, 0, "quietly")
	w.combatLockdown, w.aurasSecret = false, false
	w:Fire("PLAYER_REGEN_ENABLED")
	same(Registered(w), { "0 player " .. PI .. " " .. SIREN .. " Master 1" })
end)

test("message sounds: without the game's aura sounds, a buff message TimmyUI shows plays its own", function()
	local w, ns = WithSounds({ noAuraSounds = true })
	local index = ns.AddRule({ event = "buffGained", spells = { PI }, text = "PI!", sound = "eui:airhorn" })
	ns.Feed.ShowRule(ns.Rules()[index])
	same(w.soundFiles[1], { AIRHORN, "Master" })
end)

test("message sounds: each message's speaker lists the sounds; a pick is kept and heard", function()
	local w, ns = WithSounds({ lsmSounds = { Bell = BELL } })
	OpenTab(w, "alerts", "messages")
	local row = ns.MessagesPage.Rows()[1]
	eq(row.sound.icon.atlas, "voicechat-icon-speaker-mute", "no sound yet")
	row.sound:Click()
	local names = {}
	for i, entry in ipairs(ns.Widgets.MenuEntries()) do
		names[i] = entry[2]
	end
	same(names, {
		"None",
		"Map Ping",
		"Quest Complete",
		"Quest Update",
		"Bell (Alliance)",
		"Bell (Horde)",
		"Boat Bell",
		"Chime",
		"Hum",
		"War Drums",
		"Air Horn",
		"Warning Siren",
		"Bell",
	}, "the game's, then EllesmereUI's, then SharedMedia's")
	ns.Widgets.ClickMenu("eui:siren")
	eq(ns.Rules()[1].sound, "eui:siren")
	same(w.soundFiles[#w.soundFiles], { SIREN, "Master" }, "heard at once")
	eq(row.sound.icon.atlas, "voicechat-icon-speaker")
	eq(ns.Widgets.MenuEntries(), nil, "the menu closed")
	w:Hover(row.sound)
	eq(ns.Widgets.TipShown(), "Sound: Warning Siren")
	row.sound:Pick("lsm:Bell")
	same(w.soundFiles[#w.soundFiles], { BELL, "Master" })
	row.sound:Pick(false)
	eq(ns.Rules()[1].sound, nil)
	eq(row.sound.icon.atlas, "voicechat-icon-speaker-mute")
end)
