-- What the addon takes for granted about ToME and its DLCs. A failure means ToME changed something the
-- addon relies on, or that the game or a DLC isn't installed. Runs in the integration suite only.
-- Run these after every ToME update.

local lu = require "vendor.luaunit"
local engine = require "support.engine"
local gamecode = require "support.gamecode"

local tests = {}

function tests.test_the_actor_functions_the_addon_wraps_take_the_same_arguments()
	gamecode.need()
	local actor = gamecode.tome("mod/class/Actor.lua")
	for name, expected in pairs{
		attachementSpot = "kind, particle",
		doWear = "inven, item, o, dst, force_inven, force_item",
		doWearTinker = "wear_inven, wear_item, wear_o, base_inven, base_item, base_o, can_remove",
		updateModdableTile = "",
	} do
		local _, params = gamecode.source(actor, name)
		lu.assertEquals(params, expected, name)
	end
end

function tests.test_the_golem_talents_the_addon_wraps_still_work_the_same_way()
	gamecode.need()
	local golemancy = gamecode.tome("data/talents/spells/golemancy.lua")
	local function talent(name)
		return assert(golemancy:match('\nnewTalent{%s*name = "'..name..'".-\n}'), "no talent "..name)
	end

	gamecode.assertHas(talent("Refit Golem"), "invoke_golem = function(self, t)", "Refit Golem")
	gamecode.assertHas(talent("Refit Golem"), "self.alchemy_golem = ", "Refit Golem")
	local power = talent("Golem Power")
	gamecode.assertHas(power, "on_learn = function(self, t)", "Golem Power")
	gamecode.assertHas(power, "on_unlearn = function(self, t)", "Golem Power")
	-- The golem properties the addon recognizes it by.
	gamecode.assertHas(golemancy, "is_alchemist_golem = 1")
	gamecode.assertHas(golemancy, 'moddable_tile = "runic_golem"')
end

function tests.test_every_talent_and_tree_the_addon_names_exists()
	gamecode.need("cults", "orcs")
	local game = gamecode.tome("data/talents")
		..gamecode.dlc("cults", "tome-cults/data/talents")..gamecode.dlc("orcs", "tome-orcs/data/talents")

	local trees, talents = {["spell/ensorcelled-utility"] = true}, {} -- that tree is the addon's own
	for definition in game:gmatch("newTalentType(%b{})") do
		trees[definition:match('[%s{,]type%s*=%s*"([^"]+)"') or ""] = true
	end
	for name, rest in game:gmatch('newTalent%s*{%s*name%s*=%s*"([^"]+)"([^\n]*\n[^\n]*)') do
		name = rest:match('short_name%s*=%s*"([^"]+)"') or name
		talents["T_"..name:upper():gsub("[ ']", "_")] = true -- as in ToME's ActorTalents:newTalent
	end

	local missing = {}
	local function checkTrees(types)
		for tree in pairs(types) do if not trees[tree] then missing[tree] = true end end
	end
	for _, def in pairs(engine.loadBirth{embers = true}.subrace) do checkTrees(def.talents_types) end
	local master = {descriptor = {race = "Gnome"}}
	engine.superloadGolemancy{
		T_GOLEM_POWER = {}, T_REFIT_GOLEM = {invoke_golem = function(self) self.alchemy_golem = {} end},
	}.T_REFIT_GOLEM.invoke_golem(master)
	checkTrees(master.alchemy_golem.talents_types)
	checkTrees{["golem/drolem"] = true, ["golem/glass"] = true} -- the variants it keeps

	for _, path in ipairs{"data/birth/gnome.lua", "superload/data/talents/spells/golemancy.lua"} do
		local f = assert(io.open(path))
		for id in f:read("*a"):gmatch("[.%[](T_[A-Z_]+)") do
			if not talents[id] then missing[id] = true end
		end
		f:close()
	end
	lu.assertEquals(missing, {})
end

function tests.test_everything_a_new_gnome_starts_with_exists()
	gamecode.need("orcs")
	-- gamecode fails if there is no such file. Names such as orcs+town-kruk are a DLC's.
	local function check(path, name)
		local dlc, short = name:match("^(%w+)%+(.+)$")
		if dlc then gamecode.dlc(dlc, "tome-"..dlc.."/data/"..path:format(short)) else gamecode.tome("data/"..path:format(name)) end
	end
	local orcs = {copy = {}}
	local start = engine.loadBirth{existing = {world = {Orcs = orcs}}}.race.Gnome.copy
	local kruk_start = {descriptor = {race = "Gnome"}}
	orcs.copy.before_starting_zone(kruk_start)
	for _, gnome in ipairs{start, kruk_start} do
		check("zones/%s/zone.lua", gnome.starting_zone)
		check("quests/%s.lua", gnome.starting_quest)
	end

	local inscriptions = {}
	for name in gamecode.tome("data/talents/misc/inscriptions.lua"):gmatch('\n\tname = "([^"]+)"') do
		inscriptions[name:upper():gsub(" ", "_")] = true -- as in ToME's newInscription
	end
	local f = assert(io.open("data/birth/gnome.lua"))
	for name in f:read("*a"):gmatch('resolvers%.inscription%("([^"]+)"') do lu.assertTrue(inscriptions[name], name) end
	f:close()
end

function tests.test_the_classes_with_a_special_start_still_have_one()
	gamecode.need("ashes", "cults")
	local births = gamecode.dlc("ashes", "tome-ashes-urhrok/data/birth")..gamecode.dlc("cults", "tome-cults/data/birth")
	local _, lookups = engine.loadBirth()
	local checked = 0
	for _, lookup in ipairs(lookups) do
		if lookup.type == "subclass" then
			local class = births:match('\nnewBirthDescriptor%s*{%s*type = "subclass",%s*name = "'..lookup.name..'".-\n}')
			lu.assertNotNil(class, lookup.name)
			gamecode.assertHas(class, "class_start_check = ", lookup.name)
			checked = checked + 1
		end
	end
	lu.assertEquals(checked, 4)
end

function tests.test_glass_golem_images_are_still_in_the_subfolders_the_addon_looks_in()
	gamecode.need("cults")
	-- If one fails because the images moved to player/glass_golem/, the addon's fix isn't needed any more.
	local images = {}
	for path in gamecode.list("cults"):gmatch("/player/glass_golem/([^\n]+%.png)") do images[path] = true end
	for _, dir in ipairs{"embers/", "special/"} do
		local misplaced = false
		for path in pairs(images) do
			if path:sub(1, #dir) == dir and not images[path:sub(#dir + 1)] then misplaced = true end
		end
		lu.assertTrue(misplaced, dir)
	end
end

return tests
