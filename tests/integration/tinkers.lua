-- The same scenarios as the unit tests, but on ToME's own doWear, doWearTinker and inventory code.

local scenarios = require "support.tinker_scenarios"
local inventory = require "support.inventory"
local gamecode = require "support.gamecode"

return scenarios(function()
	gamecode.need()
	return inventory.real(gamecode)
end)
