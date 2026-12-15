-- Reads AllTheThings' compiled category files (db/Camelot/Categories/*.lua) and prints their
-- object tree as JSON lines, one object per line:
--   {"i":index,"p":parentIndex,"k":"CreateNPC","id":[843],"f":{...fields except g...}}
-- Usage: lua att_dump.lua <file.lua>...
--
-- The files are third-party code, so they run in an empty sandbox: no io, os, load, require
-- or debug; only the constructor stubs below and table literals. Anything else they index
-- resolves to an inert placeholder.

local function IsPlaceholder(value)
	return type(value) == "table" and getmetatable(value) ~= nil and rawget(value, "__placeholder") == true
end

local placeholderMeta = {}
local function Placeholder()
	return setmetatable({ __placeholder = true }, placeholderMeta)
end
placeholderMeta.__index = function()
	return Placeholder()
end
placeholderMeta.__call = function()
	return Placeholder()
end

local function IsNode(value)
	return type(value) == "table" and rawget(value, "kind") ~= nil
end

local categories = {}

-- A node reads and writes its fields directly: some files run a small function over a node they
-- have just made (t.g, t.qgs = nil).
local nodeMeta = {
	__index = function(node, key)
		local fields = rawget(node, "fields")
		return fields and fields[key]
	end,
	__newindex = function(node, key, value)
		local fields = rawget(node, "fields")
		if fields then
			fields[key] = value
		end
	end,
}

-- _.CreateXxx(id..., fields) -> a node; every other key of _ is a placeholder.
local ns = setmetatable({}, {
	__index = function(self, key)
		if key == "AddEventHandler" then
			return function(_, handler)
				handler(categories)
			end
		end
		if key == "ResolveQuestData" then
			return function(data) -- picks the player's side of a quest at run time; its fields will do
				return data
			end
		end
		if type(key) == "string" and key:match("^Create") then
			local constructor = function(...)
				local count = select("#", ...)
				local args = { ... }
				local node = setmetatable({ kind = key, ids = {} }, nodeMeta)
				for index = 1, count do
					local value = args[index]
					if type(value) == "table" and not IsPlaceholder(value) and index == count then
						rawset(node, "fields", value)
					elseif type(value) == "number" or type(value) == "string" then
						node.ids[#node.ids + 1] = value
					end
				end
				return node
			end
			rawset(self, key, constructor)
			return constructor
		end
		return Placeholder()
	end,
})

local function RunFile(path)
	local handle = assert(io.open(path, "rb"))
	local source = handle:read("*a")
	handle:close()
	source = source:gsub("^\239\187\191", "") -- UTF-8 byte order mark
	local chunk, err = loadstring(source, "@" .. path)
	if not chunk then
		error(err)
	end
	local env = setmetatable({}, {
		__index = function(_, key)
			if key == "pairs" or key == "ipairs" or key == "select" or key == "type" or key == "tostring" then
				return _G[key]
			end
			return Placeholder()
		end,
	})
	setfenv(chunk, env)
	chunk("AllTheThings", ns)
end

-- JSON encoding -------------------------------------------------------------------------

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

local Encode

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

function Encode(value)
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
	elseif kind == "table" and not IsPlaceholder(value) and not IsNode(value) then
		local array, count = IsArray(value)
		local parts = {}
		if array then
			for index = 1, count do
				parts[#parts + 1] = Encode(value[index])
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
			if type(inner) ~= "function" and not IsPlaceholder(inner) then
				parts[#parts + 1] = EncodeString(tostring(key)) .. ":" .. Encode(inner)
			end
		end
		return "{" .. table.concat(parts, ",") .. "}"
	end
	return "null"
end

-- Tree output --------------------------------------------------------------------------

local nextIndex = 0
local out = io.stdout

local function Emit(node, parent)
	nextIndex = nextIndex + 1
	local index = nextIndex
	local fields = {}
	-- Children come in "g", or directly as the array part of the last argument
	-- (h(-88, { r(...), r(...) })).
	local children = {}
	if node.fields then
		for _, value in ipairs(node.fields) do
			if IsNode(value) then
				children[#children + 1] = value
			end
		end
		if type(node.fields.g) == "table" then
			for _, value in ipairs(node.fields.g) do
				children[#children + 1] = value
			end
		end
		for key, value in pairs(node.fields) do
			if type(key) == "string" and key ~= "g" and type(value) ~= "function" and not IsPlaceholder(value) then
				fields[key] = value
			end
		end
	end
	out:write(
		'{"i":',
		index,
		',"p":',
		parent or 0,
		',"k":',
		EncodeString(node.kind),
		',"id":',
		Encode(node.ids),
		',"f":',
		Encode(fields),
		"}\n"
	)
	for _, child in ipairs(children) do
		if IsNode(child) then
			Emit(child, index)
		end
	end
end

for _, path in ipairs(arg) do
	RunFile(path)
end
local names = {}
for name in pairs(categories) do
	names[#names + 1] = name
end
table.sort(names)
for _, name in ipairs(names) do
	local root = categories[name]
	if IsNode(root) then
		-- A category's root gets a synthetic parent naming the category.
		nextIndex = nextIndex + 1
		local categoryIndex = nextIndex
		out:write('{"i":', categoryIndex, ',"p":0,"k":"Category","id":[', EncodeString(name), '],"f":{}}\n')
		Emit(root, categoryIndex)
	end
end
