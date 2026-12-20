-- Attachment spots for gnomish golems, used by superload/mod/class/Actor.lua.
-- ToME loads every attachements-*.lua in the tileset folder after its own attachements.lua.
-- The stock Construct (runic golem) spots do not match the golem sprite: its hands are put near the
-- middle of the chest. These were measured from the base_01.png sprites, scaled to 64.

-- player/runic_golem
dolls.gnome_runic_golem = dolls.gnome_runic_golem or {}
dolls.gnome_runic_golem.all = { base=64,
	back = {x=32, y=24},
	belly = {x=33, y=36},
	feet = {x=33, y=62},
	hand1 = {x=10, y=39},
	hand2 = {x=55, y=39},
	head = {x=32, y=9},
	shoulder1 = {x=21, y=23},
	shoulder2 = {x=44, y=22},
}

-- player/glass_golem (Forbidden Cults)
dolls.gnome_glass_golem = dolls.gnome_glass_golem or {}
dolls.gnome_glass_golem.all = { base=64,
	back = {x=32, y=16},
	belly = {x=32, y=30},
	feet = {x=32, y=62},
	hand1 = {x=10, y=38},
	hand2 = {x=52, y=37},
	head = {x=32, y=4},
	shoulder1 = {x=17, y=12},
	shoulder2 = {x=47, y=12},
}
