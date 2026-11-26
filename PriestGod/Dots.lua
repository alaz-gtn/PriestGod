local _, ns = ...
local L = ns.L

-- Your effects on your target, with the seconds they have left: Shadow Word: Pain, Devouring Plague
-- (every priest's in Forever), Holy Fire, Vampiric Embrace, the stacks of Shadow Weaving, Shackle
-- Undead, a troll's Hex of Weakness, and Weakened Soul on a friend you shielded (when you can shield
-- them again). Small icons with a thin black edge, in a row.
-- Your target's debuffs are secret in combat, so the game shows them itself, as RogueGod's Death
-- Mark: an aura container for each, on your target, only yours (HARMFUL|PLAYER, as ForeverAuras's
-- Own Only), and the game writes the seconds. Only the spells you know get one. They sit in a place
-- of their own you move with Move displays, not on the nameplate: the game won't let addons move
-- what it draws in a fight, and with each new target they'd stay on the last one's plate
local DOTS = {
	{ key = "pain", ids = { 589, 594, 970, 992, 2767, 10892, 10893, 10894 } }, -- Shadow Word: Pain
	{ key = "plague", ids = { 2944, 19276, 19277, 19278, 19279, 19280 } }, -- Devouring Plague
	{ key = "holyFire", ids = { 14914, 15262, 15263, 15264, 15265, 15266, 15267, 15261 } }, -- Holy Fire, its burn
	{ key = "embrace", ids = { 15286 } }, -- Vampiric Embrace
	-- Shadow Weaving: the talent (15257) puts this debuff, up to five stacks
	{ key = "weaving", ids = { 15258 }, talent = { 15257 }, stacks = true },
	{ key = "shackle", ids = { 9484, 9485, 10955 } }, -- Shackle Undead
	{ key = "hex", ids = { 9035, 19281, 19282, 19283, 19284, 19285 } }, -- Hex of Weakness (Troll)
	-- Weakened Soul on a friend you shielded: yours, from your Power Word: Shield
	{ key = "weakened", ids = { 6788 }, talent = { 17, 592, 600, 3747, 6065, 6066, 10898, 10899, 10900, 10901 } },
}
ns.DOTS = DOTS
local DEFAULT_POINT = { "CENTER", "CENTER", 0, 120 } -- above your character, under the reminders
local TEST_SECONDS = 6
local SAMPLE = { 18, 24, 9, 30, 15, 50, 120, 12 } -- the samples' seconds, as if

local db
local place, sample
local pending
local sampleUntil = 0
local formatter -- how the game writes the seconds left: a plain number, rounded up

local function Wanted(e)
	return db.enabled and db.spells[e.key] and ns.IsPriest() and ns.Knows(e.talent or e.ids)
end

-- 18, 17 ... 1: whole seconds rounded up, as a countdown goes
local function Formatter()
	if formatter == nil then
		formatter = false
		local rounding = Enum and Enum.NumericRuleFormatRounding
		if rounding and C_StringUtil and C_StringUtil.CreateNumericRuleFormatter then
			local ok, made = pcall(C_StringUtil.CreateNumericRuleFormatter)
			if ok and made and pcall(made.SetBreakpoints, made, {
				{ threshold = 0, format = "" },
				{ threshold = 0.000001, format = "%d", step = 1, rounding = rounding.Up },
			}) then
				formatter = made
			end
		end
	end
	return formatter or nil
end

-- An icon with a thin black edge, the seconds under it and, for Shadow Weaving, its stacks in its corner
local function Draw(parent, e)
	local a = {}
	a.edge = parent:CreateTexture(nil, "BORDER")
	a.edge:SetColorTexture(0, 0, 0, 1)
	a.icon = parent:CreateTexture(nil, "ARTWORK")
	a.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
	a.icon:SetTexture(ns.SpellIcon(e.ids[1]))
	a.timer = parent:CreateFontString(nil, "OVERLAY")
	-- A font from the start: the game may write the seconds before the addon styles it
	ns.UseFont(a.timer, nil, 13, "OUTLINE")
	if e.stacks then
		a.count = parent:CreateFontString(nil, "OVERLAY")
		ns.UseFont(a.count, nil, 12, "OUTLINE")
	end
	return a
end

local function Fit(a, parent)
	local size = db.size
	local px = ns.OnePixel(parent)
	a.icon:ClearAllPoints()
	a.icon:SetPoint("TOP", parent, "TOP", 0, 0)
	a.icon:SetSize(size, size)
	a.edge:ClearAllPoints()
	a.edge:SetPoint("TOPLEFT", a.icon, -px, px)
	a.edge:SetPoint("BOTTOMRIGHT", a.icon, px, -px)
	a.timer:ClearAllPoints()
	a.timer:SetPoint("TOP", a.icon, "BOTTOM", 0, -2)
	ns.UseFont(a.timer, ns.FONTS[ns.db.range.font], db.timerSize, "OUTLINE")
	a.timer:SetTextColor(1, 1, 1)
	if a.count then
		a.count:ClearAllPoints()
		a.count:SetPoint("BOTTOMRIGHT", a.icon, "BOTTOMRIGHT", -1, 1)
		ns.UseFont(a.count, ns.FONTS[ns.db.range.font], max(floor(db.size * 0.45), 10), "THICKOUTLINE")
		a.count:SetTextColor(ns.ACCENT[1], ns.ACCENT[2], ns.ACCENT[3])
	end
end

local function Height()
	return db.size + db.timerSize + 4
end

-- The game's button: the drawing goes in, the aura's own icon, its seconds and its stacks
local function Dress(button, e)
	button:SetAllPoints(e.box)
	button:EnableMouse(false)
	local a = Draw(button, e)
	a.button = button
	e.dressed = a
	Fit(a, button)
	pcall(button.SetIcon, button, a.icon)
	local options = Formatter() and { textFormatter = Formatter() }
	if not (pcall(button.SetDurationText, button, a.timer, options)
		or options and pcall(button.SetDurationText, button, a.timer)) then
		a.timer:Hide()
	end
	if a.count and not (button.SetApplicationCount and pcall(button.SetApplicationCount, button, a.count)) then
		a.count:Hide()
	end
end

local function Container(box, key, filter, spells)
	if not (CustomAuraContainerAuraProcessingPolicy and C_UnitAuras) then return end
	local ok, aurasBox = pcall(CreateFrame, "AuraContainer", nil, box, "CustomAuraContainerTemplate")
	if not ok or not aurasBox then return end
	aurasBox:SetAllPoints(box)
	aurasBox:SetEnabled(false)
	aurasBox:SetAuraProcessingPolicy(CustomAuraContainerAuraProcessingPolicy.None)
	if not pcall(aurasBox.AddAuraSlot, aurasBox, key, filter, {
		candidateFilters = { includeSpellIDs = spells },
		initializeFrame = box.dress,
	}) then
		return
	end
	aurasBox:SetUnit("target")
	aurasBox:SetEnabled(true)
	return aurasBox
end

-- Side by side, centred on the place: the ones your build gets, in their order
local function Layout()
	local shown = {}
	for _, e in ipairs(DOTS) do
		if e.box and Wanted(e) then shown[#shown + 1] = e end
	end
	local step = db.size + db.gap
	local x = -(#shown - 1) * step / 2
	for _, e in ipairs(DOTS) do
		if e.box then
			local on = Wanted(e) and true or false
			e.box:SetSize(db.size + 8, Height())
			if on then
				e.box:ClearAllPoints()
				e.box:SetPoint("TOP", place, "TOP", x, 0)
				x = x + step
			end
			e.box:SetShown(on)
			if e.dressed then pcall(Fit, e.dressed, e.dressed.button) end
		end
	end
	place:SetSize(max(#shown, 1) * step, Height())
end

-- Built out of combat, for the spells you know
local function Build()
	if InCombatLockdown() then
		pending = true
		return
	end
	if not (ns.IsPriest() and place) then return end
	for _, e in ipairs(DOTS) do
		if not e.box and not e.broken and Wanted(e) then
			local spells = {}
			for _, id in ipairs(e.ids) do spells[id] = true end
			local box = CreateFrame("Frame", nil, UIParent)
			box:SetFrameStrata("MEDIUM")
			box.dress = function(button) Dress(button, e) end
			e.box = box
			-- Only yours; a game that won't take that gets anyone's
			e.container = Container(box, "PriestGodDot" .. e.key, "HARMFUL|PLAYER", spells)
				or Container(box, "PriestGodDot" .. e.key, "HARMFUL", spells)
			if not e.container then
				e.box, e.broken = nil, true
				box:Hide()
			end
		end
	end
	Layout()
end

local function Sampling()
	-- Another class sees nothing, not even a sample tried from the options
	return ns.IsPriest() and ((ns.unlocked and db.enabled) or GetTime() < sampleUntil)
end

-- The samples: an icon for each you'd see, with some seconds
function ns.UpdateDots()
	if not place then return end
	local sampling = Sampling()
	sample:SetShown(sampling and true or false)
	if not sampling then return end
	local list = {}
	for _, e in ipairs(DOTS) do
		if db.spells[e.key] and (ns.unlocked or Wanted(e)) then list[#list + 1] = e end
	end
	if #list == 0 then list[1] = DOTS[1] end
	local step = db.size + db.gap
	local x = -(#list - 1) * step / 2
	for i = 1, #DOTS do
		local s = sample.icons[i]
		local e = list[i]
		if e then
			s.icon:SetTexture(ns.SpellIcon(e.ids[1]))
			s.frame:ClearAllPoints()
			s.frame:SetPoint("TOP", sample, "TOP", x, 0)
			s.frame:SetSize(db.size + 8, Height())
			Fit(s, s.frame)
			s.timer:SetText(format("%d", SAMPLE[i]))
			s.frame:Show()
			x = x + step
		else
			s.frame:Hide()
		end
	end
end

function ns.StyleDots()
	if not place then return end
	-- The game's boxes wait for the end of a fight
	if InCombatLockdown() then
		pending = true
	else
		Layout()
	end
	sample:ClearAllPoints()
	sample:SetAllPoints(place)
	ns.UpdateDots()
end

function ns.TestDots()
	sampleUntil = GetTime() + TEST_SECONDS
	ns.UpdateDots()
	C_Timer.After(TEST_SECONDS + 0.1, ns.UpdateDots)
end
ns.commands.dots = ns.TestDots
ns.commands.objetivo = ns.TestDots

-- For the tests
function ns.DotsState(key)
	for _, e in ipairs(DOTS) do
		if e.key == key then return { box = e.box, container = e.container, dressed = e.dressed, place = place, sample = sample } end
	end
	return { place = place, sample = sample }
end

local events = CreateFrame("Frame")
events:RegisterEvent("PLAYER_LOGIN")
events:SetScript("OnEvent", function(self, event)
	if event == "PLAYER_LOGIN" then
		self:UnregisterEvent("PLAYER_LOGIN")
		db = ns.db.dots
		place = CreateFrame("Frame", "PriestGodDots", UIParent)
		place:SetSize(db.size, Height())
		ns.Movable(place, "dots", DEFAULT_POINT, L.DOTS_NAME)
		sample = CreateFrame("Frame", nil, place)
		sample:SetAllPoints(place)
		sample.icons = {}
		for i = 1, #DOTS do
			local f = CreateFrame("Frame", nil, sample)
			local s = Draw(f, DOTS[i])
			s.frame = f
			sample.icons[i] = s
		end
		sample:Hide()
		table.insert(ns.refreshers, ns.StyleDots)
		self:RegisterEvent("SPELLS_CHANGED")
		self:RegisterEvent("PLAYER_REGEN_ENABLED")
		pcall(self.RegisterEvent, self, "PLAYER_TARGET_CHANGED")
		Build()
		ns.StyleDots()
	elseif event == "SPELLS_CHANGED" then
		Build()
	elseif event == "PLAYER_REGEN_ENABLED" then
		if pending then
			pending = false
			Build()
			ns.StyleDots()
		end
	elseif event == "PLAYER_TARGET_CHANGED" then
		-- The game reads a unit's auras again only when they change: a new target is read now
		for _, e in ipairs(DOTS) do
			if e.container then pcall(e.container.UpdateAllAuras, e.container) end
		end
	end
end)
