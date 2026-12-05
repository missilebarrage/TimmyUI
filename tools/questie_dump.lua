-- Reads a QuestieDB data file (one "[id] = {...}," row per line inside a long string) and
-- prints the selected columns of every row as JSON lines: {"id":843,"v":{"1":...,"7":...}}.
-- Usage: lua questie_dump.lua <file.lua> <column>...
-- Cross-check input only: TimmyUI never ships QuestieDB data. Each row is evaluated
-- on its own (the whole table exceeds Lua's constant limits) in an empty environment.

local path = arg[1]
local columns = {}
for index = 2, #arg do
	columns[#columns + 1] = tonumber(arg[index])
end

local function EncodeString(text)
	text = text:gsub('[%c"\\]', function(char)
		if char == '"' then
			return '\\"'
		elseif char == "\\" then
			return "\\\\"
		end
		return string.format("\\u%04x", char:byte())
	end)
	return '"' .. text .. '"'
end

local function Encode(value)
	local kind = type(value)
	if kind == "number" then
		if value == math.floor(value) and math.abs(value) < 1e15 then
			return string.format("%d", value)
		end
		return string.format("%.10g", value)
	elseif kind == "string" then
		return EncodeString(value)
	elseif kind == "boolean" then
		return tostring(value)
	elseif kind == "table" then
		local isArray = true
		local count = 0
		for key in pairs(value) do
			count = count + 1
			if type(key) ~= "number" then
				isArray = false
			end
		end
		if isArray and count == #value then
			local parts = {}
			for index = 1, #value do
				parts[#parts + 1] = Encode(value[index])
			end
			return "[" .. table.concat(parts, ",") .. "]"
		end
		local parts = {}
		for key, inner in pairs(value) do
			parts[#parts + 1] = EncodeString(tostring(key)) .. ":" .. Encode(inner)
		end
		return "{" .. table.concat(parts, ",") .. "}"
	end
	return "null"
end

local handle = assert(io.open(path, "rb"))
for line in handle:lines() do
	local id, body = line:match("^%[(%d+)%]%s*=%s*(%b{}),?%s*$")
	if id then
		local chunk = loadstring("return " .. body)
		if chunk then
			setfenv(chunk, {})
			local ok, row = pcall(chunk)
			if ok and type(row) == "table" then
				local parts = {}
				for _, column in ipairs(columns) do
					if row[column] ~= nil then
						parts[#parts + 1] = '"' .. column .. '":' .. Encode(row[column])
					end
				end
				io.write('{"id":', id, ',"v":{', table.concat(parts, ","), "}}\n")
			end
		end
	end
end
handle:close()
