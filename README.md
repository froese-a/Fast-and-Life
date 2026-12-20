# Fast and Life

Ein 3D-Open-World-Autospiel in einer eigenen, erfundenen Version von Las Vegas, gebaut mit der Engine **Godot 4**. Ab 16, ohne Echtgeld.

**Jetzt spielen (Web-Version):** https://froese-a.github.io/Fast-and-Life/

## Stand: Phase 2, Stadt und Rennen

**Phase 1 (fertig):** fahrbares Auto mit Sim-Arcade-Physik, Teststrecke mit Rundenzeiten, Steuerung per Tastatur, Touch und Controller, Web-Version auf GitHub Pages.

**Phase 2 (neu):**
- **Downtown Las Vegas** (erfundene Version) nördlich der Rennstrecke: Straßenraster mit Hochhäusern, Neon, Kasino-Schriftzügen und Palmen. Eine Zubringerstraße verbindet Stadt und Rennstrecke.
- **Verkehr und Ampeln:** KI-Autos, Taxis und Stretch-Limos fahren auf ihrer Spur, halten an roten Ampeln, biegen ab und halten Abstand.
- **Rennen gegen Bots:** am grünen Ring vor der Ziellinie starten. 3 Runden gegen 5 Bots, Startgeld 200 $, Preisgeld nach Platz (5.000 $ für den Sieg).
- **Geld und Autokauf:** Startkapital 3.000 $ mit einem Pico Città (Kleinwagen). Im Autohaus „Sunset Motors“ (blauer Ring in der Stadt) gibt es 4 erfundene Autos bis zum Vortex Apex für 140.000 $. Neue Bestzeit auf der Strecke bringt 250 $.
- **Minikarte** mit Strecke, Stadt, Zielen und deinem Auto. Der Spielstand wird im Browser gespeichert.

Prüfpunkt für Phase 3: **Ein Rennen ist spielbar.**

## Steuerung

| Aktion | Tastatur | Touch | Controller |
|---|---|---|---|
| Gas | W / Pfeil hoch | Pedal „GAS“ rechts unten | rechter Trigger |
| Bremse, im Stand Rückwärts | S / Pfeil runter | Pedal „BREMSE“ | linker Trigger |
| Lenken | A / D oder Pfeile | Buttons links unten | linker Stick |
| Handbremse (Drift) | Leertaste | (P)-Symbol | A |
| Blinker links / rechts / Warnblinker | Q / E / X | Buttons oben | Schultertasten / X |
| Licht | L | „Licht“ | Steuerkreuz links |
| Kamera (hinten / Motorhaube) | C | „Kamera“ | Steuerkreuz oben |
| Auto zurück auf die Straße | R | „Reset“ | Y |
| Aktion am Ort (Rennen, Autohaus) | Enter oder F | Button in der Mitte | B |
| Hilfe | F1 oder Esc | „?“ | Start |

**Rückwärtsfahren:** Bremse halten bis das Auto steht, Pedal kurz loslassen und noch einmal drücken. Mit Gas im Stand geht es wieder vorwärts.

## So ist das Projekt aufgebaut

Fast alles ist als lesbarer Text gespeichert, damit Claude es direkt bearbeiten kann:

| Datei | Was sie macht |
|---|---|
| `project.godot` | Projekteinstellungen |
| `scenes/main.tscn` | Startszene |
| `scripts/main.gd` | baut die Welt auf, zählt Runden und Bestzeiten |
| `scripts/car.gd` | Auto und Fahrphysik (Werte oben in der Datei zum Feintunen) |
| `scripts/track.gd` | Rennstrecke, aus Eckpunkten erzeugt |
| `scripts/city.gd` | Stadtviertel, Straßen, Ampeln, Autohaus |
| `scripts/traffic.gd` | KI-Verkehr in der Stadt |
| `scripts/race.gd` | Rennen gegen Bots |
| `scripts/car_data.gd` | alle Automodelle mit Preisen |
| `scripts/save_game.gd` | Spielstand (Geld, Autos, Bestzeit) |
| `scripts/dealer_ui.gd` | Menü des Autohauses |
| `scripts/minimap.gd` | Minikarte |
| `scripts/decoration.gd` | Felsen, Kakteen, Reifenstapel |
| `scripts/chase_camera.gd` | Kamera |
| `scripts/hud.gd` | Tacho, Rundenzeiten, Touch-Buttons |
| `scripts/input_setup.gd` | Tastenbelegung |
| `tests/drive_test.gd` | automatischer Test: Fahren, Runde, ganzes Rennen |
| `tests/screenshots.gd` | macht Bilder von Stadt, Autohaus und Rennen |
| `.github/workflows/web.yml` | baut und veröffentlicht die Web-Version |

## Selbst am Computer öffnen (optional)

1. Godot 4.8 von https://godotengine.org/download herunterladen (kein Installieren nötig).
2. In Godot „Importieren“ wählen und die Datei `project.godot` aus diesem Ordner öffnen.
3. Oben rechts auf ▶ (Projekt starten) klicken oder F5 drücken.

Automatischer Fahrtest: `godot --headless --fixed-fps 120 -s tests/drive_test.gd`
