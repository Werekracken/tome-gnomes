-- ToME - Tales of Maj'Eyal
-- Copyright (C) 2009 - 2016 Nicolas Casalini
--
-- This program is free software: you can redistribute it and/or modify
-- it under the terms of the GNU General Public License as published by
-- the Free Software Foundation, either version 3 of the License, or
-- (at your option) any later version.
--
-- This program is distributed in the hope that it will be useful,
-- but WITHOUT ANY WARRANTY; without even the implied warranty of
-- MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the
-- GNU General Public License for more details.
--
-- You should have received a copy of the GNU General Public License
-- along with this program.  If not, see <http://www.gnu.org/licenses/>.
--
-- Nicolas Casalini "DarkGod"
-- darkgod@te4.org

local _M = loadPrevious(...)
---------------------------------------------

require "engine.Game"

invoke_golem_old = Talents.talents_def.T_REFIT_GOLEM.invoke_golem
Talents.talents_def.T_REFIT_GOLEM.invoke_golem = function(self, t, birth) --luacheck: ignore 212
	invoke_golem_old(self, t)

	if self.descriptor.race == "Gnome" then
	--if game.party:findMember{main=true}.descriptor.race == "Gnome" then
		self.alchemy_golem.equipdoll = "gnolemdolly"
		self.alchemy_golem.no_points_on_levelup = function(self) --luacheck: ignore 432
			self.unused_stats = self.unused_stats + 2
			if self.level >= 2 and self.level % 2 == 0 then self.unused_talents = self.unused_talents + 1 end
			if self.level >= 2 and self.level % 4 == 0 then self.unused_generics = self.unused_generics + 1 end
			if self.level == 20 or self.level == 34 then self.unused_talents_types = self.unused_talents_types + 1 end
		end
		self.alchemy_golem.unused_talents_types = 2
		self.alchemy_golem.unused_stats = 2
		self.alchemy_golem.unused_talents = 1
		self.alchemy_golem.unused_generics = 1
		self.alchemy_golem.body = { INVEN = 1000, QS_MAINHAND = 1, QS_OFFHAND = 1, MAINHAND = 1, OFFHAND = 1, BODY=1, LITE = 1, HEAD = 1, CLOAK = 1, HANDS = 1, BELT = 1, FEET = 1, GEM={max = 2, stack_limit = 1} }
		self.alchemy_golem.size_category = 3
		-- Remember the stock trees so variant trees (Drolem, glass golem, ...) can be kept below.
		local stock_types = self.alchemy_golem.talents_types or {}
		local stock_mastery = self.alchemy_golem.talents_types_mastery or {}
		self.alchemy_golem.talents_types = {
			-- generics
			["technique/conditioning"] = false,
			["technique/thuggery"] = false,
			-- class
			["golem/fighting"] = false,
			["golem/arcane"] = false,
			["spell/enhancement"] = false,
			["technique/shield-offense"] = false,
		}
		self.alchemy_golem.talents_types_mastery = {
			["golem/fighting"] = 0,
			["golem/arcane"] = 0,
		}
		-- Keep any stock tree not set above, such as golem/drolem or golem/glass, with its original mastery.
		for tt, known in pairs(stock_types) do
			if self.alchemy_golem.talents_types[tt] == nil then
				self.alchemy_golem.talents_types[tt] = known
				self.alchemy_golem.talents_types_mastery[tt] = stock_mastery[tt] or 0
			end
		end

		if self.descriptor.subrace == "Garden Gnome" then
			self.alchemy_golem.power_source = {arcane=true, nature=true}
			self.alchemy_golem.forbid_nature = 0
			self.alchemy_golem.inscription_restrictions = { ["inscriptions/runes"] = true, ["inscriptions/infusions"] = true, }
		end

		if self.descriptor.subrace == "Tinker Gnome" then
			-----
			self.alchemy_golem.steam_regen = 1
			-----
			self.alchemy_golem.power_source = {arcane=true, steam=true}
			self.alchemy_golem.inscription_restrictions = { ["inscriptions/runes"] = true, ["inscriptions/implants"] = true, }
			self.alchemy_golem.can_tinker = {steamtech=1}
			self.alchemy_golem.actor = {
				resolvers.talents{
					-- Steamsaw Mastery comes only from Golem Power points, see below.
					[Talents.T_STEAM_POOL]=1,
				},

			}
			self.alchemy_golem:resolve()
		end
	end
end

---- Golem Power
local learn_old = Talents.talents_def.T_GOLEM_POWER.on_learn
local unlearn_old = Talents.talents_def.T_GOLEM_POWER.on_unlearn

-- Only a Tinker Gnome with a golem gets Steamsaw Mastery from Golem Power.
-- NPCs can learn Golem Power too and may have no descriptor.
local function tinkerGolem(self)
	if self.descriptor and self.descriptor.subrace == "Tinker Gnome" then return self.alchemy_golem end
end

Talents.talents_def.T_GOLEM_POWER.on_learn = function(self, t)
	learn_old(self, t)
	local golem = tinkerGolem(self)
	if golem then
		golem:learnTalent(Talents.T_STEAMSAW_MASTERY, true, nil, {no_unlearn=true})
	end
end
-- The stock on_unlearn already unlearns Refit Golem at level 0, so only the Steamsaw point is handled here.
Talents.talents_def.T_GOLEM_POWER.on_unlearn = function(self, t)
	-- Undo the point given in on_learn. Do it first, because unlearn_old can remove the golem at level 0.
	local golem = tinkerGolem(self)
	if golem then
		golem:unlearnTalent(Talents.T_STEAMSAW_MASTERY, nil, nil, {no_unlearn=true})
	end
	unlearn_old(self, t)
end

---------------------------------------------
return _M