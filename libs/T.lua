if EasyAH_module 'T' then return end

-- Table pool / helpers rewritten for Lua 5.1 (WoW 3.3.5a).
-- Lua 5.1 has no table.setn and no implicit `arg` table, so list sizes are now
-- derived from select('#', ...) and the length operator.

local next, select, setmetatable, unpack = next, select, setmetatable, unpack

local wipe, acquire, release
local pool, pool_size, overflow_pool, auto_release = {}, 0, setmetatable({}, {__mode='k'}), {}

function wipe(t)
	setmetatable(t, nil)
	for k in pairs(t) do
		t[k] = nil
	end
	-- forces a rehash so that the table shrinks
	t.reset = 1
	t.reset = nil
end
M.wipe = wipe

CreateFrame'Frame':SetScript('OnUpdate', function()
	for t in pairs(auto_release) do
		release(t)
	end
	wipe(auto_release)
end)

function acquire()
	if pool_size > 0 then
		pool_size = pool_size - 1
		local t = pool[pool_size + 1]
		pool[pool_size + 1] = nil
		return t
	end
	local t = next(overflow_pool)
	if t then
		overflow_pool[t] = nil
		return t
	end
	return {}
end
M.acquire = acquire

function release(t)
	wipe(t)
	auto_release[t] = nil
	if pool_size < 50 then
		pool_size = pool_size + 1
		pool[pool_size] = t
	else
		overflow_pool[t] = true
	end
end
M.release = release

do
	local function f(_, v)
		if v then
			auto_release[v] = true
			return v
		end
	end
	M.temp = setmetatable({}, {__metatable=false, __newindex=pass, __call=f, __sub=f})
end
do
	local function f(_, v)
		if v then
			auto_release[v] = nil
			return v
		end
	end
	M.static = setmetatable({}, {__metatable=false, __newindex=pass, __call=f, __sub=f})
end

do
	local function release_and_return(t, ...)
		release(t)
		return ...
	end
	-- returns the elements of a list and puts the list back into the pool
	function M.unpack(t)
		return release_and_return(t, unpack(t))
	end
end

M.empty = setmetatable({}, {__metatable=false, __newindex=pass})

-- fills a pooled table with the varargs; returns the table and the count
local function pack(...)
	local t, n = acquire(), select('#', ...)
	for i = 1, n do
		t[i] = (select(i, ...))
	end
	return t, n
end
M.pack = pack

-- Compatibility helper: T.vararg-function(arg) ... end
-- The wrapped function receives a temporary table with the arguments; the
-- argument count is passed as the second parameter.
M.vararg = setmetatable({}, {
	__metatable = false,
	__sub = function(_, f)
		return function(...)
			local t, n = pack(...)
			auto_release[t] = true
			return f(t, n)
		end
	end,
})

function M.list(...)
	return (pack(...))
end

function M.set(...)
	local t = acquire()
	for i = 1, select('#', ...) do
		local v = select(i, ...)
		if v ~= nil then
			t[v] = true
		end
	end
	return t
end

function M.map(...)
	local t = acquire()
	for i = 1, select('#', ...), 2 do
		local k, v = select(i, ...)
		if k ~= nil then
			t[k] = v
		end
	end
	return t
end
