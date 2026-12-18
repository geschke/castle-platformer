# CLAUDE.md – Castles and Things (Untertitel „Arnold Takes a Walk“)

Projektkontext für Claude. Der Besitzer heißt Ralf. Gespräch und CLAUDE.md: Deutsch. README und `docs/` sowie `tools/rooms/README.md`: **Englisch** (Git-Repo, öffentlich).
**Doku aktuell halten:** Ändert sich eine Steuerung, ein Ordner, ein Befehl, der Speicherort, die Gebäudeliste oder das Objektzeilenformat, passt Bro im selben Schritt `README.md` (Spielerseite: Steuerung, Gebäude, Speichern), `docs/DEVELOPMENT.md` (Aufbau, Befehle, Export), `docs/TESTING.md` (Tests, Debug) bzw. `tools/rooms/README.md` an. Spieleranleitung in der ZIP: `tools/export/README-PLAYER.txt` (EN+DE). Keine private E-Mail-Adresse in README oder docs.
**Kommentare im Quelltext: Englisch.** **Alle Ausgaben (Spieltexte, Meldungen, Logs, Test-Ausgaben): Englisch.**
Mehrsprachigkeit: Der englische Satz im Code ist der Schlüssel (`tr()`), Deutsch steht in `translations/de.po`
(siehe Architektur „Übersetzung“). Neue sichtbare Texte immer auch in `castle.pot` und `de.po` eintragen.
Bezeichner und Daten-IDs ebenfalls Englisch (z. B. Schlüsselfarben `red`, `blue`).

## Vision

- 2D-Plattformer für Gelegenheitsspieler, Inspiration: Midnight Mansion (Einzelentwickler-Klassiker).
- Kurze Sitzungen (10 bis 30 Minuten), keine Story, keine große Einarbeitung, faire Gegner.
- Ein großes Schloss zum Erkunden: Schlüssel und Türen, Geheimgänge, die man entdecken muss.
  Bildschirmgroße Räume, kein Scrolling. Auch Räume im Freien (Burghof, Außenanlagen).
- Spielmodi (u. a. ein Entspannungsmodus ohne Gegner), siehe Abschnitt "Beschlossene Regeln".
- Komplett offline, Einzelspieler. Kein Level-Editor für Spieler (nur für Ralf, im Godot-Editor).
- Keine Level. Mehrere Gebäude unterschiedlicher Größe (Stadtschloss, Schloss, Burg), im Hauptmenü wählbar, siehe
  Abschnitt "Inventar und Gebäude". Start klein: das Stadtschloss.
- Plattform: Windows zuerst, Mac später (nur Export-Schritt, nichts Windows-Spezifisches einbauen).
- Optik: reines 2D, **zeitgemäß gemalt, keine Pixelart** (Entscheidung Ralf, 14.11.2026). Das Spiel ist
  von der Mechanik her schon retro, die Grafik darf moderner sein; Retro-Pixelart nur, weil sie gerade
  angesagt ist, will Ralf nicht. Pixelart-Variante wurde getestet und verworfen.
- Midnight-Mansion-Screenshots dienen nur als Stimmungsbild: nichts nachbauen, nicht als KI-Bildvorlage
  verwenden. Nicht jeder Raum braucht eine eigene Farbwelt, ein Tile-Satz für innen (in drei Tonstufen, siehe Architektur) und einer für außen
  reichen als Basis.
- Setting ist eine Burg: **kein Lava, keine Lianen** (nur Seile). Gefahren sind Wasserlöcher, Fallgruben,
  dunkle Abgründe, Gitter, später evtl. Strom.

## Technik und Regeln

- Godot 4.8 (Standardversion, nicht .NET), nur **GDScript**. Kein C#.
- Nur Open-Source-Werkzeuge und -Bibliotheken. Das fertige Spiel soll als Open Source veröffentlicht werden.
- KISS: lieber die einfachste Lösung, die funktioniert. Keine Framework-Bauten auf Vorrat.
- Ralf ist Webentwickler (Backend, Datenbanken). GDScript-Eigenheiten kurz erklären, wenn sie auffallen.
- Aufgebaut und getestet wurde das Gerüst mit Godot 4.3. Ralf nutzt seit 16.12.2026 4.8 (vorher 4.7). Bei Warnungen oder
  geänderten Funktionen in 4.8 bitte prüfen und anpassen.
- Kein `class_name` für Querverweise zwischen Scripts. Stattdessen Gruppen (`player`, `room`) und
  Duck-Typing, das vermeidet Probleme mit dem Klassen-Cache.

## Architektur

- **Ein Raum = eine Szene** unter `scenes/rooms/<room_id>.tscn`. Dateiname = `room_id`.
- **Ein Raum = genau ein Bildschirm** (1280×720 = 40×22,5 Kacheln, `ROOM_SIZE` in `room.gd`). Es gibt keine
  Kamera und kein Scrolling, (0, 0) ist die linke obere Bildschirmecke. Der Smoke-Test prüft, dass jeder Raum passt.
- **Türen** (`door.gd`) kennen nur `target_room`, `target_spawn` und optional `required_key`
  (`red`, `blue`, `green`, `yellow`). Spawns sind `Marker2D` unter `Spawns`, der Knotenname ist der Spawn-Name. Der Spawn einer Tür oder Treppe steht **genau auf der Tür zurück** (Arnold kommt in der Tür an,
  nicht daneben, Ralf 25.11.2026; prüft der Smoke-Test). Die Tür reagiert nur auf neues Drücken, er läuft also nicht zurück.
  Aussehen: `style` = eine der 26 Ids aus `assets/doors/doors.json` (11 Burgtüren, 15 `school_*`; nur Einträge mit `lock`, die Datei beschreibt auch
  die Gitterkacheln) oder `auto` (nur Türen des Raumthemas: Ids mit Präfix `<theme>_` gehören zu dem Thema, ohne Präfix zur Burg, siehe „Raumthemen“; stabil aus den beiden verbundenen Räumen, sortiert: **beide Seiten einer Tür sehen
  gleich aus**, Ralf 21.11.2026; der Smoke-Test prüft das für alle Räume, auch feste Stile). Gezeichnet `door_<id>_2x.png` mit halber
  Größe, **immer geschlossen**, auch aufgeschlossen (Ralf 25.11.2026: Arnold schließt jede Tür hinter sich, der Hinweis
  „E: Tür öffnen“ passt dann; die Bilder `_open` werden nicht mehr benutzt). Schlüsseltür: `KEY_TINT` 15 % Farbstich (bleibt),
  solange abgeschlossen dazu das Schild in der Schlüsselfarbe an der `lock`-Position. Werkzeugtür: Medaillon an der
  `lock`-Position, vernagelt: Bretter (beides nur, solange zu). **Rückseite:** Eine Tür ohne eigenes Schloss, deren Gegentür im Zielraum eins
  hat, zeigt dasselbe Schild, Medaillon bzw. Bretter und deren Zustand (`_find_mirror()`, liest die Zielraum-Szene einmal,
  pro Tür zwischengespeichert; `_look()`). Sie schließt nie ab; wer sie öffnet, schließt die Gegentür mit auf. Treppen siehe „Treppen“. Bilder nie zum ersten Mal in `_draw()` laden (beim Raumaufbau
  wurde das Gitter sonst weiß), sondern in `_ready()`/Setter.
  **Band-Tür** (Auftrag 39): `unlocked_style` = Aussehen nach dem Öffnen (`school_osb_taped` → `school_osb`), auf beiden Seiten setzen;
  `picture_style()` sagt, welches Bild gerade gilt. Solange zu, zeigt das Bild selbst das Schloss (kein Medaillon).
- **Spielstand** liegt komplett als Daten in `scripts/autoload/game_state.gd`. Wer neuen Zustand
  einführt, muss ihn in `to_dict()` UND `from_dict()` eintragen.
- Dinge im Raum (Türen, Schlüssel, Geheimgänge) identifizieren sich über `<room_id>/<Knotenname>`.
  Knotennamen in einem Raum deshalb eindeutig lassen und nach dem Veröffentlichen nicht umbenennen.
- **Gegner:** Das Würfelergebnis pro Raum und besiegte Gegner werden gespeichert
  (siehe "Gegner" unten). Das ersetzt die frühere Regel "Gegner starten beim Betreten neu".
- Kollisionsebenen: 1 = Welt (Blöcke), 2 = Spielfigur. Bereiche (Türen, Schlüssel, Geheimgänge) prüfen Ebene 2.
- Ursprünge: `Block` und `SecretWall` = obere linke Ecke. Spielfigur, Tür, Treppe und Spawn = Füße (unten Mitte).
- **Aussehen der Figur** (Arnold): Kindknoten `Visual` in `scenes/player.tscn` mit `scripts/player_visual.gd`.
  Am Boden und in der Luft eine Cut-out-Puppe aus den vier Teilen (`Parts`, Gelenke an den Pivots,
  Gehzyklus über die reine Funktion `walk_pose(ph)`, Phase hängt an der gelaufenen Strecke; Sprungposen über `jump_state()`/`jump_pose()`, Körper-Pivot an der Hüfte; Sturz über
  `knockdown_pose()`, Zwischenknoten `Rig` dreht um die Füße, Sterne in `knockdown_stars.gd`).
  Leiter und Seil: Einzelbilder über die reine Funktion `frame_for(kind, distance, moving)`, Anker
  (Füße bzw. Griffpunkt am Seil) auf der Figur. Liest `facing`, `climb_kind()`, `is_on_floor()`, `ROPE_HANG`.
  Größe und Tempi als Konstanten oben im Skript. Mipmaps für `assets/characters/` sind an.
  Alle Bilder der Figur liegen in einer `CanvasGroup` „Rim“ mit `assets/characters/rim_light.gdshader`: eine helle,
  schwache Randkante um die ganze Silhouette (wie Gegenlicht), damit die dunkle Hose vor dunklen Wänden lesbar bleibt
  (`RIM_COLOR` Alpha = Stärke, `RIM_WIDTH`, Entscheidung Ralf 19.11.2026 nach Vergleich mehrerer Varianten).
  **Offen, später nochmal ansehen** (Ralf 19.11.2026: „noch nicht wirklich gut, bleibt erstmal so“): Arnolds dunkle
  Hose hebt sich vom Hintergrund zu wenig ab. Randkante plus abgedunkelter Hintergrund (`BG_TINT`) sind eine
  Zwischenlösung. Ideen für später: anderer, wärmerer oder hellerer Hintergrund (andere Fotos), Kontrast über die Farbe
  statt über Abdunkeln und Kontur.
  Kletterbereich (Leiter, Seil) = obere Mitte, er reicht `height` px nach unten.
- **Treppen** nutzen `door.gd` mit `kind = stairs_up`/`stairs_down` (Szene `scenes/stairs.tscn`),
  ausgelöst mit `move_up`/`move_down`. Gleiche Daten und Schlüssel-Logik wie die Tür. Aussehen: `style` = `stone`,
  `wood`, `slate` (`STAIRS_STYLES`) oder `auto` (`stairs_style_for()`, gleiche Regel wie `style_for()`: beide Seiten gleich, unbekannte
  Id = `auto`), Bild `assets/stairs/stairs_<id>_<up|down>_2x.png` mit halber Größe in `STAIRS_RECT` (64×80 wie die Kollision), nie
  gespiegelt oder umgefärbt. Darauf ein Richtungsdreieck im freien Bereich (`_draw_stairs_arrow()`, hinauf oben links, hinunter oben
  rechts, `STAIRS_ARROW_*`), wippt ±1,5 px in Pfeilrichtung (`arrow_offset(msec)`, 1,2 s; Treppen zeichnen dafür jedes Bild neu).
  Schlüssel: `KEY_TINT` und solange zu das Schild unter dem Dreieck (`STAIRS_LOCK_AT_UP`/`_DOWN`), Werkzeug: Medaillon dort. Ohne Bild der
  alte Platzhalter mit eigenem Pfeil. Neu erzeugen nur mit Ralf (`tools/art/draw_stairs.py`, braucht OpenCV).
- **Rampe** (Treppe im Raum, `ramp.gd`, `scenes/ramp.tscn`, StaticBody2D Ebene 1, Ursprung = untere Ecke am tiefen Ende):
  `steps`, `step_width` (64 = ca. 27 Grad, 32 = 45 Grad), `step_height`, `direction` (`right` = steigt nach rechts).
  Kollision ist eine glatte Schräge (`polygon()`, ragt `EDGE_OVERLAP` 1 px in Boden und Plattform), gezeichnet werden
  feinere Stufen (`DRAWN_STEPS_PER_STEP`). Aussehen (Ralf 20.11.2026): dünne Steintreppe statt Keil, Stufen auf einer
  schrägen Platte (`THICKNESS` 20 px), darunter offen; die Kollision ist dasselbe Band, unter einer frei stehenden Treppe
  kann man durchgehen. Fläche = Mauertextur `stone_<tone>` des Raums in Welt-Koordinaten (`ramp_fill.gdshader`,
  Helligkeit über `SHADE_*`). Arnold (`player._ready()`): `FLOOR_MAX_ANGLE_DEG` 50, `FLOOR_SNAP` 16 px,
  `floor_stop_on_slope`, `floor_constant_speed`: bergab bleibt er am Boden (keine Landung, kein Fallschaden), auf der
  Rampe rutscht er nicht. Die Bodenhaftung zieht ihn auch über kleine Stufen bis 16 px hinunter. Karte: pro Stufe ein Wandstück.
  Im Generator: `/` und `\` im Raster (45 Grad) oder die Objektzeile `ramp` (flacher).
- **Leiter und Seil** sind `scenes/climbable.tscn` (`climbable.gd`, Gruppe `climbable`, `kind` = `ladder`/`rope`).
  Die Bereiche melden sich bei der Figur, die Regeln zum Greifen stehen in `player.gd` (Zustand `CLIMB`).
  Leiter am Raumrand: `exit_up_room/_spawn` bzw. `exit_down_room/_spawn`. Der Ziel-Spawn muss im
  Leiterbereich des Zielraums liegen, dann hängt die Figur bei Ankunft an der Leiter.
  Leitern brauchen einen offenen Schacht. Der Leiterkopf ist eine Einweg-Plattform (von oben trittfest),
  beim Klettern ignoriert die Figur ihn. Eine Leiter durch einen Boden endet bündig mit ihm (sonst bleibt das Loch offen und
  Arnold fällt seitlich hinein, so war es auf dem Schuldach; prüft der Smoke-Test).
- **Gefahren** (`hazard.gd`, `scenes/hazard.tscn`, Ursprung oben links, `kind` = `pit`/`water`/`grate`,
  `size`): melden `GameState.player_hurt(reset = true, "hazard")`. Der Trefferbereich beginnt `TOP_MARGIN` (8 px)
  unter der gezeichneten Oberkante, sonst streift man Gruben auf Bodenhöhe beim Laufen an der Kante oder über eine Zugbrücke. **Fallschaden** meldet `player_hurt(false, "fall")`
  (`FALL_DAMAGE_HEIGHT` in `player.gd`, gemessen vom höchsten Punkt seit Boden/Klettern).
  `main.gd` entscheidet: Leben abziehen (nur wenn der Modus es will), bei `reset` Abblenden und
  Neustart an der sicheren Position (Raum wird nicht neu gebaut), bei 0 Leben Game Over.
  Fallschaden, der ein Leben kostet, ruft `player.knock_down(game_over)`: Steuerung aus, Arnold liegt kurz
  (Zeiten in `player_visual.gd`, `knockdown_total()`), danach `KNOCKDOWN_GRACE_TIME` Schutz. Bei Game Over
  bleibt er liegen. `reset_motion()` beendet den Sturz sofort.
  Nach Fallschaden bleibt die Figur, wo sie gelandet ist. Unten aus dem Raum fallen zählt wie eine Grube.
- **Modi** stehen nur in `GameState.MODES` (Leben, ob Gefahren Leben kosten, Gegnerzahl für Schritt 3).
  `mode`, `lives` (-1 = unendlich) und `coins` sind im Spielstand; alte Stände laden als `beginner`.
  `GameState.game_over` wird nicht gespeichert und blockiert jedes Speichern (auch beim Beenden).
- **Münzen** (`coin.gd`, `scenes/coin.tscn`) wie Schlüssel über `collected_items`. HUD hört auf `stats_changed`.
  Aussehen: 8 Drehphasen `assets/items/coin_<n>_2x.png` mit halber Größe (`frame_for()`, `FRAME_RATE` 10/s, jede Münze
  startet mit zufälliger Phase, beim `drop()` schneller). Das HUD zeigt statt „Coins:“ eine kleine Münze vor der Zahl.
  Schlüssel: `key_pickup.draw_key(canvas, pos, color, k)` zeichnet `key_<color>_2x.png` (jede Farbe eigene Griffform),
  ohne Bild für eine Farbe die alte Linienzeichnung; HUD und Inventar nutzen dieselbe Funktion.
- **Inventar:** Schlüsselfarben nur in `GameState.KEY_COLORS` (Tür, Treppe und Schlüssel warnen bei unbekannter Farbe,
  der Smoke-Test prüft alle Räume). Gegenstände: Daten in `GameState.ITEMS` (`id` → `{title, text, kind}`, Arten in
  `ITEM_KINDS`), Zustand `GameState.items` (Spielstand, unbekannte ids werden beim Laden verworfen), `add_item()`/`has_item()`.
  Aufheben über `item_pickup.gd`/`scenes/item_pickup.tscn` (Ursprung Mitte, `item_id`, wie Schlüssel über `collected_items`).
  Eine Wirkung steht dort, wo sie wirkt (`has_item()`). Ansicht in `menu.gd` (`_show_inventory`), auf `I` oder aus dem
  Pausenmenü; mit `I` geöffnet pausiert sie das Spiel wie die Karte. Zeichenfunktionen `draw_key()` (key_pickup.gd) und
  `draw_icon()` (item_pickup.gd: Bild `assets/items/<id>_32.png` bei 32 px, `_64.png` größer, einmal geladen,
  Filter nearest; ohne Bild ein Säckchen) nutzen Raum, HUD und Inventar gemeinsam. Der Smoke-Test prüft, dass jeder
  Gegenstand außer `test_item` beide Bilder hat. `test_item` liegt in `test_mechanics`.
- **Essen = Boost** (`kind = food`, `eat`-Text in `ITEMS`, in allen Modi): `item_pickup.gd` isst sofort
  (`GameState.eat(portion)`), erst dann gilt es als eingesammelt. Gezählt in **Punkten** `boost_points` (0 bis `BOOST_FULL` 6,
  nicht im Spielstand, `reset_boost()` bei `reset()`/`from_dict()`): Essen `PORTION_FOOD` 2, Getränk (`"drink": true`, Cola und
  Kräuterlimonade) `PORTION_DRINK` 1, optional `"portion"` im Eintrag (`item_portion()`, `is_drink()`). Stufe = Punkte / 2, höchstens 2
  (`stage_of()`, abgeleitet als `boost_stage`), schneller über `BOOST_SPEED_FACTORS`, Klettern `BOOST_CLIMB_FACTORS`, nie unter 1,0.
  Ab 6 Punkten voll (`BOOST_STUFFED`, normales Tempo, `STUFFED_TIME` 30 s, Essen und Trinken bleiben liegen). Sprüche getrennt
  (`item_pickup.full_text(drink, refused)`): „Whoa. I'm stuffed.“ / „Whoa. I'm sloshing.“, abgelehnt „Nope. Not another bite.“ /
  „Nope. Not another drop.“. Jeder Happen oder Schluck füllt den Timer (`BOOST_STAGE_TIME` 60 s, auch bei 1 Punkt), abgelaufen eine
  Stufe (2 Punkte) tiefer, voll → 0. Reine Funktionen `eat_step(points, portion)`, `stage_of()`, `boost_decay()`, `boost_duration()`,
  `speed_factor()`, `climb_factor()`; `main._physics_process` ruft `tick_boost()` nur im laufenden Spiel. Sprung und Fallschaden
  bleiben. Wirkt in `player.gd` (`walk_factor()`, `climb_speed_factor()`). HUD unter der Statuszeile (ab 1 Punkt): „Boost“ mit zwei
  Pips und grünem Balken, „Full“ (deutsch „Voll“) mit orangem Balken.
  Stadtschloss: Pastete im Keller und Tresorraum, Hähnchenkeule im Turm, Chips in der Küche, Cola im Arbeitszimmer,
  Gummibärchen in der Galerie, Kräuterlimonade im Ballsaal (die Energydrink-Dose bleibt Kuriosität, Ralf 22.11.2026).
- **Erste-Hilfe-Täschchen** (`first_aid_kit`, `kind = heal`, `heal`-Text): gibt ein Leben zurück, wenn eines fehlt
  (`GameState.gain_life()`, Obergrenze `max_lives()`), sonst bleibt es liegen („Not hurt right now.“); bei unendlich Leben
  ein normales Sammelstück. Stadtschloss: eines, im Geheimraum der Bibliothek.
- **Kuriositäten** (`kind = curiosity`): reine Sammelstücke. Zahl pro Gebäude aus den Raumszenen
  (`map_view.curiosity_candidates(building)`, zählt `item_pickup` mit Kuriosität), gefunden = `GameState.curiosities_found()`.
  **Auslosung** (09.12.2026): nur Kuriositäten werden bei jedem neuen Spiel ausgelost, alles andere liegt immer. Von den N
  auslosbaren eines Gebäudes (`curiosity_pool()`, ohne `"always": true`: Posthorn, Zettel im Archiv) liegen N·`CURIOSITY_MIN_FACTOR`
  (0,5) bis N·`CURIOSITY_MAX_FACTOR` (1,0), mindestens eine (`draw_curiosities()` aus `main.new_game`, `curiosity_rng`,
  Testräume nie). Ergebnis `active_curiosities` (Abhol-ids) im Spielstand, alte Stände ohne den Schlüssel: alle. `item_pickup`
  entfernt sich, wenn `curiosity_active()` falsch ist; `curiosity_total()` zählt nur die dieses Spiels.
  Inventar gruppiert (erst Werkzeuge/Teile/Essen, dann „Curiosities 3/12“), Endansicht zeigt den Zähler.
  Texte stehen in `ITEMS` (Ralf liest sie gegen). Stadtschloss: eine pro Innenraum, dazu das Kürbiskissen im Schlosshof; Burgruine: DVD auf dem Dach des Bergfrieds, Steinschwein im Torhaus (oben in der Windenkammer; erst im Äußeren Hof, dort zu ähnlich gefärbt wie die Kuh, getauscht mit dem Zinnbecher).
- **Werkzeuge** (`kind = tool`, in `ITEMS` mit `missing`, `fit`, optional `consumed`): `required_item` an Hebel
  (ohne Werkzeug kein Griff, `is_broken()`), Tür (`boarded = true` zeichnet Bretter) und Gitter (ohne Hebel, E davor
  hebelt es auf, Zustand unter der eigenen id in `switches`). `GameState.use_item(id, place_id)` merkt die Stelle in
  `fitted` (Spielstand); ein `consumed`-Werkzeug (Kurbel, Zahnrad) verlässt das Inventar, der Haken bleibt.
  Stadtschloss: Haken in der Küche (Nische hinter einem Gitter zum Aufhebeln, vernagelte Tür in der Galerie zur
  Abstellkammer `palace_storeroom` #11), Kurbel im Weinkeller, der Hebel im Ballsaal braucht sie (Pflicht).
  Die Erreichbarkeitsprüfung kennt Gegenstände: jedes Werkzeug ist auffindbar, ohne die Stelle zu passieren, die es braucht.
  Optionale Felder `verb` (Hinweis an der Tür mit Werkzeug, „E: Cut the tape“), `sealed` (Hinweis ohne Werkzeug, „Taped off“) und
  `sound` (statt `item_place`). **Cuttermesser** `cutter` (Schule, bleibt im Inventar, Ton `tape_cut`) schneidet das Absperrband einer
  Tür mit `required_item = "cutter"` durch. Testraum `test_school`: Tür `Taped` oben, Gegentür `TapedBack` unten, Messer am Boden.
- **Zusammenbauen** (`kind = part`): `GameState.RECIPES` (Ergebnis → Teile). `add_item()` ruft `_assemble()`: sind alle
  Teile da, verschwinden sie und das Ergebnis kommt ins Inventar („You assembled the family crest!“), nie doppelt.
  Stadtschloss: Wappenteile in Bibliothek, Ballsaal und Turm, das Wappen öffnet die Tresortür in der Bibliothek zum
  Tresorraum `palace_vault` (#12, Bonus: Münzen, Besucherausweis, Kuchen).
- **Dunkle Räume** (`room.dark`, in der Skizze `dark: true`): `main.gd` blendet ein `CanvasModulate` (`DARK_COLOR`,
  nie ganz schwarz) ein und schaltet ein `PointLight2D` an Arnold (Verlaufstextur im Code, `LIGHT_OFFSET`). Radius
  `DARK_RADIUS_SMALL`, mit Laterne (`lantern`) `DARK_RADIUS_LANTERN`, aktualisiert bei `stats_changed`. HUD, Karte und
  Menü sind eigene Ebenen und bleiben hell. Stadtschloss: Keller und Weinkeller dunkel, Laterne in der Küchennische.
- **Feder** (`feather`): `player.fall_damage_height()` = `FALL_DAMAGE_HEIGHT * FEATHER_FALL_FACTOR` (1,5), hilft nicht
  gegen Gruben und Gegner. Stadtschloss: Balkon im Ballsaal.
- **Benutzen** (Taste `U`, Controller `B`, Aktion `use`): Gegenstände mit Feld `use` in `ITEMS` (Wort fürs Inventar,
  dort „(U: Blow)“). `GameState.usable_item()` nimmt den ersten benutzbaren im Inventar (eine Auswahl erst, wenn es
  mehrere gibt), die Wirkung steht in `player.use_item()` (ein `match`-Zweig pro Gegenstand).
  **Posthorn:** `blow_posthorn()` zeigt die Sprechblase „Ta-ta-ta-taaa!“ (`player.say()`) und ruft `scare(seconds)` auf
  jedem Gegner der Gruppe `enemy`: Läufer drehen um und laufen `SCARED_SPEED_FACTOR` schneller, Flieger fliegen ihre Bahn
  rückwärts (Uhr läuft zurück, `fposmod`), die Spinne zieht sich um `SCARE_LIFT` ihres Weges hoch. Kein Schaden, kein
  Besiegen. `POSTHORN_SCARE_TIME` 2 s, danach `POSTHORN_COOLDOWN` 6 s („Out of breath.“). Liegt einmal pro Gebäude (jedes Gebäude ist ein eigenes Spiel, prüft der Smoke-Test):
  Stadtschloss in der dunklen Ecke des Weinkellers, Burgruine in der dunklen Ecke der Höhle unter dem Absatz (Kuriosität, zählt mit), Schule in der Ecke des Tiefen Archivs.
- **Kamin** (Gag, `fireplace.gd`, `scenes/fireplace.tscn`, Area2D ohne Kollision, Ursprung Mitte unten, E): Zustände
  `empty`/`wood`/`lit` in `GameState.fitted` (`<room_id>/<Knotenname>#wood`, `#lit`). Holz (`firewood`, verbraucht)
  legt man ein, das Feuerzeug (`lighter`, bleibt) klickt nur, mit Benzin (`fuel_can`, verbraucht) Stichflamme
  (`fire_burst_*`, einmal) und danach Flammen-Schleife und additiver Schein (`fire_glow.png`). Entscheidung als reine
  Funktion `interact_result()`. Bilder in `assets/props/`. Testraum `test_hearth` (#97, Tür
  „Fireplace“ rechts in `test_ramp`). Stadtschloss (22.11.2026): Kamin im Arbeitszimmer, Holz im Schlosshof neben dem
  Holzstapel, Feuerzeug in der Küche auf der Holzplattform neben dem Sandwich, Benzin in der Abstellkammer auf einem Kistenstapel (vier Räume,
  prüft der Smoke-Test für jedes Gebäude). Burgruine (06.12.2026): Kamin im Rittersaal unter der Galerie, Holz im Äußeren Hof, Feuerzeug im
  Archiv, Benzin im Vorratskeller.
- **Eichhörnchen** (Gag, `squirrel.gd`, `scenes/squirrel.tscn`, Area2D, Ursprung Füße, **nicht** in der Gruppe `enemy`):
  sitzt (`facing`, Bilder `squirrel_idle_*`), rennt weg, wenn Arnold näher als `flee_distance` kommt (bis `flee_run`,
  Wand oder Kante), blendet aus und sitzt nach `RETURN_TIME` (8 s) wieder an seinem Platz; nichts im Spielstand.
  Seitlich berühren: nichts. Draufspringen (`player.is_stomping()`, gleiche Regel wie bei Gegnern, ohne Abpraller):
  `player_hurt(false, "squirrel")`, `main._on_player_hurt` zieht vor der Rüstung ein Leben ab (nur wenn der Modus
  Leben kostet), Toast „You stepped on a squirrel. Shame on you.“, Arnold sagt „I'm a monster.“; das Eichhörnchen
  verschwindet in einem Staubwölkchen und kommt wieder. Generator: Objektzeilen `fireplace` und `squirrel` (Knoten `Props`).
- **Klappstuhl** (`chair_spot.gd`, `scenes/chair_spot.tscn`, Area2D, Ursprung = Boden, Mitte des Stuhls, `spot_width`, Knoten unter
  `Mechanics`): unsichtbar, bis Arnold den Stuhl (`folding_chair`, Werkzeug, verbraucht) trägt, dann Hinweis „E: Unfold chair“; E ruft
  `GameState.use_item()` (Stelle in `fitted`), Sprechblase mit dem `fit`-Text, Ton `chair_unfold`, Auf-Effekt `pop_scale()`. Danach
  steht er für immer dort (`assets/props/folding_chair_open_2x.png`, halbe Größe) mit einer Einweg-Sitzfläche (`SEAT_HEIGHT` 40 px,
  Ebene 1): von unten durchspringbar, oben trittfest, seitlich kein Hindernis. Absatz dazu 120 bis 140 px über dem Stellplatz (Sprung
  ca. 108 px, mit Stuhl ca. 148). Jeder Stellplatz braucht einen eigenen Stuhl (prüft der Smoke-Test). Generator: Objektzeile
  `chair_spot`. Stadtschloss: Stuhl in der Abstellkammer, Stellplatz in der Bibliothek.
- **Wippe** (`seesaw.gd`, `scenes/seesaw.tscn`, Area2D, Ursprung = Boden unter dem Drehpunkt, `direction` = Seite des Absatzes, Knoten
  unter `Mechanics`; Entscheidung Ralf 06.12.2026): Brett auf einem liegenden Fass (`PIVOT_HEIGHT` 64). In Ruhe liegt das Ende am Absatz
  am Boden, das andere ragt `RISE` (128 px) hoch, ohne Kollision (nur Bild). Mit dem Medizinball (`medicine_ball`, Werkzeug, verbraucht)
  Hinweis „E: Place medicine ball“; E ruft `GameState.use_item()` (Stelle in `fitted`), Sprechblase mit dem `fit`-Text, Ton `seesaw_tip`,
  das Brett kippt in `TIP_TIME` 0,8 s (`plank_angle()`) und bleibt: eine Schräge (`polygon()`, Ebene 1 wie die Rampe, ca. 34 Grad,
  `RUN` 192 px) vom Boden bis bündig an die Absatzkante, der Ball liegt am unteren Ende. Steht Arnold dort, wo das Brett herunterkommt,
  steht er danach darauf (`_lift_player()`). Ohne Ball sagt Arnold „Too light. Needs something heavy.“ Nach dem Laden sofort gekippt.
  Bilder `assets/props/seesaw_plank_2x.png` (Brett, halbe Größe = genau die Kollisionsbreite) und `seesaw_barrel_2x.png` (liegendes Fass
  von vorn, rund, `BARREL_SIZE` 54×54; fehlen sie, Platzhalter), Ball aus `draw_items.py` (Leder mit Schnürung). Generator: Objektzeile `seesaw` (Drehpunkt an der linken unteren Ecke der Kachel `at`, Absatz ab Spalte `at`+3).
  Erreichbarkeit: Ausgänge auf dem Absatz brauchen den Ball (`seesaw_item()` im Smoke-Test), `check_seesaws()` prüft Boden, bündigen
  Absatz und die Wand darunter. Burgruine: Ball in der Wachstube (hinter der Zugbrücke), Wippe im Geheimgang vor der Schatzkammer.
  Testraum `test_seesaw` (#99).
- **Kuh** (Gag, `cow.gd`, `scenes/cow.tscn`, Area2D, Ursprung Füße, **nicht** in der Gruppe `enemy`, nichts im Spielstand):
  liegt und kaut (`assets/outdoor/props/cow_<n>_2x.png` mit `DRAW_SCALE` 1/3 wie die Deko, ca. 100×41 px; Bild 0/1 im Takt
  `CHEW_TIME`, ab und zu Ohr (2) oder Schwanz (3), eigener Zufall), `facing` spiegelt. E im Bereich (Kuh plus `TALK_MARGIN`,
  Hinweis „E: Say moo“): Arnold sagt „Moo.“, die Antwort entscheidet die reine Funktion `moo_reply(roll)` (keine / „Moo.“ /
  „Mooooo.“, Verzögerung 0,8 bis 2 s), als Sprechblase über dem Kopf (`_say()`), `COOLDOWN` 1,5 s. Draufspringen
  (`player.is_stomping()`, nur über der Kuh selbst) ist harmlos: „Moo!“ und Arnold sagt „Sorry.“, kein `player_hurt`.
  Klänge `cow_moo`, `cow_moo_long`. Generator: Objektzeile `cow`. Eine Kuh pro Gebäude: Muster-Hof und Schlosshof (unter der Platane).
- **Übersetzung** (`translations/castle.pot`, `de.po`, von Hand gepflegt, nie von Godot erzeugen lassen; in
  `project.godot` unter `[internationalization]`, Fallback `en`): Jeder sichtbare Text läuft durch `tr()`, bei
  Platzhaltern `tr("Lives: %s") % n`. Texte in `ITEMS`, `BUILDINGS`, `MODES` und Raumtitel/Türbeschriftungen bleiben
  englisch und werden erst beim Lesen übersetzt (`item_title()`, `item_text()`, `item_eat_text()`, `item_use_text()`,
  `item_missing_text()`, `item_fit_text()`, `building_title()`, `mode_title()`, `tr(room.room_title)`).
  Schlüssel: `KEY_PHRASES` + `key_phrase()` („den roten Schlüssel“). Gegenstände in Sätzen: anders als im Auftrag
  (Feld `phrase`) nutzen die gelieferten `.po`-Dateien den Titel („Gefunden: %s!“, „E: %s benutzen“); dafür
  `item_in_sentence()` (Englisch klein, sonst wie der Titel). Nicht übersetzt: Warnungen, Dev-Label, Testraum-Texte.
  Der Smoke-Test setzt zu Beginn `en` und prüft: jeder `.pot`-Eintrag in `de.po`, nicht leer, gleiche Platzhalter,
  keine Extras, alle Datentexte (Gegenstände, Gebäude, Modi, Schlüssel, Raumtitel, Türbeschriftungen) in der `.pot`.
- **Spielerprofile** (`scripts/autoload/player_profiles.gd`, Autoload `PlayerProfiles`, vor `Settings` und `SaveManager`):
  ein Profil = Name + Ordner `user://players/<id>/`, `id` = erste 16 Zeichen von SHA-256 des getrimmten, kleingeschriebenen
  Namens (`id_for()`, `clean_name()`, `name_error()` → `""`/`empty`/`too_long`, `MAX_NAME_LENGTH` 20, alles rein). Im
  Ordner `profile.cfg` (`display_name` wie getippt, `created`, `last_played`, `play_time_total`), `settings.cfg`,
  `progress.json`, die Spielstände. `user://players.cfg` merkt nur `last_player`. `dir()` ist die einzige Pfadquelle
  (`""` ohne aktiven Spieler: dann wird nichts geschrieben, keine Stände). `create()` übernimmt die gerade eingestellten
  Werte, `activate()` lädt Einstellungen und `progress.json` neu, `delete()` löscht den Ordner (aktiver Spieler → keiner
  aktiv). Spielzeit über alle Gebäude: `main` zählt `unsaved_time`, jedes Speichern ruft `flush_play_time()`.
  Menü: Das Spiel startet im Hauptmenü („Player: Ralf“ bzw. „-“, **Continue** lädt den neuesten Stand des Spielers, nur
  wenn es einen gibt). New Game, Load und Continue brauchen einen Spieler (`_require_player()` → `_show_players()`:
  Liste plus Namensfeld, bekannter Name → Ja/Nein-Frage). „Switch player“ nur im Hauptmenü, „Delete player …“ nur in
  den Optionen des Hauptmenüs (nie unter einem laufenden Spiel). Keine Übernahme alter Dateien aus `user://`.
- **Titelbild** (`scripts/title_screen.gd`, eigene CanvasLayer `layer` 100, nur beim Programmstart aus `main._ready()`,
  `main.title`, danach `null`): `assets/ui/title.png` ohne Schrift (fehlt es: dunkler Platzhalter). Darüber immer der
  Spielname aus `project.godot` ohne Klammerzusatz (`display_name()`), links oben an `TITLE_ANCHOR` (60, 55), höchstens bis
  `TITLE_MAX_X` 560 (rechts steht die Burg), in `TITLE_FONT` (Cinzel Decorative Bold, `assets/fonts/`) Größe 72; passt er nicht
  in eine Zeile, zwei ausgewogene Zeilen (`title_lines()`: „Castles“ / „and Things“), eng gesetzt (`TITLE_LINE_SPACING`); eine zu
  breite Zeile verkleinert die Schrift in 1-px-Schritten (`fit_font_size()`; „and Things“ ergibt 71, rechte Kante 554). Helle Schrift mit dunkler Kontur (`TITLE_OUTLINE` 14: Godot zählt die
  ganze Breite, also 7 px je Seite) und Schatten. Darunter `SUBTITLE` „Arnold Takes a Walk“ (leer = keiner) in `SUBTITLE_FONT`
  (leer = Godot-Schrift) Größe 38, rechtsbündig zur breitesten Titelzeile, endet über `SUBTITLE_MAX_Y` 260 (darunter Arnolds Hut,
  prüft der Smoke-Test). Nie übersetzt. „Press any key“ pulsiert (`prompt_alpha()`, `PROMPT_CYCLE` 2,5 s, 0,25 bis 1,0). Jede Taste, Maustaste, jeder
  Gamepad-Knopf (auch Esc) nach `INPUT_LOCK` 0,5 s (`accepts_input()`) blendet in 0,5 s ab, Signal `finished` →
  `menu.open_main_menu()`. Solange es zu sehen ist, schluckt es jede Eingabe. Leerlauf (`idle_step()`): nach
  `TITLE_IDLE_TO_CREDITS` 30 s laufen die Credits einmal, danach wieder 30 s. Musik `menu`, läuft im Hauptmenü weiter.
- **Credits** (`scripts/credits_overlay.gd`, Control, wiederverwendbar für Game Over und einen späteren Menüpunkt):
  `assets/ui/credits.txt`, Blöcke durch Leerzeilen getrennt (`parse()`), je Block 1 s ein, 4,5 s sichtbar, 1 s aus
  (`block_at()`), auf einem dunklen Band im unteren Drittel, nie übersetzt. `play()`, `stop()`, Signal `finished`.
  Kommt eine CC-BY-Datei dazu, gehört ihre Namensnennung auch in `credits.txt`. **Export:** `.txt` ist keine
  Ressource, beim Windows-Export `assets/ui/credits.txt` in die Filter für Nicht-Ressourcen aufnehmen.
- **About-Seite** (`menu.gd` `_show_about`, nur im Hauptmenü zwischen „Options“ und „Quit“, deutsch „Über das Spiel“): Name und
  Untertitel, Text aus `assets/ui/about_<sprache>.txt` (Absätze durch Leerzeilen, `parse_about()` über `credits_overlay.parse()`,
  `about_paragraphs()` fällt auf Englisch zurück, ohne Dateien nur die Namen), darunter `ABOUT_NAMES` (nie übersetzt), Text scrollt
  ab `ABOUT_TEXT_HEIGHT`, Esc und „Back“ zurück ins Hauptmenü. Den Text schreibt Ralf, Code bleibt unverändert.
- **Einstellungen** (`scripts/autoload/settings.gd`, Autoload `Settings`, `<Spielerordner>/settings.cfg`, kein Spielstand):
  `language`, `music`, `sfx`, `voice`, `muted`, `autosave` (`get_value()`/`set_value()`, `set_language()`, Signal
  `changed`). Ohne gespeicherte Sprache gilt die Systemsprache (`system_language()`: `de*` → Deutsch, sonst
  Englisch). Ohne aktiven Spieler gelten Änderungen nur im Speicher.
  `SaveManager.autosave_enabled` liest es aus `Settings`. `reset_to_defaults()` lässt die Sprache stehen.
  Lautstärken und Stumm wirken auf die Audio-Busse (`AudioManager.apply_volumes()` bei `changed`). Sprachnamen in
  `LANGUAGES` nie übersetzen.
- **Optionen** (`menu.gd` `_show_options`, aus Pausen- und Hauptmenü): Sprache (`OptionButton`, Links/Rechts
  schaltet direkt um), Regler Musik/Effekte/Stimme (`_volume_row()`, 0 bis 100 in 5er-Schritten, Links/Rechts, danach
  ein Beispielton), „Mute all“, Autosave (aus dem Pausenmenü hierher umgezogen), „Reset to defaults“, „Back“ zurück
  nach `_home`. Ein Sprachwechsel baut HUD, Inventar und Gebäudeliste neu auf.
- **Audio** (`scripts/autoload/audio_manager.gd`, Autoload `AudioManager`, `process_mode` Always; Busse `Music`, `SFX`,
  `Voice` in `default_bus_layout.tres`). Jede Datei ist freiwillig: fehlt sie, bleibt es still, eine Logzeile pro id
  (`[audio] missing: coin`). **Effekte** `play_sfx(id)`: `assets/audio/sfx/<id>.wav` (oder `.ogg`), Varianten
  `<id>_1.wav` … gewinnen über die einfache Datei (so tritt ein Platzhalter von selbst zurück), zufällig ohne direkte
  Wiederholung (`pick_variant()`), Tonhöhe ±4 % (Stimme ±3 %), 8 Stimmen, dieselbe id höchstens alle 0,05 s, `arnold_*`
  auf `Voice`. Dauerton `play_loop(id)`/`stop_loop(id)` (nur das Kaminknistern, `main._place_room` stoppt alle).
  Aufrufe stehen dort, wo das Ereignis passiert (`player.gd`: `LAND_VOICE_HEIGHT` 128, `JUMP_VOICE_CHANCE` 0,3,
  Sprossen-/Seiltakt; Türen, Sammelsachen, Gefahren, Gegner, Mechanik, Kamin, Eichhörnchen, Karte, Menü, Speichern).
  Platzhalter: `tools/make_placeholder_sounds.gd` schreibt für die Prio-1-ids hässliche Töne, nur wenn noch keine
  Datei da ist. **Musik** `play_music(group)` mit `castle`, `menu`, `gameover` (`assets/audio/music/<gruppe>_*.ogg`,
  `tracks()`): wechselt nur bei anderer Gruppe, `MUSIC_CROSSFADE` 2 s. `castle` als Mischbeutel (`next_track()`, rein,
  nicht im Spielstand), jedes Stück einmal ganz, kurz vor dem Ende Überblendung ins nächste; `menu` und `gameover`
  in Schleife. Spielstart und Laden → `castle`, Titel und Hauptmenü → `menu`, ein Raumwechsel ändert nichts. In der
  Pause des laufenden Spiels `PAUSE_MUSIC_DUCK_DB` (−8 dB). `M` schaltet alles stumm (Aktion `mute`, Toast).
  Musikquellen (WAV) in `assets/audio/music_src/` (nicht im Git, `.gdignore`), `tools/convert_music.ps1` macht OGG q5
  mit loudnorm. Einkaufsliste der Klänge: `assets/audio/SOUNDS.md`.
- **Game Over** (`scripts/game_over_screen.gd`, CanvasLayer `layer` 9, `main.game_over_screen`): `main._game_over()`
  blendet die Musik aus, das Bild `assets/ui/game_over.png` ohne Schrift (sonst dunkler Platzhalter) in 1 s ein, darüber immer „GAME OVER“ (72,
  Kontur 8), unten ein dunkler Verlauf (`SHADE_TOP` 470 durchsichtig bis schwarz `SHADE_ALPHA` 0,65) hinter den Zahlen, dazu
  `arnold_game_over`, dann `gameover`-Musik (fehlt sie: Effekt `game_over`). Darunter ein Spruch (`QUIPS`, englische
  Sätze als Schlüssel, nie zweimal derselbe hintereinander, `next_quip()`) und die Zahlen (`stat_lines()`: Spielzeit,
  Münzen, besiegte Gegner = `defeated_enemies.size()`, besuchte Räume, geschaffte Gebäude; fehlt ein Wert, fehlt die
  Zeile). Mit Gesamtzahl „12 / 47“ (`current_stats(map)`, Ralf 25.11.2026): Münzen von liegenden Münzen im Gebäude
  (`map_view.coin_total()`) plus eine pro getroffenem Gegner, Gegner = getroffene (`GameState.enemies_met()`, belegte Plätze
  der betretenen Räume, wächst beim Erkunden; ohne Gegner keine Zeile), Räume des Gebäudes, Gebäude im Menü. Nach `MENU_DELAY` 1,5 s das Menü (`open_game_over()`, ohne Abdunklung): „Load last save“ (nur mit
  Spielstand), „New Game“, „Main menu“. Esc öffnet nichts, nichts wird gespeichert. Neues Spiel, Laden und Hauptmenü
  entfernen das Bild (`clear_game_over()`).
- **Rüstung** (`armor_pickup.gd`, `scenes/armor_pickup.tscn`, Ursprung Mitte, `hits` = Haltbarkeit, Standard 5):
  `GameState.armor_hits`/`armor_max` im Spielstand. Schadensgründe von `player_hurt`: `"enemy"` (Läufer, Flieger:
  `wear_armor()`), `"heavy_enemy"` (Spinne, `hit_by_enemy(true)`), `"hazard"`, `"fall"` (alle drei: `break_armor()`).
  `main._on_player_hurt` prüft die Rüstung vor den Leben. Anzeige: HUD „Armor 80%“, Aufblitzen bei Treffern
  (`flash()`) und eigene Bilder: `player_visual.set_armored()` tauscht Puppenteile und Leiter-/Seilbilder gegen
  `assets/characters/armor/` (`TEXTURES_ARMOR`, `PART_TEXTURES_ARMOR`, gleiche Leinwand, Pivots und Anker), nur wenn
  sich `has_armor()` ändert. Liegt in `test_hazards`, `test_stomp` und `room_03`.
- **Hintergrund im Hauptmenü** (Ralf 25.11.2026): Hauptmenü und seine Unteransichten (Spieler, Optionen, Laden, Gebäude,
  Modus) zeigen das Titelbild unscharf (`menu.blurred_picture()`: auf 1/`BACKDROP_BLUR` verkleinert, linear hochskaliert) unter
  einer Abdunklung `BACKDROP_DIM` (0,5). Pause, Inventar, Endansicht und Game Over zeigen weiter das Spiel bzw. ihr Bild
  (`_show_only()` prüft `_home == "main"`). Ohne `title.png` bleibt es schwarz.
- **HUD und Hilfe** (`hud.gd`): Die Anzeigen oben stehen ganz auf dem Hintergrund, innerhalb der einen Kachel dicken
  Randmauer (`WALL_THICKNESS` 32 + 10 = `HUD_MARGIN`, alle Positionen oben davon abgeleitet; unten Hinweis, Toast und Dev-Label
  bleiben, Ralf 04.12.2026). **Tastenübersicht** (`HELP_LINES`, Paare Aktion/Taste, `help_grid()` auch fürs Menü): nach
  Spielstart und Laden `HELP_SHOW_TIME` 3 s sichtbar, dann ausgeblendet; **H** (Aktion `help`) schaltet sie an (bleibt) und aus;
  im Pausenmenü „Help (H)“ als eigene Ansicht. Einen festen Tastentext im Raum gibt es nicht mehr. Neue Taste = Zeile in `HELP_LINES` plus `.pot`/`.po`.
- **Menü** (`menu.gd`) hat die Ansichten Pause, Laden, Modus-Wahl (auch beim allerersten Start ohne
  Spielstand) und Game Over (Letzten Stand laden, New Game, Hauptmenü, ohne Autosave; Esc schließt nicht, Details im Musik-Auftrag, Teil 2, Punkt 4).
- **Gegner-Plätze:** Unter dem Knoten `Enemies` eines Raums liegen fertig eingestellte Gegner-Instanzen.
  Jede ist ein Platz. `room.setup_enemies(entry)` (aus `main._place_room`) behält nur die belegten und
  entfernt den Rest. Gewürfelt wird einmal beim ersten Betreten (Anzahl aus `GameState.MODES[mode]["enemies"]`,
  nur Plätze mit mindestens `MIN_ENEMY_DISTANCE` (256) px horizontalem Abstand zum Eingang; feste Gegner mit
  `is_fixed()`, also die Spinne, nur `MIN_FIXED_ENEMY_DISTANCE` (96), siehe `room.slot_allowed()`) und das Ergebnis
  steht in `GameState.enemy_rolls` (im Spielstand). Zufall über `GameState.rng` (im Test seedbar).
  Im Modus Entspannt sind die Gegner freundlich (siehe „Spielmodi“). Testräume setzen `all_enemies = true` (alle Plätze belegt).
- **Spinne** (`spider.gd`, `scenes/spider.tscn`): fester Gegner, Ursprung = Aufhängepunkt. Position rein aus
  der Zeit (oben warten, runter, unten warten, rauf), `phase = -1` verteilt die Startphasen automatisch.
  Tempo wechselt pro Zyklus (07.12.2026): `make_profile(seed, zyklus)` teilt den Weg 0..2 in 1 bis 3 Abschnitte mit
  `SPEED_FACTORS` (0 : 1 : 2 Wechsel = 2 : 3 : 3, Nachbarn verschieden, je mindestens `MIN_SECTION`), normiert auf die alte
  Fahrzeit (`cycle_time()` bleibt), echtes Tempo 0,5 bis 1,6 × `speed`; `path_at()`/`time_share()` rein, eigener Zufall
  aus `_seed` (nicht `GameState.rng`). `steady = true` fährt gleichmäßig wie früher (Tests, Rätselräume).
  Nur der Körper trifft.
  Aussehen: Kreuzspinne, Witwe, Höhlenspinne (`variant`, `auto` wie beim Läufer), 4 Bilder
  `assets/enemies/spider_<variant>_<n>_2x.png` mit halber Größe, Frontansicht, nicht gespiegelt, Körpermitte bei `ANCHOR`
  (28, 28), der Faden endet am Hinterleib (`THREAD_END`). Beine zappeln mit 8 Bildern/s (`frame_for()`), versetzt nach
  `phase`. `TOP_OFFSET` 28, damit das Bild oben nicht in die Decke ragt. Ohne Bilder die alte gezeichnete Spinne.
- **Läufer** (`walker.gd`, `scenes/walker.tscn`, CharacterBody2D, Ursprung = Füße): besiegbar, läuft in Richtung
  `direction` und dreht an Wänden und Kanten um (Strahl vor den Füßen, von `EDGE_RAY_UP` über bis `EDGE_RAY_DOWN` unter
  den Füßen, damit er auf Rampen Boden findet), fällt also nie in Gruben. Gleiche Bodeneinstellungen wie Arnold (Rampen). Tempo: Der Raum
  würfelt beim ersten Betreten pro Läufer einen Wert aus `speed_min`..`speed_max` (Standard 40..100) und speichert
  ihn in `GameState.enemy_speeds` (Spielstand). Danach bleibt es fest (Abwechslung, aber planbar).
  Kollidiert nur mit der Welt, die Figur läuft durch ihn hindurch.
  Aussehen: Frosch oder Erdkröte (`variant`, bei `auto` stabil aus `hash(room_id/Knotenname)`, `look_for()`), 4 Bilder
  `assets/enemies/walker_<variant>_<n>.png` (43×36, Füße = Unterkante), Bildwechsel alle `FRAME_DISTANCE` (8 px) gelaufener
  Strecke (`frame_for()`). Gezeichnet mit `DRAW_SCALE` 0,75 (Ralf: sonst zu groß), Körper `SIZE` 30×20, der Kopf ragt
  harmlos darüber.
- **Flieger** (`flyer.gd`, `scenes/flyer.tscn`, Ursprung = Startpunkt): besiegbar, pendelt rein aus der Zeit
  zwischen Start und Start + `travel` (waagerecht, senkrecht oder schräg), optional `wait` an den Enden.
  Aussehen: zwei Motten und eine Hornisse (`variant`, `auto` wie beim Läufer), 4 Flügelbilder
  `assets/enemies/flyer_<variant>_<n>_2x.png` mit halber Größe (`DRAW_SCALE`), Thorax bei `ANCHOR` (26, 26) auf der
  Körpermitte, gespiegelt nach Flugrichtung. Bildwechsel aus der Zeit (`frame_for()`, `FRAME_RATE`, Hornisse schneller),
  besiegt Bild 2. Fehlen die Bilder, zeichnet er die alte Kugel.
  **Flughöhe** (Ralf 08.12.2026): Arnolds Kollisionsbox reicht beim Sprung 152 px über den Boden, der Hut ca. 20 px mehr. Ein Flieger
  dazwischen sieht getroffen aus, ist es aber nicht. Darum fliegt jeder Flieger in echten Räumen irgendwo auf seiner Bahn höchstens
  135 px (Körper-Unterkante) über einem Boden oder Absatz in bis zu 128 px Abstand (Smoke-Test „Flyers: within reach of a jump“);
  bewährt sind 104 px. 22 Flieger wurden dafür um 1 bis 9 Kacheln abgesenkt.
- **Draufspringen** (bewusst großzügig, Ralf: senkrecht-von-oben-Pflicht frustriert): Besiegbare Gegner rufen bei
  Kontakt `player.touch_enemy(bottom_y)`. Fällt die Figur (oder fiel sie vor höchstens `STOMP_GRACE_TIME`) und
  sind die Füße nicht unter der Unterkante des Gegners (+ `STOMP_TOLERANCE`), ist er besiegt, auch schräg oder
  seitlich-tief getroffen (reine Funktion `is_stomp()`). Sie federt ab (`STOMP_BOUNCE`, mit gehaltener Leertaste
  ein voller Sprung). Ein Leben kostet nur Hineinlaufen am Boden oder Hineinspringen von unten. Draufspringen
  geht auch während der Schutzzeit. Besiegt: `room.enemy_defeated()` speichert `<room_id>/<Knotenname>` mit
  Münzposition in `GameState.defeated_enemies` und lässt eine Münze `<Knotenname>Coin` herausspringen: Sie hüpft
  hoch, landet auf dem Boden darunter (Strahl nach unten, ohne Boden bleibt sie an Ort und Stelle) und ist erst
  nach der Landung einsammelbar (`coin.drop()`). Gespeichert wird der Landeplatz.
  `setup_enemies()` entfernt Besiegte und legt nicht eingesammelte Münzen wieder hin.
- **Treffer durch Gegner:** `player.hit_by_enemy()` → ein Leben weg (über `player_hurt(false, "enemy")`, kein
  Zurücksetzen), danach `HIT_INVULNERABLE_TIME` unverwundbar. Nach Raumwechsel, Laden und Neustart gilt
  `ENTRY_GRACE_TIME` Schonzeit. Die Figur blinkt, solange sie geschützt ist. Gefahren und Fallschaden
  ignorieren den Schutz.
- **Hebel** (`lever.gd`, `scenes/lever.tscn`, Ursprung Füße, E/Enter): Zustand an/aus in
  `GameState.switches` (`<room_id>/<Knotenname>`, Spielstand), Signal `GameState.switch_changed`.
  `one_way = true`: nur einmal ziehbar. **Sperre** (`gate.gd`, Fallgitter, StaticBody2D Ebene 1, Ursprung oben links,
  `size`) und **Zugbrücke** (`drawbridge.gd`, Ursprung = Scharnier an der Lauffläche, `length`, `side`) speichern
  nichts selbst, sie zeigen den Zustand ihres Hebels: `lever` = Knotenname im selben Raum oder
  `"<room_id>/<Knotenname>"` für einen Hebel in einem anderen Raum. `open_when_on = false` kehrt die Logik um.
  Beim Betreten stehen sie ohne Animation richtig. Ein schließendes Gitter wartet, solange die Figur darunter steht.
  Hochgeklappte Zugbrücke ist nur Deko (keine Kollision), begehbar erst, wenn sie ganz unten liegt. Das Scharnier steht an einer Mauerkante (gegenüber `side`), zwei Ketten laufen von einem Rollenblock an der Mauer `anchor_height` über dem Scharnier (Vorgabe 0,75 · `length`) zum Kettenring an der Spitze (Bilder `assets/props/drawbridge_{deck,chain,pulley}_2x.png` mit halber Größe, Brett entlang der Brücke gestreckt, Kette gekachelt, die hintere dunkler; ohne Bilder die Handzeichnung mit Öse; `anchor_point()` = Kettenpunkt am Rad, `wall_point()` = Prüfpunkt in der Mauer, `ring_point()`, `THICKNESS` 14); der Smoke-Test prüft für jede Zugbrücke, dass dort Fassade, Stein oder ein Block ist.
  Knoten im Raum unter `Mechanics`. Gitter-Aussehen `style`: `bars` (Stäbe, gezeichnet), `lattice` (Rauten) und `grid`
  (Rechteckgitter) kacheln `assets/doors/gate_<style>_2x.png` mit halber Größe, an der Unterkante verankert. Stadtschloss:
  Turm `lattice`, Küchennische `grid`; `test_mechanics` zeigt alle drei.
- **Karte** (`map_view.gd`, CanvasLayer `Map` in `main.tscn`, Tab / Controller Back, Esc schließt; pausiert das Spiel,
  HUD ist so lange aus): Jeder Raum hat `map_cell` (Vector2i, Seitenansicht: x nach rechts, **y = -1 ist ein Stockwerk
  höher**, eigenes Koordinatensystem pro Gebäude). Die Karte zeigt nur besuchte Räume
  (`GameState.visited_rooms`) des Gebäudes (`building`), in dem Arnold ist, den aktuellen Raum hervorgehoben, Arnold als Punkt.
  Jeder Raum ist eine Skizze (`_scan()`): Wände (Kacheln aus `Tiles`, `Block`, unentdeckte `SecretWall`), Leitern, Seile,
  Türen und Treppen (verschlossen in der Schlüsselfarbe), Gefahren, Gitter und Zugbrücke im aktuellen Hebelzustand.
  Neue Bausteine, die auf die Karte sollen, dort eintragen.
  Verbindungen kommen aus `target_room` (Tür, Treppe) und `exit_up/down_room` (Leiter): beide besucht = Linie,
  Ziel unbekannt = Stummel mit „?“. Ausgänge in ein anderes Gebäude und Geheimwände zeigt sie nicht.
  Alles wird aus einer Instanz der Raumszene gelesen (nicht im Baum, kein `_ready()`, zwischengespeichert), kein Spielstand. Raum auf der Karte verschieben
  = `map_cell` im Editor ändern. Der Smoke-Test prüft, dass kein Feld eines Gebäudes doppelt belegt ist.
  `room_counts()` liefert die Raumzahl pro Gebäude (für die Gebäude-Wahl, liest per `ResourceLoader.list_directory`; nur das Feld
  `building` aus den Szenendaten, `scene_building()`, ohne den Raum aufzubauen). Beim Start lädt `preload_rooms()` alle Raumszenen
  im Hintergrund (`load_threaded_request`, während das Titelbild steht), `room_scene()` holt sie ab und hält sie im Speicher (08.12.2026:
  mit 48 Räumen dauerte das erste Öffnen der Gebäude-Wahl sonst ca. 1,8 s).
- **Dev-Nummer:** Jeder Raum hat `room_number` (eindeutig pro Gebäude, prüft der Smoke-Test). In Debug-Builds
  (`GameState.dev_mode()`, Editor und Test) steht unten links „#94  test_hazards“, auf der Karte vor dem Raumtitel.
  Gebäuderäume ab 01, Testräume ab 90. Neue Räume bekommen die nächste freie Nummer ihres Gebäudes.
  **Debug-Anzeige** (`GameState.debug_overlay()` = `dev_mode()` oder `debug_overlay_on`): Nur die Anzeigen fragen sie ab, Inhalt
  (Test-Gebäude, `dev_only`-Türen) hängt weiter nur an `dev_mode()`. Im Release schaltet **F3 zwei Sekunden halten** sie an/aus
  (Aktion `debug_toggle`, `InputSetup._process`, läuft auch in der Pause; reine Funktion `debug_hold_step()`, Toast „Debug on/off“),
  nicht gespeichert. Zweite Zeile (`hud.debug_text()`, nie übersetzt): Version aus `application/config/version` (fehlt sie, entfällt
  sie), Arnolds Position mit Kachel, FPS. `GameState.fake_release` simuliert im Smoke-Test einen Release.
- **Gebäude:** `GameState.BUILDINGS` (id → `title`, `start_room`, `start_spawn`, optional `dev_only`), jeder Raum nennt
  sein Gebäude im Export `building` (Standard `town_palace`). `GameState.building` und `play_time` (Sekunden, zählt
  `main._physics_process` nur im laufenden Spiel) stehen im Spielstand, alte Stände laden als `town_palace`.
  Neues Spiel: Gebäude-Wahl (Titel, Raumzahl, „✓“ wenn geschafft) → Modus → `main.new_game(building, mode)`.
  **Schatz** (`treasure.gd`, `scenes/treasure.tscn`, Ursprung Mitte, wie Schlüssel über `collected_items`): trägt das
  Gebäude in `SaveManager.buildings_done` ein (`progress.json` im Spielerordner, über alle Spiele dieses Spielers, ein neues Spiel löscht es nicht),
  `picture` = eigenes Ziel-Bild (`_2x`, halbe Größe, z. B. `assets/props/school_bell_2x.png`), sonst die Platzhalter-Truhe; das Leuchten bleibt. `say` = Satz, den Arnold beim Nehmen sagt (englisch, übersetzt).
  Signal `GameState.building_cleared` → Main speichert und öffnet nach `CLEARED_VIEW_DELAY` die Endansicht
  (dieselben Zahlen wie Game Over über `stat_lines()`, dazu Kuriositäten; `Keep exploring`, `Main menu`). **Hauptmenü** (Pausenmenü „Main menu“): speichert, dann `game_running = false`
  (kein Speichern, auch nicht beim Beenden), bis ein Spiel startet oder geladen wird.
  Eine Tür mit `dev_only = true` gibt es nur im Debug-Build (im Release entfernt sie sich, die Karte lässt sie weg).
  Derzeit nutzt keine Tür das. **Keine Wege zwischen Gebäuden** (Entscheidung Ralf 17.11.2026): jedes Gebäude ist ein
  eigenes Spiel, auch die Testräume erreicht man nur über die Gebäude-Wahl.
- Testräume `test_climb`, `test_climb_upper`, `test_hazards`, `test_enemies`, `test_stomp`, `test_mechanics`,
  `test_ramp`, `test_hearth`, `test_courtyard` und `test_seesaw` (Greybox bis auf Hof und Wippe, Gebäude `test`, Nummern 90 bis 99; `test_seesaw` über die Tür „Seesaw“ in `test_mechanics`; `test_ramp` über die Tür „Ramp“ links in
  `test_climb_upper`, `test_hearth` über die Tür „Fireplace“ rechts in `test_ramp`, der Muster-Hof `test_courtyard` über die
  Tür „Courtyard“ in `test_hearth`), nur erreichbar über die Gebäude-Wahl „Test Rooms“ (nur Debug-Build),
  Start in `test_climb_upper` (#91, Spawn `start`). Von dort
  Tür „Hazards“ (dort rechts Tür „Mechanics“, dort hinter dem Einweg-Gitter C eine Treppe runter nach
  „Stomp“) und die Leiter hinunter nach `test_climb` (#90), dort Tür „Enemies“
  (dort rechts Tür „Stomp“).
- Kachelraster 32 px. Räume bestehen aus zwei `TileMapLayer`: `Background` (Hintergrundmauer,
  ohne Kollision) und `Tiles` (Stein und Holz als Terrain „Stone“/„Wood“, Kollision Ebene 1).
  **Tonstufen:** `room.tone` (`light`/`mid`/`dark`/`outdoor`, Skizze `tone:`) wählt zusammen mit Thema und Variante
  `assets/tiles/tilesets/<theme>_<look>_<tone>.tres` (siehe „Raumthemen“);
  `room._ready()` setzt es auf alle `TileMapLayer` des Raums (Tonstufe, Thema, Variante im Inspector ändern genügt fürs Spiel).
  Stadtschloss nach Stockwerk: `map_cell.y < 0` hell, `0` mittel, `> 0` dunkel (prüft der Smoke-Test).
  `room._ready()` legt außerdem eine Schattenebene `Shadow` (`tile_shadow.gd`, nur zur Laufzeit) zwischen
  Hintergrund und Kacheln. Alle Räume des Stadtschlosses sind gekachelt,
  nur die Testräume nutzen noch Greybox-Blöcke (`Block`, Rechtecke per `_draw`).
- **Abstand von Gegenständen zum Eingang** (Regel für alle Räume, Ralf 24.11.2026): Schlüssel, Gegenstände, Rüstung und
  Schatz liegen mindestens `MIN_PICKUP_DISTANCE` (192 px = 6 Kacheln, `room.gd`) waagerecht von jedem Spawn entfernt, sonst
  läuft Arnold hinein und hat sie eingesammelt, bevor man sie gesehen hat. Ausgenommen: Münzen und alles, was mindestens
  `PICKUP_PATH_HEIGHT` (96 px = 3 Kacheln) über oder unter dem Spawn liegt (nicht auf dem Laufweg; ein 2 Kacheln hoher Block, über den man springt, zählt noch als Weg). Der Smoke-Test prüft es (ohne Testräume).
- **Raumgenerator:** `godot --headless --path . -s tools/build_rooms.gd` baut aus Textskizzen
  `tools/rooms/<building>/<room_id>.txt` die `.tscn` (Logik in `tools/room_builder.gd`, Format in
  `tools/rooms/README.md`). Überschreibt nie, außer `-- --replace <room_id>` für genau einen Raum. Danach ist die
  `.tscn` die Quelle der Wahrheit (Editor). Geheimwände sind beim Kachel-Setzen Stein (die Nachbarn bekommen keine
  verräterischen Kanten), danach wandern ihre Kacheln aus `Tiles` in eine eigene Ebene `Look` unter dem
  `SecretWall`-Knoten (ohne Kollision).
- **Raumthemen** (Ralf 12.12.2026, Auftrag 36): `assets/tiles/themes.json`, gelesen von `scripts/themes.gd` (preload, statisch).
  Jeder Raum hat `theme` (`castle`, `school`, später z. B. `factory`; Vorgabe `castle`), `look` (Variante im Thema; Burg nur
  `default`, Schule `new`, `old`, `shell`, `cellar`, `sanitary`, `gym` in light/mid/dark und `outside`, `yard`, `site` mit `outdoor`)
  und `tone`. Pro Thema eine Kantenform (`edges`: Burg `rough` = `atlas_rough.png`, Schule `straight` = `atlas_straight.png`, gleiches
  Atlas-Layout und gleiche Holzkacheln, `STONE_AMPS` in `build_tiles.gd`), pro Variante die Texturen je Ebene und Tonstufe (`stone`,
  optional `floor` = Alternativkachel 1, `%` in der Skizze, `wood`, `background`; Muster mit `%s` = Tonstufe, ein Tonstufen-Eintrag
  überschreibt). Die Rampe nimmt `room.layer_texture("stone")`. Unbekannte Kombination: Warnung, Burg-TileSet (`room.tileset_path()`).
  Türen und Treppen mit `auto` wählen nur Looks des Raumthemas (`Themes.ids_of_theme()`; hat ein Thema keine eigenen, alle).
  Ein neues Thema = Eintrag in `themes.json`, Texturen, Türbilder `<theme>_*`, kein Code. Smoke-Test: jede Kombination hat Atlas,
  TileSet und Texturen, jeder Raum eine gültige, alle Räume eines Gebäudes dasselbe Thema, jede Raumszene verweist auf ihr TileSet.
  Testraum `test_school` (#100, `map_cell` (4, 1), Tür „School“ in `test_seesaw`, beide `school_glass`).
- **Außenräume** (`tone = outdoor`, Muster: `test_courtyard`): `castle_default_outdoor.tres` (aus `build_tiles.gd`, gleicher
  Atlas) füllt Stein mit der Bruchsteinmauer, Holz mit `wood_mid`; **Pflaster** ist die Alternativkachel 1 jeder Steinkachel
  (ohne Terrain, der Generator tauscht sie nach dem Kachelsetzen ein, deshalb ohne Kante zwischen Mauer und Boden).
  Texturen im Spielmaßstab `assets/outdoor/*_game.png` (`tools/art/outdoor/scale_for_game.py`): die Außengrafik ist für
  Arnold = 96 px gemalt, im Spiel ist er 64 px, also alles mit 2/3 (Entscheidung Ralf 21.11.2026). `room.backdrop`
  (`day` Burgberg, `school` Wolkenhimmel für alle Außenräume der Schule) legt `assets/outdoor/backdrop_<id>.png` zur Laufzeit als unterste Ebene `Backdrop`; Außenräume haben keine
  Hintergrundkacheln. **Fassade** (`W` in der Skizze): Steinkacheln auf eigener Ebene `Facade` ohne Kollision (Kanten wie bei
  der Geheimwand zusammen mit dem Stein gewählt), Arnold läuft davor, z. B. zur Tür in der Gebäudewand. **Deko**
  (`prop.gd`, `scenes/prop.tscn`, Ursprung Füße, `kind` aus `KINDS`, `width` wiederholt das Bild, `flip`): zeichnet
  `assets/outdoor/props/<kind>_2x.png` mit `DRAW_SCALE` 1/3 (Mipmaps an), keine Kollision. Der Generator legt `Props` vor
  `Tiles`, Deko steht also hinter Plattformen und Bodenkante. Der Hof hat keine eigene Musik (es gilt die `castle`-Playlist, siehe Musik-Auftrag).
- **Rückwand** (`backwall.gd`, `scenes/backwall.tscn`, Auftrag 45): Rechteck (Ursprung oben links, `size` in px) mit einer Textur aus
  `assets/tiles/src/<texture>_<tone>.png` in Weltkoordinaten (`ramp_fill.gdshader`, `shade` = Helligkeit), ohne Kanten und Kollision, in
  einem eigenen Knoten `Backwalls` direkt über `Background`, unter Fassade und Kacheln. Schließt die Lücken einer Fassade im Außenraum
  (Leiterschächte, Ränder der Decks), sonst scheint dort der Himmel. Generator: Objektzeile `backwall` (`at`, `size` in Kacheln, außerhalb
  des Raums ein Fehler). Gerüst und Baustellenhof: `school_brick` `mid`. Das Gerüst hat dafür den eigenen Look `scaffold` (wie `site`, aber
  `school_waschbeton_light`, vordere Mauer heller).
- **Stadtschloss** (13 Räume, Nummern 01 bis 13, die Bonusräume `palace_storeroom` #11 und `palace_vault` #12 stehen bei „Werkzeuge“ und „Zusammenbauen“, der Schlosshof #13 unten; hier die ersten zehn): Eingangshalle `room_01`, Bibliothek `room_02` (Geheimwand, grüner
  Schlüssel), Schatzkammer `room_03` (Schatz auf einem Podest, Spinne), `palace_kitchen`, `palace_cellar` (Wasser, zwei
  Seile, Insel, Spinne, roter Schlüssel), `palace_wine_cellar` (Rüstung), `palace_gallery` (rote und grüne Tür, Leiter
  in den Turm), `palace_study` (blauer Schlüssel), `palace_ballroom` (Hebel, einmalig; Galerie: Rampe zur oberen Ebene mit grüner Tür
  und kurzer Leiter in den Turm), `palace_tower` (Gitter am Hebel
  im Ballsaal, Grube mit Seil, blaue Tür zur Schatzkammer). **Schlosshof** `palace_courtyard` (Titel „Courtyard“, deutsch „Schlosshof“, nicht „Vorhof“) (#13, `outdoor`, `map_cell` (1, 1),
  diagonal unter der Halle, weil alle vier Nachbarfelder belegt sind): Tür „Courtyard“ in der Halle, beide Seiten
  `oak_arched`; Fassade links mit der Tür, rechts eine erhöhte Terrasse vor der Gartenmauer, drei Holzplattformen mit
  Münzen, zwei Läufer, ein Flieger, ein Eichhörnchen. Bewusst sparsame Deko (Ralf: nicht überladen, nur eine Baumart,
  Bäume nie hinter Plattformen): Holzstapel, Brunnen, Herbst-Platane, Busch. Kein Pflichtweg, keine Gefahren; nur das Holz für den Kamin-Gag und das Kürbiskissen (Kuriosität, 08.12.2026). Die
  Stockwerksregel für Tonstufen gilt nicht für Außenräume. Neue Räume eines Gebäudes heißen `<gebäude-kürzel>_<name>`
  (Raum-IDs sind Dateinamen und über alle Gebäude eindeutig).
- **Schule** (`school`, „Old School“/„Alte Schule“, Plan im Abschnitt „Gebäude 3: Schule“; fertig mit 30 Räumen, #01 bis #30, seit 12.12.2026 auch im Release im Menü).
  Gebaut (Auftrag 37): Vorplatz `school_forecourt` (Start, Fassade rechts mit dem Glasportal `ToFoyer`, `inside_only`),
  Schulhof `school_playground` (`yard`, Bänke, Treppe hinunter in den Fahrradkeller), Baustellenhof `school_building_yard`
  (`site`, Gerüstdeck 320 px hoch an der Fassade, Leiter hinauf ins Gerüst, Laufsteg `Walkway` = Zugbrücke am Hebel
  `school_garden/Lever` vom Absatz rechts), Schulgarten `school_garden` (Hebel auf dem Hochbeet, Schild „Walkway“, Gummibärchen),
  Gerüst `school_scaffolding` (Decks und kurze Leitern, Balkontür `school_frenchwindow`), Lehrerzimmer `school_staff_room`
  (gelber Schlüssel auf dem hohen Regal, Cola, gelbe Tür `school_posthorn`), Sekretariat `school_office` (blauer Schlüssel oben
  auf den Aktenregalen), Treppenhaus `school_stairwell` (zwei Treppenläufe, unten rechts die Treppe ins Foyer, oben rechts Platz
  für die Tür zum Flur OG). Auftrag 38 (12.12.2026): Foyer `school_foyer` (Glasportal hinaus, Treppe hinauf ins Treppenhaus), Flur EG
  `school_hall_ground` (alt, Spinde, blaue Tür `school_veneer` zur Bücherei, Platz für die rote Kellertreppe), Bücherei `school_library`
  (Leiter zur Galerie, roter Schlüssel auf dem obersten Brett, Spinne), Mensa `school_canteen` (Tresen, Tische, Chips, Kräuterlimonade),
  Aula `school_aula` (Bühne über eine Rampe mit der Tür zur Turnhalle, Empore mit Leiter), Turnhalle `school_gym` (`gym`, Kletterseil,
  Sprossenwand zum hohen Balken mit dem Medizinball), Geräteraum `school_equipment_room` (Laterne oben, Sackgasse), Fahrradkeller
  `school_bike_cellar` (`cellar`, Bonus, Wippe vor dem Absatz an der rechten Wand mit Chips und Münzen). **Einbahntür** (`door.inside_only`): von hier zu („Locked. It only opens from the inside.“), bis
  man sie von der anderen Seite öffnet; die Gegentür hat kein Schloss und schließt sie über `_find_mirror()` mit auf; die
  Erreichbarkeitsprüfung lässt sie von außen nie zu (`room_exits()`, Gegenstand „(inside only)“), `test_school_portal()` spielt es nach.
  Auftrag 40 (12.12.2026): Treppenhaus oben rechts Tür zum Flur OG `school_hall_upper` (alt, Garderobe, Spinde, Regale), Altes
  Klassenzimmer `school_classroom_old` (Lehrerpult mit Pastete, Bänke), Renoviertes Klassenzimmer `school_classroom_new` (fast leer),
  Klassenzimmer im Bau `school_classroom_shell` (`shell`, Gerüstbretter zum Deck mit der **Band-Tür** `ToAttic`, `required_item = cutter`),
  Physiksaal `school_physics` (Labortische, Regale; **kein Pendel**: das wäre eine neue Gefahr, nicht gebaut), Toiletten `school_toilets`
  (`sanitary`, Kabinen als Blöcke, Sackgasse), Dachboden `school_attic` (`shell`, Bänke als Stufen zur Empore, Hähnchenkeule, Spinne,
  Leiter durch die Dachluke), Dach `school_roof` (`site`, `outdoor`, Glocke auf dem Dachreiter = Schatz mit `picture` und `say`
  „Holidays.“/„Ferien.“). **Abweichung:** Dach auf `map_cell` (6, -3) über dem Dachboden statt (7, -2), damit die Dachluke eine
  echte Leiter nach oben ist.
  **Nachbesserung nach Ralfs erstem Anspielen (12.12.2026):** Drei Räume sperrten den Weg innerhalb des Raums, was die
  Erreichbarkeitsprüfung (nur Raum zu Raum) nicht sieht: der Wippen-Absatz im Schulhof war ein Block bis zum Boden (vom Vorplatz kein
  Weg zum Baustellenhof, die Wippe steht jetzt im Fahrradkeller an der rechten Wand), im Treppenhaus kam man vom Foyer nicht auf die
  Treppe (Fuß in der Ecke beim Sekretariat; jetzt Leiter an der rechten Wand zum oberen Absatz), im Lehrerzimmer vom Sekretariat
  nicht zurück auf den Schrank (Brett rechts). Seitdem prüft der Smoke-Test das für jeden Raum (`walk_blocked()`: Raster aus
  32-px-Zellen, Mechanik als gelöst, von jedem Spawn zu jedem anderen laufen, fallen, klettern, springen 3 Zellen hoch und 5 weit;
  Holzplattformen sind fest, keine Einweg-Plattformen).
  Auftrag 41 (12.12.2026): rote Treppe im Flur EG hinunter in den Kellerflur `school_cellar_hall` (Rohre als Plattformen, links Archiv,
  rechts Heizungskeller, grüne Treppe hinunter in die Werkstatt), Heizungskeller `school_boiler_room` (Kessel in der Mitte, Stufen
  beidseitig), Hinterm Kessel `school_boiler_dark` (`dark: true`, Rohre hinauf zum grünen Schlüssel, Spinnen), Archiv `school_archive`
  (Aktenregale), Tiefes Archiv `school_archive_dark` (`dark: true`, Bonus, **Posthorn** in der dunklen Ecke), Werkstatt `school_workshop`
  (Werkbank mit dem **Cuttermesser**, Arbeitshandschuh, Cola). **Abweichungen:** Kellerflur ↔ Flur EG und Werkstatt sind Treppen (Bild
  `auto`, Stein/Holz/Schiefer) statt der Türbilder `school_firesteel`/`school_greenpanel`. Die Hinweis-Kuriosität (Zeugnis von 1974)
  fehlt, sie braucht ein eigenes Bild. Kuriositäten aus vorhandenen Bildern (wie in der Burgruine, 11 auslosbare): Kaffeebecher
  (Lehrerzimmer), Besucherausweis (Sekretariat), Salzstreuer (Mensa), Socke (Turnhalle), schimmliges Sandwich (Altes Klassenzimmer),
  USB-Kabel (Physik), Gummiente (Toiletten), Krone (Dachboden), Energydrink-Dose (Heizungskeller), Porträt (Archiv), linker
  Panzerhandschuh als Arbeitshandschuh (Werkstatt). Kein Kamin-Gag in der Schule.
  Randtüren der langen Räume auf Spalte 3/36, Türschilder 260 px breit (sonst schnitt der Rand „Renoviertes Klassenzimmer“ ab).
  Zauntüren `school_perforated`, alle Türstile fest auf beiden Seiten. Fassaden ohne Zinnen.
  Erreichbarkeit: Ausgänge auf der Scharnier-Seite einer Zugbrücke brauchen den Hebel nur, wenn sie auf Brückenhöhe oder höher liegen
  (`bridge_lever()`), die Gartentür unter dem Deck nicht; `test_school_walkway()` läuft mit und ohne Laufsteg wirklich hinüber.
- **Burgruine** (`ruin`, Plan im Abschnitt „Gebäude 2: Burgruine“; fertig mit 25 Räumen, #01 bis #25, Skizzen in
  `tools/rooms/ruin/`, seit 06.12.2026 auch im Release im Menü).
  Bresche `ruin_breach` (Start, Mauer als Fassade mit V-Ausbruch, Schutthaufen davor), Vorplatz `ruin_forecourt` (Graben 8 Kacheln
  Wasser, `Drawbridge` am Hebel `ruin_gatehouse/Lever`, Treppe zur Wachstube auf dem anderen Ufer), Äußerer Hof `ruin_outer_yard`
  (Kuh, Brunnen, Rampe zur Torhausfassade, Treppe hinunter in den Kräutergarten), Kräutergarten `ruin_herb_garden` (Terrassen,
  Klappstuhl oben, Lindwurm-Statue `lindwurm_coiled_left` als Deko), Torhaus `ruin_gatehouse` (Durchgang unten, oben über die Leiter die Windenkammer mit dem Hebel, Schild
  „Drawbridge“, Treppe zum Wehrgang), Wehrgang `ruin_wall_walk` (Zinnen, eingestürzte Lücke über einer Grube, gelber Schlüssel auf
  dem Turm), Brunnenhof `ruin_fountain_yard` (gelbe Tür zur Ruinenhalle, Treppe zum Bergfried,
  Wasserspeier `Gargoyle`), Wachstube `ruin_guardroom` (Stellplatz `GuardChair` unter einer Nische mit Münzen, Medizinball).
  Teil 2: Ruinenhalle `ruin_roofless_hall` (Außenraum ohne Dach, Fassade mit Fensterlöchern, Holzgalerie mit der Treppe zur Kapelle),
  Rittersaal `ruin_great_hall` (Rampe zum Balkon mit der Treppe ins Archiv, blaue Tür zur Rüstkammer), Kapelle `ruin_chapel` (Empore
  mit Leiter, blauer Schlüssel, Spinne), Archiv `ruin_archive` (Regale, Kuriosität `crumpled_note` mit dem Hinweis auf die Höhlen-
  Geheimwand), Rüstkammer `ruin_armory` (nur die blaue Tür, roter Schlüssel, `armor_stand`), Treppenturm `ruin_stair_tower`
  (Zickzack-Bretter, Seil, grüne Treppe ins Schlafgemach), Schlafgemach `ruin_bedchamber` (Laterne), Bergfried `ruin_keep_lower`
  und `ruin_keep_upper` (Belohnung: Cola, Hähnchenkeule, Erste-Hilfe-Täschchen; oben Dach mit Zinnen, `outdoor`). 
  Teil 3 (Unterwelt, alle `dark`): Vorratskeller `ruin_storage_cellar` (Treppe hinauf in die Ruinenhalle, grüne Tür zum Weinkeller, rote
  Tür zum Zellengang, zwei Spinnen), Weinkeller `ruin_wine_cellar` (Wasserloch, Cola), Brunnenschacht `ruin_well_shaft` (Leiter durch den
  Boden in die Höhle, Wasser daneben), Höhle `ruin_cave` (`dark: true`, Leiter von oben auf einen Absatz, Höhlenspinnen, Geheimwand im
  Osten vor der Nische mit der Tür zum Geheimgang), Geheimgang `ruin_secret_passage` (Wippe vor dem Absatz mit der Tür zur
  Schatzkammer), Schatzkammer `ruin_treasury` (Schatz auf dem Podest), Zellengang `ruin_cell_corridor` (Zelle hinter einem Gitter am
  Hebel `CellLever`, Treppe hinunter), Verlies `ruin_dungeon` (grüner Schlüssel auf dem hohen Regal, Witwe). Pflichtweg: Hebel im Torhaus
  → gelb (Wehrgang) → blau (Kapelle) → rot (Rüstkammer) → grün (Verlies) → Weinkeller → Brunnenschacht → Höhle → Geheimwand →
  Wippe (Ball aus der Wachstube) → Schatz. Laterne (Schlafgemach) hilft in der Höhle, ist aber keine Pflicht. Abseits des Pflichtwegs (06.12.2026): Kamin-Gag (siehe „Kamin“),
  Feder auf dem Wehrgang, Posthorn in der Höhle und 12 Kuriositäten aus dem Stadtschloss (gleiche Bilder; Ralf: „mit den vorhandenen
  Bildern“), dazu Zettel, Wachs-Tube, Steinschwein und DVD, zusammen 17. Münzen vor einer Fassade
  setzt die Objektzeile `coin` (ein `c` im Raster leert die Kachel und stanzt ein Loch in die Fassade).
  **Zugbrücke im Generator:** Objektzeile
  `drawbridge`. Die Erreichbarkeitsprüfung (`room_exits()`/`bridge_lever()` im Smoke-Test) behandelt Ausgänge auf der
  Scharnier-Seite (gegenüber der Spitze) als „braucht den Hebel“; ein Hebel gilt als erreicht, sobald sein Raum erreicht ist.
- **Kacheln:** `tools/build_tiles.gd` baut `assets/tiles/atlas_<edges>.png` (je Kantenform, siehe „Raumthemen“), darin steht **nur die Form** jeder Kachel
  (zerklüfteter Umriss mit periodischen Profilen, Lichtkante oben links, dunkle Fuge, Innenband; fester Seed, 4 Varianten
  pro Terrain-Fall, Holz gerader). Die Fläche kommt aus den großen nahtlosen Texturen `assets/tiles/src/<stone|wood|
  background>_<tone>.png`: `assets/tiles/tile_fill.gdshader` legt sie in Welt-Koordinaten unter die Form (keine
  Kachelfugen, Wiederholung erst nach 20 x 14 Kacheln). Abweichung von Ralfs Vorgabe (zufällige 32-px-Ausschnitte im
  Atlas): die Ausschnitte ergaben ein sichtbares Raster. Pro Thema, Variante und Tonstufe ein TileSet mit eigenen Materialien.
  Der Hintergrund wird im Material um `BG_TINT` (ca. 25 % dunkler, leicht kühl) abgedunkelt, damit Arnold sich abhebt;
  die Texturdateien bleiben unverändert.
  Ablauf: `godot --headless --path . -s tools/build_tiles.gd`, dann `godot --headless --path . --import`, dann
  `... -s tools/build_tiles.gd -- --tileset`, danach die Räume mit dem Generator neu bauen (`--replace`), wenn sich das
  Atlas-Layout ändert. Referenz für den Look: `python tools/art/preview_edges.py <Ordner>`.
- **Schatten** (`tile_shadow.gd`): eine Maske mit einem Pixel pro Kachel (inkl. Geheimwände), linear gestreckt,
  `OFFSET` nach rechts unten, `STRENGTH`. Nicht im Atlas (ließ sich nicht sauber in 32 px abbilden).
- `SecretWall` zeigt in gekachelten Räumen ihre Ebene `Look` (sieht aus wie die Wand), in Greybox-Räumen ein Rechteck.

## Speichern (Entscheidungen von Ralf)

- Speichern überall möglich, Autosave als Standard, in den Optionen abschaltbar.
- Autosave: bei Raumwechsel, alle 30 s und beim Beenden. Drei rotierende Slots, der älteste wird überschrieben.
- **Pro Spieler ein Ordner** (siehe Architektur „Spielerprofile“), darin **pro Gebäude eigene Dateien:**
  `<building>_manual.json`, `<building>_autosave_0..2.json`. Die Ladeliste zeigt alle Gebäude des aktiven Spielers,
  „Continue“ im Hauptmenü lädt seinen neuesten Stand (kein automatisches Laden beim Start).
- Geschaffte Gebäude stehen getrennt in `progress.json` im Spielerordner (nicht im Spielstand).
- Gespeichert wird immer die **letzte sichere Position** (Figur stand stabil am Boden), nicht die aktuelle.
- Dateien werden erst als `.tmp` geschrieben und dann umbenannt. Beim Laden wird bei Defekt auf `.tmp` zurückgegriffen.
- Nach dem Laden kein sofortiger Autosave.
- Dass man nach einem Verlust den letzten Autosave laden kann, ist bewusst akzeptiert ("der Umweg ist der Preis").
- Im Game Over wird nicht autogespeichert, sonst würde der Umweg über den Autosave zerstört.

## Beschlossene Regeln (Steuerung, Leben, Modi, Gegner, Rüstung)

Design-Entscheidungen von Ralf (14.11.2026). Reihenfolge der Umsetzung siehe "Nächste Schritte".
Spieltexte, Meldungen und Bezeichner bleiben Englisch (siehe oben).

### Steuerung (gebaut)

| Aktion | Tasten |
|---|---|
| Laufen | links/rechts, A/D, Stick |
| Springen | **nur Leertaste** (Controller: A). Pfeil hoch und W springen NICHT mehr, sie sind fürs Klettern frei |
| Klettern, Treppe | hoch/runter, W/S, Stick |
| Tür öffnen | E oder Enter (Controller: X) |
| Karte | Tab (Controller: Back). `M` bleibt frei für Stumm |
| Inventar | I (Controller: Y) |
| Gegenstand benutzen | U (Controller: B), allgemein; bisher nur das Posthorn |
| Ton aus/an | M |
| Tastenübersicht | H (auch im Pausenmenü „Help“) |

Umgesetzt in `scripts/autoload/input_setup.gd` (Aktionen `move_up`, `move_down`).

### Verbindungen zwischen Räumen und Klettern (gebaut)

- **Tür:** E/Enter, wie gebaut. Optional mit Schlüssel.
- **Treppe:** eine Markierung im Raum. Nur hoch/runter auf dem Cursor löst sie aus, links/rechts bleibt
  normales Laufen. Führt in einen anderen Raum. Gleiche Daten wie die Tür (Ziel-Raum, Ziel-Spawn, optional Schlüssel).
- **Leiter:** Davorstehen, hoch/runter drücken, klettern. Kein Anspringen. Innerhalb eines Raums ein Kletterbereich.
  Eine Leiter am Raumrand führt beim Erreichen des Endes in den nächsten Raum.
- **Seil:** In der Luft anspringen (Richtung + Leertaste) und festhalten, loslassen mit Sprung zur Seite.
  Wann genau die Figur zupackt, soll ein einstellbarer Wert sein und beim Spielen getunt werden.
- Leiter und Seil sind technisch beide ein Kletterbereich, nur die Regel zum Festhalten unterscheidet sich.
- **Lesbarkeitsregel:** Alles, was Räume verbindet (Tür, Treppe, Leiter), sieht einladend und gestaltet aus.
  Eine Gefahr (Fallgrube, Wasserloch) ist ein düsteres Nichts am unteren Rand und hat nie eine Leiter oder Treppe.
- Wer in eine Grube fällt, landet NICHT in einem Keller. Keller erreicht man nur über Treppen und Leitern.
- Weitere Bausteine: **Hebel und Sperren** (Zustand wird gespeichert), **Zugbrücke** (Plattform, per Hebel hoch/runter). Gebaut, siehe Architektur.

### Leben, Gefahren, Fallschaden

- Standard: 5 Leben. Ab einer bestimmten Münzenzahl später ein Extraleben (spätere Priorität).
- Fallschaden: Wer von zu hoch stürzt, verliert ein Leben. Die Höhe ist ein einstellbarer Wert.
- Fallgrube, Wasserloch, Gitter: Leben verloren, Neustart an der letzten sicheren Position.
- **Bei 0 Leben ist das Spiel zu Ende** (Game Over, außer im Modus Entspannt). Game-Over-Bildschirm
  mit "Letzten Spielstand laden", "Neues Spiel" und "Hauptmenü" (siehe Musik-Auftrag, Teil 2, Punkt 4). Im Game Over kein Autosave.
- **Münzen:** werden gezählt, angezeigt und gespeichert. Geldsäcke und Schriftrolle erst später.
- **Karte (gebaut):** füllt sich beim Betreten der Räume automatisch (kein Zeichnen), siehe Architektur.

### Spielmodi

- Der Modus wird beim Spielstart gewählt, im Spielstand gespeichert und nicht mitten im Spiel gewechselt
  (später evtl. nur Wechsel zu leichter, noch nicht entschieden).
- **Entspannt (relaxed):** freundliche Gegner (seit 07.12.2026, vorher keine): gleich viele wie bei Anfänger, Berühren kostet
  nichts (`enemies_hurt = false` in `MODES`), Arnold wird ein Stück weggeschubst (`player._bumped()`: `BUMP_TIME` 0,25 s,
  `BUMP_SPEED` 140, nie über eine Kante oder in eine Gefahr, nicht am Seil oder an der Leiter, Sperre `BUMP_COOLDOWN` 1,2 s) und sagt
  reihum einen Satz aus `BUMP_LINES` („Oops!“ …), Ton `arnold_bump`. Draufspringen besiegt Läufer und Flieger wie sonst, die Spinne
  ist nur harmlos. Unendlich Leben mit Unendlich-Anzeige. Feste Hindernisse wie Fallgruben sind da, kosten aber kein Leben, man
  wird nur zurückgesetzt. Ein leerer Gegner-Wurf aus alten Spielständen wird in diesem Modus neu gewürfelt.
- **Anfänger (beginner):** 1 bis 4 Gegner pro Raum (feste und besiegbare zusammen; Ralf 21.11.2026: vorher 0 bis 4,
  dann blieben zu viele Räume leer).
- **Fortgeschritten (advanced):** 3 Leben. **Experte (expert):** 3 Leben (07.12.2026, Startwerte).
- **Gegner-Stufen** (Ralf 08.12.2026): Jeder Gegner-Platz hat eine Stufe `tier` (`beginner`, `advanced`, `expert`, Vorgabe
  `beginner`, Liste `GameState.ENEMY_TIERS`). `MODES[..]["enemies"]` ist ein Dictionary Stufe → [min, max]; gewürfelt wird
  Stufe für Stufe, jede nur aus ihren eigenen Plätzen (`room._roll()`/`_roll_tier()`). Anfänger und Entspannt nehmen nur
  Anfänger-Plätze, Fortgeschritten Anfänger plus eigene, Experte alle drei. Ein schwerer Platz trifft also nie einen
  Anfänger. Jeder Eingang braucht mindestens einen Anfänger-Platz (Smoke-Test). Generator: `enemy ... tier=expert`.
- Zuerst werden nur Entspannt und Anfänger gebaut.

### Gegner

- Jeder Raum hat feste **Gegner-Plätze**, jeder Platz hat eine Art (Läufer, Flieger, Spinne am Faden ...).
  Der Modus bestimmt nur, wie viele Plätze belegt werden. Mehr als die vorhandenen Plätze gibt es nie,
  dadurch überlagern sich nie zwei Gegner an einer Stelle. Zufallsauswahl mit Mindestabstand zum Eingang,
  nach dem Betreten kurze Schonzeit.
- **Der Wurf passiert einmal pro Raum beim ersten Betreten und wird im Spielstand gespeichert**
  (welche Plätze belegt sind, welche Gegner besiegt sind). Neuladen würfelt nicht neu.
- **Besiegbare Gegner** (Mario-Prinzip): Von oben draufspringen besiegt sie, von der Seite berührt kostet ein Leben.
  Großzügige Trefferfläche, nach einem Treffer kurz unverwundbar. Besiegte bleiben besiegt, auch bei Rückkehr in den Raum.
  Ein besiegter Gegner hinterlässt eine Münze (Motivation, ihn zu besiegen statt nur drüberzuspringen).
  Bewegung planbar, nie auf die Figur zu: **Läufer** (hin und her, dreht an Kanten und Wänden) und
  **Flieger** (pendelt auf fester Bahn). Beide besiegbar durch Draufspringen.
- **Feste Gegner:** feste Regel, nicht besiegbar, man weicht per Timing aus. Erstes Beispiel: Spinne am Faden
  (z. B. 2 s oben, dann runter, dann zurück). Mehrere Spinnen im Raum bekommen unterschiedliche Startphasen.

### Rüstung (gebaut, Regeln von Ralf 15.11.2026)

- Der Held findet irgendwo eine Rüstung (in einem Raum oder Geheimraum, ggf. hinter einem Schlüssel) und zieht sie an.
- Eine normale Rüstung hält **5 Treffer** von Läufern oder Fliegern, jeder kostet 20 % Härte, Leben bleiben.
  Danach ist sie verbraucht und **endgültig weg**: neue suchen oder ohne weiterspielen.
- **Komplett weg** (Leben bleiben) bei: Spinne (gefährlicherer Gegner), Grube/Wasser/Gitter (Neustart an der
  sicheren Position) und Fallschaden (ein schwerer Mann in Rüstung knallt erst recht auf, kein Umfallen).
- Draufspringen nutzt die Rüstung nicht ab. Im Modus Entspannt verliert sie nie etwas.
- Neue Rüstung bei angeschlagener: Arnold zieht sie an (wieder 100 %). Bei voller bleibt die neue liegen.
- Später evtl.: langsamer mit Rüstung, echte Grafik als Overlay. Jetzt noch nicht.

## Grafik und Lizenzen

- Eigene Fotos (Mauerwerk, Stein, Holz) als Vorlage, per KI verfremdet. Figur und Gegner müssen anders entstehen.
- KI-Modelle nur mit Lizenz, die die Weitergabe der Ergebnisse erlaubt (z. B. FLUX.1 [schnell], Qwen-Image,
  Apache-2.0). **FLUX.1 [dev] nicht verwenden** (nicht-kommerziell).
- Keine Personen, Kennzeichen oder fremde Werke in den Vorlagefotos.
- Jedes Asset in `assets/LICENSE-ASSETS.md` eintragen (Herkunft, Modell, Vorlage, Lizenz).
- Code unter MIT (`LICENSE`).

## Tests

```
godot --headless --path . -s tests/smoke_test.gd
```

- `godot` ist bei Ralf eine `godot.cmd`, die auf die `_console`-Exe zeigt. Die Datei **nicht umbenennen**,
  der Starter sucht sich die normale exe über seinen eigenen Namen.
- Der Test spielt als **Test-Spieler** `__test__` (und `__test_b__`) und löscht nur deren Ordner, nie echte Profile:
  `PlayerProfiles.remember = false`, am Ende prüft er, dass `user://players.cfg` und alle Dateien echter Profile
  unverändert sind. Er schaltet zu Beginn auf Englisch.
- Jeder Engine- oder Skriptfehler während des Laufs (`SCRIPT ERROR`, `push_error`) macht den Test rot (`ErrorLog`,
  ein `Logger`, ab Godot 4.5). Warnungen zählen nicht. Bricht `_run()` selbst durch einen Fehler ab, beendet ein
  Watchdog den Test nach `WATCHDOG_SECONDS` (300 s, normaler Lauf ca. 100 s) als fehlgeschlagen, statt zu hängen.
- Nach jeder Änderung an Raumwechsel, Speichern oder Spielstand den Test laufen lassen und bei neuen
  Funktionen einen passenden Abschnitt ergänzen.
- Den Spielspaß kann der Test nicht prüfen. Spielgefühl, Optik und Timing testet Ralf selbst.

## Figur Arnold einbauen (erledigt)

Die Spielfigur heißt **Arnold**: ein gelangweilt-sympathischer Wanderer in gelber Regenjacke, olivgrünem
Fischerhut und mit kleinem Tagesrucksack (Anti-Held, knuffig). Die Grafik liegt fertig in `assets/characters/`
und ist committet. Sie ersetzt das gelbe Platzhalter-Rechteck, das bisher in `Player._draw()` gezeichnet wird.
Ralf will vor allem **sehen, wie die Figur im Spiel wirkt**. Ob es gut aussieht, kann nur er beurteilen
(du kannst das Spiel nicht ansehen), also halte alle Größen und Tempi in Konstanten am Anfang des Skripts
und sag ihm am Ende, worauf er beim Testen achten soll.

### Vorhandene Dateien (`assets/characters/`)

| Datei | Größe | Inhalt |
|---|---|---|
| `arnold_side_full.png` | 621 x 1226 | Seitenansicht, schaut nach **rechts**. Fußlinie (Bodenkontakt) bei y = 1215, Körpermitte bei x ≈ 310 |
| `arnold_side_64.png`, `arnold_side_96.png` | vorskaliert | gleiche Figur in 64 bzw. 96 px Höhe (Ausweichlösung, falls die Verkleinerung unscharf wirkt) |
| `arnold_climb_a.png`, `arnold_climb_b.png` | 641 x 1196 | Rückansicht an der **Leiter**, B ist die Spiegelung von A (andere Hand oben). Füße am unteren Bildrand, gleicher Maßstab wie die Seitenansicht |
| `arnold_rope_hang.png`, `arnold_rope_bent.png`, `arnold_rope_bent_tuck.png`, `arnold_rope_pull.png` | alle 501 x 1236 | Rückansicht am **Seil**, vier Posen auf gemeinsamer Leinwand. Griffpunkt (Faust-Mitte am Seil) bei **x = 264, y = 0** (Oberkante). Die Bilder dürfen ohne Versatz getauscht werden |
| `parts/arnold_body.png`, `arnold_arm.png`, `arnold_leg_near.png`, `arnold_leg_far.png` | alle 621 x 1226 | Teile der Seitenansicht für die Laufanimation (Teil B), Pivots in `parts/arnold_parts.md` |

Nicht ändern: Kollisionsform (24 x 44), Physik, Steuerung, Kletterlogik. Es geht nur um die Darstellung.
Der Ursprung des Spielers bleibt an den Füßen.

### Teil A: Bilder statt Rechteck (erledigt)

1. Neuer Kindknoten `Visual` (Node2D) im `scenes/player.tscn`, dazu `scripts/player_visual.gd`.
   `_draw()`, `queue_redraw()` und `_drawn` in `player.gd` entfallen. Das Blinken in `Player._process`
   (`modulate.a`) muss weiter funktionieren (Kinder erben `modulate`).
2. **Maßstab:** Konstante `VISUAL_HEIGHT := 64.0` = Höhe der Figur in Spielpixeln, bezogen auf 1215 Quellpixel
   (Hut bis Sohle). Faktor `scale = VISUAL_HEIGHT / 1215.0` gilt für ALLE Bilder (sie sind im selben Maßstab
   erzeugt). Zum Vergleich: Tür 48 x 80, Kachel 32, Kollisionsbox 24 x 44. Der Hut ragt also etwas über die
   Kollisionsbox hinaus. Das ist gewollt, Ralf entscheidet nach dem Test, ob die Box angepasst wird.
3. **Zustände und Bilder:**
   - Normal (Boden, Sprung, Fall): `arnold_side_full.png`. Blickrichtung über `Visual.scale.x = facing * scale`
     (das Bild schaut nach rechts, links wird gespiegelt). Fußpunkt der Textur auf den Ursprung legen:
     Sprite unten mittig bei (310, 1215) verankern.
   - Leiter: abwechselnd `arnold_climb_a` und `arnold_climb_b`, Wechsel alle `LADDER_FRAME_DISTANCE := 14.0`
     Pixel vertikaler Bewegung (rauf und runter). Steht Arnold still, bleibt das letzte Bild stehen.
     Keine Spiegelung nach `facing` (Rückansicht). Horizontal auf die Leiterachse (x = 0 des Spielers) mittig setzen.
   - Seil: Zyklus aus vier Posen in dieser Reihenfolge: `hang`, `bent`, `bent_tuck`, `pull`, dann wieder `hang`.
     Ein voller Durchlauf pro `ROPE_CYCLE_DISTANCE := 40.0` Pixel Bewegung nach oben. Beim Abwärtsklettern läuft
     die Reihenfolge rückwärts. Steht Arnold still, zeigt das Bild `hang` (optional ein sanftes Schaukeln
     um +-2 Grad um den Griffpunkt, nur kosmetisch). Keine Spiegelung.
     **Anker:** Griffpunkt (264, 0) des Bildes liegt auf dem Seil, `ROPE_HANG` ist der Abstand Hände zu Füßen.
     Die Figur ist dort etwa `1236 * scale` hoch (ca. 65 px), also `ROPE_HANG` entsprechend anpassen
     (aktuell 40) und prüfen, dass Greifen, Klemmen an Seilanfang/-ende und Absprung weiter stimmen.
   - Die Posen `bent` und `bent_tuck` heben den Körper nur um ca. 54 Quellpixel (ca. 3 px im Spiel)
     Richtung Hände. Das ist Absicht und keine Positionsänderung der Figur.
4. **Texturfilter:** Das Verkleinern von 1226 auf 64 px (Faktor ca. 19) flimmert ohne Mipmaps. Mipmaps für die
   Dateien in `assets/characters/` aktivieren (`mipmaps/generate=true` in den `.import`-Dateien, danach neu
   importieren) und an den Sprites `texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS` setzen. Sieht es
   trotzdem unsauber aus, die vorskalierten `arnold_side_64/96.png` verwenden und das in einem Satz melden.
   Die geänderten `.import`-Dateien mit committen.
5. **Tests:** Die Bildauswahl als reine Funktion schreiben (Eingabe Zustand, Art des Kletterziels,
   zurückgelegte Strecke, Ausgabe Texturname oder Index) und im Smoke-Test prüfen: Normal, Leiter A/B-Wechsel,
   Seil-Reihenfolge inklusive Rückwärtslauf, Stillstand. Zusätzlich prüfen, dass alle Texturen laden.
   `godot --headless --path . -s tests/smoke_test.gd` muss grün bleiben.
6. Commit auf Englisch, getrennt von Teil B.

### Teil B: Laufanimation aus Teilen (erledigt)

Ziel: Arnold schlurft beim Laufen, statt als starres Bild zu gleiten. Technik: Cut-out-Puppe aus den vier Teilen.

- Aufbau: `Visual` mit Kind `Parts` (Position so, dass der Punkt (310, 1215) der Quellbilder auf dem Ursprung
  liegt). Zeichenreihenfolge von hinten nach vorn: `leg_far`, `leg_near`, `body`, `arm`. Alle Teile haben dieselbe
  Leinwand 621 x 1226 und liegen ohne Versatz übereinander. Jedes bewegliche Teil hängt an einem Gelenkknoten
  (Node2D) an seinem Pivot, das `Sprite2D` darin hat `centered = false` und `position = -pivot`.
- Pivots (Quellpixel): `arm` (225, 640), `leg_near` (290, 925), `leg_far` (380, 925). `body` bewegt sich nur.
- Gehzyklus mit Phase `ph` (0 bis 2 Pi), der Phasenfortschritt hängt an der zurückgelegten Strecke:
  `WALK_CYCLE_DISTANCE := 60.0` Spielpixel pro voller Phase.
  - `leg_near.rotation_degrees = 24 * sin(ph)`, `leg_far.rotation_degrees = -24 * sin(ph)`
    (Achtung, Vorzeichen: Godot dreht positiv im Uhrzeigersinn. Bei einer nach rechts schauenden Figur
    schwingt ein herabhängendes Bein oder der Arm damit nach HINTEN. **Vorn = negativ.** Für den Gehzyklus ist das
    egal, weil die Beine symmetrisch schwingen, für Sprung und Sturz unten zählt es.)
  - `arm.rotation_degrees = -16 * sin(ph)` (gegenläufig zum nahen Bein)
  - Körper und Arm heben sich um `abs(sin(ph)) * 18` Quellpixel nach oben, die Beine nicht.
- Stillstand: Teile fließend (kurz) in die Ruhepose zurück, leichtes Atmen (Körper +-5 Quellpixel, langsam)
  ist willkommen. In der Luft: Ruhepose oder die Beine leicht verdreht, nichts Aufwendiges.
- Leiter und Seil bleiben bei den Bildern aus Teil A (Rückansicht).
- Winkel, Tempo und Hubhöhe sind Konstanten und werden nach Ralfs Spieltest getunt. Der Gang soll schlurfig und
  entspannt wirken, nicht sportlich.
- Test: Reine Funktion für die Gelenkwinkel zu gegebener Phase mit ein paar Stichproben. Eigener Commit.

### Danach (nicht jetzt)

Treffer-Zucken bei Gegnerkontakt, Idle-Animation (Seufzen, auf die Uhr schauen), Rüstungs-Variante als
Overlay, Staub beim Landen. Alles erst auf Ralfs Wunsch. (Sprung und Sturz: siehe nächsten Abschnitt.)

## Arnold: Sprung und Sturz (erledigt)

Ralf hat Teil A und B getestet und findet Arnold gelungen. Jetzt fehlen zwei Animationen. Beide laufen mit der
bestehenden Puppe aus `scripts/player_visual.gd`, es gibt dafür **keine neuen Bilder**. Es geht nur um die Darstellung:
Kollision, Physik, Fallschaden-Regel und Steuerung bleiben, bis auf den kleinen Eingriff in die Spielersteuerung
bei Teil 2 (siehe dort). Ralf hat eine Vorschau der Posen gesehen (gerendert mit denselben Teilen): Wenn dein Ergebnis
davon stark abweicht, melde es ihm.

**Vorzeichen:** Godot dreht positiv im Uhrzeigersinn. Bei der nach rechts schauenden Figur schwingt ein herabhängender
Arm oder ein Bein dadurch bei positivem Winkel nach HINTEN, **vorn/oben ist negativ**. Winkel unten sind in Godot-Vorzeichen
angegeben. Korrigiere auch den Kommentar zu `AIR_LEG_*`/`WALK_*` in `player_visual.gd`, falls dort "positiv = vorwärts" steht.

### Teil 1: Sprung (Squash and Stretch) (erledigt)

Vorbereitung an der Puppe:
- Der Körper-Joint bekommt seinen Pivot an der Hüfte `HIP = Vector2(330, 925)` (bisher `Vector2.ZERO`), damit er sich um die
  Hüfte stauchen und strecken lässt (`joint.scale`). `sprite.position = -pivot` wie bei den anderen Teilen.
- Die Schulter folgt dem Körper: `arm_joint.position = HIP + (ARM_PIVOT - HIP) * body_scale + Vector2(0, drop - lift)`.
- Beine: `joint.scale = Vector2(leg_sx, leg_sy)` um den Hüftpivot. Beim Hocken (`leg_sy < 1`) müssen Körper, Arm und Beine
  um `drop = 290 * (1 - leg_sy)` Quellpixel nach unten, damit die Sohlen auf dem Boden bleiben. Bei `leg_sy >= 1` ist `drop = 0`.
- Die einfache Luftpose (`AIR_LEG_*`, `_air_amount`) wird durch das Folgende ersetzt.

Posen (Quellpixel und Grad, Godot-Vorzeichen; `bsx/bsy` = Körper-Skalierung, `lsx/lsy` = Bein-Skalierung):

| Pose | Wann | Körper | Beine | Arm | Beine drehen (near / far) |
|---|---|---|---|---|---|
| `rise` | in der Luft, `velocity.y < -120` | bsx 0.96, bsy 1.06 | lsy 1.0 | -100 (vorn hoch) | +15 / -7 (hinten nachgezogen) |
| `apex` | in der Luft, `abs(velocity.y) <= 120` | 1.0 / 1.0 | 1.0 | -70 | -10 / +6 |
| `fall` | in der Luft, `velocity.y > 120` | bsx 0.98, bsy 1.03 | 1.0 | -35 | -21 / +13 (Beine nach vorn gestreckt) |
| `land` | `LAND_SQUASH_TIME := 0.12` s nach dem Aufsetzen | bsx 1.07, bsy 0.85 | lsx 1.07, lsy 0.70 | -12 | 0 / 0 |

Dazwischen weich überblenden (`move_toward` mit kurzer Zeit, `POSE_BLEND_TIME` oder kürzer), nicht springen. Beim Wechsel von
`land` zur Ruhe läuft die Skalierung über `POSE_BLEND_TIME` zurück auf 1.
Der Absprung selbst hat **keine Verzögerung**: Der Sprung reagiert sofort, die Streckung (`rise`) beginnt mit dem Absprung.
Die Hocke gibt es also beim Landen (`land`), vor dem Absprung nicht. (Option für später, nur auf Ralfs Wunsch:
`JUMP_CROUCH_TIME := 0.06` Sekunden echte Verzögerung mit Hocke vor dem Absprung. Das würde die Physik ändern.)
Die Landung staucht stärker, je höher der Fall war: `bsy` zwischen 0.92 (kleiner Hüpfer) und 0.78 (ab `FALL_DAMAGE_HEIGHT`),
nach der Fallhöhe interpoliert. Das gilt auch im Modus Entspannt, wo es keinen Schaden gibt.

Die Armhaltung ist absichtlich nicht höher als etwa -105 Grad: Darüber liegt die Hand vor Gesicht und Hut.

Reine Funktion `jump_pose(kind: String) -> Dictionary` (Winkel, Skalierungen) und die Auswahl der Pose aus `velocity.y` und
Bodenkontakt als eigene reine Funktion, beide im Smoke-Test mit Stichproben prüfen.

### Teil 2: Sturz mit Leben verloren (Arnold liegt kurz am Boden) (erledigt)

Wann: bei **Fallschaden**, wenn der Modus Leben kostet (`GameState.hazards_cost_life()`). Im Modus Entspannt gibt es
keinen Sturz, nur die starke Landungs-Stauchung aus Teil 1. Gegnertreffer und Gefahren mit Neustart (`reset = true`)
bekommen diese Animation **nicht**. Dafür muss `player_hurt` den Grund mitliefern (z. B. zweites Argument `cause: String`
mit `"fall"`, `"enemy"`, `"hazard"`), alle Sender und Tests anpassen.

Ablauf (Konstanten oben im Skript, Zeiten in Sekunden):
1. `KNOCKDOWN_FALL_TIME := 0.20`: Arnold kippt nach hinten (auf den Rucksack). Die Puppe dreht sich um die Füße von 0 auf
   **-90 Grad** (gegen den Uhrzeigersinn, bei gespiegelter Figur dank Spiegelung automatisch richtig). Dazu ein kleiner Hüpfer
   (ca. 14 px) in der ersten Hälfte. Ease-out (sofort schnell kippen; Ease-in sah aus wie erst stehen bleiben, dann umfallen).
2. `KNOCKDOWN_LIE_TIME := 0.9`: Er liegt auf dem Rücken. Arm bei -100 Grad leicht schwingend (`+- 6` Grad), fernes Bein bei
   -12 Grad leicht zuckend. Drei kleine gelbe Sterne (Kreise, Radius 2 px, kein Bild) kreisen flach über dem Kopf
   (Bahn ca. 8 px breit, ca. 2 px hoch, ca. 5 rad/s).
3. `KNOCKDOWN_GETUP_TIME := 0.35`: Aufrichten in umgekehrter Reihenfolge (Drehung zurück auf 0, Ease-out, am Ende kurz
   `land`-Stauchung), danach normale Steuerung.

Rotation um die Füße: Zwischenknoten `Rig` im Ursprung der Figur, `Parts` liegt darin (bisher direkt unter `Visual`).
**Auf den Boden legen:** Nach der Drehung hängt der Rucksack unter dem Boden. Hebe die Puppe um
`LIE_DROP := 310 - min_x` Quellpixel (min_x = kleinstes x des Körperteils, gemessen ca. 2, also LIE_DROP etwa 308 Quellpixel,
das sind ca. 16 Spielpixel) an, mit der Drehung mitlaufend: `Rig.position.y = -LIE_DROP * abs(sin(angle))`
(in Quellpixeln, die Skalierung übernimmt `Visual`; für Zwischenwinkel nur eine Näherung, das genügt).
Prüfe im Test oder per Augenschein, dass nichts im Boden steckt und nichts schwebt.

Spiellogik dazu:
- Der Sturz-Auslöser setzt `controls_enabled = false` für die Gesamtdauer (0.20 + 0.9 + 0.35) und macht Arnold in dieser Zeit
  plus 0.5 s danach unverwundbar (Gegner dürfen ihn nicht erneut treffen). Das Blinken bei Unverwundbarkeit ist
  **während des Liegens aus**, erst nach dem Aufstehen an.
- Die Position bleibt, wo er gelandet ist (kein Neustart, kein Einblenden). Es wird weder gespeichert noch ein Autosave ausgelöst.
- Verliert er das **letzte Leben** (Game Over), bleibt Arnold liegen (kein Aufstehen), Sterne laufen weiter, das Game-Over-Menü
  öffnet sich wie bisher, spätestens nach `KNOCKDOWN_FALL_TIME`.
- Laden, Raumwechsel und Neustart setzen die Darstellung sofort zurück (`reset_motion()`), damit nie jemand liegend im
  neuen Raum steht.

Tests: reine Funktion `knockdown_pose(t)` (Winkel, Hub, Sterne sichtbar ja/nein) mit Stichproben bei t = 0, 0.2, 0.5, Ende;
Smoke-Test: Fallschaden in Modus `beginner` schaltet die Steuerung aus und nach der Gesamtdauer wieder an, in `relaxed`
bleibt sie an, bei letztem Leben bleibt sie aus. `godot --headless --path . -s tests/smoke_test.gd` muss grün bleiben.

Zwei getrennte Commits auf Englisch (Teil 1, Teil 2). Sag Ralf am Ende, worauf er beim Testen achten soll
(Sprunggefühl, Landung nach hohem Fall, Liegedauer).

## Inventar und Gebäude (erledigt, Entscheidung von Ralf 17.11.2026)

**Es gibt keine Level.** Ein früherer Entwurf mit fünf Leveln, Schatzgittern zwischen Abschnitten und Level-Themen ist
verworfen: Das Spiel ist ein entspannter Erkundungs-Plattformer, man kann jederzeit pausieren und speichern, also braucht
es keine Häppchen mit Abschluss. Stattdessen gibt es **Gebäude unterschiedlicher Größe**, die man im Hauptmenü wählt:

| id (Platzhalter) | Beschreibung | Räume |
|---|---|---|
| `town_palace` | kleines Stadtschloss, steht in der Stadt, **kein Burggraben, keine Zugbrücke** | ca. 10 |
| `castle` | größeres Schloss | ca. 25 bis 30 |
| `fortress` | große Burg | 50 und mehr |

Jetzt gebaut wird nur das Stadtschloss. Die Namen und Größen sind Platzhalter, Ralf ändert sie, wenn ihm etwas Besseres
einfällt. Reihenfolge: **Teil 1 Inventar, Teil 2 Gebäude-System, Teil 3 Raumgenerator und Stadtschloss**, je ein eigener
Commit. Dieser Auftrag und der Audio-Auftrag berühren beide `main.gd` und `menu.gd`, deshalb nicht gleichzeitig bauen.

### Teil 1: Inventar (erledigt)

Heute gibt es `GameState.keys` (Farben, nie verbraucht: ein Schlüssel öffnet alle Türen seiner Farbe, die Tür merkt sich
`unlock_door`). Das bleibt so (einfach und fair) und wird zum Inventar ausgebaut:

1. **Schlüsselfarben:** vorerst bleiben es die vier vorhandenen (`red`, `green`, `yellow`, `blue`). Weitere Farben (gold,
   silver, violet ...) sind später nur ein Eintrag in `GameState.KEY_COLORS` samt `key_color()` und `key_phrase()`.
   Dafür die Farbliste an **einer** Stelle halten, `door.gd`, `stairs.gd` und `key_pickup.gd` lesen sie von dort.
2. **Gegenstände** (Arten und Beispiele siehe Teil 4, die Technik hier ist allgemein): `GameState.items: Array[String]` (jeder Gegenstand höchstens einmal, im Spielstand, alte Stände laden
   mit leerer Liste), `add_item(id)` und `has_item(id)`. Die Daten stehen in `GameState.ITEMS` (`id` →
   `{title, text, kind}`, Englisch, `kind` = `curiosity`, `part`, `tool` oder `food`, z. B.
   `"rubber_duck": {"title": "Rubber Duck", "text": "...", "kind": "curiosity"}`). Unbekannte ids werden beim Laden
   verworfen. In Teil 1 hat noch kein Gegenstand eine Wirkung, die kommt mit Teil 4.
3. `scenes/item_pickup.tscn` mit `item_pickup.gd` (Ursprung Mitte, Export `item_id`), eingesammelt wie ein Schlüssel über
   `collected_items`, Meldung `You found the <title>!`. Für den Test gibt es einen Gegenstand `test_item` in einem Testraum.
4. **Anzeige:** Das HUD zeigt die Schlüssel als kleine farbige Schlüsselsymbole in einer Reihe (so wie heute gezeichnet).
   Dazu eine **Inventaransicht** im Pausenmenü (und auf `I`): Schlüssel, Gegenstände mit Titel und Text, Münzen, Rüstung.
5. **Waffe:** Ralf will später evtl. eine Waffe, mit der man Gegner bekämpft. Das ändert das Kampfsystem (heute:
   draufspringen) und ist **ausdrücklich nicht Teil dieses Auftrags**. Das Inventar muss nur so gebaut sein, dass ein
   Gegenstand später eine Wirkung bekommen kann (ein `match` auf die id an der Stelle, wo sie wirkt, genügt).
6. Tests: `add_key` und Tür mit `required_key` für jede Farbe aus `KEY_COLORS`, Gegenstände überstehen `to_dict`/`from_dict`, alter
   Spielstand ohne `items` lädt, Gegenstand erscheint nach dem Einsammeln nicht wieder, unbekannte id wird verworfen.

### Teil 2: Gebäude-System (erledigt)

Umgesetzt mit einer Abweichung (Entscheidung Ralf 17.11.2026): `buildings_done` steht nicht im Spielstand, sondern in
`user://progress.json` (Spielstände sind pro Gebäude getrennt, das Häkchen soll über alle Spiele gelten). `castle` und
`fortress` kommen erst in `BUILDINGS`, wenn ihre Räume existieren. Testräume behalten ihre `map_cell` (eigenes Gebäude,
eigene Koordinaten). (Später geändert, 21.11.2026: `progress.json` und die Spielstände liegen pro Spieler im Profilordner, siehe „Spielerprofile“; Dateinamen wie `user://save_town_palace_0.json` unten sind nur noch das Muster.)

1. **Daten:** `GameState.BUILDINGS` (id → `{title, start_room, start_spawn}`), `GameState.building` (aktuelles Gebäude) und
   `GameState.buildings_done: Array[String]`, beides im Spielstand. Alte Stände laden als `town_palace`. Jeder Raum hat
   ein Exportfeld `building` (Standard `town_palace`) in `room.gd`. Die bisherigen Räume `room_01` bis `room_03` gehören
   zum Stadtschloss, `room_01` bleibt die Start-ID.
2. **Spielstände pro Gebäude:** Münzen, Leben, Inventar, besuchte Räume, Rüstung, Gegner-Würfel, alles bleibt pro
   Spielstand und damit pro Gebäude. Die drei rotierenden Autosave-Slots gelten **pro Gebäude** (z. B.
   `user://save_town_palace_0.json`), sonst überschreibt Spielen im zweiten Gebäude den Fortschritt im ersten. Lies
   dazu `save_manager.gd` und halte das Schreiben über `.tmp` bei. Alte Dateien einlesen ist nur nötig, wenn es billig
   geht (das Spiel ist nicht veröffentlicht).
3. **Menü:** Neues Spiel führt über die Auswahl des Gebäudes (Titel, Raumzahl, Haken bei geschafften) zur Modus-Wahl und
   dann zum Start. **Alle Gebäude sind frei wählbar**, keine Freischaltung. Die Ladeliste zeigt pro Spielstand den
   Gebäudetitel. Im Pausenmenü gibt es `Main menu` (vorher automatisch speichern), damit man das Gebäude wechseln kann.
4. **Karte:** `map_view.gd` zeigt nur Räume des aktuellen Gebäudes. Jedes Gebäude hat sein eigenes Koordinatensystem für
   `map_cell`. Raum-Nummern (Dev-Anzeige) laufen pro Gebäude von 01 an, Testräume ab 90.
5. **Ziel eines Gebäudes:** `scenes/treasure.tscn` mit `treasure.gd` (Ursprung Mitte), eingesammelt wie ein Schlüssel über
   `collected_items`. Beim Einsammeln: `GameState.buildings_done` ergänzen, Meldung `<title> cleared!`, dann eine
   **Endansicht** im Menü: „You cleared <title>“, Münzen, Spielzeit, Knöpfe `Keep exploring` (weiterspielen, man darf
   noch Münzen und Geheimnisse suchen) und `Main menu`. Später können hier Credits laufen. Neu im Spielstand:
   `play_time` (Sekunden, zählt nur im laufenden Spiel, nicht im Menü).
6. **Aufräumen:** Testräume bilden das Gebäude `test`, das nur in Debug-Builds im Menü steht (`OS.is_debug_build()`), mit
   Nummern ab 90 und weit unten auf der Karte. (Später geändert: keine Treppe mehr aus der Eingangshalle, nur die Gebäude-Wahl.)
7. Tests: Gebäude-Daten vollständig (Startraum und Spawn existieren), Spielstand speichert und lädt `building`,
   `buildings_done` und `play_time`, zwei Gebäude haben getrennte Slots, Treasure setzt `buildings_done`, Karte filtert
   nach Gebäude.

### Teil 3: Raumgenerator und Stadtschloss (erledigt)

Umgesetzt, siehe Architektur („Raumgenerator“, „Stadtschloss“). Der Smoke-Test prüft für alle Räume Ziele, Spawns und
Gegner-Abstände, für das Stadtschloss die Erreichbarkeit (Schlüssel, Schatz, Hebel) und das Werkzeug selbst. Die
schwierigen Wege (Seile im Keller und Turm, Ballsaal bis zum Hebel, Weinkeller, Podest) wurden einmal per Skript mit
der echten Sprungphysik nachgespielt, nicht im Test. Gitter innerhalb eines Raums modelliert die Erreichbarkeit nicht.

Räume sind große Szenen mit Kacheln (im `.tscn` Binärdaten), von Hand nicht schreibbar. Darum ein Werkzeug:

1. `tools/build_rooms.gd` (Aufruf `godot --headless --path . -s tools/build_rooms.gd`) liest Textskizzen
   `tools/rooms/<building>/<room>.txt` und baut daraus die `.tscn`. Aufbau einer Skizze: Kopfzeilen
   (`title`, `building`, `map_cell`, `number`, `music`), ein Zeichenraster (ein Zeichen = eine Kachel, Spalten und Zeilen
   passend zu `ROOM_SIZE`, Legende: `#` Stein, `=` Holzplattform, `H` Leiter usw.) und darunter Objektzeilen, z. B.
   `door ToCellar x=600 y=640 target=cellar/from_hall key=red` oder `enemy Walker1 walker x=800 y=448`.
2. Kacheln über das Terrain (saubere Kanten), Hintergrund automatisch, Türen, Treppen, Leitern, Schlüssel, Münzen,
   Gegner-Plätze, Hebel usw. als Instanzen der vorhandenen Szenen. **Das Werkzeug erzeugt nur Räume, die es noch nicht
   gibt, und überschreibt nie etwas.** Die `.tscn` ist danach die Quelle der Wahrheit (Ralf bearbeitet sie im Editor).
3. Die Geheimwand zeichnet in Kachelräumen mit der Stein-Kachel aus dem Atlas statt mit einem Rechteck, sonst verrät sie
   sich sofort.
4. **Stadtschloss:** ca. 10 Räume. `room_01` wird die Eingangshalle, `room_02` die Bibliothek, `room_03` die
   Schatzkammer mit dem Treasure (Test-Text „Prototype goal reached“ entfernen). Dazu ca. 7 neue Räume, mehrere
   Schlüsselfarben (mindestens `red`, `green`, `blue`), eine Geheimwand, Leitern, ein Seil, ein bis zwei Läufer, eine
   Spinne, ein Hebel mit Gitter. Kein Wasser-Burggraben, keine Zugbrücke. Gegner-Plätze und `map_cell` in jedem Raum.
5. Tests im Smoke-Test: jeder Raum lädt und passt auf den Bildschirm, jede Tür, Treppe und Leiter zeigt auf einen
   existierenden Raum und Spawn, jeder Spawn steht über festem Boden oder im Leiterbereich, Gegner-Plätze haben
   `MIN_ENEMY_DISTANCE` zum Eingang, **Erreichbarkeit** (Breitensuche über Räume, Schlüssel und Gitter: Treasure ist
   erreichbar, kein Schlüssel liegt hinter seiner eigenen Tür). Optional eine Warnung „Lücke breiter als maximale
   Sprungweite“ aus den Sprungkonstanten in `player.gd`. Ob ein Sprung wirklich schaffbar ist, merkt Ralf beim Spielen.
6. Erst wenn das Stadtschloss sich gut anfühlt (Raumgröße, Sprungweiten, Gegnerdichte), kommen `castle` und `fortress`.

### Teil 4: Gegenstände mit Funktion und Humor (erledigt, 17.11.2026)

Alle sechs Arten umgesetzt (je ein Commit), siehe Architektur. Entscheidungen von Ralf: Kurbel ist Pflicht (Hebel im
Ballsaal), zwei Bonusräume (Abstellkammer hinter der vernagelten Tür, Tresorraum hinter der Wappentür). Das Stadtschloss
hat damit 12 Räume und 12 Kuriositäten. Die sechs zusätzlichen Kuriositäten-Texte (USB-Kabel, Dose, Kaffeebecher,
Besucherausweis, Salzstreuer, Zinnbecher) und die Texte der Werkzeuge und Wappenteile liest Ralf noch gegen.

Ralf will Gegenstände, die **witzig und ein bisschen puzzlig** sind. Die Komik kommt aus den kurzen Texten (trocken,
Englisch, ein Satz). Alles bleibt einfach: nichts wird in einem Menü gebastelt, nichts verbraucht Arbeit vom Spieler.
Grafik: erstmal gezeichnete Platzhalter wie bei den Schlüsseln, echte Bilder kommen später (Design folgt).

Reihenfolge (jede Art erst, wenn die davor läuft und getestet ist):

1. **Essen (`food`): gibt ein Leben zurück.** (Ersetzt durch „Boost-Essen und Leben-Item“, 22.11.2026.) Zum Beispiel `pie` und `chicken_leg`, liegen in Räumen. Beim Einsammeln wird
   sofort gegessen (Meldung `You eat the pie. +1 life`), Effekt `extra_life`. **Nur wenn es hilft:** sind die Leben schon
   voll (`GameState.max_lives()` = Startleben des Modus), bleibt das Essen liegen (Meldung `Not hungry right now.`) und
   man kann später wiederkommen. Das Essen zählt erst als eingesammelt, wenn es gegessen wurde. In Modi mit
   unendlichen Leben wirkt es nicht und ist ein normales Sammelstück.
2. **Kuriositäten (`curiosity`):** reine Sammelstücke mit Titel und Text, ohne Wirkung. Im Inventar gruppiert mit
   Zähler `Curiosities 3/12` (Gesamtzahl pro Gebäude), die Endansicht zeigt ihn auch. Startvorrat an Ideen (Texte und
   weitere schreibt der VS-Code-Claude im selben Ton, Ralf liest sie gegen): `rubber_duck` „Squeaks. Nobody will
   explain this.“, `moldy_sandwich` „Older than the castle's plumbing.“, `dented_crown` „Somebody sat on it. Somebody
   heavy.“, `left_gauntlet` „Where is the right one? Not my problem.“, `stern_portrait` „Its eyes follow you. Rude.“,
   `single_sock` „Royal, probably.“
3. **Werkzeuge an festem Ort (`tool`), Schlüssel-Prinzip:** `required_item` bei Tür, Treppe und Hebel (neben
   `required_key`). Die Zahl der Typen bleibt klein:
   - `crank`: Der **Hebel hat keinen Griff** (`lever.gd` mit `required_item = "crank"`). Ohne Kurbel Meldung
     `The lever has no handle.`, mit Kurbel wird sie beim ersten Benutzen eingesetzt (verlässt das Inventar, bleibt als
     Merker im Spielstand, ähnlich `unlock_door`).
   - `gear`: ein kaputter Mechanismus (Gitter oder Aufzug) braucht das Zahnrad, gleiches Prinzip.
   - `meat_hook` (Fleischerhaken, ersetzt das frühere Brecheisen): Er ist das Hebelwerkzeug des Spiels. **Vernagelte Tür**
     (`door.gd` mit `boarded = true`, `required_item = "meat_hook"`) und analog ein **Gitter zum Aufhebeln**. Der Haken bleibt
     im Inventar, Tür bzw. Gitter merken sich das Aufbrechen.
4. **Zusammenbauen (`part`):** Teile sammeln, die zusammen etwas ergeben. `GameState.RECIPES` (Ergebnis-id → Liste von
   Teil-ids). Hat man alle Teile, **baut sich das Ergebnis automatisch zusammen** (Meldung
   `You assembled the family crest!`, die Teile verschwinden, das Ergebnis kommt ins Inventar). Kein Bastelmenü.
   Beispiel: `crest_a`, `crest_b`, `crest_c` → `crest`, das eine Tresortür öffnet (`required_item = "crest"`).
   Später evtl. zwei Kartenhälften → Schatzkarte, die einen Geheimraum zeigt (nur Idee, jetzt nicht bauen).
5. **Laterne (`lantern`) für dunkle Räume:** Räume bekommen ein Exportfeld `dark` (Standard `false`). In dunklen Räumen
   liegt eine Abdunklung über dem Raum mit einem **Lichtkreis um Arnold**. Ohne Laterne ist der Kreis klein, mit Laterne
   groß (`DARK_RADIUS_SMALL`, `DARK_RADIUS_LANTERN`). Der Raum bleibt auch ohne Laterne begehbar und fair, es darf nie
   eine Sackgasse entstehen. Sinnvoll im Keller. Technik nach Wahl (z. B. `CanvasModulate` plus `PointLight2D` mit einer
   im Code erzeugten Verlaufstextur). Der Rest des Raums (Gegner, Gefahren) bleibt dabei lesbar, wo der Kreis hinreicht.
6. **Feder (`feather`):** Wer sie hat, verträgt tiefere Stürze: `FALL_DAMAGE_HEIGHT` wird mit `FEATHER_FALL_FACTOR := 1.5`
   multipliziert. Kein Schutz vor Gruben und Gegnern.

**Weitere Gegenstände und Rätsel (Ralf will sie alle, 17.11.2026).** Das ist der Vorrat für die Raumgestaltung, jeweils
klein und einfach (Gegenstand an festem Ort benutzen, wie oben). Gebaut wird, was ein Raum gerade braucht, nicht alles auf
einmal, und neue Mechanik nur, wenn sie wirklich fehlt:
- **Krug** (`jug`): am Brunnen füllen (zwei Zustände, leer und voll) und mit dem Wasser ein Feuer löschen, das einen Gang
  versperrt, oder einen Brunnen füllen.
- **Kerzenständer:** daran ziehen, und das Bücherregal schwingt auf (eine Geheimwand-Auslösung, technisch fast ein Hebel).
- **Spinnweben als Sperre:** verstopfen einen Durchgang, Besen oder Fackel entfernt sie.
- **Käse und Maus:** Die Maus sitzt auf einem Schlüssel und rennt dem Käse nach.
- **Fleischerhaken im Abfluss:** Der Schlüssel liegt in einem Gitterabfluss und wird mit dem Haken herausgeangelt.
- **Schriftstücke** (`kind = "note"`, Sammelzähler wie die Kuriositäten): kurze Zettel und Tagebuchseiten, auch „verschollen
  seit 1786“, und von einem **Vorgänger**, der vor Arnold hier war und nicht weit kam („Day 3. The spiders are not
  friendly.“ „Day 5. Found a sandwich. Day 6. Regret.“). Kleine Gags und ab und zu ein echter Hinweis, **keine Story**.
- **Modernes Zeug als Spur des Vorgängers:** ein USB-Kabel („Nobody here has anything to plug it into.“), eine leere
  Energydrink-Dose, ein Handyladegerät, ein Kaffeebecher (noch lauwarm?), ein Kassenbon, ein Besucherausweis. Wofür man
  es verwendet, bleibt offen, es sind Kuriositäten.
- **Normale Burgdinge** zum Mischen mit dem Absurden: Kerzenstumpf, Löffel, Eimer, Schlüsselbrett, Zinnbecher, leere
  Mäusefalle, Pergamentrolle. Absurd bleiben Gummiente, `salt_shaker` (Salzstreuer) und die einzelne Socke.
- **Posthorn** (gebaut 19.11.2026, siehe Architektur „Benutzen“; Klang und Echo kommen mit dem Audio-Auftrag)
  (`posthorn`, Ralfs Signature-Instrument, Gag, Entscheidung von Ralf 18.11.2026): **genau eines** im ganzen
  Spiel, liegt irgendwo völlig unpassend herum (Staub, Ecke eines Kellers, auf einem Regal). Kuriosität mit eigenem Text
  („Somebody left a horn here. Naturally, you take it.“). Es ist ein Werkzeug mit der Benutzen-Taste und hat eine Wirkung,
  die klein bleibt: Arnold bläst, eine Sprechblase „Ta-ta-ta-taaa!“ erscheint, und alle Gegner im Raum erschrecken kurz
  (Läufer drehen um, Flieger drehen ab, die Spinne zieht sich ein Stück hoch, ca. 2 Sekunden, kein Schaden und kein
  Besiegen). Danach kurze Abklingzeit, damit es keine Dauer-Waffe wird. In einem Gewölbekeller darf es ein Echo geben
  (zweiter, leiserer Klang). Optional später ein Zettel des Vorgängers: „Day 9. Heard a horn. Nobody came.“ Das ist
  kein Muss.
  - **Grafik:** Sprite ist fertig: `assets/items/posthorn_64.png` (Inventar, Aufheben), `posthorn_32.png` (HUD) und
    `posthorn_256.png` (große Ansicht), transparent, ein ganz normales gewundenes Messing-Posthorn. Für `draw_icon()`
    das Sprite verwenden oder ein ähnliches Symbol zeichnen. Neu erzeugen mit `tools/art/draw_posthorn.py`. **Nicht** das Logo oder die Bildmarke der
    Österreichischen Post oder einer anderen Post nachzeichnen (geschützt), die Fotos von Ralf (Anschlusskasten,
    Briefumschlag, Postsäule) sind nur Anregung. Keine Fotos oder Markenzeichen ins Repo.
  - **Klang:** `posthorn` (siehe SFX-Tabelle), Ralf liefert ihn nach, am liebsten selbst gespielt.
- **Keine religiösen Symbole** (Kreuz u. ä.), Entscheidung von Ralf.

**Nicht jetzt:** Waffe (ändert das Kampfsystem, eigene Entscheidung), Kleidung zum Zusammenbauen, Kartenhälften. Das
Inventar bleibt so allgemein, dass diese später einfach dazukommen.

Tests: Essen wird nur bei fehlenden Leben gegessen, bleibt sonst liegen und zählt dann nicht als eingesammelt,
Kuriositäten zählen richtig und überstehen Speichern und Laden, Kurbel setzt den Hebel in Gang und ist danach weg,
Rezept baut automatisch zusammen und ist idempotent (kein doppeltes Ergebnis), Tür mit `boarded` öffnet nur mit
Fleischerhaken, `FEATHER_FALL_FACTOR` verschiebt die Schadensgrenze, dunkler Raum lädt ohne und mit Laterne.

## Treppen im Raum und kurze Leitern (Auftrag, Entscheidung von Ralf 18.11.2026)

Ralf will **Treppen innerhalb eines Raums**: Arnold läuft eine Treppe hinauf zu einer Ebene in der Raummitte, ohne zu
springen. Dazu eine Gestaltungsregel für Leitern. Gebaut wird eine **Rampe** (sichtbar Stufen, Kollision eine glatte
Schräge), so wie in den meisten Plattformern. Sinnvoll **vor oder zwischen Teil 2 und 3** des Auftrags "Inventar und
Gebäude", weil die Raumentwürfe des Stadtschlosses damit planen. Je Teil ein eigener Commit.

### Warum so

Eine sehr lange Leiter durch einen ganzen Raum ist langweilig. Besser: erst eine Treppe hinauf bis zu einer Ebene in
der Mitte, von dort eine kurze Leiter noch ein Stück höher. Treppen zwischen Räumen (`stairs.gd`) bleiben technisch, wie
sie sind (Raumwechsel). Gestalterisch sind sie nur noch für echte Ortswechsel gedacht (Wendeltreppe in den Turm,
Kellertreppe), nicht mehr als Ersatz für eine Tür oder für eine lange Strecke.

### Teil 1: Rampe und Figur (erledigt, 19.11.2026)

Umgesetzt wie beschrieben, siehe Architektur („Rampe“). Gezeichnet werden doppelt so feine Stufen wie die Schräge, damit
die Füße nie weit in eine Stufe zu sinken scheinen. Der Draufspring-Test „schräg auf die Seite eines Läufers“ musste
angepasst werden: Er setzte Arnold 12 px über den Boden, die neue Bodenhaftung zog ihn sofort hinunter.

1. `scenes/ramp.tscn` mit `ramp.gd` (`StaticBody2D`, Kollisionsebene 1 wie die Welt). Exporte: `steps` (Anzahl Stufen),
   `step_width` (px, Standard 64), `step_height` (px, Standard 32, das ergibt etwa 27 Grad und fühlt sich wie eine
   Treppe an), `direction` (aufwärts nach rechts oder links). Ursprung = untere Ecke am tiefen Ende. Aus den Werten
   baut `_ready()` das Kollisionspolygon (glatte Schräge von der unteren zur oberen Ecke, darunter geschlossen) und
   zeichnet als Platzhalter eine Treppe in Steinfarbe (`_draw`, Stufen sichtbar). Steilere Rampe mit `step_width = 32`
   (45 Grad) ist erlaubt. Das hohe Ende liegt **bündig** an der Oberkante der angrenzenden Plattform (Polygon reicht 1 px
   in sie hinein, damit keine Lücke entsteht), das tiefe Ende bündig am Boden.
2. `player.gd`: `floor_max_angle` auf ca. 50 Grad, `floor_snap_length` (ca. 16 px, wirkt nicht beim Sprung),
   `floor_stop_on_slope = true` (Arnold rutscht nicht), `floor_constant_speed = true` (gleiches Tempo bergauf und bergab).
   Bergab muss als **Laufen** gelten: kein `land`-Squash, keine Fallhöhe, kein Fallschaden, keine Stufen-Landeanimation.
   Die sichere Position darf auf der Rampe gespeichert werden. Springen von der Rampe geht normal.
3. Konstanten oben in der Datei, Namen wie im Rest (`RAMP_*` nur wenn nötig).
4. Testraum `scenes/rooms/test_ramp.tscn` (Gebäude `test`): Rampen in beide Richtungen, 2:1 und 1:1, eine Ebene in der
   Mitte mit kurzer Leiter zu einer zweiten Ebene (das Muster aus Ralfs Beschreibung), ein Läufer auf der Rampe.
5. Smoke-Test: Arnold läuft die Rampe hinauf und erreicht die Ebene, läuft hinab ohne `land`, ohne Fallschaden und
   ohne dass `velocity.y` auffällig steigt, bleibt nach 1 s Stehen auf der Rampe an derselben Stelle (kein Rutschen),
   springt von der Rampe ab.

### Teil 2: Läufer auf der Rampe (erledigt, 19.11.2026)

Umgesetzt: Strahl von 24 px über bis 24 px unter den Füßen, Bodeneinstellungen wie bei Arnold. Ein Absturz tiefer als
24 px gilt als Kante. Im Testraum `test_ramp` läuft ein Läufer die flache Rampe hinauf und hinab, der Smoke-Test prüft,
dass er nur am Ende der Ebene und an der Wand umdreht.

`walker.gd`: gleiche `floor`-Einstellungen. Der Kantenstrahl `_ground_ahead()` muss an einer Schräge den Boden
finden (Strahl höher ansetzen und lang genug, damit er auch bergab trifft). Der Läufer läuft eine Rampe hinauf und
hinab und dreht erst an Wänden und echten Kanten um, nicht mitten auf der Schräge. Test: Läufer auf der Rampe dreht
nicht, bis er das Ende erreicht. Flieger und Spinne sind nicht betroffen.

### Teil 3: Raumgenerator und Kachelraum (erledigt, 19.11.2026)

Umgesetzt: `/` und `\` im Raster, eine schräge Kette wird eine `Ramp` (32 x 32, 45 Grad) unter dem Knoten `Ramps`.
Flachere Rampen über die Objektzeile `ramp Name at=Spalte,Zeile steps=4 step_width=64 direction=right` (`at` = Kachel,
in der die Rampe unten beginnt; statt `x=`/`y=` wie bei allen anderen Objektzeilen). Format in `tools/rooms/README.md`.
Im Stadtschloss gibt es noch keine Rampe; die Räume bekommen welche, wenn sie umgestaltet werden.

Wenn der Generator (`tools/build_rooms.gd`) schon existiert: Im Textraster steht `/` für eine Kachel Rampe nach
rechts oben und `\` nach links oben (45 Grad, aufeinanderfolgende Zeichen bilden **eine** `Ramp`-Instanz). Flachere
Rampen (2:1) über eine Objektzeile, z. B. `ramp Stairs1 x=320 y=640 steps=4 direction=right`. In Kachelräumen bleibt
die Rampe zunächst die gezeichnete Platzhalter-Treppe, eine Treppenkachel im Atlas kommt, wenn es echte Grafik gibt.

### Teil 4: Kurze Leitern (Regel, kein Zwang) (erledigt, 19.11.2026)

Umgesetzt: `MAX_CLIMB_LENGTH` in `climbable.gd`. Entscheidung Ralf: **gilt nur für Leitern**, Seile dürfen länger sein
(man springt sie vom Boden aus an). Der Smoke-Test meldet zu lange Leitern in echten Räumen als `WARN` (kein
Fehlschlag), der Generator als Hinweis. Die Galerie hatte die einzige zu lange Leiter (640 px): jetzt führt eine
45-Grad-Rampe zu einer oberen Ebene rechts (dort auch die grüne Tür zum Arbeitszimmer), von dort eine 320-px-Leiter in
den Turm. Die Leiter im Turm steht in derselben Spalte. Die vernagelte Tür zur Abstellkammer rückte nach links.

Eine einzelne Leiter oder ein Seil ist **höchstens `MAX_CLIMB_LENGTH := 320.0` px** lang (10 Kacheln, etwa ein halber
Raum). Längere Wege werden mit Ebenen gebaut: Rampe zu einer Ebene in der Mitte, dann eine zweite, ggf. versetzte
Leiter. Der Smoke-Test **warnt** (kein Fehlschlag) für echte Räume, wenn ein `Climbable` länger ist (Testräume
ausgenommen), ebenso der Generator beim Bau. Die Länge steht an der Höhe der Kollisionsform des `Climbable`.

## Musik und Soundeffekte (Technik gebaut 22.11.2026, siehe Architektur „Audio“ und „Game Over“; die Klänge liefert Ralf nach)

Abweichungen beim Bau: Die Sprüche haben englische Sätze als Schlüssel statt `gameover.quip_1..4` (wie überall im
Projekt). Statt eines neuen Zählers `enemies_defeated` zählt der Game-Over-Bildschirm die schon gespeicherten
`defeated_enemies`. `next_track()` bekommt zusätzlich die Liste aller Stücke (zum Neufüllen des Beutels).

Das Spiel bekommt Hintergrundmusik und Effekte. **Ralf liefert die Klänge selbst** (Musik mit Suno, Effekte per eigener
Aufnahme oder freier Bibliothek) und tut das nach und nach. Du baust deshalb die Technik so, dass sie **ohne eine einzige
Audiodatei fehlerfrei läuft** und dass jede Datei, die Ralf später in den richtigen Ordner legt, sofort gespielt wird.
Zum Testen der Technik brauchst du Platzhalter (siehe Teil 1).

### Entscheidungen

- **Stil der Musik** (Stand Ralf 21.11.2026): ruhig, elektronisch (Synthesizer, Sample-getragen), **Dur, nie düster oder traurig**, ein bisschen
  motivierend, aber unauffällig und **ohne eigene Melodie im Vordergrund**, damit Platz für die Effekte bleibt. Kein klassischer
  Burgensound, nichts Mittelalterliches, kein Orchester, kein Chiptune. Du erzeugst keine Musik, das macht Ralf (Suno).
- **Es gibt genau drei Arten von Musik** (Ralf 21.11.2026). Die Namen sind feste Präfixe der Dateien:
  1. `castle`: die **Playlist im Spiel**, **in allen Räumen und in beiden Modi** (Anfänger und Entspannt) dieselbe, etwa 10 Stücke von je
     ca. 3 Minuten, zufällig gemischt (Ablauf siehe Teil 2, Punkt 7). Es gibt **keine Musik pro Raum, pro Raumart oder pro Modus**
     (auch nicht für Hof oder Keller).
  2. `menu`: das **Titelstück**, läuft auf dem Titelbild und im Hauptmenü (siehe "Titelbild und Credits").
  3. `gameover`: das **Game-Over-Stück**, läuft auf dem Game-Over-Bild in Schleife.
  Früher geplante Gruppen `courtyard`, `relaxed` und `tension` entfallen.
- **Game-Over-Stück** `gameover_01.ogg`: ein eigenes, **vollwertiges Stück (ruhig 2 bis 3 Minuten oder länger), das auf dem Game-Over-Screen in Dauerschleife
  läuft**, solange der Spieler dort bleibt (kein Überblenden in andere Stücke, keine Playlist). Es soll so gut sein, dass man es gern hört (Vorbild: Great Giana Sisters). Es ersetzt den kurzen
  Effekt `game_over` (der bleibt nur als Ersatz, falls die Datei fehlt).
- **Kein nahtloser Loop:** Stücke einer Gruppe laufen als Playlist, nicht als Schleife (Ablauf siehe Teil 2, Punkt 7: "Mischbeutel"),
  mit Überblendung (`MUSIC_CROSSFADE := 2.0` s). Bei nur einem Stück läuft es nach der Pause wieder von vorn.
- **Modus Entspannt und Anfänger spielen dieselbe Musik** (dieselbe `castle`-Playlist), es gibt dafür keine Sonderregel und keine Konstante.
- **Kein Ton beim Gehen.** Alle anderen Aktionen bekommen einen Effekt (Liste unten). Arnold macht an einigen Stellen
  kleine Seufzer- und Stöhn-Laute (Mann um die 50, erschöpft-genervt, nie erotisch). Die kommen von Ralfs eigener Stimme.
- **Lizenzen:** Musik (Suno, Premium-Konto, nur Stücke, die Ralf während des Abos heruntergeladen hat) steht **nicht unter
  der MIT-Lizenz** des Codes, sondern bekommt eigene Zeilen in `assets/LICENSE-ASSETS.md` ("nur für dieses Spiel", Ralf
  entscheidet über die Weitergabe). Effekte: eigene Aufnahmen, CC0 oder CC BY (mit Namensnennung im README).
  **Keine NC-Lizenzen.** Jede Datei bzw. Gruppe (`coin_*.wav`) bekommt eine Zeile im Lizenzlog (Quelle, Lizenz, Autor, Datum).

### Ordner und Dateinamen

- `assets/audio/music/castle_01.ogg` bis `castle_10.ogg` (Playlist), `menu_01.ogg` (Titelstück), `gameover_01.ogg` (OGG Vorbis,
  ca. -16 LUFS). Ralf liefert **WAV** in `assets/audio/music_src/` (nicht im Git), das Umwandlungswerkzeug erzeugt daraus die OGGs
  (siehe Teil 2, Punkt 7). Namen der Quelldateien: `castle_01.wav` usw., dieselben Namen wie die OGGs.
- `assets/ui/title.png` und `assets/ui/game_over.png` (Vollbild im Spielformat, fehlt das Bild, gilt der Platzhalter).
- `assets/audio/sfx/<id>.wav` oder mit Varianten `<id>_1.wav`, `<id>_2.wav` ... (WAV, mono, 44,1 kHz, 16 Bit,
  Spitzenpegel ca. -3 dB). Die `id`s stehen in den Tabellen unten und sind **fest**: Dateiname = id.
- Fehlt eine Datei, ist das kein Fehler: kein Ton, höchstens eine einzige Logzeile pro id (`[audio] missing: coin`).

### Teil 1: Audio-Grundlage (zuerst, eigener Commit)

1. Autoload `scripts/autoload/audio_manager.gd` (`AudioManager`, `process_mode = ALWAYS`, damit Menüklänge in der Pause gehen).
2. Bus-Layout `default_bus_layout.tres` mit den Bussen `Music`, `SFX`, `Voice` (alle auf `Master`). Alle Dateien mit `arnold_`
   im Namen laufen über `Voice`.
3. `AudioManager.play_sfx(id: String) -> bool` sucht die Varianten, nimmt zufällig eine (nie zweimal dieselbe direkt
   hintereinander, `pick_variant(count, last, rng)` als reine Funktion), variiert die Tonhöhe um +- 4 %
   (Stimme +- 3 %) und spielt über einen kleinen Pool von `AudioStreamPlayer` (8 Stimmen). Dieselbe id höchstens alle
   0,05 s. Nicht positional, die Räume sind ein Bildschirm.
4. Platzhalter: `tools/make_placeholder_sounds.gd` (läuft mit `godot --headless --path . -s tools/make_placeholder_sounds.gd`)
   erzeugt für jede id der Tabellen mit **Priorität 1** einen kurzen, unterscheidbaren Ton als WAV (Sinus, Rauschen,
   absteigende Töne, bewusst hässlich) in `assets/audio/sfx/`. Im Lizenzlog als Platzhalter (MIT, "wird ersetzt") eintragen,
   wie bei den Kacheln. Ralf überschreibt sie später einzeln mit den echten Aufnahmen. Echte Dateien dürfen vom Werkzeug
   **nie überschrieben** werden (nur fehlende Dateien erzeugen, oder Platzhalter an einem Namensmuster erkennen).
5. Aufrufe an den Stellen einbauen, wo das Ereignis passiert:
   - `player.gd`: Absprung, Landung (weich/hart, `arnold_land_heavy` ab Fallhöhe `LAND_VOICE_HEIGHT := 128.0`, das sind
     4 Kacheln, kleiner als `FALL_DAMAGE_HEIGHT`), Sturz mit Leben verloren (`arnold_fall_hurt`, beim Aufstehen
     `arnold_get_up`), Gegnertreffer, Leiter pro Sprosse im Takt von `LADDER_FRAME_DISTANCE`, Seil greifen und klettern,
     Draufspringen.
   - Türen, Treppen, Schlüssel, Münzen, Rüstung, Geheimwand, Gefahren, Gegner (Spinne, Draufspringen, Münze fällt),
     Hebel, Gitter, Zugbrücke: im jeweiligen Skript oder am vorhandenen Signal (`switch_changed`, `toast`, `player_hurt`).
   - Menü (bewegen, wählen, zurück), Speichern und Autosave (`SaveManager.saved`), Leben verloren und Game Over
     (`main.gd`).
   - Der Sprung-Seufzer `arnold_jump` kommt nur mit Wahrscheinlichkeit `JUMP_VOICE_CHANCE := 0.3`.
6. Tests: `pick_variant` mit Stichproben, `play_sfx("does_not_exist")` gibt `false` ohne Fehler, der Smoke-Test läuft auch
   ganz ohne Audiodateien grün. Der Test läuft als Test-Spieler und fasst die Einstellungen echter Spieler nicht an
   (Einstellungen sind keine Spielstände).

### Teil 2: Musik

1. `AudioManager.play_music(group: String)` mit den drei Gruppen `castle`, `menu`, `gameover`: wechselt nur, wenn die Gruppe eine
   andere ist, blendet über `MUSIC_CROSSFADE` über. Stücke einer Gruppe: alle Dateien `<gruppe>_*.ogg`, gestreamt, nicht vorgeladen.
2. **Kein Exportfeld `music` an den Räumen.** Im laufenden Spiel (jeder Raum, jeder Modus) gilt `castle`, das Titelbild und das Hauptmenü
   spielen `menu`, das Game-Over-Bild `gameover`. Der Aufruf kommt aus `main.gd` beim Spielstart, beim Laden und beim Wechsel
   zwischen Menü, Spiel und Game Over. Ein Raumwechsel ändert die Musik **nie**.
3. In der Pause wird die Musik um ca. 8 dB leiser (`PAUSE_MUSIC_DUCK_DB`).
4. **Game-Over-Szene** (Ralf 21.11.2026, erweitert): Kommt nur im Modus Anfänger, wenn die Leben aufgebraucht sind (Entspannt hat kein
   Game Over). Raumszene und Raummusik stoppen (Musik blendet in 0,5 s aus), dann ein Vollbild `assets/ui/game_over.png` (Ralf
   liefert es, bis dahin ein Platzhalter mit Text "GAME OVER"), das über ca. 1 s einblendet. Dazu `arnold_game_over` (Stimme) und danach
   `gameover_01.ogg` in Schleife (am Ende von vorn, ein kurzer Übergang ist okay).
   - **Spruch:** Unter "GAME OVER" eine trockene Zeile, zufällig aus einer kleinen Liste (Übersetzungsschlüssel `gameover.quip_1..4`,
     nie zweimal derselbe direkt hintereinander), z. B. EN "Arnold needs a coffee first." / DE "Arnold braucht erstmal einen Kaffee.",
     weitere im selben Ton (müde, trocken, nie böse). Ralf ergänzt oder ändert sie später.
   - **Zahlen des aktiven Spielers aus diesem Spielstand** (drei bis fünf, schlicht untereinander oder in einer Reihe, nicht überladen):
     Spielzeit, gesammelte Münzen, besiegte Gegner, besuchte Räume, geschaffte Gebäude. Spielzeit (`play_time`), Münzen und
     `buildings_done` gibt es schon. **Neu** im Spielstand: `GameState.enemies_defeated` (Zähler, beim Draufspringen/Besiegen) und
     Zahl der besuchten Räume (aus der Karten-Liste der besuchten Räume, falls dort schon geführt, sonst eigener Zähler). Alte Stände
     laden mit 0. Fehlt ein Wert, wird die Zeile weggelassen.
   - **Weiter:** erst nach 1,5 s (damit niemand das Bild wegdrückt, bevor es gesehen wurde) erscheint das kleine Menü, vorher reagiert
     keine Taste. Einträge: **"Letzten Spielstand laden"** (der neueste Spielstand dieses Spielers, nur wenn es einen gibt, sonst
     ausgegraut oder weggelassen), **"Neues Spiel"** und **"Hauptmenü"** (kein "Beenden" mehr, das ersetzt der Weg über das Hauptmenü).
     Esc schließt das Menü nicht. Beim Verlassen blendet die Musik in 0,5 s aus. Wer nichts drückt, bleibt auf dem Bild und hört weiter zu.
     Im Game Over wird weiterhin **nicht** autogespeichert.
   - Später können hier Credits laufen (derselbe Baustein wie auf dem Titelbild, siehe "Titelbild und Credits"), die Musik bliebe dieselbe.
   - Tests: Spruchauswahl ohne direkte Wiederholung, Zahlenzeilen fehlen bei fehlendem Wert, "Letzten Spielstand laden" nur mit Spielstand,
     Smoke-Test ohne `game_over.png` und ohne Musik grün.
5. **Titelbild:** siehe eigenen Abschnitt "Titelbild und Credits" weiter unten (ersetzt die frühere Fassung: erst Titelbild, nach Tastendruck das Menü).
6. Fehlen Dateien einer Gruppe: still bleiben, eine Logzeile. Die Playlist-Reihenfolge ohne direkte Wiederholung ist eine reine
   Funktion (siehe Punkt 7) und wird im Smoke-Test geprüft.
7. **Playlist als Mischbeutel (Ralf 21.11.2026).** Ralf liefert für die Gruppe `castle` etwa **10 Stücke von je ca. 3 Minuten**
   (`castle_01.ogg` bis `castle_10.ogg`, elektronisch, ruhig, Dur, gedacht als Hintergrund). Ablauf:
   - Beim Spielstart wird die Reihenfolge **einmal gewürfelt** (Fisher-Yates, jedes Stück genau einmal) und dann der Reihe nach
     gespielt. Ist der Beutel leer, wird **neu gewürfelt**. Dabei darf das erste Stück der neuen Runde **nicht** das letzte
     der alten sein (bei einem Treffer das erste mit einem beliebigen anderen tauschen). Kein Stück läuft also je zweimal direkt
     hintereinander.
   - Jedes Stück läuft **einmal ganz durch** (keine Schleife, `loop = false`), am Ende Überblendung ins nächste. Raumwechsel
     unterbrechen die Musik **nie**. Der Beutel gilt nur für `castle`. `menu` und `gameover` haben je ein Stück (kein Beutel, bei
     `menu` am Ende sofort von vorn, bei `gameover` Schleife). Kehrt man aus dem Menü ins Spiel zurück oder lädt man neu, geht es
     in `castle` beim nächsten Stück des Beutels weiter.
   - Reine Funktion `next_track(bag: Array, last: String, rng) -> Dictionary` (liefert Stück und neuen Beutel), im Smoke-Test
     prüfen: jedes Stück genau einmal pro Runde, nie dasselbe direkt nach sich selbst, auch nicht über die Rundengrenze, bei nur
     einem Stück läuft es immer wieder dasselbe, bei zwei Stücken wechseln sie sich ab.
   - Der Stand des Beutels gehört **nicht** in den Spielstand, bei jedem Programmstart wird neu gewürfelt.
   - Es sind auch weniger als 10 Stücke erlaubt (Ralf liefert nach und nach). Die Zahl steht nirgends fest im Code, es gilt
     "alle Dateien der Gruppe".
   - **Dateiformat: OGG Vorbis** (`.ogg`). Godot 4 spielt OGG, MP3 und WAV, aber **kein M4A/AAC**. OGG ist dafür das Format der
     Wahl (frei, gut zum Streamen, klein). Ralf liefert am liebsten **WAV** (Suno Premium), daraus wird mit `ffmpeg` OGG, q5
     (ca. 160 kbit/s, rund 3,6 MB pro Stück, bei zehn Stücken ca. 36 MB): `ffmpeg -i in.wav -c:a libvorbis -q:a 5 -af loudnorm=I=-16:TP=-1.5:LRA=11 castle_01.ogg`.
     Gibt es nur MP3, geht es genauso (doppelt verlustbehaftet, aber hörbar kein Problem). Dazu ein kleines Werkzeug
     `tools/convert_music.sh` oder `.ps1` (Windows), das alle Dateien in `assets/audio/music_src/` nach `assets/audio/music/` wandelt
     und normalisiert. Die Quelldateien kommen **nicht** ins Repository (zu groß), nur in `.gitignore`.

### Teil 3: Lautstärke und Stumm (klein)

Einstellungen `music`, `sfx`, `voice` (0 bis 1) und `muted` in `settings.cfg` des Spielerordners (`ConfigFile`, **nicht** im Spielstand).
Im Pausenmenü Regler oder Tasten dafür (links/rechts), Mute auf `M`. Umrechnung linear zu dB als reine Funktion
(`volume_to_db`, 0 = stumm). Standardwerte: Musik 0,7, Effekte 0,9, Stimme 0,9.

### Liste der Soundeffekte

`id` = Dateiname. **Prio 1** = zuerst, **2** = schön, **3** = später oder optional. Quelle: **V** eigene Stimme, **F** eigene
Foley-Aufnahme (Handy, Alltagsgegenstände) oder **L** freie Bibliothek (CC0), **S** Synth oder Suno für kurze Motive.
Länge in Sekunden. Spalte "Var." = wünschenswerte Zahl an Varianten.

**Arnolds Stimme (V).** Kleine Laute, keine Wörter: Seufzen, Ausatmen, Stöhnen wie ein Mann um die 50, der sich beim
Abspringen oder Aufstehen etwas tut. Ruhiger Raum, Handy nah am Mund, jede Variante etwas anders.

| id | Wann | Klang | Var. | Länge | Prio |
|---|---|---|---|---|---|
| `arnold_land_heavy` | Landung nach hohem Sprung (ab 4 Kacheln) | kurzes "uff" oder "hmpf" mit Seufzer | 4 | 0,3 bis 0,6 | 1 |
| `arnold_fall_hurt` | Sturz, Leben verloren | Aufprall-"uuuff" und langes Ausatmen mit Stöhnen | 3 | 1,0 bis 1,5 | 1 |
| `arnold_get_up` | Aufstehen nach dem Liegen | Anstrengungs-"hmpf" oder "puh" | 2 | 0,4 bis 0,8 | 1 |
| `arnold_hit` | Gegnertreffer | kurzes erschrockenes "au" oder "hey" | 3 | 0,2 bis 0,4 | 1 |
| `arnold_game_over` | Game Over | resigniertes langes Ausatmen, "na toll" ohne Worte | 2 | 1,5 bis 2,5 | 2 |
| `arnold_jump` | Absprung (nur selten) | kleines "hup" | 3 | 0,15 bis 0,3 | 2 |
| `arnold_stomp` | Gegner besiegt | kurzes zufriedenes "hm" oder "ha" | 2 | 0,2 bis 0,4 | 3 |
| `arnold_rope_grab` | Seil gegriffen | "hup" oder "oh" beim Festhalten | 2 | 0,2 bis 0,4 | 3 |
| `arnold_climb_effort` | beim Klettern, selten | angestrengtes Pusten | 3 | 0,3 bis 0,6 | 3 |
| `arnold_sigh` | Leerlauf (später mit Idle-Animation) | langes gelangweiltes Seufzen | 2 | 1,0 bis 2,0 | 3 |

**Bewegung (F).**

| id | Wann | Klang | Var. | Länge | Prio |
|---|---|---|---|---|---|
| `land_soft` | normale Landung | Schuhsohle auf Stein, dumpf | 4 | 0,1 bis 0,2 | 1 |
| `land_heavy` | Landung nach hohem Fall | schwerer Aufprall, Rucksack klappert | 3 | 0,3 bis 0,5 | 1 |
| `ladder_step` | pro Sprosse beim Klettern | Tapsen oder Klopfen auf Holz | 4 | 0,1 bis 0,2 | 1 |
| `jump` | Absprung | leises Stoffrascheln, Luft | 3 | 0,15 bis 0,3 | 2 |
| `rope_grab` | Seil greifen | Seilrascheln, kleiner Ruck | 2 | 0,2 bis 0,4 | 2 |
| `rope_climb` | beim Seilklettern, pro Zyklus | Seilknarzen und Stoff | 4 | 0,2 bis 0,4 | 2 |
| `stairs_step` | Treppe benutzen | vier bis fünf Schritte auf Steintreppe | 2 | 0,8 bis 1,2 | 2 |

**Dinge und Türen (F oder L).**

| id | Wann | Klang | Var. | Länge | Prio |
|---|---|---|---|---|---|
| `coin` | Münze eingesammelt | weiches metallisches Klingeln | 3 | 0,2 bis 0,5 | 1 |
| `key_pickup` | Schlüssel eingesammelt | Schlüsselbund, positiv | 2 | 0,5 bis 1,0 | 1 |
| `item_pickup` | Gegenstand eingesammelt | kleines freundliches Klimpern oder Rascheln | 3 | 0,3 bis 0,6 | 1 |
| `item_place` | Kurbel, Zahnrad usw. eingesetzt | Einrasten, Klack | 2 | 0,3 bis 0,6 | 2 |
| `eat` | Essen gegessen (Leben zurück) | Biss, kauen, zufriedenes Brummen | 2 | 0,6 bis 1,2 | 2 |
| `posthorn` | Posthorn benutzt | kurze Posthorn-Fanfare, drei Töne (Signature-Gag, ggf. von Ralf selbst gespielt) | 2 | 0,8 bis 1,5 | 1 |
| `door_open` | Tür öffnet, Raumwechsel | langes Quietschen, Holztür | 3 | 0,6 bis 1,2 | 1 |
| `door_locked` | Tür verschlossen | Klinke rütteln, dumpf | 2 | 0,3 bis 0,6 | 1 |
| `door_unlock` | Schlüssel passt | Schlüssel im Schloss drehen, Klick | 2 | 0,5 bis 0,9 | 1 |
| `secret_wall` | Geheimgang geht auf | tiefes Steinschleifen, Rumpeln | 2 | 1,2 bis 2,0 | 1 |
| `lever_pull` | Hebel gezogen | metallisches Klonk, Zahnrad-Ratschen | 3 | 0,4 bis 0,8 | 1 |
| `coin_drop` | besiegter Gegner lässt Münze fallen | Münze hüpft zwei- bis dreimal auf Stein | 2 | 0,4 bis 0,7 | 2 |
| `armor_pickup` | Rüstung angelegt | Metallklappern, Riemen | 2 | 0,8 bis 1,5 | 2 |
| `armor_hit` | Rüstung nimmt Treffer | Metall-"Klong" | 3 | 0,3 bis 0,6 | 2 |
| `armor_break` | Rüstung ist weg | scheppernder Zusammenbruch | 2 | 0,8 bis 1,2 | 2 |
| `gate_move` | Gitter oder Sperre bewegt sich | Kettenrasseln, Eisen schleift | 2 | 1,5 bis 2,5 | 2 |
| `drawbridge_move` | Zugbrücke fährt | Kette und Holzknarren | 2 | 2,0 bis 3,0 | 2 |
| `drawbridge_land` | Zugbrücke angekommen | schwerer Holzaufschlag | 2 | 0,5 bis 0,8 | 2 |

**Gefahren und Gegner (F oder L).**

| id | Wann | Klang | Var. | Länge | Prio |
|---|---|---|---|---|---|
| `water_splash` | ins Wasser gefallen | Platsch | 3 | 0,5 bis 1,0 | 1 |
| `pit_fall` | in die Grube gefallen | absteigendes Pfeifen, fernes Dumpf | 2 | 1,0 bis 1,5 | 1 |
| `enemy_stomp` | Gegner besiegt | Quetsch-"Plopp" mit Feder | 3 | 0,2 bis 0,4 | 1 |
| `grate_hit` | Gitter | Metallklirren | 2 | 0,4 bis 0,8 | 2 |
| `spider_drop` | Spinne lässt sich fallen | feines Rascheln, Fadenzischen | 2 | 0,4 bis 0,8 | 2 |
| `flyer_flap` | Flieger | leises Flügelschlagen | 2 | 0,5 bis 1,0 | 3 |

**Spielablauf und Menü (S, kurze Motive eher aus Synth als aus Aufnahme).**

| id | Wann | Klang | Var. | Länge | Prio |
|---|---|---|---|---|---|
| `life_lost` | Leben verloren | kurzes absteigendes Synth-Motiv | 1 | 1,0 bis 1,5 | 1 |
| `game_over` | Game Over, nur Ersatz, falls `gameover_01.ogg` fehlt | langsames, trauriges Synth-Motiv | 1 | 3,0 bis 4,0 | 3 |
| `ui_move` | Menü bewegen | feiner Tick | 1 | 0,05 bis 0,1 | 1 |
| `ui_select` | Menü bestätigen | weicher Klick | 1 | 0,1 bis 0,2 | 1 |
| `ui_back` | Menü zurück | etwas tieferer Klick | 1 | 0,1 bis 0,2 | 1 |
| `save` | manuell gespeichert | kleiner Bestätigungston | 1 | 0,3 bis 0,5 | 2 |
| `autosave` | Autosave | sehr leiser kurzer Ton | 1 | 0,2 | 3 |
| `new_game` | Spielstart | kurzes Startsignal | 1 | 1,0 bis 2,0 | 3 |
| `extra_life` | später: Extraleben | helles kurzes Motiv | 1 | 1,0 | 3 |

**Nachtrag 20.11.2026: Kamin, Eichhörnchen, Schatz, Karte** (gleiche Regeln wie oben: `id` = Dateiname, fehlt die Datei, bleibt es still).

| id | Wann | Klang | Var. | Länge | Prio |
|---|---|---|---|---|---|
| `lighter_click` | Feuerzeug klickt, Holz zu feucht (Kamin Schritt 2) | Feuerzeug-Schnipsen ohne Flamme, zweimal kurz hintereinander | 2 | 0,4 bis 0,8 | 1 |
| `fire_burst` | Stichflamme im Kamin | tiefes "Wumm" und Fauchen, kurze Gasflamme | 2 | 0,5 bis 0,9 | 1 |
| `wood_stack` | Holz in den Kamin gelegt | dumpfes Klappern von Holzscheiten | 2 | 0,5 bis 0,9 | 2 |
| `arnold_fire_oops` | direkt nach der Stichflamme (V) | erschrockenes "uh-oh" und Zurückzucken, dann Seufzer | 2 | 0,5 bis 1,0 | 2 |
| `squirrel_chitter` | Eichhörnchen taucht auf oder flieht | Keckern und schnelles Trippeln | 3 | 0,3 bis 0,8 | 2 |
| `squirrel_squeak` | Arnold springt auf das Eichhörnchen | kurzes kleines Quieken, eher Quietschtier als Drama | 2 | 0,2 bis 0,4 | 2 |
| `arnold_squirrel_oops` | direkt danach, Leben weg (V) | betroffenes, schuldbewusstes "oh neee" ohne Wörter | 2 | 0,6 bis 1,2 | 2 |
| `arnold_burp` | Arnold ist pappsatt (Boost-Essen, 22.11.2026) | kurzer, nicht zu derber Rülpser | 2 | 0,3 bis 0,8 | 3 |
| `treasure_get` | Schatz genommen, Gebäude geschafft | triumphierendes Synth-Motiv, kurz, mit Pomp | 1 | 3,0 bis 5,0 | 1 |
| `map_open` | Karte auf oder zu | Papierrascheln | 1 | 0,2 bis 0,4 | 3 |
| `fire_crackle` | brennender Kamin im Raum (Schleife) | leises Holzknistern, loopfähig | 1 | 8,0 bis 10,0 | 3 |
| `cow_moo` | Kuh antwortet kurz oder wird angesprungen (Kuh-Gag, 22.11.2026) | kurzes Muhen, am liebsten Ralfs eigenes | 2 | 0,5 bis 1,0 | 3 |
| `cow_moo_long` | Kuh antwortet lang | langes, gemütliches Muuuuh | 1 | 1,5 bis 2,5 | 3 |
| `chair_unfold` | Klappstuhl aufgestellt (Klappstuhl-Rätsel, 25.11.2026) | Klacken, kurzes Scheppern von Holz und Stoff | 2 | 0,3 bis 0,6 | 1 |

Hinweise für den Bau: Beim Eichhörnchen **nicht** `enemy_stomp` und kein Gegner-`coin_drop` spielen, sondern `squirrel_squeak`
und `arnold_squirrel_oops` (es ist kein Gegner). `fire_crackle` ist der einzige Dauerton: dafür `AudioManager.play_loop(id)` und
`stop_loop(id)` (ein eigener Player, nur wenn der Kamin im aktuellen Raum brennt, beim Raumwechsel stoppen). Der Rest sind
Einzelklänge über `play_sfx`.

**Atmosphäre (L oder F, loopfähig, leise, Prio 3).** `ambient_castle` (Raumklang, ferner Wind, selten Tropfen),
`ambient_courtyard` (Wind, ferne Vögel). Kommen nicht in Teil 1, erst auf Ralfs Wunsch.

### Aufnahmetipps (für Ralf)

- Stimme und Foley mit dem Handy (Sprachmemo) in einem ruhigen, möglichst unhallenden Raum (Wohnzimmer mit Teppich,
  Schrank mit Kleidern). In Audacity (Open Source) zuschneiden, Stille vorn und hinten weg, auf ca. -3 dB normalisieren,
  mono, als WAV exportieren, Dateiname = `id` plus Variantennummer.
- Foley-Ideen: Türscharnier oder Schranktür (`door_open`), Schlüsselbund (`key_pickup`, `door_unlock`), Seil oder Gürtel
  (`rope_*`), Holzbrett oder Treppe (`ladder_step`, `stairs_step`), Topfdeckel (`armor_*`), Wasserschüssel (`water_splash`).
- Schwierige Klänge ohne Aufnahme: **Zugbrücke** (`drawbridge_move`): Fahrradkette langsam über die Tischkante ziehen oder
  eine knarzende Schranktür, beides übereinander legen und in Audacity etwas tiefer stellen; `drawbridge_land`: dickes Buch oder
  Schneidebrett flach auf den Boden fallen lassen. **Gitter** (`gate_move`): Fahrradkette oder Schlüsselbund über Metall
  schleifen. **Stichflamme** (`fire_burst`): Feuerzeug-Gasstrahl kurz anzünden (draußen, mit Abstand!) oder in der Bibliothek nach
  "whoosh", "flame burst" suchen. **Geheimwand** (`secret_wall`): Stein auf Stein schieben (Blumentopf auf Fliese) plus tiefes
  Rumpeln. Suchbegriffe für Freesound (Filter CC0): "drawbridge", "portcullis", "chain rattle", "wooden creak", "stone slide".
- Aus freien Bibliotheken nur **CC0** oder **CC BY** nehmen (Freesound-Filter, Kenney, OpenGameArt: Lizenz jeder Datei
  prüfen), nie NC. Quelle, Autor und Lizenz in `assets/LICENSE-ASSETS.md` eintragen.

## Mauer-Kacheln aus Ralfs Fotos (erledigt, Entscheidung von Ralf 18.11.2026; die Füllung wurde abweichend gelöst, siehe Architektur „Kacheln“)

Ralf hat den Look abgenommen. Die Texturen sind fertig und liegen im Projekt, der Kachelbau (`tools/build_tiles.gd`)
muss darauf umgestellt werden. Die Vorschau, die Ralf gesehen und freigegeben hat, erzeugt
`python tools/art/preview_edges.py <Ausgabeordner>` (Szene mit Boden, Wand, Plattformen). Der Kachelbau soll
genau diesen Look treffen. Diese Vorschau ist die Referenz, nicht das Ziel von Code-Kopien: `tools/art/` ist
Python und nur für die Grafik, das Spiel braucht es nicht.

**Vorhanden (nicht neu erzeugen, nicht verändern):**

- `assets/tiles/src/stone_light.png`, `stone_mid.png`, `stone_dark.png`: je 640x448, nahtlos kachelbar,
  gleiche Mauer in drei Helligkeiten.
- `assets/tiles/src/background_light.png`, `background_mid.png`, `background_dark.png`: ruhiger, dunkler
  Hintergrund (glatter grauer Putz/Fels), gleiche drei Tonstufen, 640x448, nahtlos. Ralf hat ihn abgenommen.
- Die alten Platzhalter `stone.png`, `background.png` werden dadurch ersetzt (Quellen für den Atlasbau
  umstellen, Platzhalter-Dateien können danach weg). `wood.png` wird ebenfalls ersetzt: Ralf hat die Holztexturen geliefert und abgenommen (siehe unten).
- `tools/art/`: Skripte, mit denen die Texturen entstanden sind (README dort). Rohfotos liegen nicht im Repo
  (`assets/tiles/photos/` ist ignoriert).
- Lizenzzeilen in `assets/LICENSE-ASSETS.md` sind eingetragen (MIT wie der Code).

**Teil 1: Drei Tonstufen**

- `light`: obere Räume. `mid`: mittlere Räume. `dark`: untere Räume und Keller.
- Pro Stufe ein eigener Atlas und ein eigenes TileSet (`castle_tileset_light.tres` usw.) aus derselben
  Bauvorschrift, nur mit anderer Quelltextur. Keine Kopien der Logik.
- Raum-Skizze und Raum-Export bekommen im Kopf eine Zeile `tone: light|mid|dark` (Vorgabe `light`).
  `tools/room_builder.gd` setzt dann das passende TileSet auf den Layer `Tiles`. Bestehende Räume bleiben `light`,
  bis Ralf es ändert. Das Stadtschloss: Obergeschoss hell, Erdgeschoss mittel, Keller dunkel.
- Der Layer `Background` nimmt dieselbe Tonstufe: `background_<tone>` zusammen mit `stone_<tone>`, also pro Stufe
  ein Atlas mit Stein-Kacheln, Hintergrund-Kacheln (Holz wie bisher).
- Holz-Terrain nimmt dieselbe Tonstufe mit `wood_<tone>`.

**Teil 2: Füllung (Mauerfläche)**

- Die Fläche jeder Stein-Kachel wird aus der großen Textur geschnitten (32x32-Ausschnitte), nicht aus einer
  Kachel wiederholt. Mehrere Füllvarianten (mindestens 8 verschiedene Ausschnitte) gegen Wiederholung, zufällig
  aber fest (Seed), damit ein Neubau denselben Atlas ergibt.
- Die Füllung muss an Kachelrändern nahtlos in die Nachbarkachel übergehen. Deshalb nur Ausschnitte nehmen, die
  innerhalb der nahtlosen Textur liegen, und für benachbarte Füllkacheln beliebig kombinierbar sein
  (innere Kacheln ohne sichtbare Kante, Kante entsteht nur an Rändern zu Luft).

**Teil 2a: Holz**

- `assets/tiles/src/wood_light.png`, `wood_mid.png`, `wood_dark.png`: waagerechte, verwitterte Planken (aus Ralfs
  Türfotos), 640x448, nahtlos, gleiche Tonstufen wie der Stein. Füllung wie bei Teil 2 (zufällige 32x32-Ausschnitte,
  fester Seed).
- Kanten bei Holz: **gerader** als beim Stein, nur Oberkante/Unterkante leicht (höchstens 1 bis 2 px) und seitlich
  höchstens 2 px Zerklüftung, gleiche Lichtregeln (Rand oben links, dunkler Kantenstreifen, weicher Schatten). Die
  Vorschau mit `amp=2.0, amp_top=1.0` zeigt den Look, den Ralf gesehen hat (Holzplattformen vor dem neuen
  Hintergrund).

**Teil 2b: Hintergrund-Kacheln**

- Gleiche Füllung wie bei Teil 2 (zufällige 32x32-Ausschnitte der großen Textur, fester Seed, mehrere Varianten),
  aber **ohne** Kanten, Umriss, Licht oder Schatten. Der Hintergrund ist bewusst ruhig, damit Plattformen und
  Arnold davor lesbar bleiben. Die Textur nicht noch aufhellen oder kontrastreicher machen.

**Teil 3: Kanten (unregelmäßiger Umriss)**

Kacheln, die an Luft grenzen, bekommen einen leicht zerklüfteten Umriss wie in der Vorschau:

- Oberkante: Zerklüftung höchstens ca. 3 px, ruhiger. Seiten und Unterkante: bis ca. 5 bis 6 px.
- Der sichtbare Umriss bleibt **innerhalb der 32x32-Zelle**, nichts ragt über den Zellrand. Die Kollision bleibt
  das volle Quadrat, keine Änderung an Physik, Terrain oder Kollisionsformen.
- Der Umriss muss an Kachelgrenzen stetig sein: pro Kante ein eindimensionales, periodisches Profil (Periode
  32 px), Varianten beginnen und enden auf demselben Wert. Dann passen beliebige Nachbarn zusammen.
  Mehrere Profilvarianten pro Kante, zufällig aber mit festem Seed.
- Licht von links oben: heller Rand (nicht zu hell, kein Schneekappen-Effekt) an Ober- und Linkskanten, dunkler
  schmaler Kantenstreifen direkt am Rand, innen ein weiches dunkleres Band (Ambient Occlusion, ca. 5 px).
- Weicher Schatten hinter Plattformen und Wänden (Hintergrund wird leicht abgedunkelt). Der Schatten ist
  Zusatz, nicht Teil des Atlas, wenn er sich nicht sauber in 32 px abbilden lässt. Dann einfach weglassen und
  Ralf Bescheid geben, nicht verbiegen.
- Ecken (innen und außen) sinnvoll lösen. Die 16 Terrain-Fälle des Atlas bleiben.

**Abnahme**

- Der bestehende Weg zum Atlasbau (`tools/build_tiles.gd`) läuft ohne Fehler, ein Testraum mit Boden, Wand und Plattform
  in allen drei Stufen sieht der Vorschau ähnlich. Screenshot an Ralf.
- Tests grün, keine Änderung an Kollision. Neue Dateien nur unter `assets/tiles/` und `tools/`.
- Nichts committen, Ralf prüft per `git diff`.

### Gegenstands-Sprites (erledigt, 19.11.2026)

Umgesetzt: `draw_icon()` zeigt die Bilder 1:1 (32 px im Raum und im Inventar, `_64` erst bei doppelter Größe), damit
Nearest-Filter nicht verpixelt. Die alten gezeichneten Symbole sind entfernt, das Säckchen bleibt für Gegenstände
ohne Bild. `posthorn` steht als Kuriosität in `ITEMS`, liegt aber noch nirgends (kommt mit den Gegenstands-Effekten).


Für alle Gegenstände liegen fertige Sprites in `assets/items/<id>_64.png` (Inventar, Aufheben im Raum) und `<id>_32.png` (HUD), transparent.
Ids: pie, chicken_leg, crank, gear, meat_hook, lantern, feather, crest, crest_a, crest_b, crest_c, rubber_duck, moldy_sandwich, dented_crown,
left_gauntlet, stern_portrait, single_sock, usb_cable, energy_drink_can, coffee_cup, visitor_badge, salt_shaker, pewter_mug, posthorn.
- `ItemPickup.draw_icon()` lädt `res://assets/items/<id>_64.png` (einmal cachen) und zeichnet es auf die Icon-Fläche (Inventarzeile ca. 28×32, im Raum mit Wippen), ohne Weichzeichnen (Filter nearest). Gibt es die Datei nicht (z. B. `test_item`, Schlüssel, Münzen), bleibt der bisher gezeichnete Platzhalter.
- `posthorn` in `GameState.ITEMS` aufnehmen (Titel und Text aus dem Posthorn-Eintrag unten).
- Neu erzeugen: `python tools/art/draw_items.py assets/items [id ...]`. Änderungen an einzelnen Sprites macht Ralf mit mir (Cloud-Claude) aus.

### Läufer-Grafik: Frosch und Erdkröte (erledigt, 20.11.2026, siehe Architektur „Läufer“)

Der Läufer sah aus wie ein umgedrehter Kochtopf. Ersatz: zwei Varianten, beide nach rechts blickend, transparent,
**43×36 px, Unterkante des Bildes = Füße = Ursprung des Läufers**, je 4 Gehphasen:
`assets/enemies/walker_frog_0..3.png` (grün, gelbe Augen) und `assets/enemies/walker_toad_0..3.png` (braune Erdkröte, helle Punkte, orange Augen).
Kopf nach oben gekippt, wippt beim Gehen (steckt schon in den Phasen). Ein Lindwurm-Stofftier war nur lose Stilanregung, nichts nachgezeichnet.
- `walker.gd`: `_draw()` ersetzen. Variante `@export_enum("auto", "frog", "toad") var variant := "auto"`. Bei `auto` stabil aus
  `hash(room_id + "/" + name)` wählen (kein Würfeln, nichts im Spielstand speichern). Texturen einmal laden und cachen.
- Phase aus der gelaufenen Strecke: Phasenwechsel alle ca. 8 px (nicht mit der Zeit, damit Tempo und Beine zusammenpassen);
  steht er still (Besiegt), Phase 0. Bei `direction == -1` horizontal spiegeln (`draw_set_transform` mit Skala x = -1, Füße-Mitte als Drehpunkt).
- Besiegt: wie bisher flachdrücken und ausblenden (Skalierung y 0,35 → 0,15, Alpha), nur mit der Textur statt der Rechtecke. Erschrocken (Posthorn): unverändert.
- Größe: Das Bild ist 43×36, der Körper `SIZE` bisher 30×20. `SIZE` auf ca. 34×24 anheben (Boden-/Kantenstrahlen und Wand-Kontakt prüfen),
  Gefahrenfläche `HURT_INSET` so lassen, damit die Fläche knapp unter dem Kopf bleibt (fair, der Kopf ragt harmlos nach oben). Raum-Höhe: der Läufer muss unter 2 Kacheln passen (36 px, ok).
- Smoke-Test: Läufer-Szene lädt mit beiden Varianten, Rampen-Test bleibt grün. Neu erzeugen: `python tools/art/draw_walkers.py assets/enemies` (Ausgabeordner ist ein Parameter).

### Türen und Gitter: Grafik (erledigt, 20.11.2026, siehe Architektur „Türen“ und „Hebel“)

Bisher sind Türen ein braunes Rechteck. Jetzt gibt es **11 Türvarianten** (Ralf wollte ca. 10, Abwechslung im Schloss) in `assets/doors/`,
je als `door_<id>.png` (48×80, so groß wie die Tür), `door_<id>_2x.png` (96×160, zum Anzeigen mit Skalierung 0,5 und linearem Filter),
`door_<id>_open.png` und `door_<id>_open_2x.png` (offener Durchgang: dunkel, Türblatt schmal am linken Rand). Ursprung des Bildes: oben links
liegt bei (−24, −80) relativ zum Tür-Ursprung (Füße, unten Mitte). `assets/doors/doors.json` nennt pro Tür Größe, `arched` (Rundbogen, die oberen
Ecken sind transparent) und `lock` (Schloss/Griff in Pixeln ab oben links, für die Schlüsselfarbe).
Ids und Vorschlag, wo sie passen: `oak_arched` (Haupteingang, Rundbogen, Fischbänder), `iron_diamond` (Tresor, Schatzkammer), `old_planks` (Keller, Abstellkammer),
`iron_cross` (Verlies, schwere Tür), `panel_dark` (Bibliothek, Arbeitszimmer), `gothic_window` (Kapelle, Turm), `spiral_iron` (Ballsaal, Prunk),
`green_diagonal` (Küche, Gesinde), `herringbone` (Galerie, Wohnräume), `barred_arch` (Weinkeller, Vorrat), `forged_grille` (Gittertür, Burghof).
- `door.gd`: `@export var style: String = "auto"` (eine der Ids oder `auto`). Bei `auto` stabil aus `hash(room_id + "/" + name)` wählen, nichts im
  Spielstand speichern. Bei `kind == "door"` das Bild zeichnen (Texturen einmal laden, cachen), statt des Rechtecks. Treppen bleiben wie sie sind.
- Zustände: geschlossen = `door_<id>`; **offen** (`door_<id>_open`), wenn die Tür ein Schloss hatte (Schlüssel oder `required_item`) und freigeschaltet ist,
  wie bisher der dunkle Durchgang. Gewöhnliche Türen ohne Schloss bleiben geschlossen gezeichnet (E öffnet, Raumwechsel).
- Schlüsselfarbe: nicht mehr die ganze Tür einfärben. Stattdessen ein kleines Schild (ca. 6×8 px, abgerundet, dunkler Rand, helle Kante oben links) in der
  Schlüsselfarbe an der `lock`-Position zeichnen und die Tür mit `modulate` leicht (ca. 15 %) zur Schlüsselfarbe ziehen, damit man Rot, Grün, Blau, Gelb auch
  aus der Ferne unterscheidet. Vernagelt (`boarded`) bleibt: Bretter über dem Bild. `required_item` ohne Schlüssel: das goldene Schlüsselloch-Symbol
  durch ein kleines Medaillon an der `lock`-Position ersetzen oder es lassen.
- Lesbarkeitsregel bleibt: Türen sehen einladend aus. Die Hintergrundkachel hinter der Tür nicht ändern.
- `gate.gd`: neues `@export_enum("bars", "lattice", "grid") var style := "bars"`. `bars` = bisherige Optik. `lattice` (geschmiedetes Rautengitter, 24×24 px) und
  `grid` (Rechteckgitter, 16×16 px) kacheln `assets/doors/gate_lattice_2x.png` bzw. `gate_grid_2x.png` (Skalierung 0,5) über die Fläche `size`, wie die Stäbe
  nach oben in den Balken geschoben (Kachel am unteren Rand verankern, oben abschneiden). Oberbalken, Außenrahmen links/rechts und Spitzen am unteren Rand
  im Code lassen. Die Kachel ist nahtlos in beide Richtungen.
- Einzeln steht die Gittertür `forged_grille` als Tür zur Verfügung (durchsichtiger Look); die Kollision bleibt wie bei jeder Tür.
- Smoke-Test: jede Id aus `doors.json` lädt (4 Dateien), `style = "auto"` ist stabil, jede Tür eines Testraums zeichnet ohne Fehler.
- Neu erzeugen: `python tools/art/draw_doors.py assets/doors`. Änderungen an einzelnen Türen macht Ralf mit mir (Cloud-Claude) aus.

### Schlüssel und Münzen: Grafik (erledigt, 20.11.2026, siehe Architektur „Münzen“)

Fertig in `assets/items/`: `key_<color>.png` (24×36) und `key_<color>_2x.png` (48×72) für `red`, `blue`, `green`, `yellow`; **jede Farbe hat eine eigene Griff-Form**
(rot Kleeblatt, blau Ring, grün Raute, gelb Quadrat), damit man sie auch ohne Farbe unterscheidet. Bildmitte = Ursprung des Schlüssels
(oben links bei (−12, −18); der Schlüssel zeigt wie bisher mit dem Bart nach unten rechts). Außerdem `coin_0.png` … `coin_7.png` (20×20, je `_2x` 40×40):
**8 Phasen einer sich drehenden Münze** (0 = Vorderseite mit Krone, 2 und 6 = Kante, 4 = Rückseite mit Turm), Bildmitte = Mitte der Münze.
- `KeyPickup.draw_key()` lädt `res://assets/items/key_<color>_2x.png` (einmal cachen) und zeichnet es mit Skalierung 0,5 · `k` (HUD ruft mit `k = 0.75`, Inventar ebenso).
  Gibt es für eine Farbe keine Datei (neue Farbe in `GameState.KEY_COLORS`), bleibt die bisherige Linienzeichnung. Das Wackeln (`rotation`) bleibt.
- `coin.gd`: das Drehen nicht mehr per `scale.x`, sondern Phase `int(Zeit · 10) % 8` aus `coin_<n>_2x.png` (Skalierung 0,5, lineare Filterung). Der Schwung in der Luft bei `drop()`
  (Münze eines besiegten Gegners) dreht schneller. `_draw()` ersetzen. Kollisionsform und Größe (ca. 18 px) bleiben.
- HUD: statt „Coins: n“ als Text optional vorn ein kleines `coin_0.png` (16×16) zeigen. Nicht nötig, nur wenn es sich ohne Aufwand ergibt.
- Neue Schlüsselfarbe: Zeile in `KEYS` in `tools/art/draw_keys_coins.py`, Skript laufen lassen, fertig.
- Neu erzeugen: `python tools/art/draw_keys_coins.py assets/items`. Änderungen am Aussehen macht Ralf mit mir (Cloud-Claude) aus.

## Flieger-Grafik: zwei Motten und eine Hornisse (erledigt, 20.11.2026, siehe Architektur „Flieger“)

Der Flieger (`flyer.gd`) ist bisher eine lila Kugel mit Flügeln. Ersatz: drei Varianten, inspiriert von Höhlen-Motten (Zackeneule, Wegdornspanner), die Ralf in der Klosterruine Arnoldstein gesehen hat. Ralf hat alle drei abgenommen.

**Dateien** (`assets/enemies/`): `flyer_<variant>_<0..3>.png` plus `_2x.png`; Varianten `moth_jagged` (hellbraun, rostrote Zackenflügel), `moth_cave` (türkis/cremegelb, hebt sich von Stein ab), `hornet` (gelb/schwarz gestreift, böse Augen, Stachel, rauchige Flügel). Native Größe 48×44 px, `_2x` 96×88 (mit Scale 0.5 zeichnen, lineare Filterung). Alle schauen nach rechts; für `_facing = -1` spiegeln. Frames: 0 Flügel hoch, 1 Mitte, 2 runter, 3 Mitte (Schleife 0-1-2-3).

**Ursprung:** Körpermitte (Thorax) liegt bei (26, 26) von links oben, also das Sprite so platzieren, dass dieser Punkt auf `_body.position` (= `offset_at(t)`) liegt: Offset `Vector2(-26, -26)` (bzw. `-13, -13` bei den 2x-Dateien mit Scale 0.5). Die Flügel bleiben wie bisher harmlos, die Schadensfläche `BODY_SIZE` (26×16) bleibt unverändert.

**Umsetzung in `flyer.gd`:**
1. `@export var variant := "auto"` (Werte `auto`, `moth_jagged`, `moth_cave`, `hornet`). Bei `auto` stabiler Hash aus room_id/name, genau wie bei Läufer und Türen.
2. Texturen einmal pro Variante laden und cachen (statisches Dictionary); mit Fallback auf die alte `_draw()`-Kugel, falls eine Datei fehlt.
3. Frame aus Zeit: `int(_time * 10.0 + phase) % 4` (ca. 10 Bilder/s; die Hornisse darf schneller schlagen, z. B. 14/s).
4. `_draw()` ersetzen: `draw_texture_rect` bzw. `draw_set_transform` mit `_facing` spiegeln, Defeated-Squash und Alpha-Fade wie bisher auf die Textur anwenden, bei Defeat Frame 2 einfrieren.
5. `scare()` (Rückwärtsflug) bleibt, `_facing` dreht sich dann automatisch mit.
6. Smoke-Test: alle drei Varianten in einem Testraum, Stomp, Scare und Defeat prüfen, kein Parse-Fehler.

## Spinnen-Grafik: Kreuzspinne, Witwe, Höhlenspinne (erledigt, 20.11.2026, siehe Architektur „Spinne“)

Die Spinne (`spider.gd`) ist bisher aus Kreisen und Linien in `_draw()` gebaut. Ersatz: drei Varianten, Ralf hat alle abgenommen.

**Dateien** (`assets/enemies/`): `spider_<variant>_<0..3>.png` plus `_2x.png`; Varianten `cross` (braun, helles Kreuz, gelbe Augen), `widow` (schwarz, rotes Mal, rote Augen), `cave` (blass-violett, große dunkle Augen). Native Größe 56×50 px, `_2x` 112×100 (mit Scale 0.5, lineare Filterung). Frontalansicht, hängend, nicht spiegeln. Frames 0-3 = Beine zappeln (Schleife, ca. 8 Bilder/s).

**Ursprung:** Körpermitte (Mittelpunkt der Schadensfläche) liegt bei (28, 28) von links oben: Sprite mit Offset `Vector2(-28, -28)` an `body_offset()` zeichnen (bei `_2x` mit Scale 0.5 entsprechend `-28, -28` in Weltpixeln, also Textur-Rect von `c - Vector2(28, 28)` mit Größe 56×50). Der Faden endet oben am Hinterleib bei (28, 9), also `draw_line(Vector2.ZERO, c + Vector2(0, -19), ...)`. `BODY_RADIUS` 14 und `TOP_OFFSET` anpassen, falls der Faden sichtbar von der Decke hängen soll (TOP_OFFSET mindestens ~28).

**Umsetzung in `spider.gd`:**
1. `@export var variant := "auto"` (`auto`, `cross`, `widow`, `cave`); bei `auto` stabiler Hash aus room_id/name.
2. Texturen pro Variante einmal laden und cachen, Fallback auf die alte `_draw()`-Variante, falls eine Datei fehlt.
3. Frame: `int(_time * 8.0 + phase * 3.0) % 4`; beim Warten oben/unten dürfen die Beine ruhig weiter zappeln.
4. Faden weiter im Code zeichnen (heller, halbtransparent wie bisher), Sprite darüber.
5. Posthorn-Verhalten (`scare`, hochziehen) und Verhalten bei Berührung unverändert.
6. Smoke-Test: alle drei Varianten in einem Raum, Fallen, Warten, Hochziehen, kein Parse-Fehler.

## Kamin-Gag: Holz, Feuerzeug, Benzin und ein Eichhörnchen (erledigt, 20.11.2026, siehe Architektur „Kamin“ und „Eichhörnchen“)

Ein kleiner Spaß, Ralfs Idee (das Eichhörnchen ist dabei kein Gegner, aber Draufspringen kostet ein Leben, siehe unten): In einem Raum steht ein gemauerter Kamin. Irgendwo liegt Holz, in einem anderen Raum ein Feuerzeug, in einem dritten ein Benzinkanister. Das Holz ist feucht und brennt nicht. Erst mit Benzin gibt es eine Stichflamme und danach brennt das Feuer weiter. Das Ganze bringt nichts, es gibt nur Sprüche und Effekte. Dazu sitzt irgendwo in einer Raumecke ein Eichhörnchen (ebenfalls reiner Gag). Alle Grafiken sind fertig und von Ralf abgenommen.

**Gegenstände** (`assets/items/<id>_64.png` und `_32.png`, wie die anderen Items): `firewood`, `lighter`, `fuel_can`. In `GameState.ITEMS` eintragen, Vorschlag (Texte im Ton der anderen):
- `firewood`: Titel "Firewood", Text "Damp. It has been lying in a castle, after all.", kind `tool`, `consumed: true`, `missing: "A fireplace without wood. Cosy, in theory."`, `fit: "You stack the firewood."`
- `lighter`: Titel "Lighter", Text "Still works. Unlike most things here.", kind `tool` (nicht verbraucht).
- `fuel_can`: Titel "Fuel Can", Text "Smells like a bad idea.", kind `tool`, `consumed: true`.
`draw_icon` lädt wie bei den anderen Items `res://assets/items/<id>_64.png`. Die drei Gegenstände zählen nicht als Kuriositäten.

**Kamin-Grafik** (`assets/props/`, alle 96×96 px mit `_2x` 192×192, Ursprung = Mitte unten, also die Fußlinie des Kamins):
- `fireplace.png` (leer), `fireplace_wood.png` (feuchte Scheite im Rost), `fireplace_burnt.png` (verkohlte Scheite mit Glut). Die Brennkammer liegt bei x 24..72, y 36..80 von links oben.
- `fire_0..3.png`: Flammen-Schleife, mit ca. 8 Bildern pro Sekunde über den Kamin (`fireplace_burnt`) legen, gleiche Größe und gleicher Ursprung.
- `fire_burst_0..5.png`: Stichflamme, einmal abspielen mit 12 Bildern pro Sekunde (ca. 0,5 s), ebenfalls über den Kamin gelegt, ragt über den Sturz hinaus (also oberhalb des Kamins zeichnen, nicht abschneiden). Danach geht es in die Flammen-Schleife über.
- `fire_glow.png` (160×160, weicher orangefarbener Schein): additiv (`CanvasItemMaterial.BLEND_MODE_ADD`) und zentriert auf die Brennkammer, also bei Offset (0, -38) vom Ursprung. Alpha leicht flackern lassen (ca. ±15 %), bei der Stichflamme kurz stärker.

**Logik** (neue `scripts/fireplace.gd`, `Area2D` über die Breite des Kamins, Interaktion mit E wie beim Hebel, Zustand im Spielstand über `GameState.fitted` mit Ids `<room_id>/<Name>#wood`, `#lit`):
1. Zustand leer, kein Holz im Inventar: Toast "A fireplace. Cold and empty." Mit Holz: Holz einlegen (`GameState.use_item("firewood", ...)`, Sprite `fireplace_wood`), Toast `fit`-Text.
2. Zustand Holz, Feuerzeug im Inventar, aber kein Benzin: Toast "Click. Click. The wood is damp." (Sprechblase über Arnold ist auch ok.) Ohne Feuerzeug: "Nothing to light it with."
3. Zustand Holz, Feuerzeug und Benzinkanister im Inventar: Benzin verbrauchen, Stichflamme abspielen (Glow-Blitz, Sound falls vorhanden, kleiner Bildschirmwackler ist optional), danach Zustand "brennt" (`fireplace_burnt` plus Flammen-Schleife plus Glow dauerhaft). Arnold bekommt keinen Schaden, aber `player.say("Probably not my best idea.")`.
4. Nur Benzin ohne Feuerzeug: Toast "Gasoline with no spark. Even Arnold knows that much."
5. Zustand "brennt" wird gespeichert und beim Laden wiederhergestellt (ohne Stichflamme). Weitere Interaktion: Toast "Warm. That's all it does."
6. (Nur Kamin:) Der Kamin ist reine Dekoration ohne Kollision (nur der Interaktionsbereich), Arnold läuft davor. Das Feuer richtet nichts an.

**Eichhörnchen** (`assets/props/squirrel_idle_0..3.png` 40×40, sitzend nach rechts, Fußlinie = Unterkante, und `squirrel_run_0..3.png` 48×32, laufend nach rechts, Fußlinie = Unterkante, jeweils mit `_2x`; für Blick nach links spiegeln): neue `scripts/squirrel.gd` (`Node2D` mit kleiner `Area2D`, Maske wie bei Gegnern, aber **nicht** in der Gruppe `enemy`, damit Posthorn und Gegner-Logik es ignorieren). Seitliches Berühren ist egal (nichts passiert). **Draufspringen kostet ein Leben** (Ralf: „Man springt nicht auf Eichhörnchen. Man achtet Tiere."): Kommt Arnold von oben herunter, also mit derselben großzügigen Stomp-Regel wie bei den Gegnern, dann gibt es **keinen Abpraller, keine Münze, kein Punktebonus**. Stattdessen verliert er direkt ein Leben, **die Rüstung zählt dabei nicht** (sie schützt hier nicht). Umsetzung: in `player.gd` eine kleine Methode `is_stomping(bottom_y: float) -> bool` (liefert `_state == State.NORMAL and is_stomp(_falling > 0.0, global_position.y, bottom_y)`, ohne den Abpraller auszulösen), im Eichhörnchen bei Überlappung damit prüfen und dann `GameState.player_hurt.emit(false, "squirrel")`. In `main.gd::_on_player_hurt` einen eigenen Zweig für `cause == "squirrel"` vor dem Rüstungszweig: nur wenn `GameState.hazards_cost_life()`, `GameState.lose_life()` (bei Game Over wie dort `_game_over()`), Toast „You stepped on a squirrel. Shame on you." (auch im Modus ohne Leben-Verlust nur dieser Toast), kein Respawn und keine Knockdown-Animation. Arnold sagt dazu `player.say("I'm a monster.")`. Das Eichhörnchen selbst verschwindet harmlos in einem kleinen Staubwölkchen (keine Blut- oder Tot-Darstellung, die Grafik dafür gibt es nicht und braucht es auch nicht) und taucht nach der üblichen Wartezeit wieder auf, bei Ralf bitte nachfragen, falls es lieber dauerhaft weg sein soll. Danach ist es wie sonst scheu. Es sitzt in einer Raumecke und spielt `idle` in der Schleife (ca. 4 Bilder pro Sekunde). Kommt Arnold näher als `flee_distance` (Export, Standard 110 px), rennt es mit `run` (ca. 8 Bilder pro Sekunde, 150 px/s) weg, vom Spieler weg bis `flee_run` (Export, Standard 160 px) oder zur Wand, blendet dann aus und taucht nach ca. 8 s wieder an seinem Platz auf. Spiegelung nach Laufrichtung. Die Platzierung (welcher Raum, welche Ecke) kommt aus der Raumskizze, am besten ein eigenes Zeichen oder eine Eigenschaft wie bei Läufern und Spinnen.

**Platzierung:** Holz, Feuerzeug und Kanister in drei verschiedenen Räumen (dabei den Kamin nicht in denselben Raum wie alle drei legen). Stadtschloss: siehe Architektur „Kamin“.

**Smoke-Test:** Alle Zustände durchspielen (leer, Holz, Feuerzeug-Klick, Benzin mit Stichflamme, Laden eines brennenden Kamins), Eichhörnchen weglaufen und wiederkommen lassen, Draufspringen (Leben weg trotz Rüstung, kein Abpraller, Modus ohne Leben-Verlust nur Toast), Seitenberührung ohne Wirkung, kein Parse-Fehler.

## Mehrsprachigkeit (Englisch/Deutsch) und Optionenmenü (Auftrag, Entscheidung von Ralf 20.11.2026)

Das Spiel wird zweisprachig: **Englisch** (Ausgangssprache) und **Deutsch**, weitere Sprachen später nur durch eine zusätzliche Datei. Dazu kommt ein **Optionenmenü** (Sprache, Musik, Soundeffekte, Stimme, Stumm). Ralf kennt gettext von WordPress, das Vorgehen ist dasselbe.

**Schon fertig (liegt im Projekt):** `translations/castle.pot` (Vorlage mit allen Texten, Schlüssel = englischer Satz) und `translations/de.po` (deutsche Fassung, 206 Einträge, von Claude vorgeschlagen, Ralf geht noch einmal drüber). Beides **nicht neu erzeugen und nicht von Godot überschreiben lassen**: Viele Texte stehen in Dictionaries (`GameState.ITEMS`), die Godots POT-Erzeugung nicht findet, deshalb werden die beiden Dateien von Hand gepflegt.

### Teil 1: Übersetzungs-Grundlage (erledigt, 20.11.2026, siehe Architektur „Übersetzung“)

1. In `project.godot` unter `[internationalization]`: `locale/translations=PackedStringArray("res://translations/de.po")` und `locale/fallback="en"`. (Englisch braucht keine Datei: der englische Satz ist der Schlüssel, ein fehlender Eintrag zeigt einfach Englisch.) Die `.po` wird von Godot beim Import zu einer Übersetzung, die `.import`-Dateien gehören ins Repo wie bei den anderen Assets.
2. **Regel für jeden sichtbaren Text:** der englische Satz steht als Literal im Code und läuft durch `tr("...")`. Bei Platzhaltern immer `tr("Lives left: %d") % n`, **nie** `tr("Lives left: %d" % n)` und nie Text mit `+` zusammenkleben. `Label.text`, `Button.text` und ähnliche Control-Texte, die als Literal gesetzt werden, übersetzt Godot von selbst (sie ändern sich auch beim Sprachwechsel sofort); formatierte Texte, `draw_string` in `_draw()`, Toasts und Sprechblasen brauchen `tr()` ausdrücklich.
3. **Nicht übersetzen:** `push_warning`/`push_error`, Knotennamen, der Dev-Raumlabel (`#14 test_hazards`), die Texte in den Testräumen (`test_*.tscn`). Alles andere aus `castle.pot`.
4. **Konkrete Stellen, die umgebaut werden müssen** (Texte, die heute zusammengesetzt werden, werden zu ganzen Sätzen aus `castle.pot`):
   - `GameState.ITEMS` und `BUILDINGS`/`MODES`: die Dictionaries bleiben englisch (konstant), übersetzt wird erst **beim Lesen**: `item_title()`, neue `item_text(id)` (für Menü/Inventar), `item_eat_text()`, `item_missing_text()`, `item_fit_text()`, `building_title()`, `mode_title()` geben `tr(...)` des Dictionary-Werts zurück. Nie schon beim Laden der Konstanten übersetzen (sonst bleibt die Sprache hängen).
   - **Gegenstands- und Schlüsselnamen mit Artikel:** Im Deutschen hängen Artikel und Endung vom Gegenstand ab („den Fleischerhaken“, „die Kurbel“, „das Zahnrad“). Deshalb bekommt jeder Eintrag in `GameState.ITEMS` ein Feld `"phrase"` mit dem englischen Namen samt Artikel („the crank“, „the meat hook“ ...; die Liste steht fertig im Abschnitt „Gegenstandsnamen mit Artikel“ in `castle.pot`), und eine neue `GameState.item_phrase(id)` gibt `tr(ITEMS[id]["phrase"])` zurück. Die deutsche Fassung steht jeweils im Akkusativ. Dieselbe Technik für Schlüssel: Konstante `KEY_PHRASES := {"red": "the red key", ...}` und `key_phrase(color)` gibt `tr(KEY_PHRASES[color])` zurück (statt `"the %s key" % color`).
   - Die Sätze mit Gegenstands- oder Schlüsselnamen sind danach einheitlich und gehen alle im Akkusativ: `tr("You found %s!") % phrase` (Schlüssel und Gegenstände teilen sich diesen Satz, `item_pickup.gd` und `key_pickup.gd`), `tr("You need %s.")`, `tr("You use %s.")`, `tr("You assembled %s!")` und `tr("E: Use %s")` (`lever.gd`). Auf Deutsch: „Du hast die Kurbel gefunden!“, „Du brauchst den Fleischerhaken.“, „E: die Kurbel benutzen“. In den Inventarzeilen und im Menü bleibt der normale Titel (`item_title`, ohne Artikel).
   - `hud.gd` und `menu.gd` (Inventar): `"Lives: %s    Coins: %d    Armor: %s"` zerlegen in einzelne Teile `tr("Lives: %s")`, `tr("Coins: %d")`, `tr("Armor: %s")` bzw. `tr("Armor %d%%")` und mit festem Abstand zusammenfügen. Dasselbe für „Keys:“, „none“.
   - `door.gd`: Tastennamen „Up“/„Down“ in den Hinweisen durch `tr("Up")`/`tr("Down")`; die Hinweise bleiben `"%s: %s" % [key_name, verb]` mit übersetztem Verb.
   - Raumtitel: `room_title` bleibt in den `.tscn` englisch (= Schlüssel), überall wo er angezeigt wird (HUD, Karte, Toasts), durch `tr(room.room_title)`. Das Tutorial-Label in `room_01.tscn` und „Somewhere a lever rattles...“ sind Label-Texte und übersetzen sich von selbst (mehrzeiliger Schlüssel, steht so in der `.po`).
   - `map_view.gd`: die `draw_string`-Texte („Tab / Esc: close“, Titel) mit `tr()`, die Schriftgröße darf bei längeren deutschen Titeln nicht überlaufen.
5. **Neue Texte in Zukunft:** neuer sichtbarer Text = englischer Satz im Code mit `tr()` **und** Eintrag in `castle.pot` und `de.po` im selben Commit (Claude liefert die deutsche Fassung auf Zuruf). Die Einträge für den Kamin-Gag, das Eichhörnchen und die Optionen stehen schon in beiden Dateien.

### Teil 2: Einstellungen und Sprachwahl (erledigt, 20.11.2026, siehe Architektur „Einstellungen“)

1. Neuer Autoload `scripts/autoload/settings.gd` (`Settings`, Einstellungen sind **keine Spielstände**): liest und schreibt `settings.cfg` (heute im Spielerordner, siehe „Spielerprofile“; `ConfigFile`; dieselbe Datei, die Teil 3 des Audio-Auftrags für Lautstärke und Stumm vorsieht, nicht eine zweite anlegen). Felder: `language` (`"en"`/`"de"`), `music`, `sfx`, `voice` (0 bis 1, Standard 0,7 / 0,9 / 0,9), `muted`. Signal `changed`.
2. `const LANGUAGES := {"en": "English", "de": "Deutsch"}`: die Sprachnamen werden **nie** übersetzt, jede Sprache heißt in ihrer eigenen. Eine weitere Sprache = Eintrag hier, `xx.po` aus `castle.pot` kopieren, in `project.godot` eintragen.
3. Beim Start: fehlt `language` in der Datei, wird die Systemsprache genommen (`OS.get_locale_language()`: beginnt mit `de` → Deutsch, sonst Englisch). Danach `TranslationServer.set_locale(language)`. Bei Wechsel sofort umschalten und speichern.
4. Nach einem Sprachwechsel müssen sich neu aufbauen: HUD (`_refresh_stats()`), Inventar und Karte, falls offen. Normale Menü-Buttons und Labels aktualisieren sich von selbst (`NOTIFICATION_TRANSLATION_CHANGED`).

### Teil 3: Optionenmenü (erledigt bis auf die Regler, 20.11.2026, siehe Architektur „Optionen“)

1. In `menu.gd` eine neue Box `_options_box` („Options“), erreichbar über einen Button **„Options“** im **Hauptmenü** und im **Pausenmenü** (zwischen „Load …“ und „New Game“ im Pausenmenü). „Back“ führt dorthin zurück, woher man gekommen ist (`_home`).
2. Inhalt: **Sprache** (Auswahl mit den Namen aus `Settings.LANGUAGES`, `OptionButton` oder Links/Rechts-Umschalter), **Musik**, **Soundeffekte**, **Stimme** (je ein Schieberegler 0 bis 100 in 5er-Schritten, wirkt sofort auf den jeweiligen Bus über `AudioManager`), **Alles stumm** (CheckButton), **Autosave** (der CheckButton, der heute im Pausenmenü sitzt, darf dorthin umziehen, dann aus dem Pausenmenü entfernen) und **„Reset to defaults“**. Alles mit Tastatur und Gamepad bedienbar (Fokus, Links/Rechts verstellt die Regler). Beim Loslassen eines Reglers spielt ein kurzer Beispielton (falls die Audio-Grundlage schon da ist, sonst weglassen).
3. Der Audio-Teil hängt vom Audio-Auftrag ab (Bus-Layout und `AudioManager`). Ist der noch nicht gebaut, zuerst nur Sprache und Autosave im Optionenmenü, die Regler kommen dazu, sobald es die Busse gibt. **Dieser Auftrag und der Audio-Auftrag berühren beide `main.gd` und `menu.gd`, deshalb nicht gleichzeitig bauen.**
4. Neue Texte dafür („Options“, „Language“, „Music“, „Sound effects“, „Voice“, „Mute all“, „Reset to defaults“) stehen schon in `castle.pot` und `de.po`.

### Test und Prüfung

- Neuer Test (wie die anderen unter `tests/`): jeder Eintrag in `castle.pot` steht in `de.po` mit **nicht leerem** `msgstr` und denselben Platzhaltern (`%s`, `%d`, `%%`), und `de.po` hat keine Einträge, die nicht in `castle.pot` stehen. Außerdem: Sprache auf `de` setzen, `GameState.item_title("pie") == "Pastete"`, `tr("Resume") == "Weiter"`, danach zurück auf `en` (der Test läuft als Test-Spieler und lässt echte Einstellungen unangetastet).
- Per Hand: beide Sprachen durchspielen (Menüs, HUD, Inventar, Karte, Türhinweise, Toasts), Umlaute, ß, Anführungszeichen „“, – und … im Schriftbild prüfen, und ob die längeren deutschen Texte (Pausenmenü, Türhinweise, Inventarzeilen, Toasts, Sprechblasen) überall in die Box passen oder umbrechen.
- Dev-Texte (Testräume, Warnungen) bleiben englisch und ändern sich nicht.

## Rüstung sichtbar machen (erledigt, 20.11.2026, siehe Architektur „Rüstung“)

Bisher wird Arnold mit Rüstung nur dunkler getönt (`ARMOR_TINT` in `player_visual.gd`). Das fliegt raus: Es gibt jetzt echte Rüstungs-Grafiken, von Ralf abgenommen. Sie liegen unter `assets/characters/armor/` und haben dieselbe Leinwand, Größe und Ankerpunkte wie ihre Jacken-Zwillinge, ersetzen also 1:1 die Texturen:

| Jacke | Rüstung |
|---|---|
| `characters/parts/arnold_{body,arm,leg_near,leg_far}.png` | `characters/armor/parts/arnold_{body,arm,leg_near,leg_far}.png` |
| `characters/arnold_climb_a.png`, `_b.png` | `characters/armor/arnold_climb_a.png`, `_b.png` |
| `characters/arnold_rope_{hang,bent,bent_tuck,pull}.png` | `characters/armor/arnold_rope_{hang,bent,bent_tuck,pull}.png` |
| `characters/arnold_side_64.png`, `_96.png`, `_full.png` | `characters/armor/arnold_side_64.png`, `_96.png`, `_full.png` (nur falls irgendwo noch verwendet, z. B. Inventar/Vorschau) |

**Umsetzung in `player_visual.gd`:**
1. Zweite Tabellen `TEXTURES_ARMOR` und `PART_TEXTURES_ARMOR` (per `preload`, gleiche Schlüssel wie `TEXTURES`/`PART_TEXTURES`). Pivots, `ANCHORS` und `HIP` bleiben unverändert.
2. `ARMOR_TINT` und die Tönung in `_process` entfernen. Der Treffer-Blitz (`ARMOR_FLASH_*`) bleibt: `modulate = Color.WHITE.lerp(ARMOR_FLASH_COLOR, _flash / ARMOR_FLASH_TIME)`.
3. Rüstung an/aus: In `_process` (oder über ein Signal von `GameState`) merken, ob `GameState.has_armor()` sich geändert hat, und nur dann umschalten: `sprite.texture` der vier Puppenteile neu setzen, und das aktuelle Einzelbild (`_sprite.texture`) mit der passenden Tabelle neu setzen. Nicht jeden Frame Texturen zuweisen.
4. Der Seil-Zyklus bleibt unverändert (alle vier Posen), die Rüstungsbilder gibt es für alle vier. `frame_for` ändert sich nicht, nur die Texturtabelle richtet sich nach dem Rüstungszustand.

**Tests** (zu den bestehenden `frame_for`-Tests ergänzen): `frame_for` bleibt unverändert; alle Schlüssel von `TEXTURES` stehen auch in `TEXTURES_ARMOR` , alle vier Puppenteile in `PART_TEXTURES_ARMOR`; Rüstungsbilder haben dieselbe Größe wie ihre Jacken-Zwillinge (Rüstung-Leiter 641x1196, Seil 501x1236, Teile 621x1226); beim Rüstungswechsel bleibt `current` unverändert.

Lizenz: Zeilen sind in `assets/LICENSE-ASSETS.md` schon eingetragen, die Herkunft steht in `tools/art/armor/README.md`.

## Außenbereich: Muster-Hof (erledigt, 21.11.2026, siehe Architektur „Außenräume“; Ralf spielt ihn an)

Ralf hat die Vorschau gesehen und freigegeben („kann erstmal so rein“). Gebaut werden soll **ein einziger Muster-Raum**, an dem
sich der Stil zeigt, nicht gleich ein ganzes Gebäude. Ralf spielt ihn an, danach wird entschieden, wie es weitergeht.

**Grafik (alles schon im Projekt, nichts neu zeichnen), alles unter `assets/outdoor/`, Skripte unter `tools/art/outdoor/` (README dort):**
- `backdrop_day.png` (1280×720): Himmel plus Berg, flach gemalt. Liegt als eigene Ebene **hinter** allem, ohne Kachelfüllung,
  nicht scrollend (Raum = 1 Bildschirm). Es gibt nur diese **eine** Version. Abendstimmung = dasselbe Bild per Farbton
  (`CanvasModulate` oder Shader: Szene ×0.78 leicht warm, Himmel durch Verlauf Lila→Orange ersetzt, Himmel = Pixel mit B−R > 45).
  Das ist optional und nur nötig, wenn ein Raum „Abend“ sein soll. Keine zweite Bergversion bauen.
- `stone_out.png` (Bruchsteinmauer) und `cobble.png` (Pflaster): nahtlose 640×448-Texturen für den `tile_fill.gdshader`, **neuer
  Tile-Satz „außen“** neben dem Innen-Satz (siehe „Vision“, „einer für innen, einer für außen“). Erst einmal nur ein
  Ton (mid); light/dark nur, wenn der Muster-Raum sie braucht. Steine sind absichtlich klein (Mauerstein ≈ 12 px, Pflaster ≈ 10 px,
  Arnold 96 px). Nicht größer skalieren, das war Ralfs Hauptkritikpunkt.
- `props/`: `well`, `fence_iron`, `grass_top`, `spruce`, `thuja`, `plane`, `plane_autumn`, `bush`, `boulder` (je nativ + `_2x`).
  Anker = Unterkante Mitte. Reine Dekoration ohne Kollision, außer Brunnen und Felsbrocken (optional als Hindernis zum Draufspringen,
  nur wenn es sich einfach ergibt). `grass_top` ist ein 64-px-Streifen, der entlang der Bodenkante gekachelt wird.

**Muster-Raum (Vorschlag, so sah die Vorschau aus):** Boden = Pflaster ab Zeile 19 (y = 608), 3,5 Zeilen tief bis unten; Grasstreifen
oben auf der Kante. Rechts ein Mauerstück (Bruchstein) von y = 352 bis zum Boden, x ab 1056, darin eine bestehende Tür
(z. B. `door_oak_arched` als Zugang ins Gebäude, Skalierung 0,8 passt zu Arnold). Im Hintergrund vor dem Berg: Fichte, Laubbaum,
Thuja, zwei Büsche, Felsbrocken, Zaunstück, Brunnen. Hintergrundobjekte stehen hinter Arnold (Z-Reihenfolge) und bewegen sich nicht.

**Musik und Ton:** keine eigene Hofmusik, es läuft die normale `castle`-Playlist. `ambient_courtyard` (Wind, ferne Vögel) bleibt eine
spätere, optionale Atmosphäre (Prio 3 im Audio-Auftrag).

**Nicht tun:** keine Schilder, Schrift oder moderne Gebäude hineinbauen, keine Fotos aus Ralfs Ordner ins Repo legen. Texturen bei Bedarf
mit den Skripten neu erzeugen (die Fotos hat nur Ralf), Änderungen am Aussehen vorher mit Ralf abstimmen.

**Erledigt-Kriterium:** Raum startet über das Hub-/Raumsystem, Backdrop hinter dem Raum, Boden und Mauer mit den neuen Texturen, Props
stehen, Arnold passt im Maßstab, nichts flackert beim Raumwechsel. Danach hier „erledigt“ eintragen.

Umgesetzt als `test_courtyard` (#98, Gebäude `test`). Abweichungen: Maßstab 2/3 (siehe Architektur), die Tür hat die normale
Türgröße statt 0,8, die Mauer rechts ist eine Fassade ohne Kollision mit einer Steinspalte als Raumrand, links begrenzt ein
Mauerstück den Hof. Brunnen und Felsbrocken sind reine Deko. Zum Spielen zwei Holzplattformen mit Münzen, ein Läufer und ein
Eichhörnchen. Offen: Abendstimmung, `light`/`dark` für außen. Die Übernahme ins Stadtschloss: Abschnitt „Stadtschloss: Schlosshof“ (erledigt).

## Spielerprofile (erledigt, 21.11.2026, siehe Architektur „Spielerprofile“)

Das Spiel bleibt rein lokal (kein Konto, kein Internet). Mehrere Menschen am selben Rechner (z. B. eine Familie) sollen sich
nicht gegenseitig die Spielstände und Einstellungen überschreiben. Ein **Spielerprofil** ist ein Name plus ein eigener Ordner.
Das ist **Ordnung, keine Sicherheit** (kein Passwort). Vorhandene Spielstände und Einstellungen aus der Entwicklungszeit
sind **egal**: keine Übernahme, keine Migration, alte Dateien im `user://`-Wurzelordner werden einfach ignoriert.

**Ablauf (nichts vor dem Hauptmenü):**
- Das Spiel startet wie bisher im Hauptmenü. Dort steht gut sichtbar der **aktive Spieler** ("Spieler: Ralf"). Aktiv ist der, der
  **zuletzt gespielt** hat. Gibt es noch keinen, steht dort ein Strich ("Spieler: -").
- **Neues Spiel / Laden / Weiter** brauchen einen Spieler. Ist noch keiner aktiv, erscheint statt des Spiels die Aufforderung
  "Bitte wähle deinen Spielernamen" (Texteingabe, `LineEdit`, **höchstens 20 Zeichen**, nicht leer, Leerzeichen am Rand werden
  entfernt, Steuerzeichen werden verworfen, sonst ist alles erlaubt). Existieren schon Profile, zeigt dieselbe Maske zusätzlich
  die **Liste der vorhandenen Spieler** (Name, "zuletzt gespielt am", Spielzeit gesamt, Zahl der geschafften Gebäude), man wählt
  einen aus oder gibt einen neuen Namen ein.
- Menüpunkt **"Spieler wechseln"** im Hauptmenü öffnet dieselbe Maske (Liste plus "Neuer Spieler"). Wer ihn wählt, ist ab dann
  aktiv und wird als "zuletzt gespielt" gemerkt.
- **Gibt es den eingegebenen Namen schon** (Groß/Klein egal, siehe unten), kommt die Frage: "Es gibt schon einen Spieler
  'Ralf'. Mit diesem Spieler spielen?" mit **Ja** (dieser Spieler wird aktiv, seine Stände bleiben) und **Nein** (zurück zur
  Eingabe, anderen Namen wählen).
- Die **Ladeliste** zeigt nur die Spielstände des aktiven Spielers.
- **Spieler löschen:** tief im Optionenmenü ("Spieler löschen", wählt aus der Liste), mit Sicherheitsabfrage ("Wirklich löschen?
  Alle Spielstände von 'Ralf' gehen verloren."). Wird der **aktive** Spieler gelöscht, ist danach keiner aktiv (Anzeige "-"),
  der Ordner ist samt Inhalt weg.

**Name und Ordner:**
- Der **Anzeigename** wird so gespeichert und angezeigt, wie er **bei der Anlage getippt** wurde ("ralf" bleibt "ralf",
  "Ralf" bleibt "Ralf", keine Normalisierung der Schreibweise).
- Zum **Vergleich und für den Ordnernamen** gilt: Name trimmen, in Kleinbuchstaben wandeln (Godot `to_lower()`), UTF-8,
  **SHA-256** (`String.sha256_text()`), die ersten 16 Hexzeichen als Ordnername: `user://players/<hash>/`. Derselbe Name (egal
  wie geschrieben) ergibt immer denselben Ordner, so erkennt das Spiel "gibt es schon" von selbst. Kein Datum im Hash. Kollision
  bei verschiedenen Namen wird trotzdem geprüft: gehört der Ordner zu einem anderen `display_name`, ist das ein Fehler mit Meldung.
- Inhalt des Ordners: `profile.cfg` (`display_name`, `created`, `last_played`, `play_time_total`), `settings.cfg`, `progress.json`
  (geschaffte Gebäude, wie bisher, aber pro Spieler), die Spielstände (manuell und die drei Autosave-Slots pro Gebäude, Namen wie
  bisher).
- Global (außerhalb der Profile, `user://players.cfg`): nur `last_player` (der Hash). Sonst nichts.

**Pro Spieler gespeichert (nicht mehr global):** Sprache, Lautstärken (`music`, `sfx`, `voice`), Stumm (`muted`) und Autosave
an/aus. Ein neuer Spieler bekommt die Werte, die **gerade** im Spiel eingestellt sind (hat jemand vor der Spielerwahl im
Optionenmenü etwas verstellt, wird das übernommen), sonst die Standardwerte (Sprache aus dem System, sonst Englisch).
Ohne aktiven Spieler gelten Änderungen im Optionenmenü vorläufig im Speicher und werden beim Anlegen des ersten Spielers
übernommen. `Settings` und `SaveManager` bauen ihre Pfade aus dem **Profilordner** des aktiven Spielers, dazu eine einzige
Funktion `PlayerProfiles.dir()` (neuer Autoload, reine Hilfsfunktionen für Hash, Name prüfen und Pfade testbar ohne Szene).
Bei jedem Spielerwechsel werden Einstellungen neu geladen (Sprache und Lautstärke wirken sofort).

**Tests:** Der Test spielt immer mit einem **Test-Spieler** (eigener Ordner, z. B. Name `__test__`) und löscht **nur dessen**
Ordner, niemals echte Profile (der bisherige Test, der `user://` löscht, wird darauf umgestellt). Prüfen: Hash ist stabil und
unabhängig von Groß/Klein und Randleerzeichen, Anzeigename behält die Schreibweise, 21 Zeichen werden abgelehnt (bzw. beim Tippen
abgeschnitten), leerer Name abgelehnt, doppelter Name wird erkannt, zwei Spieler haben getrennte Spielstände, Einstellungen und
`progress.json`, Löschen entfernt nur den gewählten Ordner, `last_player` zeigt nach dem Löschen nicht ins Leere.

**Hinweis im Spiel/README:** Alles bleibt auf dem eigenen Rechner, es wird nichts gesendet (ein Satz im Optionenmenü oder README).

## Titelbild und Credits (erledigt bis auf die Musik, 21.11.2026, siehe Architektur „Titelbild“ und „Credits“)

Ersetzt Teil 2, Punkt 5 des Musik-Auftrags ("Menü über dem Titelbild"): Das Spiel zeigt beim Programmstart zuerst ein **Titelbild**
(ohne Menü), dazu die Titelmusik. Mit einer Taste geht es ins **Hauptmenü**. Das Titelbild kommt nur beim Programmstart, nicht
nach Game Over und nicht beim Verlassen ins Hauptmenü aus dem Spiel (dort geht es direkt ins Hauptmenü).

**Ablauf:**
- Vollbild `assets/ui/title.png` (1280×720, Ralf liefert es, **ohne Schrift im Bild**; der Spielname wird vom Spiel darübergelegt, siehe „Titel-Schriftzug als Overlay“
  unten). Fehlt die Datei: dunkler Platzhalter mit dem Spielnamen als Text. Fade-in des Bildes und der Musik in ca. 1 s.
- Darüber, unten mittig, der Text **"Taste drücken"** bzw. **"Press any key"** (Übersetzungsschlüssel, Sprache vom zuletzt aktiven
  Spieler, sonst System, sonst Englisch). Der Text **faded langsam ein und aus** (Sinus, ca. 2,5 s pro Zyklus, Deckkraft
  zwischen 0,25 und 1,0), kein Blinken.
- **Weiter** mit jeder Taste, Mausklick oder Gamepad-Knopf, **erst nach 0,5 s** (damit nichts versehentlich weggedrückt wird). Esc
  macht dasselbe wie jede andere Taste (kein Beenden). Danach Überblenden (ca. 0,5 s) ins Hauptmenü. **Kein Zeitlimit**: wer nichts
  tut, bleibt auf dem Bild und hört weiter zu.
- **Musik:** Gruppe `menu` (Titelstück `menu_01.ogg`). Sie läuft im Hauptmenü **ohne Unterbrechung weiter** (gleiche Gruppe, kein
  Neustart). Bei nur einem Stück: am Ende sofort von vorn, ohne Pause.

**Credits bei Untätigkeit:**
- Passiert auf dem Titelbild **30 s lang keine Eingabe** (`TITLE_IDLE_TO_CREDITS := 30.0`), laufen die Credits **einmal** durch:
  Textblöcke blenden **einer nach dem anderen** ein und aus (je Block ca. 4,5 s sichtbar, 1 s Ein-/Ausblenden, im unteren
  Drittel, gut lesbar mit leichtem dunklem Schatten oder Band). Während eines Blocks ist "Taste drücken" ausgeblendet.
- Nach dem letzten Block ist wieder nur das Bild zu sehen, nach weiteren 30 s ohne Eingabe laufen sie **erneut**, und so weiter,
  bis jemand eine Taste drückt. Eine Taste während der Credits bricht sie ab und geht **direkt ins Hauptmenü** (gleiche Regel wie oben).
- Die Credits stehen in **einer Textdatei** `assets/ui/credits.txt`: Blöcke durch eine Leerzeile getrennt, jede Zeile ein Textstück,
  reiner Text (Namen und Rollen werden nicht übersetzt, Rollenwörter wie "Music", "Graphics" auf Englisch). Ein eigener
  kleiner Baustein (Szene oder Control `credits_overlay`, **wiederverwendbar**): Das Game-Over-Bild (siehe Musik, Teil 2,
  Punkt 4, "später Credits") und ein späterer Menüpunkt "Credits" sollen dieselbe Datei und denselben Baustein nutzen. Ein
  Menüpunkt ist **nicht** Teil dieses Auftrags.
- Erster Inhalt (Ralf ändert ihn später): "Concept: Ralf Geschke", "Music: Suno AI", "Visuals: Gemini", dazu "Code: Claude Code"
  und die **Namensnennung der CC-BY-Klänge** aus dem Lizenzlog. Kommt eine CC-BY-Datei dazu, gehört ihre Zeile **auch** in
  `credits.txt`.

**Tests (reine Funktionen):** Parser für `credits.txt` (Blöcke, Leerzeilen am Rand, leere Datei ergibt keine Blöcke und keinen
Absturz), Leerlauf-Zeitgeber (nach 30 s Start, nach Durchlauf wieder 30 s, Eingabe setzt zurück), Eingabesperre 0,5 s,
Smoke-Test: Spiel startet ohne `title.png`, `credits.txt` und ohne Musikdatei grün.

## Titel-Schriftzug als Overlay (erledigt, 24.11.2026, siehe Architektur „Titelbild“ und „Game Over“)

Abweichung: Ist ein Wort bei Größe 96 breiter als der freie Platz (heute „Platformer“), wird die Schrift in 4er-Schritten
kleiner (bis 40), statt über x = 560 hinauszulaufen. Mit „No Hudln“ bleibt es bei 96.

**Warum:** Ralf liefert `title.png` und `game_over.png` ohne Schrift (KI-Bildgeneratoren schreiben Text gern falsch, und der Name ist noch nicht
endgültig). Titel und „GAME OVER“ setzt das Spiel selbst darüber, dann lässt sich der Name jederzeit ändern, ohne das Bild anzufassen.

**Spielname (festgelegt von Ralf, 04.12.2026):** **„Castles and Things“**, Untertitel **„Arnold Takes a Walk“**. Schreibweise mit „and“, **nicht** mit „&“
(Dateinamen, Shell und Repo-Namen vertragen kein „&“). Die Umbenennung steht als Punkt 18 in „Nächste Schritte“. Der Name steht an genau einer Stelle (`project.godot`), der Overlay liest ihn von dort.
Frühere Kandidaten („No Hudln“, „A Castle Walkthrough“ usw.) sind verworfen.

**Titelbild (`title_screen.gd`):**
1. Der Spielname wird immer als Label über das Bild gelegt (nicht nur beim Platzhalter): Name aus `application/config/name`
   (ohne Klammerzusatz wie „(Arbeitstitel)“, also bis zur ersten Klammer abschneiden und trimmen), **links oben, linksbündig** (Ralfs Titelbild: Himmel links, Turm rechts; Rand 60 px vom linken Rand, Oberkante ca. 70 px; nur die linke Hälfte ist frei, der Schriftzug darf höchstens x = 560 erreichen; Anker als Konstante `TITLE_ANCHOR`),
   Schriftgröße 96, heller Schriftzug mit dunkler Kontur (`font_outline_color`, Konturbreite 8) und leichtem Schatten, damit er auf jedem Bild lesbar ist.
2. Darunter optional ein Untertitel (Konstante `SUBTITLE := ""`, leer = nicht anzeigen), Größe 32, gleiche Kontur. Kein Übersetzungsschlüssel, Name und
   Untertitel werden nicht übersetzt.
3. Der Schriftzug blendet mit dem Bild ein und aus (gleiche Alpha wie das Bild), „Press any key“ und die Credits bleiben unverändert (unten).
   Platz im Bild: der Himmel links oben ist frei (`assets/ui/title.png` liegt vor, 24.11.2026).
4. **Schriften (entschieden von Ralf, 04.12.2026):** Titel in **Cinzel Decorative Bold** (SIL OFL 1.1, liegt in `assets/fonts/CinzelDecorative-Bold.ttf`, Lizenztext `assets/fonts/OFL-CinzelDecorative.txt`, Eintrag in `assets/LICENSE-ASSETS.md` schon gemacht).
   Die Schrift setzt Kleinbuchstaben als Kapitälchen, es erscheint also „CASTLES / AND THINGS“; das ist gewollt. Der **Untertitel** bewusst **schlicht und ironisch** in einer serifenlosen Schrift (Godot-Standardschrift, keine zusätzliche Datei);
   die Schrift für den Titel in **einer Konstante** (`TITLE_FONT`), die für den Untertitel in einer zweiten (`SUBTITLE_FONT`, leer = Standard). Fondamento und andere Kandidaten sind verworfen. Kein eigener Schriftschnitt für Game Over und HUD, die bleiben bei der Standardschrift.
5. **Maße und Layout (Vorlage: `tools/art/title_layout_reference.png`, 1280×720, so soll es aussehen):** Titel zweizeilig „Castles“ / „and Things“, **Schriftgröße 72**, Kontur 7, links oben bei etwa (60, 55), Zeilenabstand eng
   (Zeile 2 beginnt etwa 8 px über dem Ende der Kontur von Zeile 1). Der **Untertitel „Arnold Takes a Walk“** in Größe **38**, Kontur 5, **rechtsbündig zur rechten Kante der Titelzeile „and Things“** (ca. x = 554), direkt unter dem Titel.
   Die Untertitelzeile reicht höchstens bis **y = 260**, weil darunter **Arnolds Hut** (Oberkante ca. y = 285, x ca. 230 bis 395) liegt; **der Hut muss frei bleiben**. Der Titel darf höchstens x = 560 erreichen. Die Positionen aus den Textmaßen ableiten, nicht fest verdrahten, damit sich nichts verschiebt, falls die Schrift anders misst.
   Nach dem Einbau einen Screenshot des Titelbildes machen und mit der Vorlage vergleichen; Ralf bekommt beides zu sehen.

**Game Over (`game_over_screen.gd`):** „GAME OVER“ steht bisher nur im Platzhalter. Künftig immer als Label über dem Bild (Größe 72, weiße Schrift mit
dunkler Kontur wie die übrigen Texte), nicht mehr nur ohne Bild. Das Bild bleibt ohne Schrift. Der Spruch und die Zahlen darunter bleiben wie sie sind. `assets/ui/game_over.png` liegt vor (Tageslicht, Arnold sitzt links an der Mauer,
unten Gras, Pflaster und Weg, Fassung vom 24.11.2026). Weil das Bild hell ist, damit die Zeilen lesbar bleiben: ein dunkler Verlauf (`TextureRect` mit `GradientTexture2D`, oben durchsichtig bei y = 470, unten schwarz mit
Deckkraft 0,65) hinter Spruch und Zahlen; „GAME OVER“ und Spruch bekommen dieselbe dunkle Kontur (Breite 8) wie bisher. Kein Abdunkeln des ganzen Bildes.

**Tests:** Funktion für den Namen ohne Klammerzusatz („Castle Platformer (Arbeitstitel)“ gibt „Castle Platformer“, ohne Klammer bleibt der Name, leerer Name
gibt leeren Text und keinen Absturz), Smoke-Test: Start ohne `title.png` und ohne `game_over.png` bleibt grün, Label sichtbar.

## Stadtschloss: Schlosshof (Teil 1 erledigt, 22.11.2026, siehe Architektur „Stadtschloss“; Ralf spielt ihn an)

Das Stadtschloss hat bisher nur Innenräume (12 Räume, Nummern 01 bis 12). Es bekommt einen **Außenbereich**, so wie der Muster-Hof
`test_courtyard` ihn zeigt (Ralf hat den Stil abgenommen, die Bäume wurden am 21.11.2026 noch einmal neu gezeichnet, die Dateien
heißen gleich). Alles Grafische ist fertig, es wird nur gebaut: Raumsketch, Tür, Tests. Kein neues Bild, keine neue Mechanik.

**Teil 1: Schlosshof `palace_courtyard` (Raum #13, Gebäude `town_palace`)**

1. **Neuer Raum** `tools/rooms/town_palace/palace_courtyard.txt`, `tone: outdoor`, `backdrop: day`, Titel „Courtyard“. Er ist das, was vor dem
   Haupteingang des Stadtschlosses liegt: Pflasterboden (`%`), eine Fassade (`W`) mit der Tür ins Schloss, davor Gras und Bäume.
   **Nicht** den Testraum kopieren, sondern **anders anordnen** (Tür auf der linken Seite statt rechts, anderes Gelände), damit der
   Hof nicht wie der Muster-Raum aussieht. Dieselben Bausteine: Gras (`grass_top`), `spruce`, `thuja`, `plane` (hier ruhig auch
   `plane_autumn` für einen Baum), `bush`, `boulder`, `well`, `fence_iron`, dazu als Deko `armor_stand`, `woodpile` (Grafik ist fertig,
   siehe „Ideen für später“, bisher nirgends eingebaut). `mask_helm` bleibt vorerst draußen. Der Hof ist **kein Pflichtweg**:
   nichts Wichtiges liegt dort, kein Schlüssel und kein Gegenstand, ohne den man das Schloss nicht schafft.
2. **Zum Spielen** (wie im Muster-Hof): zwei, drei Holzplattformen mit Münzen, **drei Gegner-Plätze** (zwei Läufer, ein Flieger,
   Abstände wie in den anderen Räumen, `MIN_ENEMY_DISTANCE` gilt), ein Eichhörnchen ist **optional** (nur wenn der Platz es hergibt).
   Keine Gefahren (Gruben, Wasser) im Hof, er soll ruhig bleiben. Eine Kuriosität gibt es dort **nicht** (dafür fehlt ein Gegenstandsbild),
   Ralf entscheidet später, ob die Maske hierher kommt.
3. **Verbindung:** Die **Eingangshalle** `room_01` bekommt eine neue Tür „Outside“ (`label="Courtyard"`, ca. zwischen Treppe und
   Bibliotheks-Tür, die genaue Kachel so wählen, dass sie frei steht), Ziel `palace_courtyard/from_hall`, im Hof die Gegentür zurück
   (`room_01/from_courtyard`). **Beide Türen `style=oak_arched`** (fest, nicht `auto`: es ist der Haupteingang, und beide Seiten müssen
   gleich aussehen, das prüft der Smoke-Test). Kein Schlüssel. Der Start des Spiels bleibt `room_01`, nichts an `BUILDINGS` ändern.
4. **Karte:** `map_cell` so wählen, dass kein Feld doppelt belegt ist und die Verbindungslinie von der Halle nicht durch andere Räume
   läuft. Die Räume sind in Spalten und Stockwerken verteilt (Halle `0,0`, links Küche, rechts Bibliothek), ein Feld daneben ist belegt,
   Verschieben bestehender `map_cell` ist erlaubt, wenn es der Karte hilft (vorher kurz Ralf sagen, was verschoben wurde). Die Regel
   „`map_cell.y` < 0 hell, 0 mittel, > 0 dunkel“ des Smoke-Tests gilt **nicht** für Außenräume (`tone = outdoor`): dort ausnehmen.
5. **Kleinkram:** `room_number` 13, neue Texte („Courtyard“, falls noch nicht da) in `castle.pot` und `de.po` („Schlosshof“), die
   Raumzahl in der Gebäude-Wahl (`room_counts()`) zählt automatisch mit, `tools/rooms/README.md` und die Architektur („Stadtschloss“,
   „Außenräume“) auf 13 Räume nachziehen. Raum mit dem Generator bauen (`build_rooms.gd`), danach ist die `.tscn` die Quelle.
6. **Tests:** Der Smoke-Test lädt den Raum, prüft Tür-Ziele und Spawns in beide Richtungen, gleiche Optik beider Türseiten,
   Gegner-Abstände und dass die Erreichbarkeitsprüfung des Stadtschlosses grün bleibt (der Hof ist von der Halle aus erreichbar, ohne
   etwas zu brauchen, und von dort geht es nirgends sonst hin). Der Test darf nicht rot werden, weil ein Raum `outdoor` ist.
7. Ein eigener Commit auf Englisch. Am Ende Ralf sagen, worauf er beim Testen achten soll (Wirkt der Hof anders als der Muster-Raum?
   Passen die Bäume im Maßstab zu Arnold? Ist die Tür in der Halle gut zu finden?).

**Teil 2: Dachterrasse `palace_roof` (nur auf Ralfs Wunsch, jetzt nicht bauen):** ein zweiter, kleinerer Außenraum ganz oben über dem
Turm (`palace_tower`, `map_cell` darüber), freier Himmel und Berge, evtl. mit Abendstimmung (Himmel per Farbverlauf, siehe „Außenbereich:
Muster-Hof“), reine Aussicht mit ein paar Münzen. Erreichbar über eine Leiter oder Tür aus dem Turm.

## Boost-Essen und Leben-Item (erledigt 22.11.2026, siehe Architektur „Essen = Boost“ und „Erste-Hilfe-Täschchen“)

Essen gibt künftig **keine Leben** mehr, sondern einen zeitlich begrenzten **Tempo-Boost** (Pac-Man-Prinzip, nur ohne Gegner-Jagd).
Leben auffüllen übernimmt ein **eigenes Item** (siehe unten). Der Umbau macht beides zusammen. Die Zahlen sind Startwerte und werden
beim Spielen getunt (Konstanten oben im Skript).

**Boost (Essen):** (Stand seit 25.11.2026: gezählt in Punkten, Essen 2, Getränk 1, voll ab 6, siehe „Getränke zählen halb“ unten und
Architektur „Essen = Boost“; die Stufen unten gelten für Essen.)
- Zustände: **Normal** (Stufe 0, nichts gegessen), **Boost Stufe 1**, **Boost Stufe 2** (Maximum) und **Pappsatt**.
- Erster Happen: Stufe 1, zweiter: Stufe 2 (`BOOST_SPEED_FACTORS := [1.0, 1.1, 1.2]`, also etwa +10 % und +20 % Lauftempo, spürbar, kein Sprint).
  **Dritter Happen: Arnold ist pappsatt**: Tempo zurück auf normal (Faktor 1,0), Sprechblase „Whoa. I'm stuffed.“ (DE „Boah, jetzt bin ich aber verdammt satt.“).
- **Nie langsamer als normal** (Ralf: wer vor einer Spinne wegwill, darf nicht festkleben). Ohne Essen läuft alles genau wie bisher.
- **Pappsatt-Phase** (`STUFFED_TIME` ca. 30 s): Isst Arnold dann noch etwas, geht das **nicht**: Sprechblase „Nope. Not another bite.“
  (DE „Boah, nee, mehr geht echt nicht rein.“), das Essen **bleibt liegen** und zählt nicht als eingesammelt (dieselbe Regel wie bisher bei
  vollen Leben). Danach ist er wieder Normal und kann neu essen.
- **Timer** (`BOOST_STAGE_TIME` ca. 60 s): Jeder Happen setzt den Timer voll. Läuft er ab, fällt Arnold **eine Stufe** (2 → 1 → 0), nicht alles auf einmal.
  Zeit statt Schritte (einfacher, leichter zu tunen), die Zeit läuft nur im laufenden Spiel, nicht im Menü. **Nicht im Spielstand**: nach dem Laden ist er normal.
- Klettertempo (Leiter, Seil) darf mit der Stufe mitwachsen (eigene Konstante), Sprunghöhe und Fallschaden ändern sich **nicht**.
- Gilt in beiden Modi, auch in Entspannt (dort ist es reiner Komfort).
- **Anzeige (HUD):** Boost = zwei kleine Pips (so viele leuchten wie die Stufe) plus ein Balken, der sich leert; Pappsatt = eigenes Symbol und eigener Balken in
  anderer Farbe (z. B. orange statt grün). So sieht man auch, **warum** man gerade nicht schneller ist. Eine kleine Idee: ein Rülpser als Effekt (`arnold_burp`, Prio 3).
- **Räume bleiben ohne Boost schaffbar:** Sprungweiten-Warnung und Erreichbarkeitsprüfung rechnen mit dem Normaltempo. Der Boost ist nie Pflicht.

**Essen (Gegenstände):** `kind = food` bleibt, aber ohne Lebenseffekt. Vorhanden: Pastete (`pie`), Hähnchenkeule (`chicken_leg`). Dazu sollen
Cola, Energydrink (die Dose `energy_drink_can` ist heute nur Kuriosität, wird Essen/Trinken, evtl. später mit stärkerer Wirkung), Chips und Gummibärchen kommen
(**Bilder sind fertig:** `assets/items/cola_bottle`, `chips_bag`, `gummy_bears` je `_64` und `_32`, die Dose `energy_drink_can` gab es schon; Vorschläge für die Texte, Ralf liest gegen: `cola_bottle` „Cola“ / „Fizzy, brown and suspiciously modern.“ (DE „Cola“ / „Sprudelig, braun und verdächtig modern.“), `chips_bag` „Crisps“ / „Still crunchy. Somehow.“ (DE „Chips“ / „Immer noch knusprig. Irgendwie.“), `gummy_bears` „Gummy Bears“ / „Chewy. Vaguely bear-shaped.“ (DE „Gummibärchen“ / „Zäh. Entfernt bärenförmig.“); `herb_lemonade` „Herbal Lemonade“ / „Tastes like a meadow. A fizzy one.“ (DE „Kräuterlimonade“ / „Schmeckt nach Wiese. Einer sprudelnden.“; Bild `assets/items/herb_lemonade_64/_32`, bewusst markenfrei); die bestehenden `pie` und `chicken_leg` bleiben). Die Regel „isst sofort, bleibt bei vollen Leben liegen“ ersetzt die Pappsatt-Regel oben.
Ein früheres Heilungsmittel gibt es im Stadtschloss danach nicht mehr, das ist **gewollt** (Ralf: 5 Leben und Rüstung, wer nicht aufpasst, hat Game Over, so soll es sein).

**Leben-Item (neu):** Ein eigener Gegenstand, der **ein Leben zurückgibt**, nur wenn eines fehlt (Obergrenze `max_lives()`, bleibt sonst liegen, Meldung
„Not hurt right now.“), in Modi mit unendlich Leben ein normales Sammelstück. Die bisherige Logik (`GameState.gain_life()`, `max_lives()`) zieht vom Essen
auf dieses Item um. **Symbol (Ralf 22.11.2026): grünes Kreuz, ein Erste-Hilfe-Täschchen**, id `first_aid_kit`, Bilder `assets/items/first_aid_kit_64.png` und `_32.png` sind fertig (`tools/art/draw_items.py`), Eintrag in `GameState.ITEMS` kommt beim Bau (eigene Art, z. B. `kind = heal`, Titel „First Aid Kit“, `kind = food` passt nicht mehr). Medizinzeichen, kein religiöses Symbol, bewusst **nicht rot** (rotes Kreuz geschützt). Platzierung im Stadtschloss: wenige, bewusst versteckt.

**Beim Bau mit anpassen:** Architektur „Essen“ und Teil 4, Punkt 1 („Essen gibt ein Leben zurück“) werden durch diesen Abschnitt ersetzt; Texte in `castle.pot` und `de.po`;
Tests: reine Funktionen für den Stufenwechsel (`eat_step`: 0 → 1 → 2 → pappsatt, Essen in der Pappsatt-Phase abgelehnt), `speed_factor(stage)` (nie unter 1,0),
Timer-Abbau (2 → 1 → 0, Pappsatt → 0), Leben-Item nur bei fehlendem Leben, Smoke-Test grün.

### Getränke zählen halb (erledigt, 25.11.2026, Entscheidung von Ralf; siehe Architektur „Essen = Boost“)

**Problem:** „Du trinkst die Kräuterlimonade“ und dann „pappsatt“ passt nicht. **Entscheidung (Ralf):** ein gemeinsamer Boost-Balken, aber **Getränke geben nur die halbe Wirkung**, und
**Essen und Trinken haben getrennte Texte**.

1. **Eintrag:** Gegenstände mit `kind = "food"` bekommen das optionale Feld `"drink": true` (jetzt `cola_bottle` und `herb_lemonade`; die Energydrink-Dose bleibt Kuriosität). Optional ein Feld
   `"portion"` (Standard: Essen 2, Getränk 1), damit ein Energydrink später stärker wirken kann, ohne Code zu ändern.
2. **Zählung in halben Schritten:** Aus der Stufe wird ein Zähler `boost_points` (0 bis 6). Essen `+PORTION_FOOD := 2`, Getränk `+PORTION_DRINK := 1`. **Stufe = min(`boost_points` / 2, 2)** (ganzzahlig),
   also Stufe 1 ab 2 Punkten, Stufe 2 ab 4. **Voll (Stuffed) ab 6 Punkten** (drei Essen, sechs Getränke oder gemischt). Ein Happen oder Schluck, der über 6 hinausginge, macht ebenfalls voll.
   Tempo je Stufe bleibt `BOOST_SPEED_FACTORS`. Reine Funktionen anpassen: `eat_step(points, portion)` (gibt die neuen Punkte zurück, −1 wenn schon voll), `stage_of(points)`,
   `boost_decay(points)`: Zeit abgelaufen, dann **eine Stufe weniger = 2 Punkte weniger, nicht unter 0** (voll → 0, wie bisher).
   `boost_duration()` und `reset_boost()` wie bisher, nicht im Spielstand.
3. **Timer:** Jeder Happen oder Schluck füllt den Timer wie bisher voll (`BOOST_STAGE_TIME`); ein Getränk allein gibt trotzdem nur 1 Punkt (Stufe 0 bleibt 0 bei einem einzelnen Getränk, **erst zwei Getränke bringen Stufe 1**).
   Dafür **zeigt das HUD den Boost auch bei 1 Punkt** (Balken sichtbar, Pips noch keiner), damit der Spieler sieht, dass es etwas bewirkt hat.
4. **Texte getrennt** (`castle.pot`, `de.po`, in `item_pickup.gd` nach `drink` auswählen):
   - Voll durch Essen: „Whoa. I'm stuffed.“ / „Boah, jetzt bin ich aber verdammt satt.“ (wie bisher)
   - Voll durch ein Getränk: **„Whoa. I'm sloshing.“** / **„Boah, ich gluckere schon.“** (dazu `arnold_burp`, falls vorhanden; fehlt die Datei, bleibt es still)
   - Abgelehnt (schon voll), Essen: „Nope. Not another bite.“ / „Boah, nee, mehr geht echt nicht rein.“ (wie bisher)
   - Abgelehnt, Getränk: **„Nope. Not another drop.“** / **„Boah, nee, da passt kein Tropfen mehr rein.“**
   - HUD-Beschriftung neutral: **„Full“ / „Voll“** statt „Stuffed“ (passt zu Essen und Trinken); in der Doku und im Code darf „stuffed“ als interner Name bleiben.
5. **Tests:** `eat_step` mit Essen und Getränk (0 → 2 → 4 → voll, 0 → 1 → 2 → … 6 → voll, gemischt 2 + 1 + 1 + 2 = voll), `stage_of`, `boost_decay` (6 → 0, 5 → 3 → 1 → 0, 2 → 0), ein Getränk im vollen Zustand wird abgelehnt und bleibt liegen,
   Text-Auswahl nach `drink`, Smoke-Test grün. Danach Architektur „Essen = Boost“ und den Absatz „Boost (Essen)“ oben auf Punkte umschreiben.

## Kuh-Gag: eine liegende Kuh zum Ansprechen (erledigt, 22.11.2026, siehe Architektur „Kuh“)

Eine ruhig liegende, wiederkäuende Kuh als Gag für Höfe und Weiden. **Kein Gegner**, nicht tötbar. Arnold kann sie mit E ansprechen („Moo.“), sie antwortet nur
manchmal. Die Grafik ist fertig und liegt im Projekt (von Gemini erzeugt, von mir freigestellt und ausgerichtet): `assets/outdoor/props/cow_0.png` bis `cow_3.png` und
`cow_<n>_2x.png` (nativ 150×62, `_2x` 300×124, im Maßstab „Arnold = 96 px“ gezeichnet wie die anderen Außen-Props). Alle vier Bilder haben **dieselbe Leinwand**, nichts
verschieben. Die Kuh blickt nach **rechts**, Anker = Unterkante Mitte. Phase 0 = Grundbild (Maul zu), 1 = Maul leicht offen (Kauen), 2 = Ohr hochgeklappt, 3 = Schwanz zur Seite.
Gebaut wird **ohne Abhängigkeit** vom Boost-Essen, Audio oder dem Schlosshof. Beim ersten Godot-Start importiert Godot die Bilder (die `.import`-Dateien mit committen, Mipmaps an wie bei den Props).

**Teil 1: Kuh-Szene**

1. `scenes/cow.tscn` mit `scripts/cow.gd` (`Area2D`, Ursprung = Füße unten Mitte, **nicht** in der Gruppe `enemy`, kein Spielstand, keine Kollision mit der Welt, Arnold läuft davor,
   gleiches Vorbild wie `squirrel.gd`). Exporte: `facing` (1 = rechts, -1 = gespiegelt, Standard 1). Bilder `res://assets/outdoor/props/cow_%d_2x.png`, gezeichnet mit
   `DRAW_SCALE` 1/3 (wie `prop.gd`, Mipmaps an, Texturen einmal laden und cachen, **nie** zum ersten Mal in `_draw()` laden). Ergibt ca. 100×41 Spielpixel.
2. **Ruhe-Animation:** Kauen = Wechsel Phase 0 und 1 alle `CHEW_TIME` (ca. 0,35 s). Dazu in zufälligen Abständen (`TWITCH_MIN`/`TWITCH_MAX`, ca. 4 bis 9 s) kurz Phase 2 (Ohr)
   **oder** Phase 3 (Schwanz) für ca. 0,5 s, danach zurück zum Kauen. Zufall über einen eigenen `RandomNumberGenerator` (nicht `GameState.rng`, nichts im Spielstand).
   Beim Spiegeln (`facing = -1`) das Bild horizontal drehen, der Fußpunkt bleibt.
3. **Ansprechen (E, Aktion `interact`, wie beim Kamin: `Area2D` über die Breite der Kuh plus ca. 24 px Rand, `_player_inside`):** Arnold sagt `player.say(tr("Moo."))`.
   Die Antwort entscheidet die **reine Funktion** `moo_reply(roll: float) -> Dictionary` (testbar ohne Szene): `roll < 0.35` keine Antwort (die Kuh kaut weiter),
   `< 0.75` kurze Antwort `{"delay": 0.8..2.0 s, "text": "Moo."}`, sonst lange Antwort `{"delay": ..., "text": "Mooooo."}`. Die Antwort kommt **verzögert** als Sprechblase über dem Kopf der Kuh
   (kleines `Label` oder eine kleine Blase im selben Stil wie `player.say()`, wenn die Blase dort als wiederverwendbarer Baustein existiert, sonst klein selbst bauen, Schrift lesbar, verschwindet
   nach ca. 1,5 s). Mehrfach Drücken: `COOLDOWN` ca. 1,5 s zwischen zwei Gesprächen, damit nichts durcheinanderläuft. Ein Hinweis „E: …“ wie bei anderen Interaktionen nur, wenn die anderen auch einen zeigen (Text „Say moo“).
4. **Draufspringen ist harmlos:** Berührt Arnold sie von oben (`player.is_stomping(bottom_y)`, dieselbe großzügige Regel wie bei Gegnern, **ohne Abpraller**), passiert nichts außer einer
   Sprechblase der Kuh „Moo!“ (sofort), optional sagt Arnold „Sorry.“. Kein Leben weg, kein `player_hurt`, keine Münze. Seitlich berühren: nichts.
5. **Posthorn-Gag (Ralf 22.11.2026):** Bläst Arnold das Posthorn (`player.blow_posthorn()`) und eine Kuh ist im Raum (ein Raum = ein Bildschirm, „in Gegenwart“ heißt also: derselbe Raum), antwortet die Kuh
   **immer** mit der langen Antwort „Mooooo.“, ohne Zufall. Technisch: `cow.gd` trägt sich in die Gruppe `cow` ein (nicht `enemy`), `blow_posthorn()` ruft zusätzlich `heard_horn()` an allen Knoten dieser Gruppe auf.
   Die Kuh antwortet nach `HORN_REPLY_DELAY` (ca. 1,2 s, nach dem „Ta-ta-ta-taaa!“) mit der langen Sprechblase (länger sichtbar, ca. 2,5 s), spielt dabei kurz Phase 2 (Ohr) und ignoriert den `COOLDOWN`.
   Die Abklingzeit des Posthorns bleibt, die Kuh schreckt nicht zurück und läuft nicht weg. Reine Funktion `horn_reply() -> Dictionary` (immer lange Antwort), im Smoke-Test prüfen.
6. **Ton (später, wenn es den `AudioManager` gibt):** `cow_moo` (2 Varianten, Ralfs eigenes Muhen) bei der kurzen Antwort und beim Draufspringen, `cow_moo_long` bei der langen. In die SFX-Liste als Prio 3
   eintragen (Nachtrag-Tabelle). Bis dahin kein Ton, kein Fehler.
7. **Texte:** „Moo.“, „Mooooo.“, „Moo!“, „Sorry.“, „Say moo“ in `castle.pot` und `de.po` (Deutsch: „Muh.“, „Muuuuuh.“, „Muh!“, „Entschuldigung.“, „Muh sagen“).
8. **Generator:** Objektzeile `cow Name at=Spalte,Zeile facing=1` in `tools/room_builder.gd` (Szene `cow.tscn`, Knoten unter `Props`, wie `squirrel`), Format in `tools/rooms/README.md` ergänzen
   (`at` = Kachel, auf der die Füße stehen).

**Teil 2: Einbau**

- **Muster-Hof `test_courtyard`:** eine Kuh hineinsetzen (auf den Boden, nicht neben das Eichhörnchen und nicht an eine Wand, mindestens ca. 100 px Platz), zum Ausprobieren.
- **Schlosshof des Stadtschlosses `palace_courtyard`:** sobald der Raum gebaut wird (Abschnitt „Stadtschloss: Schlosshof“), dort **eine** Kuh, bevorzugt unter einem Baum (z. B. `plane_autumn`). Mehr als eine Kuh pro Gebäude
  ist nicht gewollt, sonst nutzt sich der Gag ab. Ist der Schlosshof noch nicht gebaut, bleibt es beim Muster-Hof und diese Zeile bleibt als Merker stehen.

**Tests (Smoke-Test, reine Funktionen und Szene):** Szene lädt mit allen vier Bildern; `moo_reply` für Stichproben (`0.0`, `0.34`, `0.35`, `0.74`, `0.75`, `0.99`): keine, kurze, lange Antwort, Verzögerung innerhalb der Grenzen;
Posthorn im selben Raum löst immer die lange Antwort aus; Draufspringen ändert Leben und Rüstung **nicht** und sendet kein `player_hurt`; die Kuh ist nicht in der Gruppe `enemy` (Posthorn und Gegnerlogik ignorieren sie); Generator baut eine `cow`-Zeile; `test_courtyard` lädt weiterhin.
Ein eigener Commit auf Englisch. Am Ende Ralf sagen, worauf er achten soll (Größe neben Arnold, wirkt das Kauen ruhig, Antwortverzögerung und Häufigkeit).

## Export: portable Windows-ZIP für Beta-Tests (erledigt, 25.11.2026, Entscheidung von Ralf 24.11.2026)

**Stand nach dem Bau:** `./tools/export.ps1` baut `build/CastlePlatformer-<Version>-windows-x64.zip` (exe ca. 171 MB, ZIP ca. 101 MB,
davon ca. 109 MB Engine). Geprüft: entpackt außerhalb des Projekts gestartet, keine Fehler im Log, Musik, Credits (also `credits.txt`),
Titelbild, Hauptmenü mit unscharfem Hintergrund und Version, deutsche Systemsprache, Speicherordner `%APPDATA%\CastlePlatformer` (seit 18.12.2026 `%APPDATA%\CastlesAndThings`, Ralf: die Teststände sind egal).
Abweichungen und Funde:
- `include_filter="*.txt, *.json"` (auch `assets/doors/doors.json` wird per `FileAccess` gelesen), `exclude_filter` zusätzlich `build/*`
  (sonst packt `*.txt` die Ausgabe des letzten Exports mit ein); das Skript legt außerdem `build/.gdignore` an.
- `file_version`/`product_version` müssen in Windows rein numerisch sein: `0.1.0-beta1` → `0.1.0.1`. Steht fest im Preset, das Skript
  prüft, dass es zur Version in `project.godot` passt, und bricht sonst mit einer Meldung ab. `-Version` ändert nur die Dateinamen.
- `THIRD-PARTY.txt` schreibt `tools/export_licenses.gd` aus der laufenden Engine (`Engine.get_license_text()`, `get_copyright_info()`,
  `get_license_info()`) plus `credits.txt`, damit nichts aus dem Gedächtnis stammt. `LICENSE` liegt als `LICENSE.txt` in der ZIP.
- Die Anleitung ist eine Vorlage `tools/export/README-PLAYER.txt` (`{GAME}`, `{VERSION}`, `{EXE}`), mit Ralfs Kontakt (eingetragen 04.12.2026).
- Der Fenstertitel zeigt `config/name` („Castles and Things“, siehe Nächste Schritte 18).


**Ziel:** Ein Befehl baut eine ZIP, die Ralf an ca. 3 Beta-Tester gibt. Entpacken, `.exe` starten, fertig: kein Installer, keine Registry, kein Godot nötig. Später
dieselbe ZIP als GitHub-Release. Es dürfen noch Platzhalter-Sounds drin sein (siehe `assets/audio/SOUNDS.md`), das ist ein Test, kein Release.

**Entscheidungen (Ralf):**
- **Eine einzige `.exe`** (`binary_format/embed_pck=true`), nicht `.exe` + `.pck`. Nur **Windows x86_64** zuerst (Linux später, Mac erst viel später, braucht ein Apple-Konto).
- **Kein Signieren** (kein Zertifikat). Stattdessen ein Hinweis in der README und in der Spieler-Anleitung (Teil 3): Windows kann beim ersten Start warnen
  („Der Computer wurde durch Windows geschützt“), dann *Weitere Informationen → Trotzdem ausführen*. Tipp dazu: ZIP vor dem Entpacken per Rechtsklick → Eigenschaften → *Zulassen*.
  Dazu die SHA256-Prüfsumme der ZIP.
- Der Spielname steht fest („Castles and Things“, siehe „Titel-Schriftzug als Overlay“). **Dateinamen der Ausgabe aus einer Variablen im Skript** (`$GameName`, künftig `CastlesAndThings`, siehe Nächste Schritte 18).

### Teil 1: Projekt vorbereiten
1. `export_presets.cfg` (liegt schon, Preset „Windows Desktop“): `binary_format/embed_pck=true`, `debug/export_console_wrapper=0` (keine zweite `*.console.exe`),
   `application/file_version` und `product_version` aus der Spielversion, `product_name` und `file_description` auf den Spielnamen, `company_name` leer, `copyright` „Ralf“.
   `export_filter` bleibt `all_resources`; `include_filter="*.txt"` (damit `assets/ui/credits.txt` im Export steckt, es wird per Dateizugriff geladen und ist keine Ressource);
   `exclude_filter="tests/*, tools/*, *.md"`. **Prüfen**, dass nichts Nötiges ausgeschlossen wird (Übersetzungen `translations/*.po` kommen als Ressourcen mit).
2. **Fester Ordnername für Spielstände:** in `project.godot` `application/config/use_custom_user_dir=true` und `application/config/custom_user_dir_name="CastlePlatformer"`
   (ein Name ohne Leerzeichen und Klammern, der auch bei der Umbenennung des Spiels **gleich bleibt**, sonst sind alle Spielstände weg). Vorhandene Entwicklungs-Spielstände
   im alten Ordner dürfen verloren gehen (Ralf hat das erlaubt); die Tests nutzen weiter einen Testspieler. Die README-Stelle zum Speicherort anpassen (`%APPDATA%\CastlePlatformer`).
3. **Spielversion:** `application/config/version="0.1.0-beta1"` in `project.godot`. Im Hauptmenü klein unten rechts anzeigen („v0.1.0-beta1“, halbtransparent), damit Tester die Version
   nennen können (aus `ProjectSettings` lesen, kein zweiter Wert im Code).
4. **Icon (liegt vor, 24.11.2026):** `assets/ui/icon.ico` (16 bis 256 px) und `assets/ui/icon.png` (256 px). Im Export-Preset `application/icon="res://assets/ui/icon.ico"`, in `project.godot` `application/config/icon="res://assets/ui/icon.png"`. Nicht selbst malen oder verändern.

### Teil 2: Exportskript `tools/export.ps1`
Aufruf: `./tools/export.ps1 [-Version 0.1.0-beta1] [-Godot "C:\Pfad\Godot_v4.7.2.exe"]` (Godot-Pfad sonst aus der Umgebungsvariablen `GODOT`, sonst `godot` im PATH, sonst mit klarer Meldung abbrechen).
1. Prüft, dass die **Export-Vorlagen** zur Editor-Version passen (`%APPDATA%\Godot\export_templates\<Version>.stable`). Fehlen sie, abbrechen und Ralf sagen, er soll sie im Editor über
   *Editor → Export-Vorlagen verwalten* laden (nicht selbst laden).
2. `godot --headless --path . --export-release "Windows Desktop" build/<GameName>-<Version>/<GameName>.exe`.
3. Legt daneben: `LICENSE` (MIT), `LICENSE-ASSETS.md`, `THIRD-PARTY.txt`, `README-PLAYER.txt` (siehe Teil 3).
4. `THIRD-PARTY.txt`: Hinweis „Made with the Godot Engine (MIT), © Juan Linietsky, Ariel Manzur and contributors“ samt dem Godot-Lizenztext (aus der Godot-Quelle holen, nicht aus dem Gedächtnis) und Verweis auf
   die weiteren Engine-Lizenzen (Godots `COPYRIGHT.txt` bzw. *Hilfe → Urheberrecht* im Editor); dazu die **Namensnennungen aus `credits.txt` und dem Lizenzlog** (CC-BY-Klänge, falls vorhanden; Suno; Gemini).
5. Zippt zu `build/<GameName>-<Version>-windows-x64.zip` (ein Ordner in der ZIP, nicht lose Dateien) und schreibt `build/<GameName>-<Version>-windows-x64.zip.sha256`.
   `build/` in `.gitignore`.
6. Gibt am Ende Dateigröße und SHA256 aus.

### Teil 3: Spieler-Anleitung `README-PLAYER.txt` (in der ZIP, Englisch und darunter Deutsch)
Kurz, locker, ohne Fachwörter:
- Entpacken, `<GameName>.exe` starten. Windows kann warnen (nicht signiert): *Weitere Informationen → Trotzdem ausführen*; die Quelle ist offen (GitHub-Link später).
- Steuerung (Tasten wie im Spiel, aus der README übernehmen, nicht erfinden), Hinweis auf Pause und Speichern.
- Wo die Spielstände liegen (`%APPDATA%\CastlePlatformer`) und dass man sie einfach löschen kann; Spielerprofile gibt es im Spiel.
- **Beta-Hinweis:** Das ist eine Testfassung, einige Geräusche sind Platzhalter (hässlich mit Absicht), Texte können sich ändern.
- **Feedback:** Version (steht im Hauptmenü), was man gemacht hat, was schiefging, bei Absturz die letzte Szene beschreiben. Wohin man schreibt, trägt Ralf selbst ein (`<contact>` als Platzhalter).

### Teil 4: Prüfung (Ablauf, nicht überspringen)
1. Skript laufen lassen, ZIP in einen **leeren Ordner außerhalb des Projekts** entpacken (am besten ohne Godot im PATH).
2. `<GameName>.exe --quit-after 300` (oder kurz starten): Spiel startet ohne Fehlermeldung. Danach kurz mit sichtbarem Fenster: Titelbild mit Schriftzug, Credits nach 30 s
   Leerlauf (zeigt, dass `credits.txt` im Export steckt), Musik spielt (zeigt, dass `ResourceLoader.list_directory` im Export die `.ogg`-Dateien findet), Sprachwahl Englisch und Deutsch,
   ein neuer Spieler, ein Raum, Speichern und Laden, Beenden. Spielstand liegt im festen Ordner.
3. Größe der `.exe` und der ZIP melden. Fehlt etwas im Export (typisch: Dateien, die nur per Pfad geladen werden), im Filter ergänzen und **hier festhalten**.
4. Smoke-Test und Unit-Tests laufen unverändert grün (Export berührt keinen Spielcode, bis auf Version und Ordnername).
5. Nichts veröffentlichen und nichts auf GitHub hochladen; die ZIP gibt Ralf selbst weiter.

**Nicht Teil dieses Auftrags:** Code-Signing, Installer, Linux/Mac-Export, GitHub-Release-Automatik, Auto-Update.

## Debug-Anzeige im Release (erledigt, 25.11.2026, siehe Architektur „Dev-Nummer“; Hinweis für `README-PLAYER.txt` kommt mit dem Export)

**Stand (geprüft):** `GameState.dev_mode()` ist `OS.is_debug_build()`: im Editor und im Smoke-Test an, im Export (Release) aus. Das ist so gewollt. Es steuert die Raumnummer unten links
(`hud.gd`, `_dev_label`), die Nummern auf der Karte (`map_view.gd`), das Gebäude „Test Rooms“ in der Gebäude-Wahl (`BUILDINGS[..].dev_only`) und `dev_only`-Türen.

**Wunsch von Ralf:** Auch in der exportierten Fassung soll man die Debug-Anzeige (Raumnummer usw.) **einschalten** können, damit Tester Fehler genauer melden können
(„Raum #14, `palace_cellar`“), ohne dass sie für alle sichtbar ist.

**Umsetzung:**
1. **Zwei Dinge trennen:** `dev_mode()` bleibt **nur** `OS.is_debug_build()` (Test-Gebäude, `dev_only`-Türen und alles, was Spielinhalt verändert, bleibt im Release weg).
   Neu `GameState.debug_overlay()`: `dev_mode() or debug_overlay_on`. Nur die **Anzeigen** (Raumnummer in `hud.gd`, Nummern in `map_view.gd`) fragen `debug_overlay()` ab.
   `debug_overlay_on` ist eine Laufzeit-Variable, **nicht gespeichert** (nach jedem Programmstart aus, im Debug-Build ohnehin an).
2. **Umschalten:** Aktion `debug_toggle` (in `input_setup.gd`), Taste **F3**, **2 Sekunden gedrückt halten** (ein versehentliches Tippen tut nichts). Beim Halten kein Zeichen, nach 2 s ein kurzer Hinweis
   („Debug on“ / „Debug off“, wie der Stumm-Hinweis), erst Loslassen und erneutes Halten schaltet zurück. Nicht Strg+D: **D bewegt Arnold nach rechts** (WASD), Arnold würde zwei Sekunden loslaufen.
   Funktioniert im Spiel, in der Pause und im Menü; auf Titelbild und Credits nicht nötig.
3. **Was die Anzeige zeigt** (klein, halbtransparent, unten links, wie bisher): Raumnummer und Raum-ID (`#14  palace_cellar`), dazu in einer zweiten Zeile die **Spielversion** (`ProjectSettings` `application/config/version`),
   die Arnold-Position (gerundet, Tilekoordinaten) und FPS. Nichts, was das Spielgefühl stört, keine Kollisionsboxen.
4. **Tests:** reine Funktion für die Halte-Logik (`debug_hold_step(delta)`: unter 2 s nichts, nach 2 s genau ein Umschalten, erst nach Loslassen wieder), `debug_overlay()` ohne und mit Schalter,
   Smoke-Test: im Release-Modus (Simulation: `dev_mode()` gefälscht auf false) ist die Anzeige aus und wird nach dem Schalten an. Dokumentation in der README (Abschnitt für Tester: „F3 zwei Sekunden halten“) und in `README-PLAYER.txt`.

## Klappstuhl-Rätsel: ein Stuhl, der an einer festen Stelle aufgestellt wird (erledigt, 25.11.2026, siehe Architektur „Klappstuhl“)

**Stand nach dem Bau:** Stuhl in der Abstellkammer (`palace_storeroom`, Boden rechts), Stellplatz `ReadingChair` in der Bibliothek
auf der rechten Holzplattform. Darüber ein Regalbrett genau 128 px höher, das bis ans Dach des Geheimraums reicht (Brett und Dach
zusammen sind die Bonus-Nische, vier Münzen; ohne Lücke, sonst fiel Arnold dazwischen hinunter). Entscheidung Ralf: Abstellkammer →
Bibliothek. Die Erreichbarkeit innerhalb eines Raums modelliert der Test nicht allgemein; er prüft die Höhe (Absatz über der Sprunghöhe,
nichts Niedrigeres im Umkreis von 160 px) und spielt den Sprung in der Bibliothek mit und ohne Stuhl nach.


**Idee:** Arnold findet einen zugeklappten Klappstuhl. An einer festen Stelle, wo er einen Absatz nicht erreicht, drückt er E, klappt den Stuhl auf und stellt ihn hin. Er steht dort
für immer. Auf dem Stuhl kommt Arnold auf die Ebene, die er sonst nicht erreicht. Ein kleines Rätsel, kein großes System.

**Entscheidungen (Ralf):** Fester Stellplatz (nicht frei platzierbar), einmalig und dauerhaft (der Stuhl kommt nicht wieder ins Inventar), **kein Sitzen** auf dem Stuhl (vielleicht später),
der Spieler merkt selbst „hier komme ich nicht hoch“, und **wenn der Stuhl im Gepäck ist, erscheint an der Stelle der Hinweis „Stuhl aufstellen“**. Es darf mehrere Stellplätze im Spiel geben,
aber jeder braucht einen **eigenen Stuhl** (nicht erneut aufheben).

**Bilder (liegen vor):** `assets/items/folding_chair_64.png`/`_32.png` (zugeklappt), `assets/props/folding_chair_open.png` (48×72) und `folding_chair_open_2x.png` (96×144, Füße = untere Mitte,
wird wie die übrigen Props mit halber Größe gezeichnet). Skripte `tools/art/draw_items.py` (Funktion `folding_chair`) und `tools/art/draw_folding_chair.py`. Nicht neu zeichnen.

**Technik (nach dem Werkzeug-Prinzip, siehe Architektur „Werkzeuge“):**
1. **Gegenstand** `folding_chair` in `GameState.ITEMS`: `kind = "tool"`, `consumed = true`; Titel „Folding Chair“, Text „Currently a stick. Potentially a chair.“, `fit`-Text „You unfold the chair. Somebody had to.“
   (Deutsch in `de.po`: „Klappstuhl“, „Im Moment ein Stock. Eventuell ein Stuhl.“, „Du klappst den Stuhl auf. Einer muss es ja tun.“; Artikel-Felder wie bei den anderen Gegenständen). Ralf liest die Texte gegen.
2. **Stellplatz** `scripts/chair_spot.gd` + `scenes/chair_spot.tscn` (Ursprung: Boden, Mitte des Stuhls; `@export var spot_width := 64`; id wie bei den anderen Stellen `<room_id>/<Name>`):
   - `Area2D` über die Breite plus ca. 24 px Rand; unsichtbar und ohne Wirkung, solange der Stuhl nicht im Inventar ist und nicht aufgestellt wurde.
   - Ist der Stuhl im Gepäck und Arnold im Bereich: Hinweis **„E: Stuhl aufstellen“** (`tr("E: Unfold chair")`, im Stil der anderen Hinweise, oder wenn die anderen keinen zeigen, ein kurzer Toast beim Betreten, einmal pro Betreten).
   - E: `GameState.use_item("folding_chair", place_id)` (Stuhl verlässt das Inventar, die Stelle steht in `fitted`), `fit`-Text als `player.say`, Sound `chair_unfold`, der Stuhl **erscheint** mit einem kleinen Auf-Effekt
     (Skalierung 0,6 → 1,0 in ca. 0,25 s mit leichtem Überschwingen, Füße bleiben am Boden). Keine neue Arnold-Pose nötig.
   - Beim Laden oder erneuten Betreten des Raums steht der Stuhl sofort da (aus `GameState.is_fitted(place_id)`), ohne Effekt und ohne Ton.
3. **Kollision:** `StaticBody2D` mit einer **One-Way-Plattform** (`one_way_collision = true`), Rechteck ca. 44 px breit, 4 px hoch, Oberkante **40 px über dem Boden** (Sitzfläche des Bildes, Füße = Ursprung).
   Von unten durchspringbar, oben steht Arnold. Kein Hindernis seitlich (Arnold läuft am Stuhl vorbei und kann sich nicht darin verfangen). Steht Arnold beim Aufstellen im Bereich, ist das kein Problem (One-Way).
4. **Höhe:** Arnolds Sprung ist ca. 108 px hoch (`JUMP_VELOCITY` −520, `GRAVITY` 1250), Sitzfläche 40 px: mit Stuhl reicht Arnold also ca. 145 px (Absprung auf der Sitzfläche). Der **Absatz**, den der Stuhl erreichbar
   macht, soll **ca. 120 bis 140 px** über dem Boden liegen (ohne Stuhl nicht erreichbar, mit Stuhl sicher erreichbar), und der Stuhl steht **unter dem Absatz oder davor**, so dass der Sprung vom Stuhl auf den Absatz machbar ist.
   Der Absatz darf keine Wand sein, die man auch ohne Stuhl irgendwie hochkommt, und es darf kein Leiter- oder Seilweg daneben geben.
5. **Raumbau:** `tools/build_rooms.gd` und die Rauminhalte kennen `chair_spot` als Instanz (wie Hebel, Kamin). Im Erreichbarkeitstest (Smoke-Test) gilt: Ein Absatz hinter einem Stellplatz zählt erst als erreichbar, wenn der Stuhl
   beschaffbar ist (der Stuhl selbst liegt **ohne** den Absatz erreichbar, sonst Fehler), und **ohne Stuhl nicht erreichbar** ist (Höhe über der Sprunghöhe, sonst Fehler, damit der Stuhl nicht überflüssig ist).
6. **Sound:** `chair_unfold` (Klacken, kurzes Scheppern) in `assets/audio/SOUNDS.md` (Liste der Soundeffekte) und als hässlicher Platzhalter über `tools/make_placeholder_sounds.gd`; Ralf ersetzt ihn später.

**Erster Einsatz im Stadtschloss (Vorschlag, Ralf nimmt ab):** Der Stuhl liegt irgendwo auffindbar und **nicht hinter dem Absatz** (z. B. im Gebäude abseits des Pflichtwegs), der Absatz führt in eine kleine **Bonus-Nische**
(Münzen oder eine Kuriosität, **kein Pflichtweg**, nie ein Schlüssel), damit niemand festhängt. Claude Code schlägt Raum und Stelle vor und fragt Ralf vor dem Bau (Raum, Höhe, Fundort), weil das den Raumplan berührt.

**Tests:** Hinweis nur mit Stuhl im Inventar, `use_item` verbraucht den Stuhl und merkt die Stelle, Speichern und Laden stellt den Stuhl wieder hin, die Plattform ist One-Way (von unten durch, von oben tragend),
Erreichbarkeit wie in Punkt 5, Smoke-Test grün. Danach den Raum einmal von Hand durchspielen.

**Nicht Teil dieses Auftrags:** Sitzen auf dem Stuhl, Stuhl wieder aufheben, frei platzierbare Stühle.

## Gebäude 2: Burgruine (`ruin`, Plan von Ralf und Claude, 05.12.2026; Aufträge 21 bis 24)

**Entscheidung Ralf (05.12.2026):** Das nächste Gebäude ist eine **Burgruine** mit **25 Räumen** (das Stadtschloss hat 13). Titel vorerst
generisch: `Castle Ruin` (Ralf hat noch keinen im Sinn, nicht selbst einen erfinden). Gebäude-id `ruin`, Raum-ids `ruin_<name>`
(wie `palace_<name>`), Skizzen in `tools/rooms/ruin/`, Startraum `ruin_breach`, Spawn `start`. Wie immer: **jedes Gebäude ist ein eigenes
Spiel**, keine Wege zwischen Gebäuden, Spielstände pro Gebäude, ein Schatz als Ziel (`treasure`).

**Die Idee:** Eine Ruine ist halb draußen, halb drinnen. Manche Räume haben kein Dach mehr (Himmel, Efeu, Vögel, `tone: outdoor`),
andere sind noch dicht (Keller, Kapelle, Verlies). Das gibt Abwechslung zum Stadtschloss. Der Einstieg ist trocken:
**„Das Tor ist zu, die Mauer nicht.“** Man kommt durch eine Mauerbresche hinein. Die Zugbrücke gehört zur Pflichtkette (siehe unten).

### Karte (`map_cell` = Spalte,Zeile; y = -1 ist ein Stockwerk höher; Außenräume sind von der Licht-Regel ausgenommen)

```
        x=-1          x=0         x=1          x=2           x=3          x=4          x=5           x=6
y=-2                                                         Bergfried-
                                                             oben                                    Schlafgemach
y=-1    Wachstube                              Wehrgang      Bergfried-   Kapelle      Archiv        Treppenturm
                                                             unten
y= 0    Vorplatz      Bresche     Äußerer Hof  Torhaus       Brunnenhof   Ruinenhalle  Rittersaal    Rüstkammer
                      (START)
y= 1                              Kräutergarten Brunnenschacht Weinkeller  Vorratskeller Zellengang
y= 2                                           Höhle         Geheimgang   Schatzkammer Verlies
```

| Nr | Raum-id | Titel (EN) | `map_cell` | Ton |
|---|---|---|---|---|
| 01 | `ruin_breach` | Breach in the Wall | 0,0 | outdoor (START) |
| 02 | `ruin_forecourt` | Gate Forecourt | -1,0 | outdoor (Graben, Zugbrücke) |
| 03 | `ruin_outer_yard` | Outer Yard | 1,0 | outdoor (Brunnen, **die Kuh**) |
| 04 | `ruin_herb_garden` | Herb Garden | 1,1 | outdoor (Lindwurm-Statue als Deko) |
| 05 | `ruin_wall_walk` | Wall Walk | 2,-1 | outdoor (Zinnen) |
| 06 | `ruin_fountain_yard` | Fountain Yard | 3,0 | outdoor (Wasserspeier als Deko) |
| 07 | `ruin_gatehouse` | Gatehouse | 2,0 | mid |
| 08 | `ruin_guardroom` | Guardroom | -1,-1 | light |
| 09 | `ruin_roofless_hall` | Roofless Hall | 4,0 | outdoor (ohne Dach) |
| 10 | `ruin_great_hall` | Great Hall | 5,0 | mid |
| 11 | `ruin_chapel` | Chapel | 4,-1 | light |
| 12 | `ruin_archive` | Archive | 5,-1 | light |
| 13 | `ruin_armory` | Armory | 6,0 | mid |
| 14 | `ruin_bedchamber` | Lord's Bedchamber | 6,-2 | light |
| 15 | `ruin_stair_tower` | Stair Tower | 6,-1 | light |
| 16 | `ruin_keep_lower` | Keep, Ground Floor | 3,-1 | light |
| 17 | `ruin_keep_upper` | Keep, Upper Floor | 3,-2 | light |
| 18 | `ruin_storage_cellar` | Storage Cellar | 4,1 | dark |
| 19 | `ruin_wine_cellar` | Wine Cellar | 3,1 | dark |
| 20 | `ruin_cell_corridor` | Cell Corridor | 5,1 | dark |
| 21 | `ruin_dungeon` | Dungeon | 5,2 | dark |
| 22 | `ruin_well_shaft` | Well Shaft | 2,1 | dark (Leiter, Wasser) |
| 23 | `ruin_secret_passage` | Secret Passage | 3,2 | dark |
| 24 | `ruin_cave` | Cave | 2,2 | dark, `dark: true` (Spinnen) |
| 25 | `ruin_treasury` | Treasury | 4,2 | dark (Schatz, **Ziel**) |

Die `map_cell`-Werte sind ein Vorschlag, die Karte darf Bro beim Bauen anpassen, solange kein Feld doppelt belegt ist und keine
Verbindungslinie über ein fremdes Feld läuft. Die Titel sind Arbeitstitel (Ralf liest gegen, Deutsch in `de.po`).

### Verbindungen (T = Tür, S↑/S↓ = Treppe zwischen den Räumen, L = Leiter)

| Von | Nach | Art | Schloss |
|---|---|---|---|
| Bresche | Vorplatz | T | offen |
| Bresche | Äußerer Hof | T | offen |
| Vorplatz | Wachstube | S↑ (**hinter dem Graben**) | offen, aber nur über die Zugbrücke erreichbar |
| Äußerer Hof | Torhaus | T | offen |
| Äußerer Hof | Kräutergarten | S↓ | offen |
| Torhaus | Brunnenhof | T | offen |
| Torhaus | Wehrgang | S↑ | offen |
| Brunnenhof | Ruinenhalle | T | **gelb** |
| Brunnenhof | Bergfried unten | S↑ | offen |
| Bergfried unten | Bergfried oben | S↑ | offen (Sackgasse, Belohnungsraum) |
| Ruinenhalle | Rittersaal | T | offen |
| Ruinenhalle | Kapelle | S↑ | offen |
| Ruinenhalle | Vorratskeller | S↓ | offen |
| Kapelle | Archiv | T | offen |
| Rittersaal | Archiv | S↑ | offen |
| Rittersaal | Rüstkammer | T | **blau** |
| Archiv | Treppenturm | T | offen |
| Treppenturm | Schlafgemach | S↑ | **grün** |
| Vorratskeller | Weinkeller | T | **grün** (sonst ließe sich die Kette blau → rot → grün über den Keller umgehen, Ralf 05.12.2026) |
| Vorratskeller | Zellengang | T | **rot** |
| Zellengang | Verlies | S↓ | offen |
| Weinkeller | Brunnenschacht | T | offen |
| Brunnenschacht | Höhle | L (nach unten, Wasser daneben) | offen |
| Höhle | Geheimgang | **Geheimwand** (Tür in einer Nische hinter der `SecretWall`) | verborgen |
| Geheimgang | Schatzkammer | T auf einem Absatz (**Wippe**, Auftrag 23) | Wippe |

**Wichtig (Umgehungen):** Die Rüstkammer hat **nur** die blaue Tür zum Rittersaal und keine zweite Verbindung (auch nicht vom Treppenturm darüber), die Kapelle
nicht zum Bergfried, der Brunnenhof nicht zum Weinkeller. Sonst ließe sich ein Schloss umgehen. Der Erreichbarkeitstest muss das bestätigen.

### Pflichtkette (muss der Erreichbarkeitstest bestätigen, siehe „Prüfung für alle Aufträge“ unten)

1. **Ohne Schlüssel:** Bresche → Äußerer Hof → Torhaus (**Hebel** `Lever`, zieht die Zugbrücke im Vorplatz herunter) → Wehrgang mit dem **gelben Schlüssel**.
2. **Gelb** öffnet die Ruinenhalle (Brunnenhof). Von dort Kapelle (**blauer Schlüssel**) → **Blau** öffnet die Rüstkammer (**roter Schlüssel**).
3. **Rot** öffnet den Zellengang (Vorratskeller) → Verlies (**grüner Schlüssel**). **Grün** öffnet das Schlafgemach (Treppenturm), dort liegt die **Laterne**.
4. **Grün** öffnet auch den Weinkeller (Vorratskeller). Mit der **Laterne** durch die dunkle Höhle (Weinkeller → Brunnenschacht → Höhle), **Geheimwand** → Geheimgang → **Wippe**.
5. Die **Wippe** braucht den **Medizinball** (`medicine_ball`). Er liegt in der **Wachstube**, die man nur über die heruntergelassene Zugbrücke erreicht
   (daher die Kette Hebel → Brücke → Wachstube → Ball → Wippe). Danach Schatzkammer, Schatz, Ziel.

Weichen für Sackgassen-Sicherheit (alle im Test prüfen): kein Schlüssel hinter seiner eigenen Tür; der Hebel ist ohne Brücke erreichbar; der
Medizinball liegt nicht hinter der Wippe; der Klappstuhl liegt nicht hinter seinem Stellplatz; ein **Geheimgang ist nie die einzige Verbindung zu einem Schlüssel**
(der Geheimgang führt hier nur zum Ziel, nicht zu einem Schlüssel). Die Laterne ist **keine** Pflicht im Sinn des Tests (die Höhle ist auch ohne Laterne begehbar, nur schwer
zu sehen), aber so eingeplant.

### Inhalt der Räume (Anhaltspunkte, nicht in Stein gemeißelt; Gegnerdichte und Münzen wie im Stadtschloss)

- **Bresche:** Start. Ruhig, kaum Gegner, ein, zwei Münzen, ein Läufer. Beim ersten Betreten (falls es dafür einen Einmal-Spruch gibt, sonst weglassen): Arnold sagt „The gate is closed. The wall isn't.“
- **Vorplatz:** Graben (Wasser, **Gefahr** `water`) mit der **Zugbrücke** (`drawbridge`, `lever="ruin_gatehouse/Lever"`). Das Ufer von der Bresche aus ist die Ankunft, die Treppe zur Wachstube liegt auf dem anderen Ufer.
  Hochgeklappt ist die Brücke nur Deko (siehe Architektur „Zugbrücke“), man sieht also von der Bresche, was dahinter liegt.
- **Äußerer Hof:** Brunnen (Prop `well`), **die Kuh** (eine pro Gebäude), zwei, drei Holzplattformen, Läufer.
- **Kräutergarten:** Sackgasse mit **Lindwurm-Statue** (Deko, **Grafik kommt von Ralf und Claude in der Web-App**, bis dahin weglassen), dem **Klappstuhl** (Gegenstand, liegt hier) und etwas Boost-Essen.
- **Wehrgang:** Zinnen, Flieger (Motten, evtl. die Hornisse), der **gelbe Schlüssel** am Ende.
- **Brunnenhof:** Innenhof, Wasserspeier (Deko, Grafik später), Verteiler zu Ruinenhalle (gelb) und Bergfried.
- **Torhaus:** der **Hebel** (`Lever`, nicht `one_way`, damit man die Brücke auch wieder hochziehen kann; das ist harmlos), enger Durchgang, Gitter als Optik.
- **Wachstube:** der **Medizinball**, der **Stellplatz für den Klappstuhl** (`chair_spot`, führt in eine kleine Bonus-Nische mit Münzen, **kein Pflichtweg**, nie ein Schlüssel), Boost-Essen.
- **Ruinenhalle:** ohne Dach, Efeu, Flieger, Verteiler (Rittersaal, Kapelle, Keller).
- **Rittersaal:** großer Saal, Läufer, zwei Ebenen; ein Kamin-Gag (gebaut) ist möglich, nur wenn es passt, sonst weglassen.
- **Kapelle:** der **blaue Schlüssel** auf einer Empore (Seil oder Leiter), eine Spinne, stimmungsvoll.
- **Archiv:** Regale, **Kuriosität mit Hinweis** auf die Geheimwand in der Höhle (z. B. ein Zettel „Stones that echo hide something“ in Arnolds Ton), ruhiger Raum.
- **Rüstkammer:** der **rote Schlüssel**, **Ritterrüstung in der Ecke** (Deko, `assets/outdoor/props/armor_stand` gibt es schon), Läufer.
- **Treppenturm:** Verteiler nach oben, Seil, Flieger.
- **Schlafgemach:** die **Laterne**, ein Bett (Deko, falls Grafik), Ruhe.
- **Bergfried unten / oben:** Belohnungsraum ohne Pflichtweg: Münzen, Boost-Essen, evtl. ein **Erste-Hilfe-Täschchen** (Bro prüft, welche Aufnahmen es gibt). Oben eine Aussicht (Außenhimmel).
- **Vorratskeller:** Fässer, ein, zwei Spinnen. **Weinkeller:** Getränke (zählen halb), Gefahr ein Wasserloch.
- **Zellengang:** Gitter (Optik oder eine Sperre mit Hebel, falls es sich ergibt), Läufer. **Verlies:** der **grüne Schlüssel**, Witwe.
- **Brunnenschacht:** lange Leiter nach unten, Wasser daneben (**Gefahr**), keine Gegner.
- **Höhle:** `dark: true`, **Höhlenspinnen**, die **Geheimwand** an der Ostseite (verrät sich nicht).
- **Geheimgang:** kurz, die **Wippe** und der Absatz mit der Tür zur Schatzkammer.
- **Schatzkammer:** der Schatz (`treasure`), Münzen, Ruhe.

**Regel für Stürze:** Fällt Arnold in eine Fallgrube, landet er **nicht** in einem Keller (wie bei allen Gebäuden). Wasser und Gruben sind „düsteres Nichts“ am unteren Rand.
**Keine Kürbislaterne** in diesem Gebäude (spart Aufwand, Idee bleibt in „Ideen für später“).

### Stufen (drei Aufträge plus Wippe, damit Ralf dazwischen spielen und umplanen kann)

- **Auftrag 21: Außen und Torhaus (8 Räume):** `ruin_breach`, `ruin_forecourt`, `ruin_outer_yard`, `ruin_herb_garden`, `ruin_wall_walk`, `ruin_fountain_yard`, `ruin_gatehouse`, `ruin_guardroom`.
- **Auftrag 22: Hauptburg (9 Räume):** `ruin_roofless_hall`, `ruin_great_hall`, `ruin_chapel`, `ruin_archive`, `ruin_armory`, `ruin_bedchamber`, `ruin_stair_tower`, `ruin_keep_lower`, `ruin_keep_upper`.
- **Auftrag 23: Wippe und Medizinball** (kleiner eigener Auftrag, neuer Baustein, siehe unten), vor der Unterwelt.
- **Auftrag 24: Unterwelt (8 Räume) und Abschluss:** `ruin_storage_cellar`, `ruin_wine_cellar`, `ruin_cell_corridor`, `ruin_dungeon`, `ruin_well_shaft`, `ruin_secret_passage`, `ruin_cave`, `ruin_treasury`.

### Prüfung für alle Aufträge der Burgruine

1. **Erreichbarkeitstest** (der Breitensuche-Test im Smoke-Test, siehe „Raumgenerator und Stadtschloss“) auf `ruin` ausdehnen: Schatz erreichbar; kein Schlüssel hinter seiner eigenen Farbe;
   **Hebel in einem anderen Raum** (Zugbrücke im Vorplatz) zählt als Bedingung für die Wachstube; Medizinball erst nach der Brücke; Wippe braucht den Ball;
   Umgehungen aus „Wichtig (Umgehungen)“ ausgeschlossen. Solange ein Teil des Gebäudes noch fehlt (Aufträge 21 und 22), prüft der Test nur, was schon da ist. Türen und Treppen zu noch nicht gebauten Räumen werden erst mit dem Zielraum eingebaut (Entscheidung 05.12.2026), so braucht der Test keine Warnungen.
2. Jeder Raum lädt und passt auf den Bildschirm, jede Tür, Treppe und Leiter zeigt auf einen existierenden Raum und Spawn, Gegner-Plätze haben `MIN_ENEMY_DISTANCE`, **Spawns über festem Boden**.
3. **`map_cell`** überall gesetzt, kein Feld doppelt, keine Linie über ein fremdes Feld. Innenräume nach der Regel y < 0 hell, y = 0 mittel, y > 0 dunkel, Außenräume `tone: outdoor`.
4. **Gebäude-Eintrag:** `GameState.BUILDINGS["ruin"]` (`title` `Castle Ruin`, `start_room` `ruin_breach`, `start_spawn` `start`) kommt mit Auftrag 21, **bleibt aber im Menü nur in Debug-Builds sichtbar** (wie das Gebäude `test`; Bro prüft, wie das
   dort gelöst ist, und nimmt denselben Mechanismus), bis der Schatz in Auftrag 24 existiert. Mit Auftrag 24 fällt die Einschränkung weg, dann steht die Burgruine für Spieler im Menü. Raumzahl im Menü und Titel in `castle.pot` und `de.po` („Castle Ruin“ / „Burgruine“).
5. **Nicht bei jedem Auftrag erneut:** Lizenzen für neue Bilder (nur wenn neue Dateien dazukommen), Texte (alle neuen sichtbaren Texte englisch im Code mit `tr()`, dazu `castle.pot` und `de.po`), **Sounds** (neue Ereignisse in `assets/audio/SOUNDS.md`, siehe Wippe), Screenshot einzelner Räume für Ralf.
6. Zum Schluss jedes Auftrags sagt Claude Code Ralf, worauf er beim Spielen achten soll (Wege, Sprungweiten, Gegnerdichte, ob ein Raum zu leer oder zu voll ist). Das Spielgefühl entscheidet Ralf, nicht der Test.

### Auftrag 21: Burgruine, Teil 1: Außen und Torhaus (8 Räume)

1. **Skizzen** `tools/rooms/ruin/<raum>.txt` für die acht Räume aus „Stufen“ (Ton, `map_cell`, Nummer 01 bis 08 wie in der Tabelle, Syntax und Objektzeilen wie in `tools/rooms/town_palace/`; Außenräume wie `palace_courtyard`: Pflaster `%`, `prop`-Zeilen für Gras, Brunnen, Büsche).
   Bei den **Außenräumen** auf Abwechslung achten (andere Höhen, Plattformen, Bäume, Zinnen), nicht achtmal derselbe Hof. Raumgrößen und Sprungweiten wie im Stadtschloss (Arnolds Sprung ca. 108 px hoch).
2. **Mechanik:** Hebel `Lever` im Torhaus, **Zugbrücke** `Drawbridge` im Vorplatz mit `lever="ruin_gatehouse/Lever"` (Hebel in einem anderen Raum, siehe Architektur „Hebel“; **nicht** `one_way`). Wasser (`water`) unter der Brücke als Graben. Gelber Schlüssel im Wehrgang.
   Medizinball (`medicine_ball`, noch ohne Funktion, Gegenstand siehe Auftrag 23) und `chair_spot` in der Wachstube, Klappstuhl (`folding_chair`) im Kräutergarten. **Das Gegenstandsbild und die Funktion des Medizinballs kommen in Auftrag 23**: bis dahin den Ball **weglassen** (nicht als Platzhalter einbauen) und die Stelle im Plan notieren.
3. **Gegner und Münzen** wie im Stadtschloss (Läufer, Flieger, vereinzelt Spinne), die Kuh im Äußeren Hof, **keine Gegner im Startraum** außer einem harmlosen Läufer weit vom Spawn.
4. **Deko:** Die **Wasserspeier-Bilder liegen vor** (`assets/props/water_spout_*`, siehe „Ideen für später“); ein Speier im Brunnenhof (der Bartmann) ist erlaubt, wenn Bro das Wasser einfach animieren kann (sonst später). Die **Lindwurm-Statue** bekommt **später** ihr Bild (Gemini, Prompt in `tools/art/gemini_prompts_lindwurm.md`); der Raum funktioniert auch ohne. Vorhandene Props (Brunnen, Baum, Busch, Gras, Holzstapel, Rüstung) verwenden.
5. **Gebäude-Eintrag** und Menü-Sichtbarkeit wie in „Prüfung“ Punkt 4, Raumzahl im Menü (zunächst 8), Karte und Speichern (pro Gebäude) wie gehabt.
6. Smoke-Test und Unit-Tests grün, Raum-Screenshots (Bresche, Vorplatz mit hochgeklappter und heruntergelassener Brücke, Torhaus mit Hebel, Wehrgang) für Ralf. Ein eigener Commit auf Englisch.

### Auftrag 22: Burgruine, Teil 2: Hauptburg (9 Räume)

1. **Skizzen** für die neun Räume aus „Stufen“, Nummern 09 bis 17. Ruinenhalle als **Außenraum ohne Dach** (Efeu, Himmel), Bergfried oben mit Aussicht (Außenhimmel), die anderen Innenräume je nach Stockwerk.
2. **Schlüsselkette:** blauer Schlüssel in der Kapelle (Empore), roter in der Rüstkammer (blaue Tür), die grüne Tür im Treppenturm (**der grüne Schlüssel kommt erst in Auftrag 24**, die Tür bleibt bis dahin verschlossen; der Test duldet das, siehe „Prüfung“ Punkt 1), Laterne im Schlafgemach (Gegenstand `lantern` gibt es).
   Die rote Tür steht im Vorratskeller (Auftrag 24): bis dahin liegt der rote Schlüssel schon in der Rüstkammer, der Test warnt nur.
3. **Deko:** Ritterrüstung in der Ecke der Rüstkammer (Prop `armor_stand` gibt es), Archiv mit Hinweis-Kuriosität (Text im Ton der anderen Kuriositäten, Englisch und Deutsch, Ralf liest gegen).
4. Gegner wie gehabt, die Spinnen in der Kapelle, Flieger in der Ruinenhalle. Der Bergfried (16, 17) ist ein **Belohnungsraum**: Münzen, Boost-Essen, ein Erste-Hilfe-Täschchen; **kein Schlüssel, kein Pflichtweg**.
5. Brunnenhof und Torhaus aus Auftrag 21 bekommen ihre Türen (Brunnenhof → Ruinenhalle gelb, Brunnenhof → Bergfried unten), alles andere unverändert.
6. Karte, Test, Screenshots einzelner Räume (Ruinenhalle, Kapelle, Rüstkammer) für Ralf, ein eigener Commit auf Englisch.

### Auftrag 23: Wippe und Medizinball (neuer Baustein, nach dem Klappstuhl-Muster)

**Zweck:** Der Weg vom Geheimgang zur Schatzkammer führt über einen Absatz, den man nur mit der **Wippe** erreicht. Ein **Medizinball** (schwerer Gegenstand, siehe „Ideen für später“) wird auf die Wippe gelegt, und das Brett geht auf die Absatzhöhe.
Das ist der **einzige Pflichtweg**, der über ein solches Rätsel führt; es bleibt bei **einem Ball**, keinem Gewichtsrätsel mit mehreren.

**Vorgehen:** Bro **schlägt Ralf die Lösung vor, bevor er baut** (wie beim Klappstuhl). **Vorschlag (Ralf 05.12.2026: das Brett liegt auf einem Fass, das Fass ist der Drehpunkt):** Die Wippe ist ein Brett auf einem Fass. Ist der Ball im Inventar und Arnold im Bereich, erscheint der Hinweis „E: Ball ablegen“ (`tr("E: Place medicine ball")`);
bei E rollt der Ball auf die tiefe Seite, das Brett kippt in ca. 0,8 s in eine **Rampe zur Absatz-Tür** (es gibt die Rampen-Mechanik, siehe „Treppen im Raum und kurze Leitern“) und bleibt dort für immer. Der Ball bleibt als Gewicht sichtbar auf dem Brett und ist **kein** Inventar mehr.
Alternative zur Prüfung: das Brett als One-Way-Plattform wie der Klappstuhl, die auf die Absatzhöhe fährt. Ralf entscheidet.

**Technik (nach dem Werkzeug-Prinzip, wie `chair_spot`):**
1. **Gegenstand** `medicine_ball` in `GameState.ITEMS`: `kind = "tool"`, `consumed = true`; Titel „Medicine Ball“, Text „Gym class flashback. Smells like it.“ (Ralf 05.12.2026; Deutsch in `de.po` sinngemäß, Ralf liest gegen). Aussehen: der hässliche braune Turnhallen-Medizinball, mattes fleckiges Braun, abgewetzt, grobe Nähte, eine Delle, `fit`-Text („You roll the ball onto the plank. Physics does the rest.“, Entwurf), Deutsch in `de.po` („Medizinball“, …).
   **Ein Hinweis zum Tragen:** der Ball verlangsamt Arnold **nicht** (die Idee steht in „Ideen für später“ als offen; hier bewusst weggelassen, damit nichts an der Steuerung hängt).
2. **Stellplatz** `scripts/seesaw.gd` + `scenes/seesaw.tscn` (Ursprung: Boden unter dem Drehpunkt, `@export var spot_width`; id `<room_id>/<Name>` wie bei den anderen Stellen); Zustand in `GameState.fitted` (wie `chair_spot`).
   Beim Laden oder erneuten Betreten steht die Wippe sofort im Endzustand, ohne Effekt und ohne Ton.
3. **Bilder:** `assets/items/medicine_ball_64.png`/`_32.png` (Gegenstand) und die Wippe (Brett, Drehpunkt, in Grundstellung und gekippt) kommen von **Ralf und Claude in der Web-App** (Stil wie die übrigen Props). Bis dahin ein Platzhalter aus Rechtecken, damit der Test läuft.
4. **Absatzhöhe:** wie beim Klappstuhl: der Absatz liegt **über der Sprunghöhe** (ca. 120 bis 140 px über dem Boden), sonst wäre die Wippe überflüssig. Im Erreichbarkeitstest gilt: der Absatz ist erst mit der Wippe erreichbar, der Ball liegt **ohne** die Wippe erreichbar.
5. **Sound:** `seesaw_tip` (Holzknarren, dumpfer Aufprall) in `assets/audio/SOUNDS.md` (Liste der Soundeffekte) und Platzhalter über `tools/make_placeholder_sounds.gd`; Ralf ersetzt ihn später.
6. **Tests:** Hinweis nur mit Ball im Inventar, `use_item` verbraucht den Ball und merkt die Stelle, Speichern und Laden stellt die Wippe in den Endzustand, Absatz wie in Punkt 4, Smoke-Test grün. Ralf spielt die Stelle einmal von Hand durch.
7. Ein eigener Commit auf Englisch. **Nicht Teil dieses Auftrags:** zweiter Ball, Gewicht beim Tragen, Wippe, die sich wieder bewegt.

### Auftrag 24: Burgruine, Teil 3: Unterwelt und Abschluss (8 Räume)

1. **Skizzen** für die acht Räume (Nummern 18 bis 25): Vorratskeller, Weinkeller, Zellengang, Verlies, Brunnenschacht, Geheimgang, Höhle, Schatzkammer.
2. **Schlüsselkette schließen:** rote Tür (Zellengang) und grüne Tür (Weinkeller) im Vorratskeller (Schlüssel liegt schon in der Rüstkammer), grüner Schlüssel im Verlies (öffnet die grüne Tür im Treppenturm aus Auftrag 22), Laterne im Schlafgemach (liegt dort schon).
3. **Höhle:** `dark: true`, Höhlenspinnen, die **Geheimwand** an der Ostseite (`SecretWall`, zeichnet mit der Stein-Kachel, verrät sich nicht), dahinter die Tür zum Geheimgang. Ohne Laterne ist die Höhle begehbar, nur schwer zu sehen; **die Geheimwand steht so, dass man sie ohne Laterne nicht übersieht, aber auch nicht aus Versehen öffnet**.
4. **Brunnenschacht:** Leiter nach unten (`exit_down_room`) mit **Wasser** daneben (**Gefahr**, kein Fall in einen Keller). **Geheimgang:** die **Wippe** aus Auftrag 23 vor dem Absatz mit der Tür zur Schatzkammer.
5. **Schatzkammer:** der Schatz (`treasure`, Ziel des Gebäudes, mit Endansicht „You cleared Castle Ruin“ wie im Stadtschloss), Münzen.
6. **Gebäude freigeben:** Die Einschränkung auf Debug-Builds für `ruin` entfällt jetzt (siehe „Prüfung“ Punkt 4); Raumzahl im Menü auf 25.
7. **Erreichbarkeitstest** im vollen Umfang (alle Punkte aus „Prüfung“), Warnungen aus den Aufträgen 21 und 22 verschwinden. Ralf spielt das Gebäude einmal komplett durch (Bro sagt ihm den schnellsten Weg über die Pflichtkette und welche Räume Bonus sind).
8. Ein eigener Commit auf Englisch. Danach: **Playtest** durch Ralf, dann Feinschliff (Münzen, Gegnerdichte, Texte), erst dann denkt man an ein Gebäude 3 (`fortress`, 50+ Räume).

## Gebäude 3: Schule (`school`, Plan von Ralf und Claude, 11.12.2026; Aufträge 36 bis 41)

**Entscheidung Ralf (11.12.2026):** Das dritte Gebäude ist die **Schule, die gerade saniert wird** (Idee in „Ideen für weitere Gebäude“, jetzt freigegeben) mit **30 Räumen**, davon **zwei ganz dunkle** (`dark: true`). Titel vorerst
generisch: `Old School` (Arbeitstitel, Ralf hat keinen im Sinn, nicht selbst einen erfinden). Gebäude-id `school`, Raum-ids `school_<name>`, Skizzen in `tools/rooms/school/`, Startraum `school_forecourt`,
Spawn `start`, ein Ziel (`treasure`, hier die **Schulglocke** auf dem Dach). Wie immer: eigenes Spiel, keine Wege zu anderen Gebäuden, Spielstand pro Gebäude.

**Die Idee:** Die Schule ist **dreigeteilt, und man sieht es**: **renoviert** (weißer Putz, frisches Linoleum, Glastüren, Whiteboard), **alt** (Holzboden, Kreidetafel, Garderobe, grünes Linoleum-Gefühl) und **Rohbau** (Backstein und Beton, Plastikplanen, Gerüst, Baustellenlicht).
Dazu Außenräume (Vorplatz, Pausenhof, Baustelle, Schulgarten, Gerüst, Dach) und ein Keller mit Technik und Archiv. Der Einstieg ist trocken wie bei der Burgruine: **„Das Portal ist zu, der Bauzaun nicht.“** Man startet draußen und kommt
über das **Gerüst** ins Haus. Die Turnhalle ist von außen ein markantes Gebäude (braunes Fassadenband, weiße Paneele, abends leuchtende Riffelwand), der **Medizinball aus der Burgruine kommt dort heim**.

**Außentüren (Regel, einmal bauen):** Haupteingang (Vorplatz ↔ Foyer) ist **von außen zu, von innen offen** (Abkürzung, wenn man drin ist). Die blaue Hintertür im Schulgarten ist nur **Deko** (Bro prüft, ob als Prop oder als Tür ohne Ziel; sonst weglassen). Der Test behandelt den Haupteingang als **Einbahntür von innen nach außen**.

### Stile (Aussehen, nicht der Ton: Der Ton folgt weiter der Licht-Regel y < 0 hell, y = 0 mittel, y > 0 dunkel; Außenräume `tone: outdoor`)

Texturen liegen unter `assets/tiles/src/` (`school_<material>_<light|mid|dark>.png`, 640×448, nahtlos). Jeder Raum bekommt `theme: school` und eine Variante `look:` (gebaut mit Auftrag 36, siehe Architektur „Raumthemen“; Ids: neu = `new`, alt = `old`, roh = `shell`, keller = `cellar`, sanitaer = `sanitary`, halle = `gym`, aussen = `outside`/`yard`/`site`):

| Stil | Wand | Boden | Besonderes |
|---|---|---|---|
| `neu` (renoviert) | `school_plaster` | `school_linoleum` | Decke `school_ceiling`, Glastüren, sauber |
| `alt` | `school_plaster` | `school_wood` | Kreidetafel (`school_blackboard`), Garderobe, Holzbänke |
| `roh` (Rohbau) | `school_waschbeton` oder `school_brick` | `school_yardconcrete` | Planen (`school_tarp`), Gerüststangen, Baustellenlicht |
| `keller` | `school_brick` | `school_yardconcrete` | dunkel, Rohre, flackerndes Neonlicht |
| `sanitaer` | `school_wc_tiles` / `school_white_tiles` | `school_wc_tiles` | Kabinen als Plattformen |
| `halle` | `school_gym_panel` (außen), innen `school_plaster` mit Fensterband `school_gym_glow` | `school_wood` | Turnhalle, Geräteraum, Aula |
| `aussen` | Fassaden: `school_brick`, `school_waschbeton`, Halle: `school_gym_fascia` und `school_gym_panel` | Vorplatz `school_hex_pavers`, Pausenhof `school_asphalt` und `school_woodchips`, Baustellenhof `school_yardconcrete` | Gras, Büsche, Bauzaun |

### Karte (`map_cell` = Spalte,Zeile; y = -1 ist ein Stockwerk höher, y = 1 und 2 sind Keller)

```
         x=-2        x=-1        x=0         x=1         x=2         x=3         x=4         x=5         x=6         x=7         x=8
y=-2                                                                                                      Dachboden   Dach
y=-1                 Gerüst      Lehrerzim.  Sekretariat Treppenh.   Flur OG     KZ alt      KZ renov.   KZ Rohbau   Physik      WC
y= 0     Schulgarten Baustellenh Pausenhof   Vorplatz    Foyer       Flur EG     Bücherei    Mensa       Aula        Turnhalle   Geräteraum
y= 1                             Fahrradk.   dunk.Archiv Archiv      Kellerflur  Heizungsk.  dunk.Heizk.
y= 2                                                                 Werkstatt
```

| Nr | Raum-id | Titel (EN) | `map_cell` | Ton | Stil |
|---|---|---|---|---|---|
| 01 | `school_forecourt` | Forecourt | 1,0 | outdoor (**START**) | aussen |
| 02 | `school_playground` | Schoolyard | 0,0 | outdoor (Wippe, Basketballkorb) | aussen |
| 03 | `school_building_yard` | Building Site Yard | -1,0 | outdoor (Container, Betonmischer) | aussen |
| 04 | `school_garden` | School Garden | -2,0 | outdoor (Hochbeete, **Hebel**) | aussen |
| 05 | `school_scaffolding` | Scaffolding | -1,-1 | outdoor (Gerüst an der Fassade) | aussen / roh |
| 06 | `school_foyer` | Foyer | 2,0 | mid | neu |
| 07 | `school_hall_ground` | Ground Floor Corridor | 3,0 | mid | alt |
| 08 | `school_library` | Library | 4,0 | mid | alt |
| 09 | `school_canteen` | Canteen | 5,0 | mid | neu |
| 10 | `school_aula` | Assembly Hall | 6,0 | mid | alt (Bühne, Rundbogentür) |
| 11 | `school_gym` | Gym | 7,0 | mid | halle |
| 12 | `school_equipment_room` | Equipment Room | 8,0 | mid | halle |
| 13 | `school_stairwell` | Stairwell | 2,-1 | light | neu |
| 14 | `school_staff_room` | Staff Room | 0,-1 | light | neu |
| 15 | `school_office` | Secretary's Office | 1,-1 | light | neu |
| 16 | `school_hall_upper` | Upper Corridor | 3,-1 | light | alt (Garderoben) |
| 17 | `school_classroom_old` | Old Classroom | 4,-1 | light | alt |
| 18 | `school_classroom_new` | Renovated Classroom | 5,-1 | light | neu |
| 19 | `school_classroom_shell` | Classroom Under Construction | 6,-1 | light | roh |
| 20 | `school_physics` | Physics Room | 7,-1 | light | neu |
| 21 | `school_toilets` | Toilets | 8,-1 | light | sanitaer |
| 22 | `school_attic` | Attic | 6,-2 | light (Dachfenster, Staub) | roh |
| 23 | `school_roof` | Roof | 7,-2 | outdoor (**Ziel**) | aussen |
| 24 | `school_cellar_hall` | Cellar Corridor | 3,1 | dark | keller |
| 25 | `school_boiler_room` | Boiler Room | 4,1 | dark | keller |
| 26 | `school_boiler_dark` | Behind the Boiler | 5,1 | dark, `dark: true` | keller |
| 27 | `school_archive` | Archive | 2,1 | dark | keller |
| 28 | `school_archive_dark` | Deep Archive | 1,1 | dark, `dark: true` | keller |
| 29 | `school_workshop` | Caretaker's Workshop | 3,2 | dark | keller |
| 30 | `school_bike_cellar` | Bicycle Cellar | 0,1 | dark | keller |

Die `map_cell`-Werte sind ein Vorschlag, Bro darf sie beim Bauen anpassen (kein Feld doppelt, keine Linie über ein fremdes Feld). Titel sind Arbeitstitel (Ralf liest gegen, Deutsch in `de.po`).

### Verbindungen (T = Tür, S↑/S↓ = Treppe zwischen den Räumen, L = Leiter; Bild = `style` aus `doors.json`, Vorschlag)

| Von | Nach | Art | Schloss | Bild |
|---|---|---|---|---|
| Vorplatz | Schulhof | T | offen | Tor / Lücke im Zaun (kein Bild nötig) |
| Schulhof | Baustellenhof | T | offen (Bauzaun-Lücke) | Lücke im Zaun |
| Baustellenhof | Schulgarten | T | offen (Gartentür) | `school_bluewood` |
| Schulhof | Fahrradkeller | S↓ | offen (Bonus, Sackgasse) | `school_perforated` |
| Baustellenhof | Gerüst | **Laufsteg** (`Drawbridge`, `lever="school_garden/Lever"`) | Hebel | Brett, siehe Auftrag 37 |
| Gerüst | Lehrerzimmer | T | offen (Balkontür) | `school_frenchwindow` |
| Lehrerzimmer | Sekretariat | T | **gelb** | `school_posthorn` |
| Sekretariat | Treppenhaus | T | offen | `school_white` |
| Treppenhaus | Foyer | S↓ | offen | (Treppe) |
| Treppenhaus | Flur OG | T | offen | `school_firesteel` |
| Foyer | Vorplatz | T | **nur von innen** (Abkürzung) | `school_glass` |
| Foyer | Flur EG | T | offen | `school_greenglass` |
| Flur EG | Bücherei | T | **blau** | `school_veneer` |
| Bücherei | Mensa | T | offen | `school_pullbars` |
| Mensa | Aula | T | offen | `school_glazedwood` |
| Aula | Turnhalle | T | offen | `school_firesteel` |
| Turnhalle | Geräteraum | T | offen | `school_white` |
| Flur EG | Kellerflur | S↓ | **rot** | `school_firesteel` |
| Kellerflur | Archiv | T | offen | `school_white` |
| Archiv | Tiefes Archiv | T | offen | `school_white` |
| Kellerflur | Heizungskeller | T | offen | `school_tech` |
| Heizungskeller | Hinterm Kessel | T | offen | `school_tech` |
| Kellerflur | Werkstatt | S↓ | **grün** | `school_greenpanel` |
| Flur OG | Altes Klassenzimmer | T | offen | `school_white` |
| Altes Klassenzimmer | Renoviertes Klassenzimmer | T | offen | `school_white` |
| Renoviertes Klassenzimmer | Klassenzimmer im Bau | T | offen | `school_white` |
| Klassenzimmer im Bau | Physiksaal | T | offen | `school_white` |
| Physiksaal | WC | T | offen | `school_white` |
| Klassenzimmer im Bau | Dachboden | T | **Sondertür** (Absperrband, braucht das **Cuttermesser**, Auftrag 39) | `school_osb_taped`, danach `school_osb` |
| Dachboden | Dach | L (Dachluke) | offen | (Leiter) |

**Wichtig (Umgehungen):** Mensa, Aula, Turnhalle und Geräteraum haben **keine** zweite Verbindung (nur über die Bücherei); der Kellerflur nur über die rote Tür; die Werkstatt nur über die grüne Tür;
der Dachboden **nur** über die Sondertür (kein Weg vom Treppenhaus oder der Physik); das Lehrerzimmer nur über Gerüst und Sekretariat; das **Foyer ist von außen nicht betretbar** (nur über das Treppenhaus).
Das Fahrradkeller ist keine Verbindung ins Haus. Der Erreichbarkeitstest muss das alles bestätigen.

### Pflichtkette (muss der Erreichbarkeitstest bestätigen, siehe „Prüfung“ unten)

1. **Ohne Schlüssel:** Vorplatz → Schulhof → Baustellenhof → Schulgarten (**Hebel** `Lever`, lässt den Laufsteg zum Gerüst im Baustellenhof herunter) → zurück, Laufsteg → Gerüst → Balkontür → Lehrerzimmer mit dem **gelben Schlüssel** (Schlüsselkasten).
2. **Gelb** öffnet das Sekretariat (**blauer Schlüssel**). Weiter Treppenhaus → Foyer → Flur EG.
3. **Blau** öffnet die Bücherei (**roter Schlüssel**). Dahinter Mensa, Aula, Turnhalle (**Medizinball**), Geräteraum (**Laterne**, `lantern`): Bonus und Hilfsmittel, kein Pflichtweg.
4. **Rot** öffnet den Kellerflur. Heizungskeller → **Hinterm Kessel** (`dark: true`, **grüner Schlüssel**; die Laterne ist eingeplant, aber kein Test-Pflichtteil).
5. **Grün** öffnet die Werkstatt: das **Cuttermesser** (neues Werkzeug, Auftrag 39).
6. Zurück ins Obergeschoss (Treppenhaus, Flur OG, Altes und Renoviertes Klassenzimmer) → **Klassenzimmer im Bau**: das Band an der Sondertür mit dem Messer durchschneiden → Dachboden → Dach: **Schulglocke** (Ziel). Arnold: „Ferien.“

**Bonus (kein Pflichtweg):** Archiv und Tiefes Archiv (`dark: true`), Fahrradkeller, Physiksaal, WC, Mensa, **Wippe im Fahrradkeller** (anfangs im Schulhof geplant, dort sperrte der Absatz den Weg; Medizinball aus der Turnhalle, hinter der Wippe ein Absatz mit Belohnung, nie ein Schlüssel).

Weichen für Sackgassen-Sicherheit (alle im Test prüfen): kein Schlüssel hinter seiner eigenen Tür; der Hebel ist ohne Laufsteg erreichbar; das **Cuttermesser liegt nicht hinter der Sondertür**; der Medizinball liegt nicht hinter der Wippe; die Laterne ist keine Pflicht;
der Haupteingang gilt nur von innen nach außen; **kein Geheimgang** in dieser Schule (spart Aufwand).

### Inhalt der Räume (Anhaltspunkte, nicht in Stein gemeißelt; Gegnerdichte und Münzen wie im Stadtschloss, nur vorhandene Gegnertypen: Läufer, Flieger, Spinnen; Taube und Ratte kommen später mit Grafik)

- **Vorplatz:** Start, ruhig, Sechseck-Pflaster, junges Bäumchen mit Stütze, Absperrband, geschlossenes Glasportal (Deko, Spruch von Arnold beim ersten Mal: „Das Portal ist zu. Der Zaun nicht.“, nur wenn es einen Einmal-Spruch gibt). Kein Gegner nahe dem Spawn.
- **Schulhof:** Hackschnitzel und Asphalt, Basketballkorb, die **Wippe** (Auftrag 38 baut sie fertig), im Hintergrund die **Turnhallenfassade** (Texturen `school_gym_*`), Läufer, Fahrradkeller-Abgang.
- **Baustellenhof:** Container, Betonmischer, Schubkarre, Zementsäcke, Bauzaun; der **Laufsteg** zum Gerüst ist hochgeklappt und sichtbar.
- **Schulgarten:** ruhig, Hochbeete, Sonnenblumen, der **Hebel**, die blaue Hintertür als Deko; Sackgasse.
- **Gerüst:** Kletterraum an der Fassade (Leitern, Planen), Flieger; Ausgang ist die Balkontür.
- **Lehrerzimmer:** Kaffeemaschine, Schlüsselkasten mit dem **gelben Schlüssel**, Ruhe, Boost-Essen.
- **Sekretariat:** Stempel, Aktenordner, **blauer Schlüssel**.
- **Treppenhaus / Foyer / Flur EG:** Verteiler, Garderoben im alten Teil, Läufer.
- **Bücherei:** Regale als Plattformen, **roter Schlüssel** (oben, Leiter), ruhige Spinne.
- **Mensa:** viele Münzen, Tresen, Tabletts (Boost-Essen und Getränke, zählen halb).
- **Aula:** Bühne, Vorhang, zwei Ebenen.
- **Turnhalle:** Seile, Ringe, Matten; der **Medizinball** (Auftrag 23 hat Gegenstand und Wippe); die Fensterwand `school_gym_glow` leuchtet.
- **Geräteraum:** Matten, Bock, Barren, die **Laterne**.
- **Flur OG / Klassenzimmer / Physiksaal / WC:** Abwechslung zwischen alt (Kreidetafel), renoviert (sauber, fast leer) und Rohbau (Planen, Gerüststangen, **Sondertür**); Physik mit Pendel als Hindernis; WC mit Kabinen als Plattformen und tropfendem Hahn.
- **Dachboden:** Gerümpel, alte Schulbänke, Staubstrahlen, Leiter zur Dachluke.
- **Dach:** Flachdach, Dachreiter mit der **Schulglocke** (`treasure`, Endansicht „You cleared Old School“).
- **Kellerflur / Heizungskeller:** Rohre als Plattformen, flackerndes Licht, Brummen; **Hinterm Kessel** und **Tiefes Archiv** sind `dark: true` mit Spinnen und viel Dunkel.
- **Archiv:** Aktenregale, Rollwagen, **Hinweis-Kuriosität** (Entwurf: ein Zeugnis von 1974, Text im Ton der anderen Kuriositäten, Ralf liest gegen); **Tiefes Archiv:** Bonus, die Belohnung für Mutige.
- **Werkstatt:** Werkbank, **Cuttermesser**, Boost-Essen. **Fahrradkeller:** verlassene Räder als Plattformen, Bonus.

**Regel für Stürze und Optik:** Fallgruben führen nie in einen Keller (wie bei allen Gebäuden). **Keine Kürbislaterne.** Neue Kuriositäten-Bilder und Schulgegner kommen später, nicht in diesen Aufträgen.

**Hintergrund (Ralf 12.12.2026):** Der Berg von Arnoldstein (`backdrop_day.png`) passt nicht zur Schule. Für die Außenräume der Schule (Vorplatz, Schulhof, Baustellenhof, Schulgarten, Gerüst, Dach) gibt es `assets/outdoor/backdrop_school.png` (1280×720, flach gemalter Wolkenhimmel aus Ralfs Hallenfotos, unten ein flacher Streifen ferner Bäume; Skript `tools/art/outdoor/make_school_backdrop.py`). Die Außenräume setzen `backdrop: school` (der Raum lädt `backdrop_<id>.png`, siehe Architektur „Außenräume“), **nie** `day`. Details siehe Auftrag 42.

### Stufen (sechs Aufträge, damit Ralf dazwischen spielen und umplanen kann)

- **Auftrag 36: Schul-Look** (Texturen-Mechanismus, ein Testraum, Gebäude-Eintrag leer).
- **Auftrag 37: Außen und Einstieg (8 Räume):** `school_forecourt`, `school_playground`, `school_building_yard`, `school_garden`, `school_scaffolding`, `school_staff_room`, `school_office`, `school_stairwell`.
- **Auftrag 38: Erdgeschoss (8 Räume):** `school_foyer`, `school_hall_ground`, `school_library`, `school_canteen`, `school_aula`, `school_gym`, `school_equipment_room`, `school_bike_cellar`.
- **Auftrag 39: Sondertür und Cuttermesser** (neuer Baustein, wie Wippe und Klappstuhl).
- **Auftrag 40: Obergeschoss und Dach (8 Räume):** `school_hall_upper`, `school_classroom_old`, `school_classroom_new`, `school_classroom_shell`, `school_physics`, `school_toilets`, `school_attic`, `school_roof`.
- **Auftrag 41: Keller und Abschluss (6 Räume):** `school_cellar_hall`, `school_boiler_room`, `school_boiler_dark`, `school_archive`, `school_archive_dark`, `school_workshop`.

### Auftrag 42: Schul-Hintergrund (klein, kann sofort und unabhängig von 37 bis 41 erledigt werden)

1. Alle bereits gebauten Außenräume der Schule (`tone: outdoor`) bekommen `backdrop: school` statt `day`; in der Skizzen-Syntax und im Generator ist `school` als Wert erlaubt (Datei `assets/outdoor/backdrop_school.png` existiert, sonst keine Änderung am Code nötig, `room.gd` lädt `backdrop_<id>.png`). Räume neu bauen (`--replace`), Smoke-Test grün.
2. **Innenräume:** Die Hintergrundebene (`Background`) der Schul-Räume soll nicht die Burg-Putzfläche `background_<tone>` zeigen, sondern eine ruhige Schul-Variante. **Zuerst Ralf den Vorschlag machen**: Vorschlag ist `school_plaster_<tone>` (hat schon den Schul-Putz), mit demselben abgedunkelten `BG_TINT` wie bisher und ohne Kontrast-Muster, damit Plattformen lesbar bleiben; falls das zu unruhig ist, baut Claude eigene `school_background_<tone>`-Texturen.
3. Screenshot von Vorplatz und Schulhof (Wolkenhimmel) und einem Innenraum für Ralf. Ein eigener Commit auf Englisch.

### Prüfung für alle Aufträge der Schule

1. **Erreichbarkeitstest** auf `school` ausdehnen: Ziel erreichbar; kein Schlüssel hinter seiner eigenen Farbe; **Hebel in einem anderen Raum** (Laufsteg im Baustellenhof); Haupteingang nur von innen; Sondertür braucht das Cuttermesser, das ohne sie erreichbar ist; Umgehungen aus „Wichtig (Umgehungen)“ ausgeschlossen. Solange Teile fehlen, prüft der Test nur, was schon da ist (Türen zu noch nicht gebauten Räumen entstehen erst mit dem Zielraum, wie bei der Burgruine).
2. Jeder Raum lädt und passt auf den Bildschirm, Türen, Treppen und Leitern zeigen auf existierende Räume und Spawns, Gegner-Plätze haben `MIN_ENEMY_DISTANCE`, **Spawns über festem Boden**.
3. **`map_cell`** überall gesetzt, kein Feld doppelt, keine Linie über ein fremdes Feld, Licht-Regel für Innenräume (y < 0 hell, y = 0 mittel, y > 0 dunkel), Außenräume `tone: outdoor`.
4. **Gebäude-Eintrag** `GameState.BUILDINGS["school"]` (`title` `Old School`, `start_room` `school_forecourt`, `start_spawn` `start`) kommt mit Auftrag 37, **im Menü nur in Debug-Builds** (wie `test`), bis Auftrag 41 fertig ist; dann frei. Raumzahl im Menü wächst mit; Titel in `castle.pot` und `de.po` („Old School“ / „Alte Schule“, Arbeitstitel).
5. **Nicht bei jedem Auftrag:** Lizenzen (nur bei neuen Bildern), Texte (englisch im Code mit `tr()`, `castle.pot`, `de.po`), Sounds (neue Ereignisse in `assets/audio/SOUNDS.md`), Screenshots einzelner Räume für Ralf.
6. Zum Schluss jedes Auftrags sagt Claude Code Ralf, worauf er beim Spielen achten soll (Wege, Sprungweiten, Gegnerdichte, ob ein Raum zu leer oder zu voll ist, ob der Schul-Look zu hell oder zu dunkel wirkt). Das Spielgefühl entscheidet Ralf, nicht der Test.

### Auftrag 36: Schul-Look (Texturen-Mechanismus)

1. **Zuerst Ralf einen Vorschlag machen, dann bauen** (wie bei der Wippe): Wie kommt ein zweites Texturset (`school_*` statt `stone_*`) ins Spiel? Vorschlag: Raum-Zeile `style: neu|alt|roh|keller|sanitaer|halle|aussen` (siehe Tabelle „Stile“), die für Wand, Boden und Decke die Materialien wählt; die Tonstufe (`light`/`mid`/`dark`) wählt weiter die Licht-Regel. Bro prüft, wie `stone_*` heute ausgewählt wird, und nimmt den kleinsten Eingriff (KISS).
2. Alle **51 Schul-Texturen** (42 aus Auftrag 35 plus 9 `school_gym_*`) laden ohne Fehler; **Testraum** `tools/rooms/test/school_look.txt` (nur Debug), in dem alle Stile nebeneinander zu sehen sind, dazu Türen aus `doors.json` (`school_*`) im Vergleich. Screenshot für Ralf.
3. **Gebäude-Eintrag** noch nicht anlegen (kommt mit Auftrag 37). Ein eigener Commit auf Englisch.

### Auftrag 37: Außen und Einstieg (8 Räume)

1. **Skizzen** `tools/rooms/school/<raum>.txt` für die acht Räume aus „Stufen“ (Nummern 01 bis 05, 13 bis 15), Syntax und Objektzeilen wie in `tools/rooms/ruin/`, Raum-Look per `theme: school` und `look:`. Außenräume mit Abwechslung (Höhen, Plattformen, Zaun, Container), nicht fünfmal derselbe Hof.
2. **Mechanik:** `Lever` im Schulgarten, `Drawbridge` (Laufsteg) im Baustellenhof mit `lever="school_garden/Lever"` (Hebel in einem anderen Raum, **nicht** `one_way`); gelber Schlüssel im Lehrerzimmer (Tür zum Sekretariat gelb), blauer Schlüssel im Sekretariat (die blaue Tür steht erst in Auftrag 38; bis dahin warnt der Test nur). Die Wippe im Schulhof wird in Auftrag 38 mit dem Ball verdrahtet; bis dahin weglassen.
3. **Gegner und Münzen** wie im Stadtschloss, keine Gegner im Startraum außer einem harmlosen Läufer weit vom Spawn. Die **Turnhallenfassade** als Hintergrund im Schulhof (Texturen `school_gym_*`), wenn der Aufwand klein ist, sonst später.
4. **Gebäude-Eintrag** und Menü-Sichtbarkeit wie in „Prüfung“ Punkt 4. Smoke-Test grün, Screenshots (Vorplatz, Baustellenhof mit hochgeklapptem und heruntergelassenem Laufsteg, Gerüst, Lehrerzimmer) für Ralf. Ein eigener Commit auf Englisch.

### Auftrag 38: Erdgeschoss (8 Räume)

1. **Skizzen** für die acht Räume (Nummern 06 bis 12 und 30): Foyer, Flur EG, Bücherei (blaue Tür, **roter Schlüssel** oben), Mensa, Aula, Turnhalle (**Medizinball**), Geräteraum (**Laterne**), Fahrradkeller (Abgang vom Schulhof, `school_perforated`).
2. **Einbahntür** Foyer → Vorplatz (nur von innen, siehe „Außentüren“); Treppenhaus → Foyer (Treppe). Die rote Tür zum Kellerflur entsteht mit Auftrag 41.
3. **Wippe im Schulhof** (Baustein aus Auftrag 23) mit dem Medizinball aus der Turnhalle; hinter der Wippe ein Absatz mit Belohnung (Münzen, Boost-Essen), kein Schlüssel, kein Pflichtweg.
4. Turnhalle: Fensterwand mit `school_gym_glow`, Seile und Ringe als Kletterhilfen. Aula: Bühne, Rundbogentür `school_glazedwood`. Test, Screenshots (Foyer, Bücherei, Turnhalle, Schulhof mit Wippe), Commit.

### Auftrag 39: Sondertür und Cuttermesser (neuer Baustein)

Details zur Idee stehen in „Ideen für weitere Gebäude“ (Sondertür „Baustelle gesperrt“, jetzt freigegeben). **Zuerst Ralf den Vorschlag machen, dann bauen.** Kurz: Die Tür `school_osb_taped` lässt sich nicht öffnen; mit dem Gegenstand **Cuttermesser** (`cutter`, `kind: tool`, wird verbraucht oder bleibt, Bro schlägt vor) und **E** an der Tür wechselt das Bild zu `school_osb`, die Tür geht auf, der Zustand wird gespeichert (Stelle wie `chair_spot`/`required_item`).
Sprüche (Entwurf, Englisch im Code, Deutsch in `de.po`): ohne Messer „Keep out. Says the tape.“ / „Betreten verboten. Sagt das Band.“, mit Messer „The tape started it.“ / „Das Band hat angefangen.“
**Bild fürs Cuttermesser liegt vor** (`assets/items/cutter_64.png` und `cutter_32.png`, gelbes Abbrechmesser nach Ralfs Foto, ohne Aufschrift, Skript `tools/art/draw_cutter.py`; Lizenzzeile steht), Item-Id `cutter`, Sound `tape_cut` in `SOUNDS.md`. Tests: ohne Messer bleibt die Tür zu, mit Messer geht sie auf, Speichern und Laden stellt den Zustand wieder her, Smoke-Test. Ein eigener Commit auf Englisch.

### Auftrag 40: Obergeschoss und Dach (8 Räume)

1. **Skizzen** für die acht Räume (Nummern 16 bis 23). Die Klassenzimmer sind **drei verschiedene Stile** (alt, renoviert, Rohbau), die Physik mit Pendel als Hindernis, das WC mit Kabinen als Plattformen.
2. **Sondertür** im Klassenzimmer im Bau (aus Auftrag 39) zum Dachboden, Dachboden → Dach über eine Leiter/Dachluke (`L`). Der Dachboden ist **hell** (Licht-Regel), staubig, mit Dachfenstern.
3. **Dach:** Schulglocke als **Ziel** (`treasure`, Endansicht „You cleared Old School“, Arnold sagt „Ferien.“, wie im Stadtschloss und der Burgruine). Das Glocken-Bild liegt vor: `assets/props/school_bell.png` (64×64) und `school_bell_2x.png` (128×128, Anzeige mit Skalierung 0,5), Ursprung = Mitte, Messing-Glocke in Kirchenglocken-Form (Krone, Zierringe, Medaillon ohne Schrift) mit einem Rest Absperrband an der Krone; `treasure.gd` zeichnet bisher eine Platzhalter-Truhe, Bro schlägt vor, wie ein Gebäude sein eigenes Ziel-Bild bekommt (z. B. `@export var sprite`), das Leuchten im Hintergrund darf bleiben.
4. Die Tür zu den Klassenzimmern von Flur OG; das Cuttermesser liegt erst mit Auftrag 41 in der Werkstatt, der Test warnt bis dahin nur. Screenshots (Altes, Renoviertes, Rohbau-Klassenzimmer, Dach) und Commit.

### Auftrag 41: Keller und Abschluss (6 Räume)

1. **Skizzen** für Kellerflur, Heizungskeller, **Hinterm Kessel** (`dark: true`, **grüner Schlüssel**), Archiv (Hinweis-Kuriosität), **Tiefes Archiv** (`dark: true`, Bonus), Werkstatt (**Cuttermesser**, grüne Tür `school_greenpanel`).
2. **Rote Tür** im Flur EG (Treppe zum Kellerflur, `school_firesteel`), grüne Tür zur Werkstatt; dunkle Räume mit Spinnen, die Laterne aus dem Geräteraum ist eingeplant.
3. **Erreichbarkeitstest** im vollen Umfang, Warnungen aus den Aufträgen 37, 38 und 40 verschwinden. **Gebäude freigeben:** Die Debug-Einschränkung für `school` entfällt, Raumzahl im Menü auf 30. Ralf spielt das Gebäude einmal komplett durch (Bro sagt ihm den schnellsten Weg über die Pflichtkette und welche Räume Bonus sind).
4. Ein eigener Commit auf Englisch. Danach Playtest durch Ralf, Feinschliff (Look, Münzen, Gegnerdichte, Texte).

## Ideen für später (Ralf 20.11.2026, nur festgehalten, nichts davon jetzt bauen)

**Höhere Priorität als die Gegenstände unten: Außenbereich** (Muster-Hof ist gebaut, offen bleibt die Übernahme ins Stadtschloss). Pro Schloss (bzw. Gebäude) ein kleiner Außenbereich
aus ein bis zwei Bildschirmen, der den Burghof stilisiert: freier Himmel statt Mauerwand, ein paar Bäumchen und Grün im
Hintergrund, vielleicht ein Brunnen. Er hängt entweder ganz oben am Gebäude oder geht von einem Hof- oder Wohnraum aus. Es muss
nicht viel sein, es soll nur für Abwechslung in der Gestaltung sorgen. Ralf liefert dafür noch Fotos als Vorlage (Grün, Baum,
Brunnen). Technisch zu klären, bevor gebaut wird: eigener Tile-Satz für außen (siehe Abschnitt „Vision“, dort ist
„einer für innen, einer für außen“ schon vorgesehen), Himmel- und Baum-Hintergrund statt Wandtextur, keine eigene Musik
(es gilt die `castle`-Playlist), `ambient_courtyard` optional. Vorschlag: erst ein Raum als Muster, dann Ralf zeigen.

**Neue Gegenstände und Dekoration:**
- **Wasserspeier (Grafik fertig, 05.12.2026, Ralf hat abgenommen):** `assets/props/water_spout_<beard|lion|pipe>(.png|_2x.png)`, **ohne Wasser** (Wasser animiert das Spiel). Ursprung = obere linke Ecke, das `_2x`-Bild mit Skalierung 0,5. Auslass im `_2x`-Bild: beard (60,101), lion (65,97), pipe (112,80); dort beginnt der Strahl und fällt nach unten (ins Becken oder bis zum Boden, dort Spritzer). Eingebaut 06.12.2026: `water_spout.gd`/`scenes/water_spout.tscn` (Deko, Ursprung oben links, `kind`, `fall` = Strahl bis zum Boden, `flip`; Strahl, wandernde Lichtstriche und Spritzer im Code, `dash_offsets()`), Generator-Objektzeile `spout` (optional `setting=auto/indoor/outdoor`), ein Bartmann im Brunnenhof. Unter dem Strahl (`is_under_stream()`, ±`WET_HALF_WIDTH` 14 px) wird Arnold nass: `player.soak()` tönt ihn bläulich (`WET_COLOR`, klingt in 1,5 s ab), Tropfen auf Hut und Schultern, beim Betreten ein Spruch (`lines_for(indoor)`, reihum, `SAY_COOLDOWN` 8 s pro Speier). Der nächste Speier eines Raums spielt `water_trickle` als Schleife, Lautstärke nach Abstand (`trickle_volume()`, stumm ab 250 px, `AudioManager.set_loop_volume()`). Rohr und Löwe sind für Wand, Bartmann auch.
- **Wasserspeier:** feste Dekoration irgendwo im Schloss. Aus dem Maul fließt dauerhaft Wasser und fließt unten wieder ab
  (kleine Animation, evtl. Plätschern als Dauerton). Keine Spielwirkung.
- **Klobürste:** liegt irgendwo als Kuriosität herum (Gegenstand, kein Nutzen).
- **Gummibärchen:** eine Tüte als Gegenstand (Kuriosität oder Essen, noch offen).
- **Chips:** eine Tüte (oder Rolle) Chips als Gegenstand (Kuriosität oder Essen, noch offen).
- **Kürbis mit Kerze:** Der Kürbis liegt irgendwo, eine Kerze ist ein zweiter Gegenstand. Kerze in den Kürbis gesteckt ergibt eine
  Laterne, die man an einem Ort ablegen kann. **Gegner betreten diesen Ort nicht** (Schutzzone, Gegner drehen vor ihr um).
  Noch offen: Radius, ob sie wieder aufgenommen werden kann, ob die Kerze abbrennt.
- **Lindwurm-Statue (Grafik fertig, 06.12.2026, Ralf hat sie gesehen und mag sie):** `assets/outdoor/props/lindwurm_<lying|coiled|rearing>(.png|_2x.png)`, dazu `_left`-Varianten (gespiegelt). Ursprung unten Mitte, `_2x` mit Skalierung 0,5; 1x-Größen ca. 167×89, 94×91, 86×103. Eingebaut 06.12.2026 als `prop`-Arten `lindwurm_*` (`prop.scale_of()`: halbe Größe statt 1/3), `lindwurm_coiled_left` im Kräutergarten. Zu den Beschreibungen unten: der Entwurf ist ein sandgraues, leicht grinsendes Tier mit Flügelstummeln.
- **Lindwurm-Statue:** reine Dekoration in einem Raum, **kein Gegner**. Ein Drache mit Schlangenleib in Stein, wie ein Lindwurm,
  aber bewusst **keine Kopie des Klagenfurter Lindwurms** (der ist zu bekannt und das Denkmal ist ein geschütztes Werk):
  andere Haltung, andere Proportionen, eigene Details (z. B. kürzere Beine, gewundener Schwanz, Flügelstummel). Grafik entsteht
  nach Rücksprache mit Ralf.
- **Grafik für Maske, Rüstung und Holzstapel ist fertig** (`assets/outdoor/props/mask_helm`, `armor_stand`, `woodpile`, Ralf hat sie am 20.11.2026 abgenommen), eingebaut ist noch nichts.
- **Kreditkarte:** Gegenstand, reiner Spaß (Ralf 20.11.2026). **Erfundene** Karte: kein echtes Bank- oder Kartenlogo, keine echten
  Namen oder Nummern. Nutzen offen (Kuriosität; später evtl. etwas, das sich damit öffnen lässt).
- **Geldscheine (zwei, drei Stück):** Gegenstand, Kuriosität. **Erfundenes** Aussehen, keine Nachbildung echter Banknoten (das ist
  rechtlich heikel). Eher Fantasie-Währung mit eigenen Motiven (Burg, Eichhörnchen o. Ä.).
- **Cremedose:** Gegenstand (Ralf 20.11.2026), Nutzen offen. Kleine runde Dose ohne Markennamen.
- Ausdrücklich gestrichen: Cola- oder Kaffeeautomat (passt nicht).
- **Medizinball und Wippe (Rätsel-Idee, Ralf 20.11.2026, nur für den Hinterkopf):** Der Medizinball ist ein schwerer Gegenstand. Man legt ihn
  auf eine Seite einer Wippe oder Waage, die andere Seite geht hoch und gibt einen Eingang zu einem Raum frei. Evtl. zwei Bälle
  (Gewichtsrätsel). Noch offen: wie schwer der Ball ist (z. B. verlangsamt er Arnold beim Tragen), ob die Wippe nur mit einem oder
  mit zwei Bällen kippt. Nicht jetzt bauen.
- Ausdrücklich gestrichen: Sonnenbrille (würde neue Arnold-Bilder brauchen), Zahnbürste/Seife. Besteck mit Teller nur, falls es ein
  Rätsel oder eine Aufgabe dazu gibt.
- **Kuh (Gag, Ralf 22.11.2026):** jetzt ein Auftrag, siehe Abschnitt „Kuh-Gag: eine liegende Kuh zum Ansprechen“. Idee am Rande: ein Apfelbaum daneben (Deko) und ein Apfel als Boost-Essen (siehe „Boost-Essen und Leben-Item“).
- **Maske (Eisenhelm mit Sehschlitzen):** liegt oder steht irgendwo als Kuriosität herum (Ralf 20.11.2026). Vorlage: ein
  eiförmiger dunkler Eisenhelm, durch dessen Sehschlitze Licht scheint, sodass er grimmig lächelt. Gegenstand ohne Nutzen
  oder Dekoration, noch offen. Eigene Zeichnung, nicht abpausen.
- **Ritterrüstung in der Ecke:** reine Dekoration, eine Rüstung auf Holzständer steht in einem Raum oder in einer Nische (Halbrüstung
  mit Helm, Hellebarde dazu). Keine Spielwirkung, kein Gegner. Passt farblich zur Rüstung von Arnold (`assets/characters/armor/`),
  darf aber nicht wie ein Gegner aussehen.
- **Burghof-Elemente für spätere Höfe** (aus Ralfs Fotos, nur als lose Anregung, nichts abpausen, keine Schilder oder Schrift, keine
  modernen Dinge wie Rasentraktor oder Windrad): Holzstapel mit Plane, Außentreppe mit Holzgeländer, Zinnenmauer,
  Rundturm mit Spitzdach, Rundbögen mit Gitter, Mauerruine mit rundem Fenster, Brunnen mit großem Holzrad unter Schindeldach.

Beim Bau jeweils: Grafik, Eintrag in `GameState.ITEMS` mit Text im Ton der anderen (Englisch, dazu Deutsch in `de.po`),
Lizenzzeile, Sounds in `assets/audio/SOUNDS.md` ergänzen.

- **Wärmepumpe (Ralf 06.12.2026, Gag):** Draußen steht irgendwo eine Wärmepumpe an einer uralten Mauer (Außengerät mit Lüfter, brummt leise). Nicht in jedem Gebäude, eher in jedem zweiten oder nur in einem. Idee: Arnold kommentiert sie (Kernpunkt: Mauern hunderte Jahre alt, geheizt wird mit Wärmepumpe). Offen: Grafik, Brummen als Sound, ob sie als `prop` reicht oder sich der Lüfter dreht, Spruch, wo sie steht. Nichts bauen, bis Ralf es freigibt.



### Ideen für weitere Gebäude (Ralf 06.12.2026, nur Sammlung, nichts bauen, bis Ralf eins freigibt)

Gebäude müssen nicht unbedingt Burgen sein („so eng sehen wir das nicht“). Heute: `town_palace`, `ruin`. Jedes neue Gebäude ist ein Eintrag in `GameState.BUILDINGS` plus Skizzen unter `tools/rooms/<id>/`, siehe `docs/DEVELOPMENT.md`.

- **Altes Schulgebäude, das gerade saniert wird und teils noch im Bau ist** (**freigegeben 11.12.2026, Plan und Aufträge 36 bis 41 im Abschnitt „Gebäude 3: Schule“**; Lieblingsidee; die reine „alte Schule“ ist die einfachere Variante davon). Design: andere Wand- und Außenoptik als in den Burgen (Putz, Backstein, Linoleum statt Bruchstein; neue Tonstufe/Kacheln, Außenraum mit Schulhof); teils fertig renoviert (sauber, hell), teils Rohbau (nackter Beton, Gerüst, Plastikplanen, Baustellenlicht), teils noch alter Zustand (Kreidetafel, Garderobe). Mögliche Räume und Gags, nur als Gedankensammlung: Klassenzimmer, Turnhalle (der Medizinball aus der Burgruine würde dort „heimkommen“), Lehrerzimmer, Hausmeisterkeller, Aula, Schulhof, Dach mit Baugerüst. Baustellen-Material als Gegenstände und Hindernisse: alter Betonmischer (Ralf), Schubkarre, Zementsäcke, Absperrband, Bauzaun, Gerüstleitern, Warnleuchte. Zugang gesperrt, Schlüssel vom Hausmeister. Treffende Gegner: Taube, Ratte, Handwerker-Radio? Noch offen.
  - **Schul-Türen (Grafik fertig, 11.12.2026):** `assets/doors/door_school_<white|veneer|firesteel|tech|glass|glazedwood|greenpanel|perforated|osb|osb_taped|pullbars|greenglass|bluewood|frenchwindow|posthorn>` mit `_open`/`_2x`, Einträge in `doors.json`; **Achtung:** `doors.json` stammt nicht allein aus `draw_doors.py`, die Schul-Einträge kommen aus `draw_school_doors.py --merge-json assets/doors/doors.json` (`draw_doors.py` allein würde sie löschen). Vorschlag zur Verwendung: `glass` Haupteingang, `white`/`veneer` Klassenzimmer und Lehrerzimmer, `firesteel` Flur/Treppenhaus, `tech` Technikraum, `greenpanel` Hausmeisterkeller, `perforated` Fahrradkeller, `glazedwood` Aula/alter Teil, `pullbars` (Glastür mit drei Zugstangen) Nebeneingang, `greenglass` Windfang/Foyer, `bluewood` alter Hintereingang oder Hof, `frenchwindow` Lehrerzimmer/Balkon, `posthorn` (Tür mit gemaltem Horn) Musikraum oder Sekretariat.
  - **Sondertür „Baustelle gesperrt“ (Ralf 11.12.2026, Idee von Claude, **freigegeben 11.12.2026**, Auftrag 39 im Abschnitt „Gebäude 3: Schule“):** `door_school_osb_taped` (rot-weißes Absperrband über Kreuz auf einer Sperrholztür) ist **nicht** begehbar, bis Arnold das Band **durchschneidet**: dazu ein neues Werkzeug **Cuttermesser** (`kind: tool`, liegt im Hausmeisterkeller oder in einer Werkzeugkiste), Benutzen an der Tür (wie die anderen Werkzeug-Stellen). Danach wechselt das Bild zu `door_school_osb` (Band abgefallen, nur zwei Reste hängen) und die Tür geht wie eine normale auf; Spruch beim ersten Versuch ohne Messer: „Betreten verboten. Sagt das Band.“, mit Messer: „Das Band hat angefangen.“ (Texte nur Vorschlag). Dahinter: Abkürzung oder der Teil der Schule, der „noch im Bau“ ist (Rohbau, Plastikplanen). Bild für das Cuttermesser (64/32 px) fehlt noch und kommt von Claude, wenn Ralf die Idee freigibt.

## Nächste Schritte

Reihenfolge (mit Ralf abgestimmt, Stand 21.11.2026).

1. ~~**Steuerung:** Springen nur Leertaste, Hoch/Runter-Aktionen, Leitern, Treppen, ein Beispiel-Seil. Mit Testraum.~~
   Erledigt. Tuning (`CLIMB_SPEED`, `ROPE_GRAB_DISTANCE`, `ROPE_JUMP`) nach Ralfs Spieltest.
2. ~~**Regelwerk:** Leben, Fallschaden, Fallgrube, Neustart an sicherer Position, Münzen, Anzeige, Game Over.
   Modus Entspannt/Anfänger beim Spielstart wählbar.~~ Erledigt. Offen: `FALL_DAMAGE_HEIGHT` nach Spieltest
   tunen, Extraleben ab Münzenzahl (spätere Priorität).
3. ~~**Feste Gegner:** Gegner-Plätze, Würfeln pro Raum mit Speichern, Spinne.~~ Erledigt. Offen: echte Räume
   bekommen Gegner-Plätze, sobald sie gestaltet werden. Spinnen-Timing nach Spieltest tunen.
4. ~~**Besiegbare Gegner:** Bewegung definieren, Draufspringen, Besiegt-Speicherung.~~ Erledigt (Läufer,
   Flieger, Münze beim Besiegen). Offen: Tempo, `STOMP_TOLERANCE`, `STOMP_BOUNCE` nach Spieltest tunen,
   echte Grafik.
5. ~~**Rüstung.**~~ Erledigt (5 Treffer, Spinne/Gefahr/Sturz brechen sie). Offen: echte Grafik, Tuning.
6. ~~**Inventar, Gebäude-System und das Stadtschloss**~~ Erledigt (Abschnitte "Inventar und Gebäude" und "Treppen im Raum"). Offen: Außenbereich im Stadtschloss (Schritt 9).
7. ~~**Musik und Soundeffekte**~~ Technik erledigt (Platzhalter für Prio 1). Offen: echte Klänge und Musik (Ralf).
8. ~~**Automatische Karte.**~~ Erledigt. Offen: echte Räume bekommen beim Gestalten ihre `map_cell`.
9. **Außenbereich** (Muster-Hof gebaut als `test_courtyard`, Schlosshof im Stadtschloss gebaut als `palace_courtyard`, Dachterrasse nur auf Ralfs Wunsch; allgemeine Idee: kleiner Hof aus ein bis zwei Bildschirmen pro Gebäude, siehe „Ideen für später“, Ralf hat ihm höhere Priorität gegeben als die neuen Gegenstände).
9a. ~~**Spielerprofile**~~ Erledigt (Abschnitt „Spielerprofile“).
9b. ~~**Titelbild und Credits**~~ Erledigt, die Titelmusik kommt mit dem Audio-Auftrag.
9c. ~~**Kuh-Gag**~~ Erledigt (Muster-Hof und Schlosshof).
10. Danach: größere Gebäude (Schloss, Burg), Playtests, Windows-Export.
11. ~~**Boost-Essen und Leben-Item**~~ Erledigt. Ein Anlaufen auf das Boost-Tempo gibt es bewusst nicht (Ralf 22.11.2026: spielt sich so schon gut).
12. ~~**Titel-Schriftzug und „GAME OVER“ als Overlay**~~ Erledigt. Offen: endgültiger Spielname, eigene Schrift.
13. ~~**Export: portable Windows-ZIP für Beta-Tests**~~ Erledigt (`tools/export.ps1`, siehe Abschnitt „Export“), Kontakt in `tools/export/README-PLAYER.txt` eingetragen.
14. ~~**Debug-Anzeige im Release**~~ Erledigt (F3 zwei Sekunden halten). Der Hinweis in `README-PLAYER.txt` kommt mit dem Export (Schritt 13).
15. ~~**Klappstuhl-Rätsel**~~ Erledigt (Abstellkammer → Bibliothek).
16. ~~**Getränke zählen halb**~~ Erledigt (Punkte statt Stufen, eigene Sprüche fürs Trinken, HUD „Full“/„Voll“).
17. ~~**HUD vollständig auf den Hintergrund legen**~~ Erledigt (siehe Architektur „HUD und Hilfe“). Dabei ersetzt (Ralf 04.12.2026): der
    feste Tastentext in der Eingangshalle durch die Tastenübersicht (kurz beim Start, H, Pausenmenü „Help“).

18. ~~**Spielname „Castles and Things“ umsetzen**~~ Erledigt 05.12.2026 (Titelbild per Screenshot gegen die Vorlage geprüft; Ralf schaut es sich an). (Ralf 04.12.2026, Name steht fest; Untertitel „Arnold Takes a Walk“). Nur der **Anzeigename** ändert sich, nicht der Ordner, nicht das Repo, nicht der Speicherordner:
    1. `project.godot`: `config/name="Castles and Things"` (ohne „(Arbeitstitel)“). Der Fenstertitel zeigt dann den neuen Namen. **`config/custom_user_dir_name="CastlePlatformer"` bleibt unverändert (später doch umgestellt, 18.12.2026: `CastlesAndThings`)**, sonst gehen Spielstände verloren.
    2. `README.md` (Überschrift), Kopfzeile von `CLAUDE.md`, `export_presets.cfg` (`application/product_name` und `file_description`), `tools/export/README-PLAYER.txt` bzw. der Ersatz `{GAME}` in `tools/export.ps1`: Anzeigename „Castles and Things“.
    3. `tools/export.ps1`: `$GameName = "CastlesAndThings"` (Dateiname ohne Leerzeichen für EXE und ZIP). Die Ersetzung `{GAME}` bekommt den Anzeigenamen mit Leerzeichen, nicht `$GameName`. Der alte Ordner `build/CastlePlatformer-…` bleibt liegen, wird nicht gelöscht.
    4. Titelbild: `SUBTITLE := "Arnold Takes a Walk"`, Titel in zwei Zeilen („Castles“ / „and Things“) in **Cinzel Decorative**, Untertitel schlicht, rechtsbündig, **Hut frei**; Schriften, Maße und Vorlage stehen im Abschnitt „Titel-Schriftzug als Overlay“ (Punkte 4 und 5), sie ersetzen dort die älteren Angaben „Größe 96“ und „Untertitel 32“. Der Titel bleibt mit `fit_font_size` gegen zu große Breite abgesichert. Bild anschauen und Ralf zeigen (Screenshot), bevor es als fertig gilt; nicht blind raten.
    5. Tests: Die Namenstests in `tests/smoke_test.gd` (bisher mit „Castle Platformer (Arbeitstitel)“) auf den neuen Namen umstellen; die Funktion für den Klammerzusatz bleibt (schadet nicht), bekommt aber zusätzlich einen Fall „Castles and Things“ (bleibt unverändert). Zeilenumbruch-Funktion testen.
    6. `assets/LICENSE-ASSETS.md`, `credits.txt` und alle Texte mit „Castle Platformer“ durchsuchen (`rg "Castle Platformer"`) und anpassen. **Nicht anfassen:** Verzeichnisname `castle-platformer`, GitHub-Repo (Ralf benennt es selbst um, später, GitHub leitet alte Links weiter), Git-Verlauf, Commits.
    7. Unit-Tests und Smoke-Test grün, Titelbild und Fenstertitel prüfen.

19. ~~**Treppen-Grafik zwischen den Räumen**~~ Erledigt 05.12.2026 (siehe Architektur „Treppen“). (Ralf 04.12.2026, Bilder liegen vor, siehe `tools/art/stairs_reference.png`): Die Treppen zwischen zwei Räumen (`stairs_up`, `stairs_down`, Szene `scenes/stairs.tscn`, Code in `door.gd`) sind bisher ein Platzhalter (Rechteck mit ein paar Quadraten und einem Pfeil). Sie bekommen echte Bilder, wie die Türen.
    1. **Dateien (liegen fertig im Projekt, nichts zu zeichnen):** `assets/stairs/stairs_<id>_<up|down>.png` (64×80) und `_2x.png` (128×160), ids `stone`, `wood`, `slate`. Seitenansicht einer Treppe, nach oben steigt sie nach rechts (hellerer Hintergrund), nach unten fällt sie nach rechts (dunklerer Hintergrund). **Nicht spiegeln und nicht umfärben.**
       Erzeugt von `tools/art/draw_stairs.py` (Ralf und Claude in der Web-App, **nicht von hier aus neu erzeugen**, das Skript braucht OpenCV und die Fotoausschnitte in `tools/art/stairs_src/`).
    2. **Anzeige wie bei der Tür:** `Rect2(-32, -80, 64, 80)` relativ zum Ursprung (Füße, unten Mitte; das ist auch die Größe der Kollisionsfläche, daran ändert sich nichts), das `_2x`-Bild mit Skalierung 0,5 und `TEXTURE_FILTER_LINEAR` (auch für `kind != "door"` setzen). Texturen **in `_ready` vorladen und zwischenspeichern** (nicht zum ersten Mal in `_draw()`), analog zu `door_texture()`; Ladepfad aus einer Konstante, Ids aus einer Liste an **einer** Stelle (`STAIRS_STYLES := ["stone", "wood", "slate"]`), nicht aus `doors.json`.
    3. **Welches Material:** `style` (Export) akzeptiert die drei Ids oder `auto`. Bei `auto` stabil aus den beiden verbundenen Räumen wählen, **die Räume sortiert** wie in `style_for()` (die Treppe hinauf und die Gegentreppe haben dasselbe Material, nichts im Spielstand speichern). Wiederverwenden, was es gibt, kein zweites Verfahren erfinden.
    4. **Bild je nach `kind`:** `stairs_up` zeigt `stairs_<id>_up`, `stairs_down` zeigt `stairs_<id>_down`. Das bisherige Rechteck, der Pfeil und der helle Rahmen entfallen. Wenn die Textur fehlt, bleibt der alte Platzhalter als Rückfall.
    5. **Schloss und Schlüsselfarbe:** Bei `required_key` das Bild leicht in der Schlüsselfarbe tönen (wie bei der Tür, `KEY_TINT`) und **solange gesperrt** eine kleine Platte in der Schlüsselfarbe (`_draw_plate`) an fester Stelle, Konstante `STAIRS_LOCK_AT := Vector2(18, -62)` (relativ zum Ursprung, im hellen oberen Teil des Bildes); `required_item`-Treppen zeigen das Werkzeug-Medaillon wie die Tür. Bretter („verrammelt“) und die Beschriftung `label` bleiben wie bisher.
    6. **Tests:** reine Funktion für das Material (gleiche Antwort für beide Seiten, Ids immer aus der Liste, unbekannte Id fällt auf `auto` zurück), alle sechs Texturen laden, Smoke-Test grün, dazu ein Screenshot eines Raums mit Treppe hinauf und eines mit Treppe hinunter, damit Ralf beide im Spiel sieht. Prüfen, dass `assets/stairs` im Export landet (Bilder werden per Pfad geladen, `.import`-Dateien müssen da sein).
    Keine neue Logik, keine neuen Treppen, keine Änderung an Kollision, Raumwechsel oder Karte. Lizenzzeile in `assets/LICENSE-ASSETS.md` ist schon eingetragen.

20. ~~**Richtungsdreieck an den Treppen**~~ Erledigt 05.12.2026. (Ralf 05.12.2026, nach dem Einbau von Punkt 19): Im Spiel lassen sich Treppe hinauf und Treppe hinunter auf den ersten Blick kaum unterscheiden (beide sind Zickzack-Bilder, nur gespiegelt). Ein **Dreieck im freien Bereich** zeigt die Richtung sofort. Gezeichnet wird es **vom Code** (`_draw_stairs_picture` in `door.gd`), **nicht** ins Bild gemalt; die PNGs bleiben unverändert. Skizze: Ralfs Vorschaubild „Dreieck im freien Bereich“ (links bei hinauf, rechts bei hinunter).
    1. **Form:** gleichschenkliges Dreieck, Konstante `STAIRS_ARROW_SIZE := Vector2(13, 12)` (Breite, Höhe), Füllung cremefarben (`Color(0.98, 0.94, 0.80)`), dunkle Kontur (`Color(0.12, 0.09, 0.08)`, Breite 1,2 px, geschlossener Linienzug, antialiased). Spitze nach oben bei `stairs_up`, nach unten bei `stairs_down`. Gezeichnet **nach** dem Treppenbild und vor dem Schloss.
    2. **Platz (wichtig, nie auf den Stufen):** Die Treppe nach oben steigt nach rechts, ihr freier Bereich ist **oben links**; die Treppe nach unten fällt nach rechts, ihr freier Bereich ist **oben rechts**. Mitte des Dreiecks (relativ zum Ursprung, Füße unten Mitte): `STAIRS_ARROW_AT_UP := Vector2(-14, -60)`, `STAIRS_ARROW_AT_DOWN := Vector2(14, -60)`. **Höhe:** Die Oberkante des Dreiecks (y = −66) schließt mit der Oberkante der obersten Stufe ab (Oberfläche der obersten Trittplatte bei y ≈ −65,6); bei hinauf und hinunter dieselbe Höhe, das wirkt einheitlich. Nicht weiter nach unten rücken. Man liest von links nach rechts: Dreieck links = hinauf, Dreieck rechts = hinunter.
    3. **Leichte Bewegung:** Das Dreieck schwebt um ±1,5 px **in Pfeilrichtung** auf und ab (Sinus, Periode 1,2 s, aus `Time.get_ticks_msec()`, nichts speichern). Dafür `queue_redraw()` nur bei Treppen (`kind != "door"`) im bestehenden `_process`. Der Versatz ist eine reine Funktion `arrow_offset(msec: int) -> float` (testbar).
    4. **Schloss verschieben:** Die Schlüsselplatte bzw. das Werkzeug-Medaillon (bisher `STAIRS_LOCK_AT := Vector2(18, -62)`, das liegt bei hinauf auf der obersten Stufe und bei hinunter auf dem neuen Dreieck) kommt **direkt unter das Dreieck**, ebenfalls im freien Bereich: `STAIRS_LOCK_AT_UP := Vector2(-19, -42)`, `STAIRS_LOCK_AT_DOWN := Vector2(19, -42)` (ersetzt die alte Konstante). Das Dreieck bleibt auch bei gesperrter Treppe sichtbar.
    5. **Nur mit Bild:** Fällt die Textur aus (Platzhalter `_draw_stairs`), bleibt dessen eigener Pfeil, es kommt kein zweites Dreieck dazu.
    6. **Prüfen:** reine Funktion `arrow_offset` testen (Bereich ±1,5, Periode 1,2 s), Smoke-Test grün, dazu Screenshots (Treppe hinauf und hinunter, jeweils mit und ohne Schloss), auf denen **nichts auf den Stufen oder über der Platte liegt**; zeigen. Keine neue Logik, keine neuen Bilder.

21. **Burgruine, Teil 1: Außen und Torhaus (8 Räume)** (gebaut 05.12.2026, siehe Architektur „Burgruine“; Ralf spielt an) (Ralf 05.12.2026, Plan siehe Abschnitt „Gebäude 2: Burgruine“, dort „Auftrag 21“ mit Raumliste, Karte, Verbindungen und Prüfung). Skizzen in `tools/rooms/ruin/`, Hebel im Torhaus mit Zugbrücke im Vorplatz, gelber Schlüssel im Wehrgang, Gebäude-Eintrag `ruin` (Menü nur in Debug-Builds, bis Auftrag 24 fertig ist). Ohne Medizinball, ohne Lindwurm und Wasserspeier (Grafik fehlt).

22. **Burgruine, Teil 2: Hauptburg (9 Räume)** (gebaut 05.12.2026, siehe Architektur „Burgruine“; Ralf spielt an) (nach 21, Abschnitt „Gebäude 2: Burgruine“, „Auftrag 22“). Ruinenhalle, Rittersaal, Kapelle, Archiv, Rüstkammer, Schlafgemach, Treppenturm, Bergfried (unten und oben); blauer und roter Schlüssel, Laterne.

23. **Wippe und Medizinball** (gebaut 06.12.2026 als Rampe, siehe Architektur „Wippe“; Ralf spielt `test_seesaw` an) (nach 22, Abschnitt „Gebäude 2: Burgruine“, „Auftrag 23“). Neuer Baustein nach dem Klappstuhl-Muster. **Zuerst Ralf die Lösung vorschlagen, dann bauen.** Bilder für Wippe und Ball kommen von Ralf und Claude (Web-App), bis dahin Platzhalter.

24. **Burgruine, Teil 3: Unterwelt und Abschluss (8 Räume)** (gebaut 06.12.2026, siehe Architektur „Burgruine“; Ralf spielt das Gebäude durch) (nach 23, Abschnitt „Gebäude 2: Burgruine“, „Auftrag 24“). Keller, Verlies, Brunnenschacht, Höhle, Geheimgang, Schatzkammer mit Schatz; grüner Schlüssel; Erreichbarkeitstest für das ganze Gebäude; `ruin` im Menü freigeben.

25. ~~**Wachs-Tube (Kuriosität in der Wachstube)**~~ Erledigt 06.12.2026 (liegt bei `at=23,19`). (Ralf 06.12.2026, ein Sprachwitz: *Wach*stube oder *Wachs*-Tube; klein, ein Commit). Bild liegt vor: `assets/items/wax_tube_64.png` und `_32.png` (gelbe Tube mit Schnurrbart-Etikett, ohne Text).
    1. **Gegenstand** `wax_tube` in `GameState.ITEMS`: `kind = "curiosity"`, Titel „Moustache Wax“, Text „Wax. For the guard's moustache, presumably.“ Deutsch in `de.po` (Ralf liest gegen): Titel „Wachs-Tube“, Text „Schnurrbartwachs. Vermutlich für die Wache.“ (Artikel-Felder wie bei den anderen Gegenständen).
    2. **Platz:** im Raum `ruin_guardroom` (Wachstube), als `item`-Zeile im Skizzenstil (`item Tube at=Spalte,Zeile id=wax_tube`), nicht hinter dem Klappstuhl-Absatz und nicht im Pflichtweg; ein Platz nahe der Wache (Boden, gut sichtbar, aber nicht neben dem Medizinball). Die `.tscn` ist die Quelle der Wahrheit: den Gegenstand dort setzen (Instanz von `item_pickup.tscn`), die Skizze nur nachziehen, wenn der Raum nicht neu gebaut wird.
    3. Texte in `castle.pot` und `de.po`; die Lizenzzeile für die Bilder und die Funktion `wax_tube` in `tools/art/draw_items.py` sind schon da. Smoke-Test grün, ein Screenshot der Wachstube für Ralf.

26. ~~**Wippe: Bilder einbauen**~~ Erledigt 06.12.2026. (Ralf 06.12.2026, klein, mit Punkt 25 zusammen möglich). Die echten Bilder liegen vor: `assets/props/seesaw_barrel_2x.png` (108×108, das Fass **liegt auf der Seite und ist von vorn gesehen, also ein rundes Fass-Ende** mit Eisenband; eine Wippe wippt über einem runden Auflager), `assets/props/seesaw_plank_2x.png` (462×20, das Brett) und das neue `assets/items/medicine_ball_64.png` / `_32.png` (brauner Leder-Medizinball mit Schnürung; füllt wie bisher ca. 46 von 64 px).
    1. `seesaw.gd` lädt die beiden Props schon (`BARREL_PICTURE`, `PLANK_PICTURE`); prüfen, dass sie erscheinen (`.import`-Dateien entstehen beim Öffnen des Projekts im Editor).
    2. **Fassgröße:** `BARREL_SIZE` ist bisher `Vector2(44, PIVOT_HEIGHT - 10)`, das staucht ein rundes Bild. Das Bild ist ein **Kreis**: `BARREL_SIZE := Vector2(PIVOT_HEIGHT - 10.0, PIVOT_HEIGHT - 10.0)` (also 54×54), unten auf dem Boden, Brett liegt oben auf (die Brettunterkante überdeckt die obere Fassrundung leicht, das ist gewollt). Prüfen, dass das Brett in jeder Phase (Ruhe, Kippen, gekippt) auf dem Fass aufzuliegen scheint; sonst `PIVOT_HEIGHT` nicht ändern (die Kollision hängt daran), nur die Zeichnung anpassen.
    3. Screenshots: Wippe in Ruhe und gekippt, Ball im Inventar und auf dem Brett, für Ralf. Lizenzzeile ist schon eingetragen.

27. ~~**Wasserspeier: Plätschern und Arnold wird nass**~~ Erledigt 06.12.2026. Abweichungen: Der Dauerton heißt `water_trickle` (`water_splash` ist schon der Platsch beim Sturz ins Wasser), „Who put a fountain here?“ ist deutsch „Wozu hier ein Brunnen?“, `is_under_stream()` bekommt den fertigen Auslauf (`outlet()` rechnet `flip` ein); die Sprechblase zentriert sich jetzt nach der Textbreite. (Ralf 06.12.2026). Läuft Arnold unter dem Strahl eines Wasserspeiers durch, soll es hörbar und sichtbar sein, und Arnold kommentiert es trocken. Alles in `scripts/water_spout.gd`, keine neue Szene, nichts wird gespeichert, keine Auswirkung auf das Spiel (kein Schaden, keine Verlangsamung).
    1. **Nassbereich:** reine Funktion `static func is_under_stream(spout_pos, outlet_local, fall, flip, size, player_pos) -> bool` (Rechteck: Auslauf-x ± 14 px, von Auslauf-y bis `fall` darunter, Arnolds Mittelpunkt/Füße genügen). Im `_physics_process` (nur wenn Arnold in der Gruppe/Referenz der Szene da ist, wie die anderen Props ihn finden) prüfen.
    2. **Plätschern:** neuer Effekt `water_splash` (Schleife, leise Wasserrauschen/Plätschern, siehe `assets/audio/SOUNDS.md`: Zeile ergänzen, Platzhalter in `tools/make_placeholder_sounds.gd` erzeugen, echter Klang später). Lautstärke nach Abstand zum Strahl: voll direkt darunter, leiser bis ca. 250 px Abstand, außerhalb stumm; weicher ein-/ausblenden (Tween, kein Knacken). Pro Raum höchstens ein Spieler dieses Klangs, auch bei mehreren Speiern (der nächste zählt). Wenn der Ton fehlt, bleibt es still (wie überall).
    3. **Optik, solange Arnold darunter steht:** ein paar kleine Tropfen/Spritzer, die von Arnolds Kopf und Schultern abprallen (4 bis 6 Punkte wie der Splash in `_draw`, in `SPLASH_COLOR`), und Arnold wird kurz leicht bläulich-dunkler (`modulate`, ca. 0,85/0,9/1,0, sanft zurück in ca. 1,5 s). Nur Zeichnung, kein neues Bild.
    4. **Spruch (trocken):** beim **Betreten** des Bereichs `player.say(tr(...))`, pro Speier höchstens alle 8 s, und reihum eine **andere** Zeile als zuletzt (kein Zufall mit Wiederholung). Blase ist 160 px breit, Zeilen **kurz** halten (höchstens ca. 26 Zeichen):
       | English (Code) | Deutsch (`de.po`) |
       |---|---|
       | `Seriously? Rain indoors?` | `Echt jetzt? Regen drinnen?` |
       | `Great. Now I'm damp.` | `Super. Jetzt bin ich feucht.` |
       | `I washed yesterday!` | `Ich hab gestern gebadet!` |
       | `Of course. Indoors, too.` | `Klar. Auch noch drinnen.` |
       | `Quick, before I rust.` | `Schnell, ich roste sonst.` |
       **Drinnen und draußen:** Der Speier hat `@export_enum("auto","indoor","outdoor") var setting` (Vorgabe `auto`, Objektzeile `spout ... setting=outdoor`). `auto` liest den Raum: `tone == outdoor` (Raumwurzel) = draußen, sonst drinnen. Drinnen gilt die Tabelle oben (Regen im Haus). Draußen ist es ein Brunnen, kein Regen, dort gilt diese zweite Tabelle (ebenfalls höchstens 26 Zeichen), gleiche Regeln (Eintritt, 8 s, reihum):
       | English (Code) | Deutsch (`de.po`) |
       |---|---|
       | `Who put a fountain here?` | `Wer stellt hier einen Brunnen hin?` |
       | `Free shower. No soap.` | `Gratis Dusche. Ohne Seife.` |
       | `At least it's not rain.` | `Immerhin kein Regen.` |
       | `Not that thirsty, thanks.` | `So durstig bin ich nicht.` |
       | `My own fault.` | `Selbst schuld.` |
       Reine Funktion `static func lines_for(indoor: bool) -> Array` liefert die Liste, damit der Test sie prüfen kann. Alle zehn Zeilen in `translations/castle.pot` und `de.po`. Der Spruch kommt auch beim Durchlaufen im Sprung/Fall (nur der Eintritt zählt), nicht im Gespräch/Menü.
    5. **Test (`tests/smoke_test.gd`):** `is_under_stream` (drin, links/rechts knapp daneben, unterhalb des Bodens, gespiegelt mit `flip`), Spruchwechsel (zweimal hintereinander nie dieselbe Zeile, 8-s-Sperre), `lines_for(true)` und `lines_for(false)` sind verschieden und je fünf lang, `auto` erkennt Außenräume am `tone`, alle zehn Zeilen haben einen deutschen Eintrag. Mit Spieler im Raum `ruin_...` mit Brunnen ein Durchlauf ohne Fehler im Log.
    6. Doku: eine Zeile in `docs/DEVELOPMENT.md` ist nicht nötig; `tools/rooms/README.md` (Zeile `spout`) um „Arnold wird nass, wenn er darunter geht“ und `setting=auto/indoor/outdoor` ergänzen (englisch). Screenshot für Ralf: Arnold unter dem Strahl mit Spruch.

31. ~~**Zugbrücke überarbeiten**~~ Erledigt (Teil B 07.12.2026: Bilder eingebaut, siehe Architektur „Hebel“/Zugbrücke; offen für Ralf: hochgeklappt steht das Brett vor dem Rollenblock, weil die Rolle mit 0,75 · `length` tiefer hängt als die Brücke lang ist). (Teil A erledigt 07.12.2026: Fassade bis an das Scharnier, Öse halb in der Mauerkante, zwei gegliederte Ketten, `anchor_height`, Test `chain_on_wall()` für jede Zugbrücke; Abweichung: der Vorplatz wurde über die Skizze mit `--replace` neu gebaut statt in der `.tscn` von Hand, weil die Szene nur vom Generator stammte und so die Kantenkacheln der Fassade stimmen; `test_mechanics` bekam über dem Scharnier einen kurzen Mauerblock `BridgeWall` über Kopfhöhe. Teil B wartet auf die Bilder) (Ralf 06.12.2026). Sie funktioniert, sieht aber falsch aus: Die Kette hängt an einem Aufhängepunkt **in der Luft** (`drawbridge.gd` zeichnet `anchor := Vector2(0, -length * 0.75)` mit einem kleinen Beschlag), weil im Torvorplatz `ruin_forecourt` an der Scharnierstelle keine Mauer steht: die Fassade (`W`) reicht nur bis Spalte 9, das Scharnier sitzt bei Spalte 14 (`at=14,19`), dazwischen ist freie Luft. Echte Zugbrücken hängen an der Wand des Torhauses. **Teil A kann Bro sofort bauen, Teil B (Grafik) wartet auf Fotos von Ralf und kommt von mir.**
    **Teil A (Bro, ohne Fotos):**
    1. **Ursache im Raum beheben:** In `scenes/rooms/ruin_forecourt.tscn` (die `.tscn` ist Quelle der Wahrheit, nicht `--replace`) die Fassade `W` so verlängern, dass ihr **rechter Rand genau an der Scharnier-Spalte** liegt (Spalten 10 bis 13, Zeilen 5 bis 19; das Scharnier steht dann an der Mauerkante). Die Mauer ist mindestens so hoch wie der Aufhängepunkt (Scharnier-y − 0,75 · `length` = 192 px; die Fassade ist weit höher). Treppe `ToGuardroom` (Spalte 5) und alle Spawns bleiben unverändert, `W` hat keine Kollision. Die Skizze `tools/rooms/ruin/ruin_forecourt.txt` danach nur zur Dokumentation angleichen (Zeilen 5 bis 19, Spalten 10 bis 13 auf `W`), ohne den Raum neu zu bauen.
    2. **Aufhängung zeichnen:** In `drawbridge.gd` ersetzt ein Beschlag **an der Mauerkante** die Luft-Aufhängung: Aufhängepunkt = (Scharnier-x, Scharnier-y − `anchor_height`), `@export var anchor_height: float = -1.0` (< 0 = `0,75 · length` wie bisher). Zeichnung: eine Eisenöse/Rolle **in der Mauer** (halb in der Kante, Mauerseite = die Seite gegenüber `side`), die Kette läuft von dort zur Brückenspitze. **Zwei Ketten** statt einer (vorn und hinten, wenig versetzt, wirkt räumlich), Kettenglieder gepunktet/gestrichelt statt einer glatten Linie. Die Brücke selbst bleibt vorerst wie sie ist (neues Bild in Teil B).
    3. **Hochgeklappt:** Die Brücke steht senkrecht an der Mauerkante (wie bisher), die Ketten laufen dann fast gerade von der Öse zur Spitze oben, ohne sich zu kreuzen. Prüfen, dass die Spitze oben nicht aus dem Bild ragt (Raum 23 Zeilen hoch, `length=256` reicht).
    4. **Test gegen Wiederholung** (`tests/smoke_test.gd`): Für **jede** Zugbrücke in jedem Raum: Der Aufhängepunkt liegt innerhalb einer Fassaden- oder Stein-Kachel (`W` oder `#`) auf der Mauerseite; sonst Fehler „drawbridge chain hangs in the air in <room>“. Dazu ein Test für `anchor_height` (Vorgabe = 0,75 · `length`). Verhalten (Hebel, Kollision, Erreichbarkeit) bleibt, die vorhandenen Zugbrücken-Tests bleiben grün. Ein neuer Raum mit Zugbrücke, der gegen die Regel verstößt, soll den Test rot machen.
    **Teil B (Bilder liegen vor, 07.12.2026; Ralfs Fotos: Torhaus Hochosterwitz, Bro baut ein):** Drei Bilder in `assets/props/`, gezeichnet von `tools/art/draw_drawbridge.py`, Lizenzzeile steht schon in `assets/LICENSE-ASSETS.md`, alle **2x-Dateien, mit halber Größe gezeichnet**, Fallback auf die Handzeichnung, wenn ein Bild fehlt (wie bei `water_spout.gd`/`seesaw.gd`). `texture_filter` linear, `_textures` statisch zwischenspeichern, nie erstmals in `_draw()` laden.
    1. **`drawbridge_deck_2x.png`** (512×28, gezeichnet 256×14): Seitenansicht der Brücke für `length=256`, **Scharnier links** (Zapfen bei (14, 4) im 2x-Bild), oben die Laufkante, oben Bohlenenden mit Jahresringen, darunter der lange Seitenbalken mit drei Eisenbändern, links die Scharnierplatte, rechts der Eisenschuh mit Kettenring (Ring bei (497, 5) im 2x-Bild). Einbau: Bild mit `draw_set_transform` entlang `d`/`n` der Brücke legen (`d` = Brückenrichtung, wie heute das Polygon), horizontal auf `length` strecken, bei `side=left` spiegeln; `THICKNESS` von 12 auf 14 setzen (Kollision und Zeichnung, `chain_on_wall()` und Tests anpassen, Laufkante bleibt y = 0). Die Handzeichnung (Polygon plus Bohlenlinien) bleibt als Fallback.
    2. **`drawbridge_chain_2x.png`** (12×20, nahtlos senkrecht gekachelt, gezeichnet 6×10, ein flaches Glied und ein hochkant stehendes, das durch dessen Öffnung greift): als Kettenlinie von der Öse zum Kettenring der Spitze kacheln (Bild an der Linie ausrichten, `draw_set_transform` mit dem Winkel der Linie, entlang der Länge wiederholen, oben beginnen). Zwei Ketten bleiben (die hintere dunkler/leicht versetzt, wie schon). Ersetzt die gestrichelte Linie. Beginn der Kette an der **Rolle** (siehe 3), Ende am **Kettenring** des Decks (Ring-Mitte im Deck-Bild, bei 3 mit der Drehung der Brücke mitbewegt).
    3. **`drawbridge_pulley_2x.png`** (80×64, gezeichnet 40×32): Eisenblock mit Rolle auf einem Holzarm, **Mauer links** (bei `side=left` spiegeln). Die linke Kante des Bildes sitzt auf der Mauerkante (x = Scharnier-x), das Bild ersetzt die bisherige Öse. **Kettenpunkt** (wo die Kette die Rolle verlässt) = (66, 44) im 2x-Bild, also `anchor_point()` = Bildursprung + (33, 22). Bildursprung so wählen, dass der Kettenpunkt genau bei Scharnier-y − `anchor_height` liegt. Mauer muss dort noch Fassade/Stein sein (der Test `chain_on_wall()` bleibt grün, prüft jetzt die linke Bildkante, nicht den Kettenpunkt).
    4. **Foto-Details aus Hochosterwitz, die schon drin sind:** Rollenblock aus schwarzem Eisen an einem Holzbalken (zwei Stück vor dem Tor, bei uns eines je Brücke), dünne rostbraune Kette, Bohlenbrücke mit Eisenplatten am Scharnier. **Nicht gezeichnet** (Ideen für später, Ralf entscheidet): Windenhaus als Holzaufbau über dem Tor (Holzplattform mit Geländer und Walmdach, darin Trommel mit Sperrrad), Torinschrift.
    5. Test (`tests/smoke_test.gd`): alle drei Bilder laden mit der erwarteten Größe, `anchor_point()` mit Bild liegt bei Scharnier-y − `anchor_height`, hochgeklappt und heruntergelassen ist die Spitze unverändert (Brücke bleibt begehbar, gleiche Kollision). Screenshot für Ralf: heruntergelassen und hochgeklappt.

28. ~~**Entspannter Modus: harmlose Gegner**~~ Erledigt 07.12.2026 (siehe „Spielmodi“). Abweichung: alte Spielstände im Modus relaxed
    hatten nie einen Wurf gespeichert (der Zweig übersprang ihn), der Schutz für leere Würfe ist trotzdem drin. (Ralf 06.12.2026, freigegeben). Heute hat `MODES["relaxed"]` `enemies: [0, 0]`, die Räume sind leer. Neu: gleiche Gegneranzahl wie im Anfänger-Modus, aber Berühren kostet nichts. Arnold wird einen Schritt zurückgeschubst und sagt etwas Freundliches. Draufspringen besiegt Läufer und Flieger weiter wie überall. Spinnen waren nie besiegbar (kein Sprungtreffer, siehe `spider.gd`) und bleiben es auch hier: sie sind nur harmlos und sagen „Ups“.
    1. **Neues Modus-Feld** in `GameState.MODES`: `"enemies_hurt": bool` (relaxed `false`, beginner `true`) und Zugriff `GameState.enemies_hurt()` (wie `hazards_cost_life()`). Relaxed bekommt `"enemies": [1, 4]` (wie beginner). Dokumentation des Feldes im Kommentar über `MODES`.
    2. **`room.gd` `setup_enemies`:** der Zweig „relaxed mode: never any enemies“ (`enemy_range()[1] == 0`) bleibt für Modi mit Obergrenze 0 bestehen (Zukunft), greift in relaxed aber nicht mehr. Die Gegner-Auswahl (Würfeln einmal pro Raum, gespeichert in `enemy_rolls`) läuft wie im Anfänger-Modus. Alte Spielstände im Modus relaxed haben keinen `enemy_rolls`-Eintrag oder einen leeren: einen leeren Eintrag **nicht** als „gewürfelt“ behandeln, sondern in relaxed neu würfeln, solange der Eintrag leer ist (sonst bleiben schon besuchte Räume leer). Sauber lösen und im Test prüfen.
    3. **`player.gd`:** `hit_by_enemy(heavy, from_x)` bekommt als zweiten Parameter die x-Position des Gegners (Vorgabe `NAN`: dann nach hinten, entgegen der Blickrichtung). Ist `GameState.enemies_hurt()` falsch: kein `player_hurt`-Signal, kein Leben-/Rüstungsverlust, keine Unverwundbarkeit mit Blinken, stattdessen **Schubser**: `_bump` (Zeit `BUMP_TIME` ca. 0,25 s), in der Zeit `velocity.x = BUMP_SPEED` (ca. 140 px/s) **weg vom Gegner**, Eingabe nach links/rechts wird in der Zeit ignoriert, Springen bleibt möglich; Der Schubser darf Arnold **nie in eine Grube, ins Wasser oder über eine Absturzkante** treiben: er wird nur geschoben, wenn unter dem Zielpunkt (Arnold + 35 px in Schubrichtung) Boden ist und keine Gefahr liegt, sonst nur Sprechblase und Ton. Leiter/Seil: wer klettert, wird nicht geschubst (Spruch ja). **Sperre** `BUMP_COOLDOWN` ca. 1,2 s, in der weder Schubser noch Spruch noch Ton erneut ausgelöst werden (sonst Dauerzucken, wenn Arnold einfach stehen bleibt). Ton: `arnold_bump` (kurz, weich, Platzhalter in `tools/make_placeholder_sounds.gd`, Zeile in `assets/audio/SOUNDS.md`), **nicht** `arnold_hit`.
    4. **Spinne und Flieger:** `spider.gd` und `flyer.gd` rufen bei Berührung `hit_by_enemy(...)` bzw. `touch_enemy(...)` auf: beide müssen jetzt die Gegner-x mitgeben (`global_position.x` des Körpers). Läufer ebenso in `touch_enemy` → `hit_by_enemy`. `touch_enemy` reicht `from_x` durch (`touch_enemy(bottom_y, from_x := NAN)`; Aufrufer in `walker.gd`, `flyer.gd` anpassen). Spinnen-Rüstungsbruch („heavy“) gilt nur im Anfänger-Modus.
    5. **Sprüche** (Sprechblase `say`, 160 px breit, kurz; reihum, nie zweimal dieselbe hintereinander; Funktion `static func bump_lines() -> Array` damit der Test sie prüft):
       | English (Code) | Deutsch (`de.po`) |
       |---|---|
       | `Oops!` | `Ups!` |
       | `Whoops. Sorry!` | `Hoppla. Entschuldigung!` |
       | `Excuse me!` | `Verzeihung!` |
       | `Pardon!` | `Pardon!` |
       | `Wrong delivery?` | `Falsche Lieferung?` |
       Alle in `translations/castle.pot` und `de.po`.
    6. **Menü, Texte:** in `scripts/menu.gd` heißt der Eintrag bisher „Relaxed – no enemies, infinite lives“. Neu: `Relaxed – friendly enemies, infinite lives` / Deutsch `Entspannt – freundliche Gegner, unendlich Leben`. Alten Eintrag aus `castle.pot`/`de.po` entfernen. In `game_over_screen.gd` steht „Without enemies met (relaxed) the enemy line is left out“ (Zeile ca. 132 und 148): die Zeile „Enemies defeated“ gilt jetzt auch in relaxed, wenn Gegner besiegt wurden; Kommentar und Logik prüfen (die Zeile nur weglassen, wenn es in diesem Spiel gar keine Gegner gab, nicht pauschal im Modus).
    7. **Doku:** `README.md` („Two modes: Relaxed (infinite lives, no enemies)“), `docs/DEVELOPMENT.md` (Tabelle „Game rules in one place“ nennt `MODES`, `enemies_hurt` ergänzen), `docs/TESTING.md` falls nötig, `assets/audio/SOUNDS.md`, in CLAUDE.md die Modus-Beschreibung. Alles Englisch (außer CLAUDE.md).
    8. **Tests (`tests/smoke_test.gd`),** vorhandene anpassen: die Abschnitte „No enemies in relaxed mode“ (ca. Zeile 525 und 796: Räume sind jetzt **nicht** leer, im Testraum sind alle Slots besetzt) auf das neue Verhalten umstellen. Neu: (a) in relaxed: Läufer berühren kostet kein Leben, `player_hurt` wird nicht gesendet, Arnold wird weg vom Gegner geschoben (`velocity.x` Richtung stimmt für Gegner links/rechts), (b) zweiter Kontakt innerhalb `BUMP_COOLDOWN` löst nichts aus, danach wieder, (c) Draufspringen besiegt Läufer und Flieger weiter, (d) Spinne in relaxed: kein Rüstungsverlust, kein Leben, Spruch erscheint, (e) im Modus beginner unverändert (Leben, Rüstung wie bisher), (f) `bump_lines()` hat fünf verschiedene Einträge, alle mit deutscher Übersetzung, (g) alter Spielstand relaxed mit leerem `enemy_rolls`-Eintrag bekommt Gegner (Punkt 2), (h) Schubser treibt Arnold nicht über eine Kante in eine Grube. Läuft der Test grün, Screenshot für Ralf: Arnold stößt an einen Läufer, Spruch in der Blase.

29. ~~**Modi „Advanced“ und „Expert“**~~ Gebaut 07.12.2026, Gegner-Stufen 08.12.2026 (siehe „Spielmodi“). **Offen:** Alle heutigen Plätze sind Anfänger-Plätze (38 Räume, 0 bis 3 Plätze); Ergänzt 08.12.2026: Stadtschloss 13 Fortgeschrittenen- und 16 Experten-Plätze, Burgruine je 22 (je Raum einer pro Stufe; Schlafgemach, Brunnenschacht und Schatzkammer bleiben bewusst leer). Ralf spielt an. (Ralf 06.12.2026, **erst nach Punkt 28**). Zwei weitere Einträge in `GameState.MODES`, reine Daten plus Menüeinträge; die Gegner-Logik aus Punkt 28 (`enemies_hurt`) wird weiter benutzt. Startwerte zum Einstellen (Ralf justiert nach dem Durchspielen, deshalb nur diese Zahlen in `MODES`, nirgends sonst):
    | id | `title` | `lives` | `hazards_cost_life` | `enemies_hurt` | `enemies` |
    |---|---|---|---|---|---|
    | `relaxed` | Relaxed | −1 | false | false | [1, 4] |
    | `beginner` | Beginner | 5 | true | true | [1, 4] |
    | `advanced` | Advanced | 3 | true | true | [2, 5] |
    | `expert` | Expert | 3 | true | true | [4, 8] |
    1. Reihenfolge im Menü: Relaxed, Beginner, Advanced, Expert (Reihenfolge der `MODES`-Schlüssel, Dictionary behält sie). Texte in `menu.gd` (Tabelle der Beschreibungen): `Advanced – 3 lives, more enemies` / `Fortgeschritten – 3 Leben, mehr Gegner`, `Expert – 3 lives, many enemies` / `Experte – 3 Leben, viele Gegner`; Titel `Advanced`/`Expert` in `castle.pot`/`de.po` (`Fortgeschritten`, `Experte`).
    2. `room.gd` würfelt `mini(randi_range(lo, hi), candidates.size())`: hat ein Raum weniger Slots als die Untergrenze, ist das heute schon sicher. **Prüfen:** wie viele Slots haben die Räume tatsächlich (Smoke-Test-Zeile oder Ausgabe: Raum, Slots), und die Zahlen in `MODES` notfalls danach anpassen. Ralf bekommt die Auswertung („Raum: n Slots“, wie viele Räume bei Expert voll besetzt sind).
    3. Die Rüstung-Regel, Zähler „Enemies defeated“ und Spielstände funktionieren modusunabhängig; Spielstände speichern die Modus-ID, unbekannte IDs fallen auf `DEFAULT_MODE` zurück (steht schon so in `save_manager.gd`, nur prüfen).
    4. Test: jeder Modus in `MODES` lässt sich im Menü wählen, `enemy_range()`/`lives`/`enemies_hurt()` liefern die Tabellenwerte, ein Spielstand lässt sich in jedem Modus speichern und laden. Doku (README „Two modes“ wird „Four modes“, `docs/DEVELOPMENT.md`) mitziehen.

30. ~~**Spinnen: wechselnde Geschwindigkeit**~~ Erledigt 07.12.2026 (siehe Architektur „Spinne“; Abweichung: die Zahl der Wechsel wird einmal gezogen, nur Schnitte und Faktoren werden bei zu hohem Tempo neu gezogen, sonst überwog „kein Wechsel“). (Ralf 06.12.2026). Bisher fahren Spinnen mit einer festen Geschwindigkeit (`speed` = 260 px/s) herunter und herauf. Neu: Die Geschwindigkeit wechselt **zufällig** innerhalb eines Durchlaufs (runter + wieder hinauf), **höchstens zweimal**, oft auch gar nicht. Beispiele: langsam, dann schnell, beim Hochfahren wieder langsamer; oder schnell, dann langsamer und langsam weiter; oder durchgehend gleich. Alles in `scripts/spider.gd`, kein Spielstand-Eintrag.
    1. **Bleibt unverändert** (wichtig, sonst bricht anderes): `cycle_time()` bleibt **konstant** (`wait_top + wait_bottom + 2·drop/speed`), damit `set_auto_phase()`, die Startphasen und `room.gd` (Spinnen nahe dem Eingang, `slot_allowed`) weiter stimmen. Die Wartezeit oben (`wait_top`) bleibt als Vorwarnung, die Wartezeit unten ebenfalls. `progress()` bleibt eine **reine Funktion der Zeit** (gleiche Zeit + gleiches Profil = gleiche Position), nichts wird per Zufall im laufenden Frame gewürfelt.
    2. **Profil statt fester Fahrt:** Die Fahrstrecke ist ein Weg von 0 bis 2 (runter 0..1, hinauf 1..2). Ein Profil teilt ihn in **1 bis 3 Abschnitte** (0, 1 oder 2 Wechsel), jeder Abschnitt hat einen Faktor aus `SPEED_FACTORS := [0.6, 1.0, 1.5]` (benachbarte Abschnitte verschieden). Wechsel dürfen irgendwo liegen, auch genau an der Wende unten; jeder Abschnitt mindestens 0,3 Weglängen. Die Zeit je Abschnitt ist Länge/Faktor; danach so **normieren**, dass die Gesamtfahrzeit wieder `2·drop/speed` ist (Faktoren mit einer Konstante skalieren). Ergibt die Normierung eine tatsächliche Geschwindigkeit außerhalb von 0,5 bis 1,6 × `speed`, Profil neu ziehen (feste Obergrenze, damit nichts unfair schnell wird).
    3. **Zufall:** Anzahl der Wechsel gewichtet 0 : 1 : 2 = 2 : 3 : 3 (also öfter mal gleichmäßig). Das Profil gilt **pro Zyklus** (Zyklusnummer = `floori((_time + phase) / cycle_time())`) und wird deterministisch aus `hash(_seed, Zyklusnummer)` erzeugt (`RandomNumberGenerator` mit diesem Seed, **nicht** `GameState.rng`, damit seedbare Tests nicht verschoben werden). `_seed` wird in `_ready()` einmal mit `randi()` gesetzt; Tests dürfen ihn setzen. Profile pro Zyklus werden gecacht (Dictionary oder letzter Zyklus), nicht pro Frame neu berechnet.
    4. **Schalter:** `@export var steady: bool = false` (Spinne fährt wie früher gleichmäßig, für gezielte Rätselräume und Tests). Standard ist dynamisch für alle Spinnen.
    5. **Reine Funktionen** für den Test: `static func make_profile(seed: int, cycle: int) -> Array` (Abschnitte mit Länge und Faktor, Summe der Längen 2, Gesamtzeit nach Normierung = `2·drop/speed` bei Basis 1) und `static func path_at(profile: Array, u: float) -> float` (Zeitanteil u in 0..1 → Weg 0..2); `progress()` benutzt sie (Weg ≤ 1: Fortschritt = Weg, sonst 2 − Weg). Die Wartephasen bleiben in `progress()` wie bisher.
    6. **Kommentar am Dateikopf** (`## Spider on a thread: …fully predictable`) anpassen: vorhersehbar innerhalb eines Zyklus, das Tempo wechselt von Zyklus zu Zyklus.
    7. **Tests (`tests/smoke_test.gd`):** die Prüfungen um Zeile 540 („spider starts at the top“, „after waiting and dropping it is at the bottom“) nutzen `steady = true`, damit sie unverändert gelten. Neu: (a) `make_profile` für 200 Seeds: 1 bis 3 Abschnitte, Summe der Längen = 2, nie mehr als 2 Wechsel, benachbarte Faktoren verschieden, Geschwindigkeit überall in 0,5 bis 1,6, Gesamtzeit konstant, (b) alle drei Wechselzahlen (0, 1, 2) kommen vor, (c) `progress()` ist stetig (kein Sprung zwischen zwei Frames, Schritt ≤ Geschwindigkeitsgrenze × Frame), erreicht 0 oben und 1 unten, (d) gleiche Zeit und gleicher Seed = gleicher Wert, (e) `cycle_time()` ist mit und ohne `steady` gleich, (f) mehrere Spinnen im Raum behalten ihre verteilten Phasen. Screenshot-Reihe oder kurze Beschreibung für Ralf: drei Zyklen einer Spinne mit verschiedenen Profilen.

32. ~~**Zwei Kuriositäten: Steinschwein und Kürbiskissen**~~ Erledigt 08.12.2026 (Kürbiskissen im Schlosshof `palace_courtyard` auf dem Boden zwischen Brunnen und Kuh, Steinschwein im Torhaus `ruin_gatehouse`, dafür liegt der Zinnbecher im Äußeren Hof). (Ralf 08.12.2026, freigegeben, klein, ein Commit). Die Bilder liegen vor (Gemini, zugeschnitten): `assets/items/stone_pig_64.png`/`_32.png` und `assets/items/pumpkin_cushion_64.png`/`_32.png`, Lizenzzeilen stehen. Nichts neu zeichnen. Beide sind reine Sammelstücke (`kind: curiosity`), wie die Gummiente.
    1. **`GameState.ITEMS`** (englisch, wie alle Texte; Titel und Text sind Übersetzungsschlüssel):
       | id | `title` | `text` | Deutsch Titel | Deutsch Text |
       |---|---|---|---|---|
       | `stone_pig` | `Stone Pig` | `Heavy for its size. Smug, too.` | `Steinschwein` | `Schwer für seine Größe. Und selbstzufrieden.` |
       | `pumpkin_cushion` | `Pumpkin Cushion` | `Too comfy to be a vegetable.` | `Kürbiskissen` | `Zu bequem für ein Gemüse.` |
       Beide Einträge je `"kind": "curiosity"`. Titel und Text in `translations/castle.pot` und `de.po` (vier neue Einträge je Sprache).
    2. **Raum: Bro entscheidet** (Ralf: „Raum ist egal“). Je eines **pro Gebäude** oder beide in einem, wo es zum Raum passt (Vorschlag, nicht bindend: das Kissen in einen Wohn- oder Schlafraum, das Schwein in einen Garten oder Hof; die Anzahl der Kuriositäten pro Gebäude steigt dadurch, `curiosity_total` zählt automatisch mit). Regeln wie für alle Gegenstände: Objektzeile `item <Name> at=Spalte,Zeile id=stone_pig` (bzw. `pumpkin_cushion`) in der **Skizze** (zur Dokumentation) **und** in der `.tscn` des Raums (Quelle der Wahrheit, nicht `--replace`), mindestens 6 Kacheln waagerecht von jedem Spawn weg (bei gleicher Höhe), nicht auf einem Pflichtweg versteckt und nirgends so, dass jemand ohne Sprung nicht hinkommt; erreichbar im normalen Spiel, nicht hinter einem Rätsel, das nur für sie gelöst werden müsste; nicht im gleichen Raum wie eine andere Kuriosität, wenn vermeidbar. Bro nennt Ralf am Ende, in welchen Räumen sie liegen.
    3. **Tests** (`tests/smoke_test.gd`, `test_curiosities` und die Reichweitenprüfung): die Schwellen (`>= 10` Stadtschloss, `>= 12` Ruine) auf die neue Anzahl anheben, wo eines in ein Gebäude kommt; beide Items haben Titel, Text und beide Bilder (`_64`, `_32`) in der erwarteten Größe, beide Übersetzungen (de.po) existieren, beide sind für den Spieler erreichbar (die bestehende Erreichbarkeitsprüfung deckt Gegenstände schon ab: prüfen, dass sie sie wirklich einbezieht).
    4. **Doku:** `docs/DEVELOPMENT.md` und README brauchen keine Änderung (Items sind schon allgemein beschrieben). In CLAUDE.md die Einträge „Steinschwein“ und „Kürbiskissen“ bei „Ideen für später“ löschen, wenn dies erledigt ist (nicht davor). Bild-Prüfung für Ralf: je ein Screenshot der beiden Gegenstände auf dem Boden und im Inventar.

33. ~~**Kuriosität: DVD „Alpenklinik Dr. Leitner“**~~ Erledigt 08.12.2026 (auf dem Dach des Bergfrieds `ruin_keep_upper`, unter der Holzplattform, neben dem Erste-Hilfe-Täschchen). (Ralf 08.12.2026, Text freigegeben, klein, ein Commit). Das Bild liegt vor (von Claude gezeichnet): `assets/items/dvd_case_64.png`/`_32.png`, Lizenzzeile steht. Nichts neu zeichnen. Reines Sammelstück (`"kind": "curiosity"`), wie Steinschwein und Kürbiskissen aus Auftrag 32.
    1. **`GameState.ITEMS`** (englisch, Titel und Text sind Übersetzungsschlüssel):
       | id | `title` | `text` | Deutsch Titel | Deutsch Text |
       |---|---|---|---|---|
       | `dvd_case` | `DVD: Alpine Clinic Dr. Leitner` | `Season 14. Good thing I don't need a doctor right now.` | `DVD: Alpenklinik Dr. Leitner` | `Staffel 14. Gut, dass ich gerade keinen Arzt brauche.` |
       Titel und Text in `translations/castle.pot` und `de.po` (zwei neue Einträge je Sprache). Die Serie ist erfunden, nichts an Titel oder Text auf eine echte Serie anpassen.
    2. **Raum: Bro entscheidet**, wie bei Auftrag 32 (Ralf: Raum ist egal). Passend wäre ein Wohn- oder Aufenthaltsraum (Fernseher-Gag), nur ein Vorschlag. Dieselben Regeln wie für alle Gegenstände: Objektzeile `item <Name> at=Spalte,Zeile id=dvd_case` in der **Skizze** und in der `.tscn` des Raums (Quelle der Wahrheit, nicht `--replace`), mindestens 6 Kacheln waagerecht von jedem Spawn weg (bei gleicher Höhe), nicht auf einem Pflichtweg versteckt, erreichbar im normalen Spiel, möglichst nicht im selben Raum wie eine andere Kuriosität. Bro nennt Ralf am Ende den Raum.
    3. **Tests** (`tests/smoke_test.gd`, `test_curiosities` und die Reichweitenprüfung): Schwelle des betroffenen Gebäudes um eins anheben; `dvd_case` hat Titel, Text und beide Bilder in der erwarteten Größe, die deutschen Übersetzungen existieren, der Gegenstand ist erreichbar.
    4. **Doku:** README und `docs/DEVELOPMENT.md` brauchen keine Änderung. Den Eintrag „DVD mit einer Arztserie“ bei „Ideen für später“ löschen, wenn dies erledigt ist (nicht davor). Zur Prüfung für Ralf: je ein Screenshot des Gegenstands auf dem Boden und im Inventar.

34. ~~**Kuriositäten werden pro neuem Spiel ausgelost**~~ Erledigt 09.12.2026 (Abweichungen mit Ralf: Spanne nach der Zahl der auslosbaren Kuriositäten statt der Räume; Posthorn und Zettel `always`; Kennung ist die Abhol-id `<room_id>/<Knotenname>` wie bei `collected_items`). (Ralf 08.12.2026, freigegeben, ein Commit). Es gibt langsam viele Gimmicks, und volle Räume verlieren ihren Reiz. Darum: **Pflichtgegenstände und Gruppen sind immer im Spiel**, **nur Gegenstände mit `"kind": "curiosity"` werden gewürfelt**.
    1. **Was nie gewürfelt wird:** alles, was nicht `curiosity` ist (`part`, `tool`, `food`, `heal`), also Haken, Hebel, Klappstuhl, Benzin, Feuerzeug, Holz und so weiter. Auch deren Räume und Objektzeilen bleiben unverändert. Gehört einmal eine Kuriosität zu einer Gruppe, die zusammen auftauchen muss (derzeit keine), bekäme sie ein Feld `"always": true` in `ITEMS` und würde nie ausgelost. Nicht bauen, nur wenn es nötig wird.
    2. **Auslosung bei jedem neuen Spiel** (dort, wo `GameState` den Spielstand zurücksetzt, neben `collected_items = []`): Für jedes Gebäude gibt es die Menge der **Kandidaten** (alle `curiosity`-Objektzeilen in dessen Räumen, das ist die heutige `curiosity_total`). Sei `R` die Zahl der Räume des Gebäudes (`room_counts()`), `N` die Zahl der Kandidaten. Dann wird `k` zufällig gewählt, gleichverteilt in `[ceil(R/2), R]`, **begrenzt auf `N`** (und nie unter 1, wenn `N >= 1`), und dann werden `k` der `N` Kandidaten zufällig gezogen. Das Testgebäude (`test`) lost nicht: dort sind immer alle aktiv. Die Spanne steht als Konstanten oben in der Datei (zum Beispiel `CURIOSITY_MIN_FACTOR := 0.5`, `CURIOSITY_MAX_FACTOR := 1.0`, mal `R`), damit Ralf später nachstellen kann. **Hinweis:** Ralf hat „bei x Räumen von x/2 bis x“ gesagt. Ob `x` die Raum- oder die Kandidatenzahl sein soll, war offen; hier gilt die Raumzahl, weil damit die Dichte pro Raum zwischen 0,5 und 1 liegt. Bro sagt Ralf am Ende, wie viele Räume, Kandidaten und gezogene Gegenstände jedes Gebäude hat, damit er die Spanne bei Bedarf ändern kann.
    3. **Gespeichert:** Das Ergebnis ist eine Liste (Schlüssel `active_curiosities`, Array von Kennungen aus Raum und Gegenstands-id, zum Beispiel `"palace_courtyard:pumpkin_cushion"`; zwei gleiche Gegenstände in zwei Räumen müssen unterscheidbar bleiben) und steht **im Spielstand** (`to_dict` und `from_dict`, `save_manager.gd`). Ein geladener Spielstand hat dieselben Gegenstände wie vorher. **Alte Spielstände ohne den Schlüssel:** alle Kuriositäten aktiv (nichts verschwindet nachträglich, `collected_items` bleibt gültig). Beim Neustart nach einem Tod (derselbe Durchgang) nicht neu würfeln, nur bei „Neues Spiel“.
    4. **Wirkung im Raum:** Eine Kuriosität, die nicht in `active_curiosities` steht, wird beim Betreten des Raums nicht erzeugt (nicht nur versteckt: kein Treffer, kein Bild, keine Prüfung auf Erreichbarkeit zur Laufzeit). Die Raumdateien (`.tscn`, Skizzen) ändern sich **nicht**. Bereits eingesammelte Kuriositäten bleiben eingesammelt.
    5. **Zählung und Anzeige:** `curiosity_total(building)` (Menü, Karte, Statistik) zählt künftig nur die **ausgelosten** Kuriositäten, damit „x von y“ stimmt. Die Zahl der Kandidaten bekommt eine neue Funktion `curiosity_candidates(building)`. Die Anzeige muss nicht erklären, dass gewürfelt wurde. Wirkt sich auf Abschlussanzeige und Statistik aus: die Gesamtzahl kann von Spiel zu Spiel anders sein, das ist gewollt.
    6. **Tests** (`tests/smoke_test.gd`): Die bestehenden Schwellen (`>= 10` Stadtschloss, `>= 17` Ruine) prüfen jetzt `curiosity_candidates`, nicht mehr `curiosity_total`. Neue Tests mit **festem Seed** (der Zufallszahlengenerator für die Auslosung muss sich von außen setzen lassen): `k` liegt immer in `[ceil(R/2), min(R, N)]`; alle gezogenen sind gültige Kandidaten ohne Doppelte; alle Nicht-Kuriositäten sind unberührt; `test` hat alle aktiv; ein Spielstand speichern und laden gibt dieselbe Liste; ein alter Spielstand ohne `active_curiosities` hat alle aktiv; ein nicht gezogener Gegenstand wird im Raum nicht erzeugt, ein gezogener schon; über mehrere Seeds kommen unterschiedliche Auswahlen vor (kein fester Satz).
    7. **Doku:** `docs/DEVELOPMENT.md` (Abschnitt über Gegenstände und Spielstand: Pflicht und Kuriosität, die Auslosung, `active_curiosities`, die Konstanten, der Seed für Tests) und `tools/export/README-PLAYER.txt` (englisch und deutsch, ein Satz: in jedem neuen Spiel liegen andere Kleinigkeiten herum, nicht alle sind in jedem Spiel dabei). CLAUDE.md: Hinweis bei der Architektur, dass nur `curiosity` ausgelost wird. Bro schaut selbst, wo `curiosity_total` noch in alter Bedeutung benutzt wird (menu.gd, map_view.gd).

35. ~~**Schule: Texturen liegen vor (nur ablegen, noch nichts bauen)**~~ Erledigt 12.12.2026 (51 Texturen und 60 Türbilder importiert und geladen; dabei `auto` bei Türen nach Burg und Schule getrennt, sonst hätten die 15 Schultüren jede Burgtür neu ausgelost). (Ralf 11.12.2026, freigegeben „erstmal alles rein“; ob zu hell oder zu dunkel, entscheidet Ralf erst im Spiel). Die Kacheln für das geplante Schulgebäude (Idee „Altes Schulgebäude, das saniert wird“) liegen als 640×448-Texturen in drei Tonstufen (`_light`, `_mid`, `_dark`) unter `assets/tiles/src/`, genau wie `stone_*`: Außen aus Ralfs Fotos (`school_brick`, `school_waschbeton`, `school_white_tiles`, `school_hex_pavers`, `school_yardconcrete`, `school_asphalt`, `school_woodchips`, `school_tarp`), innen erfunden und schlicht (`school_plaster`, `school_linoleum`, `school_wc_tiles`, `school_ceiling`, `school_blackboard`, `school_wood`). Lizenzzeilen stehen, Skripte `tools/art/make_school_textures.py` und `make_interior_textures.py`, `quilt.py` hat einen kleinen Fix (negative Fehlerwerte). **Aufgabe für Bro jetzt nur:** (1) Godot importieren lassen (`.import`-Dateien entstehen), prüfen, dass alle 42 Texturen ohne Fehler laden; (2) in `tools/art/README.md` zwei Zeilen zu den neuen Skripten ergänzen. **Nicht** bauen: das Gebäude, die Räume und der Shader-/Tonstufen-Mechanismus für ein zweites Texturset kommen mit dem späteren Schul-Auftrag (dann mit Ralfs Freigabe der Raumliste). Die Idee im Abschnitt „Ideen für weitere Gebäude“ bleibt stehen. **Nachtrag 11.12.2026:** Dazu liegen jetzt 9 weitere Texturen für die Turnhalle (außen, aus Ralfs Fotos) unter `assets/tiles/src/`: `school_gym_fascia_*` (braunes Fassadenband), `school_gym_panel_*` (weiße Paneele), `school_gym_glow_*` (leuchtende Riffelwand), Skript `tools/art/make_gym_textures.py`, Lizenzzeilen stehen. In Punkt (1) also **51** statt 42 Texturen prüfen, in Punkt (2) eine **dritte** README-Zeile für `make_gym_textures.py`. Der Plan für das Gebäude steht jetzt im Abschnitt „Gebäude 3: Schule“ (Aufträge 36 bis 41); Auftrag 35 bleibt trotzdem nur „ablegen und prüfen“.

36. ~~**Schule: Schul-Look (Texturen-Mechanismus)**~~ Erledigt 12.12.2026 (siehe Architektur „Raumthemen“). Abweichungen nach Rücksprache mit Ralf: statt einer Zeile `style:` mit Leerwert = Burg zwei echte Felder `theme` und `look` (englische Ids `new`, `old`, `shell`, `cellar`, `sanitary`, `gym`, `outside`, `yard`, `site` statt neu/alt/roh …; außen drei Varianten für verschiedene Böden), Testraum `test_school` statt `school_look` (ein Raum hat ein TileSet; die anderen Varianten im Inspector umstellen, Screenshots aller neun für Ralf), gerade Kanten für die Schule. Zuordnung der Texturen in `themes.json`, Ralf entscheidet nach dem Anspielen. (nach 35, Plan von Ralf 11.12.2026, Abschnitt „Gebäude 3: Schule“, „Auftrag 36“). **Zuerst Ralf den Vorschlag machen, dann bauen.** Zweites Texturset (`school_*`) für das neue Gebäude, Raum-Zeile `style:`, Testraum `school_look`. Gebäude-Eintrag erst mit Auftrag 37.

37. **Schule, Teil 1: Außen und Einstieg (8 Räume)** (gebaut 12.12.2026, siehe Architektur „Schule“; Ralf spielt an) (nach 36, Abschnitt „Gebäude 3: Schule“, „Auftrag 37“). Vorplatz, Schulhof, Baustellenhof, Schulgarten, Gerüst, Lehrerzimmer, Sekretariat, Treppenhaus; Hebel mit Laufsteg, gelber und blauer Schlüssel; Gebäude-Eintrag `school` (Menü nur in Debug-Builds, bis Auftrag 41 fertig ist).

38. **Schule, Teil 2: Erdgeschoss (8 Räume)** (gebaut 12.12.2026, siehe Architektur „Schule“; Ralf spielt an) (nach 37, „Auftrag 38“). Foyer (Haupteingang nur von innen), Flur EG, Bücherei, Mensa, Aula, Turnhalle mit Medizinball, Geräteraum mit Laterne, Fahrradkeller; Wippe im Schulhof; roter Schlüssel.

39. **Schule: Sondertür und Cuttermesser** (gebaut 12.12.2026, siehe Architektur „Türen“ und „Werkzeuge“; dazu `treasure.picture` für die Glocke; Ralf spielt `test_school` an) (nach 38, „Auftrag 39“). Neuer Baustein (Band durchschneiden), **zuerst Ralf den Vorschlag machen**. Cuttermesser-Bild liegt vor (`assets/items/cutter_*.png`).

40. **Schule, Teil 3: Obergeschoss und Dach (8 Räume)** (gebaut 12.12.2026, siehe Architektur „Schule“; Ralf spielt an) (nach 39, „Auftrag 40“). Flur OG, drei Klassenzimmer-Stile, Physik, WC, Dachboden, Dach mit Schulglocke (Ziel; Bild liegt vor, `assets/props/school_bell*.png`).

41. **Schule, Teil 4: Keller und Abschluss (6 Räume)** (gebaut 12.12.2026, siehe Architektur „Schule“; `school` im Menü freigegeben, Ralf spielt das Gebäude durch) (nach 40, „Auftrag 41“). Kellerflur, Heizungskeller, Hinterm Kessel (dunkel, grüner Schlüssel), Archiv, Tiefes Archiv (dunkel), Werkstatt mit Cuttermesser; Erreichbarkeitstest für das ganze Gebäude; `school` im Menü freigeben.

42. **Schule: Hintergrund** (erledigt 12.12.2026: sechs Außenräume `backdrop: school`, der Smoke-Test prüft es; die Innenräume zeigen schon seit Auftrag 36 Schul-Texturen statt der Burg-Putzfläche, kein weiterer Umbau) (Ralf 12.12.2026, klein, unabhängig von 37 bis 41, Abschnitt „Gebäude 3: Schule“, „Auftrag 42“). Außenräume der Schule bekommen `backdrop: school` (Wolkenhimmel, Bild liegt vor), Innenräume einen ruhigen Schul-Hintergrund statt der Burg-Putzfläche (**zuerst Ralf den Vorschlag machen**).

43. ~~**Schule: feinere Backstein-Kacheln**~~ Erledigt 12.12.2026 (importiert, kachelt nahtlos, Screenshots an Ralf). (Ralf 12.12.2026, klein, unabhängig von allem anderen, „Auftrag 43“). Ralf waren die Ziegel der Schulgebäude zu groß und grobschlächtig, die Burg ist filigraner. Claude hat `assets/tiles/src/school_brick_<light|mid|dark>.png` neu gebaut (Ziegel jetzt ca. 25 px breit statt 80, keine schwarzen Fehlstellen, heller und satter; mid/dark sind 0,78/0,58 von light). **Aufgabe für Bro:** (1) Godot die drei Texturen neu importieren lassen und prüfen, dass sie laden und in allen Räumen mit `school_brick` (Fassaden, Keller, Rohbau; siehe Stiltabelle) nahtlos kacheln, kein sichtbares Raster; (2) einen Screenshot eines Außenraums (z. B. `school_forecourt`) und eines Kellerraums an Ralf geben: passt der Helligkeitsabstand zu den Tonstufen, bleiben Arnold und Gegner gut lesbar (die neue Textur ist unruhiger als die alte, sie hat viele kleine Fugen)? Wenn Arnold darauf untergeht, **nicht** selbst umbauen, sondern Ralf fragen; (3) in `tools/art/README.md` eine Zeile zu `clean_school_brick.py` ergänzen (macht Flecken weg, hellt auf, leitet mid/dark ab; läuft nach `make_school_textures.py brick`), die Lizenzzeile in `assets/LICENSE-ASSETS.md` nennt das Skript dazu. Andere Schul-Texturen (`school_waschbeton` u. a.) bleiben vorerst unverändert; falls Ralf sie im Spiel auch zu grob findet, kommt ein eigener Auftrag.

44. ~~**About-Seite („About this game“) und neue Credits-Zeilen**~~ Erledigt 17.12.2026 (siehe Architektur „About-Seite“; die Texte sind noch Platzhalter). (Ralf 16.12.2026, klein, unabhängig von allem anderen, „Auftrag 44“). Eine Infoseite im Hauptmenü mit zwei kurzen Absätzen (Wie ist das Spiel entstanden, warum), dazu ein Credits-Block mit den Namen. **Ralf schreibt den eigentlichen Text selbst**, Claude liefert nur Platzhalter; der Text muss sich ohne Codeänderung austauschen lassen. **Aufgabe für Bro:** (1) **Menüpunkt `About`** im Hauptmenü (Reihenfolge: nach den Optionen, vor `Quit`, falls es dort so steht; sonst Bro schlägt es kurz vor), öffnet eine Seite im Stil der anderen Menüs: Überschrift `Castles and Things` mit dem Untertitel `Arnold Takes a Walk`, darunter der About-Text (scrollbar, falls er länger wird), darunter die Namenszeilen (siehe 3), unten ein `Back`-Knopf, Esc geht zurück. Die Credits-Animation (`credits_overlay.gd`) bleibt unverändert und wird hier **nicht** wiederverwendet, die Seite ist ein ruhiger statischer Text. (2) **Der Text liegt in Dateien, nicht im Quellcode:** `assets/ui/about_en.txt` und `assets/ui/about_de.txt`, je Absatz durch eine Leerzeile getrennt, reiner Text ohne Formatierung. Die Seite lädt die Datei zur **eingestellten Sprache** des Spielers (siehe Sprachwahl im Optionenmenü); fehlt die Datei der Sprache, nimm `about_en.txt`; fehlt auch die, zeigt die Seite nur die Namenszeilen, ohne Fehler. Der Text wird **nicht** per gettext übersetzt (zwei Dateien reichen, Ralf pflegt beide). Beim Windows-Export `assets/ui/about_*.txt` in die Filter für Nicht-Ressourcen aufnehmen, wie schon `credits.txt`. (3) **Namenszeilen** (englisch, wie die Credits, nicht übersetzt, kommen auch unter den About-Text): `Game design: Ralf Geschke` / `Music: Ralf Geschke, made with Suno AI` / `Visuals: Gemini and scripts` / `Code: Claude Code` / `Engine: Godot`. **`assets/ui/credits.txt` ebenso umstellen:** der Block `Concept: Ralf Geschke` wird zu `Game design: Ralf Geschke`; die übrigen Blöcke bleiben, `Engine: Godot` darf als neuer Block dazu (kein Auftrag, die Credits-Animation ändert sich sonst nicht). In `README.md` (Abschnitt „Licence and credits“) und im Verweis auf die Credits in `assets/LICENSE-ASSETS.md`, falls dort „Concept“ steht, dasselbe: `Concept` wird `Game design`. (4) **Platzhaltertexte** zum Start, Ralf überschreibt sie: `about_en.txt`: Absatz 1 `[About text, paragraph 1: what this game is and why it exists. Ralf writes this.]`, Absatz 2 `[About text, paragraph 2: how it was made, and who helped. Ralf writes this.]`; `about_de.txt` entsprechend deutsch (`[About-Text, Absatz 1: Was das Spiel ist und warum es das gibt. Schreibt Ralf.]` und `[About-Text, Absatz 2: Wie es entstanden ist und wer geholfen hat. Schreibt Ralf.]`). Die Platzhalter stehen bewusst in eckigen Klammern, damit man sie nicht übersieht; ein Test sorgt **nicht** dafür, dass sie verschwinden. (5) **Test:** Parser/Lader als reine Funktion (Absätze trennen, Leerzeilen am Rand ignorieren, leere oder fehlende Datei ergibt keine Absätze, Rückfall auf Englisch); Smoke-Test: Seite öffnet und schließt sich, auch wenn beide Textdateien fehlen. Keine neue Grafik nötig.

45. ~~**Schule: Gerüst, Fassade hinter den Leitern**~~ Erledigt 17.12.2026 (siehe Architektur „Rückwand“; Abweichung: Skizzenzeile mit `at` und `size` wie beim Gitter statt `rect`). (Ralf 16.12.2026, klein, „Auftrag 45“). Im Raum `school_scaffolding` (Außenraum, `backdrop: school`) sind die Leitern senkrechte Schächte im Wandblock `W`; durch diese offenen Zellen scheint der Wolkenhimmel, mitten in der Fassade. Das sieht falsch aus: Hinter dem Gerüst muss **Fassade** sein, Himmel nur oben über der Dachkante. Die Ansicht (Gerüst an der Backsteinwand) gefällt Ralf sonst, **nicht umbauen**. **Ralf 16.12.2026 dazu:** Die vordere Mauer des Gerüst-Raums ist ihm schon jetzt **zu dunkel**; wenn dahinter noch etwas Dunkleres kommt, wird es zu finster. Also **zuerst die vordere Mauer aufhellen** (für diesen Raum die nächsthellere Tonstufe der Fassadentextur, `light` statt der bisherigen, oder bei Bedarf leicht heller getönt; Bro prüft im Screenshot, dass Arnold, Gegner und die Münzen davor trotzdem gut lesbar bleiben), **dann** die dunklere Rückwand dahinter. Der Abstand soll sichtbar sein, ohne dass es düster wird: Vorderwand hell bis mittel, Rückwand eine Stufe dunkler, nicht schwarz. **Aufgabe für Bro:** (0) Vordere Mauer `W` im Raum `school_scaffolding` aufhellen (s. o.); prüfen, ob die anderen Schul-Außenräume mit derselben Fassade zu dunkel sind, und melden, nicht ändern. (1) Hinter allen **nicht festen** Zellen der Fassadenzone (im Raum Zeilen 2 bis 19, Spalten 1 bis 38; die Leiterschächte `H`, die Deck-Zeilen `=` und jede Lücke dazwischen) eine **Fassaden-Rückwand** zeichnen: `school_brick` in der Tonstufe `mid` oder `dark`, je nachdem, was nach dem Aufhellen der Vorderwand passt (die neue feine Textur; Leiter, Decks und Arnold davor müssen gut lesbar bleiben; die Rückwand soll **etwas dunkler als die Vorderwand** sein, wie eine Wand im Schatten des Gerüsts, aber **nicht** dunkel im Sinn von finster). Der Himmel (`backdrop_school.png`) bleibt sichtbar in den Zeilen 0 und 1 und über offenen Rändern. (2) **Mechanismus: Bro schlägt kurz vor, bevor er baut** (Vorschlag: eine Hintergrund-Ebene hinter den Spielzellen, die im Außenraum bisher nur für `backdrop` genutzt wurde, und eine Skizzenzeile wie `backwall rect=1,2,38,19 texture=school_brick tone=dark`; **so gebaut, dass andere Räume sie auch nutzen können**, damit nicht jeder Raum eine Sonderlösung braucht). (3) **Prüfen, ob andere Schul-Außenräume dasselbe Problem haben** (`school_building_yard`, `school_roof`, `school_forecourt`: Stellen, an denen der Himmel durch Schächte oder Lücken in einer Wand scheint) und dort die Rückwand ebenfalls setzen; die Liste dieser Räume an Ralf melden. (4) Das gilt auch für die **Burgruine**, falls dort Ähnliches vorkommt; nur melden, nicht ändern. Screenshot des Gerüsts (Leiter unten, Leiter oben) vorher und nachher an Ralf. Ein Smoke-Test für den neuen Skizzenbefehl (Zeile wird gelesen, Rechteck außerhalb des Raums gibt eine klare Fehlermeldung); keine neue Grafik nötig.

Offen bei der Grafik: Lesbarkeit von Arnold vor dem Hintergrund später nochmal ansehen (siehe Architektur, „Aussehen
der Figur“), bleibt erstmal so.

Grafik läuft nach Bedarf parallel (Technik und Stil stehen: gemalt). Arnold, Türen, Gegner, Gegenstände, Kacheln und der Außenbereich
haben echte Grafik. Offen: Außenbereich im Stadtschloss, Abendstimmung für außen.

## Umgang miteinander

Ralf schätzt Direktheit, Humor und Einfachheit. Ehrliche Einschätzungen sind erwünscht,
auch wenn eine Idee Aufwand oder Risiko hat.
