-- The addon loads: init.lua turns on each of its parts, and its hook loads its data.

local lu = require "vendor.luaunit"
local engine = require "support.engine"

local tests = {}

function tests.test_every_part_of_the_addon_is_turned_on_and_loaded()
	local init = engine.env{}
	engine.load("init.lua", init)
	-- ToME ignores a folder that init.lua doesn't turn on, without any error.
	for _, part in ipairs{"data", "hooks", "overload", "superload"} do
		lu.assertTrue(rawget(init, part), part.." isn't turned on in init.lua")
	end

	local hooks, loaded = {}, {}
	local function loader(name)
		-- ToME mounts the data folder as /data-<short_name>/.
		return function(_, path) loaded[name] = path:gsub("^/data%-"..init.short_name.."/", "data/") end
	end
	engine.load("hooks/load.lua", engine.env{
		require = engine.requirer{
			["engine.class"] = {bindHook = function(_, name, f) hooks[name] = f end},
			["engine.Birther"] = {loadDefinition = loader("birth")},
			["engine.interface.ActorTalents"] = {loadDefinition = loader("talents")},
		},
		dofile = function(path) loader("doll")(nil, path) end,
	})
	lu.assertNotNil(hooks["ToME:load"], "nothing is hooked to ToME:load")
	hooks["ToME:load"]()
	-- The other tests load these same files.
	lu.assertEquals(loaded, {
		birth = "data/birth/gnome.lua", talents = "data/talents/talents.lua", doll = "data/gnolemdolly.lua",
	})
end

return tests
