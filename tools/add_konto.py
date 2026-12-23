"""Google-Anmeldung und Profil (web/konto.js) in die Spielseite einbauen.

Aufruf: python3 tools/add_konto.py build/web/spiel.html <version>
"""
import sys

path, version = sys.argv[1], sys.argv[2]
html = open(path, encoding="utf-8").read()
for old, new in [
    ('<script src="index.js', f'<script src="firebase-config.js?v={version}"></script>'
                              f'<script src="konto.js?v={version}"></script><script src="index.js'),
    ("engine.startGame({", "Konto.starten(engine, {"),
]:
    if html.count(old) != 1:
        sys.exit(f"Stelle nicht gefunden: {old}")
    html = html.replace(old, new)
open(path, "w", encoding="utf-8").write(html)
print("Konto eingebaut")
