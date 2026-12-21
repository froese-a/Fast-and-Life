"""Neue Version sofort laden statt aus dem Browser-Cache.

GitHub Pages lässt Browser Dateien bis zu 10 Minuten zwischenspeichern. Nach einem
Update lädt das Spiel sonst noch die alte index.pck. Dieses Skript hängt an alle
Spieldateien (index.js, index.pck, index.wasm ...) "?v=<Version>" an. Die Dateinamen
bleiben gleich, nur die Adresse ändert sich, also holt der Browser die neue Datei.

Aufruf: python3 tools/cache_bust.py build/web/index.html <version>
"""
import re
import sys

path, version = sys.argv[1], sys.argv[2]
html = open(path, encoding="utf-8").read()

# 1) <script src="index.js"> bekommt die Version
html, n = re.subn(r'src="index\.js"', f'src="index.js?v={version}"', html)
if n != 1:
    sys.exit("index.js nicht gefunden")

# 2) Godot lädt .pck, .wasm und Worklets per fetch(): Version anhängen
hook = (
    "<script>(function(){var v='%s';var f=window.fetch;"
    "window.fetch=function(u,o){if(typeof u==='string'&&/^index\\.[a-z.]+$/.test(u)&&u.indexOf('?')<0){u=u+'?v='+v;}"
    "return f.call(this,u,o);};})();</script>" % version
)
html, n = re.subn(r'(<script src="index\.js)', hook + r"\1", html, count=1)
if n != 1:
    sys.exit("Einfügestelle nicht gefunden")

open(path, "w", encoding="utf-8").write(html)
print("Version", version, "eingetragen")
