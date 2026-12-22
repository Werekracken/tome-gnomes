-- The gnomish golem: who gets it, its talent trees, and Golem Power's Steamsaw Mastery.

local lu = require "vendor.luaunit"
local engine = require "support.engine"

local tests = {}
local noop = function() end

local function newGolem(props)
	local golem = {
		equipdoll = "alchemist_golem", levels = {},
		talents_types = {["golem/fighting"] = true, ["golem/arcane"] = true},
		talents_types_mastery = {["golem/fighting"] = 0.3, ["golem/arcane"] = 0.3},
		learnTalent = function(self, id) self.levels[id] = (self.levels[id] or 0) + 1 end,
		unlearnTalent = function(self, id) self.levels[id] = self.levels[id] - 1 end,
	}
	for k, v in pairs(props or {}) do golem[k] = v end
	return golem
end

-- The addon's golem talents, where ToME's own Refit Golem creates the given golem.
local function talents(golem)
	return engine.superloadGolemancy{
		T_REFIT_GOLEM = {invoke_golem = function(self) self.alchemy_golem = golem end},
		-- ToME removes the golem when the last point is taken out.
		T_GOLEM_POWER = {on_learn = noop, on_unlearn = function(self) if self.last_point then self.alchemy_golem = nil end end},
	}
end

local function invoke(descriptor, golem)
	golem = golem or newGolem()
	local t = talents(golem)
	local master = {descriptor = descriptor}
	t.T_REFIT_GOLEM.invoke_golem(master, t.T_REFIT_GOLEM)
	return golem, master, t.T_GOLEM_POWER
end

local function gnome(subrace) return {race = "Gnome", subrace = subrace} end

function tests.test_gnomes_get_the_gnomish_golem()
	local golem = invoke(gnome("Shifty Gnome"))
	lu.assertEquals(golem.equipdoll, "gnolemdolly")
	lu.assertEquals(golem.body.HEAD, 1)
	-- The stock trees start locked instead.
	lu.assertIs(golem.talents_types["golem/fighting"], false)
	lu.assertEquals(golem.talents_types_mastery["golem/fighting"], 0)
end

function tests.test_others_keep_the_stock_golem()
	for name, descriptor in pairs{human = {race = "Human"}, npc_without_descriptor = false} do
		local golem = invoke(descriptor or nil)
		lu.assertEquals(golem.equipdoll, "alchemist_golem", name)
		lu.assertIs(golem.talents_types["golem/fighting"], true, name)
	end
end

function tests.test_variant_golems_keep_their_own_tree_and_mastery()
	for _, tree in ipairs{"golem/drolem", "golem/glass"} do
		local golem = invoke(gnome("Shifty Gnome"), newGolem{
			talents_types = {["golem/fighting"] = true, [tree] = true},
			talents_types_mastery = {["golem/fighting"] = 0.3, [tree] = 0.3},
		})
		lu.assertIs(golem.talents_types[tree], true, tree)
		lu.assertEquals(golem.talents_types_mastery[tree], 0.3, tree)
	end
end

function tests.test_only_tinker_gnome_golems_can_use_tinkers()
	local golem = invoke(gnome("Tinker Gnome"))
	lu.assertEquals(golem.can_tinker, {steamtech = 1})
	lu.assertEquals(golem.levels, {T_STEAM_POOL = 1}) -- no free Steamsaw Mastery

	golem = invoke(gnome("Garden Gnome"))
	lu.assertNil(golem.can_tinker)
	lu.assertEquals(golem.levels, {})
end

function tests.test_golem_power_gives_and_takes_steamsaw_mastery_point_for_point()
	local golem, master, power = invoke(gnome("Tinker Gnome"))
	for _ = 1, 3 do power.on_learn(master, power) end
	lu.assertEquals(golem.levels.T_STEAMSAW_MASTERY, 3)

	power.on_unlearn(master, power)
	power.on_unlearn(master, power)
	master.last_point = true
	power.on_unlearn(master, power)
	lu.assertEquals(golem.levels.T_STEAMSAW_MASTERY, 0)
end

function tests.test_golem_power_gives_nobody_else_steamsaw_mastery()
	for name, descriptor in pairs{other_gnome = gnome("Iron Gnome"), npc_without_descriptor = false} do
		local golem, master, power = invoke(descriptor or nil)
		power.on_learn(master, power)
		power.on_unlearn(master, power)
		lu.assertNil(golem.levels.T_STEAMSAW_MASTERY, name)
	end
	-- A Tinker Gnome whose golem doesn't exist yet.
	local _, master, power = invoke(gnome("Tinker Gnome"))
	master.alchemy_golem = nil
	power.on_learn(master, power)
	power.on_unlearn(master, power)
end

return tests
