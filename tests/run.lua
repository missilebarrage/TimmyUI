-- Offline tests: .tools/bin/lua tests/run.lua [name filter]
local dir = arg[0]:match("^(.*)/[^/]+$") or "."
ROOT = dir .. "/.."
World = dofile(dir .. "/harness/wow.lua")

local tests, failures, ran = {}, 0, 0
local current -- the world the running test loaded

function test(name, fn)
	tests[#tests + 1] = { name = name, fn = fn }
end

local function show(v)
	if type(v) == "table" then
		local parts = {}
		for i, x in ipairs(v) do
			parts[i] = tostring(x)
		end
		return "{" .. table.concat(parts, ", ") .. "}"
	end
	return tostring(v)
end

function eq(actual, expected, what)
	if actual ~= expected then
		error(string.format("%s: expected %s, got %s", what or "value", show(expected), show(actual)), 2)
	end
end

-- Compares two arrays element by element.
function same(actual, expected, what)
	local okay = #actual == #expected
	for i = 1, #expected do
		okay = okay and actual[i] == expected[i]
	end
	if not okay then
		error(string.format("%s: expected %s, got %s", what or "list", show(expected), show(actual)), 2)
	end
end

function ok(value, what)
	if not value then
		error((what or "expected true") .. " (got " .. tostring(value) .. ")", 2)
	end
end

function near(actual, expected, what, tolerance)
	if type(actual) ~= "number" or math.abs(actual - expected) > (tolerance or 1e-6) then
		error(string.format("%s: expected ~%s, got %s", what or "value", tostring(expected), tostring(actual)), 2)
	end
end

-- A world with the addon loaded (options: see World.new; sv: saved variables to start with).
-- Addon errors fail the test at the end.
function load(options, sv)
	local w = World.new(options)
	w:Load(ROOT, sv)
	current = w
	return w, w.ns
end

-- Lets the test check an expected error itself.
function forgetErrors(w)
	w.errors = {}
end

-- The settings window (Settings/Window.lua), opened on page `page` (its key, such as
-- "flightPath", or its name): its control for setting `key` (kind, GetValue, SetValue; min, max,
-- step and Format for a slider; Choices for a dropdown).
function Option(w, page, key)
	if not w.ns.Window.Open(page) then
		error("the settings didn't open on " .. tostring(page), 2)
	end
	local control = w.ns.Window.Control(page, key)
	if not control then
		error("no setting " .. tostring(key) .. " on " .. tostring(page), 2)
	end
	return control
end

-- Page `page`'s button showing `text`, the page open.
function PageButton(w, page, text)
	if not w.ns.Window.Open(page) then
		error("the settings didn't open on " .. tostring(page), 2)
	end
	local button = w.ns.Window.Button(page, text)
	if not button then
		error("no button " .. tostring(text) .. " on " .. tostring(page), 2)
	end
	return button
end

-- The window open on tab `tab` of page `page` (an editor's: "messages", "labels", "lists").
function OpenTab(w, page, tab)
	if not w.ns.Window.Open(page, tab) then
		error("the settings didn't open on " .. tostring(page), 2)
	end
end

local files = {
	"core_test.lua",
	"feed_test.lua",
	"fonts_test.lua",
	"gains_test.lua",
	"killfeed_test.lua",
	"tracker_test.lua",
	"ui_test.lua",
	"flightlabels_test.lua",
	"muteerrors_test.lua",
	"quests_test.lua",
	"dungeons_test.lua",
	"loot_test.lua",
	"loothistory_test.lua",
	"bossloot_test.lua",
	"mover_test.lua",
	"sounds_test.lua",
	"departures_test.lua",
	"labelspage_test.lua",
	"bindconfirm_test.lua",
	"mail_test.lua",
	"cooldowns_test.lua",
	"range_test.lua",
	"performance_test.lua",
	"rollprice_test.lua",
	"tooltipids_test.lua",
	"sitbutton_test.lua",
	"journaltracker_test.lua",
	"waypoints_test.lua",
	"dailyreset_test.lua",
	"buffs_test.lua",
	"buffpresets_test.lua",
	"buffspage_test.lua",
	"xpbar_test.lua",
	"window_test.lua",
	"widgets_test.lua",
	"wizard_test.lua",
	"profiles_test.lua",
	"trinkets_test.lua",
	"trinketsui_test.lua",
	"cooldownreminder_test.lua",
	"guildroster_test.lua",
	"guildlog_test.lua",
	"guildlogtab_test.lua",
	"minimapbutton_test.lua",
	"lootcouncil_test.lua",
	"bis_test.lua",
	"standalone_test.lua",
	"name_test.lua",
	"version_test.lua",
}
for _, file in ipairs(files) do
	dofile(dir .. "/" .. file)
end

for _, t in ipairs(tests) do
	if not arg[1] or t.name:find(arg[1], 1, true) then
		ran = ran + 1
		current = nil
		local passed, err = pcall(t.fn)
		local w = current
		if passed and w and #w.errors > 0 then
			passed, err = false, "addon error: " .. tostring(w.errors[1])
		end
		if not passed then
			failures = failures + 1
			print("FAIL " .. t.name .. "\n     " .. tostring(err))
		end
	end
end
print(string.format("%d tests, %d failed", ran, failures))
os.exit(failures == 0 and 0 or 1)
