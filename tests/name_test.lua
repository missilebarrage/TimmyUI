-- The addon's name: Grey Tools wherever people read it. It was TimmyUI until 0.1.19, and the game and other
-- players' copies still know it by that name.
local PREFIX = "|cff4fb3ffGrey Tools|r: "
local OLD_COMMAND = "The old command, /timmy, still works."

local function Read(path)
	local file = assert(io.open(ROOT .. "/" .. path))
	local text = file:read("*a"):gsub("\r", "")
	file:close()
	return text
end

-- Every text in `list` (those in its tables too), with where it is.
local function Texts(list, path, found)
	for key, value in pairs(list) do
		if type(value) == "table" then
			Texts(value, path .. "." .. tostring(key), found)
		elseif type(value) == "string" then
			found[#found + 1] = { path = path .. "." .. tostring(key), text = value }
		end
	end
	return found
end

test("name: nothing people read has the old name, or sends them to its commands", function()
	local _, ns = load()
	local texts = Texts(ns.Craft.L, "Craft.L", Texts(ns.L, "L", {}))
	ok(#texts > 800, "every text: " .. #texts)
	local old = 0
	for _, each in ipairs(texts) do
		if each.text == OLD_COMMAND then
			old = old + 1
		else
			ok(not each.text:find("Timmy", 1, true), each.path .. ": " .. each.text)
			ok(not each.text:find("/timmy", 1, true) and not each.text:find("/tui", 1, true), each.path)
		end
	end
	eq(old, 1, "only the help's last line")
	local toc = Read("TimmyUI/TimmyUI.toc")
	ok(toc:find("\n## Title: Grey Tools\n", 1, true), "the AddOns list")
	ok(not toc:match("\n## Notes: ([^\n]*)"):find("[Tt]immy"), "and its tooltip")
	ok(not Read("docs/description.html"):find("Timmy", 1, true), "CurseForge's page")
end)

test("name: /grey opens and closes the settings and takes every command; /timmy still works, /tui is gone", function()
	local w, ns = load()
	-- As the game finds a typed command: among each handler's SLASH_<name>1, 2, 3...
	local function Type(line)
		local command, words = line:match("^(%S+)%s*(.*)$")
		for name, run in pairs(w.env.SlashCmdList) do
			local number = 1
			while w.env["SLASH_" .. name .. number] do
				if w.env["SLASH_" .. name .. number] == command then
					return run(words)
				end
				number = number + 1
			end
		end
		error("no such command: " .. command, 0)
	end
	local found, problem = pcall(Type, "/tui")
	ok(not found and problem == "no such command: /tui", "not a command any more")
	for _, command in ipairs({ "/grey", "/greytools", "/timmy" }) do
		Type(command)
		ok(ns.Window.IsShown(), command .. " opens the settings")
		Type(command)
		ok(not ns.Window.IsShown(), command .. " again closes them")
	end
	for _, command in ipairs({ "/timmyui", "/stf" }) do
		Type(command)
		ok(ns.Window.IsShown(), command .. " opens the settings")
		ns.Window.Close()
	end
	for _, command in ipairs({ "/grey", "/greytools", "/timmy", "/timmyui", "/stf" }) do
		w.printed = {}
		Type(command .. " profile")
		eq(w.printed[1], PREFIX .. "Profile: Default. Profiles: Default. /grey profile <name> switches.", command)
	end
	w.printed = {}
	Type("/grey what")
	eq(w.printed[1], "/grey - open or close the settings", "the help")
	eq(w.printed[#w.printed], OLD_COMMAND)
end)

test("name: what holds people's data and links their games keeps the old name", function()
	-- Another folder or saved variable starts everyone over: settings, lists, the loot council's log.
	ok(Read("TimmyUI/TimmyUI.toc"):find("\n## SavedVariables: TimmyUIDB\n", 1, true))
	ok(Read(".pkgmeta"):find("\npackage-as: TimmyUI\n", 1, true), "the folder")
	-- Another channel splits a raid's loot council between the versions.
	local w, ns = load()
	eq(w.addonPrefixes.TimmyUILC, true)
	-- Another binding or button name forgets people's keys and macros.
	for _, slot in ipairs({ 13, 14 }) do
		local name = "CLICK TimmyUITrinket" .. slot .. ":LeftButton"
		ok(Read("TimmyUI/Bindings.xml"):find('<Binding name="' .. name .. '"', 1, true), name)
	end
	-- Lists shared by older versions import, and the other way round.
	local id = ns.BuffPresets.Add({ name = "Raid", entries = {}, party = {} })
	ok(ns.BuffPresets.Export(id):find("^!TUIB1!"))
end)
