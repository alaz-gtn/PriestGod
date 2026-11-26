local _, ns = ...

-- English first; the Spanish client overwrites what it has
local L = {
	PREFIX = "|cffffd166PriestGod:|r ",
	SUBTITLE = "Quality of life for priests",
	YARDS = "yd",
	METERS = "m",
	NOT_IN_COMBAT = "not in combat: try again when the fight is over.",
	ONLY_PRIESTS = "is for priests: on this character it shows nothing but its options and its minimap button.",
	UNLOCKED = "displays unlocked: drag them where you want them. /priestgod lock when you're done.",
	LOCKED = "displays locked.",

	-- Reminders
	BUFFS_NAME = "Reminders",
	FOOD_NAME = "Food",
	FOOD_MISSING = "No XP from food",
	CLICK_CAST = "Click: cast it on you",
	CLICK_FOOD = "Click: your XP food",
	CLICK_EAT = "Click: eat it",
	NO_XP_FOOD = "No XP food in your bags",
	WELL_FED = "Well Fed",
	FOOD_STOCK = "XP food in your bags: %s",
	FOOD_NONE = "none",
	BUFFS_REPORT = "fortitude: %s; inner fire: %s; divine spirit: %s; food buff: %s.",
	BUFFS_SEEN = "buffs on you: %s",
	BUFFS_HIDDEN = "the game hides your buffs in combat: try again out of it.",
	BUFF_LEFT = "%s, %s left",
	BUFF_ON = "%s, no end",
	BUFF_NONE = "none",
	BUFF_UNKNOWN = "not seen yet",
	BUFF_NOT_KNOWN = "not learned",
	FOOD_OFF = "no",
	FOOD_MAX_LEVEL = "no (no XP to gain at your level)",

	-- The shield and the mana bar
	SHIELD_NAME = "Shield",
	MANA_NAME = "Mana regen",
	MANA_LABEL = "MP5",
	WAND_NAME = "Wand",
	PULSE_NAME = "Cooldown back",
	DOTS_NAME = "On your target",
	INTERRUPT_NAME = "Interrupt",
	INTERRUPT_NOW = "%s!",

	-- Range
	RANGE = {
		melee = "Melee",
		nova = "Close (Holy Nova)",
		ranged = "In range",
		far = "Max range",
		out = "Out of range",
	},
	RANGE_NO_TARGET = "no target.",
	RANGE_REPORT = "%s at %d-%d yd; %s reaches %d yd and says %s.",
	RANGE_STEPS = "range checks: ",
	RANGE_LOADING = "(some range items not loaded yet)",
	RANGE_YES = "yes",
	RANGE_NO = "no",
	UNITS_SET = "range in %s.",
	THREAT = "AGGRO %d%%",
	THREAT_PULLED = "YOU HAVE AGGRO!",
	THREAT_NAME = "Aggro",

	-- Procs
	PROCS_NAME = "Proc animations",
	PROCS_WATCHING = "%s: watching spells %s.",
	PROCS_NOT_READY = "%s isn't set up yet: the addon builds it out of combat.",
	PROCS_NO_TALENT = "%s: your talents don't give it, so it isn't watched.",
	PROCS_REFUSED = "the game didn't take the animations for %s, so they won't show.",

	-- Options
	TAB_BUFFS = "Reminders",
	TAB_RANGE = "Range",
	TAB_THREAT = "Aggro",
	TAB_PROCS = "Procs",
	TAB_WAND = "Wand",
	TAB_COMBAT = "Combat",
	SEC_COOLDOWNS = "Cooldowns back",
	OPT_COOLDOWNS = "Its icon big in the middle each time one of these is ready again",
	OPT_COOLDOWN_SPELL = "%s",
	OPT_COOLDOWNS_SIZE = "Size",
	OPT_COOLDOWNS_ALPHA = "Strength (%)",
	OPT_COOLDOWNS_COLOR = "Colour of the shine behind it",
	COOLDOWNS_HINT = "It pops up and fades in under a second, one after another if two come back at once. Only the spells you know; your race's come at the end of the list. In combat Forever hides how long a cooldown has left, but not whether it's running, so it shows in fights too, and the global cooldown doesn't count.",
	SEC_DOTS = "On your target",
	OPT_DOTS = "Your effects on your target, with their seconds",
	OPT_DOTS_SIZE = "Icon size",
	DOTS_HINT = "Only yours and only the spells you know, in a row you place with Move displays. Weakened Soul shows on a friend you shielded: when you can shield them again. Forever hides your target's debuffs in combat, so the game draws them itself. They don't sit on the nameplate: in a fight the game won't let addons move what it draws.",
	SEC_INTERRUPT = "Silence ready",
	OPT_INTERRUPT = "When my enemy target casts and %s is ready and in reach, its icon beside the nameplate",
	OPT_INTERRUPT_SIZE = "Size",
	INTERRUPT_HINT = "Silence is a Shadow talent: without it this never shows. The game says when your target starts and stops casting, in combat too; a spell that can't be interrupted doesn't count, when the game says so. Without a nameplate it shows where you put it with Move displays.",
	OPT_SHADOWFORM_COMBAT = "%s missing also in combat (the wrong form for shadow)",
	SEC_WAND = "A swing timer for your wand",
	OPT_WAND = "A bar for %s with your wand",
	OPT_WAND_WIDTH = "Width",
	OPT_WAND_HEIGHT = "Height",
	OPT_WAND_TIME = "Seconds to the next shot",
	OPT_WAND_ICON = "Your wand's icon on the left",
	OPT_WAND_COLOR = "Its colour",
	OPT_WAND_TEST = "See it shoot",
	WAND_HINT = "It starts dim, lights up as the shot comes and flashes when it goes. It shows while you shoot and a moment after you stop, and greys out when your target is out of reach. Forever tells the game each shot, in combat too. Drag it with Move displays.",
	-- Talent reset price, under the class trainer's window
	SEC_RESPEC = "Class trainer",
	OPT_RESPEC = "When the talent reset price drops, under your trainer's window",
	RESPEC_HINT = "Blizzard doesn't publish it: players report a step up with each reset (1, 5, 10, then 5 g more up to 50 g) and a step down for each week since the last one. The price the trainer asks is the real one.",
	RESPEC_TITLE = "Talent reset",
	RESPEC_CLASS = "Class talents",
	RESPEC_LEGACY = "Legacy talents",
	RESPEC_LAST = "Last one %s ago, for %s",
	RESPEC_NOW = "Now: %s",
	RESPEC_NOW_ABOUT = "Now: about %s",
	RESPEC_DROPS = "Drops to %s %s (in %s)",
	RESPEC_LOWEST = "It's at its lowest",
	RESPEC_ASKED = "The trainer asked %s, %s ago",
	RESPEC_UNKNOWN = "%s doesn't know when you last reset yet: it writes it down the next time you pay for one.",
	RESPEC_TODAY = "today at %s",
	RESPEC_TOMORROW = "tomorrow at %s",
	RESPEC_ON = "on %s at %s",
	RESPEC_WEEKDAYS = { "Sunday", "Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday" },
	RESPEC_MINUTES = "%d min",
	RESPEC_HOURS = "%d h",
	RESPEC_DAYS = "%d days",
	SEC_PROCS_LOOK = "All of them",
	OPT_PROC = "An animation around you while %s is up",
	OPT_PROC_COLOR = "Its colour",
	OPT_PROCS_SIZE = "Size (%)",
	OPT_PROCS_X = "Left or right",
	OPT_PROCS_Y = "Down or up",
	OPT_PROCS_GAP = "Space between the two sides",
	OPT_PROCS_ALPHA = "Strength of the burst as it procs (%)",
	OPT_PROCS_CALM = "Strength afterwards, while it lasts (%)",
	OPT_PROCS_TIMER = "The seconds they have left",
	OPT_PROCS_TIMER_SIZE = "Size of the number",
	OPT_PROCS_TEST = "See how it looks",
	TRY = "Try it",
	PROC_SPIRIT_HINT = "Shadow. After a kill your Spirit doubles for 15 seconds, and half your mana regen goes on while you cast. Gold columns of light rising at your sides, its seconds underneath.",
	PROC_DARK_HINT = "Shadow, Forever's talent. Mind Blast or a full Mind Flay: Spirit +15% for 10 seconds. It comes with nearly every Mind Blast, so it's faint: thin violet columns closer in, no seconds.",
	PROC_FOCUS_HINT = "Discipline. Your next spell costs no mana and is likelier to crit. A pale blue halo turning over your head until you cast: it has no seconds.",
	PROC_FOCUSED_HINT = "Discipline (Martyrdom). After a critical hit on you, 6 seconds without losing casting time to damage. A ring of light at your feet, its seconds in the middle.",
	PROC_INFUSION_HINT = "Discipline. Spell damage and healing +20% for 15 seconds, yours or another priest's. A warm glow around you, its seconds above your head.",
	PROC_NO_TALENT = "Your talents don't give it now: it shows once you learn it.",
	PROCS_HINT = "Each one only with its talent. A burst as it procs, then a calmer version while it lasts. The game itself shows them, so they work in combat too; changes made in a fight wait until it's over. You can also drag them with the Move displays button.",
	SEC_BUFFS = "Your buffs",
	OPT_BUFFS_ON = "Remind me of the buffs I'm missing",
	OPT_BUFF_OR = "%s (or %s)",
	OPT_SHADOW = "%s (or %s), for where you need it",
	OPT_RACIAL = "%s or %s: your race's own (Undead or Troll)",
	OPT_SHADOWFORM = "%s, with its talent, when I'm not in it",
	SEC_GATHER = "Gathering tracking",
	SEC_REAGENTS = "Reagents",
	SEC_GROUP_BUFFS = "Your group",
	OPT_GROUP_BUFFS = "My buffs someone in my group is missing, with how many: a click casts it on the first in reach (out of combat)",
	SEC_REPAIR = "Gear and bags",
	OPT_REPAIR = "Remind me when my gear wears out or my bags fill up; a merchant who repairs says how worn it is",
	OPT_REPAIR_LOW = "Gear under (%)",
	OPT_REPAIR_BAGS = "Free bag slots, or fewer",
	OPT_REAGENTS = "Remind me when my reagents run low (candles for the Prayers, Light Feathers for Levitate), unless I have %s",
	OPT_GATHER = "Herbalism or Mining: remind me to turn on %s or %s out in the world",
	OPT_WARN_TIME = "Warn before it ends (minutes)",
	OPT_IN_COMBAT = "Also in combat (all of them up top)",
	OPT_CLICK = "Click a reminder to cast it on me (out of combat)",
	BUFFS_HINT = "Above your character, all together: grey when missing, in colour with their time in their last minutes. In Forever Fortitude and Divine Spirit last an hour, and the trainer teaches Divine Spirit from level 30. A Prayer counts too, but a click casts the spell without a candle.",
	SEC_FOOD = "Food",
	OPT_FOOD_ON = "A small reminder when I'm not Well Fed (+5% XP from kills)",
	SEC_SHIELD = "Power Word: Shield",
	OPT_SHIELD = "A bar with what's left of the %s on me",
	OPT_SHIELD_WIDTH = "Width",
	OPT_SHIELD_HEIGHT = "Height",
	OPT_SHIELD_TEXT = "Show how much it still absorbs",
	OPT_SHIELD_TIME = "Show the seconds it has left",
	OPT_SHIELD_ICON = "The shield's icon beside it",
	OPT_SHIELD_COLOR = "Colour of %s",
	OPT_SHIELD_POTIONS = "Protection potions too, in their school's colour",
	OPT_WEAKENED = "%s at its right end: when I can be shielded again",
	SHIELD_HINT = "Move it over the game's own bars with the Move displays button. Your shield on you shows in combat too, and so does a potion as you drink it; one you put on someone else doesn't count. Divine Aegis, Contingency Plan, another priest's shield or any other it only knows out of combat, by your buffs. The game only gives the total of every shield on you: with two at once it shows both, in the colour of the last one.",
	SEC_MANA = "Mana regeneration",
	OPT_MANA = "A bar for the five-second rule: when your mana comes back",
	OPT_MANA_TEXT = "Show the seconds left, and what each tick gives",
	OPT_MANA_TICKS = "Then fill it up to each tick (every 2 seconds)",
	OPT_MANA_LABEL = "MP5 beside it: grey while waiting, green while it comes back",
	OPT_MANA_WAIT_COLOR = "Its colour while you wait",
	OPT_MANA_REGEN_COLOR = "Its colour while your mana comes back",
	MANA_HINT = "A spell that costs mana stops your Spirit regen for 5 seconds, and each one starts them again. Grey: waiting. Blue: your mana is coming back. Wands cost no mana. Meditation and Spirit Tap let half of it go on while you cast.",
	SEC_DISTANCE = "Distance",
	OPT_RANGE_ON = "Show the range to your target",
	OPT_ONLY_COMBAT = "Only in combat",
	OPT_SHOW_STATE = "Show the state under the number",
	OPT_FAR = "Glow in the last 5 yards of your reach",
	OPT_RANGE_SPELL = "Spell that measures it",
	RANGE_SPELL_AUTO = "The last one you cast",
	SEC_LOOK = "Look",
	OPT_DISPLAY = "Show",
	DISPLAY = { number = "One number (32 yd)", bracket = "Between two checks (30-35 yd)" },
	OPT_UNITS = "Units",
	UNITS = { yards = "Yards", meters = "Metres" },
	OPT_FONT = "Font",
	FONTS = { fredoka = "Fredoka", changa = "Changa", game = "The game's" },
	OPT_STYLE = "Style",
	STYLE = { text = "Number", icon = "Colour square", both = "Both" },
	OPT_POSITION = "Where",
	POSITION = { plate = "On the target's nameplate", free = "Where I put it" },
	OPT_PLATE_SIDE = "Side of the nameplate",
	PLATE_SIDE = { top = "Above", bottom = "Below", left = "Left", right = "Right" },
	OPT_PLATE_GAP = "Distance from the nameplate",
	OPT_SIZE = "Size",
	PREVIEW_HINT = "Click a state to change its colour",
	SEC_THREAT = "Aggro in groups",
	OPT_THREAT = "Warn me before I pull aggro off the tank",
	OPT_THREAT_PCT = "From (% of the tank's threat)",
	THREAT_HINT = "Solo you always have the aggro, so this only shows in a group. Heals draw aggro too.",
	UNLOCK = "Move displays",
	LOCK = "Lock displays",
	OPT_MINIMAP_BUTTON = "Minimap button",

	-- Minimap button
	TIP_LEFT = "Left click: options",
	TIP_RIGHT_UNLOCK = "Right click: move the displays",
	TIP_RIGHT_LOCK = "Right click: lock the displays",
	TIP_DRAG = "Drag: move this button",
	TIP_CANDLES = "%s: %d",

	HELP = {
		"|cffffffffPriestGod|r |cffffd166commands:|r",
		"  /priestgod  - options (or click the minimap button)",
		"  /priestgod unlock | lock  - move the displays",
		"  /priestgod meters | yards  - the range in metres or yards",
		"  /priestgod range  - what each range check says about your target",
		"  /priestgod buffs  - what the addon sees of your buffs",
		"  /priestgod procs  - try the proc animations and see which ones your talents give",
		"  /priestgod wand  - try the wand's swing timer",
		"  /priestgod cooldowns  - try the pulse of a cooldown back",
		"  /priestgod dots  - try the timers on your target",
		"  /priestgod silence  - try the Silence ready alert",
		"  /priestgod respec  - when the talent reset price drops",
		"  /priestgod button  - show or hide the minimap button",
	},
}

if GetLocale() == "esES" or GetLocale() == "esMX" then
	L.SUBTITLE = "Mejoras para sacerdotes"
	L.NOT_IN_COMBAT = "no en combate: vuelve a probar cuando acabe la pelea."
	L.ONLY_PRIESTS = "es para sacerdotes: con este personaje no enseña nada salvo sus opciones y su botón del minimapa."
	L.UNLOCKED = "avisos desbloqueados: arrástralos donde quieras. /sacerdote bloquear cuando acabes."
	L.LOCKED = "avisos bloqueados."

	L.BUFFS_NAME = "Avisos"
	L.FOOD_NAME = "Comida"
	L.FOOD_MISSING = "Sin exp de comida"
	L.CLICK_CAST = "Clic: lanzártelo"
	L.CLICK_FOOD = "Clic: tu comida de exp"
	L.CLICK_EAT = "Clic: comerla"
	L.NO_XP_FOOD = "No llevas comida de exp"
	L.WELL_FED = "Bien alimentado"
	L.FOOD_STOCK = "comida de exp en tus bolsas: %s"
	L.FOOD_NONE = "ninguna"
	L.BUFFS_REPORT = "entereza: %s; fuego interno: %s; espíritu divino: %s; bufo de comida: %s."
	L.BUFFS_SEEN = "bufos que llevas: %s"
	L.BUFFS_HIDDEN = "el juego esconde tus bufos en combate: vuelve a probar fuera de él."
	L.BUFF_LEFT = "%s, le quedan %s"
	L.BUFF_ON = "%s, sin final"
	L.BUFF_NONE = "sin poner"
	L.BUFF_UNKNOWN = "aún sin ver"
	L.BUFF_NOT_KNOWN = "sin aprender"
	L.FOOD_OFF = "no"
	L.FOOD_MAX_LEVEL = "no (a tu nivel ya no ganas experiencia)"

	L.SHIELD_NAME = "Escudo"
	L.MANA_NAME = "Regen. de maná"
	L.WAND_NAME = "Varita"
	L.PULSE_NAME = "Cooldown listo"
	L.DOTS_NAME = "En tu objetivo"
	L.INTERRUPT_NAME = "Interrupción"

	L.RANGE = {
		melee = "Cuerpo a cuerpo",
		nova = "Cerca (Nova Sagrada)",
		ranged = "A distancia",
		far = "Al límite",
		out = "Fuera de alcance",
	}
	L.RANGE_NO_TARGET = "no tienes objetivo."
	L.RANGE_REPORT = "%s a %d-%d yd; %s llega a %d yd y dice %s."
	L.RANGE_STEPS = "comprobaciones: "
	L.RANGE_LOADING = "(faltan por cargar algunos objetos de distancia)"
	L.RANGE_YES = "sí"
	L.RANGE_NO = "no"
	L.UNITS_SET = "distancia en %s."
	L.THREAT = "AGRO %d%%"
	L.THREAT_PULLED = "¡TIENES EL AGRO!"
	L.THREAT_NAME = "Agro"

	L.PROCS_NAME = "Animaciones de procs"
	L.PROCS_WATCHING = "%s: vigilando los hechizos %s."
	L.PROCS_NOT_READY = "%s aún no está montado: el addon lo monta fuera de combate."
	L.PROCS_REFUSED = "el juego no aceptó las animaciones de %s, así que no saldrán."
	L.PROCS_NO_TALENT = "%s: tus talentos no lo dan, así que no se vigila."

	L.TAB_BUFFS = "Recordatorios"
	L.TAB_RANGE = "Distancia"
	L.TAB_THREAT = "Agro"
	L.TAB_PROCS = "Procs"
	L.TAB_WAND = "Varita"
	L.TAB_COMBAT = "Combate"
	L.SEC_COOLDOWNS = "Cooldowns que vuelven"
	L.OPT_COOLDOWNS = "Su icono en grande en el centro cada vez que uno de estos vuelve"
	L.OPT_COOLDOWNS_SIZE = "Tamaño"
	L.OPT_COOLDOWNS_ALPHA = "Intensidad (%)"
	L.OPT_COOLDOWNS_COLOR = "Color del destello de detrás"
	L.COOLDOWNS_HINT = "Aparece de golpe y se desvanece en menos de un segundo, uno tras otro si vuelven dos a la vez. Solo los hechizos que conoces; los de tu raza van al final de la lista. En combate Forever esconde cuánto le falta a un hechizo, pero no si está en reutilización, así que también sale en las peleas, y la reutilización global no cuenta."
	L.SEC_DOTS = "En tu objetivo"
	L.OPT_DOTS = "Tus efectos sobre el objetivo, con sus segundos"
	L.OPT_DOTS_SIZE = "Tamaño de los iconos"
	L.DOTS_HINT = "Solo los tuyos y de los hechizos que conoces, en una fila que colocas con Mover avisos. Alma debilitada sale en un aliado al que escudaste: cuándo puedes volver a escudarlo. Forever esconde los perjuicios de tu objetivo en combate, así que los dibuja el propio juego. No van pegados a la placa: en combate el juego no deja mover lo que dibuja él."
	L.SEC_INTERRUPT = "Silencio listo"
	L.OPT_INTERRUPT = "Cuando mi objetivo enemigo lanza algo y tengo %s listo y a mano, su icono junto a la placa"
	L.OPT_INTERRUPT_SIZE = "Tamaño"
	L.INTERRUPT_HINT = "Silencio es un talento de Sombras: sin él esto no sale nunca. El juego dice cuándo empieza y acaba de lanzar tu objetivo, también en combate; un hechizo que no se puede interrumpir no cuenta, si el juego lo dice. Sin placa, sale donde lo pongas con Mover avisos."
	L.OPT_SHADOWFORM_COMBAT = "%s que falta también en combate (la forma equivocada para Sombras)"
	L.SEC_WAND = "Barra de golpe de la varita"
	L.OPT_WAND = "Una barra para %s con la varita"
	L.OPT_WAND_WIDTH = "Ancho"
	L.OPT_WAND_HEIGHT = "Alto"
	L.OPT_WAND_TIME = "Segundos hasta el siguiente disparo"
	L.OPT_WAND_ICON = "El icono de tu varita a la izquierda"
	L.OPT_WAND_COLOR = "Su color"
	L.OPT_WAND_TEST = "Verla disparar"
	L.WAND_HINT = "Empieza apagada, se enciende al acercarse el disparo y destella al salir. Sale mientras disparas y un momento después, y se pone gris si tu objetivo está fuera de alcance. Forever le dice al juego cada disparo, también en combate. Muévela con Mover avisos."
	L.SEC_RESPEC = "Instructor de clase"
	L.OPT_RESPEC = "Cuándo baja el precio de reiniciar talentos, bajo la ventana del instructor"
	L.RESPEC_HINT = "Blizzard no lo publica: los jugadores cuentan que sube un escalón con cada reinicio (1, 5, 10 y luego 5 g más hasta 50 g) y baja uno por cada semana desde el último. El precio que pide el instructor es el real."
	L.RESPEC_TITLE = "Reinicio de talentos"
	L.RESPEC_CLASS = "Talentos de clase"
	L.RESPEC_LEGACY = "Talentos de legado"
	L.RESPEC_LAST = "El último, hace %s, por %s"
	L.RESPEC_NOW = "Ahora: %s"
	L.RESPEC_NOW_ABOUT = "Ahora: unos %s"
	L.RESPEC_DROPS = "Baja a %s %s (en %s)"
	L.RESPEC_LOWEST = "Ya está en lo más bajo"
	L.RESPEC_ASKED = "El instructor te pidió %s hace %s"
	L.RESPEC_UNKNOWN = "%s aún no sabe cuándo reiniciaste por última vez: lo apunta la próxima vez que pagues uno."
	L.RESPEC_TODAY = "hoy a las %s"
	L.RESPEC_TOMORROW = "mañana a las %s"
	L.RESPEC_ON = "el %s a las %s"
	L.RESPEC_WEEKDAYS = { "domingo", "lunes", "martes", "miércoles", "jueves", "viernes", "sábado" }
	L.RESPEC_MINUTES = "%d min"
	L.RESPEC_HOURS = "%d h"
	L.RESPEC_DAYS = "%d días"
	L.SEC_PROCS_LOOK = "Todos"
	L.OPT_PROC = "Una animación a tu alrededor mientras dure %s"
	L.OPT_PROC_COLOR = "Su color"
	L.OPT_PROCS_SIZE = "Tamaño (%)"
	L.OPT_PROCS_X = "Izquierda o derecha"
	L.OPT_PROCS_Y = "Abajo o arriba"
	L.OPT_PROCS_GAP = "Separación entre los dos lados"
	L.OPT_PROCS_ALPHA = "Intensidad del destello al salir (%)"
	L.OPT_PROCS_CALM = "Intensidad después, mientras dura (%)"
	L.OPT_PROCS_TIMER = "Los segundos que les quedan"
	L.OPT_PROCS_TIMER_SIZE = "Tamaño del número"
	L.OPT_PROCS_TEST = "Ver cómo queda"
	L.TRY = "Probar"
	L.PROC_SPIRIT_HINT = "Sombras. Al matar, tu Espíritu se duplica 15 segundos y la mitad de tu regeneración de maná sigue mientras lanzas. Columnas de luz doradas que suben a tus lados, con sus segundos debajo."
	L.PROC_DARK_HINT = "Sombras, talento de Forever. Explosión mental o Tortura mental completa: +15 % de Espíritu 10 segundos. Sale casi en cada Explosión mental, así que es tenue: columnas violetas finas, más cerca, sin segundos."
	L.PROC_FOCUS_HINT = "Disciplina. Tu siguiente hechizo no gasta maná y tiene más probabilidad de crítico. Una aureola azul pálido que gira sobre tu cabeza hasta que lanzas algo: no tiene segundos."
	L.PROC_FOCUSED_HINT = "Disciplina (Martyrdom). Tras recibir un crítico, 6 segundos sin perder tiempo de lanzamiento por el daño. Un aro de luz a tus pies, con sus segundos en el centro."
	L.PROC_INFUSION_HINT = "Disciplina. +20 % de daño y sanación con hechizos 15 segundos, tuya o de otro sacerdote. Un resplandor cálido a tu alrededor, con sus segundos sobre tu cabeza."
	L.PROC_NO_TALENT = "Tus talentos no lo dan ahora: sale cuando lo aprendas."
	L.PROCS_HINT = "Cada uno solo con su talento. Un destello al salir y después una versión más tranquila mientras dura. Las muestra el propio juego, así que también salen en combate; lo que cambies en una pelea se aplica al acabar. También puedes arrastrarlas con el botón Mover avisos."
	L.SEC_BUFFS = "Tus bufos"
	L.OPT_BUFFS_ON = "Recordarme los bufos que me faltan"
	L.OPT_BUFF_OR = "%s (o %s)"
	L.OPT_SHADOW = "%s (o %s), para donde la necesites"
	L.OPT_RACIAL = "%s o %s: el de tu raza (no-muerto o trol)"
	L.OPT_SHADOWFORM = "%s, con su talento, cuando no la llevo"
	L.SEC_GATHER = "Rastreo de recolección"
	L.SEC_REAGENTS = "Reactivos"
	L.SEC_GROUP_BUFFS = "Tu grupo"
	L.OPT_GROUP_BUFFS = "Mis bufos que le faltan a alguien del grupo, con cuántos: un clic se lo lanza al primero a mano (fuera de combate)"
	L.SEC_REPAIR = "Equipo y bolsas"
	L.OPT_REPAIR = "Avisarme cuando mi equipo se gaste o mis bolsas se llenen; un vendedor que repara dice cómo está"
	L.OPT_REPAIR_LOW = "Equipo por debajo de (%)"
	L.OPT_REPAIR_BAGS = "Huecos libres en las bolsas, o menos"
	L.OPT_REAGENTS = "Avisarme cuando me queden pocos reactivos (velas para las Oraciones, Plumas ligeras para Levitar), salvo si tengo %s"
	L.OPT_GATHER = "Herboristería o Minería: recordarme poner %s o %s fuera de mazmorras"
	L.OPT_WARN_TIME = "Avisar antes de que se acabe (minutos)"
	L.OPT_IN_COMBAT = "También en combate (todos arriba)"
	L.OPT_CLICK = "Hacer clic en un recordatorio para lanzármelo (fuera de combate)"
	L.BUFFS_HINT = "Sobre tu personaje, todos juntos: en gris si te faltan, en color con su tiempo en sus últimos minutos. En Forever la Entereza y el Espíritu divino duran una hora, y el Espíritu divino lo enseña el instructor desde el nivel 30. También vale una Oración, pero el clic lanza el hechizo que no gasta vela."
	L.SEC_FOOD = "Comida"
	L.OPT_FOOD_ON = "Un aviso pequeño cuando no llevo Bien alimentado (+5% de exp por muerte)"
	L.SEC_SHIELD = "Palabra de poder: escudo"
	L.OPT_SHIELD = "Una barra con lo que le queda a la %s que llevo"
	L.OPT_SHIELD_WIDTH = "Ancho"
	L.OPT_SHIELD_HEIGHT = "Alto"
	L.OPT_SHIELD_TEXT = "Mostrar cuánto absorbe todavía"
	L.OPT_SHIELD_TIME = "Mostrar los segundos que le quedan"
	L.OPT_SHIELD_ICON = "El icono del escudo al lado"
	L.OPT_SHIELD_COLOR = "Color de %s"
	L.OPT_SHIELD_POTIONS = "También las pociones de protección, del color de su escuela"
	L.OPT_WEAKENED = "%s a su derecha: cuándo pueden volver a escudarme"
	L.SHIELD_HINT = "Ponla encima de las barras del juego con el botón Mover avisos. Tu escudo sobre ti sale también en combate, y una poción al bebértela; el que le pones a otro no cuenta. La Égida divina, el Plan de contingencia, el escudo de otro sacerdote o cualquier otro solo los reconoce fuera de combate, por tus bufos. El juego solo da el total de todos los escudos que llevas: con dos a la vez sale la suma, del color del último."
	L.SEC_MANA = "Regeneración de maná"
	L.OPT_MANA = "Una barra para la regla de los 5 segundos: cuándo vuelve tu maná"
	L.OPT_MANA_TEXT = "Mostrar los segundos que faltan y lo que da cada tick"
	L.OPT_MANA_TICKS = "Después, llenarla hasta cada tick (cada 2 segundos)"
	L.OPT_MANA_LABEL = "MP5 al lado: gris mientras esperas, verde mientras vuelve"
	L.OPT_MANA_WAIT_COLOR = "Su color mientras esperas"
	L.OPT_MANA_REGEN_COLOR = "Su color mientras vuelve el maná"
	L.MANA_HINT = "Un hechizo que gasta maná corta la regeneración del Espíritu 5 segundos, y cada uno los vuelve a empezar. Gris: esperando. Azul: el maná vuelve. La varita no gasta maná. Meditación y Spirit Tap dejan que la mitad siga mientras lanzas."
	L.SEC_DISTANCE = "Distancia"
	L.OPT_RANGE_ON = "Mostrar la distancia a tu objetivo"
	L.OPT_ONLY_COMBAT = "Solo en combate"
	L.OPT_SHOW_STATE = "Mostrar el estado debajo del número"
	L.OPT_FAR = "Brillar en las últimas 5 yardas de tu alcance"
	L.OPT_RANGE_SPELL = "Hechizo que la mide"
	L.RANGE_SPELL_AUTO = "El último que lanzaste"
	L.SEC_LOOK = "Aspecto"
	L.OPT_DISPLAY = "Mostrar"
	L.DISPLAY = { number = "Un número (32 yd)", bracket = "Entre dos comprobaciones (30-35 yd)" }
	L.OPT_UNITS = "Unidades"
	L.UNITS = { yards = "Yardas", meters = "Metros" }
	L.OPT_FONT = "Letra"
	L.FONTS = { fredoka = "Fredoka", changa = "Changa", game = "La del juego" }
	L.OPT_STYLE = "Estilo"
	L.STYLE = { text = "Número", icon = "Cuadrado de color", both = "Los dos" }
	L.OPT_POSITION = "Dónde"
	L.POSITION = { plate = "En la placa del objetivo", free = "Donde yo la ponga" }
	L.OPT_PLATE_SIDE = "Lado de la placa"
	L.PLATE_SIDE = { top = "Encima", bottom = "Debajo", left = "Izquierda", right = "Derecha" }
	L.OPT_PLATE_GAP = "Separación de la placa"
	L.OPT_SIZE = "Tamaño"
	L.PREVIEW_HINT = "Haz clic en un estado para cambiar su color"
	L.SEC_THREAT = "Agro en grupo"
	L.OPT_THREAT = "Avisarme antes de quitarle el agro al tanque"
	L.OPT_THREAT_PCT = "Desde (% de la amenaza del tanque)"
	L.THREAT_HINT = "Solo siempre tienes tú el agro, así que esto solo sale en grupo. Las curas también dan agro."
	L.UNLOCK = "Mover avisos"
	L.LOCK = "Bloquear avisos"
	L.OPT_MINIMAP_BUTTON = "Botón del minimapa"

	L.TIP_LEFT = "Clic izquierdo: opciones"
	L.TIP_RIGHT_UNLOCK = "Clic derecho: mover los avisos"
	L.TIP_RIGHT_LOCK = "Clic derecho: bloquear los avisos"
	L.TIP_DRAG = "Arrastrar: mover este botón"

	L.HELP = {
		"|cffffd166Comandos de|r |cffffffffPriestGod|r|cffffd166:|r",
		"  /sacerdote  - opciones (o clic en el botón del minimapa; también /priestgod)",
		"  /sacerdote desbloquear | bloquear  - mover los avisos",
		"  /sacerdote metros | yardas  - la distancia en metros o en yardas",
		"  /sacerdote rango  - qué dice cada comprobación de distancia de tu objetivo",
		"  /sacerdote bufos  - lo que el addon ve de tus bufos",
		"  /sacerdote luz  - probar las animaciones de los procs y ver cuáles te dan tus talentos",
		"  /sacerdote varita  - probar la barra de golpe de la varita",
		"  /sacerdote cd  - probar el aviso de un cooldown que vuelve",
		"  /sacerdote objetivo  - probar los temporizadores en tu objetivo",
		"  /sacerdote silencio  - probar el aviso de Silencio listo",
		"  /sacerdote talentos  - cuándo baja el precio de reiniciar talentos",
		"  /sacerdote boton  - mostrar u ocultar el botón del minimapa",
	}
end

ns.L = L
