local _M = loadPrevious(...)
---------------------------------------------

local doWearTinker_old = _M.doWearTinker
local doWear_old = _M.doWear
local attachementSpot_old = _M.attachementSpot
local updateModdableTile_old = _M.updateModdableTile

-- Forbidden Cults puts the Glass Golem's Embers art (steamsaws, steamguns, steam packs) in
-- player/glass_golem/embers/, and the arcane dynamo in player/glass_golem/special/, but Embers asks
-- for them in player/glass_golem/, so they never show. Once the sprite is built, point each missing
-- Glass Golem image at the subfolder that has it. This runs after every hook that adds images.
local glass_golem_dirs = {"embers/", "special/"}
function _M:updateModdableTile(...)
	local ret = updateModdableTile_old(self, ...)
	if self.moddable_tile ~= "glass_golem" or not self.add_mos then return ret end

	local prefix = require("engine.Tiles").prefix
	for _, mo in ipairs(self.add_mos) do
		local name = type(mo.image) == "string" and mo.image:match("^player/glass_golem/([^/]+)$")
		if name and not fs.exists(prefix..mo.image) then
			for _, dir in ipairs(glass_golem_dirs) do
				local image = "player/glass_golem/"..dir..name
				if fs.exists(prefix..image) then mo.image = image break end
			end
		end
	end
	return ret
end

-- Talent, effect and equipment visuals (Fiery Hands, Shock Hands, the steam generator's fumes, effects
-- shown over the head, ...) are drawn at attachment spots, which ToME never gives the alchemist golem,
-- so they are silently skipped. Give gnomish golems spots measured from their sprites, defined in
-- overload/data/gfx/shockbolt/attachements-gnomes.lua. The Drolem sprite has none, so it is left alone.
-- Done here, when a spot is asked for, so golems in existing saves get them too.
local golem_spots = {
	runic_golem = "dolls_gnome_runic_golem_all",
	glass_golem = "dolls_gnome_glass_golem_all",
}
-- Spots this addon may have set before, which it can replace: its own, and the stock Construct spots
-- that a test build used.
local own_spots = {dolls_race_runic_golem_all = true}
for _, spots in pairs(golem_spots) do own_spots[spots] = true end

function _M:attachementSpot(kind, particle)
	if self.is_alchemist_golem and (not self.attachement_spots or own_spots[self.attachement_spots])
		and self.summoner and self.summoner.descriptor and self.summoner.descriptor.race == "Gnome" then
		-- Follows the sprite, in case it changes (such as from the golem's cosmetic options).
		self.attachement_spots = golem_spots[self.moddable_tile]
	end
	return attachementSpot_old(self, kind, particle)
end

-- Find the party member whose inventory holds wear_o at inventory wear_inven, slot wear_item.
local function tinkerHolder(self, wear_inven, wear_item, wear_o)
	local inven = self:getInven(wear_inven)
	if inven and inven[wear_item] == wear_o then return self end
	if not game.party then return end
	for _, member in ipairs(game.party.m_list) do
		inven = member:getInven(wear_inven)
		if inven and inven[wear_item] == wear_o then return member end
	end
end

-- Attach wear_o, which holder carries at wear_inven/wear_item, to base_o worn by self. Take the
-- tinker from holder, and give holder any tinker it replaces.
local function wearTinkerFrom(self, holder, wear_inven, wear_item, wear_o, base_inven, base_item, base_o, can_remove)
	if not base_o and base_inven and base_item then base_o = base_inven[base_item] end
	local replaced = base_o and base_o.tinker

	-- Attach without removing anything from the wearer's inventory.
	local ok, ret = doWearTinker_old(self, nil, nil, wear_o, base_inven, base_item, base_o, can_remove)
	if not ok then return ok, ret end

	holder:removeObject(wear_inven, wear_item)

	-- The stock code put the replaced tinker in the wearer's inventory: move it to the holder's.
	if replaced and replaced ~= wear_o then
		local own = self:getInven(self.INVEN_INVEN)
		local _, item = self:findInInventoryByObject(own, replaced)
		if item then
			self:removeObject(self.INVEN_INVEN, item, true)
			-- If the holder has no room, leave it with the wearer as before.
			if not holder:addObject(holder.INVEN_INVEN, replaced) then self:addObject(self.INVEN_INVEN, replaced) end
		end
	end
	holder:sortInven()
	return ok, ret
end

-- The stock doWearTinker always takes the tinker out of the wearer's own inventory. In the golem's
-- equipment dialog the tinker comes from the player's inventory, so the player kept a copy (and
-- whatever sat in the same slot of the golem's inventory was lost instead). When another party
-- member holds the tinker, take it from that member instead.
function _M:doWearTinker(wear_inven, wear_item, wear_o, base_inven, base_item, base_o, can_remove)
	local holder = wear_inven and wear_item and tinkerHolder(self, wear_inven, wear_item, wear_o)
	if not holder or holder == self then
		return doWearTinker_old(self, wear_inven, wear_item, wear_o, base_inven, base_item, base_o, can_remove)
	end
	return wearTinkerFrom(self, holder, wear_inven, wear_item, wear_o, base_inven, base_item, base_o, can_remove)
end

-- With tinker auto-switch on, the stock doWear takes the tinker off the item being replaced and
-- looks for the new item in dst's inventories to put it on. When dst is another actor (the player
-- in the golem's equipment dialog) the new item is worn by self instead, so it is never found and
-- the tinker is left in dst's inventory. Finish the switch here: move that tinker onto the new item.
function _M:doWear(inven, item, o, dst, force_inven, force_item)
	if not dst or dst == self or not config.settings.tome.tinker_auto_switch then
		return doWear_old(self, inven, item, o, dst, force_inven, force_item)
	end

	-- Remember which worn items have tinkers, to spot the one whose tinker the stock code takes off.
	local tinkered = {}
	for _, worn in pairs(self.inven) do
		if worn.worn then
			for _, wo in ipairs(worn) do
				if wo.tinker then tinkered[wo] = wo.tinker end
			end
		end
	end

	doWear_old(self, inven, item, o, dst, force_inven, force_item)

	if o.tinker then return end
	local found, oitem, oinven_id = self:findInAllInventoriesByObject(o)
	local oinven = found and self:getInven(oinven_id)
	if not oinven or not oinven.worn then return end

	local dst_inven = dst:getInven(dst.INVEN_INVEN)
	if not dst_inven then return end
	for base_o, tinker in pairs(tinkered) do
		if not base_o.tinker then
			local _, titem = dst:findInInventoryByObject(dst_inven, tinker)
			if titem and o:canAttachTinker(tinker) then
				wearTinkerFrom(self, dst, dst.INVEN_INVEN, titem, tinker, oinven, oitem, o, false)
				return
			end
		end
	end
end

---------------------------------------------
return _M
