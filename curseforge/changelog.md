# 1.3.9

- Missing buffs row: in a raid a blessing is only asked for while you carry none (with more paladins than blessings it asked all the time), and if the blessing you picked is already on you it offers one you lack.

# 1.3.8

- **Fixed**: Alaindia, the reagent vendor in Darnassus, was marked on the map in the Temple of the Moon; she stands by the bank.

# 1.3.7

- **One gathering reminder, not two**: with FarmGod installed and its tracking reminder on, this addon leaves that reminder to FarmGod, so Find Herbs or Find Minerals is never asked for twice. Without FarmGod, or with its reminder off, it shows here as before.

# 1.3.6

- **One click less for your XP food**: when you carry only one kind of food that gives XP, a click on the food reminder eats it straight away instead of opening the list to pick it from. With two or more kinds, the list opens as before.

# 1.3.5

- No false "cooldown back" pulse after a run of instant spells in combat when the game won't say whether the global cooldown is running: Psychic Scream and Fear Ward, cooling down together with Shadow Word: Pain (which has no cooldown of its own), are only the global cooldown, a silence or a wand shot. One of them still cooling down when the others are ready is its own cooldown, and it still pulses when it's back.

# 1.3.4

- No false "cooldown back" pulse after shooting your wand: each shot shows your spells cooling down for a moment, and in combat that was taken for their own cooldowns, so they pulsed when you stopped shooting.

# 1.3.3

- **No more Lua errors in a group** ("Auras cannot be accessed when secret"): when a party member was fighting and you weren't, the game hides their buffs, and asking for them is an error in Forever. Now the addon checks first and leaves that member out until the fight is over.

# 1.3.2

- No false "cooldown back" pulse after a silence, a stun or a school lockout: while one lasts the game shows every spell cooling down, and when it ended the spells pulsed as if their own cooldowns were back. A spell that was already cooling down still pulses when it's really back.

# 1.3.1

- No more false "cooldown back" pulses in combat. With instant spells cast one after another the global cooldown never stops, and Forever hides whose cooldown it is: that chain was taken for the spell's own cooldown, and a spell that wasn't cooling down pulsed when it ended. Now the global cooldown's own time doesn't count, and a spell cast in combat still pulses when it's really back.

# 1.3.0

- **Missing buffs row** in dungeons and raids: a small row with the buffs your group can give you and you don't have (Arcane Intellect with a mage in the group, Fortitude with a priest, Mark of the Wild with a druid, a blessing per paladin). Click one to ask for it in the group chat ("Missing Arcane Intellect"); the paladin's lets you pick the blessing to ask for, and remembers it. Your own class's buffs are left out, and nothing in combat. Drag it with Move displays; an option turns it off, another shows it outside dungeons too.

# 1.2.0

- **Reagent vendors on the world map**: the vendors who sell the reagents of the spells you know (candles, Light Feathers), only your faction's, each pin with the reagent's icon. Hover one for what it has of yours and how many you carry; click it for a waypoint (TomTom's if you have it). None with Reagent Economy. An option in the reagents section turns it off. Data from QuestieDB. If you update with the game open, restart it: the addon brings a new Libs folder.

# 1.1.2

- **Light Feathers, a little earlier**: the reminder now comes with 5 or fewer left (before, under 5).

# 1.1.1

- **Group buffs (Fortitude, Shadow Protection and Divine Spirit) only for who you can buff now**: a party member in another city, out of sight or out of range no longer counts, so being grouped with someone far away doesn't nag you. It looks again every couple of seconds while you're in a group (out of combat), so the reminder comes as soon as they walk up.

# 1.1.0

- **Repair at a merchant** (an option, off by default): talking to a merchant who repairs fixes everything you wear and carry with your money, and says in the chat what it cost; without enough money it says so. Only this class's addon does it, so with every ...God addon on you pay once.
- **Buy your reagents at a merchant** (an option, off by default): a merchant who sells one you spend tops you up to a handful (10 runes, 20 powders, candles or feathers, 5 seeds...), only for the spells you know and not with Reagent Economy; it buys only what your money pays for and says in the chat what it bought and spent. Works with the low reagent reminder off too.

# 1.0.3

- Silence ready no longer shows for spells that can't be interrupted (such as an Undead Ravager's Throw Bone). In combat Forever hides whether a cast can be cut, and that was taken as a yes; now the game itself shows or hides the icon.
- The Silence alert is smaller by default (30). If you had changed its size, yours stays.

# 1.0.2

- On a character that isn't a priest, PriestGod now shows nothing but its options and its minimap button. It used to show the worn gear and free bag slots reminder beside the chat (over the other ...God addons' own), write vendor and repair lines in the chat, and show its samples when moving the displays or trying them.

# 1.0.1

- Your group's missing buffs: Divine Spirit no longer counts as missing on warriors and rogues, who have no mana for it to help.

# 1.0.0

First release, in English and Spanish.

- **Clickable reminders** in one row above your character, all the same size with a thin black edge: Power Word: Fortitude, Inner Fire, Divine Spirit, Shadowform (also in combat, the wrong form for shadow), your race's own buff (Touch of Weakness or Shadowguard), Shadow Protection if you want it, and Find Herbs or Find Minerals out in the world. Click one to cast it, out of combat.
- **Your group's missing buffs**: Fortitude, Shadow Protection or Divine Spirit someone lacks, with how many; a click casts it on the first in reach.
- **Small reminders beside the chat**: Well Fed (+5% XP from kills in Forever), reagents running low (candles, Light Feathers), worn gear and full bags.
- **Proc animations**, small by default and each only with its talent: gold columns of light for Spirit Tap, faint violet ones for Dark Inspiration, a halo for Inner Focus, a ring at your feet for Focused Casting, a warm glow for Power Infusion. They work in combat.
- **Shield bar**: what's left of your Power Word: Shield, Divine Aegis, Contingency Plan, a protection potion or any class's shield, each in its own colour, with Weakened Soul at its end.
- **Five-second rule bar (MP5)** and a **wand swing timer**.
- **Your big cooldowns back**: their icon big in the middle as each is ready again, one switch each.
- **Your effects on your target** with their seconds: Shadow Word: Pain, Devouring Plague, Holy Fire, Vampiric Embrace, Shadow Weaving and its stacks, Shackle Undead, Hex of Weakness, and Weakened Soul on a friend you shielded.
- **Silence ready** when your enemy target casts.
- **Range to your target**, an **aggro warning** in groups and the **talent reset price** at your trainer.
