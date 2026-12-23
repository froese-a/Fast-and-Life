#!/bin/sh
# Startseite mit Grafikauswahl vor das exportierte Spiel setzen:
# Das Spiel wird zu spiel.html, web/index.html wird die Seite hinter dem Link.
# Aufruf: tools/build_start_page.sh build/web <version>
set -e
out="$1"
version="$2"
src="$(dirname "$0")/../web"
mv "$out/index.html" "$out/spiel.html"
python3 "$(dirname "$0")/cache_bust.py" "$out/spiel.html" "$version"
# Das Spiel startet erst, wenn feststeht, ob der Spielstand aus dem Browser oder dem Konto kommt
python3 "$(dirname "$0")/add_konto.py" "$out/spiel.html" "$version"
sed "s/__VERSION__/$version/g" "$src/index.html" > "$out/index.html"
cp "$src"/*.jpg "$src"/*.js "$out/"
python3 "$(dirname "$0")/build_admin_data.py" "$out/autos.json"
cp -r "$src/firebase" "$src/avatare" "$out/"
