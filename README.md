# PriestGod

Addon de mejoras para sacerdotes en WoW Forever, hermano de HunterGod y MageGod, con la misma ventana de opciones en el blanco del sacerdote y un acento dorado para que se lea sobre fondos claros. La 1.0.0 hace esto:

- La fila de avisos sigue el diseño de HunterGod (`Reminders.lua`), base común de la familia desde el 2026-11-26: iconos de 40, quietos, con un marco negro de un píxel real (`Edges`), centrados sobre un punto y movidos juntos (clave `reminders`). El clic es un botón seguro encima de cada icono, solo fuera de combate.
- Recuerda los bufos que te faltan: Palabra de poder: entereza (vale también Oración de entereza), Fuego interno, Espíritu divino (y Oración de espíritu) y, si quieres, Protección contra las Sombras (y su Oración). Los muestra en gris cuando no los llevas y en color, con lo que les queda, en sus últimos minutos. Con un clic se lanzan sobre ti, fuera de combate; el clic lanza el hechizo de un objetivo, que no gasta vela.
- En Forever la Entereza y el Espíritu divino duran una hora, y el Espíritu divino lo enseña el instructor desde el nivel 30 (rangos a 40, 50 y 60): ya no es talento. Fuego interno sigue en 10 min o 20 cargas.
- En combate los bufos son secretos: lo que lanzas cuenta como puesto en ti. Fuego interno siempre; la Entereza y el Espíritu, solo si te faltaban (si no, es que se lo pones a otro).
- En la fila también van la Forma de las Sombras (con su talento, si no la llevas), el bufo de tu raza (Touch of Weakness o Shadowguard) y el rastreo de recolección: `Gathering.lua`, el mismo archivo que MageGod, saca Buscar hierbas o Buscar minerales fuera de instancias y vuelos si eres herborista o minero y no llevas ninguno.
- Reactivos bajos con `Reagents.lua`, el archivo común de la familia, en la lista pequeña junto al chat y fuera de combate: velas para las Oraciones y Plumas ligeras para Levitar. Con Reagent Economy no avisa. Un vendedor que tenga el que te falta lo dice en el chat. Los rangos de un mismo hechizo se distinguen solo por su ID (`KnowsRank`, `Shared`): por nombre, el libro de hechizos da por sabido cualquier rango. El arreglo salió de aquí y ya está en el original de MageGod.
- Bufos del grupo (`GroupBuffs.lua`, común): la Entereza, la Protección contra las Sombras y el Espíritu divino (con sus Oraciones) que le faltan a alguien del grupo, en la fila con el número en su esquina; el botón seguro lleva `unit` = el primero a mano, y sin nadie a mano no hay clic. Solo fuera de combate.
- Equipo y bolsas (`Repair.lua`, común): en la lista junto al chat, con deslizadores para el porcentaje y los huecos; un vendedor que repara lo dice en el chat.
- `Respec.lua`, `Gathering.lua`, `Reagents.lua`, `GroupBuffs.lua` y `Repair.lua` son iguales byte a byte en toda la familia. No se cambian aquí: se le piden a la sesión principal, que los cambia en el original de MageGod para todos.
- Un aviso pequeño cuando no llevas Bien alimentado (+5 % de exp por muerte en Forever). Con un clic, la comida de tus bolsas que lo da.
- Una barra con lo que le queda a la Palabra de poder: escudo que llevas, con el estilo de la del MP5. Forever esconde cuánto absorbe y de quién es el escudo; el addon sabe que es tuyo porque el absorbe sobre ti cambia justo cuando lo lanzas (el evento llega aunque el número sea secreto). El que le pones a otro no cambia nada sobre ti. Mientras dura uno tuyo, otro no puede caer en ti (Alma debilitada), así que un golpe justo al escudar al tanque no lo reinicia.
- La barra tiene una tabla `SHIELDS`, como la de MageGod, con un color para cada escudo (`shield.colors`):
  - Palabra de poder: escudo;
  - Égida divina (431624, 12 s);
  - el escudo del Plan de contingencia del gnomo (1277463-1277467, 15 s);
  - las pociones de protección (2 min, solo por ID; opción `potions`).
  Una poción arranca al bebértela (UNIT_SPELLCAST_SUCCEEDED, 0,2 s después). La Égida, el Plan y el escudo de otro sacerdote se reconocen fuera de combate por tus bufos. El juego solo da el total de los escudos.
- A la derecha de la barra, Alma debilitada con la cuenta atrás del propio juego: un `AuraContainer` en tus perjuicios con su `Cooldown`, como el contador de Trampa congelante de HunterGod.
- La barra de la regla de los 5 segundos, igual que en MageGod.
- La barra de golpe de la varita (`Wand.lua`), pedida para mago, sacerdote y brujo. Sale de `HunterGod/Swing.lua` con una sola barra, la de distancia, y sin la marca de los 0,5 s:
  - `PLAYER_SWING` con tipo 2 y la duración del juego; se descartan los valores secretos.
  - Si no llega para la varita, la sostienen `START_AUTOREPEAT_SPELL` y `STOP_AUTOREPEAT_SPELL` y cada lanzamiento de Disparar (5019) a la velocidad de `UnitRangedDamage`. Un Disparar a menos de 0,25 s de un `PLAYER_SWING` cuenta como el mismo tiro.
  - Se pone gris fuera de alcance, con `C_SwingTimer` o el alcance de Disparar.
  - Pestaña Varita en las opciones, clave `wand` en Mover avisos, y `/priestgod wand`.
- Procs con animación propia, pequeños por defecto (40 %, 60 % al saltar y 20 % mientras duran, como HunterGod 1.5.1), cada uno solo si llevas su talento (`AuraContainer` en tus bufos, animaciones que reproduce el juego): Spirit Tap (15271, talento 15270) columnas doradas; Dark Inspiration (1326168, talento 1326159) columnas violetas finas y tenues, sin segundos; Foco interno (14751) aureola sobre la cabeza, sin segundos; Focused Casting (27828, talento Martyrdom 14531) aro en el suelo; Infusión de poder (10060, sin talento: te la puede dar otro) resplandor. Las texturas salen de `tools/make_light.py`. Sin animar, porque no dejan bufo en ti o no se encontró: Renewed Hope, Égida divina, Blessed Recovery, Inspiración, Shadow Weaving, Abrazo vampírico, Blackout y la Nova Sagrada gratis (Searing Light).
- La distancia al objetivo con Castigo, Explosión mental, Palabra de las Sombras: dolor o Tortura mental (20 yd), con los +20 % de Holy Reach y Shadow Reach, y el aviso de agro en grupo.
- Cooldowns que vuelven (`Cooldowns.lua`): el pulso de `MageGod/Pulse.lua` para una lista con un interruptor cada uno: Alarido psíquico, Desvanecerse (apagado), Foco interno, Infusión de poder, Silencio, Custodia contra el miedo (de base en Forever), Palabra de las Sombras: Muerte (apagada) y los raciales con reutilización de las tablas de Forever. Solo los que conoces (el rango mejor, por `IsPlayerSpell`). `isActive` es público en combate, la global no cuenta y dos a la vez van en cola.
- Temporizadores en el objetivo (`Dots.lua`): un `AuraContainer` por efecto en "target", `HARMFUL|PLAYER` (o `HARMFUL` si el juego no acepta el filtro), como la Marca de la muerte de RogueGod, con `SetIcon`, `SetDurationText` y `SetApplicationCount` (Shadow Weaving, debuff 15258, talento 15257). `UpdateAllAuras` al cambiar de objetivo. Solo los hechizos que conoces; en una fila centrada en su propio sitio (`dots`), no en la placa: en combate el juego no deja mover lo que dibuja.
- Silencio listo (`Interrupt.lua`): eventos `UNIT_SPELLCAST_*` del objetivo (con `pcall`) y `UnitCastingInfo` / `UnitChannelInfo` al cambiar de objetivo. Un valor secreto cuenta como que lanza; no interrumpible solo si el juego lo dice. Silencio listo por `isActive` (la global cuenta como lista) y a mano salvo que `IsSpellInRange` diga que no. Es un marco normal: va pegado a la placa, a la izquierda de su barra de vida.
- Forma equivocada: la Forma de las Sombras que falta sale también en combate (`shadowformCombat`).
- El precio de reiniciar talentos en el instructor (`Respec.lua`, el de HunterGod y MageGod; ahora la clase sale del nombre del addon y el color de `ns.ACCENT`).

## Carpetas

- `PriestGod/`: el addon tal como se instala en `_forever_\Interface\AddOns`. En este PC esa carpeta es una unión (junction) a esta, así que los cambios llegan al juego sin copiar nada: con `/reload` basta, salvo una carpeta nueva, que pide reiniciar el juego.
- `tools/`: `test_addon.py` (pruebas con lupa), `make_light.py` (las texturas de la luz; necesita pillow), `build_zip.py` (el zip) y `publish.py` (la subida a CurseForge).
- `curseforge/`: el logo, la descripción de la página y las notas de cada versión.
- `release/`: los zips, que no van al repositorio.

El logo y el icono salen de `ClassGods\make_logos.py` (cetro con sol).

## Probar

`python -I tools/test_addon.py PriestGod enUS` y lo mismo con `esES`.

En el juego: `/priestgod bufos` dice lo que el addon ve, `/priestgod rango` qué dice cada comprobación de distancia y `/priestgod procs` (o `luz`) enseña las columnas de luz y qué hechizos vigila.

## Sacar una versión nueva

1. Cambia `## Version:` en `PriestGod/PriestGod.toc` y añade su entrada en `curseforge/changelog.md`.
2. Pasa las pruebas en los dos idiomas.
3. Haz commit, crea la etiqueta `v<versión>` y súbela (`git push origin main v<versión>`). GitHub Actions (`.github/workflows/release.yml`) prueba el addon y lo sube a CurseForge con su nota de cambios (`tools/publish.py`, con la clave de CurseForge en el secreto `CF_API_KEY` del repositorio y el proyecto en `## X-Curse-Project-ID` del TOC: 1832588). Para ver el zip sin subirlo: `python -I tools/build_zip.py` o `python -I tools/publish.py --dry-run`.

La descripción de la página de CurseForge (`curseforge/description.md`) no la sube `publish.py`: se pega a mano.
