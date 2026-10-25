-- Private module system for EasyAH (WoW 3.3.5a / Lua 5.1 port).
-- The original exported the generic globals `module` and `require`, which can
-- collide with other addons (aux ports, libraries) that define the same names.
-- The port keeps the registry private and exposes a single, addon specific
-- global: EasyAH_module. `require` and `module` are injected into every module
-- environment, so module code keeps using `require 'X'` unchanged.
if EasyAH_module then return end

local _G, setfenv, setmetatable = getfenv(0), setfenv, setmetatable
local environments, interfaces = {}, {}

local function pass() end

local environment_mt = {__index=_G}

local module, require

local function create_module(name)
	local environment = setmetatable({_G=_G, pass=pass, require=require}, environment_mt)
	local exports = {}
	environment.M = setmetatable({}, {
		__metatable=false,
		__index=exports,
		__newindex=function(_, k, v)
			environment[k], exports[k] = v, v
		end,
	})
	environment._M = environment
	environments[name] = environment
	interfaces[name] = setmetatable({}, {__metatable=false, __index=exports, __newindex=pass})
end

function module(name)
	local defined = not not environments[name]
	if not defined then
		create_module(name)
	end
	setfenv(2, environments[name])
	return defined
end

function require(name)
	if not interfaces[name] then
		create_module(name)
	end
	return interfaces[name]
end

EasyAH_module = module
