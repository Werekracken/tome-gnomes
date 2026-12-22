-- Golem sprites: the glass golem's misplaced images, and where effects are drawn.

local lu = require "vendor.luaunit"
local engine = require "support.engine"

local tests = {}

-- An Actor class with the addon's changes, where only the listed image files exist.
local function newClass(images)
	local exists = {}
	for _, image in ipairs(images or {}) do exists["/gfx/"..image] = true end
	local class = engine.superloadActor({
		-- ToME's own part builds the sprite's layers. Not all of them have an image.
		updateModdableTile = function(self) self.add_mos = self.image and {{}, {image = self.image}} end,
		attachementSpot = function(self, kind) return self.attachement_spots, kind end,
	}, {
		fs = {exists = function(path) return exists[path] or false end},
		require = engine.requirer{["engine.Tiles"] = {prefix = "/gfx/"}},
	})
	class.__index = class
	return class
end

function tests.test_glass_golem_images_are_found_in_their_subfolder()
	local dir = "player/glass_golem/"
	local class = newClass{dir.."embers/saw.png", dir.."special/dynamo.png", dir.."base.png"}
	for image, expected in pairs{
		["saw.png"] = "embers/saw.png",
		["dynamo.png"] = "special/dynamo.png",
		["base.png"] = "base.png", -- already in the right place
	} do
		local golem = setmetatable({moddable_tile = "glass_golem", image = dir..image}, class)
		golem:updateModdableTile()
		lu.assertEquals(golem.add_mos[2].image, dir..expected)
	end
	setmetatable({moddable_tile = "glass_golem"}, class):updateModdableTile() -- a sprite with no layers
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
	local gnome, human = {descriptor = {race = "Gnome"}}, {descriptor = {race = "Human"}}
	local function spots(summoner, own_spots)
		local golem = {is_alchemist_golem = 1, summoner = summoner, moddable_tile = "runic_golem", attachement_spots = own_spots}
		return {setmetatable(golem, class):attachementSpot("hand1")}
	end
	-- ToME gives golems none.
	lu.assertEquals(spots(human), {nil, "hand1"})
	lu.assertEquals(spots({}), {nil, "hand1"}) -- an NPC without a descriptor
	lu.assertEquals(spots(gnome, "another_addon"), {"another_addon", "hand1"})
end

return tests
