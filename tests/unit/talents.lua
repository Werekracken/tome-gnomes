-- The Ensorcelled Utility tree: it loads, its tooltips can be built, and its talents work when used.

local lu = require "vendor.luaunit"
local engine = require "support.engine"

local tests = {}
local noop = function() end

-- The addon's talents by name, where target (if any) stands on every tile.
local function loadTalents(target)
	local talents, trees = {}, {}
	local talent_env = {damDesc = function(_, _, damage) return damage end}
	for i = 1, 5 do talent_env["spells_req"..i], talent_env["spells_req_high"..i] = {}, {} end

	local env
	env = engine.env{
		Talents = {main_env = talent_env, talents_types_def = {}},
		DamageType = {
			COLD = "COLD", FIRE = "FIRE", FIREKNOCKBACK = "FIREKNOCKBACK",
			get = function(_, damage_type)
				return {projector = function() if target then target.hit_by = damage_type end end}
			end,
		},
		Map = {ACTOR = "actor"},
		game = {level = {map = function() return target end}, playSoundNear = noop, logSeen = noop},
		rng = {percent = function() return true end},
		newTalentType = function(def) trees[def.type] = true end,
		newTalent = function(def)
			table.insert(talents, def)
			talents[def.name] = def
		end,
		load = function(path) engine.load(path:gsub("^/data%-gnomes/", "data/"), env) end,
	}
	engine.load("data/talents/talents.lua", env)
	return talents, trees
end

local function newCaster()
	local caster = {
		values = {}, -- bonuses in effect, by name
		getTarget = function() return 1, 1 end,
		getTalentTarget = function(self, t) return t.target(self, t) end,
		project = function(_, _, x, y, f) f(x, y) end,
		projectile = function(self, _, _, _, damage_type) self.shot = damage_type end,
		talentTemporaryValue = function(self, _, name, value) self.values[name] = value end,
		addTemporaryValue = function(self, name, value)
			self.values[name] = value
			return "id of "..name
		end,
		removeTemporaryValue = function(self, name, id)
			lu.assertEquals(id, "id of "..name)
			self.values[name] = nil
		end,
	}
	-- Any numbers will do: the tests aren't about balance.
	for _, name in ipairs{
		"combatScale", "combatSpellpower", "combatTalentLimit", "combatTalentScale", "combatTalentSpellDamage",
		"getTalentLevel", "getTalentRange", "spellCrit",
	} do caster[name] = function() return 0.5 end end
	return caster
end

function tests.test_the_tree_loads_and_every_tooltip_can_be_built()
	local talents, trees = loadTalents()
	lu.assertEquals(#talents, 4)
	for i, t in ipairs(talents) do
		lu.assertTrue(trees[t.type[1]], t.name)
		lu.assertEquals(t.type[2], i, t.name)
		lu.assertIsString(t.info(newCaster(), t), t.name) -- fails if its text and values don't match up
	end
end

function tests.test_water_jet_damages_wets_and_stuns()
	local function cast(target)
		local jet = loadTalents(target)["Water Jet"]
		lu.assertTrue(jet.action(newCaster(), jet)) -- otherwise ToME doesn't charge for it
		return target
	end
	local function newTarget(stunnable)
		return {
			EFF_WET = "wet", EFF_STUNNED = "stunned", effects = {},
			setEffect = function(self, effect) self.effects[assert(effect, "no such effect")] = true end,
			canBe = function() return stunnable end,
			getName = function() return "target" end,
		}
	end

	local target = cast(newTarget(true))
	lu.assertEquals(target.hit_by, "COLD")
	lu.assertEquals(target.effects, {wet = true, stunned = true})
	lu.assertEquals(cast(newTarget(false)).effects, {wet = true}) -- immune to stuns
	cast(nil) -- an empty tile
end

function tests.test_the_other_talents_work()
	local talents, caster = loadTalents(), newCaster()

	local push = talents["Fire Push"]
	lu.assertTrue(push.action(caster, push))
	lu.assertEquals(caster.shot, "FIREKNOCKBACK")

	local cushion = talents["Air Cushion"]
	local active = cushion.activate(caster, cushion)
	lu.assertTrue(caster.values.movement_speed > 0)
	lu.assertTrue(caster.values.knockback_immune < 0)
	lu.assertTrue(cushion.deactivate(caster, cushion, active))
	lu.assertEquals(caster.values, {}) -- nothing is left behind

	local proficiency = talents["Magical Proficiency"]
	proficiency.passives(caster, proficiency, {})
	lu.assertNotNil(caster.values.mana_regen)
	lu.assertNotNil(caster.values.resists_pen)
end

return tests
