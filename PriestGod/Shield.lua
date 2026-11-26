local _, ns = ...
local L = ns.L

-- What's left of the shield on you, each in its own colour: your Power Word: Shield, Divine Aegis
-- (a critical heal you put on yourself), a gnome's Contingency Plan, a protection potion, or any
-- other class's shield (the same table in every ...God addon).
-- Forever hides how much a shield absorbs, but lets the addon hand it to a bar and its text, which
-- the game fills in itself. The bar starts full at what the shield absorbs as it lands on you, and
-- goes when it ends. The game only gives the total of every shield on you: with two at once the bar
-- shows both, in the colour of the last one.
-- Power Word: Shield can go on anyone, and in a fight the game won't say whose it is. What tells
-- the addon it's on you: the absorb on you changes right as you cast it (the game sends that
-- change even when it hides the amount). A shield you put on someone else changes nothing on you.
-- A potion always goes on you: it starts as you drink it. Divine Aegis and Contingency Plan come on
-- their own: the bar knows them by your buffs, out of combat.
-- At the bar's right end, Weakened Soul: the seconds until you can be shielded again. The game
-- draws that one itself, as HunterGod's Freezing Trap counter: an aura container watches your
-- debuffs for it, and its button shows the icon with a countdown while it's on you
local SHIELDS = {
	{ key = "powerWord", ids = { 17, 592, 600, 3747, 6065, 6066, 10898, 10899, 10900, 10901 }, seconds = 30 },
	{ key = "aegis", ids = { 431624 }, seconds = 12 }, -- Divine Aegis (Discipline, SoD's)
	{ key = "contingency", ids = { 1277463, 1277464, 1277465, 1277467, 1277466 }, seconds = 15 }, -- Contingency Plan's shield (Gnome)
	-- Every other class's shields, as in the rest of the family (the same keys and colours): the bar
	-- knows any shield that can be on you. A mage's and a warlock's only go on themselves
	{ key = "barrier", ids = { 11426, 13031, 13032, 13033 }, seconds = 60 }, -- Ice Barrier
	{ key = "manaShield", ids = { 1463, 8494, 8495, 10191, 10192, 10193 }, seconds = 60 },
	{ key = "fireWard", ids = { 543, 8457, 8458, 10223, 10225 }, seconds = 30 },
	{ key = "frostWard", ids = { 6143, 8461, 8462, 10177, 28609 }, seconds = 30 },
	{ key = "ward", ids = { 6229, 11739, 11740, 28610 }, seconds = 30 }, -- Shadow Ward
	{ key = "sacrifice", ids = { 7812, 19438, 19440, 19441, 19442, 19443 }, seconds = 30 }, -- a Voidwalker's Sacrifice
	-- The protection potions, two minutes each: by their numbers only, as other buffs share their
	-- names (your own Shadow Protection)
	{ key = "fire", ids = { 7233, 17543 }, seconds = 120, potion = true },
	{ key = "frost", ids = { 7239, 17544 }, seconds = 120, potion = true },
	{ key = "nature", ids = { 7254, 17546 }, seconds = 120, potion = true },
	{ key = "shadow", ids = { 7242, 17548 }, seconds = 120, potion = true },
	{ key = "arcane", ids = { 17549 }, seconds = 120, potion = true },
	{ key = "holy", ids = { 7245, 17545 }, seconds = 120, potion = true },
}
ns.SHIELDS = SHIELDS
local POWER_WORD = SHIELDS[1]
local WEAKENED = 6788 -- Weakened Soul: 15 sec without a shield (Renewed Hope takes 5 off)
local LANDS = 1.5 -- s between your cast and the absorb on you changing, either way round
local AGAIN = 10 -- s: a new shield can't land on you before Weakened Soul ends (15 s, 10 with Renewed Hope)
ns.SHIELD_SPELL, ns.WEAKENED_SPELL = POWER_WORD.ids[1], WEAKENED

local ThinFont = ns.ThinFont
local bar, weak
local byId, byName = {}, {}
for _, shield in ipairs(SHIELDS) do
	for _, id in ipairs(shield.ids) do byId[id] = shield end
end
local current = POWER_WORD -- the shield the bar shows: its colour and its icon
local shieldStart = 0 -- GetTime() when the shield on you came
local shieldEnds = 0 -- and when it runs out
local shieldFull -- what it absorbed at the start: may be hidden
local wordStart = -100 -- GetTime() when your last Power Word: Shield landed on you
local castAt, changedAt = -100, -100 -- your last Power Word: Shield, and the last change of the absorb on you

local function Absorbs()
	return UnitGetTotalAbsorbs and UnitGetTotalAbsorbs("player")
end

local function LearnShields()
	wipe(byName)
	for _, shield in ipairs(SHIELDS) do
		local name = not shield.potion and ns.SpellName(shield.ids[1])
		if name then byName[name] = shield end
	end
end

-- Its colour: Power Word: Shield's is the bar's own, the others each their own (the potions their
-- school's)
local function ShieldColor(shield)
	local o = ns.db.shield
	return shield and shield ~= POWER_WORD and o.colors[shield.key] or o.color
end

local function Paint()
	local c = ShieldColor(current)
	bar.status:SetStatusBarColor(c.r, c.g, c.b)
end

-- The shield on you, from your buffs when the game shows them: which one, its id and when it ends.
-- A potion you chose to leave out answers false
local function Find(wanted)
	if ns.AurasHidden() or not (C_UnitAuras and C_UnitAuras.GetAuraDataByIndex) then return end
	for i = 1, 40 do
		local aura = C_UnitAuras.GetAuraDataByIndex("player", i, "HELPFUL")
		if not aura or ns.IsSecret(aura) or ns.IsSecret(aura.name) or ns.IsSecret(aura.spellId) then return end
		local shield = byId[aura.spellId] or byName[aura.name]
		if shield and (not wanted or shield == wanted) then
			if shield.potion and not ns.db.shield.potions then return false end
			local expires = aura.expirationTime
			if type(expires) ~= "number" or ns.IsSecret(expires) or expires <= 0 then expires = nil end
			return shield, aura.spellId or shield.ids[1], expires
		end
	end
end

-- A new shield on you: the bar starts full, in its colour
local function Start(shield, id)
	local amount = Absorbs()
	if amount == nil then return end
	local now = GetTime()
	local _, _, expires = Find(shield)
	current, shieldFull, shieldStart = shield, amount, now
	shieldEnds = expires or now + shield.seconds
	bar.icon:SetTexture(ns.SpellIcon(id or shield.ids[1]))
	bar.status:SetMinMaxValues(0, amount)
	Paint()
	ns.UpdateShield()
end

local lastWord -- the rank of Power Word: Shield you cast last, for its icon

-- Your cast and the change on you, close together: the shield is yours. Not while one of yours
-- is still new: Weakened Soul keeps another off you
local function Landed()
	local now = GetTime()
	if abs(castAt - changedAt) <= LANDS and now - wordStart >= AGAIN then
		castAt, changedAt, wordStart = -100, -100, now
		Start(POWER_WORD, lastWord)
	end
end

local function ShieldCast(spellID)
	local shield = byId[spellID] or byName[ns.SpellName(spellID) or ""]
	if not shield then return end
	if shield.potion then
		-- A potion goes on you: the bar starts a moment later, once the game has put it there
		if ns.db.shield.potions then C_Timer.After(0.2, function() Start(shield, spellID) end) end
		return
	end
	if shield ~= POWER_WORD then return end
	castAt, lastWord = GetTime(), spellID
	Landed()
end

function ns.StyleShield()
	local o = ns.db.shield
	bar:SetSize(o.width, o.height)
	local px = ns.OnePixel(bar)
	bar.edge:ClearAllPoints()
	bar.edge:SetPoint("TOPLEFT", -px, px)
	bar.edge:SetPoint("BOTTOMRIGHT", px, -px)
	-- The shield's icon on its own square tag against the bar's left end, as MP5 sits by the mana
	-- bar: their black edges one line between them
	bar.tag:SetSize(o.height, o.height)
	bar.tag:ClearAllPoints()
	bar.tag:SetPoint("RIGHT", bar, "LEFT", -px, 0)
	bar.tagEdge:ClearAllPoints()
	bar.tagEdge:SetPoint("TOPLEFT", -px, px)
	bar.tagEdge:SetPoint("BOTTOMRIGHT", px, -px)
	bar.tag:SetShown(o.icon)
	Paint()
	local size = max(floor(o.height * 0.9), 10)
	ThinFont(bar.text, size)
	ThinFont(bar.time, size)
	-- Weakened Soul at its right end, a square a little taller than the bar
	local side = max(o.height + 6, 18)
	weak:SetSize(side, side)
	weak:ClearAllPoints()
	weak:SetPoint("LEFT", bar, "RIGHT", 4, 0)
	weak.sample:SetShown(ns.unlocked and o.enabled and o.weakened and ns.IsPriest())
	if not InCombatLockdown() then
		if weak.holder then
			weak.holder:SetSize(side, side)
			weak.holder:SetShown(o.enabled and o.weakened and ns.IsPriest())
		end
		weak.pending = false
	else
		weak.pending = true
	end
end

function ns.UpdateShield()
	local o = ns.db.shield
	if ns.unlocked then
		-- A sample to drag and size
		bar.status:SetMinMaxValues(0, 950)
		bar.status:SetValue(700)
		bar.text:SetText(o.text and "700" or "")
		bar.time:SetText(o.time and "22" or "")
		bar:SetShown(o.enabled and ns.IsPriest())
		return
	end
	local now = GetTime()
	local amount = Absorbs()
	-- A hidden value can't even be compared with nil: ask first
	local hidden = ns.IsSecret(amount)
	local on = o.enabled and ns.IsPriest() and (hidden or amount ~= nil) and now < shieldEnds
	-- When the game lets the addon read it: gone at nothing, and a shield it didn't see land (another
	-- priest's, Divine Aegis, Contingency Plan) shows too, known by your buffs
	if not hidden and amount ~= nil then
		if amount <= 0 then
			on, shieldEnds = false, 0
		elseif o.enabled and ns.IsPriest() then
			on = true
			if now >= shieldEnds then
				local shield, id, expires = Find()
				if shield == false then
					on = false -- only a potion you chose to leave out
				else
					current = shield or POWER_WORD
					shieldFull, shieldStart = amount, now
					shieldEnds = expires or now + current.seconds
					bar.icon:SetTexture(ns.SpellIcon(id or current.ids[1]))
					bar.status:SetMinMaxValues(0, amount)
					Paint()
				end
			elseif not ns.IsSecret(shieldFull) and shieldFull and amount > shieldFull then
				shieldFull = amount
				bar.status:SetMinMaxValues(0, amount)
			end
		end
	end
	if not on then
		bar:Hide()
		return
	end
	bar.status:SetValue(amount)
	if o.text then bar.text:SetFormattedText("%d", amount) else bar.text:SetText("") end
	bar.time:SetText(o.time and format("%d", ceil(shieldEnds - now)) or "")
	bar:Show()
end

bar = CreateFrame("Frame", "PriestGodShield", UIParent)
bar:SetSize(160, 14)
bar:Hide()
-- Flat and square, like the mana bar: a plain fill on a dark back, a black edge one screen pixel
-- thin, and thin letters with a shadow
bar.edge = bar:CreateTexture(nil, "BACKGROUND", nil, -1)
bar.edge:SetColorTexture(0, 0, 0, 1)
bar.status = CreateFrame("StatusBar", nil, bar)
bar.status:SetAllPoints()
bar.status:SetStatusBarTexture("Interface\\Buttons\\WHITE8X8")
local back = bar.status:CreateTexture(nil, "BACKGROUND")
back:SetAllPoints()
back:SetColorTexture(0.05, 0.045, 0.03, 0.8)
bar.text = bar.status:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
bar.text:SetPoint("CENTER")
bar.time = bar.status:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
bar.time:SetPoint("RIGHT", -3, 0)
bar.time:SetTextColor(1, 0.95, 0.8)
for _, text in ipairs({ bar.text, bar.time }) do
	text:SetShadowOffset(1, -1)
	text:SetShadowColor(0, 0, 0, 1)
end
bar.tag = CreateFrame("Frame", nil, bar)
bar.tagEdge = bar.tag:CreateTexture(nil, "BACKGROUND", nil, -1)
bar.tagEdge:SetColorTexture(0, 0, 0, 1)
bar.icon = bar.tag:CreateTexture(nil, "ARTWORK")
bar.icon:SetAllPoints()
bar.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)

-- Weakened Soul: a spot beside the bar, outside it (the bar hides without a shield, Weakened Soul
-- stays)
weak = CreateFrame("Frame", "PriestGodWeakened", UIParent)
weak:SetSize(20, 20)
-- While you move the displays, a still sample of it
weak.sample = weak:CreateTexture(nil, "ARTWORK")
weak.sample:SetAllPoints()
weak.sample:SetTexCoord(0.08, 0.92, 0.08, 0.92)
weak.sample:SetDesaturated(true)
weak.sample:Hide()

-- The icon and its countdown, inside the game's button
local function DressWeakened(button, holder)
	button:SetAllPoints(holder)
	button:EnableMouse(false)
	local edge = button:CreateTexture(nil, "BACKGROUND")
	edge:SetPoint("TOPLEFT", -1, 1)
	edge:SetPoint("BOTTOMRIGHT", 1, -1)
	edge:SetColorTexture(0, 0, 0, 1)
	local icon = button:CreateTexture(nil, "ARTWORK")
	icon:SetAllPoints(button)
	icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
	icon:SetDesaturated(true) -- grey: what you can't have yet
	button:SetIcon(icon)
	-- The game counts down a time the addon can't read
	local cooldown = CreateFrame("Cooldown", nil, button, "CooldownFrameTemplate")
	cooldown:SetAllPoints(button)
	cooldown:SetDrawEdge(false)
	cooldown:SetDrawBling(false)
	cooldown:SetHideCountdownNumbers(false)
	cooldown:SetUseAuraDisplayTime(true)
	if cooldown.SetMinimumCountdownDuration then cooldown:SetMinimumCountdownDuration(0) end
	button:SetDurationCooldown(cooldown)
	local numbers = cooldown.GetCountdownFontString and cooldown:GetCountdownFontString()
	if numbers then
		ns.UseFont(numbers, ns.FONTS[ns.db.range.font], 13, "THICKOUTLINE")
		numbers:ClearAllPoints()
		numbers:SetPoint("CENTER", button, "CENTER", 0, 0)
		numbers:SetTextColor(1, 0.95, 0.8)
	end
	weak.button = button
end

-- Built once, out of combat; a build the game refuses is tried again when the fight ends
local function BuildWeakened()
	if weak.container or InCombatLockdown() or not (ns.IsPriest() and CustomAuraContainerAuraProcessingPolicy and C_UnitAuras) then return end
	local holder = CreateFrame("Frame", nil, UIParent)
	holder:SetPoint("CENTER", weak, "CENTER")
	holder:SetSize(weak:GetWidth(), weak:GetHeight())
	local ok, container = pcall(CreateFrame, "AuraContainer", nil, holder, "CustomAuraContainerTemplate")
	if not ok or not container then return end
	container:SetAllPoints(holder)
	container:SetEnabled(false)
	container:SetAuraProcessingPolicy(CustomAuraContainerAuraProcessingPolicy.None)
	if not pcall(container.AddAuraSlot, container, "PriestGodWeakened", "HARMFUL", {
		candidateFilters = { includeSpellIDs = { [WEAKENED] = true } },
		initializeFrame = function(button) DressWeakened(button, holder) end,
	}) then
		return
	end
	container:SetUnit("player")
	container:SetEnabled(true)
	weak.holder, weak.container = holder, container
	ns.StyleShield()
end

-- For the tests
function ns.ShieldState()
	return { bar = bar, weak = weak, ends = shieldEnds, start = shieldStart }
end

local events = CreateFrame("Frame")
events:RegisterEvent("PLAYER_LOGIN")
events:SetScript("OnEvent", function(self, event, unit, _, spellID)
	if event == "PLAYER_LOGIN" then
		LearnShields()
		bar.icon:SetTexture(ns.SpellIcon(POWER_WORD.ids[1]))
		weak.sample:SetTexture(ns.SpellIcon(WEAKENED))
		ns.StyleShield()
		ns.Movable(bar, "shield", { "CENTER", "CENTER", 0, -95 }, L.SHIELD_NAME)
		BuildWeakened()
		table.insert(ns.refreshers, function() ns.StyleShield() ns.UpdateShield() end)
		self:RegisterUnitEvent("UNIT_SPELLCAST_SUCCEEDED", "player")
		self:RegisterUnitEvent("UNIT_ABSORB_AMOUNT_CHANGED", "player")
		self:RegisterEvent("PLAYER_REGEN_ENABLED")
		self:RegisterEvent("SPELLS_CHANGED")
		self:RegisterEvent("UI_SCALE_CHANGED")
		self:RegisterEvent("DISPLAY_SIZE_CHANGED")
		-- The seconds left tick on their own
		local since = 0
		self:SetScript("OnUpdate", function(_, dt)
			since = since + dt
			if since < 0.25 then return end
			since = 0
			if bar:IsShown() then ns.UpdateShield() end
		end)
	elseif event == "UNIT_SPELLCAST_SUCCEEDED" then
		if unit ~= "player" or not spellID or ns.IsSecret(spellID) then return end
		ShieldCast(spellID)
	elseif event == "UNIT_ABSORB_AMOUNT_CHANGED" then
		changedAt = GetTime()
		Landed()
	elseif event == "PLAYER_REGEN_ENABLED" then
		BuildWeakened()
		if weak.pending then ns.StyleShield() end
	elseif event == "SPELLS_CHANGED" then
		LearnShields()
		return
	elseif event == "UI_SCALE_CHANGED" or event == "DISPLAY_SIZE_CHANGED" then
		-- A screen pixel is another size now
		ns.StyleShield()
		return
	end
	ns.UpdateShield()
end)
