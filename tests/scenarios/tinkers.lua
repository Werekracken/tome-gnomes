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

	-- Have the golem wear the player's first object.
	local function wear()
		golem:doWear(player.INVEN_INVEN, 1, player:getInven(player.INVEN_INVEN)[1], player)
	end

	function tests.test_attaching_the_players_tinker_takes_it_from_the_player()
		local spikes = newTinker("spikes")
		give(player, spikes)
		give(golem, b.newObject{name = "torch"}) -- in the same slot: the stock code took this instead

		lu.assertTrue((attach(1)))

		lu.assertIs(sword.tinker, spikes)
		lu.assertEquals(pack(player), {})
		lu.assertEquals(pack(golem), {"torch"})
	end

	function tests.test_a_replaced_tinker_goes_to_the_player()
		give(player, newTinker("spikes"))
		attach(1)
		give(player, newTinker("razor"))
		attach(1)

		lu.assertEquals(sword.tinker.name, "razor")
		lu.assertEquals(pack(player), {"spikes"})
		lu.assertEquals(pack(golem), {})
	end

	function tests.test_a_replaced_tinker_stays_with_the_golem_if_the_player_has_no_room()
		give(player, newTinker("spikes"))
		attach(1)
		give(player, newTinker("razor"), b.newObject{name = "torch"})
		player:getInven(player.INVEN_INVEN).max = 1
		attach(1)

		lu.assertEquals(sword.tinker.name, "razor")
		lu.assertEquals(pack(player), {"torch"})
		lu.assertEquals(pack(golem), {"spikes"})
	end

	function tests.test_a_tinker_the_golem_cannot_use_stays_with_the_player()
		golem.can_tinker = nil
		give(player, newTinker("spikes"))

		lu.assertNil((attach(1)))

		lu.assertNil(sword.tinker)
		lu.assertEquals(pack(player), {"spikes"})
	end

	function tests.test_the_golem_can_attach_a_tinker_from_its_own_inventory()
		local spikes = newTinker("spikes")
		give(golem, spikes)

		golem:doWearTinker(golem.INVEN_INVEN, 1, spikes, golem:getInven(golem.INVEN_MAINHAND), 1, nil, true)

		lu.assertIs(sword.tinker, spikes)
		lu.assertEquals(pack(golem), {})
	end

	-- Auto-switch: replacing a weapon moves its tinker to the new one.

	local function replaceSword(new_subtype)
		give(player, newTinker("spikes"))
		attach(1)
		local new = b.newObject{name = "new weapon", type = "weapon", subtype = new_subtype}
		give(player, new)
		wear()
		lu.assertIs(golem:getInven(golem.INVEN_MAINHAND)[1], new)
		return new
	end

	function tests.test_auto_switch_moves_the_tinker_to_the_new_weapon()
		local new = replaceSword("sword")
		lu.assertEquals(new.tinker.name, "spikes")
		lu.assertNil(sword.tinker)
		lu.assertEquals(pack(player), {"sword"})
		lu.assertEquals(pack(golem), {})
	end

	function tests.test_auto_switch_gives_the_player_a_tinker_that_does_not_fit()
		local new = replaceSword("axe")
		lu.assertNil(new.tinker)
		lu.assertNil(sword.tinker)
		lu.assertEquals(pack(player), {"spikes", "sword"})
	end

	function tests.test_without_auto_switch_the_tinker_stays_on_the_old_weapon()
		b.config.settings.tome.tinker_auto_switch = false
		local new = replaceSword("sword")
		lu.assertNil(new.tinker)
		lu.assertEquals(sword.tinker.name, "spikes")
		lu.assertEquals(pack(player), {"sword"})
	end

	return tests
end
