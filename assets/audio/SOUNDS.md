# Sound-Einkaufsliste für Ralf

Wird aus der Tabelle in `CLAUDE.md` („Liste der Soundeffekte“) erzeugt (Stand 20.11.2026). Abhaken, wenn die Datei in `assets/audio/sfx/` liegt. Dateiname = `id` (mit Varianten `<id>_1.wav`, `<id>_2.wav`), WAV, mono, 44,1 kHz, 16 Bit, Spitze ca. -3 dB. Jede Datei bekommt eine Zeile in `assets/LICENSE-ASSETS.md`.

## Priorität 1 (zuerst)

- [ ] `arnold_land_heavy` ×4: Landung nach hohem Sprung (ab 4 Kacheln) (0,3 bis 0,6 s; Arnolds Stimme (V)) – kurzes "uff" oder "hmpf" mit Seufzer
- [ ] `arnold_fall_hurt` ×3: Sturz, Leben verloren (1,0 bis 1,5 s; Arnolds Stimme (V)) – Aufprall-"uuuff" und langes Ausatmen mit Stöhnen
- [ ] `arnold_get_up` ×2: Aufstehen nach dem Liegen (0,4 bis 0,8 s; Arnolds Stimme (V)) – Anstrengungs-"hmpf" oder "puh"
- [ ] `arnold_hit` ×3: Gegnertreffer (0,2 bis 0,4 s; Arnolds Stimme (V)) – kurzes erschrockenes "au" oder "hey"
- [ ] `arnold_bump` ×2: an einen freundlichen Gegner gestoßen, Modus Entspannt (0,2 bis 0,4 s; Arnolds Stimme (V)) – weiches, überraschtes "oh" oder "hups", nie Schmerz
- [ ] `land_soft` ×4: normale Landung (0,1 bis 0,2 s; Bewegung (F)) – Schuhsohle auf Stein, dumpf
- [ ] `land_heavy` ×3: Landung nach hohem Fall (0,3 bis 0,5 s; Bewegung (F)) – schwerer Aufprall, Rucksack klappert
- [ ] `ladder_step` ×4: pro Sprosse beim Klettern (0,1 bis 0,2 s; Bewegung (F)) – Tapsen oder Klopfen auf Holz
- [ ] `coin` ×3: Münze eingesammelt (0,2 bis 0,5 s; Dinge und Türen (F oder L)) – weiches metallisches Klingeln
- [ ] `key_pickup` ×2: Schlüssel eingesammelt (0,5 bis 1,0 s; Dinge und Türen (F oder L)) – Schlüsselbund, positiv
- [ ] `item_pickup` ×3: Gegenstand eingesammelt (0,3 bis 0,6 s; Dinge und Türen (F oder L)) – kleines freundliches Klimpern oder Rascheln
- [ ] `posthorn` ×2: Posthorn benutzt (0,8 bis 1,5 s; Dinge und Türen (F oder L)) – kurze Posthorn-Fanfare, drei Töne (Signature-Gag, ggf. von Ralf selbst gespielt)
- [ ] `door_open` ×3: Tür öffnet, Raumwechsel (0,6 bis 1,2 s; Dinge und Türen (F oder L)) – langes Quietschen, Holztür
- [ ] `door_locked` ×2: Tür verschlossen (0,3 bis 0,6 s; Dinge und Türen (F oder L)) – Klinke rütteln, dumpf
- [ ] `door_unlock` ×2: Schlüssel passt (0,5 bis 0,9 s; Dinge und Türen (F oder L)) – Schlüssel im Schloss drehen, Klick
- [ ] `secret_wall` ×2: Geheimgang geht auf (1,2 bis 2,0 s; Dinge und Türen (F oder L)) – tiefes Steinschleifen, Rumpeln
- [ ] `lever_pull` ×3: Hebel gezogen (0,4 bis 0,8 s; Dinge und Türen (F oder L)) – metallisches Klonk, Zahnrad-Ratschen
- [ ] `water_splash` ×3: ins Wasser gefallen (0,5 bis 1,0 s; Gefahren und Gegner (F oder L)) – Platsch
- [ ] `pit_fall` ×2: in die Grube gefallen (1,0 bis 1,5 s; Gefahren und Gegner (F oder L)) – absteigendes Pfeifen, fernes Dumpf
- [ ] `enemy_stomp` ×3: Gegner besiegt (0,2 bis 0,4 s; Gefahren und Gegner (F oder L)) – Quetsch-"Plopp" mit Feder
- [ ] `life_lost` ×1: Leben verloren (1,0 bis 1,5 s; Spielablauf und Menü (S, kurze Motive eher aus Synth als aus Aufnahme)) – kurzes absteigendes Synth-Motiv
- [ ] `ui_move` ×1: Menü bewegen (0,05 bis 0,1 s; Spielablauf und Menü (S, kurze Motive eher aus Synth als aus Aufnahme)) – feiner Tick
- [ ] `ui_select` ×1: Menü bestätigen (0,1 bis 0,2 s; Spielablauf und Menü (S, kurze Motive eher aus Synth als aus Aufnahme)) – weicher Klick
- [ ] `ui_back` ×1: Menü zurück (0,1 bis 0,2 s; Spielablauf und Menü (S, kurze Motive eher aus Synth als aus Aufnahme)) – etwas tieferer Klick
- [ ] `lighter_click` ×2: Feuerzeug klickt, Holz zu feucht (Kamin Schritt 2) (0,4 bis 0,8 s; Nachtrag 20.11.2026: Kamin, Eichhörnchen, Schatz, Karte) – Feuerzeug-Schnipsen ohne Flamme, zweimal kurz hintereinander
- [ ] `fire_burst` ×2: Stichflamme im Kamin (0,5 bis 0,9 s; Nachtrag 20.11.2026: Kamin, Eichhörnchen, Schatz, Karte) – tiefes "Wumm" und Fauchen, kurze Gasflamme
- [ ] `treasure_get` ×1: Schatz genommen, Gebäude geschafft (3,0 bis 5,0 s; Nachtrag 20.11.2026: Kamin, Eichhörnchen, Schatz, Karte) – triumphierendes Synth-Motiv, kurz, mit Pomp
- [ ] `chair_unfold` ×2: Klappstuhl aufgestellt (0,3 bis 0,6 s; Klappstuhl-Rätsel 25.11.2026) – Klacken, kurzes Scheppern von Holz und Stoff
- [ ] `seesaw_tip` ×2: Wippe kippt, Medizinball liegt drauf (0,6 bis 1,0 s; Wippe, Auftrag 23, 06.12.2026) – Holzknarren, dann dumpfer Aufprall des Bretts
- [ ] `tape_cut` ×2: Absperrband an einer Tür durchgeschnitten (0,3 bis 0,6 s; Schule, Auftrag 39, 12.12.2026) – Cuttermesser ratscht durchs Plastikband, kurzes Reißen

## Priorität 2 (schön)

- [ ] `arnold_game_over` ×2: Game Over (1,5 bis 2,5 s; Arnolds Stimme (V)) – resigniertes langes Ausatmen, "na toll" ohne Worte
- [ ] `arnold_jump` ×3: Absprung (nur selten) (0,15 bis 0,3 s; Arnolds Stimme (V)) – kleines "hup"
- [ ] `jump` ×3: Absprung (0,15 bis 0,3 s; Bewegung (F)) – leises Stoffrascheln, Luft
- [ ] `rope_grab` ×2: Seil greifen (0,2 bis 0,4 s; Bewegung (F)) – Seilrascheln, kleiner Ruck
- [ ] `rope_climb` ×4: beim Seilklettern, pro Zyklus (0,2 bis 0,4 s; Bewegung (F)) – Seilknarzen und Stoff
- [ ] `stairs_step` ×2: Treppe benutzen (0,8 bis 1,2 s; Bewegung (F)) – vier bis fünf Schritte auf Steintreppe
- [ ] `item_place` ×2: Kurbel, Zahnrad usw. eingesetzt (0,3 bis 0,6 s; Dinge und Türen (F oder L)) – Einrasten, Klack
- [ ] `eat` ×2: Essen gegessen (Leben zurück) (0,6 bis 1,2 s; Dinge und Türen (F oder L)) – Biss, kauen, zufriedenes Brummen
- [ ] `coin_drop` ×2: besiegter Gegner lässt Münze fallen (0,4 bis 0,7 s; Dinge und Türen (F oder L)) – Münze hüpft zwei- bis dreimal auf Stein
- [ ] `armor_pickup` ×2: Rüstung angelegt (0,8 bis 1,5 s; Dinge und Türen (F oder L)) – Metallklappern, Riemen
- [ ] `armor_hit` ×3: Rüstung nimmt Treffer (0,3 bis 0,6 s; Dinge und Türen (F oder L)) – Metall-"Klong"
- [ ] `armor_break` ×2: Rüstung ist weg (0,8 bis 1,2 s; Dinge und Türen (F oder L)) – scheppernder Zusammenbruch
- [ ] `gate_move` ×2: Gitter oder Sperre bewegt sich (1,5 bis 2,5 s; Dinge und Türen (F oder L)) – Kettenrasseln, Eisen schleift
- [ ] `drawbridge_move` ×2: Zugbrücke fährt (2,0 bis 3,0 s; Dinge und Türen (F oder L)) – Kette und Holzknarren
- [ ] `drawbridge_land` ×2: Zugbrücke angekommen (0,5 bis 0,8 s; Dinge und Türen (F oder L)) – schwerer Holzaufschlag
- [ ] `grate_hit` ×2: Gitter (0,4 bis 0,8 s; Gefahren und Gegner (F oder L)) – Metallklirren
- [ ] `spider_drop` ×2: Spinne lässt sich fallen (0,4 bis 0,8 s; Gefahren und Gegner (F oder L)) – feines Rascheln, Fadenzischen
- [ ] `save` ×1: manuell gespeichert (0,3 bis 0,5 s; Spielablauf und Menü (S, kurze Motive eher aus Synth als aus Aufnahme)) – kleiner Bestätigungston
- [ ] `wood_stack` ×2: Holz in den Kamin gelegt (0,5 bis 0,9 s; Nachtrag 20.11.2026: Kamin, Eichhörnchen, Schatz, Karte) – dumpfes Klappern von Holzscheiten
- [ ] `arnold_fire_oops` ×2: direkt nach der Stichflamme (V) (0,5 bis 1,0 s; Nachtrag 20.11.2026: Kamin, Eichhörnchen, Schatz, Karte) – erschrockenes "uh-oh" und Zurückzucken, dann Seufzer
- [ ] `squirrel_chitter` ×3: Eichhörnchen taucht auf oder flieht (0,3 bis 0,8 s; Nachtrag 20.11.2026: Kamin, Eichhörnchen, Schatz, Karte) – Keckern und schnelles Trippeln
- [ ] `squirrel_squeak` ×2: Arnold springt auf das Eichhörnchen (0,2 bis 0,4 s; Nachtrag 20.11.2026: Kamin, Eichhörnchen, Schatz, Karte) – kurzes kleines Quieken, eher Quietschtier als Drama
- [ ] `arnold_squirrel_oops` ×2: direkt danach, Leben weg (V) (0,6 bis 1,2 s; Nachtrag 20.11.2026: Kamin, Eichhörnchen, Schatz, Karte) – betroffenes, schuldbewusstes "oh neee" ohne Wörter
- [ ] `arnold_burp` ×2: Arnold ist pappsatt (0,3 bis 0,8 s; Boost-Essen 22.11.2026) – kurzer, nicht zu derber Rülpser

## Priorität 3 (später oder optional)

- [ ] `arnold_stomp` ×2: Gegner besiegt (0,2 bis 0,4 s; Arnolds Stimme (V)) – kurzes zufriedenes "hm" oder "ha"
- [ ] `arnold_rope_grab` ×2: Seil gegriffen (0,2 bis 0,4 s; Arnolds Stimme (V)) – "hup" oder "oh" beim Festhalten
- [ ] `arnold_climb_effort` ×3: beim Klettern, selten (0,3 bis 0,6 s; Arnolds Stimme (V)) – angestrengtes Pusten
- [ ] `arnold_sigh` ×2: Leerlauf (später mit Idle-Animation) (1,0 bis 2,0 s; Arnolds Stimme (V)) – langes gelangweiltes Seufzen
- [ ] `flyer_flap` ×2: Flieger (0,5 bis 1,0 s; Gefahren und Gegner (F oder L)) – leises Flügelschlagen
- [ ] `game_over` ×1: Game Over, nur Ersatz, falls `gameover_01.ogg` fehlt (3,0 bis 4,0 s; Spielablauf und Menü (S, kurze Motive eher aus Synth als aus Aufnahme)) – langsames, trauriges Synth-Motiv
- [ ] `autosave` ×1: Autosave (0,2 s; Spielablauf und Menü (S, kurze Motive eher aus Synth als aus Aufnahme)) – sehr leiser kurzer Ton
- [ ] `new_game` ×1: Spielstart (1,0 bis 2,0 s; Spielablauf und Menü (S, kurze Motive eher aus Synth als aus Aufnahme)) – kurzes Startsignal
- [ ] `extra_life` ×1: später: Extraleben (1,0 s; Spielablauf und Menü (S, kurze Motive eher aus Synth als aus Aufnahme)) – helles kurzes Motiv
- [ ] `map_open` ×1: Karte auf oder zu (0,2 bis 0,4 s; Nachtrag 20.11.2026: Kamin, Eichhörnchen, Schatz, Karte) – Papierrascheln
- [ ] `fire_crackle` ×1: brennender Kamin im Raum (Schleife) (8,0 bis 10,0 s; Nachtrag 20.11.2026: Kamin, Eichhörnchen, Schatz, Karte) – leises Holzknistern, loopfähig
- [ ] `cow_moo` ×2: Kuh antwortet kurz oder wird angesprungen (0,5 bis 1,0 s; Kuh-Gag 22.11.2026) – kurzes Muhen, am liebsten Ralfs eigenes
- [ ] `cow_moo_long` ×1: Kuh antwortet lang (1,5 bis 2,5 s; Kuh-Gag 22.11.2026) – langes, gemütliches Muuuuh
- [ ] `water_trickle` ×1: Wasserspeier im Raum, leises Plätschern als Schleife, lauter je näher Arnold dem Strahl kommt (8 bis 10 s; 06.12.2026, Platzhalter vorhanden)
