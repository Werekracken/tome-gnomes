-- Actors and objects with just enough inventory to move tinkers around, in two versions:
--   simple()     a short imitation of ToME's doWear and doWearTinker, for the unit tests
--   real(game)   ToME's own functions, for the integration tests
-- Both run the same scenarios (scenarios/tinkers.lua), so the imitation can't drift from the game
-- without a test failing.

local engine = require "support.engine"

local M = {}

local INVEN, MAINHAND = 1, 2
local function noop() end

local function newClass()
	local class = {INVEN_INVEN = INVEN, INVEN_MAINHAND = MAINHAND}
	class.__index = class
	return class
end

local function define(class, functions)
	for name, f in pairs(functions) do class[name] = f end
end

--- Make a backend from its Actor and Object classes and the environment's game and config.
local function backend(Actor, Object, game, config)
	Actor = engine.superloadActor(Actor, {game = game, config = config, fs = {}, require = engine.requirer{}})
	return {
		game = game, config = config,
		newActor = function(props)
			local actor = setmetatable(props or {}, Actor)
			actor.inven = {
				[INVEN] = {id = INVEN, name = "INVEN", max = 10},
				[MAINHAND] = {id = MAINHAND, name = "MAINHAND", max = 1, worn = true},
			}
			table.insert(game.party.m_list, actor)
			return actor
		end,
		newObject = function(props) return setmetatable(props, Object) end,
	}
end

local function newConfig() return {settings = {tome = {tinker_auto_switch = true}}} end

function M.simple()
	local game, config = engine.game(), newConfig()
	local Actor, Object = newClass(), newClass()

	function Object:canAttachTinker(tinker)
		return tinker.on_subtype == self.subtype and not self.tinker
	end

	function Actor:getInven(inven) return type(inven) == "table" and inven or self.inven[inven] end
	function Actor:addObject(inven, o)
		inven = self:getInven(inven)
		if #inven >= inven.max then return false end
		table.insert(inven, o)
		return true
	end
	function Actor:removeObject(inven, item) return table.remove(self:getInven(inven), item) end
	function Actor:findInInventoryByObject(inven, o) -- luacheck: ignore 212
		for item, other in ipairs(inven) do if other == o then return o, item end end
	end
	function Actor:findInAllInventoriesByObject(o)
		for id, inven in pairs(self.inven) do
			local found, item = self:findInInventoryByObject(inven, o)
			if found then return found, item, id end
		end
	end
	Actor.sortInven = noop

	function Actor:doWearTinker(wear_inven, wear_item, wear_o, base_inven, base_item, base_o, can_remove)
		base_o = base_o or base_inven[base_item]
		if not self.can_tinker or wear_o.on_subtype ~= base_o.subtype then return end
		if base_o.tinker then
			if not can_remove then return end
			self:addObject(self.INVEN_INVEN, base_o.tinker)
		end
		base_o.tinker = wear_o
		if wear_inven and wear_item then self:removeObject(wear_inven, wear_item) end
		return true, base_o
	end

	function Actor:doWear(inven, item, o, dst)
		dst = dst or self
		dst:removeObject(inven, item)
		local old = self:removeObject(self.INVEN_MAINHAND, 1)
		self:addObject(self.INVEN_MAINHAND, o)
		if not old then return end
		dst:addObject(inven, old)
		if not old.tinker or not config.settings.tome.tinker_auto_switch then return end
		local tinker = old.tinker
		old.tinker = nil
		local found, fitem, finven = dst:findInAllInventoriesByObject(o)
		if not found or not dst:doWearTinker(nil, nil, tinker, dst:getInven(finven), fitem, found, false) then
			dst:addObject(dst.INVEN_INVEN, tinker)
		end
	end

	return backend(Actor, Object, game, config)
end

--- gamecode is support/gamecode.lua.
function M.real(gamecode)
	local game, config = engine.game(), newConfig()
	local Actor, Object = newClass(), newClass()
	local env = engine.env{game = game, config = config}

	-- Checks, messages and side effects that have nothing to do with where a tinker ends up.
	for _, name in ipairs{
		"attr", "actorCheckSustains", "breakLightningSpeed", "breakReloading", "breakStepUp", "fireTalentCheck",
		"getObjectOffslot", "onAddObject", "onRemoveObject", "sortInven", "useEnergy",
	} do Actor[name] = noop end
	function Actor:canWearObject() return true end -- luacheck: ignore 212
	function Actor:getName() return "actor" end -- luacheck: ignore 212
	function Actor:onWear(o) o.wielded = {} end -- luacheck: ignore 212
	function Actor:onTakeoff(o) o.wielded = nil end -- luacheck: ignore 212
	Actor.inven_def = {[INVEN] = {short_name = "INVEN"}, [MAINHAND] = {short_name = "MAINHAND"}}

	define(Actor, gamecode.functions(gamecode.engine("engine/interface/ActorInventory.lua"), {
		"addObject", "findInAllInventoriesByObject", "findInInventoryByObject", "getInven", "invenStackLimit",
		"removeObject", "takeoffObject", "wearObject",
	}, env))
	define(Actor, gamecode.functions(gamecode.tome("mod/class/Actor.lua"), {
		"canUseTinker", "doTakeoffTinker", "doWear", "doWearTinker",
	}, env))

	function Object:getName() return self.name end
	function Object:wornInven() return not self.is_tinker and MAINHAND or nil end
	define(Object, gamecode.functions(gamecode.engine("engine/Entity.lua"), {"check"}, env))
	define(Object, gamecode.functions(gamecode.engine("engine/Object.lua"), {"getNumber", "stackable", "unstack"}, env))
	define(Object, gamecode.functions(gamecode.tome("mod/class/Object.lua"), {"canAttachTinker"}, env))

	return backend(Actor, Object, game, config)
end

return M
