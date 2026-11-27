local addonName, ns = ...
local L = ns.L

-- The priest's colour is white: on snow or a bright sky white alone gets lost, so everything the
-- addon draws carries this gold too, the colour of holy light
ns.ACCENT = { 1, 0.82, 0.4 }

-- Settings: whatever is missing from the saved ones is filled in from here
local defaults = {
	buffs = {
		enabled = true,
		fortitude = true, -- Power Word: Fortitude (or Prayer of Fortitude)
		innerFire = true,
		spirit = true, -- Divine Spirit (or Prayer of Spirit): in Forever the trainer teaches it from level 30
		shadow = false, -- Shadow Protection (or its Prayer), for where you need it
		racial = true, -- your race's own: Touch of Weakness (Undead) or Shadowguard (Troll)
		shadowform = true, -- with the talent, when you aren't in it
		shadowformCombat = true, -- and in a fight too: the wrong form for a shadow priest
		warnMinutes = 2, -- the reminder shows this long before a buff ends
		combat = false, -- in a fight the reminders would only get in the way
		click = true, -- clicking a reminder casts it, out of combat
	},
	-- Herbalism or Mining: Find Herbs or Find Minerals on, out in the world (last: the one you had on)
	gather = { enabled = true },
	-- Reagents running low (candles, Light Feathers), beside the chat with the food reminder (Reagents.lua)
	reagents = { enabled = true, buy = false, map = true },
	-- Your buffs someone in your group is missing, in the row, a click casts it on them (GroupBuffs.lua)
	groupBuffs = { enabled = true },
	-- Worn gear (the worst piece under low %) and bags with bags free slots or fewer (Repair.lua)
	repair = { enabled = true, low = 25, bags = 2, auto = false },
	groupNeeds = { enabled = true, anywhere = false, blessing = "wisdom" },
	food = { enabled = true },
	-- At the class trainer: when the talent reset price drops. The trainer options seen to lead to the reset
	respec = { enabled = true, options = {} },
	-- What's left of the shield on you, on a bar you size to sit over the game's own, and Weakened
	-- Soul at its right end: when you can be shielded again
	shield = {
		enabled = true, width = 160, height = 14, text = true, time = true,
		icon = true, -- the shield's icon on a tag at its left end, as the mana bar has MP5
		weakened = true,
		potions = true, -- the protection potions too
		color = { r = 0.95, g = 0.84, b = 0.5 }, -- Power Word: Shield's gold, and a shield the addon can't tell
		-- Each other shield in its own colour; the protection potions in their school's
		colors = {
			aegis = { r = 1, g = 0.97, b = 0.82 }, -- Divine Aegis: nearly white
			contingency = { r = 0.55, g = 0.9, b = 0.8 }, -- Contingency Plan: a gnome's teal
			-- The rest of the family's, in their colours there
			barrier = { r = 0.52, g = 0.78, b = 0.92 }, -- Ice Barrier
			manaShield = { r = 0.6, g = 0.5, b = 1 },
			fireWard = { r = 1, g = 0.5, b = 0.15 },
			frostWard = { r = 0.75, g = 0.95, b = 1 },
			ward = { r = 0.62, g = 0.4, b = 1 }, -- Shadow Ward
			sacrifice = { r = 0.42, g = 0.3, b = 0.78 }, -- a Voidwalker's
			fire = { r = 1, g = 0.42, b = 0.1 },
			frost = { r = 0.45, g = 0.75, b = 1 },
			nature = { r = 0.4, g = 0.85, b = 0.3 },
			shadow = { r = 0.62, g = 0.38, b = 0.85 },
			arcane = { r = 0.85, g = 0.55, b = 1 },
			holy = { r = 1, g = 0.85, b = 0.35 },
		},
	},
	-- The five-second rule: how long until your Spirit gives mana back, then each tick
	mana = {
		enabled = true, width = 160, height = 8, text = true, ticks = true, label = true,
		onlyCombat = true, -- out of a fight it only gets in the way
		colors = {
			wait = { r = 0.45, g = 0.5, b = 0.62 }, -- the five seconds without regen
			regen = { r = 0.38, g = 0.56, b = 0.7 }, -- your mana coming back: a quiet blue
		},
	},
	-- Your big cooldowns: their icon big in the middle as each comes back (Cooldowns.lua)
	cooldowns = {
		enabled = true, size = 80, alpha = 90,
		color = { r = 1, g = 0.82, b = 0.4 }, -- the shine behind it: the priest's gold
		spells = {
			scream = true, fade = false, innerFocus = true, infusion = true, silence = true, fearWard = true,
			death = false, desperate = true, elune = true, feedback = true, divineGrace = true, chastise = true,
			darkSacrifice = true, flash = true, contingency = true,
		},
	},
	-- Your effects on your target with their seconds, small icons in a row (Dots.lua)
	dots = {
		enabled = true, size = 26, gap = 6, timerSize = 13,
		spells = { pain = true, plague = true, holyFire = true, embrace = true, weaving = true, shackle = true,
			hex = true, weakened = true },
	},
	-- Silence ready while your enemy target casts (Interrupt.lua)
	interrupt = { enabled = true, size = 30 },
	-- A swing timer for your wand: one bar, dim at first and lit up as the shot comes
	wand = {
		enabled = true, width = 180, height = 14,
		time = true, -- the seconds to the next shot
		icon = true, -- your wand's icon on a tag at its left
		color = { r = 1, g = 0.82, b = 0.4 }, -- the priest's gold
	},
	-- A small drawing around you while a proc is up. Small and faint by default, as HunterGod's
	procs = {
		size = 40, -- %: around your character, not over half the screen
		gap = 150, -- from the middle to each side
		alpha = 60, -- the burst as it comes, %
		calm = 20, -- afterwards, while it lasts: fainter, %
		timer = true, -- the seconds it has left
		timerSize = 22,
		spirit = { enabled = true, color = { r = 1, g = 0.8, b = 0.38 } }, -- Spirit Tap: gold columns
		dark = { enabled = true, color = { r = 0.66, g = 0.42, b = 1 } }, -- Dark Inspiration: thin violet columns
		focus = { enabled = true, color = { r = 0.6, g = 0.85, b = 1 } }, -- Inner Focus: a pale blue halo
		focused = { enabled = true, color = { r = 1, g = 0.93, b = 0.7 } }, -- Focused Casting: a ring at your feet
		infusion = { enabled = true, color = { r = 1, g = 0.7, b = 0.3 } }, -- Power Infusion: a warm glow
		learned = {}, -- other spells the addon saw by those names: id -> which proc
		ignored = {}, -- ones it saw always on: a passive, not the proc
	},
	range = {
		enabled = true,
		spell = "auto", -- auto (the last one you cast) | smite | mindblast | pain | flay
		lastSpell = nil,
		threat = true,
		threatPct = 90, -- warn from this % of the tank's threat, as the game's tooltip shows it
		onlyCombat = false,
		style = "text", -- text | icon | both
		anchor = "plate", -- plate | free
		plateSide = "top", -- top | bottom | left | right
		plateGap = 2,
		units = "yards", -- yards | meters
		display = "number", -- number | bracket
		font = "fredoka", -- fredoka | changa | game
		showState = false,
		farGlow = true, -- glowing in the last 5 yards of your reach
		textSize = 26,
		colors = {
			melee = { r = 1, g = 0.2, b = 0.2 },
			nova = { r = 1, g = 0.82, b = 0 },
			ranged = { r = 0.3, g = 1, b = 0.3 },
			far = { r = 0.45, g = 0.8, b = 1 },
			out = { r = 0.6, g = 0.6, b = 0.6 },
		},
	},
	minimapButton = { hide = false, angle = 200 },
	positions = {},
}

local function Fill(saved, default)
	for k, v in pairs(default) do
		if saved[k] == nil then
			saved[k] = type(v) == "table" and Fill({}, v) or v
		elseif type(v) == "table" and type(saved[k]) == "table" then
			Fill(saved[k], v)
		end
	end
	return saved
end

-- On another class the addon shows nothing at all, the chat included: the lines it writes on its
-- own (a vendor's reagents, your gear at a repairer, from the files every ...God shares) stay quiet,
-- and only what you ask for with a /priestgod command answers
ns.inCommand = false -- as in every ...God: true while a /priestgod command runs
function ns.Print(msg)
	if not ns.inCommand and not ns.IsPriest() then return end
	print(L.PREFIX .. msg)
end

-- Fonts as shared font objects, one per file, size and outline, applied with SetFontObject.
-- Each text loading the font file itself (SetFont on the FontString) left some texts undrawn in
-- Forever: FarmGod's tabs, 23 Nov 2026, had their text, shown, at full alpha and with a width,
-- and nothing on screen. The game's font goes in first, so a font that can't load still shows
local fontObjects, fontCount = {}, 0
function ns.UseFont(fontString, file, size, flags)
	local gameFont = GameFontNormal:GetFont()
	file, flags = file or gameFont, flags or ""
	local key = file .. "|" .. size .. "|" .. flags
	local font = fontObjects[key]
	if not font then
		fontCount = fontCount + 1
		font = CreateFont("PriestGodFont" .. fontCount)
		font:SetFont(gameFont, size, flags)
		font:SetFont(file, size, flags)
		fontObjects[key] = font
	end
	-- The font object brings its own colour and shadow: the text keeps the ones it had
	local r, g, b, a = fontString:GetTextColor()
	local sx, sy = fontString:GetShadowOffset()
	local sr, sg, sb, sa = fontString:GetShadowColor()
	fontString:SetFontObject(font)
	if r then fontString:SetTextColor(r, g, b, a) end
	if sx then fontString:SetShadowOffset(sx, sy) end
	if sr then fontString:SetShadowColor(sr, sg, sb, sa) end
end

-- Forever hides some values from addons during combat
function ns.IsSecret(value)
	return issecretvalue and issecretvalue(value) or false
end

function ns.IsPriest()
	return select(2, UnitClass("player")) == "PRIEST"
end

function ns.SpellName(id)
	if C_Spell and C_Spell.GetSpellName then return C_Spell.GetSpellName(id) end
	return (GetSpellInfo(id))
end

function ns.SpellIcon(id)
	if C_Spell and C_Spell.GetSpellTexture then return C_Spell.GetSpellTexture(id) end
	return GetSpellTexture(id)
end

-- Do you know any of these ranks? Forever may give a spell other ids: then the spellbook
-- answers for its name
function ns.Knows(ids)
	for _, id in ipairs(ids) do
		local known
		if IsPlayerSpell then known = IsPlayerSpell(id) elseif IsSpellKnown then known = IsSpellKnown(id) end
		if known and not ns.IsSecret(known) then return true end
	end
	local name = ns.SpellName(ids[1])
	if name and C_Spell and C_Spell.GetSpellInfo then
		local info = C_Spell.GetSpellInfo(name)
		return type(info) == "table" and not ns.IsSecret(info)
	end
	return false
end

-- The addon's round font over the game's one, in case it can't load (a new file needs the
-- game restarted)
ns.FONTS = {
	fredoka = "Interface\\AddOns\\PriestGod\\media\\FredokaOne-Regular.ttf",
	changa = "Interface\\AddOns\\PriestGod\\media\\Changa-Bold.ttf",
}
function ns.FancyFont(fontString, size, flags)
	ns.UseFont(fontString, ns.FONTS[ns.db.range.font], size, flags)
end

-- The thin letters of the reminders and the bars: the game's narrow Arial, over its usual font in
-- case it isn't there
local THIN_FONT = "Fonts\\ARIALN.TTF"
function ns.ThinFont(fontString, size)
	fontString:SetFont(GameFontNormal:GetFont(), size, "")
	fontString:SetFont(THIN_FONT, size, "")
end

-- One pixel of the screen in a frame's own units: an edge one UI unit wide comes out blurry, or
-- not at all, depending on your UI scale
function ns.OnePixel(frame)
	if not (PixelUtil and PixelUtil.GetPixelToUIUnitFactor) then return 1 end
	local scale = frame:GetEffectiveScale()
	if ns.IsSecret(scale) or not scale or scale <= 0 then return 1 end
	return PixelUtil.GetPixelToUIUnitFactor() / scale
end

-- Each module adds the function that redraws it; the options call them all
ns.refreshers = {}
function ns.RefreshAll()
	for _, refresh in ipairs(ns.refreshers) do
		refresh()
	end
end

-- Displays the player can drag around while they are unlocked
ns.movers = {}
ns.unlocked = false

function ns.PlaceFrame(frame)
	local p = ns.db.positions[frame.moverKey]
	-- Some displays sit next to something of the game's until you move them
	if not p and frame.placeDefault and frame:placeDefault() then return end
	p = p or frame.defaultPoint
	frame:ClearAllPoints()
	frame:SetPoint(p[1], UIParent, p[2], p[3], p[4])
end

-- While unlocked each display gets a box on top of it, big enough to grab
local function SizeHandle(frame)
	local w, h = frame:GetWidth() or 0, frame:GetHeight() or 0
	if ns.IsSecret(w) or ns.IsSecret(h) then w, h = 0, 0 end
	frame.mover:SetSize(max(w + 16, 140), max(h + 16, 44))
end

function ns.Movable(frame, key, defaultPoint, label)
	frame.moverKey = key
	frame.defaultPoint = defaultPoint
	frame:SetMovable(true)
	frame:SetClampedToScreen(true)
	local handle = CreateFrame("Frame", nil, frame)
	handle:SetPoint("CENTER")
	handle:SetFrameLevel(frame:GetFrameLevel() + 20)
	handle:EnableMouse(true)
	handle:RegisterForDrag("LeftButton")
	handle:SetScript("OnDragStart", function()
		if not InCombatLockdown() then frame:StartMoving() end
	end)
	handle:SetScript("OnDragStop", function()
		frame:StopMovingOrSizing()
		local point, _, relPoint, x, y = frame:GetPoint()
		if x and not ns.IsSecret(x) then
			ns.db.positions[key] = { point, relPoint, x, y }
		end
	end)
	local box = handle:CreateTexture(nil, "BACKGROUND")
	box:SetAllPoints()
	box:SetColorTexture(ns.ACCENT[1], ns.ACCENT[2], ns.ACCENT[3], 0.35)
	local name = handle:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
	name:SetPoint("CENTER")
	name:SetText(label)
	handle:Hide()
	frame.mover = handle
	ns.movers[key] = frame
	ns.PlaceFrame(frame)
end

function ns.SetUnlocked(on)
	-- Another class: no samples and no handles to drag, nothing on screen
	if not ns.IsPriest() then
		print(L.PREFIX .. L.OTHER_CLASS)
		ns.unlocked = false
		return
	end
	if InCombatLockdown() then
		ns.Print(L.NOT_IN_COMBAT)
		return
	end
	ns.unlocked = on
	if not on then
		for _, frame in pairs(ns.movers) do ns.PlaceFrame(frame) end
	end
	ns.RefreshAll() -- while unlocked the displays show a sample, so the boxes fit them
	for _, frame in pairs(ns.movers) do
		SizeHandle(frame)
		frame.mover:SetShown(on)
	end
	ns.Print(on and L.UNLOCKED or L.LOCKED)
end

-- Slash command words: each module adds its own
ns.commands = {}

local function Help()
	for _, line in ipairs(L.HELP) do
		print(line)
	end
end

ns.commands.unlock = function() ns.SetUnlocked(true) end
ns.commands.desbloquear = ns.commands.unlock
ns.commands.lock = function() ns.SetUnlocked(false) end
ns.commands.bloquear = ns.commands.lock
ns.commands.help = Help
ns.commands.ayuda = Help

SLASH_PRIESTGOD1 = "/priestgod"
SLASH_PRIESTGOD2 = "/sacerdote"
SlashCmdList.PRIESTGOD = function(msg)
	local word = strlower(strtrim(msg or ""))
	if word == "" then
		if ns.ToggleOptions then ns.ToggleOptions() end
		return
	end
	local command = ns.commands[word]
	if command then
		-- What a command says always answers, whatever your class
		ns.inCommand = true
		local ok, err = pcall(command, word)
		ns.inCommand = false
		if not ok then error(err, 0) end
	else
		Help()
	end
end

-- Settings saved by an older version, brought up to date. A new default doesn't reach settings
-- already saved (Fill leaves them alone): a change to one goes here, with the version it came in
function ns.MigrateSettings(saved, fresh)
	-- 1.0.3: the Silence alert smaller, 30 rather than 36, unless you had made it another size
	if not fresh and (saved.version or 1) < 2 and saved.interrupt and saved.interrupt.size == 36 then
		saved.interrupt.size = 30
	end
	saved.version = 2
end

local frame = CreateFrame("Frame")
frame:RegisterEvent("ADDON_LOADED")
frame:SetScript("OnEvent", function(self, event, name)
	if name ~= addonName then return end
	local fresh = PriestGodDB == nil
	PriestGodDB = Fill(PriestGodDB or {}, defaults)
	ns.db = PriestGodDB
	ns.MigrateSettings(PriestGodDB, fresh)
	self:UnregisterEvent("ADDON_LOADED")
end)
