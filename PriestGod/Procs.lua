local _, ns = ...
local L = ns.L

-- The priest's procs, each with its own small drawing around you:
-- - Spirit Tap (Shadow: after a kill, Spirit +100% and half your mana regen while casting, 15 sec):
--   gold columns of light rising at your sides, with its seconds underneath
-- - Dark Inspiration (Shadow, Forever's: Mind Blast or a full Mind Flay, Spirit +15% for 10 sec):
--   thin violet columns closer in, faint and with no seconds, as it comes with nearly every Mind Blast
-- - Inner Focus (Discipline: your next spell costs no mana): a pale blue halo turning over your
--   head, until you cast. It has no end of its own, so no seconds
-- - Focused Casting (Discipline, Martyrdom: after a critical hit on you, 6 sec without losing
--   casting time): a ring of light on the ground at your feet, its seconds in the middle
-- - Power Infusion (Discipline: +20% spell damage and healing for 15 sec, yours or another priest's):
--   a warm glow around you, its seconds above your head
-- Each is watched only with its talent (Power Infusion always: another priest can give it to you).
-- A burst as it comes, then a calmer version while it lasts. Forever keeps your buffs from addons
-- in combat, so the game shows them itself, as MageGod's lightning and HunterGod's wind: an aura
-- container watches your buffs for each proc, the drawing goes inside its button, and the game
-- plays the animations it's given: the burst once as the buff comes, the calm ones over and over
-- while it's on. Nothing in there can be touched in combat; the addon only builds it, and fits it
-- to your settings out of combat
local MEDIA = "Interface\\AddOns\\PriestGod\\media\\"
local HEIGHT = 440
local SIDE_WIDTH = 110 -- room for a column of light and its glow
local HALO_Y, RING_Y = 150, -150 -- over your head, and on the ground at your feet
local RISE = { 1.5, 1.7 } -- one round of each column's light while it lasts: slow, and apart
local BURST = 0.5 -- one round of the burst as it comes: it plays three, the last one fading out
local TURN = 3 -- the halo's beads going a sixth of the way round
local SPIN = 0.3 -- and as it comes, fast: four rounds, the first coming in and the last fading out
local LAND = 0.25 -- the halo or the ring settling into place as it comes
local BREATH = 1.4 -- each half of a glow's breath
local TEST_SECONDS = 5
local DEFAULT_POINT = { "CENTER", "CENTER", 0, -20 } -- a little under the middle, around your character

-- talent: watched only with it (nil: always). seconds: how long the buff lasts, for the sample's
-- countdown (none: no seconds shown). timerY: where they go. inner: how far out the columns go,
-- as a share of the space between the sides
local EFFECTS = {
	{ key = "spirit", spells = { 15271 }, talent = 15270, seconds = 15, timerY = -205, draw = "columns", inner = 1 },
	{ key = "dark", spells = { 1326168 }, talent = 1326159, draw = "columns", inner = 0.45, thin = true },
	{ key = "focus", spells = { 14751 }, talent = 14751, draw = "halo" },
	{ key = "focused", spells = { 27828 }, talent = 14531, seconds = 6, timerY = RING_Y, small = true, draw = "ring" },
	{ key = "infusion", spells = { 10060 }, seconds = 15, timerY = HALO_Y + 52, draw = "glow" },
}
local byKey = {}
ns.PROC_SPELLS, ns.PROC_ORDER = {}, {}
for _, e in ipairs(EFFECTS) do
	byKey[e.key] = e
	e.default = {}
	for _, id in ipairs(e.spells) do e.default[id] = true end
	ns.PROC_SPELLS[e.key] = e.spells
	ns.PROC_ORDER[#ns.PROC_ORDER + 1] = e.key
end

local db
local place, spot -- where it all goes (the box you drag), and the samples you see while moving it or trying it
local pending -- something to do once the fight is over
local formatter -- how the game writes the seconds left: a plain number, rounded up
local arts = {} -- every drawing, to fit them to your settings

local function SpellName(id)
	local name = C_Spell and C_Spell.GetSpellName and C_Spell.GetSpellName(id)
	if name and not ns.IsSecret(name) then return name end
end

-- "Spirit Tap", "Inner Focus": its spells' names as the game writes them
function ns.ProcName(key)
	local names, seen = {}, {}
	for _, id in ipairs(byKey[key].spells) do
		local name = SpellName(id)
		if name and not seen[name] then
			seen[name] = true
			names[#names + 1] = name
		end
	end
	return #names > 0 and table.concat(names, " / ") or key
end

-- Whether this build can get it: its talent learned (or none needed)
local function Wanted(e)
	return ns.IsPriest() and (not e.talent or ns.Knows({ e.talent }))
end
ns.ProcWanted = function(key) return Wanted(byKey[key]) end

local function Width()
	return 2 * db.gap + SIDE_WIDTH
end

-- A colour taken toward white: the core of a light is nearly white whatever its colour
local function Mix(c, toWhite)
	return c.r + (1 - c.r) * toWhite, c.g + (1 - c.g) * toWhite, c.b + (1 - c.b) * toWhite
end

-- Your colour, the space between the sides and the strength of each layer
local function Fit(art)
	local e = byKey[art.key]
	local color = db[art.key].color
	for _, entry in ipairs(art.tinted) do
		pcall(entry[1].SetVertexColor, entry[1], Mix(color, entry[2]))
	end
	for _, entry in ipairs(art.placed) do
		local texture, side, y = entry[1], entry[2], entry[3]
		pcall(texture.ClearAllPoints, texture)
		pcall(texture.SetPoint, texture, "CENTER", art.parent, "CENTER", side * floor(db.gap * (e.inner or 1) + 0.5), y)
	end
	-- Dark Inspiration comes with nearly every Mind Blast: fainter than the rest
	local soft = e.thin and 0.6 or 1
	pcall(art.calm.SetAlpha, art.calm, db.calm / 100 * soft)
	pcall(art.strike.SetAlpha, art.strike, db.alpha / 100 * soft)
	-- The seconds left: the range's font, outlined, in a lighter shade of the colour
	if art.timer then
		local size = e.small and max(floor(db.timerSize * 0.8), 10) or db.timerSize
		pcall(ns.UseFont, art.timer, ns.FONTS[ns.db.range.font], size, "OUTLINE")
		pcall(art.timer.SetTextColor, art.timer, Mix(color, 0.55))
		pcall(art.timer.SetShown, art.timer, db.timer and not art.noTimer)
	end
end

-- 15, 14 ... 1: whole seconds rounded up, as a countdown goes. Without it the game writes "15 s"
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

-- Drawing pieces. The textures rest invisible and only a playing animation shows them, so if the
-- game doesn't play them nothing shows, not a still picture. side: -1 left, 1 right, 0 the middle
local function Tex(art, layer, file, drawLayer, sublevel, side, y, w, h, toWhite)
	local t = layer:CreateTexture(nil, drawLayer, nil, sublevel)
	t:SetTexture(MEDIA .. file)
	t:SetBlendMode("ADD")
	t:SetSize(w, h)
	t:SetAlpha(0)
	art.tinted[#art.tinted + 1] = { t, toWhite }
	art.placed[#art.placed + 1] = { t, side, y }
	return t
end

-- Animations go to two lists: shown (they loop while the buff is on) and assigned (once, as it comes)
local function Group(art, list, loop)
	local group = art.parent:CreateAnimationGroup()
	if loop then group:SetLooping("REPEAT") end
	list[#list + 1] = group
	return group
end

local function Fade(group, target, from, to, order, seconds)
	local a = group:CreateAnimation("Alpha")
	a:SetTarget(target)
	a:SetFromAlpha(from)
	a:SetToAlpha(to)
	a:SetOrder(order)
	a:SetDuration(seconds)
end

local function Grow(group, target, from, to, order, seconds)
	local a = group:CreateAnimation("Scale")
	a:SetTarget(target)
	a:SetOrigin("CENTER", 0, 0)
	a:SetOrder(order)
	a:SetDuration(seconds)
	if a.SetScaleFrom then
		a:SetScaleFrom(from, from)
		a:SetScaleTo(to, to)
	else
		a:SetScale(to / from, to / from)
	end
end

-- The sixteen pictures of a sheet in turn
local function Flip(group, target, order, seconds)
	local a = group:CreateAnimation("FlipBook")
	a:SetTarget(target)
	a:SetOrder(order)
	a:SetDuration(seconds)
	a:SetFlipBookRows(4)
	a:SetFlipBookColumns(4)
	a:SetFlipBookFrames(16)
	a:SetFlipBookFrameWidth(0)
	a:SetFlipBookFrameHeight(0)
end

-- A flash as it comes: in at once, then growing as it fades
local function Flash(art, group, flash, wait)
	local order = 1
	if wait then
		Fade(group, flash, 0, 0, 1, wait)
		order = 2
	end
	Fade(group, flash, 0, 1, order, 0.07)
	Grow(group, flash, 0.5, 1, order, 0.07)
	Fade(group, flash, 1, 0, order + 1, 0.45)
	Grow(group, flash, 1, 1.5, order + 1, 0.45)
end

-- A column of light on each side of you: a soft glow, and motes and rays rising in it
local function Columns(art, thin)
	local w = thin and 0.6 or 1
	local function Column(layer, side)
		return Tex(art, layer, "proc_aura", "BACKGROUND", 0, side, 0, 80 * w, 300, 0),
			Tex(art, layer, "light_glow", "ARTWORK", 0, side, 0, 72 * w, 290, 0),
			Tex(art, layer, "light_core", "ARTWORK", 1, side, 0, 72 * w, 290, 0.7)
	end
	-- While it lasts: the light rising slowly and its glow breathing
	local breath = Group(art, art.shown, true)
	for i, side in ipairs({ -1, 1 }) do
		local glow, lightGlow, lightCore = Column(art.calm, side)
		local rise = Group(art, art.shown, true)
		for _, light in ipairs({ lightGlow, lightCore }) do
			Flip(rise, light, 1, RISE[i])
			Fade(rise, light, 1, 1, 1, RISE[i]) -- what shows it
		end
		Fade(breath, glow, 0.35, 0.85, 1, BREATH)
		Fade(breath, glow, 0.85, 0.35, 2, BREATH)
	end
	-- As it comes: a flash, the light at full and faster for over a second, and then it fades into
	-- the calm
	local bursts, glows, flashes = Group(art, art.assigned), Group(art, art.assigned), Group(art, art.assigned)
	for _, side in ipairs({ -1, 1 }) do
		local glow, lightGlow, lightCore = Column(art.strike, side)
		local flash = Tex(art, art.strike, "proc_aura", "OVERLAY", 0, side, 0, 110 * w, 360, 0.4)
		for order = 1, 3 do
			for _, light in ipairs({ lightGlow, lightCore }) do
				Flip(bursts, light, order, BURST)
				Fade(bursts, light, 1, order < 3 and 1 or 0, order, BURST)
			end
		end
		Fade(glows, glow, 0, 0.95, 1, 0.1)
		Fade(glows, glow, 0.95, 0.95, 2, 2 * BURST - 0.1)
		Fade(glows, glow, 0.95, 0, 3, BURST)
		Flash(art, flashes, flash)
	end
end

-- A ring of light seen from the side, its beads turning: a halo over your head, or a ring on the
-- ground at your feet. It settles into place from big as it comes, spinning fast, with a flash
local function Ring(art, y, w, h)
	local function Pieces(layer)
		return Tex(art, layer, "proc_spot", "BACKGROUND", 0, 0, y, w * 1.1, h * 1.1, 0),
			Tex(art, layer, "halo_glow", "ARTWORK", 0, 0, y, w, h, 0),
			Tex(art, layer, "halo_core", "ARTWORK", 1, 0, y, w, h, 0.65)
	end
	-- While it lasts: the beads going slowly round, its glow breathing
	local glow, beadGlow, beadCore = Pieces(art.calm)
	local turn = Group(art, art.shown, true)
	for _, bead in ipairs({ beadGlow, beadCore }) do
		Flip(turn, bead, 1, TURN)
		Fade(turn, bead, 1, 1, 1, TURN)
	end
	local breath = Group(art, art.shown, true)
	Fade(breath, glow, 0.25, 0.65, 1, BREATH)
	Fade(breath, glow, 0.65, 0.25, 2, BREATH)
	-- As it comes: from big into place, spinning fast, a flash as it settles, then into the calm
	local landGlow, spinGlow, spinCore = Pieces(art.strike)
	local flash = Tex(art, art.strike, "proc_spot", "OVERLAY", 0, 0, y, w * 1.25, h * 1.3, 0.35)
	local spin = Group(art, art.assigned)
	for order = 1, 4 do
		for _, bead in ipairs({ spinGlow, spinCore }) do
			Flip(spin, bead, order, SPIN)
			Fade(spin, bead, order == 1 and 0 or 1, order < 4 and 1 or 0, order, SPIN)
			if order == 1 then Grow(spin, bead, 2, 1, 1, SPIN) end
		end
	end
	local glows = Group(art, art.assigned)
	Fade(glows, landGlow, 0, 0.9, 1, LAND)
	Fade(glows, landGlow, 0.9, 0.9, 2, 0.6)
	Fade(glows, landGlow, 0.9, 0, 3, 0.5)
	Flash(art, Group(art, art.assigned), flash, LAND)
end

-- A warm glow around you, breathing slowly; as it comes, a flash that swells out
local function Glow(art)
	local glow = Tex(art, art.calm, "proc_spot", "BACKGROUND", 0, 0, 10, 300, 380, 0)
	local breath = Group(art, art.shown, true)
	Fade(breath, glow, 0.4, 0.85, 1, BREATH)
	Fade(breath, glow, 0.85, 0.4, 2, BREATH)
	local bloom = Tex(art, art.strike, "proc_spot", "BACKGROUND", 0, 0, 10, 300, 380, 0.2)
	local flash = Tex(art, art.strike, "proc_spot", "OVERLAY", 0, 0, 10, 260, 320, 0.5)
	local blooms = Group(art, art.assigned)
	Fade(blooms, bloom, 0, 1, 1, 0.12)
	Grow(blooms, bloom, 0.6, 1, 1, 0.12)
	Fade(blooms, bloom, 1, 1, 2, 0.8)
	Fade(blooms, bloom, 1, 0, 3, 0.6)
	Flash(art, Group(art, art.assigned), flash)
end

-- A proc's drawing inside parent, centred on it, in two layers: the burst and the calm
local function Draw(parent, key)
	local e = byKey[key]
	local art = { parent = parent, key = key, shown = {}, assigned = {}, tinted = {}, placed = {} }
	for _, layer in ipairs({ "calm", "strike" }) do
		local frame = CreateFrame("Frame", nil, parent)
		frame:SetAllPoints(parent)
		art[layer] = frame
	end
	if e.draw == "columns" then
		Columns(art, e.thin)
	elseif e.draw == "halo" then
		Ring(art, HALO_Y, 150, 64)
	elseif e.draw == "ring" then
		Ring(art, RING_Y, 260, 108)
	else
		Glow(art)
	end
	-- The seconds it has left, where this one has room for them
	if e.seconds and e.timerY then
		art.timer = parent:CreateFontString(nil, "OVERLAY")
		art.timer:SetPoint(e.small and "CENTER" or "TOP", parent, "CENTER", 0, e.timerY)
	end
	arts[#arts + 1] = art
	if db then Fit(art) end
	return art
end

-- The container's button: the drawing goes in, and its animations to the game
local function Dress(button, box, e)
	button:SetAllPoints(box)
	button:EnableMouse(false)
	local art = Draw(button, e.key)
	art.live = true
	art.ready = pcall(function()
		for _, group in ipairs(art.shown) do button:AddAuraShownAnimation(group) end
		for _, group in ipairs(art.assigned) do button:AddAuraAssignedAnimation(group) end
	end)
	-- The time left is secret in combat: the game fills the text in itself
	if art.timer then
		local options = Formatter() and { textFormatter = Formatter() }
		if not (pcall(button.SetDurationText, button, art.timer, options)
			or options and pcall(button.SetDurationText, button, art.timer)) then
			art.noTimer = true
			art.timer:Hide()
		end
	end
	e.dressed = art
end

local function Passive(id)
	if not (C_Spell and C_Spell.IsSpellPassive) then return false end
	local passive = C_Spell.IsSpellPassive(id)
	if ns.IsSecret(passive) then return false end
	return passive == true
end

-- The spells a proc watches: Forever's, and any other the addon saw by those names, less the ones it
-- saw always on (a passive, not the proc)
local function WatchList(e)
	local spells, ids = {}, {}
	local function Add(id)
		if spells[id] or db.ignored[id] or Passive(id) then return end
		spells[id] = true
		ids[#ids + 1] = id
	end
	for _, id in ipairs(e.spells) do Add(id) end
	for id, key in pairs(db.learned) do
		if key == e.key then Add(id) end
	end
	table.sort(ids)
	return spells, table.concat(ids, ", ")
end

-- The samples: while you move the displays (the procs your build can get, that you have on) and for
-- a few seconds when you try one
local function ShowSample(e, show)
	if show == e.sampleShown then return end
	e.sampleShown = show
	if show then e.sampleStart = GetTime() end
	e.sampleFrame:SetShown(show)
	for _, list in ipairs({ e.sample.shown, e.sample.assigned }) do
		for _, group in ipairs(list) do
			if show then group:Play() else group:Stop() end
		end
	end
end

function ns.UpdateProcsSample()
	if not spot then return end
	local any = false
	for _, e in ipairs(EFFECTS) do
		-- Another class sees nothing, not even a sample tried from the options
		local show = ns.IsPriest() and ((ns.unlocked and db[e.key].enabled and Wanted(e)) or GetTime() < (e.testUntil or 0))
		ShowSample(e, show and true or false)
		any = any or show
	end
	spot:SetShown(any and true or false)
end

-- Shows a proc's sample a moment (or all of them), as you change how it looks
function ns.PeekProcs(key)
	for _, e in ipairs(EFFECTS) do
		if not key or key == e.key then e.testUntil = max(e.testUntil or 0, GetTime() + TEST_SECONDS) end
	end
	ns.UpdateProcsSample()
	C_Timer.After(TEST_SECONDS + 0.1, ns.UpdateProcsSample)
end

-- And its burst again, as if the buff had just come
function ns.TestProcs(key)
	for _, e in ipairs(EFFECTS) do
		if not key or key == e.key then
			if e.sampleShown then
				e.sampleStart = GetTime()
				for _, group in ipairs(e.sample.assigned) do
					group:Stop()
					group:Play()
				end
			end
			e.testUntil = GetTime() + TEST_SECONDS
		end
	end
	ns.UpdateProcsSample()
	C_Timer.After(TEST_SECONDS + 0.1, ns.UpdateProcsSample)
end

function ns.StyleProcs()
	if not place then return end
	local scale, width = db.size / 100, Width()
	local fight = InCombatLockdown()
	spot:SetScale(scale)
	spot:SetSize(width, HEIGHT)
	for _, art in ipairs(arts) do
		if art.live and fight then pending = true else Fit(art) end
	end
	-- What the game shows, and the box it hangs from, can't be touched in a fight
	if fight then
		pending = true
	else
		place:SetSize(width * scale, HEIGHT * scale)
		ns.PlaceFrame(place)
		if place.mover then place.mover:SetSize(width * scale + 16, HEIGHT * scale + 16) end
		for _, e in ipairs(EFFECTS) do
			if e.holder then
				e.holder:SetScale(scale)
				e.holder:SetSize(width, HEIGHT)
				e.holder:SetShown(db[e.key].enabled and Wanted(e) and true or false)
			end
		end
	end
	ns.UpdateProcsSample()
end

function ns.SetProcsSize(size)
	db.size = size
	ns.StyleProcs()
end

-- Where it is, from the middle of the screen. A place saved by dragging may hang from another
-- corner: then it's measured
local function Measure()
	local x, y = place:GetCenter()
	local cx, cy = UIParent:GetCenter()
	if not (x and cx) or ns.IsSecret(x) or ns.IsSecret(y) then return end
	return floor(x - cx + 0.5), floor(y - cy + 0.5)
end

function ns.ProcsOffset()
	local p = ns.db.positions.procs
	if p and p[1] == "CENTER" and p[2] == "CENTER" then return p[3], p[4] end
	if p and place then
		local x, y = Measure()
		if x then return x, y end
	end
	return DEFAULT_POINT[3], DEFAULT_POINT[4]
end

function ns.MoveProcs(x, y)
	ns.db.positions.procs = { "CENTER", "CENTER", x, y }
	ns.StyleProcs()
end

-- Built out of combat, once your build can get it. A list that changes builds a new one;
-- containers can't be thrown away, so the old one is switched off
local function Build(e)
	if InCombatLockdown() then
		pending = true
		return
	end
	if e.broken or not (Wanted(e) and CustomAuraContainerAuraProcessingPolicy and C_UnitAuras) then return end
	local spells, list = WatchList(e)
	if list == e.watching then return end
	if e.container then
		pcall(e.container.SetEnabled, e.container, false)
		e.holder:Hide()
		e.holder, e.container, e.watching, e.dressed = nil, nil, nil, nil
	end
	if list == "" then return end
	local box = CreateFrame("Frame", nil, UIParent)
	box:SetSize(Width(), HEIGHT)
	box:SetFrameStrata("BACKGROUND")
	box:SetPoint("CENTER", place, "CENTER")
	local ok, aurasBox = pcall(CreateFrame, "AuraContainer", nil, box, "CustomAuraContainerTemplate")
	if not ok or not aurasBox then
		e.broken = true
		return
	end
	aurasBox:SetAllPoints(box)
	aurasBox:SetEnabled(false)
	aurasBox:SetAuraProcessingPolicy(CustomAuraContainerAuraProcessingPolicy.None)
	if not pcall(aurasBox.AddAuraSlot, aurasBox, "PriestGodProc" .. e.key, "HELPFUL", {
		candidateFilters = { includeSpellIDs = spells },
		initializeFrame = function(button) Dress(button, box, e) end,
	}) then
		e.broken = true
		return
	end
	aurasBox:SetUnit("player")
	aurasBox:SetEnabled(true)
	e.holder, e.container, e.watching = box, aurasBox, list
	ns.StyleProcs()
end

local function BuildAll()
	for _, e in ipairs(EFFECTS) do Build(e) end
end

-- Out of combat the addon can read your buffs: one of these procs with another number joins its
-- list, and one that never ends (a passive) leaves it. Inner Focus never ends on its own: it lasts
-- until you cast, so that one is no passive
local function Learn()
	if ns.AurasHidden() then return end
	if not (C_UnitAuras and C_UnitAuras.GetAuraDataByIndex) then return end
	local byName = {}
	for _, e in ipairs(EFFECTS) do
		for _, id in ipairs(e.spells) do
			local name = SpellName(id)
			if name then byName[name] = e end
		end
	end
	local changed = {}
	for i = 1, 40 do
		local aura = C_UnitAuras.GetAuraDataByIndex("player", i, "HELPFUL")
		if not aura or ns.IsSecret(aura) then break end
		local name, id, duration = aura.name, aura.spellId, aura.duration
		local e = not (ns.IsSecret(name) or ns.IsSecret(id) or ns.IsSecret(duration)) and byName[name]
		if e and type(id) == "number" then
			if (type(duration) == "number" and duration > 0) or e.draw == "halo" then
				if db.ignored[id] then
					db.ignored[id] = nil
					changed[e] = true
				end
				if not e.default[id] and db.learned[id] ~= e.key then
					db.learned[id] = e.key
					changed[e] = true
				end
			elseif not db.ignored[id] then
				db.ignored[id] = true
				changed[e] = true
			end
		end
	end
	for e in pairs(changed) do Build(e) end
end

-- /priestgod procs: shows them and says what each watches
local function Report()
	ns.TestProcs()
	if not ns.IsPriest() then return end
	for _, e in ipairs(EFFECTS) do
		local name = ns.ProcName(e.key)
		if not Wanted(e) then
			ns.Print(format(L.PROCS_NO_TALENT, name))
		elseif not e.container then
			ns.Print(format(L.PROCS_NOT_READY, name))
		elseif e.dressed and not e.dressed.ready then
			ns.Print(format(L.PROCS_REFUSED, name))
		else
			ns.Print(format(L.PROCS_WATCHING, name, e.watching))
		end
	end
end
ns.commands.procs = Report
ns.commands.luz = Report

-- For the tests
function ns.ProcsState(key)
	local e = byKey[key]
	return { holder = e.holder, container = e.container, dressed = e.dressed, sample = e.sample,
		sampleFrame = e.sampleFrame, place = place, spot = spot }
end

local events = CreateFrame("Frame")
events:RegisterEvent("PLAYER_LOGIN")
events:SetScript("OnEvent", function(self, event)
	if event == "PLAYER_LOGIN" then
		self:UnregisterEvent("PLAYER_LOGIN") -- built once
		db = ns.db.procs
		place = CreateFrame("Frame", "PriestGodProcs", UIParent)
		place:SetSize(Width(), HEIGHT)
		spot = CreateFrame("Frame", nil, place)
		spot:SetPoint("CENTER")
		spot:SetFrameStrata("BACKGROUND")
		spot:Hide()
		for _, e in ipairs(EFFECTS) do
			e.sampleFrame = CreateFrame("Frame", nil, spot)
			e.sampleFrame:SetAllPoints(spot)
			e.sampleFrame:Hide()
			e.sample = Draw(e.sampleFrame, e.key)
		end
		-- Their countdowns: as the real ones would go, from the moment each sample shows
		spot:SetScript("OnUpdate", function()
			local now = GetTime()
			for _, e in ipairs(EFFECTS) do
				if e.sampleShown and e.sample.timer then
					e.sample.timer:SetText(format("%d", max(ceil(e.seconds - (now - e.sampleStart)), 1)))
				end
			end
		end)
		ns.Movable(place, "procs", DEFAULT_POINT, L.PROCS_NAME)
		-- Dragged: kept as an offset from the middle, as the options set it
		place.mover:HookScript("OnDragStop", function()
			local x, y = Measure()
			if x then ns.MoveProcs(x, y) end
			if ns.RefreshOptionsPage then ns.RefreshOptionsPage("procs") end
		end)
		table.insert(ns.refreshers, ns.StyleProcs)
		self:RegisterUnitEvent("UNIT_AURA", "player")
		self:RegisterEvent("PLAYER_REGEN_ENABLED")
		-- Talents learned or reset: what this build can get changes
		self:RegisterEvent("SPELLS_CHANGED")
		Learn()
		BuildAll()
		ns.StyleProcs()
	elseif event == "UNIT_AURA" then
		Learn()
	elseif event == "SPELLS_CHANGED" then
		BuildAll()
		ns.StyleProcs()
	elseif event == "PLAYER_REGEN_ENABLED" then
		Learn()
		if pending then
			pending = false
			BuildAll()
			ns.StyleProcs()
		end
	end
end)
