# Fast and Life

Ein 3D-Open-World-Autospiel in einer eigenen, erfundenen Version von Las Vegas, gebaut mit der Engine **Godot 4**. Ab 16, ohne Echtgeld.

**Jetzt spielen (Web-Version):** https://froese-a.github.io/Fast-and-Life/

Der Link öffnet eine Startseite, auf der du die Grafik wählst:
- **Gute Grafik:** ganze Stadt mit allem.
- **Kleine Karte:** gute Grafik, aber nur die Innenstadt mit weniger Häusern und Verkehr, damit es flüssiger läuft. Direkt hinter den letzten Häusern beginnen Hügel. Alle wichtigen Orte der Stadt und der Stunt-Park sind dabei. Flughafen, Hafen (mit Hangar), Bergwerk und Rennstrecke gibt es nur auf der großen Karte (Schalter `Gfx.has_...` in `scripts/gfx.gd`); Missionen und Tagesaufgaben dafür erscheinen auf der kleinen Karte nicht. Tests damit: `godot ... -- --karte=klein` (Tests mit eigenen Angaben lesen sie über `tests/test_args.gd`).
- **Nur Rennstrecke:** gute Grafik, aber nur die Rennstrecke in der Wüste, ohne Stadt, Verkehr und Polizei. An der Start-Ziel-Geraden liegen eine Boxengasse mit deiner Garage, der Turbo Garage und der Vegas Bank sowie eine Tribüne. Test: `godot --headless --fixed-fps 60 -s tests/track_map_test.gd -- --karte=strecke`.
- **Stuntpark:** derselbe Platz wie beim Online-Spielen (acht Bahnen, vor jeder Rampe mindestens 150 m Anlauf, dazu Looping und Halfpipe), aber allein und ohne Verbindung zu anderen. Deine Garage, die Vegas Bank und die Turbo Garage stehen am Rand. Test: `godot --headless --fixed-fps 60 -s tests/stunt_map_test.gd -- --karte=stunt`.
- **Online spielen:** drei eigene Karten mit anderen Spielern, siehe unten.
- **Einfache Grafik:** für ältere Geräte oder wenn es ruckelt. Halbe Auflösung in 3D, keine Schatten und Spiegelungen an Gebäuden, einfache Straßen und Häuser, Sicht bis etwa 300 m. Spielinhalt und Spielstand sind gleich.

Im Spiel führt **Karte wählen** im Pausemenü zurück auf diese Seite. Der Spielstand wird vorher gespeichert. Läuft ein Auftrag oder sitzt du in einem geklauten Auto, fragt das Spiel erst nach.

## Online spielen

- Drei Karten: **Rennbahn** (längere Strecke mit Boxengasse), **Stuntpark** (acht Bahnen, vor jeder Rampe mindestens 150 m Anlauf) und **Kleine Stadt**. Man braucht ein Konto. Geld und Autos sind dieselben wie sonst.
- Man sieht die anderen fahren und laufen, mit Namen darüber und als farbige Punkte auf den Karten. Ein Raum hat acht Plätze, danach geht der nächste auf.
- **Flüssiges Bild:** Die anderen werden 0,2 bis 0,7 Sekunden verzögert gezeigt, je nachdem wie gleichmäßig ihre Daten ankommen. Je nach Grafik sind ihre Autos ab 14 bis 45 m vereinfacht. Unter 40 Bildern pro Sekunde wird die 3D-Auflösung schrittweise gesenkt.
- **Zusammenstöße:** Autos der anderen sind nicht fest, sie schieben einen nur sanft weg.
- **Chat:** Taste T oder die Sprechblase. Es gibt keinen Verlauf auf dem Server, nur die letzte Nachricht jedes Spielers. Spieler lassen sich stumm schalten und beim Admin melden, grobe Wörter werden ersetzt.
- **Rennen:** An der grünen Lichtsäule der Rennbahn auf „Mitfahren“ gehen. 25 Sekunden später starten alle, die zugesagt haben, über drei Runden. Preisgeld gibt es ab zwei Fahrern.
- **Kosten:** keine. Die Lagen laufen über die Firebase Realtime Database im Spark-Tarif: ohne Zahlungsmittel, höchstens 100 Spieler gleichzeitig und 10 GB im Monat. Ist das verbraucht, geht das Online-Spielen bis zum nächsten Monat nicht, bezahlt wird nichts.
- **Einmal einrichten:** Firebase-Konsole, Realtime Database, „Datenbank erstellen“, Standort Belgien (`europe-west1`), gesperrter Modus. Danach unter „Regeln“ den Inhalt von `web/firebase/database.rules.json` einfügen und veröffentlichen. Bei Änderungen an der Datei wiederholen.
- Tests: `godot --headless --fixed-fps 60 -s tests/online_test.gd -- --karte=online-rennbahn` (auch `online-stunt`, `online-stadt`) und `node tests/online_test.js` (zwei Spieler, Chat und Regeln im Firebase-Emulator).

## Stand: Phase 3, Stadtleben

**Phase 1 (fertig):** fahrbares Auto mit Sim-Arcade-Physik, Teststrecke mit Rundenzeiten, Steuerung per Tastatur, Touch und Controller, Web-Version auf GitHub Pages.

**Phase 2 (neu):**
- **Downtown Las Vegas** (erfundene Version) nördlich der Rennstrecke: Straßenraster mit Hochhäusern, Neon, Kasino-Schriftzügen und Palmen. Eine Zubringerstraße verbindet Stadt und Rennstrecke.
- **Verkehr und Ampeln:** KI-Autos, Taxis und Stretch-Limos fahren auf ihrer Spur, halten an roten Ampeln, biegen ab und halten Abstand.
- **Rennen gegen Bots:** am grünen Ring vor der Ziellinie starten. 3 Runden gegen 5 Bots, vorher wählst du **1 bis 5 Sterne**. Die Gegner fahren verschiedene Autos passend zu den Sternen: 1 gewöhnlich, 2 ungewöhnlich, 3 selten, 4 episch, 5 legendär (ab 4 Sternen mit Tuning). Mehr Sterne heißt auch mehr Startgeld (50 bis 1.000 $) und mehr Preisgeld (1.500 bis 20.000 $ für den Sieg). Dein Auto wird automatisch in Fahrtrichtung auf den Startplatz gestellt. Mit der Pause-Taste (oder Esc) hältst du das Rennen an und kannst weiterfahren oder abbrechen (das Startgeld ist dann weg).
- **Checkpoints im Rennen:** Neonstreifen liegen über die ganze Fahrspur, etwa alle 115 m, auch im Online-Rennen. Der nächste leuchtet pink, überfahrene kurz grün. Eine Runde zählt nur mit allen Checkpoints in der richtigen Reihenfolge. Wer einen verpasst, sieht ihn orange (auch auf der Minikarte) und fährt zurück oder setzt sich zurück, dann geht es am letzten richtigen Checkpoint weiter.
- **Geld und Autokauf:** Startkapital 3.000 $ mit einem Pico Città (Kleinwagen). Im Autohaus „Sunset Motors“ (blauer Ring in der Stadt) gibt es 4 erfundene Autos bis zum Vortex Apex für 140.000 $. Neue Bestzeit auf der Strecke bringt 250 $.
- **Minikarte** mit Strecke, Stadt, Zielen und deinem Auto. Der Spielstand wird im Browser gespeichert.

**Nachbesserungen nach Phase 2:**
- Autohaus zeigt jedes Auto in 3D auf einer Drehscheibe, mit Preis, Leistung (PS), Gewicht, Spitze, 0–100 km/h, Klasse, Antrieb und **Seltenheit** (Gewöhnlich, Ungewöhnlich, Selten, Episch, Legendär). Neu: Voltline Spark (Elektro) und Halcyon Phantom (Hypercar, legendär).
- Jedes Gebäude hat einen Namen und ein Neonlicht am Boden. In der Nähe erscheint ein **Namensbanner**, bei betretbaren Orten ein passendes **Symbol** zum Antippen (Zielflagge, Auto, Spielchip ...).
- **Runde Minikarte** oben rechts, dreht sich mit dem Auto, zeigt Gebäude, Orte, die Route und im Rennen die Gegner als rote Punkte.
- **Große Karte mit Navi:** Minikarte antippen (oder M), Ziel antippen, der Weg wird berechnet und grün auf Karte und Straße angezeigt.
- **Kamera drehen** durch Wischen (Touch, auch mit der anderen Hand während Gas oder Joystick gedrückt sind) oder Ziehen mit der Maus. Solange der Finger liegt, bleibt sie so stehen, danach gleitet sie zurück hinter das Auto. Beim Laufen dreht sich die Figur mit. Die Kamera bleibt über Hügeln und vor Wänden.
- **Rückwärts:** Bremse einfach gedrückt halten.

Prüfpunkt für Phase 3: **Ein Rennen ist spielbar.** (erreicht)

**Phase 3 (neu):**
- **StVO-Modus** (Taste V oder Button „StVO“): Tempolimits (Stadt 50, Zubringer 70, außerorts 100, Rennstrecke frei), Blitzer, rote Ampeln, Blinkerpflicht beim Abbiegen. Bußgelder nach deutschem Katalog, Punkte in „Flensburg“, ab 8 Punkten 3 Minuten Fahrverbot in der Stadt. Wer sauber fährt, bekommt einen kleinen Bonus.
- **Turbo Garage** (3D-Auto zum Drehen mit dem Finger): Leistung, Höchstgeschwindigkeit, Haltbarkeit und Rammbügel in Stufen, Lackfarben, Reparatur. Dazu **Grip-Reifen** und **Drift-Reifen** kaufen und je nach Lust wechseln. Zu viel Leistung und Tempo: nicht mehr straßenzugelassen, dann gibt es Polizeikontrollen.
- **Kein Tanken:** Autos fahren unbegrenzt weit, es gibt keinen Tank und keine Tankstellen. Wer früher einen größeren Tank gekauft hat, bekommt das Geld beim nächsten Laden einmalig zurück.
- **Schaden:** Unfälle machen das Auto langsamer und schmutzig. Bei 100 % explodiert es (Abschleppen und Notreparatur kosten Geld). Mit dem Tuning-Teil „Haltbarkeit“ hält das Auto mehr aus.
- **Autodiebstahl:** Geparkte Autos im Stand knacken (kleines Geschicklichkeitsspiel). Seltene Autos haben immer Alarm. Mit Fahndung (1 bis 5 Sterne) jagt dich die Polizei. Klauen geht auch während der Fahndung, die Sterne bleiben dabei. In ein geklautes Auto, aus dem du ausgestiegen bist, steigst du ohne Knacken wieder ein. Abhängen oder erwischt werden (Strafe, das geklaute Auto ist weg). Ohne Fahndung kauft der Hehler „Rusty Joe's Schrottplatz“ das Auto.
- **Deine Garage:** deine Sammlung mit 3D-Ansicht, Auto wählen, verkaufen (60 % vom Neupreis plus die Hälfte vom Tuning, weniger bei Schaden), Stellplätze dazubauen.
- **Vegas Bank:** Sparkonto mit Zinseszins: Geld einzahlen, abheben und wachsen lassen. Filialen gibt es in der Stadt an jeder Rennstrecke (große Karte, „Nur Rennstrecke“ und Online-Rennbahn) und auf der Karte Stuntpark, überall mit demselben Konto. Test: `tests/track_bank_test.gd`.

**Taxi per Handy (neu):**
- Handy antippen, App **Taxi**, Ziel wählen (Orte, dein Auto, dein Navi-Ziel oder ein Punkt auf der Karte). Das Taxi kommt zu dir, du steigst mit der Tür-Taste ein und wirst gefahren.
- Der Preis hängt an der Strecke: 20 $ plus 10 $ je angefangene 100 m, bezahlt wird beim Aussteigen. Unterwegs aussteigen kostet nur die gefahrenen Meter, „Sofort ankommen“ überspringt die Fahrt zum vollen Preis.
- Kein Taxi gibt es im Rennen, mit Fahndung oder weit weg von einer Straße.

**Musik und Sounds (neu):**
- **Motorklang nach Seltenheit:** gewöhnlich leiser Vierzylinder, ungewöhnlich sportlicher Vierzylinder, selten V6, episch V8 mit Turbo-Zischen, **legendär** Rennmotor (Hypercars) oder tiefer V8 (Jeep, Pickup, Wüstenrenner), beide aus echten Rennwagen-Aufnahmen, mit Knallen aus dem Auspuff (beim Gaswegnehmen, im Schub, beim Anfahren mit Vollgas und beim Schalten). Episch knallt seltener. Elektroautos surren, Motorräder, Boote, Jetskis, Flugzeuge und Hubschrauber haben eigene Klänge.
- **Umgebung:** Verkehr, Rennbots, Sirenen und Polizei-Heli hört man aus ihrer Richtung. Dazu Reifenquietschen, Schotter, Fahrtwind, Unfälle, Explosion und Hupe (H).
- **Musik:** drei ruhige Stücke im Wechsel, bei Rennen und Fahndung ein schnelles.
- Lautstärke von Musik und Geräuschen einzeln in den Einstellungen, ganz links ist aus.

**Fahrzeuge (neu):**
- **48 Autos im Autohaus**, alle mit erfundenen Marken und eigener Farbe. Die neuen Modelle unterscheiden sich durch Leistung, Fahrwerk und Anbauteile (Dachträger, Frontbügel, Lichtleiste, Schnorchel, Ersatzrad, Heckflügel).
- **Jeeps und Geländewagen** (z. B. Mesa Canyon, Grizzly Basalt, Fennek Sand, Atlas Expedition): höhergelegt, mit Allrad und viel Federweg. Im Sand kommen sie gut voran, normale Autos graben sich dort ein. Das Autohaus zeigt die Geländetauglichkeit an.
- **Monstertruck Grizzly Titan** (legendär, 1.300.000 $): 1.500 PS, in etwa 2 Sekunden auf 100, riesige Reifen mit sichtbar arbeitenden Dämpfern. Er richtet sich im Sprung selbst auf, und Landungen auf den Rädern machen keinen Schaden: gebaut für den Stunt-Park. Es gibt ihn nur im Autohaus, nicht geparkt und nicht als Rennbot (`monster` in `scripts/car_data.gd`, Test `tests/monster_test.gd`).
- **Unterbodenbeleuchtung in der Turbo Garage:** zehn Farben von Neon-Blau bis Regenbogen (2.500 bis 15.000 $) für jedes Auto und Motorrad. Gekauft wird für jedes Fahrzeug einzeln. Das Licht schmiegt sich an Straße, Bordstein und Wasser an (`scripts/underglow.gd`, Test `tests/underglow_test.gd`, Bilder `tests/screenshots_underglow.gd`). Farben und Preise stehen in `GLOWS` in `scripts/rewards.gd`.
- **Rennauto Vortex Falcon RS** (legendär, 3.000.000 $): 1.350 PS, sehr scharfe Lenkung und viel Abtrieb. Bei 200 km/h fährt es fast doppelt so enge Kurven wie das Halcyon Phantom. Mit Heckflügel, Rennstreifen und Startnummer. Es gibt es nur im Autohaus, nicht geparkt und nicht als Rennbot (`racer` in `scripts/car_data.gd`, Test `tests/race_car_test.gd`).
- **Federung in der Turbo Garage:** Sportfahrwerk (tiefer, straffer), Komfortfahrwerk (weich) und Geländefahrwerk (höher, viel Federweg). Einmal gekauft, jederzeit wechselbar.
- Blinker und Scheinwerferlicht sitzen jetzt bei jedem Modell genau an seinen eigenen Leuchten.

**Motorräder, Boote und Flugzeuge (neu):**
- **17 Motorräder und ein Schwebe-Bike** im Autohaus (Reiter „Motorräder“), vom Roller Pico Rondo 125 bis zum Hyperbike Halcyon Comet. In jeder Seltenheit gibt es mindestens drei, darunter immer ein Motocross-Bike, bei den legendären zwei (Fennek Phoenix 650 und Voltline Blitz MX). Sie legen sich in die Kurve, der Fahrer sitzt sichtbar darauf. Sie fahren auch im Verkehr mit und stehen geparkt am Straßenrand.
- **Schwebe-Bike Halcyon Aether** (legendär, 2.200.000 $): keine Reifen, schwebt 50 cm über dem Boden und fährt auch über Seen und Flüsse. Es gibt es nur im Autohaus, nicht geparkt. Das Wasser hat dafür eine eigene Kollisionsebene (`Terrain.WATER_LAYER`), alle anderen Fahrzeuge gehen weiter unter. Schalter `hover` in `scripts/car_data.gd`, Modelle aus `tools/build_bikes.gd`, Test `tests/hover_test.gd`.
- **Wheelie:** Wer mit dem Motorrad kräftig Gas gibt, hebt das Vorderrad, je stärker der Motor, desto höher. Bei höherem Tempo, beim Bremsen oder ohne Gas kommt es sanft herunter (Werte `WHEELIE_...` in `scripts/car.gd`). Lenken geht bei jedem Fahrzeug auch, wenn die Vorderräder in der Luft sind und die Hinterräder am Boden.
- **Saltos:** Mit jedem Motorrad und dem Monstertruck, auf allen Karten. In der Luft Gas halten = **Backflip**, Bremse halten = **Frontflip**. Man steuert die Drehung selbst: loslassen lässt sie auslaufen, das andere Pedal bremst sie. Wer zu früh, zu spät oder gar nicht loslässt, landet schräg oder auf dem Dach, stürzt, bekommt Schaden und kein Geld für den Sprung. Nach dem Rutschen steht das Fahrzeug an derselben Stelle wieder auf. Kleine Hüpfer drehen es nicht. Jeder Salto bringt 300 $, zwei im selben Sprung 750 $ (das klappt nur bei sehr weiten Sprüngen), zusätzlich zum Geld für die Weite. Normale Autos machen keine Saltos. Werte `FLIP_...` in `scripts/car.gd`.
- **Halfpipe und Looping** auf der Karte Stuntpark (allein und online) und im Stunt-Park bei der Stadt, beide mit Punkt auf der Karte. Auf der Karte Stuntpark liegt die Halfpipe neben den Bahnen, an ihren Enden stehen zwei gebogene Salto-Rampen. Bei der Stadt liegt sie gegenüber vom Park auf der anderen Seite des Zubringers, die Salto-Rampe steht im Park neben dem Looping. Der Looping geht mit jedem Fahrzeug ab etwa 100 km/h, aus beiden Richtungen, und bringt 750 $. Wer zu langsam ist, rollt zurück oder fällt heraus. Test für alles (auch verpatzte Saltos): `godot --headless --fixed-fps 60 -s tests/flip_test.gd -- --karte=stunt` (ohne `--karte=stunt` im Stunt-Park bei der Stadt), Bilder mit `tests/screenshots_flip.gd`.
- **Flughafen** westlich der Rennstrecke, mit Landebahn, Terminal, Tower und Hangars. Dort stehen **Kampfjets, Privatjets und Hubschrauber** zum freien Benutzen.
- **Hafen** am Ostsee, mit Kai, Stegen, Kran, Frachtschiff und Leuchtturm. Dort liegen **Jetskis**, Leihboote und **Wasserflugzeuge** (starten und landen auf dem Wasser und auf festem Boden).
- **Dein eigener Hangar** am Kai des Hafens (Lichtsäule mit Hallensymbol, eine an Land und eine im Wasser). Dort stehen deine Boote, dein Hubschrauber und dein Wasserflugzeug. 3 Bootsplätze sind frei, bis 6 kann man dazubauen. Hubschrauber und Wasserflugzeug in der Nähe landen und „Abstellen“ drücken, dann gehören sie dir. Düsenflugzeuge passen nicht, am Hafen gibt es keine Landebahn.
- **Boote klauen:** Am Hafen und auf allen Seen liegen fremde Jetskis, Sportboote und Yachten (orange auf der Karte). Schloss knacken, Polizei abhängen, der grünen Linie übers Wasser zum Hangar folgen (sie erscheint von selbst) und dort **behalten oder verkaufen** (Jetski 1.800 $, Sportboot 12.000 $, Yacht 48.000 $). Yachten haben immer Alarm. Wer erwischt wird, verliert das Boot.
- **Echte Boote:** Leihboot, Polizeiboot, Sportboot und Yacht haben einen richtigen Rumpf mit Cockpit, Sitzen, Scheiben und Motoren, fremde Boote haben Fahrer. Beim Fahren ziehen sie Kielwasser und Gischt hinter sich her. Die Lenkung setzt weich ein.
- **Zusammenstöße auf dem Wasser:** Kein Boot fährt mehr durch ein anderes. Leichte Boote werden weggestoßen und gedreht, eine Yacht bleibt fast stehen. An Stegen und am Ufer gleitet man entlang. Boote ohne Spieler weichen einander aus.
- **Jetskis klauen:** Zwei Jetskis am Hafen sind frei, alle anderen (am Hafen und auf jedem See) haben ein Schloss. Auf der kleinen Karte liegen auch Boote und Jetskis zum Klauen, den Hangar zum Verkaufen gibt es dort nicht.
- Wer in der Luft aussteigt, springt mit dem **Fallschirm** ab. Nach einem Absturz steht das Flugzeug wieder an seinem Platz.

**Neue Stadt:**
- **Etwa dreimal so große Stadt ohne starres Raster:** geschwungene Straßen, T-Kreuzungen, große und kleine Blöcke, ein unregelmäßiger Stadtrand. Etwa 450 Gebäude stehen an den Straßen, zur Innenstadt hin höher.
- **Fluss durch die Stadt mit Brücken:** Ein Fluss fließt vom Stadtsee im Nordwesten quer durch die Innenstadt zum Ostsee. Alle Seen sind jetzt durch Flüsse zu einer Kette verbunden (Stadtsee, Ostsee, Südostsee, Südsee, Westsee). Über den Fluss führen Brücken mit Auffahrten.
- **Rampen:** kleine Schanzen am Straßenrand überall in der Stadt und ein großer **Stunt-Park** in der Wüste am Zubringer zur Rennstrecke, mit sieben Rampen, Looping, Salto-Rampe, Halfpipe und Nitro-Flaschen. Test: `tests/stunt_test.gd`.
- **Straße zum Bergwerk** vom Westrand der Stadt.
- **Laden „Neon Threads“:** Hemden in zwölf Farben kaufen und anziehen. Unter „Fähigkeiten“ verbesserst du deine Figur in Stufen: Gesundheit, Ausdauer und weniger Polizeiaufmerksamkeit.
- **Lackiererei „Blitzlack“** (Lichtsäule mit Farbroller): Fährst du während einer Polizeijagd mit deinem eigenen oder einem geklauten Auto langsam hinein, bekommt es einen anderen Lack und die Polizei verliert dich. Der Preis hängt von der Seltenheit des Autos ab: 1.600 $ (gewöhnlich), 2.500 $, 4.500 $, 9.000 $ bis 18.000 $ (legendär), genauso wie für Lack in der Turbo Garage. Der Lack ist nur geliehen: Ist die Jagd vorbei, ist nach dem Pausieren oder Neuladen der alte Lack wieder da.
- **Polizeiaufmerksamkeit:** Wer Menschen oder Autos anfährt, füllt den nächsten Stern. Autos zählen fast doppelt so viel wie Menschen, ein harter Aufprall (ab 70 km/h) bringt sofort einen Stern. Fährst du eine Weile brav, sinkt sie wieder. Im Rennen zählt Rempeln nicht. In einem schwachen Auto verfolgt dich die Polizei auch langsamer.
- Keine unsichtbaren Hindernisse mehr an Häusern: Die Kollision folgt den echten Wänden der Gebäudemodelle, nicht mehr einem Quader um alles (Vordächer, Durchgänge, Einbuchtungen).

**Nitro zum Einsammeln (neu):**
- **Blaue Nitro-Flaschen** liegen auf den Straßen der Stadt, auf der Minikarte als kleine blaue Punkte. Mit Auto oder Motorrad drüberfahren sammelt sie ein, bis zu 5 passen in den Vorrat.
- Die **Leertaste** (Touch: Flaschen-Symbol) zündet eine Flasche: 3 Sekunden starker Schub mit blauen Flammen, bis zu 30 % über der normalen Höchstgeschwindigkeit. Der Schub wirkt auch beim Springen in der Luft. Eine eingesammelte Flasche kommt nach 40 Sekunden an einer anderen Stelle wieder.
- Im Stunt-Park bei der Stadt und auf der Karte Stuntpark (allein und online) liegen Flaschen an festen Plätzen, zum Beispiel vor dem Looping. Sie kommen nach 40 Sekunden an derselben Stelle wieder (`NITRO_SPOTS` in `scripts/online_map.gd`, `STUNT_NITROS` in `scripts/city.gd`).
- Auf der Rennstrecke liegen keine Flaschen. Gesammelte darfst du im Rennen aber zünden, auch auf der Karte „Nur Rennstrecke“.

**Missionen und Tagesaufgaben (neu):**
- **Tagesaufgaben:** Jeden Tag 3 neue Aufgaben aus über 30 Vorlagen mit wechselnden Zielen (zum Beispiel Rennen fahren, Autos beim Hehler verkaufen, Polizei abhängen, im Kasino gewinnen, Boot fahren, schwimmen, klettern, driften, springen, durchs Gelände fahren). Nie zweimal am Stück dieselbe. Alle 3 geschafft: Tagesbonus, der mit jedem Tag am Stück (Serie) steigt.
- **Missionen:** Auftraggeber stehen als goldene Lichtsäule mit Stern in der Stadt und auf der Karte. 12 Missionen nacheinander: Eilpaket, Taxi zum Kasino, Fahrschule im StVO-Modus, seltenes Auto für Rusty Joe, Lieferung ins Bergwerk, die große Flucht, Bootsrennen durch Bojen, VIP ohne Kratzer zur Rennstrecke, Glückssträhne im Kasino und der Große Preis von Vegas.
- **Sprungweite:** Nach jedem Sprung mit dem Auto steht kurz die Weite in Metern neben dem Stern. Der weiteste Sprung wird gemerkt.
- **Fußgänger anfahren:** Wer angefahren wird, fliegt weg, bleibt kurz liegen, steht auf und rennt davon. Das macht die Polizei etwas aufmerksamer, der dritte bringt einen Stern. Nur jeder Zweite springt noch rechtzeitig zur Seite.
- Dazu passende Tagesaufgaben (Sprungweite, weitester Sprung, Fußgänger anfahren) und zwei neue Missionen: **Stunt-Show** (Sprung über 20 m) und **Chaos auf dem Strip** (4 Fußgänger in 90 Sekunden).
- **Pause:** Läuft eine Mission oder ein Auftrag, fragt das Spiel beim Pausieren: pausieren oder abbrechen. In der Pause steht die Zeit still, mit „Spielen“ geht es weiter. Tagesaufgaben lassen sich nicht pausieren. In der Aufgabenliste kannst du eine Tagesaufgabe abbrechen, dann kommt eine neue (3 mal am Tag).
- **Geld für Sprünge:** Jeder Sprung ab 5 m mit Auto oder Motorrad bringt 10 $ pro Meter, mit dem Motorrad das Anderthalbfache. Weite und Geld stehen kurz neben dem Stern.
- **Aufgaben für Motorrad, Jetski, Flugzeug und Hubschrauber:** Tagesaufgaben wie Motorrad fahren und springen, Jetski fahren, fliegen, mit dem Kampfjet schnell sein, landen, auf dem Wasser landen oder mit dem Fallschirm abspringen. Neue Missionen: **Motorrad-Kurier**, **Jetski-Slalom** am Hafen, **Rundflug über Vegas** durch Ringe in der Luft, **Fallschirmsprung** in einen Zielkreis und **Wasserlandung** auf dem Stadtsee.
- **Kurier- und Taxifahrten** (blaue Säulen) gibt es immer, mit zufälligem Ziel und Geld je nach Strecke.
- **Belohnungen:** Geld, **Sonderlacke** (z. B. Perlweiß, Chrom-Gold, Neon-Grün), **Unterbodenbeleuchtung** (Neon-Blau, Grün, Pink bis Regenbogen) und **Rabatt-Gutscheine** für Autohaus und Turbo Garage. Lack und Unterboden baust du in der Turbo Garage ein. Eine gewonnene Unterbodenfarbe ist für ein Fahrzeug gratis.
- **Wenig Text:** Links oben unter der Pause-Taste zeigt ein Stern mit drei Bögen den Fortschritt, bei einem Auftrag läuft darunter die Zeit. Antippen (oder J) öffnet die Liste. Geschafft: Münzen fliegen zum Geld.

**Profil und Google-Konto (neu):**
- **Profil** oben links im Startmenü: Benutzername und Profilbild (acht Bilder aus dem Spiel oder ein eigenes Foto).
- **Mit Google anmelden** (auf der Startseite oder im Profil): Der ganze Spielstand liegt dann im Konto statt nur im Browser und ist auf jedem Gerät derselbe. Der bisherige Fortschritt wird beim ersten Anmelden übernommen. Gibt es schon einen anderen Stand im Konto, fragt das Spiel, welcher bleibt.
- **Abmelden:** Knopf auf der Startseite und im Startmenü neben dem Profil. Der letzte Fortschritt wird vorher ins Konto gespeichert.
- **Games-Konto:** Dasselbe Konto gilt auf der [Games-Seite](https://froese-a.github.io/Games/) und in allen Spielen dort. Wer sich an einer Stelle an- oder abmeldet, ist es überall. Der Code für die anderen Spiele liegt im Repository [games](https://github.com/froese-a/games#games-konto), die Zugriffsregeln für alle in `web/firebase/firestore.rules`.
- **Benutzername und Passwort:** Wer kein Google-Konto nutzen will, erstellt sich im selben Fenster ein eigenes Konto (3 bis 16 Zeichen, Passwort ab 6). Firebase braucht dafür eine E-Mail-Adresse, das Spiel baut sie aus dem Namen (`name@<projekt>.firebaseapp.com`). Post kommt dort nicht an, ein vergessenes Passwort lässt sich also nicht zurücksetzen. In der Firebase-Konsole muss der Anbieter „E-Mail-Adresse/Passwort“ eingeschaltet sein.
- Es spielt immer das zuletzt gestartete Gerät, das andere hört auf zu speichern und sagt Bescheid.
- Technik: Firebase (Anmeldung und Firestore). Die Zugangsdaten stehen in `web/firebase-config.js`, die Zugriffsregeln in `web/firebase/firestore.rules`. Ohne Zugangsdaten ist die Anmeldung ausgeblendet.

**Events der Woche (neu):**
- Im Menü **☰** beim Fahren oder im Hauptmenü (Pause-Taste) auf **Events der Woche** tippen. Jede Woche (Montag bis Sonntag) sind vier Events online, danach kommen andere mit neuen Strecken. Alle Spieler haben dieselben. Es gibt sie auf den Karten mit Stadt.
- **Acht Events:** Ringflug (Jet durch gelbe Neonringe), Hubschrauber-Slalom, Straßenrennen (eigenes Auto), Rennwagen-Sprint und Motorrad-Sprint (geliehen), Goldrausch (Münzen sammeln), Jetski-Rennen und Wüstenrallye (nur große Karte). Die Straßen sind dabei gesperrt: kein Verkehr, keine Fußgänger, keine Polizei.
- **1 bis 5 Sterne nach Zeit:** 1.000, 2.500, 5.000, 10.000 oder 20.000 $, bei jedem Versuch. Fünf Sterne sind schwer. Wer länger braucht als für einen Stern, bekommt nichts.
- Technik: Strecken entstehen in `scripts/event_course.gd` aus Event und Kalenderwoche, Zeiten und Fahrzeuge stehen in `Events.DEFS`. Der Wert `five` stellt ein, wie schwer fünf Sterne sind, `tests/events_drive_test.gd` prüft das mit einem Bot.

**Statistik (neu):**
- Knopf **Statistik** im Startmenü: heute gespielt (nur der aktuelle Tag, frühere werden nicht aufgehoben), Gesamtspielzeit, gespielte Tage, wie oft dich die Polizei geschnappt hat, abgehängt, geklaute Autos, Strafen, gefahrene Kilometer, höchstes Tempo, Totalschäden, Sprünge, Rennen, Aufträge und mehr. Menü und Pause zählen nicht als Spielzeit.
- Der Admin sieht dieselben Werte bei jedem Spieler mit Konto, die Spielzeit steht schon in der Liste.
- Technik: Die Werte stehen in `scripts/stats.gd` (`Stats.LIST`) und liegen im Spielstand (`save.stats`). Ein neuer Wert in der Liste erscheint in beiden Fenstern, gezählt wird er mit `Stats.add` oder `Stats.EVENTS`.

**Admin-Bereich (neu):**
- Knopf **Admin** auf der Startseite und im Startmenü, sichtbar nur für Admins. Der Organisator steht in den Firestore-Regeln, weitere Admins ernennt er im Admin-Bereich der Games-Seite (`admin.html` im Repository Games). Sie können hier alles außer Konten löschen, den Organisator oder andere Admins sperren und etwas am Konto des Organisators ändern. Zeigt alle Spieler mit Konto.
- Je Spieler: Geld, Sparkonto, Stellplätze, Punkte, Nitro, Reparaturpakete und Fähigkeiten setzen, Autos löschen oder schenken, Tuning entfernen, alles reparieren, Nachricht schicken, Profil oder ganzen Spielstand zurücksetzen. An alle: Geld schenken und Nachricht.
- **Nachricht an den Admin:** Knopf im Startmenü neben „Einstellungen“ (nur mit Konto, höchstens 5 ungelöschte je Spieler). Der Admin liest sie im Admin-Bereich, die Zahl steht am Admin-Knopf. Antworten kommen im Spiel an.
- **Spielen nur mit Anmeldung:** Schalter im Admin-Bereich (`einstellungen/spiel` in Firestore). Ist er an, startet das Spiel erst nach der Anmeldung. Wer gerade ohne Konto spielt, wird nach höchstens etwa 5 Minuten zur Anmeldung geschickt. Der Fortschritt kommt mit ins Konto.
- **Sperren und entsperren:** beim Spieler unter „Sperren“ (`gesperrt/<Nutzer-ID>` in Firestore). Das Spiel startet dann mit diesem Konto nicht mehr, auch nicht online: Es lädt einfach nicht fertig, absichtlich ohne Hinweis. Ein laufendes Spiel lädt nach etwa einer halben Minute neu und bleibt dann ebenso hängen. Der Spielstand bleibt. Ohne Konto spielen verhindert nur der Schalter „Spielen ohne Konto“. Die Sperre gilt auch für die Games-Seite und alle anderen Spiele, im selben Browser auch nach dem Abmelden. Die Datenbank nimmt von gesperrten Konten keine Spielstände an, was noch fehlte, kommt nach dem Entsperren nach.
- **Konto löschen:** beim Spieler ganz unten. Spielstand, Nachrichten und wartende Änderungen sind sofort weg. Eine Markierung (`geloescht/<Nutzer-ID>`) meldet das Konto auf allen Geräten ab. Den Firebase-Zugang löscht das Spiel des Spielers selbst, spätestens beim nächsten Anmelden, danach ist der Benutzername wieder frei. Das eigene Admin-Konto lässt sich so nicht löschen.
- **Einrichten:** Startseite mit `?admin` am Ende öffnen, anmelden, auf „Admin“ tippen. Dort stehen die fertigen Firestore-Regeln mit der eigenen Nutzer-ID, sie kommen in die Firebase-Konsole. Wer Organisator ist, steht nur dort. Bei Änderungen an `web/firebase/firestore.rules` diesen Schritt wiederholen.
- Technik: Der Admin ändert Spielstände nicht direkt, sonst würde ein laufendes Spiel sie überschreiben. Er legt Aufträge ab (`auftraege/<id>`), das Spiel führt sie aus (`SaveGame.apply_admin`) und löscht sie mit dem nächsten Speichern.

## Steuerung

| Aktion | Tastatur | Touch | Controller |
|---|---|---|---|
| Gas | W / Pfeil hoch | Pedal „GAS“ rechts unten | rechter Trigger |
| Bremse, im Stand Rückwärts | S / Pfeil runter | Pedal „BREMSE“ | linker Trigger |
| Lenken | A / D oder Pfeile | Buttons links unten | linker Stick |
| Handbremse (Drift) | Shift | (P)-Symbol | A |
| Nitro zünden | Leertaste | blaues Flaschen-Symbol (nur mit Nitro im Vorrat) | Steuerkreuz unten |
| Tür: aus-/einsteigen, Auto klauen | G | Tür-Symbol neben der Handbremse (nur am/im Auto) | rechter Stick drücken |
| Zu Fuß rennen | Leertaste oder Shift | Läufer-Symbol | A |
| Klettern | B | Kletter-Symbol (ersetzt das Läufer-Symbol, wenn Klettern geht) | linker Stick drücken |
| Blinker links / rechts / Warnblinker | Q / E / X | Buttons oben | Schultertasten / X |
| Licht | L | „Licht“ | Steuerkreuz links |
| Kamera (hinten / Ich-Perspektive: Motorhaube, sonst Augenhöhe) | C | „Kamera“ | Steuerkreuz oben |
| Kamera drehen | Maus ziehen | auf dem Bild wischen | – |
| Flugzeug und Hubschrauber: Schub (bleibt stehen, wo man loslässt) | Pfeil hoch / runter | Schubhebel rechts | Trigger rechts mehr, links weniger |
| Flugzeug und Hubschrauber: steigen / sinken | W / S | Joystick links hoch / runter | linker Stick |
| Flugzeug und Hubschrauber: Kurve | A / D oder Pfeile | Joystick links zur Seite | linker Stick |
| Karte und Navi | M | Minikarte antippen | Select |
| Auto zurück auf die Straße | R | „Reset“ | Y |
| Betreten, Rennen starten usw. | Enter oder F (bei der Lichtsäule) | Symbol links am Ortsfenster | B |
| StVO-Modus an/aus | V | „StVO“ | – |
| Aufträge (Tagesaufgaben, Missionen) | J | Stern-Symbol links oben | – |
| Hilfe (im Rennen: Pause) | F1 oder Esc | „?“, im Rennen die Pause-Taste | Start |

**Fliegen:** Der Schubhebel stellt nur das Tempo ein, der Joystick nur die Richtung. Flugzeug starten: Schub nach oben, dann Joystick hoch. Der gelbe Strich am Hebel ist der Mindestschub, darunter sinkt das Flugzeug von selbst. Landen: Schub unter den Strich, Joystick leicht runter, am Boden Schub ganz weg. Ohne Schub bremst der Joystick nach unten und rollt im Stand rückwärts. Hubschrauber: Joystick hoch hebt ab, der Schub fliegt vorwärts, ohne Schub schwebt er auf der Stelle (`scripts/aircraft.gd`, `scripts/throttle_lever.gd`).

**Rückwärtsfahren:** Bremse einfach gedrückt halten. Das Auto bremst bis zum Stillstand und fährt dann von selbst rückwärts. Mit Gas im Stand geht es wieder vorwärts.

## So ist das Projekt aufgebaut

Fast alles ist als lesbarer Text gespeichert, damit Claude es direkt bearbeiten kann:

| Datei | Was sie macht |
|---|---|
| `project.godot` | Projekteinstellungen |
| `scenes/main.tscn` | Startszene |
| `scripts/main.gd` | baut die Welt auf, zählt Runden und Bestzeiten |
| `web/index.html` | Startseite mit der Auswahl (gute Grafik, kleine Karte, nur Rennstrecke, einfache Grafik, online) |
| `web/konto.js` | Anmeldung, Spielstand im Konto, Profil-Fenster |
| `web/online.js` | Verbindung zu den anderen Spielern, Räume, Chat-Fenster |
| `web/firebase/database.rules.json` | Zugriffsregeln der Realtime Database |
| `scripts/online_map.gd` | die drei Online-Karten |
| `scripts/half_pipe.gd` | Halfpipe und Salto-Rampe |
| `scripts/loop_track.gd` | Looping: Bahn bauen und Fahrzeuge hindurchführen |
| `scripts/online_play.gd`, `scripts/remote_player.gd` | eigene Lage senden, Mitspieler zeigen |
| `scripts/online_race.gd`, `scripts/online_hud.gd` | Rennen gegeneinander, Chat im Bild |
| `web/admin.js` | Admin-Bereich: Spielerliste und Änderungen |
| `tools/build_admin_data.py` | Autoliste für den Admin-Bereich aus `car_data.gd` |
| `tests/admin_test.gd`, `tests/admin_test.js` | Tests: Admin-Änderungen im Spiel, Admin-Seite und Rechte |
| `scripts/profile_card.gd` | Profil oben links im Startmenü |
| `scripts/stats.gd`, `scripts/stats_ui.gd` | Spielerstatistik: Werte zählen, Fenster im Startmenü |
| `tools/bake_avatars.gd` | rendert die Profilbilder aus den Spielmodellen |
| `tests/profile_test.gd` | Test: Profil ändern, speichern und anzeigen |
| `tests/konto_test.js` | Test: Anmelden, Übernahme, zwei Geräte, ohne Netz (Anleitung in der Datei) |
| `scripts/gfx.gd` | Licht, Himmel, Materialien und die einfache Grafik |
| `scripts/car.gd` | Auto und Fahrphysik (Werte oben in der Datei zum Feintunen) |
| `scripts/ride.gd` | Grundlage für alles, was kein Auto ist (Boot, Jetski, Flugzeug) |
| `scripts/boat.gd`, `scripts/jetski.gd`, `scripts/boats.gd` | Boote, Jetskis und ihre Plätze |
| `scripts/aircraft.gd`, `scripts/air_fleet.gd` | Flugzeuge und Hubschrauber: Flugverhalten und Standplätze |
| `scripts/hangar.gd`, `scripts/hangar_ui.gd` | eigener Hangar am Hafen und sein Menü |
| `scripts/boat_theft.gd`, `scripts/power_boat.gd` | fremde Boote zum Klauen, Sportboot und Yacht |
| `scripts/boat_crash.gd`, `scripts/boat_wake.gd` | Zusammenstöße der Boote; Kielwasser und Gischt |
| `scripts/airport.gd`, `scripts/harbor.gd`, `scripts/site_builder.gd` | Flughafen, Hafen und ihre Bauteile |
| `tools/build_vehicles.gd`, `tools/mesh_kit.gd` | erzeugen die Modelle der Motorräder, Boote, Jetskis und Flugzeuge (nur Boote: `-- boote`) |
| `scripts/track.gd` | Rennstrecke, aus Eckpunkten erzeugt |
| `scripts/city.gd` | Stadt: Straßennetz mit Kurven und Brücken, Gebäude, Ampeln, Rampen, Autohaus |
| `scripts/race_park.gd` | Karte nur mit Rennstrecke: Boxengasse, Garagen und Tribüne statt der Stadt |
| `scripts/clothes_ui.gd` | Laden Neon Threads: Hemden und Fähigkeiten |
| `scripts/skills.gd` | Fähigkeiten der Figur: Gesundheit, Ausdauer, Polizeiaufmerksamkeit |
| `scripts/traffic.gd` | KI-Verkehr in der Stadt |
| `scripts/race.gd` | Rennen gegen Bots, Schwierigkeit und Preisgeld für 1 bis 5 Sterne |
| `scripts/events.gd` | Events der Woche: Auswahl, Ablauf, Ringe und Münzen, Preisgeld |
| `scripts/event_course.gd` | Strecken und Sternzeiten der Events |
| `scripts/events_ui.gd` | Fenster mit den Events und dem Ergebnis |
| `scripts/race_pause.gd` | Pause im Rennen und im Event: weiterfahren oder abbrechen |
| `scripts/race_gates.gd`, `scripts/race_gate.gdshader` | Checkpoints: Neonstreifen, Zählen der Runden, Zurücksetzen |
| `scripts/race_ui.gd` | Auswahl der Sterne vor dem Rennen |
| `scripts/car_data.gd` | alle Automodelle mit Preisen |
| `scripts/save_game.gd` | Spielstand (Geld, Autos, Bestzeit) |
| `scripts/dealer_ui.gd` | Menü des Autohauses |
| `scripts/dealership.gd` | Gebäude und Vorplatz von Sunset Motors (Ausstellung, Drehscheibe, Schild) |
| `tests/dealer_test.gd`, `tests/screenshots_dealer.gd` | Test: auf den Hof fahren, Wände, freie Einfahrt; Bilder vom Autohaus |
| `scripts/showroom.gd` | 3D-Drehscheibe für Autos in Menüs |
| `scripts/garage_ui.gd` | Tuning-Garage |
| `scripts/nitros.gd` | Nitro-Flaschen zum Einsammeln |
| `scripts/tuning.gd` | Tuning-Teile, Reifen, Preise |
| `scripts/car_model.gd` | lädt die 3D-Automodelle und den Lack |
| `scripts/home_ui.gd` | deine eigene Garage (Sammlung) |
| `scripts/bank.gd` | Sparkonto mit Zinsen, regelmäßiges Speichern |
| `scripts/bank_ui.gd` | Menü der Bank |
| `scripts/stvo.gd` | StVO-Modus: Tempolimits, Blitzer, Ampeln, Punkte |
| `scripts/crime.gd` | geparkte Autos, Diebstahl, Polizei, Hehler |
| `scripts/crack_ui.gd` | Schloss-knacken-Spiel |
| `scripts/minimap.gd` | runde Minikarte |
| `scripts/world_map.gd` | große Karte zum Ziel wählen |
| `scripts/navigation.gd` | Straßennetz und Routenberechnung |
| `scripts/water_nav.gd` | Routen fürs Boot über Seen und Flüsse, um Stege und Schiffe herum |
| `scripts/decoration.gd` | Felsen, Kakteen, Reifenstapel |
| `scripts/chase_camera.gd` | Kamera |
| `scripts/hud.gd` | Tacho, Rundenzeiten, Touch-Buttons |
| `scripts/input_setup.gd` | Tastenbelegung |
| `scripts/game_audio.gd` | Motoren, Geräusche und Musik im Spiel |
| `scripts/engine_sound.gd` | welches Auto welchen Motorklang hat (Lautstärke, Drehzahlen) |
| `scripts/web_music.gd` | Musik in der Web-Version (der Browser spielt sie ab) |
| `tools/build_sounds.py`, `tools/build_music.py` | erzeugen Geräusche, Motoren und Musik |
| `tools/build_race_engines.py` | macht aus echten Aufnahmen die Motoren der legendären Autos |
| `tests/audio_test.gd` | Test: Motorklang, Musikwechsel, Lautstärke, Sirene |
| `tests/drive_test.gd` | automatischer Test: Fahren, Runde, Rennen, StVO, Diebstahl, Sparkonto, Autoverkauf |
| `tests/craft_test.gd` | Test: Motorräder, Jetski, Flugzeuge, Hubschrauber, Fallschirm, Absturz, Flughafen und Hafen |
| `tests/stats_test.gd` | Test: Statistik zählt, wird gespeichert und steht im Startmenü |
| `tests/menu_test.gd` | Test: Startmenü, Start in der Stadt, Lenkrad |
| `tests/damage_test.gd` | Test: Rauch bei Schaden, Reparaturpaket |
| `tests/nitro_test.gd` | Test: Nitro einsammeln, Vorrat voll, zünden, Schub, Wiederkommen |
| `tests/foot_test.gd` | Test: Aussteigen, Laufen, Einsteigen, Auto mit Fahrer klauen |
| `tests/attention_test.gd` | Test: Polizeiaufmerksamkeit beim Anfahren, Fähigkeiten kaufen |
| `tests/walk_test.gd` | Test: Joystick, Rennen mit Ausdauer, Klettern |
| `tests/obstacle_test.gd` | Test: Palmen sind fest, Ampeln fallen beim Anfahren um |
| `tests/nav_test.gd` | Test: keine Polizei-Meldungen, Route zum Hehler nach dem Abhängen, Navi-Linie abschaltbar |
| `tests/bridge_test.gd` | Test: auf einer Brücke kein Rauswurf aus dem Auto und kein Schwimmen |
| `tests/events_courses_test.gd` | Test: Strecken der Events für 12 Wochen, frei von Häusern und mit sinnvollen Zeiten |
| `tests/events_drive_test.gd` | Test: Ein Bot fährt oder fliegt ein Event bis ins Ziel, 5 Sterne sind nicht zu leicht |
| `tests/screenshots_events.gd` | macht Bilder der Events |
| `tests/race_pause_test.gd` | Test: Aufstellung in Fahrtrichtung, Pause und Abbrechen im Rennen |
| `tests/race_explode_test.gd` | Test: Totalschaden mitten im Rennen, das Rennen geht mit dem neuen Auto weiter |
| `tests/race_gates_test.gd` | Test: Checkpoints lassen sich nicht auslassen, Zurücksetzen bringt nie nach vorn |
| `tests/race_test.gd` | Test: Sterne-Auswahl, Startgeld, Preisgeld und Tempo der Bots je Stern |
| `tests/race_car_test.gd` | Test: Rennauto lenkt schärfer und fährt eine schnellere Runde als das Phantom |
| `tests/money_test.gd` | Test: Kontostand geht nie ins Minus |
| `tests/stock_payout_test.gd` | Test: Aktien und größere Tanks aus alten Spielständen werden einmal als Geld gutgeschrieben |
| `tests/quick_menu_test.gd` | Test: Aufklapp-Menü (Auto aufstellen, Taschenlampe), Helligkeit der Scheinwerfer |
| `tests/camera_test.gd` | Test: freie Sicht in jedem Auto, Kamera über Hügeln und vor Wänden, Wischen mit zweitem Finger |
| `tests/face_cam_test.gd` | Test: zu Fuß dreht sich die Figur beim Loslaufen in Kamerarichtung |
| `tests/park_test.gd` | Test: quer durch alle Parks fahren, ohne an Hügeln hängen zu bleiben |
| `tests/door_pick_test.gd` | Test: bei mehreren Autos nebeneinander wird das Auto vor der Figur gewählt |
| `tests/drag_scroll_test.gd` | Test: Autohaus-Liste mit dem Finger auf den Einträgen scrollen, ohne etwas auszuwählen |
| `tests/wanted_steal_test.gd` | Test: mit Fahndung knacken, Autos mit Fahrer klauen, ins geklaute Auto wieder einsteigen, direkt umsteigen |
| `tests/crack_test.gd` | Test: Schloss knacken hält die Welt an, Zeiger läuft gleichmäßig, drei Treffer klauen das Auto |
| `tests/paint_test.gd` | Test: Lackiererei bei Polizeijagd mit eigenem und geklautem Auto, alter Lack kommt beim Pausieren zurück |
| `tests/bump_test.gd` | Test: angefahrene Verkehrs- und geparkte Autos fliegen weg und lassen sich klauen, Rammbügel verstärkt das |
| `tests/wheelie_test.gd` | Test: Motorräder machen bei Vollgas einen Wheelie, alle Fahrzeuge lenken mit den Vorderrädern in der Luft |
| `tests/nose_test.gd` | Test: Fahrzeuge fallen von den Vorderrädern schnell wieder auf alle Räder |
| `tests/tip_test.gd` | Test: Autos kippen in engen Kurven, fallen aber nicht um |
| `tests/ramp_line_test.gd` | Test: Motorräder und Monstertruck fahren ohne Lenken gerade über Rampen und drehen sich im Sprung nicht |
| `tests/bike_camera_test.gd` | Test: Die Kamera bleibt beim Motorrad hinter der Fahrtrichtung, und schräg angefahrene Rampen ziehen es gerade (`-- --karte=stunt`) |
| `tests/taxi_bike_test.gd` | Test: Taxi-Fahrgäste steigen nur ins Auto, nicht aufs Motorrad |
| `tests/bridge_ramp_test.gd` | Test: schnell auf alle Brückenauffahrten fahren, ohne zurückzuprallen |
| `tests/mine_test.gd` | Test: im Tagebau bis ganz unten fahren, ohne auf die Straße gesetzt zu werden |
| `tests/water_test.gd` | Test: Gelände, Schwimmen, Boote, Polizeiboote, Auto im Wasser |
| `tests/boat_crash_test.gd`, `tests/screenshots_boats.gd` | Test: Boote stoßen zusammen, weiche Lenkung, Steg, Jetskis klauen; Bilder dazu |
| `tests/screenshots_world.gd` | Bilder von Gelände, Bergwerk und Parks |
| `scripts/missions.gd` | Tagesaufgaben und Missionen (Auftraggeber, Ziele, Fortschritt) |
| `scripts/missions_ui.gd` | Liste der Aufträge |
| `scripts/missions_badge.gd` | Stern-Symbol im HUD, Münz-Effekt |
| `scripts/rewards.gd` | Sonderlacke, Unterbodenbeleuchtung, Gutscheine |
| `tests/boat_nav_test.gd` | Test: Route im Boot bleibt auf dem Wasser, erscheint nach dem Abhängen der Polizei, Boot fährt sie bis zum Anleger ab |
| `tests/hangar_test.gd` | Test: Boote knacken, behalten, verkaufen, Hangar, Fluggeräte abstellen |
| `tests/missions_craft_test.gd` | Test: Geld für Sprünge, Rundflug, Fallschirmsprung, neue Aufgaben |
| `tests/missions_test.gd` | Test: Tagesaufgaben, Kurier, Taxi, Diebstahl-Auftrag, Gutschein, Unterboden |
| `tests/explode_test.gd` | Test: Totalschaden, Explosion und Abschleppkosten |
| `tests/casino_test.gd` | Test: Kasino (Blackjack, Spielautomat, Poker) |
| `scripts/slot_machine_ui.gd` | Oberfläche des Spielautomaten (Walzen, Gewinntabelle, Drehknopf), Bilder in `assets/ui/casino/` |
| `tests/screenshots.gd` | macht Bilder von Stadt, Autohaus und Rennen |
| `tests/screenshots_p3.gd` | macht Bilder von Garage, Diebstahl, eigener Garage und Bank |
| `.github/workflows/web.yml` | baut und veröffentlicht die Web-Version |

## Selbst am Computer öffnen (optional)

1. Godot 4.8 von https://godotengine.org/download herunterladen (kein Installieren nötig).
2. In Godot „Importieren“ wählen und die Datei `project.godot` aus diesem Ordner öffnen.
3. Oben rechts auf ▶ (Projekt starten) klicken oder F5 drücken.

Automatischer Fahrtest: `godot --headless --fixed-fps 120 -s tests/drive_test.gd`

## Musik und Sounds

Musik, Geräusche und die meisten Motoren sind selbst erzeugt mit `tools/build_sounds.py` und `tools/build_music.py`.

Die Motoren der legendären Autos stammen aus echten Aufnahmen: **„Drag racing SFX“** von Fun Gi Development, **CC0**, https://opengameart.org/content/drag-racing-sfx, verarbeitet mit `tools/build_race_engines.py`.

## Grafik-Quellen

Die Schrift in den Kasino-Menüs ist **Unbounded** (The Unbounded Project Authors), Lizenz **SIL OFL 1.1**, verkleinert auf die nötigen Zeichen (`assets/ui/casino/unbounded_OFL.txt`).

Die 3D-Modelle für Autos, Hochhäuser, Palmen, Kakteen und Felsen stammen von **Kenney** (www.kenney.nl): Car Kit, City Kit Commercial und Nature Kit. Sie stehen unter **CC0** (frei nutzbar, auch kommerziell). Die Lizenztexte liegen in `assets/models/*/License.txt`. Danke, Kenney!

Motorräder, Boote, Jetski, Jets, Hubschrauber und Wasserflugzeug sind eigene Modelle, erzeugt mit `tools/build_vehicles.gd`.

Die Alltagsautos sind erfundene Modelle von **Daniel Zhabotinsky** (CC BY 4.0) aus **OpenX Assets** von Dogan Ulus (MPL-2.0). Die Supersportwagen nutzen **Car Concept** aus den Khronos glTF Sample Assets (Grundlage: „Free Concept Car 004“ von Unity Fan, aufbereitet von Eric Chadwick), Lizenz **CC BY 4.0**, ohne Khronos-Logos. Details in `assets/models/cars/CREDITS.md`.

Die Spielfiguren sind aus **Quaternius** „Ultimate Modular Characters“ (CC0).
