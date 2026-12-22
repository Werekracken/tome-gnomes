-- Runs the tests: luajit tests/run.lua [unit|integration] [LuaUnit options]
-- With no suite named, runs both. Run it from the repo root. See TESTING.md.

package.path = "./tests/?.lua;"..package.path
local lu = require "vendor.luaunit"
local gamecode = require "support.gamecode"
local inventory = require "support.inventory"

local suites = {
	unit = {"unit.loading", "unit.golem", "unit.visuals", "unit.birth", "unit.talents"},
	integration = {"integration.game_assumptions"},
}

-- Scenarios run in both suites: on a short imitation of ToME's code, and on ToME's own.
local scenarios = {"tinkers"}
local backends = {
	unit = inventory.simple,
	integration = function()
		gamecode.need() -- each test's setUp calls this, so without the game the tests fail
		return inventory.real(gamecode)
	end,
}

-- LuaUnit reads its own options from arg, so take the suite name out of it.
local names = {"unit", "integration"}
if suites[arg[1]] then names = {table.remove(arg, 1)} end

for _, suite in ipairs(names) do
	for _, file in ipairs(suites[suite]) do
		-- Each file returns a table of tests. LuaUnit finds them as globals named Test...
		_G["Test_"..file:gsub("%.", "_")] = require(file)
	end
	for _, name in ipairs(scenarios) do
		-- A scenario file returns a function that makes the table of tests for a backend.
		_G["Test_"..suite.."_"..name] = require("scenarios."..name)(backends[suite])
	end
end

os.exit(lu.LuaUnit.run())
