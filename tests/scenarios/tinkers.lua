-- What should happen to tinkers when the player equips their golem ("Interact with the Golem"),
-- where the items come from the player's inventory but the golem wears them.
-- Runs in both suites: unit (on simple stubs) and integration (on ToME's own functions). See run.lua.

local lu = require "vendor.luaunit"

--- newBackend: a function returning one of the backends in support/inventory.lua.
return function(newBackend)
	local tests = {}
	local b, player, golem, sword

	-- setUp and tearDown are run by LuaUnit around every test.
	function tests:setUp() -- luacheck: ignore 212
		b = newBackend()
		player = b.newActor()
		golem = b.newActor{can_tinker = {steamtech = 1}}
		sword = b.newObject{name = "sword", type = "weapon", subtype = "sword"}
		golem:addObject(golem.INVEN_MAINHAND, sword)
	end

	local function newTinker(name)
		return b.newObject{name = name, is_tinker = "steamtech", on_subtype = "sword"}
	end

	local function give(actor, ...)
		for _, o in ipairs{...} do assert(actor:addObject(actor.INVEN_INVEN, o)) end
	end

	local function pack(actor)
		local names = {}
		for _, o in ipairs(actor:getInven(actor.INVEN_INVEN)) do table.insert(names, o.name) end
		table.sort(names)
		return names
	end

	-- Attach the player's item-th object to the golem's weapon.
	local function attach(item)
		local tinker = player:getInven(player.INVEN_INVEN)[item]
		return golem:doWearTinker(player.INVEN_INVEN, item, tinker, golem:getInven(golem.INVEN_MAINHAND), 1, nil, true)
	end

	function tests.test_attaching_a_tinker_takes_it_from_the_player_and_gives_back_the_old_one()
		give(golem, b.newObject{name = "torch"}) -- in the same slot: the stock code took this instead
		give(player, newTinker("spikes"))
		lu.assertTrue((attach(1)))
		lu.assertEquals(sword.tinker.name, "spikes")
		lu.assertEquals(pack(player), {})

		give(player, newTinker("razor"))
		attach(1)
		lu.assertEquals(sword.tinker.name, "razor")
		lu.assertEquals(pack(player), {"spikes"})
		lu.assertEquals(pack(golem), {"torch"})
	end

	function tests.test_a_tinker_the_golem_cannot_use_stays_with_the_player()
		golem.can_tinker = nil
		give(player, newTinker("spikes"))

		lu.assertNil((attach(1)))

		lu.assertNil(sword.tinker and sword.tinker.name)
		lu.assertEquals(pack(player), {"spikes"})
	end

	-- Everyone's tinkers and equipment go through the addon's code, not only golems'.
	function tests.test_the_players_own_equipment_works_as_usual()
		player.can_tinker = {steamtech = 1}
		player:addObject(player.INVEN_MAINHAND, b.newObject{name = "old", type = "weapon", subtype = "sword"})
		local weapon, spikes = player:getInven(player.INVEN_MAINHAND), newTinker("spikes")
		give(player, spikes)
		player:doWearTinker(player.INVEN_INVEN, 1, spikes, weapon, 1, nil, true)
		lu.assertEquals(weapon[1].tinker.name, "spikes")
		lu.assertEquals(pack(player), {})

		local new = b.newObject{name = "new", type = "weapon", subtype = "sword"}
		give(player, new)
		player:doWear(player.INVEN_INVEN, 1, new)
		lu.assertEquals(weapon[1].name, "new")
		lu.assertEquals(new.tinker.name, "spikes")
		lu.assertEquals(pack(player), {"old"})
	end

	function tests.test_auto_switch_moves_the_tinker_to_the_golems_new_weapon()
		give(player, newTinker("spikes"))
		attach(1)
		local new = b.newObject{name = "new", type = "weapon", subtype = "sword"}
		give(player, new)
		golem:doWear(player.INVEN_INVEN, 1, new, player)

		lu.assertEquals(golem:getInven(golem.INVEN_MAINHAND)[1].name, "new")
		lu.assertEquals(new.tinker.name, "spikes")
		lu.assertNil(sword.tinker and sword.tinker.name)
		lu.assertEquals(pack(player), {"sword"})
		lu.assertEquals(pack(golem), {})
	end

	return tests
end
