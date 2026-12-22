-- The few pieces of ToME that the addon's files need in order to load outside the game.
-- Keep it small: if a stub needs ToME's own rules to be useful, test against the real game code
-- instead (see gamecode.lua). The exception is an imitation whose scenarios also run on the real code
-- (see inventory.lua).

local M = {}

local function noop() end

-- ToME adds these to strings. The real tformat also translates.
string.tformat = string.format -- luacheck: ignore 122 142 143
function string.capitalize(s) return s:sub(1, 1):upper()..s:sub(2) end -- luacheck: ignore 122 142 143

--- An environment for addon files. Using a global that is neither standard Lua nor in stubs is an
-- error, so a missing stub fails loudly instead of acting as nil.
function M.env(stubs)
	stubs._t = stubs._t or function(s) return s end
	return setmetatable(stubs, {__index = function(_, name)
		local value = _G[name]
		if value == nil then error("the tests have no stub for the global '"..tostring(name).."'", 2) end
		return value
	end})
end

--- Run one of the addon's files in env.
function M.load(path, env, ...)
	return setfenv(assert(loadfile(path)), env)(...)
end

--- A stand-in for require that only knows the given modules.
function M.requirer(modules)
	return function(name)
		return modules[name] or error("module '"..name.."' not found (no stub)", 2)
	end
end

--- A table where every T_SOMETHING is its own name. The integration tests check the names are real.
function M.talentIds(t)
	return setmetatable(t or {}, {__index = function(_, k)
		if type(k) == "string" and k:match("^T_") then return k end
	end})
end

--- The parts of ToME's game object that inventory code uses.
function M.game()
	return {
		logPlayer = noop, logSeen = noop,
		hasEntity = function() return true end,
		party = {m_list = {}},
	}
end

--- Superload the addon's Actor.lua over the class base, as ToME does.
function M.superloadActor(base, stubs)
	stubs.loadPrevious = function() return base end
	return M.load("superload/mod/class/Actor.lua", M.env(stubs))
end

--- Superload the addon's golemancy.lua over stock talents and return the talent definitions.
function M.superloadGolemancy(talents_def)
	local env = M.env{Talents = M.talentIds{talents_def = talents_def}, loadPrevious = noop}
	M.load("superload/data/talents/spells/golemancy.lua", env)
	return talents_def
end

--- Load the addon's birth descriptors.
-- opts.embers: whether the Embers DLC is installed.
-- opts.existing: descriptors from ToME and its DLCs, as existing[type][name].
-- Returns the addon's descriptors as defs[type][name], the {type, name} pairs it looked up, and the
-- equipment dolls it defined.
function M.loadBirth(opts)
	opts = opts or {}
	local defs, lookups, existing = {race = {}, subrace = {}}, {}, opts.existing or {}
	local equipdolls = {}
	local modules = {["engine.interface.ActorInventory"] = {equipdolls = equipdolls}}
	if opts.embers then modules["mod.class.OrcCampaign"] = {} end

	M.load("data/birth/gnome.lua", M.env{
		require = M.requirer(modules),
		ActorTalents = M.talentIds(),
		Birther = {birth_descriptor_def = {world = opts.worlds or {}}},
		resolvers = setmetatable({}, {__index = function() return function() return {} end end}),
		newBirthDescriptor = function(def) defs[def.type][def.name] = def end,
		getBirthDescriptor = function(type, name)
			table.insert(lookups, {type = type, name = name})
			return existing[type] and existing[type][name]
		end,
	})
	return defs, lookups, equipdolls
end

--- The slots of a body that an equipment doll doesn't show in full. Players can't use those, and ToME
-- stops with an error if the doll doesn't exist.
function M.hiddenSlots(body, doll)
	local hidden = {}
	for slot, count in pairs(body) do
		if type(count) == "table" then count = count.max end
		-- The inventory isn't on the doll, and the second weapon set (QS_) shares the first one's place.
		if slot ~= "INVEN" and not slot:match("^QS_") and #(doll.list[slot] or {}) ~= count then hidden[slot] = true end
	end
	return hidden
end

return M
