-- Runs the tests: luajit tests/run.lua [unit|integration] [LuaUnit options]
-- With no suite named, runs both. Run it from the repo root. See TESTING.md.

package.path = "./tests/?.lua;"..package.path
local lu = require "vendor.luaunit"

local suites = {
	unit = {"unit.tinkers", "unit.golem", "unit.visuals", "unit.birth", "unit.talents"},
	integration = {"integration.game", "integration.tinkers"},
}

-- LuaUnit reads its own options from arg, so take the suite name out of it.
local names = {"unit", "integration"}
if suites[arg[1]] then names = {table.remove(arg, 1)} end

for _, suite in ipairs(names) do
	for _, file in ipairs(suites[suite]) do
		-- Each file returns a table of tests. LuaUnit finds them as globals named Test...
		_G["Test_"..file:gsub("%.", "_")] = require(file)
	end
end

os.exit(lu.LuaUnit.run())
