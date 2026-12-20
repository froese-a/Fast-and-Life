# Fast and Life

Ein 3D-Open-World-Autospiel in einer eigenen, erfundenen Version von Las Vegas, gebaut mit der Engine **Godot 4**. Ab 16, ohne Echtgeld.

**Jetzt spielen (Web-Version):** https://froese-a.github.io/Fast-and-Life/

## Stand: Phase 1, der fahrbare Prototyp

- Ein Sportcoupé der erfundenen Marke „Vortex“ mit Sim-Arcade-Fahrphysik (Heckantrieb, Handbremse zum Driften, sanfte Stabilitätshilfe)
- Eine Teststrecke (etwa 1,4 km) in der Wüste vor Las Vegas, mit Start-Torbogen, Rundenzeit und Bestzeit (wird im Browser gespeichert)
- Steuerung per Tastatur, Touch (Handy und Tablet) und Controller
- Die Web-Version wird bei jedem Push automatisch gebaut und auf GitHub Pages veröffentlicht

Prüfpunkt für Phase 2: **Das Fahrgefühl macht Spaß.**

## Steuerung

| Aktion | Tastatur | Touch | Controller |
|---|---|---|---|
| Gas | W / Pfeil hoch | Pedal „GAS“ rechts unten | rechter Trigger |
| Bremse, im Stand Rückwärts | S / Pfeil runter | Pedal „BREMSE“ | linker Trigger |
| Lenken | A / D oder Pfeile | Buttons links unten | linker Stick |
| Handbremse (Drift) | Leertaste | Hebel „HANDBREMSE“ | A |
| Blinker links / rechts / Warnblinker | Q / E / X | Buttons oben | Schultertasten / X |
| Licht | L | „Licht“ | Steuerkreuz links |
| Kamera (hinten / Motorhaube) | C | „Kamera“ | Steuerkreuz oben |
| Auto zurück auf die Straße | R | „Reset“ | Y |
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
| `scripts/track.gd` | Teststrecke, aus Eckpunkten erzeugt |
| `scripts/decoration.gd` | Felsen, Kakteen, Reifenstapel, Skyline |
| `scripts/chase_camera.gd` | Kamera |
| `scripts/hud.gd` | Tacho, Rundenzeiten, Touch-Buttons |
| `scripts/input_setup.gd` | Tastenbelegung |
| `tests/drive_test.gd` | automatischer Fahrtest ohne Bildschirm |
| `.github/workflows/web.yml` | baut und veröffentlicht die Web-Version |

## Selbst am Computer öffnen (optional)

1. Godot 4.8 von https://godotengine.org/download herunterladen (kein Installieren nötig).
2. In Godot „Importieren“ wählen und die Datei `project.godot` aus diesem Ordner öffnen.
3. Oben rechts auf ▶ (Projekt starten) klicken oder F5 drücken.

Automatischer Fahrtest: `godot --headless -s tests/drive_test.gd`
