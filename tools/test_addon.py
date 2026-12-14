"""Loads the addon against a mocked WoW API (LuaJIT = Lua 5.1) and checks its behaviour.

Usage: python -I test_addon.py <PriestGod folder> [enUS|esES]
Needs: pip install lupa
"""
import re
import sys
from pathlib import Path

from lupa.luajit21 import LuaRuntime

ADDON = Path(sys.argv[1])
LOCALE = sys.argv[2] if len(sys.argv) > 2 else "enUS"
lua = LuaRuntime(unpack_returned_tuples=True)

printed = []
lua.globals().py_print = lambda *a: printed.append(" ".join(str(x) for x in a))
lua.globals().LOCALE = LOCALE

lua.execute(r'''
print = function(...) local t = {} for i = 1, select("#", ...) do t[#t+1] = tostring((select(i, ...))) end py_print(table.concat(t, " ")) end
format = string.format; strlower = string.lower; strupper = string.upper; max = math.max; min = math.min; abs = math.abs; floor = math.floor; ceil = math.ceil
strtrim = function(s) return (s:gsub("^%s+", ""):gsub("%s+$", "")) end
wipe = function(t) for k in pairs(t) do t[k] = nil end return t end
GetLocale = function() return LOCALE end
-- A value the game hides from addons
SECRET = {}
-- A hidden value that still carries what it hides, for the game's own setters to use
function Hidden(v) return { hidden = v } end
local function Unwrap(v) if type(v) == "table" and v.hidden ~= nil then return v.hidden end return v end
issecretvalue = function(v) return v == SECRET or (type(v) == "table" and v.hidden ~= nil) end

SPELLS = {
  [1243] = "Power Word: Fortitude", [1244] = "Power Word: Fortitude", [10938] = "Power Word: Fortitude",
  [21562] = "Prayer of Fortitude", [21564] = "Prayer of Fortitude",
  [588] = "Inner Fire", [7128] = "Inner Fire", [10952] = "Inner Fire",
  [14752] = "Divine Spirit", [27841] = "Divine Spirit", [27681] = "Prayer of Spirit",
  [976] = "Shadow Protection", [27683] = "Prayer of Shadow Protection",
  [19705] = "Well Fed",
  [585] = "Smite", [8092] = "Mind Blast", [589] = "Shadow Word: Pain", [15407] = "Mind Flay", [5019] = "Shoot",
  [17] = "Power Word: Shield", [10901] = "Power Word: Shield", [6788] = "Weakened Soul",
  [15270] = "Spirit Tap", [15271] = "Spirit Tap", [14751] = "Inner Focus",
  [14531] = "Martyrdom", [27828] = "Focused Casting", [1326159] = "Dark Inspiration", [1326168] = "Dark Inspiration",
  [10060] = "Power Infusion", [15473] = "Shadowform", [2652] = "Touch of Weakness", [18137] = "Shadowguard",
  [2383] = "Find Herbs", [2580] = "Find Minerals",
  [431624] = "Divine Aegis", [1277463] = "Contingency Plan", [1277464] = "Contingency Plan",
  [7233] = "Fire Protection", [17543] = "Fire Protection", [7245] = "Holy Protection", [17545] = "Holy Protection",
  [17549] = "Arcane Protection", [11426] = "Ice Barrier", [6229] = "Shadow Ward",
  [1706] = "Levitate", [1225503] = "Reagent Economy",
  [8122] = "Psychic Scream", [586] = "Fade", [15487] = "Silence", [6346] = "Fear Ward", [13908] = "Desperate Prayer",
  [2944] = "Devouring Plague", [14914] = "Holy Fire", [15257] = "Shadow Weaving", [15258] = "Shadow Weaving",
  [9484] = "Shackle Undead", [9035] = "Hex of Weakness", [1459] = "Arcane Intellect", [3561] = "Teleport: Stormwind",
}
-- The minimap's tracking list: { name, spellID, active }
TRACKING = {}
C_Minimap = {
  GetNumTrackingTypes = function() return #TRACKING end,
  GetTrackingInfo = function(i) local t = TRACKING[i] if t then return { name = t[1], spellID = t[2], active = t[3], type = "spell", subType = -1 } end end,
}
IsInInstance = function() if G.instance then return true, "party" end return false, "none" end
-- Your wand: its item in the ranged slot, its speed and whether the game says the target is in its reach
GetInventoryItemID = function(_, slot) if slot == 18 then return G.wand end end
GetInventoryItemTexture = function(_, slot) if slot == 18 and G.wand then return G.wand * 10 end end
UnitRangedDamage = function() return G.wandSpeed end
C_SwingTimer = { IsTargetWithinSwingRange = function() return G.wandRange end, EnableRangeCheck = function() end }
-- How far each spell reaches
REACH = { Smite = 30, ["Mind Blast"] = 30, ["Shadow Word: Pain"] = 30, ["Mind Flay"] = 20, Silence = 20 }

-- Game state the tests change
G = { class = "PRIEST", level = 20, known = {}, auras = {}, auraTimes = {}, secret = false, combat = false,
      now = 100, timers = {}, target = nil, dist = 27, secretRange = false, uncached = {}, items = {},
      group = false, threat = nil, plate = nil, speed = {}, cursor = { 0, 100 }, dead = false, bags = {},
      epoch = 1000000, mana = 1000, manaMax = 1000, secretMana = false, tipsLoading = false }
-- Your mana, and what each spell costs (Shoot, the wand, nothing)
MANA_COSTS = { [585] = 25, [8092] = 50, [5019] = 0 }
UnitPower = function() if G.secretMana then return Hidden(G.mana) end return G.mana end
UnitPowerMax = function() return G.manaMax end
-- A screen pixel is half a UI unit here
PixelUtil = { GetPixelToUIUnitFactor = function() return 0.5 end }
C_CurveUtil = { CreateCurve = function()
  local c = { points = {} }
  function c:SetType() end
  function c:AddPoint(x, y) table.insert(self.points, { x, y }) end
  return c
end }
local function EvalCurve(c, x)
  local p = c.points
  if x <= p[1][1] then return p[1][2] end
  for i = 2, #p do if x <= p[i][1] then local a, b = p[i - 1], p[i] return a[2] + (b[2] - a[2]) * (x - a[1]) / (b[1] - a[1]) end end
  return p[#p][2]
end
UnitPowerPercent = function(_, _, _, curve)
  local share = G.mana / G.manaMax
  local v = curve and EvalCurve(curve, share) or share
  if G.secretMana then return Hidden(v) end
  return v
end
time = function() return G.epoch end
-- Food in the bags: by bag, { itemID, count }; what each one's tooltip says
NUM_BAG_SLOTS = 4
FOODS = { [700] = "Roast Raptor", [701] = "Freshly Baked Bread", [702] = "Spiced Wolf Meat",
  [703] = "Roasted Boar Meat", [704] = "Smoked Bear Meat" }
-- Other items by name: the reagents
ITEMS = { [17028] = "Holy Candle", [17029] = "Sacred Candle", [17056] = "Light Feather", [17031] = "Rune of Teleportation" }
-- What the merchant you talk to sells
MERCHANT = {}
GetMerchantNumItems = function() return #MERCHANT end
GetMerchantItemID = function(i) return MERCHANT[i] end
ITEM_SPELL_TRIGGER_ONUSE = "Use:"
FOOD_TIPS = {
  [700] = "Use: Restores 1392 health over 27 sec. If you spend at least 10 seconds eating you will become well fed and gain 12 Stamina and Spirit for 15 min.",
  [701] = "Use: Restores 552 health over 24 sec. Must remain seated while eating.",
  [702] = "Use: Restores 294 health over 21 sec. If you spend at least 10 seconds eating you will become well fed and gain 6 Stamina and Spirit for 15 min.",
  -- As Forever words it
  [703] = "Use: Restores 58 health over 18 sec.  Must remain seated while eating.  If you spend at least 10 sec eating, you will become well fed and gain 1 Strength for 15 min.  Additionally, experience gained from kills is increased by 5%. (1 Sec Cooldown)",
  [704] = "Use: Restores 294 health over 21 sec. If you spend at least 10 sec eating, you will become well fed and gain 6 Stamina and Spirit for 15 min.",
}
C_Container = {
  GetContainerNumSlots = function(bag) return G.bags[bag] and #G.bags[bag] or 0 end,
  GetContainerItemInfo = function(bag, slot) local it = G.bags[bag] and G.bags[bag][slot] if it then return { itemID = it[1], stackCount = it[2], itemName = it[3] } end end,
  GetContainerNumFreeSlots = function(bag) return G.free and G.free[bag] or 4, 0 end,
}
C_TooltipInfo = { GetBagItem = function(bag, slot)
  local it = G.bags[bag] and G.bags[bag][slot]
  if not it then return end
  TIP_LOOKS = (TIP_LOOKS or 0) + 1
  -- Before the game has loaded what the item does, only its name
  if G.tipsLoading then return { lines = { { leftText = FOODS[it[1]] } } } end
  return { lines = { { leftText = FOODS[it[1]] }, { leftText = FOOD_TIPS[it[1]] } } }
end }

UnitClass = function() return "Class", G.class end
UnitLevel = function() return G.level end
GetMaxPlayerLevel = function() return 60 end
UnitRace = function() return "Human", "Human" end
GetTime = function() return G.now end
IsPlayerSpell = function(id) return G.known[id] or false end
local function KnownByName(name) for id in pairs(G.known) do if G.known[id] and SPELLS[id] == name then return true end end end
PASSIVE = { [15270] = true }
C_Spell = {
  GetSpellName = function(id) return SPELLS[id] end,
  IsSpellPassive = function(id) return PASSIVE[id] or false end,
  GetSpellTexture = function(id) return id end,
  GetSpellInfo = function(name) if KnownByName(name) then return { name = name, maxRange = REACH[name] } end end,
  GetSpellPowerCost = function(id) local c = MANA_COSTS[id] if c then return { { type = 0, cost = c, costPerSec = 0 } } end return {} end,
  IsSpellInRange = function(spell)
    if G.secretRange then return SECRET end
    if REACH[spell] and KnownByName(spell) then return G.dist <= REACH[spell] end
  end,
}
C_UnitAuras = { GetAuraDataByIndex = function(unit, i)
  if G.secret then return SECRET end
  -- Someone in your group: { name = their name, auras = { buff names } }
  local member = unit ~= "player" and G.party and G.party[unit]
  if member then local name = member.auras[i] if name then return { name = name } end return end
  local name = G.auras[i] if not name then return end
  local t = G.auraTimes[name]
  return { name = name, expirationTime = t and t[1] or 0, duration = t and t[2] or 0, spellId = t and t[3] } end }
C_Secrets = { ShouldAurasBeSecret = function() return G.secret end }
-- Silenced, stunned or locked out of a school: how many of those are on you (G.LOC)
G.LOC = 0
C_LossOfControl = { GetActiveLossOfControlDataCount = function() return G.LOC end }
-- Spell cooldowns, by spell: what C_Spell.GetSpellCooldown hands over
COOLDOWNS = {}
C_Spell.GetSpellCooldown = function(id) return COOLDOWNS[id] end
C_Spell.GetSpellCooldownDuration = function(id)
  local cd = COOLDOWNS[id]
  return { IsZero = function() if cd and cd.secretZero then return SECRET end return not (cd and cd.isActive and not cd.gcd) end }
end
-- What your target is casting or channelling: the values the game hands over
CASTING, CHANNEL = nil, nil
UnitCastingInfo = function(u) if u == "target" and CASTING then return unpack(CASTING, 1, 10) end end
UnitChannelInfo = function(u) if u == "target" and CHANNEL then return unpack(CHANNEL, 1, 11) end end
C_NamePlate = { GetNamePlateForUnit = function() return G.plate end }
UnitExists = function(u)
  if u == "target" then return G.target ~= nil end
  if u:find("^party") or u:find("^raid") then return G.party ~= nil and G.party[u] ~= nil end
  return true
end
IsInRaid = function() return false end
UnitIsUnit = function(a, b) return a == b end
UnitIsConnected = function() return true end
UnitName = function(u) return G.party and G.party[u] and G.party[u].name or u end
-- Your gear by slot: { now, top }; the merchant repairs; free slots in each bag
GetInventoryItemDurability = function(slot) local d = G.durability and G.durability[slot] if d then return d[1], d[2] end end
CanMerchantRepair = function() return G.canRepair end
UnitCanAttack = function() return G.target and G.target.hostile end
UnitIsDead = function() return false end
UnitIsDeadOrGhost = function() return G.dead end
UnitOnTaxi = function() return G.taxi or false end
UnitAffectingCombat = function() return G.combat end
InCombatLockdown = function() return G.combat end
CheckInteractDistance = function(_, i) if G.secretRange then return SECRET end return G.dist <= (i == 3 and 8 or 28) end
GetUnitSpeed = function(u) return G.speed[u] or 0 end
IsInGroup = function() return G.group end
UnitGetTotalAbsorbs = function() return G.absorb end
UnitDetailedThreatSituation = function() if G.threat then return G.threat[1], G.threat[2], G.threat[3], G.threat[4] end end
C_Item = {
  GetItemInfo = function(id) if ITEM_YARDS[id] then return "range item" end end,
  IsItemDataCachedByID = function(id) return not G.uncached[id] end,
  IsItemInRange = function(id)
    if G.secretRange then return SECRET end
    if G.uncached[id] or not ITEM_YARDS[id] then return nil end
    return G.dist <= ITEM_YARDS[id]
  end,
  RequestLoadItemDataByID = function() end,
  GetItemCount = function(id) return G.items[id] or 0 end,
  GetItemNameByID = function(id) return FOODS[id] or ITEMS[id] or "item " .. id end,
  GetItemIconByID = function(id) return id * 10 end,
  GetItemInfoInstant = function(id) if FOODS[id] then return id, "t", "s", "", 0, 0, 5 end return id, "t", "s", "", 0, 15, 0 end,
}
ITEM_YARDS = {}
function BuildItemYards(ns) for _, step in ipairs(ns.RANGE_ITEMS) do for _, id in ipairs(step[2]) do ITEM_YARDS[id] = step[1] end end end
function Uncache(ns, yards) for _, step in ipairs(ns.RANGE_ITEMS) do if step[1] == yards then for _, id in ipairs(step[2]) do G.uncached[id] = true end end end end
C_Timer = { After = function(t, f) table.insert(G.timers, f) end, NewTicker = function() return { Cancel = function() end } end }
function RunTimers() local t = G.timers G.timers = {} for _, f in ipairs(t) do f() end end
GetCursorPosition = function() return G.cursor[1], G.cursor[2] end

-- Frames and textures: the methods the tests look at keep their state, the rest do nothing
local function Texture() local t = { shown = true } setmetatable(t, { __index = function(_, k) return function(self, ...)
  if k == "SetShown" then self.shown = (...) and true or false
  elseif k == "Hide" then self.shown = false elseif k == "Show" then self.shown = true
  elseif k == "IsShown" then return self.shown
  elseif k == "SetTexture" then self.tex = ... elseif k == "SetDesaturated" then self.desat = ...
  elseif k == "SetColorTexture" or k == "SetTextColor" or k == "SetVertexColor" then self.color = { ... }
  elseif k == "SetText" then
    -- As in the game: a text with no font can't be written
    if rawget(self, "isFont") and not rawget(self, "font") then error("FontString:SetText(): Font not set", 2) end
    self.text = ...
  elseif k == "GetStringWidth" then return #tostring(self.text or "") * 6
  elseif k == "SetFormattedText" then
    if rawget(self, "isFont") and not rawget(self, "font") then error("FontString:SetFormattedText(): Font not set", 2) end
    local args = { ... }
    for i = 2, #args do if issecretvalue(args[i]) then self.hiddenText = true end args[i] = Unwrap(args[i]) end
    self.text = format(unpack(args))
  elseif k == "SetFont" then self.font = { ... }
  elseif k == "SetFontObject" then local o = ... self.fontObject = o self.font = o and o.font self.color = nil
  elseif k == "GetTextColor" then if rawget(self, "color") then return unpack(self.color) end
  elseif k == "SetPoint" then self.points = rawget(self, "points") or {} table.insert(self.points, { ... })
  elseif k == "ClearAllPoints" then self.points = {}
  elseif k == "GetText" then return self.text
  elseif k == "SetAlpha" then self.alpha = ...
  elseif k == "CreateAnimationGroup" then return CreateFrame("Frame") end
end end }) return t end
NAMED = {}
-- Secure frames, and what an addon tried to do to them in a fight
SECURE, BLOCKED = {}, {}
function Protected(frame)
  for _, s in ipairs(SECURE) do
    local p = s
    while p do
      if rawequal(p, frame) then return true end
      p = rawget(p, "parent")
    end
  end
  return false
end

function CreateFrame(kind, name, parent, template)
  local f = { scripts = {}, events = {}, kind = kind, parent = parent, template = template, shown = true, attrs = {}, width = 100 }
  setmetatable(f, { __index = function(_, k)
    if k:match("^Create") then return function() return CreateFrame("Frame") end end
    if k:match("^%u") then return function() end end
  end })
  function f:SetScript(n, fn) self.scripts[n] = fn end
  function f:GetScript(n) return self.scripts[n] end
  function f:RegisterEvent(e) self.events[e] = true end
  function f:RegisterUnitEvent(e) self.events[e] = true end
  function f:UnregisterEvent(e) self.events[e] = nil end
  function f:CreateTexture() return Texture() end
  -- A text made with a template has its font; one made without has none until it's given one
  function f:CreateFontString(_, _, template) local t = Texture() t.isFont = true if template then t.font = { template } end return t end
  function f:SetAlpha(a) self.alpha = Unwrap(a) self.hiddenAlpha = issecretvalue(a) self.fromSecret = false end
  -- The game's own show-or-hide from a secret yes or no
  function f:SetAlphaFromBoolean(b, yes, no) if Unwrap(b) then self.alpha = yes else self.alpha = no end self.fromSecret = issecretvalue(b) end
  function f:SetStatusBarColor(...) self.barColor = { ... } end
  function f:SetShown(v) self.shown = v and true or false end
  function f:Hide() self.shown = false end function f:Show() self.shown = true end
  function f:IsShown() return self.shown end
  function f:IsVisible() return self.shown end
  function f:SetChecked(v) self.checked = v and true or false end
  function f:GetChecked() return self.checked end
  function f:GetFrameLevel() return 1 end
  function f:GetParent() return self.parent end
  function f:SetPoint(...) self.point = { ... } end
  function f:GetPoint() local p = self.point return p[1], p[2], p[3], p[4], p[5] end
  function f:SetSize(w, h) self.width, self.height = w, h end
  function f:SetWidth(w) self.width = w end
  function f:SetHeight(h) self.height = h end
  function f:HookScript(n, fn) self.hooks = self.hooks or {} self.hooks[n] = fn end
  function f:GetWidth() return self.width end
  function f:GetHeight() return self.height end
  function f:GetCenter() return 0, 0 end
  function f:GetEffectiveScale() return 1 end
  function f:SetText(t) self.text = t end
  function f:GetText() return self.text end
  function f:SetValue(v) self.value = Unwrap(v) self.hiddenValue = issecretvalue(v) end
  function f:SetMinMaxValues(a, b) self.minmax = { Unwrap(a), Unwrap(b) } end
  function f:SetAttribute(k, v) self.attrs[k] = v end
  function f:GetAttribute(k) return self.attrs[k] end
  function f:GetLeft() return 300 end
  function f:GetBottom() return 500 end
  function f:SetScale(s) self.scale = s end
  function f:Play() self.playing = true end
  function f:Stop() self.playing = false end
  -- Forever's aura container: one slot, whose button the addon dresses; the game plays what it's given
  if kind == "AuraContainer" then
    function f:SetEnabled(v) self.enabled = v end
    function f:SetUnit(u) self.unit = u end
    function f:UpdateAllAuras() self.updates = (self.updates or 0) + 1 end
    function f:AddAuraSlot(key, filter, options)
      self.slot = { key = key, filter = filter, options = options }
      local button = CreateFrame("Button", nil, self)
      button.shownAnims, button.assignedAnims = {}, {}
      function button:AddAuraShownAnimation(g) table.insert(self.shownAnims, g) end
      function button:AddAuraAssignedAnimation(g) table.insert(self.assignedAnims, g) end
      function button:SetDurationText(text, opts) self.durationText = { text = text, options = opts } end
      function button:SetIcon(t) self.iconTexture = t end
      function button:SetDurationCooldown(c) self.durationCooldown = c end
      function button:SetApplicationCount(c) self.countText = c end
      self.button = button
      options.initializeFrame(button)
    end
  end
  FRAMES = FRAMES or {} table.insert(FRAMES, f)
  if name then NAMED[name] = f end
  -- As in the game: in a fight a secure button, and any frame holding one, can't be shown, hidden,
  -- moved or changed by an addon (the game blocks it). Recorded in BLOCKED, the tests fail on it
  if type(template) == "string" and template:find("Secure") then SECURE[#SECURE + 1] = f end
  for _, method in ipairs({ "Show", "Hide", "SetShown", "SetAttribute", "SetPoint", "ClearAllPoints", "SetParent", "SetSize" }) do
    local orig = rawget(f, method)
    if orig then
      f[method] = function(self, ...)
        if InCombatLockdown() and not ENTERING_COMBAT and Protected(self) then
          local info = debug.getinfo(2, "Sl")
          if info and info.source:sub(1, 1) == "@" then
            BLOCKED[#BLOCKED + 1] = info.source:sub(2) .. ":" .. tostring(info.currentline) .. " " .. method .. " on " .. tostring(name or "a secure frame")
          end
        end
        return orig(self, ...)
      end
    end
  end
  return f
end
-- Font objects: one per name, the last font set on it counts
FONT_OBJECTS = {}
function CreateFont(name)
  local f = { name = name }
  function f:SetFont(...) self.font = { ... } end
  function f:GetFont() return unpack(self.font) end
  FONT_OBJECTS[name] = f
  return f
end
UIParent = CreateFrame("Frame")
Minimap = CreateFrame("Frame")
ChatFrame1 = CreateFrame("Frame")
Minimap.width = 140
GameFontNormal = { GetFont = function() return "font" end }
UISpecialFrames = {}
CustomAuraContainerAuraProcessingPolicy = { None = 0 }
Enum = { NumericRuleFormatRounding = { Up = 2 } }
C_StringUtil = { CreateNumericRuleFormatter = function()
  return { SetBreakpoints = function(self, rules) self.rules = rules end }
end }
ColorPickerFrame = { SetupColorPickerAndShow = function(self, info) COLOR_INFO = info end, GetColorRGB = function() return 0, 0, 1 end }
SOUNDKIT = { IG_MAINMENU_OPTION_CHECKBOX_ON = 1 }
PlaySound = function() end
TOOLTIP = {}
GameTooltip = { SetOwner = function() TOOLTIP = {} end, AddLine = function(_, s) table.insert(TOOLTIP, s) end, Show = function() end }
GameTooltip_Hide = function() end
SlashCmdList = {}
-- Talent reset: the trainer's options, the game's price dialog, the gold and the server's clock
GOSSIP_OPTIONS = {}
C_GossipInfo = { GetOptions = function() return GOSSIP_OPTIONS end, SelectOption = function() end }
GossipFrame = CreateFrame("Frame")
POPUPS = {}
StaticPopup_FindVisible = function(which) return POPUPS[which] end
GetMoney = function() return G.money or 0 end
GetServerTime = function() return G.server or 0 end
date = os.date
ConfirmTalentWipe = function() end
hooksecurefunc = function(a, b, c)
  local t, key, fn = _G, a, b
  if type(a) == "table" then t, key, fn = a, b, c end
  local orig = t[key]
  t[key] = function(...) local r = { orig(...) } fn(...) return unpack(r) end
end

-- The frames showing under a parent, in order: reminder icons and rows, and the game's buttons
function ShownIcons(parent)
  local t = {}
  for _, f in ipairs(FRAMES) do if f.parent == parent and f.shown and (f.icon or f.template) then t[#t + 1] = f end end
  return t
end
function Same(a, b) return rawequal(a, b) end
-- The addon's named frames you'd see: shown with every parent. A frame that only holds others
-- draws nothing of its own (it counts through them), nor do the empty spots things hang from
EMPTY = { PriestGodWeakened = true }
function VisibleFrames()
  local out = {}
  for name, f in pairs(NAMED) do
    local p, seen = f, true
    while p do
      if not rawget(p, "shown") then seen = false break end
      p = rawget(p, "parent")
    end
    local holder = false
    for _, c in ipairs(FRAMES) do if rawequal(rawget(c, "parent"), f) then holder = true break end end
    if seen and not holder and not EMPTY[name] and not name:find("Spot$") and not name:find("Minimap")
      and not name:find("Options") then out[#out + 1] = name end
  end
  table.sort(out)
  return out
end
function Fire(event, ...) for _, f in ipairs(FRAMES) do if f.events[event] and f.scripts.OnEvent then f.scripts.OnEvent(f, event, ...) end end end
''')

lua.execute('''
-- PLAYER_REGEN_DISABLED is the last moment the game lets an addon change its secure buttons
ENTERING_COMBAT = false
local fire = Fire
Fire = function(event, ...)
  ENTERING_COMBAT = event == "PLAYER_REGEN_DISABLED"
  fire(event, ...)
  ENTERING_COMBAT = false
end
-- Globals an addon file leaves behind: only its own name's, SLASH_ and BINDING_ are fine
LEAKS = {}
setmetatable(_G, { __newindex = function(t, k, v)
  local info = debug.getinfo(2, "Sl")
  if info and info.source:sub(1, 1) == "@" and type(k) == "string" and not k:find("^PriestGod")
    and not k:find("^SLASH_") and not k:find("^BINDING_") then
    LEAKS[#LEAKS + 1] = info.source:sub(2) .. ":" .. tostring(info.currentline) .. " " .. k
  end
  rawset(t, k, v)
end })
''')

load = lua.eval('function(src, name) return assert(loadstring(src, "@" .. name)) end')
ns = lua.table()
toc = Path(ADDON, "PriestGod.toc").read_text(encoding="utf-8")
for fname in re.findall(r"^(\w+\.lua)$", toc, re.M):
    load(Path(ADDON, fname).read_text(encoding="utf-8"), fname)("PriestGod", ns)

G = lua.globals()
S = G.G  # the game state
G.BuildItemYards(ns)
L = ns.L
es = LOCALE in ("esES", "esMX")
fails = []

FORT, PRAYER, IF, DS, SP, WF = "Power Word: Fortitude", "Prayer of Fortitude", "Inner Fire", "Divine Spirit", "Shadow Protection", "Well Fed"
PWS, TAP, FOCUS = "Power Word: Shield", "Spirit Tap", "Inner Focus"


def check(cond, msg):
    print(("OK   " if cond else "FAIL ") + msg)
    if not cond:
        fails.append(msg)


def slash(arg):
    printed.clear()
    G.SlashCmdList.PRIESTGOD(arg)
    return list(printed)


def know(*ids, on=True):
    for i in ids:
        S.known[i] = on
    G.Fire("SPELLS_CHANGED")


def auras(times=None):
    """auras({name: (seconds left, duration[, spell id])}) puts those buffs on you"""
    times = times or {}
    S.auras = lua.table(*times.keys())
    S.auraTimes = lua.table()
    for n, (left, *rest) in times.items():
        S.auraTimes[n] = lua.table(S.now + left if left else 0, *rest)
    G.Fire("UNIT_AURA", "player")


def cast(spell):
    G.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "cast", spell)


row = G.NAMED["PriestGodReminders"]
food = G.NAMED["PriestGodFood"]
gold = tuple(ns.ACCENT.values())


def icons():
    return [(i.icon.tex, bool(i.icon.desat), i.text.text) for i in G.ShownIcons(row).values()] if row.shown else []


def offsets():
    return [i.point[4] for i in G.ShownIcons(row).values()] if row.shown else []


def extras():
    if not food.shown:
        return []
    return [(r.text.text, r.attrs["type"]) for r in G.ShownIcons(food).values()]


def casters():
    out = []
    for i in range(1, 9):
        b = G.NAMED[f"PriestGodCast{i}"]
        if b is not None and b.shown:
            out.append((b.attrs["type"], b.attrs["spell"], b.attrs["unit"]))
    return out


# ---------------------------------------------------------------- Another class: nothing on screen
# Run on its own (a fresh login), as a mage with every reason for a reminder: PriestGod must show
# nothing but its minimap button, write nothing in the chat on its own, and keep it so when moving
# the displays or trying the samples
if len(sys.argv) > 3 and sys.argv[3] == "mage":
    S["class"] = "MAGE"
    S.known = lua.table()
    for i in (1459, 3561, 2383):  # Arcane Intellect, a Teleport (runes), Find Herbs
        S.known[i] = True
    S.free = lua.table_from({0: 2, 1: 0, 2: 0, 3: 0, 4: 0})
    S.durability = lua.table_from({1: lua.table(10, 100)})
    S.group = True
    S.party = lua.table(party1=lua.table(name="Ana", auras=lua.table()))
    G.TRACKING = lua.table(lua.table("Find Herbs", 2383, False))
    S.wand = 5240
    S.target = lua.table(hostile=True)
    S.absorb = 300
    S.manaMax, S.mana = 2000, 500
    G.CASTING = lua.table("Fireball", "", 1, 0, 0, False, 1, False, 133)
    G.Fire("ADDON_LOADED", "PriestGod")
    G.Fire("PLAYER_LOGIN")
    printed.clear()
    for event in ("BAG_UPDATE_DELAYED", "UPDATE_INVENTORY_DURABILITY", "GROUP_ROSTER_UPDATE", "MINIMAP_UPDATE_TRACKING",
                  "SPELLS_CHANGED"):
        G.Fire(event)
    G.Fire("UNIT_AURA", "player")
    G.Fire("UNIT_ABSORB_AMOUNT_CHANGED", "player")
    G.Fire("PLAYER_SWING", 1.5, 2)
    G.Fire("START_AUTOREPEAT_SPELL")
    G.Fire("UNIT_SPELLCAST_START", "target")
    S.canRepair = True
    G.MERCHANT = lua.table(17031)
    G.Fire("MERCHANT_SHOW")
    # Resetting talents at the trainer: the mage's own trainer, not PriestGod's business
    S.money, S.server = 500000, 1795600000
    G.POPUPS.CONFIRM_TALENT_WIPE = G.CreateFrame("Frame")
    G.GOSSIP_OPTIONS = lua.eval('{ { gossipOptionID = 102, name = "I wish to unlearn my class or legacy talents." } }')
    G.Fire("GOSSIP_SHOW")
    G.Fire("CONFIRM_TALENT_WIPE", 10000, 0)
    G.RunTimers()
    G.ConfirmTalentWipe()
    S.money = 490000
    G.Fire("PLAYER_MONEY")
    check(list(printed) == [], f"a mage at a vendor who repairs and sells runes, and resetting talents: not a line in the chat: {list(printed)}")
    check(len(list(ns.RepairReminders().values())) == 2 and len(list(ns.ReagentReminders().values())) == 1
          and len(list(ns.GroupBuffReminders().values())) == 1 and ns.GatherReminder() is not None,
          "every reason is there: worn gear, two free slots, low runes, a friend without Intellect, no herb tracking")

    def visible():
        seen = []
        for name in ("PriestGodReminders", "PriestGodFood", "PriestGodFoodMenu", "PriestGodShield", "PriestGodMana",
                     "PriestGodWand", "PriestGodRange", "PriestGodThreat", "PriestGodPulse", "PriestGodInterrupt",
                     "PriestGodRespec"):
            f = G.NAMED[name]
            if f is not None and f.shown:
                seen.append(name)
        for label, f in (("procs", ns.ProcsState("spirit").spot), ("dots", ns.DotsState("pain").sample),
                         ("weakened", ns.ShieldState().weak.sample)):
            if f is not None and f.shown:
                seen.append(label)
        for f in G.FRAMES.values():
            if f.template == "SecureActionButtonTemplate" and f.shown and (f.parent is None or f.parent.shown):
                seen.append("button")
        for f in ns.movers.values():
            if f.mover.shown:
                seen.append("mover " + f.moverKey)
        return seen

    G.RunTimers()
    ns.RefreshAll()  # every refresher, as the options do
    for update in (ns.UpdateBuffs, ns.UpdateShield, ns.UpdateMana, ns.UpdateWand, ns.UpdateRange, ns.UpdateThreat,
                   ns.UpdateDots, ns.UpdateProcsSample, ns.UpdateInterrupt):
        update()
    check(list(G.VisibleFrames().values()) == [], f"no named frame of the addon shows: {list(G.VisibleFrames().values())}")
    check(visible() == [], f"a mage sees nothing of PriestGod: {visible()}")
    S.group = True
    S.threat = lua.table(True, 3, 100, 130)
    ns.UpdateThreat()
    check(visible() == [], f"nor its aggro warning: {visible()}")
    out = slash("desbloquear" if es else "unlock")
    check(not ns.unlocked and out == [L.PREFIX + L.OTHER_CLASS], f"moving the displays: it says it's for priests: {out}")
    check(visible() == [], f"and nothing to drag: {visible()}")
    ns.SetUnlocked(True)
    check(not ns.unlocked and visible() == [], "from the minimap button or the options either")
    for word in ("procs", "dots", "wand", "silence", "cooldowns"):
        slash(word)
    check(visible() == [] and list(G.VisibleFrames().values()) == [],
          f"trying the samples shows nothing either: {visible()} {list(G.VisibleFrames().values())}")
    check(G.NAMED["PriestGodMinimapButton"].shown, "only the minimap button stays")
    out = slash("buffs")
    check(len(out) >= 2, "a command you type still answers")
    print()
    print("FAILURES:" if fails else f"All good as a mage ({LOCALE}).", fails if fails else "")
    sys.exit(1 if fails else 0)

# ---------------------------------------------------------------- Login: a level 20 priest
S.known = lua.table()
for i in (1243, 588, 585, 589, 8092):
    S.known[i] = True
G.Fire("ADDON_LOADED", "PriestGod")
G.Fire("PLAYER_LOGIN")
db = G.PriestGodDB
check(db.buffs.enabled and db.range.enabled and db.food.enabled and db.shield.enabled and db.gather.enabled
      and db.version == 2, "settings filled in from the defaults")
check(gold == (1, 0.82, 0.4), f"white with a gold accent: {gold}")
check(icons() == [(1243, True, ""), (588, True, "")],
      f"no buffs on: Fortitude and Inner Fire, grey (Divine Spirit not learned yet): {icons()}")
check(offsets() == [-25, 25] and row.width == 90 and row.point[1] == "CENTER" and row.point[5] == 180,
      f"side by side, centred over your character: {offsets()}")
first = G.ShownIcons(row)[1]
lines = [list(t.points[1].values()) for t in first.lines.values()]
check(first.width == 40 and first.height == 40 and all(list(t.color.values()) == [0, 0, 0, 1] for t in first.lines.values())
      and lines[0][0] == "BOTTOMLEFT" and lines[0][3] == -0.5 and lines[1][0] == "TOPLEFT" and lines[2][0] == "TOPRIGHT",
      f"40 square, a thin black edge one screen pixel wide outside it, as HunterGod's: {lines}")
check(first.pulse is None, "still: no blinking")
check(extras() == [(L.FOOD_MISSING, None)], f"and the small food reminder beside the chat: {extras()}")
check(food.point[1] == "LEFT" and G.Same(food.point[2], G.ChatFrame1) and food.point[3] == "RIGHT",
      "it sits beside the chat until you move it")
frow = list(G.ShownIcons(food).values())[0]
check(tuple(frow.stripe.color.values())[:3] == gold and tuple(frow.edge.color.values())[:3] == gold
      and frow.text.font[1] == "Fonts\\ARIALN.TTF", "the food row: a gold stripe, the icon in a gold frame, thin letters")
out = slash("")
check(G.NAMED["PriestGodOptions"] is not None and G.NAMED["PriestGodOptions"].shown, "/priestgod opens the options")
slash("")
check(G.SLASH_PRIESTGOD1 == "/priestgod" and G.SLASH_PRIESTGOD2 == "/sacerdote", "/priestgod and /sacerdote")

# ---------------------------------------------------------------- Buffs on, and running out
auras({FORT: (3500, 3600), IF: (500, 600), WF: (800, 900)})
check(icons() == [] and not row.shown and not food.shown, "Fortitude, Inner Fire and Well Fed on: nothing")
S.now = S.now + 420  # Inner Fire has 80 s left
auras({FORT: (3080, 3600), IF: (80, 600), WF: (800, 900)})
check(icons() == [(588, False, "1:20")] and offsets() == [0],
      f"Inner Fire in its last 2 minutes: in colour with its time, alone and centred: {icons()}")
check(casters() == [("spell", IF, "player")], f"a click casts it again on you: {casters()}")
db.buffs.warnMinutes = 1
ns.UpdateBuffs()
check(icons() == [], "warning only in the last minute: not yet")
db.buffs.warnMinutes = 2
ns.UpdateBuffs()

# ---------------------------------------------------------------- In combat Forever hides your buffs
G.Fire("PLAYER_REGEN_DISABLED")  # the game says so before it locks its buttons
S.combat, S.secret = True, True
G.Fire("UNIT_AURA", "player")
check(icons() == [] and not food.shown and casters() == [], "in combat, buffs hidden: still known; nothing shows, no buttons")
S.now = S.now + 70  # Inner Fire: 10 s left
ns.UpdateBuffs()
check(icons() == [], "in combat nothing shows, not even what's running out")
db.buffs.combat = True
ns.UpdateBuffs()
check(icons() == [(588, False, "0:10")] and casters() == [],
      f"with 'also in combat' on, Inner Fire's time counted from what was seen; no button in a fight: {icons()}")
fort_ends = ns.BuffState("fortitude")[0]
cast(588)
check(icons() == [], "Inner Fire cast in combat: it only goes on you, on for its 10 minutes")
cast(1243)
check(ns.BuffState("fortitude")[0] == fort_ends, "Fortitude cast in combat while yours is on: someone else's, yours keeps its time")
cast(21562)
check(ns.BuffState("fortitude")[0] == S.now + 3600 and ns.BuffState("fortitude")[1] == "prayerFortitude",
      "Prayer of Fortitude in combat: on your whole group, you too")
cast(G.SECRET)
check(icons() == [], "a hidden spell id is left alone")
S.now = S.now + 590
ns.UpdateBuffs()
check(icons() == [(588, False, "0:10")], f"and runs out again: {icons()}")
db.buffs.combat = False
ns.UpdateBuffs()
check(icons() == [], "turned off again: nothing in combat")
S.combat, S.secret = False, False
auras({IF: (600, 600), WF: (800, 900)})
G.Fire("PLAYER_REGEN_ENABLED")
check(icons() == [(1243, True, "")], f"out of combat the buffs are read again: Fortitude gone ({icons()})")
check(casters() == [("spell", FORT, "player")], "and its button is back")
G.Fire("PLAYER_REGEN_DISABLED")
S.combat, S.secret = True, True
cast(1243)
check(ns.BuffState("fortitude")[0] == S.now + 3600 and ns.BuffState("fortitude")[1] == "fortitude",
      "Fortitude missing and cast in combat: taken as on you, for Forever's hour")
S.combat, S.secret = False, False
G.Fire("PLAYER_REGEN_ENABLED")

# Prayers count, and casting on someone else doesn't
auras({PRAYER: (3000, 3600), IF: (600, 600), WF: (800, 900)})
check(icons() == [] and ns.BuffState("fortitude")[1] == "prayerFortitude", "Prayer of Fortitude counts as Fortitude")
auras({PRAYER: (100, 3600), IF: (600, 600), WF: (800, 900)})
check(icons() == [(21562, False, "1:40")] and casters() == [("spell", FORT, "player")],
      f"a Prayer running out: its icon, but a click casts Fortitude, no candle needed: {icons()}")
auras({IF: (600, 600), WF: (800, 900)})
cast(1243)
check(icons() == [(1243, True, "")], "Fortitude cast on someone else out of combat: still missing on you")
know(14752)
check(icons() == [(1243, True, ""), (14752, True, "")], f"Divine Spirit learned (Forever's trainer, level 30): it shows too: {icons()}")
check(casters() == [("spell", FORT, "player"), ("spell", DS, "player")], f"each reminder a button that casts it on you: {casters()}")
c2 = G.NAMED["PriestGodCast2"]
check(G.Same(c2.parent, G.UIParent) and c2.point[1] == "CENTER" and G.Same(c2.point[2], row) and c2.point[4] == 25,
      "the buttons sit over their icons, apart from them")
auras({FORT: (3600, 3600), IF: (600, 600), "Prayer of Spirit": (3000, 3600), WF: (800, 900)})
check(icons() == [] and casters() == [], "Prayer of Spirit counts as Divine Spirit; nothing missing, no buttons")
db.buffs.shadow = True
ns.UpdateBuffs()
check(icons() == [], "Shadow Protection chosen but not learned: no reminder")
know(976)
check(icons() == [(976, True, "")], f"learned: it shows: {icons()}")
auras({FORT: (3600, 3600), IF: (600, 600), DS: (3600, 3600), "Prayer of Shadow Protection": (1000, 1200), WF: (800, 900)})
check(icons() == [], "its Prayer counts")
db.buffs.shadow = False

# Your race's own buff and Shadowform
base = {FORT: (3600, 3600), IF: (600, 600), DS: (3600, 3600), WF: (800, 900)}
know(2652)
check(icons() == [(2652, True, "")] and casters() == [("spell", "Touch of Weakness", "player")],
      f"an Undead priest: Touch of Weakness, cast on you: {icons()}")
auras({**base, "Touch of Weakness": (600, 600)})
check(icons() == [], "on: nothing")
know(15473)
check(icons() == [(15473, True, "")], f"Shadowform learned and you aren't in it: {icons()}")
auras({**base, "Touch of Weakness": (600, 600), "Shadowform": (0, 0)})
check(icons() == [], "in Shadowform: nothing (it has no end)")
G.Fire("PLAYER_REGEN_DISABLED")
S.combat, S.secret = True, True
db.buffs.combat = True
cast(15473)
check(icons() == [(15473, True, "")], "in combat, cast again: you leave it")
cast(15473)
check(icons() == [], "and again: back in it")
db.buffs.combat = False
S.combat, S.secret = False, False
G.Fire("PLAYER_REGEN_ENABLED")
auras({**base, "Touch of Weakness": (600, 600)})
db.buffs.shadowform, db.buffs.racial = False, False
auras(base)
check(icons() == [], "both can be turned off")
db.buffs.shadowform, db.buffs.racial = True, True
know(15473, 2652, on=False)
db.buffs.innerFire = False
auras({FORT: (3600, 3600), DS: (3600, 3600), WF: (800, 900)})
check(icons() == [], "the Inner Fire reminder can be turned off")
db.buffs.innerFire = True
db.buffs.enabled = False
auras({WF: (800, 900)})
check(icons() == [], "and all of them")
db.buffs.enabled = True

# Clicking a reminder casts it, out of combat
auras({IF: (600, 600), DS: (3600, 3600), WF: (800, 900)})
check(casters() == [("spell", FORT, "player")], "Fortitude missing: its button")
G.Fire("PLAYER_REGEN_DISABLED")  # the game says so before it locks the buttons
check(casters() == [] and icons() == [], "a fight starts: the buttons go, and the reminders with them")
S.combat = True
ns.UpdateBuffs()
check(casters() == [], "and they can't come back in combat")
S.combat = False
G.Fire("PLAYER_REGEN_ENABLED")
check(casters() == [("spell", FORT, "player")], "back after it")
db.buffs.click = False
ns.UpdateBuffs()
check(casters() == [], "clicking can be turned off")
db.buffs.click = True
auras({FORT: (3600, 3600), IF: (600, 600), DS: (3600, 3600), WF: (800, 900)})
check(casters() == [], "nothing missing: no buttons")

# ---------------------------------------------------------------- Gathering tracking
G.TRACKING = lua.table(lua.table("Find Herbs", 2383, False))
know(2383)
check(icons() == [(2383, True, "")] and casters() == [("spell", "Find Herbs", None)],
      f"a herbalist without Find Herbs on, out in the world: its icon, a click turns it on: {icons()}")
G.TRACKING[1][3] = True
G.Fire("MINIMAP_UPDATE_TRACKING")
check(icons() == [] and db.gather.last == "herbs", "turned on: gone, and remembered")
G.TRACKING = lua.table(lua.table("Find Herbs", 2383, False), lua.table("Find Minerals", 2580, True))
know(2580)
check(icons() == [] and db.gather.last == "minerals", "a miner too, with Find Minerals on: one of the two is enough")
G.TRACKING[2][3] = False
G.Fire("MINIMAP_UPDATE_TRACKING")
check(icons() == [(2580, True, "")], f"both off: the one you had on last, Find Minerals: {icons()}")
S.instance = True
G.Fire("PLAYER_ENTERING_WORLD")
check(icons() == [], "in a dungeon: not there")
S.instance = None
S.taxi = True
ns.UpdateBuffs()
check(icons() == [], "nor on a flight")
S.taxi = None
G.Fire("PLAYER_REGEN_DISABLED")
S.combat = True
ns.UpdateBuffs()
check(icons() == [], "nor in a fight")
S.combat = False
G.Fire("PLAYER_REGEN_ENABLED")
G.TRACKING[2][3] = G.SECRET
ns.UpdateBuffs()
check(icons() == [], "the game hides the list: nothing")
G.TRACKING[2][3] = False
db.gather.enabled = False
ns.UpdateBuffs()
check(icons() == [], "it can be turned off")
db.gather.enabled = True
G.TRACKING = lua.table()
know(2383, 2580, on=False)

# ---------------------------------------------------------------- Food
auras({FORT: (3600, 3600), IF: (600, 600), DS: (3600, 3600)})
check(food.shown and icons() == [], "no Well Fed: only the small reminder")
menu = G.NAMED["PriestGodFoodMenu"]


def click(button):
    for down in (True, False):  # the game clicks on the way down and up
        if button.hooks and button.hooks["OnClick"]:
            button.hooks["OnClick"](button, "LeftButton", down)


def menu_rows():
    return [(r.text.text, r.attrs["type"], r.attrs["item"]) for r in G.ShownIcons(menu).values()] if menu.shown else []


S.bags = lua.table_from({0: lua.table_from([lua.table(700, 5), lua.table(701, 10), lua.table(702, 2), lua.table(702, 1)])})
G.Fire("BAG_UPDATE_DELAYED")
food_row = next(r for r in G.ShownIcons(food).values() if r.isFood)
click(food_row)
check(menu_rows() == [("Roast Raptor  x5", "item", "item:700"), ("Spiced Wolf Meat  x3", "item", "item:702")],
      f"a click on the food row: your food that makes you Well Fed, not the bread: {menu_rows()}")
check(G.Same(menu.point[2], food_row) and menu.point[3] == "TOPRIGHT", "beside the row")
looks = G.TIP_LOOKS
G.Fire("BAG_UPDATE_DELAYED")
check(G.TIP_LOOKS == looks, "each food's tooltip read only once")
entry = list(G.ShownIcons(menu).values())[0]
click(entry)
check(not menu.shown, "you pick one: the game eats it and the list goes")
S.bags = lua.table_from({0: lua.table_from([lua.table(701, 10)])})
G.Fire("BAG_UPDATE_DELAYED")
click(food_row)
check(menu_rows() == [(L.NO_XP_FOOD, None, None)], f"none in the bags: it says so: {menu_rows()}")
S.tipsLoading = True
S.bags = lua.table_from({0: lua.table_from([lua.table(703, 57)])})
G.Fire("BAG_UPDATE_DELAYED")
check(menu_rows() == [(L.NO_XP_FOOD, None, None)], f"its text not loaded yet: not on the list ({menu_rows()})")
S.tipsLoading = False
G.Fire("BAG_UPDATE_DELAYED")


def eats():
    r = next(r for r in G.ShownIcons(food).values() if r.text.text == L.FOOD_MISSING)
    return (r.attrs["type"], r.attrs["item"], bool(r.isFood), r.clickText)


check(eats() == ("item", "item:703", False, L.CLICK_EAT) and not menu.shown,
      f"and once it is, there it is; the only one: the row eats it, the list goes: {eats()}")
food_row.scripts.OnEnter(food_row)
check(list(G.TOOLTIP.values()) == [L.CLICK_EAT], f"its tooltip: the food, and a click eats it: {list(G.TOOLTIP.values())}")
menu.Hide(menu)
click(food_row)
check(not menu.shown, "a click on it: no list")
S.bags = lua.table_from({0: lua.table_from([lua.table(703, 57), lua.table(700, 5)])})
G.Fire("BAG_UPDATE_DELAYED")
check(eats() == (None, None, True, None), f"two of them again: the row opens the list: {eats()}")
click(food_row)
check(menu_rows() == [("Roasted Boar Meat  x57", "item", "item:703"), ("Roast Raptor  x5", "item", "item:700")],
      f"both on it: {menu_rows()}")
G.Fire("PLAYER_REGEN_DISABLED")
check(not menu.shown, "a fight starts: the list goes")
G.Fire("PLAYER_REGEN_ENABLED")
S.bags = lua.table()
G.Fire("BAG_UPDATE_DELAYED")
S.level = 60
ns.UpdateBuffs()
check(not food.shown, "at level 60 there's no XP to gain: no food reminder")
S.level = 20
db.food.enabled = False
ns.UpdateBuffs()
check(not food.shown, "it can be turned off")
db.food.enabled = True
S.dead = True
auras({})
check(not food.shown and icons() == [], "dead: no reminders")
S.dead = False
auras({FORT: (3600, 3600), IF: (600, 600)})
out = slash("bufos" if es else "buffs")
print("     /priestgod buffs:", out)
check(len(out) == 3 and FORT in out[0] and IF in out[0] and L.BUFF_NONE in out[0]
      and out[1] == L.PREFIX + L.FOOD_STOCK % L.FOOD_NONE and IF in out[2], "/priestgod buffs says what it sees")
S.secret = True
out = slash("buffs")
check(len(out) == 3 and out[2] == L.PREFIX + L.BUFFS_HIDDEN, "and that the game hides them in combat")
S.secret = False
auras({FORT: (3600, 3600), IF: (600, 600), DS: (3600, 3600), WF: (800, 900)})

# ---------------------------------------------------------------- Reagents running low (Reagents.lua, shared)
T = ns.REAGENT_TEXT
know(21562)  # Prayer of Fortitude, rank 1: Holy Candles
check(extras() == [(T.NONE % "Holy Candle", None)], f"Prayer of Fortitude learned, no Holy Candles: beside the chat: {extras()}")
rrow = list(G.ShownIcons(food).values())[0]
check(rrow.icon.tex == 170280 and rrow.icon.desat and rrow.item == 17028, "with the candle's icon, grey as there are none")
rrow.scripts.OnEnter(rrow)
check(list(G.TOOLTIP.values()) == [T.FOR % "Prayer of Fortitude"], f"its tooltip says what spends it: {list(G.TOOLTIP.values())}")
S["items"][17028] = 3
G.Fire("BAG_UPDATE_DELAYED")
check(extras() == [(T.LOW % ("Holy Candle", 3), None)] and not list(G.ShownIcons(food).values())[0].icon.desat,
      f"three left, under five: how many, in colour: {extras()}")
know(21564)  # rank 2: Sacred Candles, the Holy ones no longer needed
S["items"][17029] = 12
G.Fire("BAG_UPDATE_DELAYED")
check(extras() == [], "a better rank learned, with its candles: the Holy Candles don't matter any more")
know(1706)
check(extras() == [(T.NONE % "Light Feather", None)], f"Levitate learned, no Light Feathers: {extras()}")
G.MERCHANT = lua.table(17056, 4565)
out = []
printed.clear()
G.Fire("MERCHANT_SHOW")
check(list(printed) == [L.PREFIX + T.VENDOR % ("Light Feather", 0)], f"a vendor that sells them says so in the chat: {list(printed)}")
G.MERCHANT = lua.table()
G.Fire("PLAYER_REGEN_DISABLED")
S.combat = True
ns.UpdateBuffs()
S.combat = False
G.Fire("PLAYER_REGEN_ENABLED")
check(extras() == [(T.NONE % "Light Feather", None)], "back after a fight")
know(1225503)
check(extras() == [], "with Reagent Economy the vendor's reagents don't count")
know(1225503, on=False)
db.reagents.enabled = False
ns.RefreshReagents()
check(extras() == [], "it can be turned off")
db.reagents.enabled = True
S["items"][17056] = 20
G.Fire("BAG_UPDATE_DELAYED")
check(extras() == [], "enough of everything: nothing")

# ---------------------------------------------------------------- Range
rng = G.NAMED["PriestGodRange"]
S.target = lua.table(hostile=True)
yd = L.YARDS
db.range.display = "bracket"


def range_at(dist):
    S.dist = dist
    ns.UpdateRange()
    return f"{rng.text.text} {rng.unit.text}" if rng.shown else None


def colour():
    return tuple(round(c, 2) for c in rng.text.color.values())[:3]


check(range_at(3) == f"0-5 {yd}" and colour() == (1, 0.2, 0.2), f"3 yd: on you, red ({rng.text.text})")
check(range_at(8) == f"5-8 {yd}" and colour() == (1, 0.82, 0), f"8 yd: Holy Nova range, yellow ({rng.text.text})")
check(range_at(18) == f"15-20 {yd}" and colour() == (0.3, 1, 0.3) and not rng.glow.shown, f"18 yd: in range, green ({rng.text.text})")
check(range_at(27) == f"25-28 {yd}" and colour() == (0.45, 0.8, 1) and rng.glow.shown,
      f"27 yd: the last 5 yards of Smite's 30, glowing ({rng.text.text})")
check(range_at(33) == f"30-35 {yd}" and colour() == (0.6, 0.6, 0.6) and not rng.glow.shown, f"33 yd: out of range, grey ({rng.text.text})")
know(15407)
cast(15407)
check(db.range.lastSpell == "flay" and range_at(22) == f"20-25 {yd}" and colour() == (0.6, 0.6, 0.6),
      "Mind Flay cast: the range follows its 20 yards")
check(range_at(17) == f"15-20 {yd}" and colour() == (0.45, 0.8, 1), "17 yd: the edge of Mind Flay's reach")
REACH = G.REACH
REACH.Smite = 36  # Holy Reach
db.range.spell = "smite"
check(range_at(33) == f"30-35 {yd}" and colour() == (0.45, 0.8, 1), "Smite chosen, with Holy Reach's 36 yards: 33 yd is in")
REACH.Smite = 30
db.range.spell = "auto"
cast(589)
check(db.range.lastSpell == "pain", "Shadow Word: Pain cast: it measures now")
G.Uncache(ns, 5)
G.Uncache(ns, 10)
G.Fire("PLAYER_LOGIN")  # the steps are built again
check(range_at(7) is not None and colour() == (1, 0.82, 0), f"without the 5 and 10 yard items, 8 yards stands in ({rng.text.text})")
S.uncached = lua.table()
G.Fire("PLAYER_LOGIN")
S.secretRange = True
check(range_at(20) is None, "the game hides the range: nothing shown")
S.secretRange = False
db.range.display = "number"
check(range_at(18) is not None and rng.text.text.isdigit(), f"one number: {rng.text.text}")
db.range.onlyCombat = True
check(range_at(18) is None, "only in combat: nothing out of it")
db.range.onlyCombat = False
out = slash("rango" if es else "range")
check(len(out) == 2 and "Shadow Word: Pain" in out[0] and "30" in out[0], f"/priestgod range: {out}")
out = slash("meters")
check(db.range.units == "meters" and range_at(18) is not None and rng.unit.text == L.METERS, "metres")
slash("yards")

# ---------------------------------------------------------------- Aggro
thr = G.NAMED["PriestGodThreat"]
S.threat = lua.table(False, 1, 95, 95)
ns.UpdateThreat()
check(not thr.shown, "solo: you always have the aggro, nothing to say")
S.group = True
ns.UpdateThreat()
check(thr.shown and thr.text.text == L.THREAT % 95, f"in a group at 95%: {thr.text.text}")
S.threat = lua.table(False, 1, 80, 80)
ns.UpdateThreat()
check(not thr.shown, "80%: below the 90% line")
S.threat = lua.table(True, 3, 100, 130)
ns.UpdateThreat()
check(thr.shown and thr.text.text == L.THREAT_PULLED, "you pulled it")
S.threat = lua.table(G.SECRET, G.SECRET, G.SECRET, G.SECRET)
ns.UpdateThreat()
check(not thr.shown, "hidden threat: nothing")
S.threat = None
S.group = False

# ---------------------------------------------------------------- Power Word: Shield
bar = G.NAMED["PriestGodShield"]
status = next(f for f in G.FRAMES.values() if f.kind == "StatusBar" and G.Same(f.parent, bar))
know(17, 10901)
S.absorb = 0
ns.UpdateShield()
check(not bar.shown, "no shield: no bar")
base = {FORT: (3600, 3600), IF: (600, 600), DS: (3600, 3600), WF: (800, 900)}
auras({**base, PWS: (30, 30)})
cast(17)
S.absorb = 48
G.Fire("UNIT_ABSORB_AMOUNT_CHANGED", "player")
check(bar.shown and list(status.minmax.values()) == [0, 48] and status.value == 48 and bar.text.text == "48"
      and bar.time.text == "30", f"shielded yourself: a full bar with what it absorbs and its 30 s ({bar.text.text}, {bar.time.text}s)")
check(bar.icon.tex == 17, "with its icon")
S.absorb = 20
S.now = S.now + 10
G.Fire("UNIT_ABSORB_AMOUNT_CHANGED", "player")
check(status.value == 20 and bar.text.text == "20" and bar.time.text == "20", "hits taken: 20 left, 20 s")
S.absorb = 0
G.Fire("UNIT_ABSORB_AMOUNT_CHANGED", "player")
check(not bar.shown, "broken: the bar goes")
S.now = S.now + 20
cast(17)
check(not bar.shown, "a shield on someone else changes nothing on you: no bar")

# In combat Forever hides how much it absorbs, and whose the shield is
S.combat, S.secret = True, True
G.Fire("PLAYER_REGEN_DISABLED")
cast(10901)
S.now = S.now + 0.3
S.absorb = G.Hidden(950)
G.Fire("UNIT_ABSORB_AMOUNT_CHANGED", "player")
check(bar.shown and list(status.minmax.values()) == [0, 950] and status.hiddenValue and bar.text.hiddenText
      and bar.text.text == "950" and bar.time.text == "30" and bar.icon.tex == 10901,
      "in combat, the absorb on you changes as you cast it: yours, and the game fills the bar in itself")
S.absorb = G.Hidden(400)
S.now = S.now + 2
G.Fire("UNIT_ABSORB_AMOUNT_CHANGED", "player")
check(status.value == 400 and bar.text.text == "400" and list(status.minmax.values()) == [0, 950], "a hit: it goes down")
S.now = S.now + 1
cast(17)
S.absorb = G.Hidden(300)
G.Fire("UNIT_ABSORB_AMOUNT_CHANGED", "player")
check(list(status.minmax.values()) == [0, 950] and bar.time.text == "27",
      "the tank shielded as a hit lands on you: Weakened Soul keeps a new one off you, so it's the same shield")
S.now = S.now + 28
ns.UpdateShield()
check(not bar.shown, "after its 30 s it goes")
S.now = S.now + 12
S.absorb = G.Hidden(100)
G.Fire("UNIT_ABSORB_AMOUNT_CHANGED", "player")
check(not bar.shown, "a hidden change on you with no shield of yours cast: nothing")
S.combat, S.secret = False, False
G.Fire("PLAYER_REGEN_ENABLED")
S.absorb = 300
G.Fire("UNIT_ABSORB_AMOUNT_CHANGED", "player")
check(bar.shown and list(status.minmax.values()) == [0, 300], "another priest's shield, readable: it shows too")
S.absorb = 350
G.Fire("UNIT_ABSORB_AMOUNT_CHANGED", "player")
check(list(status.minmax.values()) == [0, 350], "a bigger one on top: the bar grows")
db.shield.width, db.shield.height = 250, 20
ns.RefreshAll()
check(bar.width == 250 and bar.height == 20, f"its size is yours to set: {bar.width}x{bar.height}")
bedge = [list(pt.values()) for pt in bar.edge.points.values()]
check(bedge == [["TOPLEFT", -0.5, 0.5], ["BOTTOMRIGHT", 0.5, -0.5]] and list(bar.edge.color.values()) == [0, 0, 0, 1],
      f"like the mana bar: a black edge one screen pixel thin: {bedge}")
check(list(status.barColor.values()) == [0.95, 0.84, 0.5], f"a flat gold fill: {list(status.barColor.values())}")
check(bar.text.font[1] == "Fonts\\ARIALN.TTF" and bar.text.font[2] == 18, f"its thin letters: {list(bar.text.font.values())}")
btag_point = list(bar.tag.point.values())
check(btag_point[0] == "RIGHT" and G.Same(btag_point[1], bar) and btag_point[2:] == ["LEFT", -0.5, 0]
      and bar.tag.width == 20 and bar.tag.shown, "the shield's icon on a square tag against its left end")
db.shield.icon = False
db.shield.color = lua.table(r=1, g=0.5, b=0)
ns.RefreshAll()
check(not bar.tag.shown and list(status.barColor.values()) == [1, 0.5, 0], "the icon can go, and the colour is yours")
db.shield.icon = True
db.shield.color = lua.table(r=0.95, g=0.84, b=0.5)
db.shield.text, db.shield.time = False, False
ns.UpdateShield()
check(bar.text.text == "" and bar.time.text == "", "the number and the seconds can go")
db.shield.text, db.shield.time = True, True
db.shield.enabled = False
ns.UpdateShield()
check(not bar.shown, "and the whole bar")
db.shield.enabled = True
S.absorb = 0
ns.UpdateShield()

# Protection potions, Divine Aegis and Contingency Plan, each in its own colour
def bar_rgb():
    return tuple(round(c, 2) for c in status.barColor.values())


auras(base)
S.absorb = 1800
cast(17543)
G.RunTimers()
check(bar.shown and list(status.minmax.values()) == [0, 1800] and bar.time.text == "120" and bar.icon.tex == 17543
      and bar_rgb() == (1, 0.42, 0.1), f"a Greater Fire Protection Potion: its absorb, its 2 minutes, fire orange ({bar_rgb()})")
S.absorb = 0
G.Fire("UNIT_ABSORB_AMOUNT_CHANGED", "player")
G.Fire("PLAYER_REGEN_DISABLED")
S.combat, S.secret = True, True
S.absorb = G.Hidden(1500)
cast(7245)
G.RunTimers()
check(bar.shown and status.hiddenValue and bar.text.text == "1500" and bar_rgb() == (1, 0.85, 0.35),
      "in combat too, hidden: a Holy Protection Potion, holy gold")
S.combat, S.secret = False, False
G.Fire("PLAYER_REGEN_ENABLED")
S.absorb = 0
G.Fire("UNIT_ABSORB_AMOUNT_CHANGED", "player")
db.shield.potions = False
S.absorb = 900
auras({**base, "Arcane Protection": (120, 120, 17549)})
cast(17549)
G.RunTimers()
check(not bar.shown, "potions turned off: one drunk shows nothing, though the bar finds it on you")
G.Fire("UNIT_ABSORB_AMOUNT_CHANGED", "player")
check(not bar.shown, "nor as its absorb changes")
db.shield.potions = True
S.absorb = 0
G.Fire("UNIT_ABSORB_AMOUNT_CHANGED", "player")
auras({**base, "Divine Aegis": (12, 12, 431624)})
S.absorb = 120
G.Fire("UNIT_ABSORB_AMOUNT_CHANGED", "player")
check(bar.shown and bar.icon.tex == 431624 and bar.time.text == "12" and bar_rgb() == (1, 0.97, 0.82),
      f"Divine Aegis from a critical heal on yourself, known by your buffs: nearly white, its 12 s ({bar_rgb()})")
S.absorb = 0
G.Fire("UNIT_ABSORB_AMOUNT_CHANGED", "player")
auras({**base, "Contingency Plan": (15, 15, 1277464)})
S.absorb = 290
G.Fire("UNIT_ABSORB_AMOUNT_CHANGED", "player")
check(bar.shown and bar.icon.tex == 1277464 and bar.time.text == "15" and bar_rgb() == (0.55, 0.9, 0.8),
      f"a gnome's Contingency Plan: teal, its 15 s ({bar_rgb()})")
S.absorb = 0
G.Fire("UNIT_ABSORB_AMOUNT_CHANGED", "player")
auras(base)
S.now = S.now + 20
cast(17)
S.absorb = 48
G.Fire("UNIT_ABSORB_AMOUNT_CHANGED", "player")
check(bar.shown and bar_rgb() == (0.95, 0.84, 0.5) and bar.icon.tex == 17, "your Power Word: Shield again: its gold")
S.absorb = 0
G.Fire("UNIT_ABSORB_AMOUNT_CHANGED", "player")
check(len(list(ns.SHIELDS.values())) == 15 and {s.key for s in ns.SHIELDS.values()} >= {"barrier", "manaShield", "fireWard", "frostWard", "ward", "sacrifice"},
      "every class's shields, as in the rest of the family")
auras({**base, "Shadow Ward": (30, 30, 6229)})
S.absorb = 400
G.Fire("UNIT_ABSORB_AMOUNT_CHANGED", "player")
check(bar.shown and bar.icon.tex == 6229 and bar_rgb() == (0.62, 0.4, 1), f"any of them found on you shows in its colour: {bar_rgb()}")
S.absorb = 0
G.Fire("UNIT_ABSORB_AMOUNT_CHANGED", "player")
auras(base)

# Weakened Soul: the game shows it itself, at the bar's right end
ws = ns.ShieldState().weak
harmful = [f for f in G.FRAMES.values() if f.kind == "AuraContainer" and f.slot.filter == "HARMFUL"]
check(len(harmful) == 1 and list(harmful[0].slot.options.candidateFilters.includeSpellIDs.keys()) == [6788]
      and harmful[0].unit == "player" and harmful[0].enabled, "an aura container watches your debuffs for Weakened Soul")
wbutton = harmful[0].button
check(wbutton.iconTexture is not None and wbutton.durationCooldown is not None and G.Same(ws.button, wbutton),
      "its button shows the icon with the game's own countdown")
check(ws.point[1] == "LEFT" and G.Same(ws.point[2], bar) and ws.point[3] == "RIGHT" and ws.width == 26,
      f"at the bar's right end, a little taller than it: {ws.width}")
check(G.Same(ws.holder.point[2], ws) and ws.holder.shown and ws.holder.width == 26, "the game's piece follows it")
db.shield.weakened = False
ns.RefreshAll()
check(not ws.holder.shown, "it can be turned off")
S.combat = True
db.shield.weakened = True
ns.RefreshAll()
check(not ws.holder.shown, "in combat it can't be touched: it waits")
S.combat = False
G.Fire("PLAYER_REGEN_ENABLED")
check(ws.holder.shown, "and comes back after the fight")

# ---------------------------------------------------------------- The five-second rule
mana = G.NAMED["PriestGodMana"]


def later(seconds):
    S.now = S.now + seconds
    ns.UpdateMana()


def mana_to(value):
    S.mana = value
    G.Fire("UNIT_POWER_UPDATE", "player", "MANA")


def bar_color():
    return tuple(round(c, 2) for c in mana.barColor.values())


ns.UpdateMana()
check(not mana.shown, "full mana: no bar")
S.manaMax = 2000
S.mana = 900
cast(585)
G.Fire("UNIT_POWER_UPDATE", "player", "MANA")
check(not mana.shown, "out of combat it stays out of the way")
G.Fire("PLAYER_REGEN_DISABLED")
check(mana.shown, "in a fight it shows")
G.Fire("PLAYER_REGEN_ENABLED")
db.mana.onlyCombat = False
ns.UpdateMana()
check(mana.shown and bar_color() == (0.45, 0.5, 0.62) and mana.value == 1 and mana.text.text == "5.0",
      f"a Smite: grey, five seconds to wait ({mana.value}, {mana.text.text})")
check(mana.label.text == "MP5" and mana.tag.shown, "MP5 beside it")
later(2)
check(abs(mana.value - 0.6) < 1e-9 and mana.text.text == "3.0", f"two seconds on: three to go ({mana.text.text})")
cast(5019)
check(mana.text.text == "3.0", "a wand shot costs no mana: it doesn't start them again")
cast(8092)
check(mana.text.text == "5.0", "a Mind Blast does")
later(5)
check(bar_color() == (0.38, 0.56, 0.7) and mana.value == 1 and mana.text.text == "", f"after them: blue, the mana comes back ({bar_color()})")
mana_to(915)
check(mana.value == 0 and mana.text.text == "+15", f"a tick: what it gave, and the bar starts again ({mana.text.text})")
later(1)
check(abs(mana.value - 0.5) < 1e-9, "filling up to the next one, two seconds on")
mana_to(2000)
check(not mana.shown, "full again: the bar goes")
S.combat, S.secretMana = True, True
G.Fire("PLAYER_REGEN_DISABLED")
S.mana = 1500
cast(585)
G.Fire("UNIT_POWER_UPDATE", "player", "MANA")
check(mana.shown and mana.hiddenAlpha and mana.alpha == 1 and mana.text.text == "5.0", "hidden mana: the wait still shows")
S.mana = 2000
later(6)
check(mana.hiddenAlpha and mana.alpha == 0, "and at full mana the game makes it see-through")
S.combat, S.secretMana = False, False
G.Fire("PLAYER_REGEN_ENABLED")
mback = [t for t in G.FRAMES.values()]  # (the frames list only grows)
db.mana.onlyCombat = True
S.manaMax = 1000
mana_to(1000)

# ---------------------------------------------------------------- Moving the displays
ns.SetUnlocked(True)
check(len(icons()) == 3 and food.shown and rng.shown and thr.shown and bar.shown and mana.shown,
      "unlocked: samples of everything to drag")
check(icons()[2] == (14752, False, "1:35") and offsets() == [-50, 0, 50], f"two missing and one running out, centred: {icons()}")
check(ws.sample.shown, "Weakened Soul's place too")
check(extras() == [(L.FOOD_MISSING, None)], f"the food sample: {extras()}")
check(casters() == [], "the cast buttons stay out of the way")
check(all(f.mover.shown for f in ns.movers.values()), "each with its handle")
ns.SetUnlocked(False)
check(icons() == [] and not thr.shown and not bar.shown and not mana.shown and not ws.sample.shown, "locked: back to what's real")
S.combat = True
out = slash("unlock")
check(not ns.unlocked and out[0] == L.PREFIX + L.NOT_IN_COMBAT, "not in combat")
S.combat = False

# ---------------------------------------------------------------- Options
win, pages = ns.OptionsWindow()
page = {p.key: p for p in pages.values()}
check(set(page.keys()) == {"buffs", "range", "procs", "combat", "wand", "threat"}, f"pages: {list(page.keys())}")
ns.ShowOptionsPage("buffs")
controls = {c.setting: c for c in page["buffs"].controls.values()}
fort_switch = controls[L.OPT_BUFF_OR % (FORT, PRAYER)]
fort_switch.checked = False
fort_switch.scripts.OnClick(fort_switch)
check(not db.buffs.fortitude, "the Fortitude switch works")
fort_switch.checked = True
fort_switch.scripts.OnClick(fort_switch)
check(controls[L.OPT_BUFF_OR % (DS, "Prayer of Spirit")] is not None and controls[IF] is not None
      and controls[L.OPT_SHADOW % (SP, "Prayer of Shadow Protection")] is not None
      and controls[L.OPT_RACIAL % ("Touch of Weakness", "Shadowguard")] is not None
      and controls[L.OPT_SHADOWFORM % "Shadowform"] is not None, "and the other buffs, your race's and Shadowform")
gather_switch = controls[L.OPT_GATHER % ("Find Herbs", "Find Minerals")]
gather_switch.checked = False
gather_switch.scripts.OnClick(gather_switch)
check(not db.gather.enabled, "the gathering tracking switch works")
gather_switch.checked = True
gather_switch.scripts.OnClick(gather_switch)
check(controls[L.OPT_SHIELD % PWS] is not None and controls[L.OPT_WEAKENED % "Weakened Soul"] is not None
      and controls[L.OPT_SHIELD_COLOR % PWS] is not None and controls[L.OPT_SHIELD_COLOR % "Divine Aegis"] is not None
      and controls[L.OPT_SHIELD_COLOR % "Contingency Plan"] is not None and controls[L.OPT_SHIELD_POTIONS] is not None,
      "the shield's options: a colour for each, and the potions")
ticks = controls[L.OPT_MANA_TICKS]
ticks.checked = False
ticks.scripts.OnClick(ticks)
check(not db.mana.ticks and controls[L.OPT_MANA] is not None, "the mana bar's options are there and work")
ticks.checked = True
ticks.scripts.OnClick(ticks)
regen = controls[L.OPT_MANA_REGEN_COLOR]
regen.scripts.OnClick(regen)
G.COLOR_INFO.swatchFunc()
check(tuple(db.mana.colors.regen[k] for k in "rgb") == (0, 0, 1), "its colours are yours to pick")
G.COLOR_INFO.cancelFunc()
check(tuple(round(db.mana.colors.regen[k], 2) for k in "rgb") == (0.38, 0.56, 0.7), "or to put back")
check(controls[L.OPT_RESPEC] is not None and controls[L.OPT_FOOD_ON] is not None, "the trainer and the food")
ns.ShowOptionsPage("range")
rcontrols = {c.setting: c for c in page["range"].controls.values()}
spell = rcontrols[L.OPT_RANGE_SPELL]
spell.scripts.OnClick(spell)
check(db.range.spell == "smite" and spell.text == "Smite", f"range spell: {spell.text}")
db.range.spell = "auto"
check(all(L.RANGE[s] in rcontrols for s in ("melee", "nova", "ranged", "far", "out")), "a preview sample for each state")
ns.ShowOptionsPage("threat")
check(any(c.setting == L.OPT_THREAT for c in page["threat"].controls.values()), "the aggro page")
win.Hide(win)

# ---------------------------------------------------------------- Procs: small animations, each with its talent
MEDIA = "Interface\\AddOns\\PriestGod\\media\\"
KEYS = ("spirit", "dark", "focus", "focused", "infusion")


def boxes(key):
    return [f for f in G.FRAMES.values() if f.kind == "AuraContainer" and f.slot.key == "PriestGodProc" + key]


def watched(b):
    return sorted(b.slot.options.candidateFilters.includeSpellIDs.keys())


def st(key):
    return ns.ProcsState(key)


def files(art):
    return [e[1].tex for e in art.tinted.values()]


def spots(art):
    """where each piece goes: (x, y) from the middle"""
    return {(e[1].points[1][4], e[1].points[1][5]) for e in art.placed.values()}


check((db.procs.size, db.procs.alpha, db.procs.calm) == (40, 60, 20), "small and faint by default, as HunterGod's: 40%, 60%, 20%")
check([len(boxes(k)) for k in KEYS] == [0, 0, 0, 0, 1],
      "no talents yet: only Power Infusion is watched (another priest can give it to you)")
out = slash("procs")
check(len(out) == 5 and out[0] == L.PREFIX + L.PROCS_NO_TALENT % TAP and "10060" in out[4],
      f"/priestgod procs says which your talents don't give: {out}")
S.now = S.now + 10
G.RunTimers()
know(15270, 1326159, 14751, 14531)
check([len(boxes(k)) for k in KEYS] == [1, 1, 1, 1, 1], "talents learned: one aura container for each")
tap, dark, foc, fcast, inf = (st(k) for k in KEYS)
check(tap.container.slot.filter == "HELPFUL" and tap.container.unit == "player" and tap.container.enabled, "they watch your buffs")
check([watched(s.container) for s in (tap, dark, foc, fcast, inf)] == [[15271], [1326168], [14751], [27828], [10060]],
      "the buffs the procs leave on you, not the talents")
anims = [(len(s.container.button.shownAnims), len(s.container.button.assignedAnims), s.dressed.ready) for s in (tap, dark, foc, fcast, inf)]
check(anims == [(3, 3, True), (3, 3, True), (2, 3, True), (2, 3, True), (1, 2, True)],
      f"each gets its calm loops and its burst for when it comes: {anims}")
check(files(tap.dressed).count(MEDIA + "light_core") == 4 and files(dark.dressed).count(MEDIA + "light_core") == 4,
      "Spirit Tap and Dark Inspiration: columns of light")
check(files(foc.dressed).count(MEDIA + "halo_core") == 2 and files(fcast.dressed).count(MEDIA + "halo_core") == 2,
      "Inner Focus and Focused Casting: a ring of light")
check(set(files(inf.dressed)) == {MEDIA + "proc_spot"}, "Power Infusion: a glow")
check({abs(x) for x, y in spots(tap.dressed)} == {150} and {abs(x) for x, y in spots(dark.dressed)} == {68},
      f"Spirit Tap's columns out at the sides, Dark Inspiration's closer in: {spots(dark.dressed)}")
check(spots(foc.dressed) == {(0, 150)} and spots(fcast.dressed) == {(0, -150)} and spots(inf.dressed) == {(0, 10)},
      "the halo over your head, the ring at your feet, the glow around you")
alphas = [(s.dressed.strike.alpha, s.dressed.calm.alpha) for s in (tap, dark)]
check(alphas[0] == (0.6, 0.2) and abs(alphas[1][0] - 0.36) < 1e-9 and abs(alphas[1][1] - 0.12) < 1e-9,
      f"the burst at 60%, the calm at 20%; Dark Inspiration fainter still: {alphas}")
timer = tap.container.button.durationText
rules = timer and timer.options and timer.options.textFormatter.rules
check(timer is not None and G.Same(timer.text, tap.dressed.timer) and rules[2].format == "%d" and rules[2].rounding == 2,
      "the seconds: the game writes them, whole and rounded up")
tpoint = list(tap.dressed.timer.points[1].values())
fpoint = list(fcast.dressed.timer.points[1].values())
ipoint = list(inf.dressed.timer.points[1].values())
check(tpoint[0] == "TOP" and tpoint[3:] == [0, -205] and fpoint[0] == "CENTER" and fpoint[3:] == [0, -150]
      and fcast.dressed.timer.font[2] == 17 and ipoint[3:] == [0, 202],
      f"Spirit Tap's under it, Focused Casting's in its ring, smaller, Power Infusion's over your head: {tpoint[3:]}, {fpoint[3:]}, {ipoint[3:]}")
check(dark.dressed.timer is None and foc.dressed.timer is None and foc.container.button.durationText is None,
      "Dark Inspiration (faint) and Inner Focus (no end) without seconds")
colors = [tuple(round(c, 2) for c in s.dressed.tinted[1][1].color.values()) for s in (tap, dark, foc, fcast, inf)]
check(colors == [(1, 0.8, 0.38), (0.66, 0.42, 1), (0.6, 0.85, 1), (1, 0.93, 0.7), (1, 0.7, 0.3)],
      f"each its colour: gold, violet, pale blue, white gold, warm gold: {colors}")
place = tap.place
check(place.point[1] == "CENTER" and G.Same(place.point[2], G.UIParent) and place.point[5] == -20
      and G.Same(tap.holder.point[2], place) and tap.holder.scale == 0.4, "around you: a bit under the middle, at 40%")
check(not tap.spot.shown, "the samples are hidden")

auras({**base, TAP: (10, 15, 999001)})
new = st("spirit").container
check(not G.Same(new, tap.container) and 999001 in watched(new) and not tap.container.enabled and not tap.holder.shown,
      f"a Spirit Tap with another number: a new container watches it too, the old one is off: {watched(new)}")
check(db.procs.learned[999001] == "spirit", "and it's remembered")
auras({**base, TAP: (0, 0, 999009)})
check(db.procs.ignored[999009] and 999009 not in watched(st("spirit").container), "a Spirit Tap that never ends is a passive: left out")
auras({**base, FOCUS: (0, 0, 14751)})
check(not db.procs.ignored[14751] and G.Same(st("focus").container, foc.container),
      "Inner Focus never ends on its own: that's how it is, not a passive")
auras({**base, FOCUS: (0, 0, 999005)})
check(db.procs.learned[999005] == "focus" and 999005 in watched(st("focus").container), "another Inner Focus number joins its list")
built = len(boxes("spirit"))
S.combat = True
auras({**base, TAP: (10, 15, 999002)})
check(len(boxes("spirit")) == built, "in combat it waits")
S.combat = False
G.Fire("PLAYER_REGEN_ENABLED")
check(len(boxes("spirit")) == built + 1 and 999002 in watched(st("spirit").container), "and builds it when the fight is over")
S.secret = True
auras({**base, TAP: (10, 15, 999003)})
check(not db.procs.learned[999003], "with your buffs hidden it learns nothing")
S.secret = False
auras(base)

out = slash("luz" if es else "procs")
tap, dark, foc, fcast, inf = (st(k) for k in KEYS)
spot, sample = tap.spot, tap.sample
check(spot.shown and all(s.sampleFrame.shown for s in (tap, dark, foc, fcast, inf))
      and all(g.playing for g in sample.shown.values()) and sample.assigned[1].playing, "trying them shows every sample, playing")
check(len(out) == 5 and "15271, 999001, 999002" in out[0] and "14751, 999005" in out[2], f"and says what each watches: {out}")
spot.scripts.OnUpdate(spot, 0.1)
first, ffirst = sample.timer.text, fcast.sample.timer.text
S.now = S.now + 3
spot.scripts.OnUpdate(spot, 0.1)
check(first == "15" and sample.timer.text == "12" and ffirst == "6" and fcast.sample.timer.text == "3",
      f"the samples count down as the buffs would: {first}, {sample.timer.text}; {ffirst}, {fcast.sample.timer.text}")
S.now = S.now + 5
G.RunTimers()
check(not spot.shown and not sample.shown[1].playing, "a few seconds later they're gone")

db.positions.procs = lua.table("CENTER", "CENTER", 100, 40)
ns.ToggleOptions("procs")
pcontrols = {c.setting: c for c in page["procs"].controls.values()}
size = pcontrols[L.OPT_PROCS_SIZE]
size.scripts.OnValueChanged(size, 200)
holder = tap.holder
check(db.procs.size == 200 and holder.scale == 2 and spot.scale == 2 and place.width == 820, f"size: twice as big ({place.width})")
check(place.point[4] == 100 and place.point[5] == 40, "in the same place")
check(spot.shown, "changing it shows the samples a moment")
size.scripts.OnValueChanged(size, 40)
x, y = pcontrols[L.OPT_PROCS_X], pcontrols[L.OPT_PROCS_Y]
x.scripts.OnValueChanged(x, -120)
y.scripts.OnValueChanged(y, -60)
check(tuple(db.positions.procs.values()) == ("CENTER", "CENTER", -120, -60) and place.point[4] == -120, "left, right, up and down")
gap = pcontrols[L.OPT_PROCS_GAP]
gap.scripts.OnValueChanged(gap, 200)
check({abs(x) for x, y in spots(tap.dressed)} == {200} and {abs(x) for x, y in spots(dark.dressed)} == {90},
      "the space between the sides, for both kinds of columns")
calm = pcontrols[L.OPT_PROCS_CALM]
calm.scripts.OnValueChanged(calm, 15)
check(tap.dressed.calm.alpha == 0.15 and foc.dressed.calm.alpha == 0.15 and sample.calm.alpha == 0.15, "the calm's strength")
S.combat = True
gap.scripts.OnValueChanged(gap, 260)
check({abs(x) for x, y in spots(tap.dressed)} == {200} and {abs(x) for x, y in spots(sample)} == {260},
      "in a fight the game's drawing can't be touched, the sample can")
S.combat = False
G.Fire("PLAYER_REGEN_ENABLED")
check({abs(x) for x, y in spots(tap.dressed)} == {260}, "the fight over, it's fitted")
switch = pcontrols[L.OPT_PROC % TAP]
switch.checked = False
switch.scripts.OnClick(switch)
check(not db.procs.spirit.enabled and not tap.holder.shown and foc.holder.shown, "Spirit Tap switched off: only its light goes")
switch.checked = True
switch.scripts.OnClick(switch)
check(tap.holder.shown, "and on again")
colors_rows = [c for c in page["procs"].controls.values() if c.setting == L.OPT_PROC_COLOR]
check(len(colors_rows) == 5, "a colour for each")
colors_rows[2].scripts.OnClick(colors_rows[2])
G.COLOR_INFO.swatchFunc()
check(tuple(foc.dressed.tinted[2][1].color.values()) == (0, 0, 1) and tuple(tap.dressed.tinted[2][1].color.values())[0] == 1,
      "each its own colour")
G.COLOR_INFO.cancelFunc()
tries = [c for c in page["procs"].controls.values() if c.setting == L.OPT_PROCS_TEST]
S.now = S.now + 10
G.RunTimers()
tries[3].scripts.OnClick(tries[3])
check(fcast.sampleFrame.shown and not tap.sampleFrame.shown and not foc.sampleFrame.shown, "each tried on its own")
timer_on = pcontrols[L.OPT_PROCS_TIMER]
timer_on.checked = False
timer_on.scripts.OnClick(timer_on)
check(not tap.dressed.timer.shown and not sample.timer.shown and not fcast.dressed.timer.shown, "the seconds can go")
timer_on.checked = True
timer_on.scripts.OnClick(timer_on)
win.Hide(win)
S.now = S.now + 10
G.RunTimers()
know(1326159, 14531, on=False)
ns.SetUnlocked(True)
check(spot.shown and tap.sampleFrame.shown and foc.sampleFrame.shown and inf.sampleFrame.shown
      and not dark.sampleFrame.shown and not fcast.sampleFrame.shown,
      "moving the displays shows the samples to drag, only the ones your talents give")
ns.SetUnlocked(False)
check(not spot.shown and not dark.holder.shown and not fcast.holder.shown and tap.holder.shown,
      "locked: hidden again; the talents you dropped, switched off")
know(1326159, 14531)
check(dark.holder.shown and fcast.holder.shown, "learned again: back on")
db.positions.procs = lua.table("BOTTOMLEFT", "BOTTOMLEFT", 700, 420)
place.GetCenter = lua.eval("function() return 700, 420 end")
G.UIParent.GetCenter = lua.eval("function() return 600, 400 end")
place.mover.hooks.OnDragStop()
check(tuple(db.positions.procs.values()) == ("CENTER", "CENTER", 100, 20), "dragged: kept as an offset from the middle")
row.GetCenter = lua.eval("function() return 610, 590 end")
row.mover.hooks.OnDragStop()
check(tuple(db.positions.reminders.values()) == ("CENTER", "CENTER", 10, 190), "the reminders dragged: kept by their centre")

# ---------------------------------------------------------------- The wand's swing timer
wand = G.NAMED["PriestGodWand"]


def wand_rgb():
    return tuple(round(c, 3) for c in wand.fill.color.values())[:3]


S.now = S.now + 30
G.RunTimers()
ns.UpdateWand()
check(not wand.shown, "no shots: no wand bar")
S.wand, S.wandSpeed = 5240, 1.5
G.Fire("PLAYER_EQUIPMENT_CHANGED")
check(wand.tag.tex == 52400 and wand.width == 197 and wand.height == 14, f"your wand's icon on a tag at its left: {wand.width}")
G.Fire("PLAYER_SWING", 1.5, 2)
check(wand.shown and wand.time.text == "1.5" and wand_rgb() == (0.45, 0.369, 0.18) and wand.flash.alpha == 0.55,
      f"a shot: the bar starts dim, with its seconds and a flash ({wand_rgb()}, {wand.time.text})")
S.now = S.now + 0.6
ns.UpdateWand()
check(wand.time.text == "0.9" and wand_rgb() == (0.538, 0.441, 0.215) and wand.flash.alpha == 0,
      f"as the next shot nears it lights up ({wand_rgb()}, {wand.time.text})")
S.now = S.now + 0.9
ns.UpdateWand()
check(wand_rgb() == (1, 0.82, 0.4) and wand.time.text == "", f"at the shot: full, in the priest's gold ({wand_rgb()})")
G.Fire("PLAYER_SWING", 2.6, 0)
G.Fire("PLAYER_SWING", G.SECRET, 2)
check(wand.time.text == "", "a melee swing or a hidden one is left alone")
G.Fire("PLAYER_SWING_RANGE_UPDATE", 2, False, True)
check(wand_rgb() == (0.5, 0.5, 0.48) and wand.alpha == 0.55, f"target out of reach: grey and faint ({wand_rgb()})")
G.Fire("PLAYER_SWING_RANGE_UPDATE", 2, True, True)
check(wand_rgb() == (1, 0.82, 0.4) and wand.alpha == 1, "back in reach")
S.now = S.now + 2.1
ns.UpdateWand()
check(not wand.shown, "no more shots: gone a couple of seconds later")

# Without PLAYER_SWING for the wand: the repeat and each Shoot cast
G.Fire("START_AUTOREPEAT_SPELL")
check(wand.shown and wand.time.text == "1.5" and ns.WandState().shooting, "Shoot starts repeating: the bar shows, at the wand's speed")
S.now = S.now + 1.5
cast(5019)
check(wand.time.text == "1.5", "each Shoot cast is a shot")
S.now = S.now + 0.1
G.Fire("PLAYER_SWING", 1.5, 2)
S.now = S.now + 0.1
cast(5019)
ns.UpdateWand()
check(wand.time.text == "1.4", f"a Shoot cast right after PLAYER_SWING is the same shot: {wand.time.text}")
S.now = S.now + 10
ns.UpdateWand()
check(wand.shown, "still shooting: it stays")
G.Fire("STOP_AUTOREPEAT_SPELL")
check(not wand.shown, "stopped, its shot long done: gone")
S.wand = None
G.Fire("PLAYER_EQUIPMENT_CHANGED")
cast(5019)
check(not wand.shown, "no wand in your hands: a Shoot isn't a wand shot")
S.wand = 5240
G.Fire("PLAYER_EQUIPMENT_CHANGED")
db.wand.enabled = False
G.Fire("PLAYER_SWING", 1.5, 2)
check(not wand.shown, "it can be turned off")
db.wand.enabled = True
S.now = S.now + 10
ns.UpdateWand()
out = slash("varita" if es else "wand")
check(wand.shown, "/priestgod wand shows it shooting")
S.now = S.now + 7
G.RunTimers()
check(not wand.shown, "and it goes")
ns.SetUnlocked(True)
check(wand.shown and wand.mover.shown, "moving the displays: a sample to drag")
ns.SetUnlocked(False)
check(not wand.shown, "locked: hidden again")
check(db.positions.wand is None and wand.point[1] == "CENTER" and wand.point[5] == -160, "under your character until you move it")
ns.ToggleOptions("wand")
wcontrols = {c.setting: c for c in page["wand"].controls.values()}
wwidth = wcontrols[L.OPT_WAND_WIDTH]
wwidth.scripts.OnValueChanged(wwidth, 240)
check(db.wand.width == 240 and wand.width == 257 and wand.shown, "its width is yours, and it shows as you change it")
wicon = wcontrols[L.OPT_WAND_ICON]
wicon.checked = False
wicon.scripts.OnClick(wicon)
check(not wand.tag.shown and wand.width == 240, "the icon can go")
wicon.checked = True
wicon.scripts.OnClick(wicon)
check(wcontrols[L.OPT_WAND % "Shoot"] is not None and wcontrols[L.OPT_WAND_COLOR] is not None
      and wcontrols[L.OPT_WAND_TIME] is not None, "its switch, colour and seconds")
win.Hide(win)
S.now = S.now + 7
G.RunTimers()

# ---------------------------------------------------------------- Cooldowns back: a pulse in the middle
cst = ns.CooldownsState("scream")
pulse_place, part, poller = cst.place, cst.art, cst.poller
check(cst.spell is None and not pulse_place.shown, "Psychic Scream not learned: nothing to watch")
check(ns.CooldownsState("innerFocus").spell == 14751, "Inner Focus, a talent you have: watched")
check(ns.CooldownsState("fade").spell is None and not db.cooldowns.spells.fade, "Fade not learned, and off by default (back every 30 s)")
know(8122)
check(ns.CooldownsState("scream").spell == 8122, "Psychic Scream learned: watched")


def cooldown(spell, **kw):
    G.COOLDOWNS[spell] = lua.table(**kw)


def poll(seconds=0.2):
    poller.scripts.OnUpdate(poller, seconds)


def pulse_frame(t):
    S.now = S.now + t
    pulse_place.scripts.OnUpdate(pulse_place, t)


for sp in (8122, 14751):
    cooldown(sp, isActive=False, duration=0, isOnGCD=False)
G.Fire("SPELL_UPDATE_COOLDOWN")
check(not poller.shown and not pulse_place.shown, "both ready from the start: no pulse, nothing polled")
cast(8122)
cooldown(8122, isActive=True, duration=30, isOnGCD=False)
G.Fire("SPELL_UPDATE_COOLDOWN")
check(poller.shown and ns.CooldownsState("scream").own, "Psychic Scream cast: its cooldown is watched")
S.now = S.now + 10
poll()
check(not pulse_place.shown, "still cooling down: nothing")
S.now = S.now + 20
cooldown(8122, isActive=False, duration=0, isOnGCD=False)
poll()
check(pulse_place.shown and part.icon.tex == 8122 and part.box.alpha == 0, "ready again: Psychic Scream's icon comes up")
pulse_frame(0.2)
check(abs(part.box.alpha - 0.9) < 1e-9 and part.box.width == 80, f"held at its size and strength: {part.box.alpha}, {part.box.width}")
pulse_frame(1)
check(not pulse_place.shown, "gone in under a second")
# The global cooldown of another spell is not Psychic Scream coming back
cooldown(8122, isActive=True, duration=1.5, isOnGCD=True)
G.Fire("SPELL_UPDATE_COOLDOWN")
S.now = S.now + 1.5
cooldown(8122, isActive=False, duration=0, isOnGCD=False)
poll()
check(not pulse_place.shown, "a global cooldown ending: no pulse")
# In combat the times are hidden, but not whether it's cooling down
S.combat = True
cooldown(8122, isActive=True, duration=G.SECRET, isOnGCD=G.SECRET, secretZero=True)
G.Fire("SPELL_UPDATE_COOLDOWN")
for _ in range(20):
    S.now = S.now + 1.5
    poll()
cooldown(8122, isActive=False, duration=G.SECRET, isOnGCD=G.SECRET, secretZero=True)
poll()
check(pulse_place.shown and part.icon.tex == 8122, "in combat, back after 30 s: longer than any global cooldown, so it was its own")
pulse_frame(2)
# In combat, instant spells one after another: the global cooldown never stops, and the game
# won't say whose cooldown it is (its timer may even count the global one)
def gcd(active):
    G.COOLDOWNS[61304] = lua.table(isActive=active, duration=G.SECRET, startTime=G.SECRET)


def hidden_cd():
    cooldown(8122, isActive=True, duration=G.SECRET, startTime=G.SECRET, isOnGCD=G.SECRET)


for _ in range(5):
    gcd(True)
    hidden_cd()
    G.Fire("SPELL_UPDATE_COOLDOWN")
    for _ in range(7):
        S.now = S.now + 0.2
        poll()
gcd(False)
cooldown(8122, isActive=False, duration=G.SECRET, startTime=G.SECRET, isOnGCD=G.SECRET)
poll()
check(not pulse_place.shown, "in combat, five global cooldowns in a row: no pulse")
# Psychic Scream cast in a fight, unseen: once the global cooldown is over it still cools down, so it's its own
G.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "cast", G.SECRET)
gcd(True)
hidden_cd()
G.Fire("SPELL_UPDATE_COOLDOWN")
S.now = S.now + 1.5
gcd(False)
poll()
for _ in range(19):
    gcd(_ % 2 == 0)
    S.now = S.now + 1.5
    poll()
cooldown(8122, isActive=False, duration=G.SECRET, startTime=G.SECRET, isOnGCD=G.SECRET)
gcd(True)
poll()
check(pulse_place.shown and part.icon.tex == 8122, "in combat, Psychic Scream back after 30 s, even under other global cooldowns: pulse")
pulse_frame(2)
G.COOLDOWNS[61304] = None
# A mob silences you: every spell shows cooling down for 4 s, and none of them was
S.LOC = 1
for _ in range(20):
    hidden_cd()
    S.now = S.now + 0.2
    poll()
S.LOC = 0
cooldown(8122, isActive=False, duration=G.SECRET, startTime=G.SECRET, isOnGCD=G.SECRET)
poll()
check(not pulse_place.shown, "a silence ending: no pulse")
S.LOC = 1
cooldown(8122, isActive=True, duration=4, startTime=S.now, isOnGCD=False)
G.Fire("SPELL_UPDATE_COOLDOWN")
for _ in range(20):
    S.now = S.now + 0.2
    poll()
S.LOC = 0  # the game says it's over a moment before the spells
S.now = S.now + 0.2
poll()
cooldown(8122, isActive=False, duration=0, startTime=0, isOnGCD=False)
S.now = S.now + 0.1
poll()
check(not pulse_place.shown, "a silence ending, its time showing: no pulse")
# Psychic Scream already cooling down when the silence comes: it still pulses when it's back
cast(8122)
cooldown(8122, isActive=True, duration=30, startTime=S.now, isOnGCD=False)
G.Fire("SPELL_UPDATE_COOLDOWN")
S.LOC = 1
S.now = S.now + 4
poll()
S.LOC = 0
S.now = S.now + 26
cooldown(8122, isActive=False, duration=0, startTime=0, isOnGCD=False)
poll()
check(pulse_place.shown and part.icon.tex == 8122, "cooling down already when the silence came: it pulses when it's back")
pulse_frame(2)
# Shooting the wand: each shot shows the spells cooling down, its time hidden, the global one not running
G.Fire("START_AUTOREPEAT_SPELL")
for _ in range(10):
    cooldown(8122, isActive=True, duration=G.SECRET, startTime=G.SECRET, isOnGCD=G.SECRET)
    G.Fire("SPELL_UPDATE_COOLDOWN")
    for _ in range(8):
        S.now = S.now + 0.2
        poll()
check(not pulse_place.shown, "shooting the wand: no pulse while it shoots")
G.Fire("STOP_AUTOREPEAT_SPELL")
for _ in range(8):
    S.now = S.now + 0.2
    poll()
cooldown(8122, isActive=False, duration=G.SECRET, startTime=G.SECRET, isOnGCD=G.SECRET)
poll()
check(not pulse_place.shown, "the wand stopped, its last shot over: no pulse")
S.now = S.now + 3
# In combat, with Psychic Scream, Fear Ward and Shadow Word: Pain known: the global cooldown shows
# all three cooling down, and the game may not say a thing about it (no 61304, every time hidden).
# Inner Focus, ready all along, doesn't count: it doesn't wait for the global cooldown
know(6346)
G.COOLDOWNS[61304] = None
SHARED = (8122, 6346, 589)


def all_cooling(active, only=SHARED):
    for i in only:
        cooldown(i, isActive=active, duration=G.SECRET, startTime=G.SECRET, isOnGCD=G.SECRET)


def four_gcds():
    for _ in range(4):
        all_cooling(True)
        G.Fire("SPELL_UPDATE_COOLDOWN")
        for _ in range(7):
            S.now = S.now + 0.2
            poll()
    all_cooling(False)
    G.Fire("SPELL_UPDATE_COOLDOWN")


four_gcds()
check(not pulse_place.shown, "in combat, four global cooldowns in a row, the game saying nothing of them: no pulse")
# The global one never running, as the game says: still all three at once, so not theirs
G.COOLDOWNS[61304] = lua.table(isActive=False, duration=0, startTime=0)
four_gcds()
check(not pulse_place.shown, "the game says the global cooldown isn't running, and all three cool down together: no pulse")
G.COOLDOWNS[61304] = None
# Psychic Scream cast in the fight, unseen: once Fear Ward and Shadow Word: Pain are ready it still cools down
G.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "cast", G.SECRET)
all_cooling(True)
G.Fire("SPELL_UPDATE_COOLDOWN")
S.now = S.now + 1.5
all_cooling(False, (6346, 589))
poll()
check(ns.CooldownsState("scream").own, "Psychic Scream cooling down with the others ready: its own")
for _ in range(10):
    S.now = S.now + 1
    poll()
all_cooling(False, (8122,))
poll()
check(pulse_place.shown and part.icon.tex == 8122, "Psychic Scream back: its pulse")
pulse_frame(2)
for i in (6346, 589):
    G.COOLDOWNS[i] = None
know(6346, on=False)
S.combat = False
# Two back at once: one after the other
for sp in (8122, 14751):
    cast(sp)
    cooldown(sp, isActive=True, duration=30, isOnGCD=False)
G.Fire("SPELL_UPDATE_COOLDOWN")
S.now = S.now + 30
for sp in (8122, 14751):
    cooldown(sp, isActive=False, duration=0, isOnGCD=False)
poll()
check(pulse_place.shown and part.icon.tex == 8122 and list(cst.queue.values()) == [14751], "two back at once: the first now, the other queued")
pulse_frame(1)
pulse_frame(0.01)
check(pulse_place.shown and part.icon.tex == 14751, "then the other")
pulse_frame(1)
pulse_frame(0.01)
check(not pulse_place.shown, "and done")
db.cooldowns.spells.scream = False
cast(8122)
cooldown(8122, isActive=True, duration=30, isOnGCD=False)
G.Fire("SPELL_UPDATE_COOLDOWN")
S.now = S.now + 30
cooldown(8122, isActive=False, duration=0, isOnGCD=False)
poll()
check(not pulse_place.shown, "its switch off: no pulse for it")
db.cooldowns.spells.scream = True
out = slash("cd")
check(pulse_place.shown, "/priestgod cooldowns shows one")
pulse_frame(2)

# ---------------------------------------------------------------- Your effects on your target
def dot(key):
    return ns.DotsState(key)


dplace = dot("pain").place
check(dot("pain").container is not None and dot("weakened").container is not None and dot("plague").container is None,
      "your Shadow Word: Pain and Weakened Soul (you know Power Word: Shield): watched; Devouring Plague not learned yet")
pc = dot("pain").container
check(pc.slot.filter == "HARMFUL|PLAYER" and pc.unit == "target" and pc.enabled
      and 589 in list(pc.slot.options.candidateFilters.includeSpellIDs.keys())
      and 10894 in list(pc.slot.options.candidateFilters.includeSpellIDs.keys()),
      "on your target, only yours, every rank")
pb = pc.button
pd = dot("pain").dressed
check(G.Same(pb.iconTexture, pd.icon) and G.Same(pb.durationText.text, pd.timer) and pb.durationText.options.textFormatter.rules[2].format == "%d",
      "the game puts the aura's icon and writes its seconds")
epts = [list(pt.values()) for pt in pd.edge.points.values()]
check(list(pd.edge.color.values()) == [0, 0, 0, 1] and epts[0][0] == "TOPLEFT" and epts[0][2:] == [-0.5, 0.5],
      f"a thin black edge one screen pixel wide: {epts}")
know(2944)
check(dot("plague").container is not None, "Devouring Plague learned (every priest's in Forever): watched too")
xs = [dot(k).box.point[4] for k in ("pain", "plague", "weakened")]
check(xs == [-32, 0, 32] and dplace.width == 96, f"side by side, centred: {xs}")
know(15257)
check(dot("weaving").container is not None and dot("weaving").container.button.countText is not None,
      "Shadow Weaving's talent: its stacks too")
G.Fire("PLAYER_TARGET_CHANGED")
check(pc.updates and pc.updates >= 1, "a new target: read again")
S.combat = True
know(9484)
check(dot("shackle").container is None, "learned in a fight: it waits")
S.combat = False
G.Fire("PLAYER_REGEN_ENABLED")
check(dot("shackle").container is not None, "and comes after it")
db.dots.spells.plague = False
ns.RefreshAll()
check(not dot("plague").box.shown and dot("pain").box.point[4] == -48, "one turned off: gone, the rest close up")
db.dots.spells.plague = True
db.dots.enabled = False
ns.RefreshAll()
check(not dot("pain").box.shown and not dot("weaving").box.shown, "all of them can go")
db.dots.enabled = True
ns.RefreshAll()
out = slash("objetivo" if es else "dots")
dsample = dot("pain").sample
check(dsample.shown and dsample.icons[1].frame.shown and dsample.icons[1].timer.text == "18", "/priestgod dots shows a sample")
S.now = S.now + 7
G.RunTimers()
check(not dsample.shown, "and it goes")
know(9484, on=False)

# ---------------------------------------------------------------- Silence ready
ist = ns.InterruptState()
ialert = ist.frame
check(ist.spell is None, "Silence not learned: nothing")
S.target = lua.table(hostile=True)
G.CASTING = lua.table("Fireball", "", 1, 0, 0, False, 1, False, 133)
G.Fire("UNIT_SPELLCAST_START", "target")
check(not ialert.shown, "your target casts, but you have no Silence")
know(15487)
cooldown(15487, isActive=False, duration=0, isOnGCD=False)
S.dist = 15
G.Fire("UNIT_SPELLCAST_START", "target")
check(ialert.shown and ialert.icon.tex == 15487 and ialert.text.text == L.INTERRUPT_NOW % "SILENCE",
      f"Silence learned, ready and in reach as it casts: its icon and its name ({ialert.text.text})")
check(G.Same(ialert.point[2], ist.spot), "no nameplate: where you put it")
plate = G.CreateFrame("Frame")
plate.UnitFrame = lua.table(healthBar=G.CreateFrame("Frame"))
S.plate = plate
G.Fire("PLAYER_TARGET_CHANGED")
check(ialert.shown and G.Same(ialert.point[2], plate.UnitFrame.healthBar) and ialert.point[1] == "RIGHT",
      "with a nameplate: at the left of its health bar")
S.dist = 25
ns.UpdateInterrupt()
check(not ialert.shown, "out of Silence's reach: nothing")
S.dist = 15
cooldown(15487, isActive=True, duration=45, isOnGCD=False)
ns.UpdateInterrupt()
check(not ialert.shown, "Silence cooling down: nothing")
cooldown(15487, isActive=True, duration=1.5, isOnGCD=True)
ns.UpdateInterrupt()
check(ialert.shown, "only the global cooldown: as good as ready")
cooldown(15487, isActive=False, duration=0, isOnGCD=False)
G.CASTING = lua.table("Fireball", "", 1, 0, 0, False, 1, True, 133)
G.Fire("UNIT_SPELLCAST_START", "target")
check(not ialert.shown, "a cast that can't be interrupted: nothing")
G.Fire("UNIT_SPELLCAST_INTERRUPTIBLE", "target")
check(ialert.shown, "it can be again: back")
# In a fight Forever may hide whether it can be cut: the game shows or hides the icon itself
def alert_seen():
    """what you'd see: the alert up, and what's in it not hidden by the game"""
    inner = ialert.inner
    return bool(ialert.shown) and not (inner is not None and inner.alpha == 0)


G.CASTING = lua.table("Throw Bone", "", 1, 0, 0, False, 1, G.Hidden(True), 5003, 77)
G.Fire("UNIT_SPELLCAST_START", "target")
check(not alert_seen() and ialert.inner is not None and ialert.inner.fromSecret,
      "a hidden 'can't be cut': the game hides the icon (the Throw Bone of an Undead Ravager)")
G.CASTING = lua.table("Fireball", "", 1, 0, 0, False, 1, G.Hidden(False), 133, 78)
G.Fire("UNIT_SPELLCAST_START", "target")
check(alert_seen(), "a hidden 'can be cut': the game shows it")
G.Fire("UNIT_SPELLCAST_NOT_INTERRUPTIBLE", "target")
check(not ialert.shown, "the game says it can't be cut any more: gone")
G.Fire("UNIT_SPELLCAST_INTERRUPTIBLE", "target")
check(alert_seen(), "and that it can again: back, shown")
G.CASTING = lua.table(G.SECRET, "", 1, 0, 0, False, G.SECRET, G.SECRET, G.SECRET, 79)
G.Fire("UNIT_SPELLCAST_START", "target")
check(ialert.shown, "everything hidden but the cast bar's number: still a cast")
check(db.interrupt.size == 30 and ialert.width == 30, f"smaller by default: {ialert.width}")
for saved, want in ((36, 30), (44, 44)):
    old = lua.table(interrupt=lua.table(size=saved))
    ns.MigrateSettings(old, False)
    check(old.interrupt.size == want and old.version == 2, f"settings from 1.0.2, Silence alert at {saved}: {old.interrupt.size}")
G.CASTING = lua.table("Fireball", "", 1, 0, 0, False, 1, False, 133)
G.Fire("UNIT_SPELLCAST_START", "target")
G.CASTING = None
G.Fire("UNIT_SPELLCAST_STOP", "target")
check(not ialert.shown, "the cast stops: gone")
G.CHANNEL = lua.table(G.SECRET, "", 1, 0, 0, False, G.SECRET, 5143)
G.Fire("UNIT_SPELLCAST_CHANNEL_START", "target")
check(ialert.shown, "a channel, all its values hidden: still a cast to interrupt")
G.Fire("UNIT_SPELLCAST_CHANNEL_STOP", "target")
check(ialert.shown, "the game still says it's channelling: it stays")
G.CHANNEL = None
G.Fire("UNIT_SPELLCAST_CHANNEL_STOP", "target")
check(not ialert.shown, "and when it's done, it goes")
S.target = lua.table(hostile=False)
G.CASTING = lua.table("Heal", "", 1, 0, 0, False, 1, False, 2054)
G.Fire("UNIT_SPELLCAST_START", "target")
check(not ialert.shown, "a friend casting: nothing")
S.target = lua.table(hostile=True)
db.interrupt.enabled = False
G.Fire("UNIT_SPELLCAST_START", "target")
check(not ialert.shown, "it can be turned off")
db.interrupt.enabled = True
G.CASTING = None
G.Fire("UNIT_SPELLCAST_STOP", "target")
S.plate = None
out = slash("silencio" if es else "silence")
check(ialert.shown, "/priestgod silence shows it")
S.now = S.now + 5
G.RunTimers()
check(not ialert.shown, "and it goes")
S.dist = 27

# ---------------------------------------------------------------- Shadowform: the wrong form in a fight
know(15473)
auras(base)
G.Fire("PLAYER_REGEN_DISABLED")
S.combat, S.secret = True, True
ns.UpdateBuffs()
check(icons() == [(15473, True, "")], f"a shadow priest out of Shadowform in a fight: it shows, even without 'also in combat': {icons()}")
cast(15473)
check(icons() == [], "cast: in it")
db.buffs.shadowformCombat = False
cast(15473)
check(icons() == [], "that one can be kept out of fights too")
db.buffs.shadowformCombat = True
S.combat, S.secret = False, False
G.Fire("PLAYER_REGEN_ENABLED")
auras({**base, "Shadowform": (0, 0)})
know(15473, on=False)

# The combat page
ns.ToggleOptions("combat")
ccontrols = {c.setting: c for c in page["combat"].controls.values()}
check(ccontrols[L.OPT_COOLDOWNS] is not None and ccontrols["Psychic Scream"] is not None and ccontrols["Fade"] is not None
      and ccontrols[L.OPT_DOTS] is not None and ccontrols["Shadow Weaving"] is not None
      and ccontrols[L.OPT_INTERRUPT % "Silence"] is not None, "the combat page: a switch for each cooldown and each effect, and Silence")
fade_switch = ccontrols["Fade"]
fade_switch.checked = True
fade_switch.scripts.OnClick(fade_switch)
check(db.cooldowns.spells.fade, "the switches work")
fade_switch.checked = False
fade_switch.scripts.OnClick(fade_switch)
win.Hide(win)
S.now = S.now + 10
G.RunTimers()

# ---------------------------------------------------------------- Your group's missing buffs (GroupBuffs.lua, shared)
GT = ns.GROUP_BUFF_TEXT


def row_counts():
    return [i.count.text for i in G.ShownIcons(row).values()] if row.shown else []


auras(base)
know(976)
S.group = True
S.party = lua.table(party1=lua.table(name="Ana", auras=lua.table("Divine Spirit", "Shadow Protection")),
                    party2=lua.table(name="Leo", auras=lua.table(FORT, DS, SP)))
G.Fire("GROUP_ROSTER_UPDATE")
check(icons() == [(1243, True, "")] and row_counts() == ["1"],
      f"Ana lacks Fortitude: its icon in the row, with how many lack it: {icons()} {row_counts()}")
check(casters() == [("spell", FORT, "party1")], f"a click casts it on her: {casters()}")
cb = G.NAMED["PriestGodCast1"]
cb.scripts.OnEnter(cb)
check(list(G.TOOLTIP.values()) == [GT.MISSING % (FORT, 1), GT.CLICK % "Ana"], f"its tooltip: {list(G.TOOLTIP.values())}")
S.party.party2.auras = lua.table(DS, SP)
G.Fire("UNIT_AURA", "party2")
check(row_counts() == ["2"] and casters() == [("spell", FORT, "party1")], "Leo too: two, the first in reach gets it")
G.REACH[FORT] = 30
S.dist = 40
G.Fire("GROUP_ROSTER_UPDATE")
check(icons() == [] and casters() == [], f"nobody in reach (another city, say): no reminder: {icons()}")
G.REACH[FORT] = None
S.dist = 27
S.party.party1.auras = lua.table(PRAYER, DS, SP)
S.party.party2.auras = lua.table(FORT, DS, SP)
G.Fire("UNIT_AURA", "party1")
check(icons() == [], "Prayer of Fortitude counts")
S.party.party1.auras = lua.table()
G.Fire("UNIT_AURA", "party1")
check(len(icons()) == 3 and row_counts() == ["1", "1", "1"], f"Ana lacks all three: Fortitude, Shadow Protection, Divine Spirit: {icons()}")
G.Fire("PLAYER_REGEN_DISABLED")
S.combat = True
ns.UpdateBuffs()
check(icons() == [], "in a fight: nothing (the game hides their buffs then)")
S.combat = False
G.Fire("PLAYER_REGEN_ENABLED")
db.groupBuffs.enabled = False
ns.RefreshGroupBuffs()
check(icons() == [], "it can be turned off")
db.groupBuffs.enabled = True
S.group = False
S.party = None
G.Fire("GROUP_ROSTER_UPDATE")
check(icons() == [], "solo: nothing")
know(976, on=False)

# ---------------------------------------------------------------- Worn gear and full bags (Repair.lua, shared)
RT = ns.REPAIR_TEXT
S.durability = lua.table_from({1: lua.table(10, 100), 5: lua.table(50, 60)})
G.Fire("UPDATE_INVENTORY_DURABILITY")
check(extras() == [(RT.WORN % 10, None)], f"the worst piece at 10%: beside the chat: {extras()}")
S.free = lua.table_from({0: 1, 1: 0, 2: 0, 3: 0, 4: 0})
G.Fire("BAG_UPDATE_DELAYED")
check(extras() == [(RT.WORN % 10, None), (RT.BAGS % 1, None)], f"one free slot: the bags too: {extras()}")
S.canRepair = True
printed.clear()
G.Fire("MERCHANT_SHOW")
check(list(printed) == [L.PREFIX + RT.VENDOR % 10], f"a merchant who repairs says how worn it is: {list(printed)}")
S.canRepair = None
ns.ToggleOptions("buffs")
rcontrols2 = {c.setting: c for c in page["buffs"].controls.values()}
low = rcontrols2[L.OPT_REPAIR_LOW]
low.scripts.OnValueChanged(low, 5)
check(db.repair.low == 5 and extras() == [(RT.BAGS % 1, None)], "under 5% only: the gear's fine")
low.scripts.OnValueChanged(low, 25)
check(rcontrols2[L.OPT_REPAIR_BAGS] is not None and rcontrols2[L.OPT_GROUP_BUFFS] is not None, "and the bags' slider, and the group's switch")
win.Hide(win)
G.Fire("PLAYER_REGEN_DISABLED")
S.combat = True
G.Fire("BAG_UPDATE_DELAYED")
S.combat = False
G.Fire("PLAYER_REGEN_ENABLED")
check(len(extras()) == 2, "back after a fight")
db.repair.enabled = False
ns.RefreshRepair()
check(extras() == [], "it can be turned off")
db.repair.enabled = True
S.durability, S.free = None, None
G.Fire("BAG_UPDATE_DELAYED")
check(extras() == [], "mended, room in the bags: nothing")

# ---------------------------------------------------------------- Not a priest
S["class"] = "WARRIOR"
auras({})
ns.RefreshAll()
S.mana = 500
ns.UpdateMana()
G.Fire("PLAYER_SWING", 1.5, 2)
check(icons() == [] and not food.shown and range_at(18) is None and not mana.shown and not wand.shown, "a warrior sees none of it")
S.mana = 1000
S["class"] = "PRIEST"

out = slash("ayuda" if es else "help")
check(len(out) == len(list(L.HELP.values())), "help lists the commands")
out = slash("boton" if es else "button")
check(db.minimapButton.hide and not G.NAMED["PriestGodMinimapButton"].shown, "the minimap button can be hidden")
slash("button")
S["items"][17029] = 7
G.NAMED["PriestGodMinimapButton"].scripts.OnEnter(G.NAMED["PriestGodMinimapButton"])
check(list(G.TOOLTIP.values())[:3] == ["PriestGod", L.TIP_CANDLES % ("Holy Candle", 3), L.TIP_CANDLES % ("Sacred Candle", 7)],
      f"its tooltip: the candles you carry: {list(G.TOOLTIP.values())}")

# ---------------------------------------------------------------- Talent reset price at the trainer
rs = ns.RespecState()
rnote, recs = rs.note, rs.records
DAY = 86400
T0 = 1795600000
S.server, S.money = T0, 500000
popup = G.CreateFrame("Frame")
TRAINER = lua.eval('{ { gossipOptionID = 101, name = "I am here for training." }, { gossipOptionID = 102, name = "I wish to unlearn my class or legacy talents." } }')
G.GOSSIP_OPTIONS = TRAINER
G.Fire("GOSSIP_SHOW")
check(rnote.shown and G.Same(rnote.anchor, G.GossipFrame) and rnote.point[1] == "TOPLEFT", "your class trainer: a note under its window")
check((L.RESPEC_UNKNOWN % "PriestGod") in rnote.body.text and rnote.title.text == L.RESPEC_TITLE, "no reset written down yet: it says so")
check(tuple(rnote.title.color.values())[:3] == gold, "in the priest's gold")
G.Fire("GOSSIP_CLOSED")
check(not rnote.shown, "it goes with the window")
G.C_GossipInfo.SelectOption(102)
G.POPUPS.CONFIRM_TALENT_WIPE = popup
G.Fire("CONFIRM_TALENT_WIPE", 10000, 0)
G.RunTimers()
check(rnote.shown and G.Same(rnote.anchor, popup), "the price dialog: the note under it")
G.ConfirmTalentWipe()
S.money = 490000
G.Fire("PLAYER_MONEY")
r = recs["0"]
check(r.reset == T0 and r.paid == 10000, "paid: the reset written down, with its price")
S.server = T0 + DAY
G.Fire("GOSSIP_SHOW")
check((L.RESPEC_NOW_ABOUT % "5 g") in rnote.body.text, f"a day on: about 5 g: {rnote.body.text}")
out = slash("talentos" if es else "respec")
check(any(L.RESPEC_TITLE in line for line in out), "and in the chat")
G.Fire("GOSSIP_CLOSED")
S["class"] = "MAGE"
G.Fire("GOSSIP_SHOW")
check(not rnote.shown, "another class: not this addon's trainer")
S["class"] = "PRIEST"

# ---------------------------------------------------------------- And as another class, from a fresh login
import subprocess
sys.stdout.flush()
mage = subprocess.run([sys.executable, "-I", str(Path(__file__).resolve()), str(ADDON), LOCALE, "mage"])
check(mage.returncode == 0, "logged in as a mage: PriestGod shows nothing (the run above)")

print()
blocked = sorted(set(G.BLOCKED.values()))
# ---------------------------------------------------------------- At a merchant: repair and buy reagents (shared files)
# (ClassGods/test_vendor_block.py: the same block in every ...God harness)
lua.execute('''
G.bought = {}
G.prices = {}
GetMerchantNumItems = function() return #G.merchant end
GetMerchantItemID = function(i) return G.merchant[i] end
GetMerchantItemInfo = function(i) local id = G.merchant[i] return "item " .. id, 0, G.prices[id] or 100, 1, -1, true end
GetMerchantItemMaxStack = function() return 20 end
BuyMerchantItem = function(i, n)
  local id = G.merchant[i]
  table.insert(G.bought, n)
  G.items[id] = (G.items[id] or 0) + n
  G.money = G.money - (G.prices[id] or 100) * n
end
GetMoney = function() return G.money or 0 end
GetRepairAllCost = function() return G.repairCost or 0, (G.repairCost or 0) > 0 end
RepairAllItems = function() G.repaired = (G.repaired or 0) + 1 G.money = G.money - G.repairCost G.repairCost = 0 end
CanMerchantRepair = function() return G.repairs end
GetCoinTextureString = nil
''')
if S["items"] is None:
    S["items"] = lua.table()
S.merchant = lua.table()
VT = ns.REPAIR_TEXT
me = {"HunterGod": "HUNTER", "MageGod": "MAGE", "WarriorGod": "WARRIOR", "PaladinGod": "PALADIN", "RogueGod": "ROGUE",
      "PriestGod": "PRIEST", "ShamanGod": "SHAMAN", "WarlockGod": "WARLOCK", "DruidGod": "DRUID"}[Path(ADDON).resolve().name]
S["class"] = me
other = "PRIEST" if me != "PRIEST" else "MAGE"
check(db.repair.auto is False and VT.OPT_AUTO, "repairing at a merchant: an option, off by default")
S.repairs, S.repairCost, S.money, S.repaired = True, 12345, 100000, 0
printed.clear()
G.Fire("MERCHANT_SHOW")
check(S.repaired == 0, "off: it doesn't repair")
db.repair.auto = True
printed.clear()
G.Fire("MERCHANT_SHOW")
check(S.repaired == 1 and S.money == 100000 - 12345 and len(printed) == 1 and VT.REPAIRED % "1g 23s 45c" in printed[0],
      f"on: it repairs everything and says what it cost: {list(printed)}")
printed.clear()
G.Fire("MERCHANT_SHOW")
check(S.repaired == 1, "nothing worn: it doesn't repair again")
S.repairCost, S.money = 50000, 1000
printed.clear()
G.Fire("MERCHANT_SHOW")
check(S.repaired == 1 and len(printed) == 1 and VT.SHORT % "5g 0s 0c" in printed[0],
      f"not enough money: says so and doesn't repair: {list(printed)}")
S.money = 100000
S.repairs = False
printed.clear()
G.Fire("MERCHANT_SHOW")
check(S.repaired == 1 and not printed, "a merchant who doesn't repair: nothing")
S.repairs = True
S["class"] = other
printed.clear()
G.Fire("MERCHANT_SHOW")
check(S.repaired == 1 and not printed, "another class: this addon doesn't repair (that class's own does)")
S["class"] = me
S.repairs, S.repairCost = False, 0
db.repair.auto = False

own = ns.REAGENTS[me] if ns.REAGENTS else None
r = None
if own:
    for i in range(1, len(own) + 1):
        if own[i].vendor and own[i].stock and G.C_Spell.GetSpellName(own[i].spells[1]):
            r = own[i]
            break
if r:
    RT2 = ns.REAGENT_TEXT
    check(db.reagents.buy is False and RT2.OPT_BUY, "buying reagents: an option, off by default")
    # Only its spell known: a better rank would take over
    for i in range(1, len(own) + 1):
        for j in range(1, len(own[i].spells) + 1):
            S.known[own[i].spells[j]] = None
    know(r.spells[1])
    G.Fire("SPELLS_CHANGED")
    S["items"][r.item] = 2
    S.merchant = lua.table(159, r.item)
    S.money = 1000000
    printed.clear()
    G.Fire("MERCHANT_SHOW")
    check(len(S.bought) == 0, "off: it doesn't buy")
    db.reagents.buy = True
    printed.clear()
    G.Fire("MERCHANT_SHOW")
    want = r.stock - 2
    check(S["items"][r.item] == r.stock and sum(S.bought[i] for i in range(1, len(S.bought) + 1)) == want
          and all(S.bought[i] <= 20 for i in range(1, len(S.bought) + 1)),
          f"on: it buys up to {r.stock}, at most a stack at a time: {S['items'][r.item]}")
    money = f"{want * 100 // 10000}g {want * 100 // 100 % 100}s 0c"
    check(len(printed) == 1 and RT2.BOUGHT.split("%d")[0] in printed[0] and money in printed[0],
          f"and says what it bought and spent: {list(printed)}")
    bought = len(S.bought)
    printed.clear()
    G.Fire("MERCHANT_SHOW")
    check(len(S.bought) == bought and not printed, "enough already: nothing")
    S["items"][r.item] = 0
    S.money = 250
    printed.clear()
    G.Fire("MERCHANT_SHOW")
    check(S["items"][r.item] == 2, f"only what the money pays for: {S['items'][r.item]}")
    S.money = 0
    S["items"][r.item] = 0
    printed.clear()
    G.Fire("MERCHANT_SHOW")
    check(S["items"][r.item] == 0 and len(printed) == 1 and RT2.SHORT.split("%s")[0] in printed[0],
          f"no money: says so: {list(printed)}")
    S.money = 1000000
    S["class"] = other
    printed.clear()
    G.Fire("MERCHANT_SHOW")
    check(S["items"][r.item] == 0, "another class: this addon doesn't buy")
    S["class"] = me
    db.reagents.enabled = False
    G.Fire("MERCHANT_SHOW")
    check(S["items"][r.item] == r.stock, "it buys with the low reagent reminder off too")
    db.reagents.enabled = True
    db.reagents.buy = False
    know(r.spells[1], on=False)
    G.Fire("SPELLS_CHANGED")
    S["items"][r.item] = 0
    S.merchant = lua.table()
    G.Fire("BAG_UPDATE_DELAYED")

# ---------------------------------------------------------------- Reagent vendors on the world map (shared files)
# (ClassGods/test_reagentmap_block.py: the same block in every ...God harness that spends reagents)
lua.execute('''
HBD_PINS_WORLDMAP_SHOW_PARENT = 1
local pinsLib = {
  AddWorldMapIconMap = function(_, ref, pin, m, x, y) G.mapPins = (G.mapPins or 0) + 1 G.lastPin = pin end,
  RemoveAllWorldMapIcons = function() G.mapPins = 0 end,
}
LibStub = setmetatable({}, { __call = function(_, name) if name == "HereBeDragons-Pins-2.0" then return pinsLib end end })
UnitFactionGroup = function() return G.faction or "Alliance" end
''')
MT = ns.REAGENT_MAP_TEXT
me = {"MageGod": "MAGE", "PriestGod": "PRIEST", "DruidGod": "DRUID", "PaladinGod": "PALADIN", "RogueGod": "ROGUE",
      "ShamanGod": "SHAMAN", "WarlockGod": "WARLOCK"}[Path(ADDON).resolve().name]
S["class"] = me
own = ns.REAGENTS[me]
r = None
for i in range(1, len(own) + 1):
    if own[i].vendor and G.C_Spell.GetSpellName(own[i].spells[1]):
        r = own[i]
        break
check(db.reagents.map is True and MT.OPT_MAP, "reagent vendors on the map: an option, on by default")
for i in range(1, len(own) + 1):
    for j in range(1, len(own[i].spells) + 1):
        S.known[own[i].spells[j]] = None
G.Fire("SPELLS_CHANGED")
ns.RefreshReagentMap()
check(S.mapPins == 0, f"none of its spells known: no vendors on the map ({S.mapPins})")
know(r.spells[1])
G.Fire("SPELLS_CHANGED")
vendors = ns.REAGENT_VENDORS


def expected(side):
    n = 0
    for _, v in vendors.items():
        sells = any(v["items"][k] == r.item for k in range(1, len(v["items"]) + 1))
        if sells and v.side in (side, "B"):
            n += 1
    return n


S.faction = "Alliance"
ns.RefreshReagentMap()
check(S.mapPins == expected("A") and S.mapPins > 0, f"its spell known: the Alliance vendors of {r.item} ({S.mapPins})")
pin = S.lastPin
check(pin["items"][1] == r.item, "the pin is that reagent")
S.faction = "Horde"
ns.RefreshReagentMap()
check(S.mapPins == expected("H") and S.mapPins > 0, f"a Horde character: the Horde ones ({S.mapPins})")
S.faction = None
db.reagents.map = False
ns.RefreshReagentMap()
check(S.mapPins == 0, "turned off: none")
db.reagents.map = True
S["class"] = "HUNTER"
ns.RefreshReagentMap()
check(S.mapPins == 0, "another class: this addon draws none")
S["class"] = me
S.known[1225503] = True
G.Fire("SPELLS_CHANGED")
ns.RefreshReagentMap()
check(S.mapPins == 0, "with Reagent Economy: none")
S.known[1225503] = None
know(r.spells[1], on=False)
G.Fire("SPELLS_CHANGED")
lua.execute("LibStub = nil")

# ---------------------------------------------------------------- The tracking reminder, left to FarmGod (shared file)
# (ClassGods/test_gather_block.py: the same block in every ...God harness)
lua.execute('''
G.gatherSaved = { minimap = C_Minimap, know = IsPlayerSpell, inside = IsInInstance, taxi = UnitOnTaxi, blocked = false }
C_Minimap = { GetNumTrackingTypes = function() return 1 end,
  GetTrackingInfo = function(i) return { name = "Find Herbs", spellID = 2383, active = false } end }
IsPlayerSpell = function(id) return id == 2383 end
IsInInstance = function() return false, "none" end
UnitOnTaxi = function() return false end
''')
gather_db = ns.db.gather
gather_was = gather_db.enabled
gather_db.enabled = True
gather_blocked = ns.GatherBlocked
ns.GatherBlocked = None
check(ns.GatherReminder() is not None, "Find Herbs off out in the world: the tracking reminder")
lua.execute("FarmGod_ShowsGather = function() return true end")
check(ns.GatherReminder() is None, "FarmGod shows that reminder itself: this addon leaves it, never two")
lua.execute("FarmGod_ShowsGather = function() return false end")
check(ns.GatherReminder() is not None, "FarmGod's turned off: the reminder is back here")
lua.execute('''
FarmGod_ShowsGather = nil
C_Minimap, IsPlayerSpell, IsInInstance, UnitOnTaxi = G.gatherSaved.minimap, G.gatherSaved.know, G.gatherSaved.inside, G.gatherSaved.taxi
''')
ns.GatherBlocked = gather_blocked
gather_db.enabled = gather_was

# ---------------------------------------------------------------- Missing buffs your group can give (shared file)
# (ClassGods/test_groupneeds_block.py: the same block in every ...God harness)
me = {"HunterGod": "HUNTER", "MageGod": "MAGE", "WarriorGod": "WARRIOR", "PaladinGod": "PALADIN", "RogueGod": "ROGUE",
      "PriestGod": "PRIEST", "ShamanGod": "SHAMAN", "WarlockGod": "WARLOCK", "DruidGod": "DRUID"}[Path(ADDON).resolve().name]
party = [c if c != me else "WARRIOR" for c in ("MAGE", "PRIEST", "DRUID", "PALADIN")]
lua.execute('''
local saved = { IsInInstance = IsInInstance, IsInGroup = IsInGroup, IsInRaid = IsInRaid, UnitExists = UnitExists,
  UnitIsUnit = UnitIsUnit, UnitClass = UnitClass, aura = C_UnitAuras.GetAuraDataByIndex, SendChatMessage = SendChatMessage,
  UnitIsDeadOrGhost = UnitIsDeadOrGhost, InCombatLockdown = InCombatLockdown, name = C_Spell.GetSpellName }
G.needs = { party = {}, buffs = {}, inside = false, sent = {} }
IsInInstance = function() return G.needs.inside, G.needs.inside and "party" or "none" end
IsInGroup = function() return #G.needs.party > 0 end
IsInRaid = function() return G.needs.raid and true or false end
UnitExists = function(u) local i = type(u) == "string" and (u:match("^party(%d)$") or u:match("^raid(%d+)$")) if i then return G.needs.party[tonumber(i)] ~= nil end return saved.UnitExists(u) end
UnitIsUnit = function(a, b) return a == b end
UnitClass = function(u)
  if u == "player" then return "X", G.needs.class end
  local i = type(u) == "string" and (u:match("^party(%d)$") or u:match("^raid(%d+)$"))
  if i then return "X", G.needs.party[tonumber(i)] end
  return saved.UnitClass(u)
end
C_UnitAuras.GetAuraDataByIndex = function(u, i, f)
  if u ~= "player" then return saved.aura(u, i, f) end
  local n = G.needs.buffs[i]
  if n then return { name = n } end
end
C_Spell.GetSpellName = function(id) return saved.name(id) or ("spell " .. id) end
SendChatMessage = function(msg, channel) table.insert(G.needs.sent, msg .. "|" .. channel) end
UnitIsDeadOrGhost = function() return false end
InCombatLockdown = function() return G.needs.combat end
function G.RestoreNeeds()
  IsInInstance, IsInGroup, IsInRaid, UnitExists = saved.IsInInstance, saved.IsInGroup, saved.IsInRaid, saved.UnitExists
  UnitIsUnit, UnitClass, C_UnitAuras.GetAuraDataByIndex = saved.UnitIsUnit, saved.UnitClass, saved.aura
  SendChatMessage, UnitIsDeadOrGhost, InCombatLockdown, C_Spell.GetSpellName = saved.SendChatMessage, saved.UnitIsDeadOrGhost, saved.InCombatLockdown, saved.name
end
''')
N = S.needs
N["class"] = me
NT = ns.GROUP_NEEDS_TEXT
check(db.groupNeeds.enabled is True and NT.OPT and NT.OPT_ANYWHERE, "the missing buffs row: an option, on by default")
st = ns.GroupNeedsState()
gbar = st.bar


def shown():
    ns.UpdateGroupNeeds()
    bs = st.buttons
    return [bs[i].entry.key for i in range(1, len(bs) + 1) if bs[i].shown] if gbar.shown else []


def name_of(i):
    return G.C_Spell.GetSpellName(i)


want = [k for k, c in (("intellect", "MAGE"), ("fortitude", "PRIEST"), ("mark", "DRUID"), ("blessing", "PALADIN"))
        if c in party and c != me and not (k == "intellect" and me in ("WARRIOR", "ROGUE"))]
N.party = lua.table(*party)
check(shown() == [], "in a group, out in the world: nothing")
N.inside = True
check(shown() == want, f"in a dungeon with {party}: what they can give you ({shown()})")
N.buffs = lua.table(name_of(21562))
check("fortitude" not in shown(), "Prayer of Fortitude on you: Fortitude isn't missing")
N.buffs = lua.table()
first = [b for b in (st.buttons[i] for i in range(1, len(st.buttons) + 1)) if b.shown and b.entry.key != "blessing"][0]
first.scripts.OnClick(first)
check(list(N.sent.values()) == [NT.ASK % first.entry.name + "|PARTY"], f"a click asks for it in the party chat: {list(N.sent.values())}")
first.scripts.OnClick(first)
check(len(N.sent) == 1, "a second click right away: not asked again")
S.now = S.now + 11
first.scripts.OnClick(first)
check(len(N.sent) == 2, "after a while: asked again")
if "blessing" in want:
    pal = [b for b in (st.buttons[i] for i in range(1, len(st.buttons) + 1)) if b.shown and b.entry.key == "blessing"][0]
    pal.scripts.OnClick(pal)
    check(st.menu.shown, "the blessing: a click opens the blessings")
    kings = st.menu.rows[3]
    kings.scripts.OnClick(kings)
    check(not st.menu.shown and db.groupNeeds.blessing == "kings" and list(N.sent.values())[-1] == NT.ASK % name_of(20217) + "|PARTY",
          f"picking Kings asks for it and remembers it: {list(N.sent.values())[-1]}")
    N.buffs = lua.table(name_of(25898))
    check("blessing" not in shown(), "Greater Blessing of Kings on you, one paladin: no blessing missing")
    # Two paladins in the party, Kings (the one picked) on you: the other one, not Kings again
    N.party = lua.table("PALADIN", "PALADIN")
    shown()
    bl = [b for b in (st.buttons[i] for i in range(1, len(st.buttons) + 1)) if b.shown and b.entry.key == "blessing"]
    check(len(bl) == 1 and bl[0].entry.name != name_of(20217), "two paladins, Kings on you: asks for another blessing, not Kings")
    # A raid with more paladins than blessings you'd carry: one on you is enough (14 Dec 2026)
    N.raid = True
    N.party = lua.table("PALADIN", "PALADIN", "PALADIN", "PALADIN", "PALADIN")
    check("blessing" not in shown(), "a raid with five paladins, one blessing on you: nothing asked")
    N.buffs = lua.table()
    check("blessing" in shown(), "a raid, no blessing on you: asked")
    N.raid = None
    N.party = lua.table(*party)
    N.buffs = lua.table()
    db.groupNeeds.blessing = "wisdom"
N.combat = True
check(shown() == [], "in a fight: nothing")
N.combat = None
db.groupNeeds.enabled = False
check(shown() == [], "turned off: nothing")
db.groupNeeds.enabled = True
N.inside = False
db.groupNeeds.anywhere = True
check(shown() == want, "with 'also outside': out in the world too")
db.groupNeeds.anywhere = False
N.inside = True
N["class"] = "HUNTER" if me != "HUNTER" else "MAGE"
check(shown() == [], "another class's character: this addon draws nothing")
N["class"] = me
N.party = lua.table()
check(shown() == [], "alone: nothing")
S.RestoreNeeds()
ns.UpdateGroupNeeds()

check(not blocked, f"nothing secure touched in a fight (the game blocks it): {blocked}")
leaks = sorted(set(G.LEAKS.values()))
check(not leaks, f"no globals left behind: {leaks}")

print("FAILURES:" if fails else f"All good ({LOCALE}).", fails if fails else "")
sys.exit(1 if fails else 0)
