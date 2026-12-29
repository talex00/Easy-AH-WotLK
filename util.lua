EasyAH_module 'EasyAH'

local T = require 'T'

M.immutable = setmetatable(T.acquire(), {
	__metatable = false,
	__newindex = pass,
	__sub = function(_, t)
		return setmetatable(T.acquire(), T.map('__metatable', false, '__newindex', pass, '__index', t))
	end
})

function M.assign(t1, t2)
    for k, v in pairs(t2) do
        if t1[k] == nil then
            t1[k] = v
        end
    end
    return t1
end

function M.enum(n)
	if n > 0 then return immutable-{}, enum(n - 1) end
end

-- Like the original helper (and unlike the native select) this returns an
-- explicit nil when there is no n-th value, so calls such as
-- tonumber(select(3, strfind(...))) keep working when nothing matched.
-- (Inside the 'EasyAH' module environment this also replaces the global
-- select, so select('#', ...) and negative indexes are passed through.)
local native_select = select
function M.select(n, ...)
	if n == '#' or n < 0 then return native_select(n, ...) end
	if n > native_select('#', ...) then return nil end
	return native_select(n, ...)
end

M.join = table.concat

function M.index(t, ...)
	for i = 1, select('#', ...) do
		local k = select(i, ...)
		if k == nil then break end
		t = t and t[k]
	end
	return t
end

M.huge = 1/0

function M.modified()
	return IsShiftKeyDown() or IsControlKeyDown() or IsAltKeyDown()
end

function M.copy(t)
	local copy = T.acquire()
	for k, v in pairs(t) do
		copy[k] = v
	end
	return setmetatable(copy, getmetatable(t))
end

function M.size(t)
	local size = 0
	for _ in pairs(t) do
		size = size + 1
	end
	return size
end

function M.key(t, value)
	for k, v in pairs(t) do
		if v == value then
			return k
		end
	end
end

function M.keys(t)
	local keys = T.acquire()
	for k in pairs(t) do
		tinsert(keys, k)
	end
	return keys
end

function M.values(t)
	local values = T.acquire()
	for _, v in pairs(t) do
		tinsert(values, v)
	end
	return values
end

function M.eq(t1, t2)
	if not t1 or not t2 then return false end
	for key, value in pairs(t1) do
		if t2[key] ~= value then return false end
	end
	for key, value in pairs(t2) do
		if t1[key] ~= value then return false end
	end
	return true
end

function M.any(t, predicate)
	for _, v in pairs(t) do
		if predicate then
			if predicate(v) then return true end
		elseif v then
			return true
		end
	end
	return false
end

function M.all(t, predicate)
	for _, v in pairs(t) do
		if predicate then
			if not predicate(v) then return false end
		elseif not v then
			return false
		end
	end
	return true
end

function M.filter(t, predicate)
	for k, v in pairs(t) do
		if not predicate(v, k) then t[k] = nil end
	end
	return t
end

function M.map(t, f)
	for k, v in pairs(t) do
		t[k] = f(v, k)
	end
	return t
end

function M.trim(str)
	return gsub(str, '^%s*(.-)%s*$', '%1')
end

function M.split(str, separator)
	local parts = T.acquire()
	while true do
		local start_index = strfind(str, separator, 1, true)
		if start_index then
			local part = strsub(str, 1, start_index - 1)
			tinsert(parts, part)
			str = strsub(str, start_index + 1)
		else
			local part = strsub(str, 1)
			tinsert(parts, part)
			return parts
		end
	end
end

function M.tokenize(str)
	local tokens = T.acquire()
	for token in string.gmatch(str, '%S+') do tinsert(tokens, token) end
	return tokens
end

function M.bounded(lower_bound, upper_bound, number)
	return max(lower_bound, min(upper_bound, number))
end

function M.character_count(str)
	local _, count = gsub(str or '', '[^\128-\191]', '')
	return count
end

-- WoW 3.3.5a ruRU can surface typed Cyrillic as Windows-1251 bytes
-- interpreted as Latin-1 (for example, "Слиток" arrives as "Ñëèòîê").
-- Item names and all other localized strings are UTF-8, so repair those
-- runs before using the text for completion or auction queries.
local cp1251_cyrillic = {
	[0xA1] = 0x040E, [0xA2] = 0x045E, [0xA3] = 0x0408, [0xA5] = 0x0490,
	[0xA8] = 0x0401, [0xAA] = 0x0404, [0xAF] = 0x0407,
	[0xB2] = 0x0406, [0xB3] = 0x0456, [0xB4] = 0x0491, [0xB8] = 0x0451,
	[0xBA] = 0x0454, [0xBC] = 0x0458, [0xBD] = 0x0405, [0xBE] = 0x0455,
	[0xBF] = 0x0457,
}
for i = 0, 31 do
	cp1251_cyrillic[0xC0 + i] = 0x0410 + i
	cp1251_cyrillic[0xE0 + i] = 0x0430 + i
end

local function utf8_char2(cp)
	return string.char(0xC0 + floor(cp / 0x40), 0x80 + cp % 0x40)
end

local function ascii_letter(byte)
	return byte and ((byte >= 0x41 and byte <= 0x5A) or (byte >= 0x61 and byte <= 0x7A))
end

local function ends_with_color_code(str, byte_index)
	-- A |cRRGGBBAA code immediately before the word is formatting, not a
	-- Latin word glued to the Cyrillic text.
	local start = byte_index - 10
	if start < 1 then return false end
	return strsub(str, start, byte_index - 1):match('^|c%x%x%x%x%x%x%x%x$') ~= nil
end

function M.fix_text_encoding(str)
	if type(str) ~= 'string' or str == '' then return str end

	local out = {}
	local changed = false
	local i, n = 1, #str
	while i <= n do
		local b1, b2 = string.byte(str, i), i < n and string.byte(str, i + 1)
		local cp
		if b1 == 0xC2 and b2 and b2 >= 0xA1 and b2 <= 0xBF then
			cp = b2
		elseif b1 == 0xC3 and b2 and b2 >= 0x80 and b2 <= 0xBF then
			cp = 0xC0 + b2 - 0x80
		end

		if cp and cp1251_cyrillic[cp] then
			local start = i
			local bytes = {}
			while i <= n do
				local c1, c2 = string.byte(str, i), i < n and string.byte(str, i + 1)
				local cc
				if c1 == 0xC2 and c2 and c2 >= 0xA1 and c2 <= 0xBF then
					cc = c2
				elseif c1 == 0xC3 and c2 and c2 >= 0x80 and c2 <= 0xBF then
					cc = 0xC0 + c2 - 0x80
				end
				if not cc or not cp1251_cyrillic[cc] then break end
				bytes[#bytes + 1] = utf8_char2(cp1251_cyrillic[cc])
				i = i + 2
			end

			-- Do not turn accented Latin words ("Café") into mixed-script
			-- gibberish. A real Russian word is not embedded in ASCII letters.
			local before = start > 1 and string.byte(str, start - 1)
			local after = i <= n and string.byte(str, i)
			if ascii_letter(after) or (ascii_letter(before) and not ends_with_color_code(str, start)) then
				out[#out + 1] = strsub(str, start, i - 1)
			else
				out[#out + 1] = table.concat(bytes)
				changed = true
			end
		else
			out[#out + 1] = strsub(str, i, i)
			i = i + 1
		end
	end

	if not changed then return str end
	return table.concat(out)
end

function M.round(x)
	return floor(x + .5)
end

function M.later(t, t0)
	t0 = t0 or GetTime()
	return function() return GetTime() - t0 > t end
end

function M.signal()
	local params
	return function(...)
		params = T.list(...)
	end, function()
		return params
	end
end
