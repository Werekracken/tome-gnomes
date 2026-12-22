-- Golem sprites: the glass golem's misplaced images, and where effects are drawn.

local lu = require "vendor.luaunit"
local engine = require "support.engine"

local tests = {}

-- An Actor class with the addon's changes, where only the listed image files exist.
local function newClass(images)
	local exists = {}
	for _, image in ipairs(images or {}) do exists["/gfx/"..image] = true end
	local class = engine.superloadActor({
		updateModdableTile = function() end,
		attachementSpot = function(self) return self.attachement_spots end,
	}, {
		fs = {exists = function(path) return exists[path] or false end},
		require = engine.requirer{["engine.Tiles"] = {prefix = "/gfx/"}},
	})
	class.__index = class
	return class
end

local function imageAfterUpdate(tile, image, existing)
	local actor = setmetatable({moddable_tile = tile, add_mos = {{image = image}}}, newClass(existing))
	actor:updateModdableTile()
	return actor.add_mos[1].image
end

function tests.test_glass_golem_images_are_found_in_their_subfolder()
	local dir = "player/glass_golem/"
	lu.assertEquals(imageAfterUpdate("glass_golem", dir.."saw.png", {dir.."embers/saw.png"}), dir.."embers/saw.png")
	lu.assertEquals(imageAfterUpdate("glass_golem", dir.."dynamo.png", {dir.."special/dynamo.png"}), dir.."special/dynamo.png")
end

function tests.test_other_images_are_left_alone()
	local dir = "player/glass_golem/"
	-- Already in the right place, or missing everywhere.
	lu.assertEquals(imageAfterUpdate("glass_golem", dir.."saw.png", {dir.."saw.png", dir.."embers/saw.png"}), dir.."saw.png")
	lu.assertEquals(imageAfterUpdate("glass_golem", dir.."saw.png", {}), dir.."saw.png")
	-- Another sprite.
	lu.assertEquals(imageAfterUpdate("runic_golem", dir.."saw.png", {dir.."embers/saw.png"}), dir.."saw.png")
end

function tests.test_gnomish_golems_get_attachment_spots_that_exist()
	local dolls = {}
	engine.load("overload/data/gfx/shockbolt/attachements-gnomes.lua", engine.env{dolls = dolls})
	local class = newClass()
	local gnome = {descriptor = {race = "Gnome"}}

	for _, tile in ipairs{"runic_golem", "glass_golem"} do
		local golem = setmetatable({is_alchemist_golem = 1, summoner = gnome, moddable_tile = tile}, class)
		-- ToME names the spots dolls_<doll>_<variant>.
		local doll, variant = golem:attachementSpot("hand1"):match("^dolls_(.+)_(%w+)$")
		lu.assertNotNil(dolls[doll] and dolls[doll][variant] and dolls[doll][variant].hand1, tile)
	end
end

function tests.test_other_actors_keep_their_own_attachment_spots()
	local class = newClass()
	local human = {descriptor = {race = "Human"}}
	local golem = setmetatable({is_alchemist_golem = 1, summoner = human, moddable_tile = "runic_golem"}, class)
	lu.assertNil(golem:attachementSpot("hand1"))

	golem = setmetatable({is_alchemist_golem = 1, summoner = {descriptor = {race = "Gnome"}},
		moddable_tile = "runic_golem", attachement_spots = "another_addon"}, class)
	lu.assertEquals(golem:attachementSpot("hand1"), "another_addon")
end

return tests
