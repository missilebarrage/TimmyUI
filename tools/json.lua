-- Minimal JSON encoder for the data tools (Lua 5.1). Tables with keys 1..n become arrays,
-- other tables objects with string keys; functions and userdata are skipped.

local Json = {}

local function EncodeString(text)
	text = text:gsub('[%c"\\]', function(char)
		if char == '"' then
			return '\\"'
		elseif char == "\\" then
			return "\\\\"
		elseif char == "\n" then
			return "\\n"
		elseif char == "\r" then
			return "\\r"
		elseif char == "\t" then
			return "\\t"
		end
		return string.format("\\u%04x", char:byte())
	end)
	return '"' .. text .. '"'
end
Json.EncodeString = EncodeString

local function IsArray(value)
	local count = 0
	for key in pairs(value) do
		if type(key) ~= "number" or key < 1 or key ~= math.floor(key) then
			return false
		end
		count = count + 1
	end
	for index = 1, count do
		if value[index] == nil then
			return false
		end
	end
	return true, count
end

--- Encodes a value; skip(value) may return true to drop a table value (e.g. placeholders).
function Json.Encode(value, skip)
	local kind = type(value)
	if kind == "number" then
		if value ~= value or value == math.huge or value == -math.huge then
			return "null"
		end
		if value == math.floor(value) and math.abs(value) < 1e15 then
			return string.format("%d", value)
		end
		return string.format("%.10g", value)
	elseif kind == "string" then
		return EncodeString(value)
	elseif kind == "boolean" then
		return tostring(value)
	elseif kind == "table" and not (skip and skip(value)) then
		local array, count = IsArray(value)
		local parts = {}
		if array then
			for index = 1, count do
				parts[#parts + 1] = Json.Encode(value[index], skip)
			end
			return "[" .. table.concat(parts, ",") .. "]"
		end
		local keys = {}
		for key in pairs(value) do
			if type(key) == "string" or type(key) == "number" then
				keys[#keys + 1] = key
			end
		end
		table.sort(keys, function(a, b)
			return tostring(a) < tostring(b)
		end)
		for _, key in ipairs(keys) do
			local inner = value[key]
			local innerType = type(inner)
			if innerType ~= "function" and innerType ~= "userdata" and not (skip and skip(inner)) then
				parts[#parts + 1] = EncodeString(tostring(key)) .. ":" .. Json.Encode(inner, skip)
			end
		end
		return "{" .. table.concat(parts, ",") .. "}"
	end
	return "null"
end

return Json
