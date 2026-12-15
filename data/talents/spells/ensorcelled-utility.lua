newTalent{
	name = "Magical Proficiency", short_name = "ENSORCELLED_UTILITY_MAGICAL_PROFICIENCY",
	type = {"spell/ensorcelled-utility", 1},
    image = "talents/breath_control.png",
	require = spells_req1,
	points = 5,
	mode = "passive",
	tactical = { BUFF = 2 },
	getMana = function(self, t) return math.floor(self:combatTalentSpellDamage(t, 5, 10)) end,
	getEffectPower = function(self, t) return self:combatTalentSpellDamage(t, 10, 20) end,
	passives = function(self, t, p)
		local mana = t.getMana(self, t)
		self:talentTemporaryValue(p, "mana_regen", mana)
		self:talentTemporaryValue(p, "resists_pen", {[DamageType.COLD] = t.getEffectPower(self, t), [DamageType.FIRE] = t.getEffectPower(self, t)})
	end,
	info = function(self, t)
		local mana = t.getMana(self, t)
		return ([[Increases mana regeneration by %d. Increases Cold and Fire damage penetration by +%d%%.
		These will increase with Spellpower.]]):format(mana, t.getEffectPower(self, t))
	end,
}

newTalent{
	name = "Water Jet", short_name = "ENSORCELLED_UTILITY_WATER_JET",
	type = {"spell/ensorcelled-utility", 2},
    image = "talents/water_jet.png",
	require = spells_req2,
	points = 5,
	mana = 15,
	cooldown = 10,
	range = 10,
	direct_hit = true,
	reflectable = true,
	requires_target = true,
	tactical = { DISABLE = { stun = 1 }, ATTACK = { COLD = 1 } },
	getDamage = function(self, t) return self:combatScale(self:combatSpellpower() * self:getTalentLevel(t), 12, 0, 65, 265, 0.67) end,
	getWetDuration = function(self, t) return 4 end,
	getStunChance = function(self, t) return self:combatTalentLimit(t, 60, 25, 50) end, -- Limit < 60%
	-- Shorter than Blunt Thrust's 2-6 turns, since Water Jet is ranged and needs no staff.
	getStunDuration = function(self, t) return math.floor(self:combatTalentScale(t, 2, 4)) end,
	action = function(self, t)
		local tg = {type="hit", range=self:getTalentRange(t), talent=t}
		local x, y = self:getTarget(tg)
		if not x or not y then return nil end
		local dam = self:spellCrit(t.getDamage(self, t))
		local power = self:combatSpellpower()
		-- Cold damage, always Wet, then a chance to stun.
		-- Wet is applied first, so its halved stun immunity already counts for this stun.
		self:project(tg, x, y, function(px, py)
			DamageType:get(DamageType.COLD).projector(self, px, py, DamageType.COLD, dam)
			local target = game.level.map(px, py, Map.ACTOR)
			if not target or target.dead then return end
			target:setEffect(target.EFF_WET, t.getWetDuration(self, t), {apply_power=power, min_dur=1})
			if not rng.percent(t.getStunChance(self, t)) then return end
			if target:canBe("stun") then
				target:setEffect(target.EFF_STUNNED, t.getStunDuration(self, t), {apply_power=power})
			else
				game.logSeen(target, "%s resists the stun!", target:getName():capitalize())
			end
		end, nil, {type="freeze"})
		game:playSoundNear(self, "talents/ice")
		return true
	end,
	info = function(self, t)
		return ([[Condenses ambient water on a target, inflicting %d cold damage and drenching it, making it Wet for %d turns (halving its stun resistance).
		It also has a %d%% chance to stun the target for %d turns.
		The damage will increase with your Spellpower.]]):
		format(damDesc(self, DamageType.COLD, t.getDamage(self, t)), t.getWetDuration(self, t), t.getStunChance(self, t), t.getStunDuration(self, t))
	end,
}

newTalent{
    name = "Fire Push", short_name = "ENSORCELLED_UTILITY_FIRE_PUSH",
    image = "talents/fire_push.png",
	type = {"spell/ensorcelled-utility", 3},
	require = spells_req3,
	points = 5,
	mana = 30,
	cooldown = 12,
	range = 1,
	reflectable = true,
	requires_target = true,
	tactical = { ATTACK = {FIRE = 1}, CLOSEIN = {knockback = 1.5}, ESCAPE = {knockback = 1.5} },
	target = function(self, t) return {type="bolt", range=self:getTalentRange(t), talent=t} end,
	getDamage = function(self, t) return self:combatTalentSpellDamage(t, 8, 100) end,
	action = function(self, t)
		local tg = self:getTalentTarget(t)
		local x, y = self:getTarget(tg)
		if not x or not y then return nil end
		self:projectile(tg, x, y, DamageType.FIREKNOCKBACK, {dist=4, dam=self:spellCrit(t.getDamage(self, t))})
		game:playSoundNear(self, "talents/flame")
		return true
	end,
	info = function(self, t)
		local damage = t.getDamage(self, t)
		return ([[Pushes the target back 4 grids and does %d fire damage.
		The damage will increase with your Spellpower.]]):format(damDesc(self, DamageType.FIRE, damage))
	end,
}

newTalent{
	name = "Air Cushion", short_name = "ENSORCELLED_UTILITY_AIR_CUSHION",
    image = "talents/windtouched_speed.png",
	type = {"spell/ensorcelled-utility", 4},
	require = spells_req4,
	points = 5,
	mode = "sustained",
	cooldown = 8,
	sustain_mana = 40,
	no_energy = true,
	tactical = { SELF = { ESCAPE = 1 }, CLOSEIN = 1},
	getSpeed = function(self, t) return self:combatTalentScale(t, 0.2, 0.5, 0.75) end,
	getKBVulnerable = function(self, t) return 1 - self:combatTalentLimit(t, 1, 0.55, 0.85) end,
	activate = function(self, t)
		return {
			speed = self:addTemporaryValue("movement_speed", t.getSpeed(self, t)),
			knockback = self:addTemporaryValue("knockback_immune", -t.getKBVulnerable(self, t))
		}
	end,
	deactivate = function(self, t, p) -- luacheck: ignore 212
		self:removeTemporaryValue("movement_speed", p.speed)
		self:removeTemporaryValue("knockback_immune", p.knockback)
		return true
	end,
	info = function(self, t)
		return ([[You magically float just off the ground.
		This increases your movement speed by %d%%.
		It also makes you more vulnerable to being pushed around (-%d%% knockback resistance).]]):
		tformat(t.getSpeed(self, t)*100, t.getKBVulnerable(self, t)*100)
	end,
}