"""Autoliste (scripts/car_data.gd) und Statistik-Werte (scripts/stats.gd) für den Admin-Bereich (web/admin.js) lesen.

Aufruf: python3 tools/build_admin_data.py <ziel>/autos.json
"""
import json
import os
import re
import sys

src = open(os.path.join(os.path.dirname(__file__), "..", "scripts", "car_data.gd"), encoding="utf-8").read()
models, rest = src.split("const MODELS := {", 1)[1].split("\n}\n", 1)
cars = {}
for m in re.finditer(r'^\t"(\w+)": \{(.*?)^\t\}', models, re.S | re.M):
    brand, name = re.search(r'"brand": "([^"]*)", "name": "([^"]*)"', m[2]).groups()
    cars[m[1]] = {"name": f"{brand} {name}", "preis": int(re.search(r'"price": (\d+)', m[2])[1]),
                  "selten": int(re.search(r'"rarity": (\d+)', m[2])[1])}
buy = [i for block in re.findall(r"^const (?:ORDER|BIKES) := \[(.*?)\]", rest, re.S | re.M)
       for i in re.findall(r'"(\w+)"', block)]
missing = [i for i in buy if i not in cars]
if missing or len(buy) < 10:
    sys.exit(f"Autoliste nicht lesbar: {missing}")
stats_src = open(os.path.join(os.path.dirname(__file__), "..", "scripts", "stats.gd"), encoding="utf-8").read()
stats = [json.loads(m) for m in re.findall(r"^\t(\[.*\]),$", stats_src.split("const LIST := [", 1)[1].split("\n]\n", 1)[0], re.M)]
if len(stats) < 10 or any(len(s) != 4 for s in stats):
    sys.exit("Statistik-Werte nicht lesbar")
json.dump({"autos": cars, "kaufbar": buy, "statistik": stats}, open(sys.argv[1], "w", encoding="utf-8"), ensure_ascii=False)
print(len(cars), "Autos für den Admin-Bereich")
