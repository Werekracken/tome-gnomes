-- The Ensorcelled Utility tree loads, and its tooltips can be built.

local lu = require "vendor.luaunit"
local engine = require "support.engine"

local tests = {}

function tests.test_the_tree_loads_and_every_tooltip_can_be_built()
	local talents, trees = {}, {}
	local talent_env = {damDesc = function(_, _, damage) return damage end}
	for i = 1, 5 do talent_env["spells_req"..i], talent_env["spells_req_high"..i] = {}, {} end

	local env
	env = engine.env{
		Talents = {main_env = talent_env, talents_types_def = {}},
		DamageType = {}, Map = {},
		newTalentType = function(def) trees[def.type] = true end,
		newTalent = function(def) table.insert(talents, def) end,
		load = function(path) engine.load(path:gsub("^/data%-gnomes/", "data/"), env) end,
	}
	engine.load("data/talents/talents.lua", env)

	lu.assertEquals(#talents, 4)
	-- Any numbers will do: this catches a tooltip whose text and values don't match up.
	local caster = setmetatable({}, {__index = function() return function() return 1 end end})
	for i, t in ipairs(talents) do
		lu.assertTrue(trees[t.type[1]], t.name)
		lu.assertEquals(t.type[2], i, t.name)
		lu.assertStrContains(t.info(caster, t), "1", nil, nil, t.name)
	end
end

return tests
