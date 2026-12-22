-- ToME embeds LuaJIT (Lua 5.1).
std = "luajit"
codes = true
max_line_length = false
ignore = {"213"} -- unused loop variable
exclude_files = {".luarocks", ".install", "tests/vendor"}

-- What ToME provides to addon files. Any other undefined name is reported, which catches typos:
-- add a name here only after checking that ToME really defines it where the file is loaded.
read_globals = {
	"_t", "config", "fs", "game", "loadPrevious", "resolvers", "rng", "string.tformat",
	-- Birth descriptors
	"ActorTalents", "Birther", "getBirthDescriptor", "newBirthDescriptor",
	-- Talents
	"DamageType", "Map", "newTalent", "newTalentType",
}

files["superload/data/talents"] = {globals = {"Talents"}}
files["overload/data/gfx"] = {globals = {"dolls"}}

-- Talent files share an environment: talents.lua defines these for the files that it loads.
local talent_helpers = {
	"damDesc", "spells_req1", "spells_req2", "spells_req3", "spells_req4", "spells_req5",
	"spells_req_high1", "spells_req_high2", "spells_req_high3", "spells_req_high4", "spells_req_high5",
}
files["data/talents"] = {read_globals = {"Talents"}}
files["data/talents/talents.lua"] = {globals = talent_helpers}
files["data/talents/spells"] = {read_globals = talent_helpers}

-- ToME reads the addon's description from init.lua's globals.
files["init.lua"] = {globals = {
	"long_name", "short_name", "for_module", "version", "addon_version", "weight", "author", "tags",
	"homepage", "description", "overload", "superload", "hooks", "data",
}}
