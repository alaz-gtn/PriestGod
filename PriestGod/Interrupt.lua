local _, ns = ...
local L = ns.L

-- Silence ready: when your enemy target is casting and your Silence (Shadow talent, the priest's
-- only interrupt) is ready and within reach, its icon and its name, clear, beside the target's
-- nameplate. The game tells addons when a unit starts and stops casting (UNIT_SPELLCAST_START and
-- the rest), in combat too; what it casts may be secret, and then it's taken as a cast that can be
-- interrupted. Whether Silence is cooling down is public in combat (isActive); its reach, when the
-- game hides it, isn't held against it. A plain frame, so it can sit on the nameplate in a fight
local SILENCE = { 15487 }
local DEFAULT_POINT = { "CENTER", "CENTER", 0, 60 } -- where it goes when the target has no nameplate
local POLL = 0.1
local TEST_SECONDS = 4

local db, frame, spot
local spell -- the Silence you know
local casting = false -- your target is casting or channelling
local locked = false -- what it casts can't be interrupted
local testUntil = 0

local function Learn()
	spell = nil
	if ns.Knows(SILENCE) then spell = SILENCE[1] end
end

local function Hostile()
	if not UnitExists("target") then return false end
	local hostile = UnitCanAttack("player", "target")
	if ns.IsSecret(hostile) then return true end
	return hostile and true or false
end

-- Ready: not cooling down, or only for the global cooldown when the game says so
local function Ready()
	local info = C_Spell.GetSpellCooldown(spell)
	if type(info) ~= "table" or ns.IsSecret(info) then return false end
	local active = info.isActive
	if active == nil or ns.IsSecret(active) then
		local duration = info.duration
		if duration == nil or ns.IsSecret(duration) then return false end
		active = duration > 0
	end
	if not active then return true end
	local gcd = info.isOnGCD
	return gcd ~= nil and not ns.IsSecret(gcd) and gcd == true
end

-- Out of reach only when the game says so
local function Reach()
	local name = ns.SpellName(spell)
	local within = name and C_Spell and C_Spell.IsSpellInRange and C_Spell.IsSpellInRange(name, "target")
	if ns.IsSecret(within) or within == nil then return true end
	return within == true or within == 1
end

-- What the target is doing now: casting or channelling, and whether that can't be interrupted. A
-- value the game hides still says it's casting. Whether it can be cut comes as the game hands it
-- over: in a fight Forever may hide it, and then it's kept secret (the game shows or hides the
-- icon itself, below), not taken as a yes: that showed Silence for a spell no one can cut
local function ReadCast()
	if not UnitExists("target") then return false, false end
	for _, read in ipairs({ UnitCastingInfo, UnitChannelInfo }) do
		if read then
			local values = { read("target") }
			-- notInterruptible and the cast bar's number (never hidden) sit in different places for the two:
			-- 8th and 10th of a cast, 7th and 11th of a channel
			local shield, castBar
			if read == UnitCastingInfo then shield, castBar = values[8], values[10] else shield, castBar = values[7], values[11] end
			local name = values[1]
			if ns.IsSecret(name) or name ~= nil or (not ns.IsSecret(castBar) and castBar ~= nil) then
				if ns.IsSecret(shield) then return true, shield end
				return true, shield == true
			end
		end
	end
	return false, false
end

local function Place()
	local plate = not ns.unlocked and C_NamePlate and C_NamePlate.GetNamePlateForUnit
		and C_NamePlate.GetNamePlateForUnit("target")
	if frame.anchor == (plate or spot) then return end
	frame.anchor = plate or spot
	frame:ClearAllPoints()
	if plate then
		-- At the left of its health bar, clear of the range number above it
		local unitFrame = plate.UnitFrame
		local bar = unitFrame and (unitFrame.healthBar or unitFrame.HealthBarsContainer and unitFrame.HealthBarsContainer.healthBar)
		frame:SetPoint("RIGHT", bar or plate, "LEFT", -6, 0)
	else
		frame:SetPoint("CENTER", spot)
	end
end

function ns.StyleInterrupt()
	if not frame then return end
	local size = db.size
	frame:SetSize(size, size)
	local px = ns.OnePixel(frame)
	frame.edge:ClearAllPoints()
	frame.edge:SetPoint("TOPLEFT", -px, px)
	frame.edge:SetPoint("BOTTOMRIGHT", px, -px)
	frame.icon:SetTexture(ns.SpellIcon(SILENCE[1]))
	frame.glow:SetSize(size * 2.4, size * 2.4)
	ns.UseFont(frame.text, ns.FONTS[ns.db.range.font], max(floor(size * 0.4), 12), "THICKOUTLINE")
	frame.text:SetText(format(L.INTERRUPT_NOW, strupper(ns.SpellName(SILENCE[1]) or "Silence")))
	ns.UpdateInterrupt()
end

function ns.UpdateInterrupt()
	if not frame then return end
	local show
	local hidden = false -- whether it can be cut is a secret
	if ns.unlocked or GetTime() < testUntil then
		show = db.enabled and ns.IsPriest()
	else
		-- A secret can't be compared: only a plain "can't be cut" hides it here
		hidden = ns.IsSecret(locked)
		show = db.enabled and ns.IsPriest() and spell and casting and (hidden or not locked) and Hostile() and Ready()
			and Reach() and not UnitIsDeadOrGhost("player")
	end
	if show then
		-- The game shows or hides what's inside as it knows: the secret is "can't be cut", true hides it
		frame.inner:SetAlpha(1)
		if hidden then pcall(frame.inner.SetAlphaFromBoolean, frame.inner, locked, 0, 1) end
		Place()
		if not frame.blink:IsPlaying() then frame.blink:Play() end
		frame:Show()
	else
		frame.blink:Stop()
		frame:Hide()
	end
end

-- /priestgod silence: shows it for a moment
function ns.TestInterrupt()
	testUntil = GetTime() + TEST_SECONDS
	ns.UpdateInterrupt()
	C_Timer.After(TEST_SECONDS + 0.1, ns.UpdateInterrupt)
end
ns.commands.silence = ns.TestInterrupt
ns.commands.silencio = ns.TestInterrupt

-- For the tests
function ns.InterruptState()
	return { frame = frame, spot = spot, spell = spell, casting = casting, locked = locked }
end

local events = CreateFrame("Frame")
local function Listen(event, unit)
	-- An event the game doesn't have would stop the rest of the file
	if unit then pcall(events.RegisterUnitEvent, events, event, unit) else pcall(events.RegisterEvent, events, event) end
end
local STARTS = { UNIT_SPELLCAST_START = true, UNIT_SPELLCAST_CHANNEL_START = true }
local STOPS = { UNIT_SPELLCAST_STOP = true, UNIT_SPELLCAST_CHANNEL_STOP = true, UNIT_SPELLCAST_INTERRUPTED = true,
	UNIT_SPELLCAST_FAILED = true, UNIT_SPELLCAST_SUCCEEDED = true }

events:RegisterEvent("PLAYER_LOGIN")
events:SetScript("OnEvent", function(self, event, unit)
	if event == "PLAYER_LOGIN" then
		self:UnregisterEvent("PLAYER_LOGIN")
		db = ns.db.interrupt
		spot = CreateFrame("Frame", "PriestGodInterruptSpot", UIParent)
		spot:SetSize(60, 60)
		frame = CreateFrame("Frame", "PriestGodInterrupt", UIParent)
		frame:SetFrameStrata("HIGH")
		frame:Hide()
		-- Everything inside a frame of its own: the game hides it when the cast can't be cut
		frame.inner = CreateFrame("Frame", nil, frame)
		frame.inner:SetAllPoints()
		frame.glow = frame.inner:CreateTexture(nil, "BACKGROUND", nil, -2)
		frame.glow:SetTexture(ns.GLOW)
		frame.glow:SetBlendMode("ADD")
		frame.glow:SetPoint("CENTER")
		frame.glow:SetVertexColor(ns.ACCENT[1], ns.ACCENT[2], ns.ACCENT[3], 0.8)
		frame.edge = frame.inner:CreateTexture(nil, "BACKGROUND", nil, -1)
		frame.edge:SetColorTexture(0, 0, 0, 1)
		frame.icon = frame.inner:CreateTexture(nil, "ARTWORK")
		frame.icon:SetAllPoints()
		frame.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
		frame.text = frame.inner:CreateFontString(nil, "OVERLAY")
		frame.text:SetPoint("BOTTOM", frame, "TOP", 0, 3)
		frame.text:SetTextColor(ns.ACCENT[1], ns.ACCENT[2], ns.ACCENT[3])
		-- It catches the eye: the glow breathes quickly
		frame.blink = frame.glow:CreateAnimationGroup()
		frame.blink:SetLooping("BOUNCE")
		local fade = frame.blink:CreateAnimation("Alpha")
		fade:SetFromAlpha(0.3)
		fade:SetToAlpha(1)
		fade:SetDuration(0.3)
		ns.Movable(spot, "interrupt", DEFAULT_POINT, L.INTERRUPT_NAME)
		table.insert(ns.refreshers, ns.StyleInterrupt)
		Learn()
		Listen("SPELLS_CHANGED")
		Listen("PLAYER_TARGET_CHANGED")
		Listen("SPELL_UPDATE_COOLDOWN")
		for e in pairs(STARTS) do Listen(e, "target") end
		for e in pairs(STOPS) do Listen(e, "target") end
		Listen("UNIT_SPELLCAST_NOT_INTERRUPTIBLE", "target")
		Listen("UNIT_SPELLCAST_INTERRUPTIBLE", "target")
		-- While it's casting, readiness and reach change as you go: a look every tenth of a second
		local since = 0
		frame:SetScript("OnUpdate", nil)
		self:SetScript("OnUpdate", function(_, elapsed)
			if not casting then return end
			since = since + elapsed
			if since < POLL then return end
			since = 0
			ns.UpdateInterrupt()
		end)
		ns.StyleInterrupt()
		return
	elseif event == "SPELLS_CHANGED" then
		Learn()
	elseif event == "PLAYER_TARGET_CHANGED" then
		casting, locked = ReadCast()
		frame.anchor = nil -- placed again: another nameplate
	elseif STARTS[event] then
		if unit ~= "target" then return end
		local _, shield = ReadCast()
		casting, locked = true, shield
	elseif STOPS[event] then
		if unit ~= "target" then return end
		casting, locked = ReadCast()
	elseif event == "UNIT_SPELLCAST_NOT_INTERRUPTIBLE" then
		if unit == "target" then locked = true end
	elseif event == "UNIT_SPELLCAST_INTERRUPTIBLE" then
		if unit == "target" then locked = false end
	end
	ns.UpdateInterrupt()
end)
