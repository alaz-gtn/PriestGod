local _, ns = ...
local L = ns.L

-- Every rank of each buff: the name covers them all, the ids say which you know. In Forever
-- Fortitude and Divine Spirit last an hour, and Divine Spirit is a trainer's spell from level 30
-- (with ranks at 40, 50 and 60), not a talent any more
local SPELLS = {
	fortitude = { 1243, 1244, 1245, 2791, 10937, 10938 }, -- Power Word: Fortitude
	prayerFortitude = { 21562, 21564 }, -- Prayer of Fortitude
	innerFire = { 588, 7128, 602, 1006, 10951, 10952 }, -- Inner Fire
	spirit = { 14752, 14818, 14819, 27841 }, -- Divine Spirit
	prayerSpirit = { 27681 }, -- Prayer of Spirit
	shadow = { 976, 10957, 10958 }, -- Shadow Protection
	prayerShadow = { 27683 }, -- Prayer of Shadow Protection
	weakness = { 2652, 19261, 19262, 19264, 19265, 19266 }, -- Touch of Weakness (Undead)
	shadowguard = { 18137, 19308, 19309, 19310, 19311, 19312 }, -- Shadowguard (Troll)
	shadowform = { 15473 }, -- Shadowform (Shadow talent)
}
ns.BUFF_SPELLS = SPELLS
-- Which reminder each buff answers for
local SLOT = {
	fortitude = "fortitude", prayerFortitude = "fortitude",
	innerFire = "innerFire",
	spirit = "spirit", prayerSpirit = "spirit",
	shadow = "shadow", prayerShadow = "shadow",
	weakness = "racial", shadowguard = "racial",
	shadowform = "shadowform",
}
local SLOTS = { "fortitude", "innerFire", "spirit", "shadow", "racial", "shadowform", "food" }
-- The reminders, left to right: the setting that turns each on, and what a click casts (the
-- first of them you know). The single-target spell: a Prayer needs a candle
local REMINDERS = {
	{ slot = "fortitude", cast = { "fortitude" } },
	{ slot = "innerFire", cast = { "innerFire" } },
	{ slot = "spirit", cast = { "spirit" } },
	{ slot = "shadow", cast = { "shadow" } },
	{ slot = "racial", cast = { "weakness", "shadowguard" } }, -- your race's own, cast on yourself
	{ slot = "shadowform", cast = { "shadowform" } },
}
-- How long each lasts until the game says otherwise (Forever's own tooltips)
local DURATION = {
	fortitude = 3600, prayerFortitude = 3600, innerFire = 600, spirit = 3600, prayerSpirit = 3600,
	shadow = 600, prayerShadow = 1200, weakness = 600, shadowguard = 600, shadowform = math.huge,
}
-- Every Well Fed has this name; in Forever cooked food also gives +5% XP from kills
local WELL_FED = 19705
-- The icons, as HunterGod's: all the same size, side by side, always centred on one point
local SIZE, GAP = 40, 10
local DEFAULT_POINT = { "CENTER", "CENTER", 0, 180 } -- above your character
local ACCENT = ns.ACCENT

local db
local byName = {} -- buff name -> key
local wellFedName
-- Well Fed in lower case: what the game calls it, and the English and your language's words in
-- case Forever names the buff otherwise
local fedWords = { "well fed" }
local known = {} -- by key: what you've learned
-- By slot: GetTime() when it runs out (math.huge for no end), false when it isn't on you,
-- nil while the addon hasn't seen your buffs yet
local ends = {}
local wearing = {} -- by slot: the key of the buff that's on you
local lasts = {} -- by key: how long it lasts, as the game said last time
local inCombat = false
local fighting = false -- from the start of a fight until its end: no button comes back meanwhile
local row, food
local icons = {}
local UpdateExtras

local function Learn()
	wipe(byName)
	for key, ids in pairs(SPELLS) do
		local name = ns.SpellName(ids[1])
		if name then byName[name] = key end
		known[key] = ns.Knows(ids)
	end
	wellFedName = ns.SpellName(WELL_FED)
	fedWords = { "well fed", strlower(L.WELL_FED) }
	if wellFedName then fedWords[#fedWords + 1] = strlower(wellFedName) end
end

local function IsFedName(name)
	if type(name) ~= "string" then return false end
	local low = strlower(name)
	for _, word in ipairs(fedWords) do
		if low == word then return true end
	end
	return false
end

local function AurasHidden()
	return C_Secrets and C_Secrets.ShouldAurasBeSecret and C_Secrets.ShouldAurasBeSecret()
end
ns.AurasHidden = AurasHidden

-- Reads your buffs; false when the game hides them (in combat, in Forever). Then what you
-- cast keeps the count
local function Scan()
	if AurasHidden() or not (C_UnitAuras and C_UnitAuras.GetAuraDataByIndex) then return false end
	local found = {}
	for i = 1, 40 do
		local aura = C_UnitAuras.GetAuraDataByIndex("player", i, "HELPFUL")
		if not aura then break end
		if ns.IsSecret(aura) or ns.IsSecret(aura.name) or ns.IsSecret(aura.expirationTime) then return false end
		local key = byName[aura.name]
		local slot = key and SLOT[key] or (IsFedName(aura.name) and "food")
		if slot and not found[slot] then
			local duration = aura.duration
			if key and type(duration) == "number" and not ns.IsSecret(duration) and duration > 0 then
				lasts[key] = duration
			end
			local expires = aura.expirationTime
			found[slot] = { key = key, ends = type(expires) == "number" and expires > 0 and expires or math.huge }
		end
	end
	for _, slot in ipairs(SLOTS) do
		ends[slot] = found[slot] and found[slot].ends or false
		wearing[slot] = found[slot] and found[slot].key
	end
	return true
end

local function Dead()
	local dead = UnitIsDeadOrGhost("player")
	if ns.IsSecret(dead) then return false end
	return dead or (UnitOnTaxi and UnitOnTaxi("player"))
end

-- The first spell of the list you know
local function CastKey(r)
	for _, key in ipairs(r.cast) do
		if known[key] then return key end
	end
end

-- What to remind you of now: { icon, left (0 when it's missing), name, spell }
local function Reminders()
	local list = {}
	if not ns.IsPriest() or Dead() then return list end
	if db.enabled then
		local now, warn = GetTime(), db.warnMinutes * 60
		for _, r in ipairs(REMINDERS) do
			local slot, cast = r.slot, CastKey(r)
			local e = ends[slot]
			-- In a fight only with 'also in combat', but a shadow priest out of Shadowform is in the
			-- wrong form: that one shows in fights too, as HunterGod's aspect does
			local allowed = not inCombat or db.combat or (slot == "shadowform" and db.shadowformCombat)
			if allowed and db[slot] and cast and e ~= nil then -- nil: your buffs not seen yet
				local key = wearing[slot] or cast
				local left = 0
				if e then left = max(e - now, 0) end
				if not e or left <= warn then
					list[#list + 1] = { icon = ns.SpellIcon(SPELLS[key][1]), left = left, name = ns.SpellName(SPELLS[key][1]),
						spell = ns.SpellName(SPELLS[cast][1]), key = slot }
				end
			end
		end
	end
	-- Your buffs someone in your group is missing (GroupBuffs.lua), with how many: a click casts it
	-- on the first of them in reach. Out of combat, when the game shows their buffs
	if not inCombat and ns.GroupBuffReminders then
		for _, g in ipairs(ns.GroupBuffReminders()) do
			list[#list + 1] = { icon = g.icon, left = 0, name = g.text, spell = g.unit and g.spell or nil, key = "group" .. g.key,
				group = true, unit = g.unit, count = g.count, tip = g.click }
		end
	end
	-- Herbalism or Mining without its tracking on, out in the world: a click puts it on
	local gather = not inCombat and ns.GatherReminder and ns.GatherReminder()
	if gather then
		list[#list + 1] = { icon = gather.icon, left = 0, name = gather.name, spell = gather.spell, key = "gather", track = true }
	end
	return list
end

local function Clock(seconds)
	seconds = floor(seconds)
	if seconds >= 3600 then
		return format("%d:%02d:%02d", floor(seconds / 3600), floor(seconds % 3600 / 60), seconds % 60)
	end
	return format("%d:%02d", floor(seconds / 60), seconds % 60)
end

-- A black line one pixel of the screen wide around the outside, as HunterGod's reminders and
-- FarmGod's window have: four strips, the top and bottom ones a pixel longer each way to close the
-- corners. One UI unit is less than a pixel at most UI scales, and the game drew it on some sides
-- and not others (the bottom one went, in Forever)
local function Edges(frame)
	local px = ns.OnePixel(frame)
	local top, bottom, left, right = unpack(frame.lines)
	top:ClearAllPoints()
	top:SetPoint("BOTTOMLEFT", frame, "TOPLEFT", -px, 0)
	top:SetPoint("BOTTOMRIGHT", frame, "TOPRIGHT", px, 0)
	top:SetHeight(px)
	bottom:ClearAllPoints()
	bottom:SetPoint("TOPLEFT", frame, "BOTTOMLEFT", -px, 0)
	bottom:SetPoint("TOPRIGHT", frame, "BOTTOMRIGHT", px, 0)
	bottom:SetHeight(px)
	left:ClearAllPoints()
	left:SetPoint("TOPRIGHT", frame, "TOPLEFT", 0, 0)
	left:SetPoint("BOTTOMRIGHT", frame, "BOTTOMLEFT", 0, 0)
	left:SetWidth(px)
	right:ClearAllPoints()
	right:SetPoint("TOPLEFT", frame, "TOPRIGHT", 0, 0)
	right:SetPoint("BOTTOMLEFT", frame, "BOTTOMRIGHT", 0, 0)
	right:SetWidth(px)
end

-- The reminder icons: still, square, all the same size, with that thin black edge. Plain frames, so
-- they come and go in a fight too
local function Icon(i)
	local b = icons[i]
	if b then return b end
	b = CreateFrame("Frame", nil, row)
	b:SetSize(SIZE, SIZE)
	b.lines = {}
	for n = 1, 4 do
		b.lines[n] = b:CreateTexture(nil, "BORDER")
		b.lines[n]:SetColorTexture(0, 0, 0, 1)
	end
	b.icon = b:CreateTexture(nil, "ARTWORK")
	b.icon:SetAllPoints()
	b.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
	-- The time left of what runs out, under it
	b.text = b:CreateFontString(nil, "OVERLAY", "GameFontNormal")
	b.text:SetPoint("TOP", b, "BOTTOM", 0, -4)
	b.text:SetTextColor(1, 1, 1)
	ns.FancyFont(b.text, 14, "THICKOUTLINE")
	-- How many in your group lack it, in its corner
	b.count = b:CreateFontString(nil, "OVERLAY", "GameFontNormal")
	b.count:SetPoint("BOTTOMRIGHT", b, "BOTTOMRIGHT", -1, 2)
	b.count:SetTextColor(ACCENT[1], ACCENT[2], ACCENT[3])
	ns.FancyFont(b.count, 16, "THICKOUTLINE")
	Edges(b)
	icons[i] = b
	return b
end

-- Clicking a reminder casts it on you. The game doesn't let addons show, hide or move a button
-- that casts during a fight, so the icons are plain frames and the click is a secure button laid
-- on top of each, out of combat only
local casters = {}

local function Caster_OnEnter(self)
	GameTooltip:SetOwner(self, "ANCHOR_TOP")
	GameTooltip:AddLine(self.title or self.spellName or "?", 1, 1, 1)
	GameTooltip:AddLine(self.tip or L.CLICK_CAST, ACCENT[1], ACCENT[2], ACCENT[3])
	GameTooltip:Show()
end

local function Caster(i)
	local b = casters[i]
	if b then return b end
	b = CreateFrame("Button", "PriestGodCast" .. i, UIParent, "SecureActionButtonTemplate")
	b:SetSize(SIZE, SIZE)
	b:SetFrameStrata("MEDIUM")
	b:SetFrameLevel(10)
	b:RegisterForClicks("AnyUp", "AnyDown")
	b:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
	b:SetAttribute("type", "spell")
	b:SetScript("OnEnter", Caster_OnEnter)
	b:SetScript("OnLeave", GameTooltip_Hide)
	b:Hide()
	casters[i] = b
	return b
end

local function HideCasters()
	for _, b in ipairs(casters) do b:Hide() end
end

-- The buttons follow the icons, out of combat
local function UpdateCasters(list)
	if fighting or InCombatLockdown() then return end
	if ns.unlocked or not db.click or not row:IsShown() then
		HideCasters()
		return
	end
	for i, r in ipairs(list) do
		if r.spell then
			local b = Caster(i)
			if b.x ~= r.x then
				b:ClearAllPoints()
				b:SetPoint("CENTER", row, "CENTER", r.x, 0)
				b.x = r.x
			end
			if b:GetAttribute("spell") ~= r.spell then b:SetAttribute("spell", r.spell) end
			-- A buff on you, not on whoever you have targeted; a group one on the one who lacks it; a
			-- tracking has no target
			local unit = r.group and r.unit or not r.track and "player" or nil
			if b:GetAttribute("unit") ~= unit then b:SetAttribute("unit", unit) end
			b.spellName, b.title, b.tip = r.spell, r.group and r.name or nil, r.tip
			b:Show()
		elseif casters[i] then
			casters[i]:Hide()
		end
	end
	for i = #list + 1, #casters do casters[i]:Hide() end
end

local function ItemIcon(item)
	return C_Item and C_Item.GetItemIconByID and C_Item.GetItemIconByID(item) or GetItemIcon and GetItemIcon(item)
end
ns.ItemIcon = ItemIcon

local function FoodMissing()
	if not ns.db.food.enabled or not ns.IsPriest() or inCombat or Dead() then return false end
	local maxLevel = GetMaxPlayerLevel and GetMaxPlayerLevel() or 60
	if UnitLevel("player") >= maxLevel then return false end
	return ends.food == false
end

-- Beside the chat, small, out of combat: the food reminder, and the reagents running low. A click
-- on the food one opens your XP food, or eats it if it's the only one, so the rows are the game's
-- protected buttons: they only change out of combat
local ROW, ROW_GAP = 22, 2
local extras = {}
-- A dark bar with a gold stripe on its left, the icon in a thin gold frame and the text in white
local TEXT = { 1, 1, 1 }
-- A thin font for these: the game's narrow Arial
local ThinFont = ns.ThinFont

local foodStock = {} -- your XP food: { id, count }, in the order of your bags

local function Extras()
	local list = {}
	-- Another class sees nothing of it, not even the gear and bags every class has
	if not ns.IsPriest() then return list end
	if ns.unlocked then
		-- A sample to drag around
		if ns.db.food.enabled then list[#list + 1] = { icon = ns.SpellIcon(WELL_FED), text = L.FOOD_MISSING, food = true } end
		return list
	end
	if FoodMissing() then
		local r = { icon = ns.SpellIcon(WELL_FED), text = L.FOOD_MISSING, food = true }
		-- Only one XP food in your bags: the click eats it, no list to pick it from
		if #foodStock == 1 then
			local id = foodStock[1].id
			r.food, r.item, r.use, r.click = nil, id, "item:" .. id, L.CLICK_EAT
		end
		list[#list + 1] = r
	end
	-- Reagents running low (Reagents.lua): how many are left; the tooltip says what spends them
	if ns.IsPriest() and not inCombat and not Dead() and ns.ReagentReminders then
		for _, r in ipairs(ns.ReagentReminders()) do
			list[#list + 1] = { icon = ItemIcon(r.item), text = r.text, item = r.item, uses = r.uses, grey = r.count == 0 }
		end
	end
	-- Worn gear and full bags (Repair.lua): every class has them, but only a priest sees PriestGod's
	if not inCombat and ns.RepairReminders then
		for _, r in ipairs(ns.RepairReminders()) do
			list[#list + 1] = { icon = r.icon, text = r.text }
		end
	end
	return list
end

local function Extra_OnEnter(self)
	if self.isFood then
		GameTooltip:SetOwner(self, "ANCHOR_TOP")
		GameTooltip:AddLine(L.CLICK_FOOD, ACCENT[1], ACCENT[2], ACCENT[3])
		GameTooltip:Show()
	elseif self.item then
		GameTooltip:SetOwner(self, "ANCHOR_TOP")
		if GameTooltip.SetItemByID then GameTooltip:SetItemByID(self.item) end
		if self.uses then GameTooltip:AddLine(self.uses, ACCENT[1], ACCENT[2], ACCENT[3]) end
		if self.clickText then GameTooltip:AddLine(self.clickText, ACCENT[1], ACCENT[2], ACCENT[3]) end
		GameTooltip:Show()
	end
end

-- The XP food in your bags (foodStock, above): food whose tooltip promises Well Fed (in Forever,
-- cooked food, which also gives +5% XP from kills). Each item is looked at once its tooltip has loaded
local xpFood = {} -- by item: true / false

local function IsXPFood(id, bag, slot)
	if xpFood[id] ~= nil then return xpFood[id] end
	local getInfo = C_Item and C_Item.GetItemInfoInstant or GetItemInfoInstant
	local classID, subclassID = select(6, getInfo(id))
	-- Food & Drink only
	if classID ~= 0 or subclassID ~= 5 then
		xpFood[id] = false
		return false
	end
	if not (C_TooltipInfo and C_TooltipInfo.GetBagItem) then return false end
	local data = C_TooltipInfo.GetBagItem(bag, slot)
	if type(data) ~= "table" or type(data.lines) ~= "table" then return false end
	local use = strlower(ITEM_SPELL_TRIGGER_ONUSE or "Use:")
	local loaded = false
	for _, line in ipairs(data.lines) do
		local text = line.leftText
		if type(text) == "string" and not ns.IsSecret(text) then
			local low = strlower(text)
			for _, word in ipairs(fedWords) do
				if low:find(word, 1, true) then
					xpFood[id] = true
					return true
				end
			end
			-- What eating it does, written out: the game has its text
			if low:sub(1, #use) == use and #low > #use + 8 then loaded = true end
		end
	end
	-- Read before the game had loaded what it does: looked at again next time, not written off
	if loaded then xpFood[id] = false end
	return false
end

local function ScanFood()
	wipe(foodStock)
	if not (C_Container and C_Container.GetContainerNumSlots and C_Container.GetContainerItemInfo) then return end
	local byID = {}
	for bag = 0, NUM_BAG_SLOTS or 4 do
		for slot = 1, C_Container.GetContainerNumSlots(bag) or 0 do
			local info = C_Container.GetContainerItemInfo(bag, slot)
			local id = type(info) == "table" and info.itemID
			if id and not ns.IsSecret(id) and IsXPFood(id, bag, slot) then
				local entry = byID[id]
				if not entry then
					entry = { id = id, count = 0 }
					byID[id] = entry
					foodStock[#foodStock + 1] = entry
				end
				local count = info.stackCount
				entry.count = entry.count + (type(count) == "number" and not ns.IsSecret(count) and count or 1)
			end
		end
	end
end

-- A dark row with a gold stripe and the icon in a thin gold frame
local function DressRow(b, back)
	b.back = b:CreateTexture(nil, "BACKGROUND")
	b.back:SetAllPoints()
	b.back:SetColorTexture(0.05, 0.045, 0.03, back)
	b.stripe = b:CreateTexture(nil, "BORDER")
	b.stripe:SetPoint("TOPLEFT")
	b.stripe:SetPoint("BOTTOMLEFT")
	b.stripe:SetWidth(2)
	b.stripe:SetColorTexture(ACCENT[1], ACCENT[2], ACCENT[3], 1)
	b.icon = b:CreateTexture(nil, "ARTWORK")
	b.icon:SetPoint("LEFT", 6, 0)
	b.icon:SetSize(ROW - 6, ROW - 6)
	b.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
	b.edge = b:CreateTexture(nil, "BORDER")
	b.edge:SetPoint("TOPLEFT", b.icon, -1, 1)
	b.edge:SetPoint("BOTTOMRIGHT", b.icon, 1, -1)
	b.edge:SetColorTexture(ACCENT[1], ACCENT[2], ACCENT[3], 0.9)
	b.text = b:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
	b.text:SetPoint("LEFT", b.icon, "RIGHT", 7, 0)
	b.text:SetShadowOffset(1, -1)
	b.text:SetShadowColor(0, 0, 0, 1)
	b.text:SetTextColor(TEXT[1], TEXT[2], TEXT[3])
end

-- Clicking the food row opens the list beside it; a click on one of them eats it. Out of combat,
-- like the row itself
local menu = CreateFrame("Frame", "PriestGodFoodMenu", UIParent)
menu:SetSize(120, 22)
menu:Hide()
local menuRows = {}
local menuAnchor

local function MenuRow_OnEnter(self)
	if not self.itemID then return end
	GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
	if GameTooltip.SetItemByID then GameTooltip:SetItemByID(self.itemID) end
	GameTooltip:AddLine(L.CLICK_EAT, ACCENT[1], ACCENT[2], ACCENT[3])
	GameTooltip:Show()
end

local function MenuRow(i)
	local b = menuRows[i]
	if b then return b end
	b = CreateFrame("Button", "PriestGodFoodMenu" .. i, menu, "SecureActionButtonTemplate")
	b:RegisterForClicks("AnyUp", "AnyDown")
	DressRow(b, 0.85)
	b:SetHighlightTexture("Interface\\Buttons\\UI-Listbox-Highlight2", "ADD")
	b:SetScript("OnEnter", MenuRow_OnEnter)
	b:SetScript("OnLeave", GameTooltip_Hide)
	-- Once you've picked one the list goes (the game has eaten it by then)
	b:HookScript("OnClick", function(self, _, down)
		if not down and self.itemID and not InCombatLockdown() then menu:Hide() end
	end)
	menuRows[i] = b
	return b
end

local function FillMenu()
	local list = {}
	for _, f in ipairs(foodStock) do
		local name = C_Item and C_Item.GetItemNameByID and C_Item.GetItemNameByID(f.id)
		list[#list + 1] = { id = f.id, text = format("%s  x%d", name or "?", f.count), icon = ItemIcon(f.id) }
	end
	if #list == 0 then list[1] = { text = L.NO_XP_FOOD, icon = ns.SpellIcon(WELL_FED) } end
	local width = 120
	for i, r in ipairs(list) do
		local b = MenuRow(i)
		b:ClearAllPoints()
		b:SetPoint("TOPLEFT", 0, -(i - 1) * (ROW + ROW_GAP))
		b:SetHeight(ROW)
		ThinFont(b.text, 13)
		b.text:SetText(r.text)
		b.icon:SetTexture(r.icon)
		b.icon:SetDesaturated(r.id == nil)
		b.itemID = r.id
		local use = r.id and ("item:" .. r.id) or nil
		if b:GetAttribute("type") ~= (use and "item" or nil) then b:SetAttribute("type", use and "item" or nil) end
		if b:GetAttribute("item") ~= use then b:SetAttribute("item", use) end
		width = max(width, b.text:GetStringWidth() + ROW + 24)
		b:Show()
	end
	for i = 1, #list do menuRows[i]:SetWidth(width) end
	for i = #list + 1, #menuRows do menuRows[i]:Hide() end
	menu:SetSize(width, #list * (ROW + ROW_GAP) - ROW_GAP)
end

local function ToggleFoodMenu(anchor)
	if InCombatLockdown() then return end
	if menu:IsShown() then
		menu:Hide()
		return
	end
	ScanFood()
	FillMenu()
	menuAnchor = anchor
	menu:ClearAllPoints()
	menu:SetPoint("TOPLEFT", anchor, "TOPRIGHT", 4, 0)
	menu:Show()
end
ns.ToggleFoodMenu = ToggleFoodMenu

local function Extra(i)
	local b = extras[i]
	if b then return b end
	b = CreateFrame("Button", "PriestGodExtra" .. i, food, "SecureActionButtonTemplate")
	b:RegisterForClicks("AnyUp", "AnyDown")
	DressRow(b, 0.8)
	b:SetScript("OnEnter", Extra_OnEnter)
	-- The food row opens the list of your XP food
	b:HookScript("OnClick", function(self, _, down)
		if not down and self.isFood then ToggleFoodMenu(self) end
	end)
	b:SetScript("OnLeave", GameTooltip_Hide)
	extras[i] = b
	return b
end

function UpdateExtras()
	if InCombatLockdown() then return end
	local list = Extras()
	local width, y = 120, 0
	local foodRow = false
	for i, r in ipairs(list) do
		local b = Extra(i)
		b:ClearAllPoints()
		b:SetPoint("TOPLEFT", 0, -y)
		b:SetHeight(ROW)
		y = y + ROW + ROW_GAP
		b.icon:SetTexture(r.icon)
		-- The food one grey (it's what you lack), a reagent in colour unless none is left
		b.icon:SetDesaturated(r.food or r.grey or false)
		ThinFont(b.text, 13)
		b.text:SetText(r.text)
		b.isFood, b.item, b.uses, b.clickText = r.food, r.item, r.uses, r.click
		-- Your only XP food: a click eats it (the game's own item use, so the button is protected)
		local kind = r.use and "item" or nil
		if b:GetAttribute("type") ~= kind then b:SetAttribute("type", kind) end
		if b:GetAttribute("item") ~= r.use then b:SetAttribute("item", r.use) end
		-- The open list follows its row, and goes with it
		if r.food and menu:IsShown() then
			if menuAnchor ~= b then
				menuAnchor = b
				menu:ClearAllPoints()
				menu:SetPoint("TOPLEFT", b, "TOPRIGHT", 4, 0)
			end
			foodRow = true
		end
		width = max(width, b.text:GetStringWidth() + ROW + 24)
		b:Show()
	end
	for i = 1, #list do extras[i]:SetWidth(width) end
	for i = #list + 1, #extras do extras[i]:Hide() end
	if not foodRow then menu:Hide() end
	food:SetSize(width, max(y - ROW_GAP, ROW))
	food:SetShown(#list > 0)
end

function ns.UpdateBuffs()
	-- Reagents.lua and Gathering.lua load first and may call before this file has logged in
	if not db then return end
	local list
	if not ns.IsPriest() then
		list = {} -- another class: nothing
	elseif ns.unlocked then
		-- Samples to drag around: one missing, one running out
		list = {
			{ icon = ns.SpellIcon(SPELLS.fortitude[1]), left = 0 },
			{ icon = ns.SpellIcon(SPELLS.innerFire[1]), left = 0 },
			{ icon = ns.SpellIcon(SPELLS.spirit[1]), left = 95 },
		}
	else
		list = Reminders()
	end
	-- Side by side, centred on the row's point whether one or several show
	local total = #list * SIZE + max(#list - 1, 0) * GAP
	local x = (SIZE - total) / 2
	for i, r in ipairs(list) do
		local b = Icon(i)
		r.x = x
		if b.x ~= x then
			b:ClearAllPoints()
			b:SetPoint("CENTER", row, "CENTER", x, 0)
			b.x = x
		end
		x = x + SIZE + GAP
		b.icon:SetTexture(r.icon)
		-- Grey while it's missing, in colour with its time left while it runs out
		b.icon:SetDesaturated(r.left == 0)
		b.text:SetText(r.left > 0 and r.left < math.huge and Clock(r.left) or "")
		b.count:SetText(r.count and tostring(r.count) or "")
		b:Show()
	end
	for i = #list + 1, #icons do icons[i]:Hide() end
	row:SetSize(max(total, SIZE), SIZE)
	row:SetShown(#list > 0)
	UpdateCasters(list)
	UpdateExtras()
end

-- Gathering.lua says when your tracking changes or you go in or out of an instance
function ns.GatherChanged()
	ns.UpdateBuffs()
end
-- And Reagents.lua when your bags or spells change
ns.ReagentsChanged = ns.GatherChanged
-- And GroupBuffs.lua and Repair.lua when your group's buffs, your gear or your bags change
ns.GroupBuffsChanged = ns.GatherChanged
ns.RepairChanged = ns.GatherChanged

-- /priestgod bufos: what the addon sees
local function Describe(slot, label)
	local e = ends[slot]
	if e == nil then return L.BUFF_UNKNOWN end
	if e == false then return L.BUFF_NONE end
	local key = wearing[slot]
	local name = key and ns.SpellName(SPELLS[key][1]) or label or "?"
	if e == math.huge then return format(L.BUFF_ON, name) end
	return format(L.BUFF_LEFT, name, Clock(max(e - GetTime(), 0)))
end

local function BuffsReport()
	Learn()
	local seen = Scan()
	local function Known(slot)
		return known[slot] and Describe(slot) or L.BUFF_NOT_KNOWN
	end
	local fed = Describe("food", wellFedName)
	local maxLevel = GetMaxPlayerLevel and GetMaxPlayerLevel() or 60
	if ends.food == false then fed = UnitLevel("player") >= maxLevel and L.FOOD_MAX_LEVEL or L.FOOD_OFF end
	ns.Print(format(L.BUFFS_REPORT, Known("fortitude"), Known("innerFire"), Known("spirit"), fed))
	-- The food it took for not giving XP gets a fresh look
	for id, yes in pairs(xpFood) do
		if not yes then xpFood[id] = nil end
	end
	ScanFood()
	local stock = {}
	for _, f in ipairs(foodStock) do
		local name = C_Item and C_Item.GetItemNameByID and C_Item.GetItemNameByID(f.id)
		stock[#stock + 1] = format("%s x%d", name or ("item " .. f.id), f.count)
	end
	ns.Print(format(L.FOOD_STOCK, #stock > 0 and table.concat(stock, ", ") or L.FOOD_NONE))
	if not seen then
		ns.Print(L.BUFFS_HIDDEN)
		return
	end
	local names = {}
	for i = 1, 40 do
		local aura = C_UnitAuras.GetAuraDataByIndex("player", i, "HELPFUL")
		if not aura then break end
		names[#names + 1] = aura.name
	end
	ns.Print(format(L.BUFFS_SEEN, #names > 0 and table.concat(names, ", ") or L.BUFF_NONE))
end
ns.commands.buffs = BuffsReport
ns.commands.bufos = BuffsReport

-- For the tests
function ns.BuffState(slot)
	return ends[slot], wearing[slot]
end

local function Cast(spellID)
	local name = ns.SpellName(spellID)
	local key = name and byName[name]
	if not key then return end
	local slot = SLOT[key]
	-- Out of combat your buffs say whether it went on you (Fortitude can go on anyone)
	if Scan() then
		ns.UpdateBuffs()
		return
	end
	local now = GetTime()
	-- In combat they're hidden. Shadowform comes and goes with each cast
	if slot == "shadowform" then
		if ends[slot] and ends[slot] > now then
			ends[slot], wearing[slot] = false, nil
		else
			ends[slot], wearing[slot] = math.huge, key
		end
		ns.UpdateBuffs()
		return
	end
	-- Inner Fire and your race's go only on you, and a Prayer on your whole group; the rest are taken
	-- as on you only if they were missing, as most of the time you put them on yourself first
	local onYou = slot == "innerFire" or slot == "racial" or key:find("^prayer")
	if not onYou and ends[slot] and ends[slot] > now then return end
	ends[slot] = now + (lasts[key] or DURATION[key])
	wearing[slot] = key
	ns.UpdateBuffs()
end

row = CreateFrame("Frame", "PriestGodReminders", UIParent)
row:SetSize(SIZE, SIZE)
row:Hide()

-- The food reminder is small: a reminder, not an alarm
food = CreateFrame("Frame", "PriestGodFood", UIParent)
food:SetSize(150, 20)
food:Hide()
-- Until you move it, beside the chat, out of the way
function food:placeDefault()
	if not ChatFrame1 then return false end
	self:ClearAllPoints()
	self:SetPoint("LEFT", ChatFrame1, "RIGHT", 25, 0)
	return true
end

local events = CreateFrame("Frame")
events:RegisterEvent("PLAYER_LOGIN")
events:SetScript("OnEvent", function(self, event, unit, _, spellID)
	if event == "PLAYER_LOGIN" then
		db = ns.db.buffs
		Learn()
		Scan()
		ScanFood()
		ns.Movable(row, "reminders", DEFAULT_POINT, L.BUFFS_NAME)
		-- Dragged: kept by its centre, so it stays centred whether one or several show
		row.mover:HookScript("OnDragStop", function()
			local x, y = row:GetCenter()
			local cx, cy = UIParent:GetCenter()
			if x and cx and not ns.IsSecret(x) and not ns.IsSecret(y) then
				ns.db.positions.reminders = { "CENTER", "CENTER", floor(x - cx + 0.5), floor(y - cy + 0.5) }
				ns.PlaceFrame(row)
			end
		end)
		ns.Movable(food, "food", { "CENTER", "CENTER", 0, 125 }, L.FOOD_NAME)
		table.insert(ns.refreshers, ns.UpdateBuffs)
		self:RegisterUnitEvent("UNIT_AURA", "player")
		self:RegisterUnitEvent("UNIT_SPELLCAST_SUCCEEDED", "player")
		self:RegisterEvent("PLAYER_REGEN_DISABLED")
		self:RegisterEvent("PLAYER_REGEN_ENABLED")
		self:RegisterEvent("SPELLS_CHANGED")
		self:RegisterEvent("BAG_UPDATE_DELAYED")
		self:RegisterEvent("PLAYER_LEVEL_UP")
		self:RegisterEvent("PLAYER_DEAD")
		self:RegisterEvent("PLAYER_UNGHOST")
		self:RegisterEvent("PLAYER_ALIVE")
		-- The screen's pixel changes with the UI scale and the window's size
		pcall(self.RegisterEvent, self, "UI_SCALE_CHANGED")
		pcall(self.RegisterEvent, self, "DISPLAY_SIZE_CHANGED")
		-- The time left ticks on its own
		local since = 0
		self:SetScript("OnUpdate", function(_, dt)
			since = since + dt
			if since < 0.25 then return end
			since = 0
			ns.UpdateBuffs()
		end)
	elseif event == "UNIT_AURA" then
		Scan()
	elseif event == "UNIT_SPELLCAST_SUCCEEDED" then
		if unit ~= "player" or not spellID or ns.IsSecret(spellID) then return end
		Cast(spellID)
		return
	elseif event == "BAG_UPDATE_DELAYED" then
		ScanFood()
		if menu:IsShown() and not InCombatLockdown() then FillMenu() end
	elseif event == "PLAYER_REGEN_DISABLED" then
		-- The last moment the game lets them go: no hidden button left to click in the fight
		inCombat, fighting = true, true
		HideCasters()
		menu:Hide()
	elseif event == "PLAYER_REGEN_ENABLED" then
		inCombat, fighting = false, false
		Scan()
	elseif event == "SPELLS_CHANGED" or event == "PLAYER_LEVEL_UP" then
		Learn()
	elseif event == "UI_SCALE_CHANGED" or event == "DISPLAY_SIZE_CHANGED" then
		for _, b in ipairs(icons) do Edges(b) end
	end
	ns.UpdateBuffs()
end)
