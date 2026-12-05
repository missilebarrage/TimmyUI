-- /way's words: "[zone or #mapID] <x> <y> [title]", as TomTom takes them and as guides and
-- Wowhead write them: "/way 42.5 61.3", "/way 42.5, 61.3 Hogger", "/way Elwynn Forest 42.5 61.3
-- Hogger", "/way #1429 42.5 61.3 Hogger". Coordinates go from 0 to 100. "42,61" is x and y;
-- "42,5 61,3" (decimal commas) is 42.5 and 61.3. The title is kept as typed.
local _, ns = ...

local Parse = {}
ns.WayParse = Parse

-- A coordinate from 0 to 100 ("61.3." ends a sentence), or nil.
local function Coordinate(text)
	if not text then
		return nil
	end
	local value = tonumber(text) or tonumber((text:gsub("%.$", "")))
	if value and value >= 0 and value <= 100 then
		return value
	end
	return nil
end

-- A word without the brackets round it: "(42.5," -> "42.5,".
local function Bare(word)
	return word and (word:gsub("^[%(%[]+", ""):gsub("[%)%]]+([,%.]?)$", "%1"))
end

local function HasDecimalComma(word)
	return word ~= nil and word:match("^%d+,%d+,?$") ~= nil
end

-- A coordinate word of its own: "42,5" (decimal comma), "42.5" or "42.5," (a comma after it).
local function Word(word)
	if not word then
		return nil
	end
	local comma = word:match("^(%d+,%d+),?$")
	if comma then
		return Coordinate((comma:gsub(",", ".")))
	end
	return Coordinate(word:match("^,?([%d%.]+),?$"))
end

-- The coordinates starting at word `i` of `words`: x, y and the last word they take.
local function CoordinatesAt(words, i)
	local first, second = Bare(words[i].text), Bare(words[i + 1] and words[i + 1].text)
	-- Decimal commas in either or both: "42,5 61,3", "42,5, 61,3", "42,5 61", "42 61,3".
	if HasDecimalComma(first) or HasDecimalComma(second) then
		local x, y = Word(first), Word(second)
		if x and y then
			return x, y, i + 1
		end
	end
	-- Both in one word: "42,61" or "42.5,61.3".
	local a, b = first:match("^,?([%d%.]+),([%d%.]+),?$")
	if a then
		local x, y = Coordinate(a), Coordinate(b)
		if x and y then
			return x, y, i
		end
		return nil
	end
	-- One word each: "42.5 61.3", "42.5, 61.3".
	a = first:match("^,?([%d%.]+),?$")
	b = second and second:match("^,?([%d%.]+),?$")
	local x, y = Coordinate(a), Coordinate(b)
	if x and y then
		return x, y, i + 1
	end
	return nil
end

local function Trim(text)
	return (text:gsub("^[%s,]+", ""):gsub("[%s,]+$", ""))
end

-- What `text` asks for: { x, y } (0-100), with `map` (a uiMapID given as #ID) or `zone` (the
-- words before the coordinates) and `title` (the words after them) when given. Nil when it
-- names no coordinates on the map.
function Parse.Waypoint(text)
	if type(text) ~= "string" then
		return nil
	end
	local words = {}
	for start, word, stop in text:gmatch("()(%S+)()") do
		words[#words + 1] = { text = word, start = start, stop = stop }
	end
	for i = 1, #words do
		local x, y, last = CoordinatesAt(words, i)
		if x then
			local way = { x = x, y = y }
			local before = Trim(text:sub(1, words[i].start - 1))
			local map = before:match("^#?(%d+)$")
			if map then
				way.map = tonumber(map)
			elseif before ~= "" then
				way.zone = before
			end
			local title = Trim(text:sub(words[last].stop))
			if title ~= "" then
				way.title = title
			end
			return way
		end
	end
	return nil
end
