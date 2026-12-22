# Automodelle

## Alltagsautos (`real/`)

Erfundene Autos aus **OpenX Assets** von Dogan Ulus (https://github.com/vevalabs/openx-assets),
Modelle von **Daniel Zhabotinsky** (https://sketchfab.com/DanielZhabotinsky).

- Lizenz: MPL-2.0 (Aufbereitung, Text in `real/LICENSE-MPL-2.0.txt`, Quellform: Repository oben) und CC BY 4.0 (Modelle)
- Geändert für Fast and Life: Ausrichtung, Meshes je Material zusammengefasst, Räder als eigene Teile,
  Leuchten als eigene Materialien, Schrift auf den Nummernschildern entfernt. Skript: `tools/build_openx_cars.gd`.

## Supersportwagen

`concept.glb` und `concept_lite.glb` sind aus **Car Concept** aus den Khronos glTF Sample Assets aufbereitet
(https://github.com/KhronosGroup/glTF-Sample-Assets/tree/main/Models/CarConcept).

- Lizenz: Creative Commons Attribution 4.0 (CC BY 4.0), https://creativecommons.org/licenses/by/4.0/
- Grundlage: "Free Concept Car 004" von Unity Fan (CC0), aufbereitet von Eric Chadwick für Khronos
- Geändert für Fast and Life: Khronos-Logos entfernt (Marken sind nicht Teil der Lizenz), unsichtbare Teile entfernt,
  Meshes je Material zusammengefasst, Texturen verkleinert, Räder als eigene Teile. Skript: `tools/build_concept_car.gd`.

Die übrigen Modelle in diesem Ordner sind aus dem Kenney Car Kit (CC0), siehe `License.txt`.

Die Dateien in `simple/` sind vereinfachte Fassungen dieser Modelle (erzeugt mit `tools/bake_simple_cars.gd`) und stehen unter denselben Lizenzen wie ihre Vorlagen.
