local _, ns = ...
local L = ns.L

-- When a big cooldown is back: its icon big in the middle of the screen, fading fast, as MageGod's
-- pulse for Blink. In combat Forever hides how long a cooldown has left, but not whether it is
-- running: the pulse comes when the spell goes from cooling down to ready. One list of the
-- priest's cooldowns worth knowing about, each with its own switch; only the ones you know are
-- watched. Two back at once play one after the other
local COOLDOWNS = {
	{ key = "scream", ids = { 8122, 8124, 10888, 10890 }, on = true }, -- Psychic Scream
	{ key = "fade", ids = { 586, 9578, 9579, 9592, 10941, 10942 }, on = false }, -- Fade: back every 30 s
	{ key = "innerFocus", ids = { 14751 }, on = true }, -- Inner Focus (Discipline)
	{ key = "infusion", ids = { 10060 }, on = true }, -- Power Infusion (Discipline)
	{ key = "silence", ids = { 15487 }, on = true }, -- Silence (Shadow)
	{ key = "fearWard", ids = { 6346 }, on = true }, -- Fear Ward: every priest's in Forever
	{ key = "death", ids = { 1309595, 1309633, 1309635, 1309636 }, on = false }, -- Shadow Word: Death, 18 s
	-- Your race's own (Forever's tables): Desperate Prayer (Dwarf), Elune's Grace (Night Elf),
	-- Feedback and Divine Grace (Human), Chastise (Dwarf), Dark Sacrifice (Undead), Confounding Flash
	-- and Contingency Plan (Gnome)
	{ key = "desperate", ids = { 13908, 19236, 19238, 19240, 19241, 19242, 19243 }, on = true },
	{ key = "elune", ids = { 2651 }, on = true },
	{ key = "feedback", ids = { 13896, 19271, 19273, 19274, 19275 }, on = true },
	{ key = "divineGrace", ids = { 1277370, 1277371, 1277372, 1277374, 1277376, 1277377, 1277378 }, on = true },
	{ key = "chastise", ids = { 1277331, 1277332, 1277333, 1277334, 1277335 }, on = true },
	{ key = "darkSacrifice", ids = { 1277324, 1277325, 1277326, 1277327, 1277328 }, on = true },
	{ key = "flash", ids = { 1277455 }, on = true },
	{ key = "contingency", ids = { 1277462, 1277634, 1277638, 1277639, 1277640 }, on = true },
}
ns.COOLDOWNS = COOLDOWNS
local DEFAULT_POINT = { "CENTER", "CENTER", 0, 80 }
local GCD_MAX = 2.5 -- no global cooldown lasts this long: a longer wait was the spell's own
local POLL = 0.1
-- The pulse: it pops in, holds, and fades while it grows
local POP, HOLD, FADE = 0.12, 0.3, 0.55
local SHINE = 0.5
local STAR = "Interface\\Cooldown\\star4"

local db
local place, art
local queue = {} -- the cooldowns back and waiting for their pulse, in order
local playing -- when the pulse started

-- The rank you know (the best one), or the one the spellbook gives for its name
local function Resolve(ids)
	for i = #ids, 1, -1 do
		local known = IsPlayerSpell and IsPlayerSpell(ids[i])
		if known and not ns.IsSecret(known) then return ids[i] end
	end
	local name = ns.SpellName(ids[1])
	local info = name and C_Spell and C_Spell.GetSpellInfo and C_Spell.GetSpellInfo(name)
	if type(info) == "table" and not ns.IsSecret(info) then
		local id = info.spellID
		if id and not ns.IsSecret(id) then return id end
	end
end

-- Psychic Scream and Fear Ward wait for the global cooldown, and a silence or a wand shot shows them
-- cooling down at once too. Shadow Word: Pain as well, with no cooldown of its own (every priest's
-- from level 4, before any of these): cooling down, it's only ever one of those. One of them ready
-- says none of that is running, so another one still cooling down is on its own cooldown. Inner Focus
-- and the rest stay out: not all of them wait for the global cooldown, and one ready while it runs
-- would take it for a cooldown of their own
local SHARED = { scream = true, fearWard = true }
local REFERENCE = { key = "reference", ids = { 589, 594, 970, 992, 2767, 10892, 10893, 10894 } } -- Shadow Word: Pain
local shared = {} -- the ones you know
local coolingNow = {} -- what each one says, read once per look

local function Learn()
	for _, c in ipairs(COOLDOWNS) do
		c.spell = Resolve(c.ids)
		if not c.spell then c.since, c.own, c.blind = nil, false, nil end
	end
	REFERENCE.spell = Resolve(REFERENCE.ids)
	wipe(shared)
	for _, c in ipairs(COOLDOWNS) do
		if SHARED[c.key] and c.spell then shared[#shared + 1] = c end
	end
	if REFERENCE.spell then shared[#shared + 1] = REFERENCE end
end

-- Is it cooling down? nil when the game won't say
local function Cooling(c)
	local info = C_Spell.GetSpellCooldown(c.spell)
	if type(info) ~= "table" or ns.IsSecret(info) then return nil end
	local active = info.isActive
	if active == nil or ns.IsSecret(active) then
		local duration = info.duration
		if duration == nil or ns.IsSecret(duration) then return nil end
		active = duration > 0
	end
	return active and true or false, info
end

-- Is the global cooldown running? nil when the game won't say. While it runs, any spell shows as
-- cooling down: that alone says nothing about its own cooldown
local GCD_SPELL = 61304
local function GlobalRunning()
	local info = C_Spell.GetSpellCooldown(GCD_SPELL)
	if type(info) ~= "table" or ns.IsSecret(info) then return nil end
	local active = info.isActive
	if active == nil or ns.IsSecret(active) then
		local duration = info.duration
		if duration == nil or ns.IsSecret(duration) then return nil end
		active = duration > 0
	end
	return active and true or false
end

-- Shooting your wand: every shot shows your spells cooling down for a moment, one after another,
-- and in combat its time is hidden: none of that is their own cooldown. It lasts while Shoot
-- repeats and a little after the last shot
local shooting, shotUntil = false, 0
local function Shooting(now)
	return shooting or now < shotUntil
end

-- Are you silenced, stunned or locked out of a school? Then the game shows every spell cooling down
-- while it lasts, and none of that is the spell's own. nil when the game won't say
local function Locked(spell)
	if C_Spell.GetSpellLossOfControlCooldown then
		local _, duration = C_Spell.GetSpellLossOfControlCooldown(spell)
		if type(duration) == "number" and not ns.IsSecret(duration) and duration > 0 then return true end
	end
	if C_LossOfControl and C_LossOfControl.GetActiveLossOfControlDataCount then
		local count = C_LossOfControl.GetActiveLossOfControlDataCount()
		if type(count) == "number" and not ns.IsSecret(count) then return count > 0 end
	end
end

-- Is it cooling down on its own? true: another one is ready. false: all of them are cooling down,
-- the others not on their own cooldowns either. nil when it can't tell (only one of them known)
local function Alone(c)
	if not SHARED[c.key] then return nil end
	local any = false
	for _, other in ipairs(shared) do
		if other ~= c then
			local cooling = coolingNow[other]
			if cooling == false then return true end
			if cooling == true and not (other.real or other.own) then any = true end
		end
	end
	if any then return false end
end

-- Is that its own cooldown and not the global one? nil when the game won't say
local function Own(c, info)
	local duration = info.duration
	if duration and not ns.IsSecret(duration) then return duration > 1.6 end
	local gcd = info.isOnGCD
	if gcd ~= nil and not ns.IsSecret(gcd) then return not gcd end
	if C_Spell.GetSpellCooldownDuration then
		local timer = C_Spell.GetSpellCooldownDuration(c.spell, true)
		local zero = timer and timer.IsZero and timer:IsZero()
		-- While the global one runs this may count it too: it can't tell then
		if zero ~= nil and not ns.IsSecret(zero) then
			if not zero and GlobalRunning() ~= false then return nil end
			return not zero
		end
	end
end
ns.CooldownOwn = Own

local function Draw(parent)
	local a = {}
	a.shine = parent:CreateTexture(nil, "BACKGROUND")
	a.shine:SetPoint("CENTER")
	a.shine:SetTexture(STAR)
	a.shine:SetBlendMode("ADD")
	a.shine:SetAlpha(0)
	a.box = CreateFrame("Frame", nil, parent)
	a.box:SetPoint("CENTER")
	a.edge = a.box:CreateTexture(nil, "BACKGROUND")
	a.edge:SetColorTexture(0, 0, 0, 1)
	a.icon = a.box:CreateTexture(nil, "ARTWORK")
	a.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
	a.edge:SetAllPoints(a.box)
	return a
end

-- How it looks t seconds in: its alpha, its size, and the shine's
local function Frame(t)
	local alpha, scale
	if t < POP then
		alpha, scale = t / POP, 0.6 + 0.4 * t / POP
	elseif t < POP + HOLD then
		alpha, scale = 1, 1
	else
		local f = min((t - POP - HOLD) / FADE, 1)
		alpha, scale = 1 - f, 1 + 0.3 * f
	end
	local shine = t < SHINE and (1 - t / SHINE) * 0.9 or 0
	return alpha, scale, shine, 0.8 + 1.2 * min(t / SHINE, 1)
end

local function Paint(alpha, scale, shine, shineScale)
	local size = db.size
	art.box:SetAlpha(alpha * db.alpha / 100)
	art.box:SetSize(size * scale, size * scale)
	local px = ns.OnePixel(place)
	art.icon:ClearAllPoints()
	art.icon:SetPoint("TOPLEFT", art.box, "TOPLEFT", px, -px)
	art.icon:SetPoint("BOTTOMRIGHT", art.box, "BOTTOMRIGHT", -px, px)
	art.shine:SetAlpha(shine * db.alpha / 100)
	art.shine:SetSize(size * 1.6 * shineScale, size * 1.6 * shineScale)
end

-- While unlocked it stays up to be dragged
local function Rest()
	if playing then return end
	place:SetSize(db.size, db.size)
	if ns.unlocked and db.enabled and ns.IsPriest() then
		art.icon:SetTexture(ns.SpellIcon(COOLDOWNS[1].ids[1]))
		place:Show()
		Paint(1, 1, 0, 1)
	else
		place:Hide()
	end
end

-- The pulse for a spell: now, or after the one playing
local function Play(spell)
	art.icon:SetTexture(ns.SpellIcon(spell))
	art.shine:SetVertexColor(db.color.r, db.color.g, db.color.b)
	playing = GetTime()
	place:SetSize(db.size, db.size)
	place:Show()
	Paint(Frame(0))
end

function ns.PulseCooldown(spell)
	if playing then
		queue[#queue + 1] = spell
		return
	end
	Play(spell)
end

local function Animate()
	local t = GetTime() - playing
	if t >= POP + HOLD + FADE then
		playing = nil
		local spell = table.remove(queue, 1)
		if spell then
			Play(spell)
		else
			Rest()
		end
		return
	end
	Paint(Frame(t))
end

function ns.StyleCooldowns()
	if not place then return end
	art.shine:SetVertexColor(db.color.r, db.color.g, db.color.b)
	Rest()
end

-- Checks whether a cooldown is back
local function Check(c)
	if not c.spell then return end
	local now = GetTime()
	local cooling, info = Cooling(c)
	if cooling == nil then
		c.blind = c.blind or now
		return
	end
	-- After a stretch where the game wouldn't say, what it says now may be old news
	local stale = c.blind and now - c.blind > 1
	c.blind = nil
	-- Half a second more: the game may say the silence is over a moment before the spells
	if cooling and not c.real and (Shooting(now) or Locked(c.spell)) then c.lockedAt = now end
	local alone
	if cooling and not c.real and not c.own then alone = Alone(c) end
	if cooling and not c.real and c.lockedAt and now - c.lockedAt < 0.5 then
		-- What it shows now may be the silence's: its wait starts again when that is over
		c.own, c.since = false, now
	elseif alone == false then
		c.since = now -- all of them at once: the global cooldown, a silence or a shot. Its wait starts afresh
	elseif cooling then
		if alone then c.own, c.real = true, true end
		local own = not c.own and Own(c, info)
		if own then c.own, c.real = true, true end
		-- Only the global cooldown, as the game says: its time doesn't count. Spells cast one after
		-- another chain them for longer than any one, and that isn't the spell's own coming back.
		-- In combat it may not say whose it is: while the global one runs, the wait doesn't start
		local global = not c.own and own == nil and GlobalRunning()
		if c.own then
			c.since = c.since or now
			c.real = true -- seen for real as its own
		elseif own == false or global and not c.real then
			c.since = now -- the global one, or maybe: its wait starts afresh
		else
			c.since = c.since or now
			if global == false then c.real = true end -- the global one is over and it still cools down
		end
	elseif c.since then
		if not stale and (c.own or now - c.since > GCD_MAX) and db.enabled and db.spells[c.key] and ns.IsPriest()
			and not UnitIsDeadOrGhost("player") then
			ns.PulseCooldown(c.spell)
		end
		c.since, c.own, c.real, c.lockedAt = nil, false, nil, nil
	elseif c.own and c.castAt and now - c.castAt > 1 then
		c.own, c.real = false, nil -- the cast never showed a cooldown
	end
end

-- One look at all of them: the shared ones read first, so each compares with the same moment
local function Look()
	for _, s in ipairs(shared) do
		coolingNow[s] = (Cooling(s)) -- its first answer only
	end
	for _, c in ipairs(COOLDOWNS) do Check(c) end
end

-- Watched often only while one is cooling down, or just cast
local poller = CreateFrame("Frame")
poller:Hide()
local waited = 0
local function Busy()
	for _, c in ipairs(COOLDOWNS) do
		if c.since or c.own then return true end
	end
	return false
end
poller:SetScript("OnUpdate", function(self, elapsed)
	waited = waited + elapsed
	if waited < POLL then return end
	waited = 0
	Look()
	if not Busy() then self:Hide() end
end)

local function Watch()
	Look()
	if Busy() then poller:Show() end
end

-- /priestgod cooldowns: the pulse of the first one you know (or of Psychic Scream)
function ns.TestCooldowns()
	if not ns.IsPriest() then return end
	for _, c in ipairs(COOLDOWNS) do
		if c.spell and db.spells[c.key] then
			ns.PulseCooldown(c.spell)
			return
		end
	end
	ns.PulseCooldown(COOLDOWNS[1].ids[1])
end
ns.commands.cooldowns = ns.TestCooldowns
ns.commands.reutilizaciones = ns.TestCooldowns
ns.commands.cd = ns.TestCooldowns

-- For the tests
function ns.CooldownsState(key)
	local c
	for _, x in ipairs(COOLDOWNS) do
		if x.key == key then c = x end
	end
	return { place = place, art = art, poller = poller, queue = queue, spell = c and c.spell, since = c and c.since,
		own = c and c.own }
end

local events = CreateFrame("Frame")
events:RegisterEvent("PLAYER_LOGIN")
events:SetScript("OnEvent", function(self, event, unit, _, spellID)
	if event == "PLAYER_LOGIN" then
		self:UnregisterEvent("PLAYER_LOGIN") -- built once
		db = ns.db.cooldowns
		place = CreateFrame("Frame", "PriestGodPulse", UIParent)
		place:SetFrameStrata("HIGH")
		place:SetSize(db.size, db.size)
		place:Hide()
		art = Draw(place)
		place:SetScript("OnUpdate", function()
			if playing then Animate() end
		end)
		ns.Movable(place, "pulse", DEFAULT_POINT, L.PULSE_NAME)
		table.insert(ns.refreshers, ns.StyleCooldowns)
		Learn()
		self:RegisterEvent("SPELL_UPDATE_COOLDOWN")
		self:RegisterEvent("SPELLS_CHANGED")
		self:RegisterUnitEvent("UNIT_SPELLCAST_SUCCEEDED", "player")
		pcall(self.RegisterEvent, self, "START_AUTOREPEAT_SPELL") -- an event the game doesn't have would stop the file
		pcall(self.RegisterEvent, self, "STOP_AUTOREPEAT_SPELL")
		ns.StyleCooldowns()
		Watch()
	elseif event == "SPELLS_CHANGED" then
		Learn()
		Watch()
	elseif event == "UNIT_SPELLCAST_SUCCEEDED" then
		if unit ~= "player" or not spellID or ns.IsSecret(spellID) then return end
		local name = ns.SpellName(spellID)
		for _, c in ipairs(COOLDOWNS) do
			-- That spell, or the same one under another number (another rank)
			if c.spell and (spellID == c.spell or name and not ns.IsSecret(name) and name == ns.SpellName(c.spell)) then
				c.own, c.castAt = true, GetTime()
			end
		end
		Watch()
	elseif event == "SPELL_UPDATE_COOLDOWN" then
		Watch()
	elseif event == "START_AUTOREPEAT_SPELL" then
		shooting = true
		Watch()
	elseif event == "STOP_AUTOREPEAT_SPELL" then
		shooting, shotUntil = false, GetTime() + 2.5 -- the last shot's wait
		Watch()
	end
end)
