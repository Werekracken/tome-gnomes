-- Character creation: which gnomes exist, their cosmetics, and special class and campaign starts.

local lu = require "vendor.luaunit"
local engine = require "support.engine"

local tests = {}
local needs_embers = {["Tinker Gnome"] = true, ["Iron Gnome"] = true}

function tests.test_every_gnome_offered_exists_and_embers_ones_need_embers()
	for _, embers in ipairs{true, false} do
		local defs = engine.loadBirth{embers = embers}
		local expected = {}
		for name, choice in pairs(defs.race.Gnome.descriptor_choices.subrace) do
			if choice == "allow" and (embers or not needs_embers[name]) then expected[name] = true end
		end
		local actual = {}
		for name in pairs(defs.subrace) do actual[name] = true end
		lu.assertEquals(actual, expected, "Embers: "..tostring(embers))
	end
end

function tests.test_every_cosmetic_has_an_image_and_every_default_is_an_option()
	local function check(def, sex, file)
		local tile = def.copy.moddable_tile:gsub("#sex#", sex:lower())
		local path = "overload/data/gfx/shockbolt/player/"..tile.."/"..file
		local f = io.open(path, "rb")
		lu.assertNotNil(f, "missing "..path)
		f:close()
	end
	for name, def in pairs(engine.loadBirth{embers = true}.subrace) do
		local names = {}
		for _, sex in ipairs{"Female", "Male"} do
			check(def, sex, def.copy.moddable_tile_base)
			for kind, options in pairs(def.cosmetic_options) do
				for _, option in ipairs(options) do
					names[kind..option.name] = true
					if not option.only_for or option.only_for.sex == sex then check(def, sex, option.file..".png") end
				end
			end
		end
		for _, default in ipairs(def.default_cosmetics) do
			lu.assertTrue(names[default[1]..default[2]], name..": "..default[2])
		end
	end
end

function tests.test_a_new_gnome_has_an_intro_and_can_use_every_equipment_slot()
	local defs, _, equipdolls = engine.loadBirth()
	local gnome = defs.race.Gnome
	lu.assertIsString(engine.load("overload/data/texts/intro-"..gnome.copy.starting_intro..".lua", {}))
	lu.assertEquals(engine.hiddenSlots(gnome.body, equipdolls[gnome.copy.equipdoll]), {})
end

function tests.test_gnomes_can_be_played_in_campaigns_that_limit_races()
	local limited, open = {descriptor_choices = {race = {__ALL__ = "disallow"}}}, {}
	engine.loadBirth{worlds = {limited, open}}
	lu.assertEquals(limited.descriptor_choices.race.Gnome, "allow")
	lu.assertNil(open.descriptor_choices)
end

function tests.test_each_class_runs_its_own_start_seeing_a_human()
	-- Two classes that the addon wraps, plus one with no start check. Others are missing, like an absent DLC.
	local log = {}
	local function class(name)
		return {copy = {class_start_check = function(self) table.insert(log, name.." saw "..self.descriptor.race) end}}
	end
	local subclass = {Demonologist = class("Demonologist"), Doombringer = class("Doombringer"), ["Writhing One"] = {copy = {}}}
	engine.loadBirth{existing = {subclass = subclass}}

	local gnome, elf = {descriptor = {race = "Gnome"}}, {descriptor = {race = "Elf"}}
	subclass.Demonologist.copy.class_start_check(gnome)
	subclass.Doombringer.copy.class_start_check(gnome)
	subclass.Doombringer.copy.class_start_check(elf)

	lu.assertEquals(log, {"Demonologist saw Human", "Doombringer saw Human", "Doombringer saw Elf"})
	lu.assertEquals(gnome.descriptor.race, "Gnome")
	lu.assertEquals(elf.descriptor.race, "Elf")
end

function tests.test_gnomes_start_in_kruk_in_the_embers_campaign()
	local checked = {}
	local orcs = {copy = {before_starting_zone = function(self) table.insert(checked, self) end}}
	engine.loadBirth{existing = {world = {Orcs = orcs}}}

	local gnome, orc = {descriptor = {race = "Gnome"}}, {descriptor = {race = "Orc"}}
	orcs.copy.before_starting_zone(gnome)
	orcs.copy.before_starting_zone(orc)

	lu.assertEquals(gnome.starting_zone, "orcs+town-kruk")
	lu.assertEquals(gnome.faction, "kruk-pride") -- otherwise the town attacks them
	lu.assertNil(orc.starting_zone)
	lu.assertEquals(#checked, 2) -- the campaign's own check still runs
end

return tests
