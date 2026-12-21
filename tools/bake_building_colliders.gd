extends SceneTree
## Berechnet aus den Gebäudemodellen die Kollision im Erdgeschoss: Querschnitte des
## Modells in Auto- und Figurhöhe, gerastert auf 128x128 (Wände eintragen, Außenraum füllen, Rest ist fest), zu Rechtecken zusammengefasst.
## Ausgabe: GDScript-Konstante für scripts/city.gd (COLLIDERS_GROUND).
## Aufruf: godot --headless -s tools/bake_building_colliders.gd
const N := 128
## Haarfeine Lücken im Modell (bis 2*CLOSE Zellen) werden geschlossen; mehr nicht, sonst
## würden Nischen und Eingänge zugeschüttet
const CLOSE := 1
## Schnitthöhen als Anteil der Modellhöhe. Die Modelle werden im Spiel auf die Gebäudehöhe
## gestreckt, deshalb gibt es pro Modell Stufen: Stufe k = alles, was bis Höhe HEIGHTS[k] im
## Modell steht. Das Spiel nimmt die höchste Stufe unter City.GROUND_SLICE_H.
const HEIGHTS := [0.004, 0.01, 0.02, 0.035, 0.05, 0.075, 0.1]


func _initialize() -> void:
	var out := "const COLLIDERS_GROUND := {\n"
	for name: String in City.BUILDING_MODELS:
		var mesh: ArrayMesh = CarModel.merged_mesh("res://assets/models/city/%s.glb" % name)
		var ab := mesh.get_aabb()
		var tris := PackedVector3Array()
		for s in mesh.get_surface_count():
			var arr := mesh.surface_get_arrays(s)
			var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
			var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
			if idx.is_empty():
				tris.append_array(v)
			else:
				for i in idx:
					tris.append(v[i])
		var grid := []
		grid.resize(N * N)
		grid.fill(false)
		var levels := []
		for hf in HEIGHTS:
			var y: float = ab.position.y + ab.size.y * hf
			var segs := _slice(tris, y)
			var wall := []
			wall.resize(N * N)
			wall.fill(false)
			for sg in segs:
				var a: Vector2 = sg[0]
				var b: Vector2 = sg[1]
				var steps := int(a.distance_to(b) / (minf(ab.size.x, ab.size.z) / N) * 3.0) + 1
				for m in steps + 1:
					var q := a.lerp(b, float(m) / steps)
					var gx := clampi(int((q.x - ab.position.x) / ab.size.x * N), 0, N - 1)
					var gz := clampi(int((q.y - ab.position.z) / ab.size.z * N), 0, N - 1)
					wall[gz * N + gx] = true
			if OS.get_environment("SHOWWALL") == name and hf == HEIGHTS[1]:
				for gz in range(0, N, 3):
					var line := ""
					for gx in range(0, N, 2):
						line += "#" if wall[gz * N + gx] or wall[gz * N + gx + 1] or wall[mini(gz + 1, N - 1) * N + gx] or wall[mini(gz + 2, N - 1) * N + gx] else "."
					printerr(line)
			wall = _grow(wall, CLOSE, false)
			# Außen: vom Rand aus alles, was keine Wand ist
			var outside := []
			outside.resize(N * N)
			outside.fill(false)
			var stack := []
			for k in N:
				for c in [Vector2i(k, 0), Vector2i(k, N - 1), Vector2i(0, k), Vector2i(N - 1, k)]:
					stack.append(c)
			while not stack.is_empty():
				var c: Vector2i = stack.pop_back()
				if c.x < 0 or c.y < 0 or c.x >= N or c.y >= N:
					continue
				var i := c.y * N + c.x
				if outside[i] or wall[i]:
					continue
				outside[i] = true
				stack.append(c + Vector2i(1, 0))
				stack.append(c + Vector2i(-1, 0))
				stack.append(c + Vector2i(0, 1))
				stack.append(c + Vector2i(0, -1))
			var solid := []
			solid.resize(N * N)
			for i in N * N:
				solid[i] = not outside[i]
			# Wände wieder auf die echte Dicke bringen (Schließen = wachsen, füllen, schrumpfen)
			var inv := []
			inv.resize(N * N)
			for i in N * N:
				inv[i] = not solid[i]
			inv = _grow(inv, CLOSE, false)
			for i in N * N:
				if not inv[i]:
					grid[i] = true
			levels.append([hf, _merge(grid)])
		var rects: Array = levels[-1][1]
		out += "\t\"%s\": %s,\n" % [name, str(levels).replace(" ", "")]
		var filled := grid.count(true)
		printerr("%s: %d Zellen, %d Rechtecke" % [name, filled, rects.size()])
		if OS.get_environment("SHOW") == name:
			for gz in N:
				var line := ""
				for gx in N:
					line += "#" if grid[gz * N + gx] else "."
				printerr(line)
	out += "}\n"
	print(out)
	quit()


## Querschnitt bei Höhe y: 2D-Strecken (x, z)
func _slice(tris: PackedVector3Array, y: float) -> Array:
	var segs := []
	for t in range(0, tris.size() - 2, 3):
		var pts := []
		for e in 3:
			var a := tris[t + e]
			var b := tris[t + (e + 1) % 3]
			if (a.y - y) * (b.y - y) < 0.0:
				var k := (y - a.y) / (b.y - a.y)
				var q := a.lerp(b, k)
				pts.append(Vector2(q.x, q.z))
		if pts.size() == 2:
			segs.append(pts)
	return segs


## Gerade/ungerade Kreuzungen in +x-Richtung, zusätzlich in -x, +z, -z: Mehrheit entscheidet
## (die Modelle sind nicht überall dicht geschlossen)
func _inside(segs: Array, p: Vector2) -> bool:
	var votes := 0
	for dir in [Vector2(1, 0), Vector2(-1, 0), Vector2(0, 1), Vector2(0, -1)]:
		var cnt := 0
		for s in segs:
			var a: Vector2 = s[0]
			var b: Vector2 = s[1]
			var hit = Geometry2D.segment_intersects_segment(p, p + dir * 1000.0, a, b)
			if hit != null:
				cnt += 1
		if cnt % 2 == 1:
			votes += 1
	return votes >= 3


## Zellen um r (Quadrat) wachsen lassen; oob: Wert außerhalb des Rasters
func _grow(src: Array, r: int, oob: bool) -> Array:
	# erst in x, dann in z (trennbar)
	var tmp := []
	tmp.resize(N * N)
	for z in N:
		for x in N:
			var v := false
			for dx in range(-r, r + 1):
				var xx := x + dx
				if (src[z * N + xx] if xx >= 0 and xx < N else oob):
					v = true
					break
			tmp[z * N + x] = v
	var out := []
	out.resize(N * N)
	for z in N:
		for x in N:
			var v := false
			for dz in range(-r, r + 1):
				var zz := z + dz
				if (tmp[zz * N + x] if zz >= 0 and zz < N else oob):
					v = true
					break
			out[z * N + x] = v
	return out


## Feste Zellen mit wenigen, sich überlappenden Rechtecken [x0, z0, x1, z1] abdecken:
## Kandidaten sind die größten Rechtecke je Zeile (Histogramm-Verfahren), dann wird
## gierig jeweils das Rechteck genommen, das die meisten noch offenen Zellen abdeckt.
## Reste unter MIN_CELLS Zellen werden weggelassen.
const MIN_CELLS := 6


func _merge(grid: Array) -> Array:
	var cands := []
	var hgt := []
	hgt.resize(N)
	hgt.fill(0)
	for z in N:
		for x in N:
			hgt[x] = hgt[x] + 1 if grid[z * N + x] else 0
		var stack := []
		for x in N + 1:
			var hcur: int = hgt[x] if x < N else 0
			var start := x
			while not stack.is_empty() and stack[-1][1] >= hcur:
				var top: Array = stack.pop_back()
				var hh: int = top[1]
				if hh > 0:
					cands.append([top[0], z - hh + 1, x, z + 1])
				start = top[0]
			stack.append([start, hcur])
	var covered := []
	covered.resize(N * N)
	covered.fill(false)
	var rects := []
	while true:
		# Präfixsummen der offenen Zellen
		var pre := PackedInt32Array()
		pre.resize((N + 1) * (N + 1))
		for z in N:
			var row := 0
			for x in N:
				row += 1 if grid[z * N + x] and not covered[z * N + x] else 0
				pre[(z + 1) * (N + 1) + x + 1] = pre[z * (N + 1) + x + 1] + row
		var total: int = pre[N * (N + 1) + N]
		if total == 0:
			break
		var best := []
		var best_n := 0
		for c in cands:
			var n: int = pre[c[3] * (N + 1) + c[2]] - pre[c[1] * (N + 1) + c[2]] - pre[c[3] * (N + 1) + c[0]] + pre[c[1] * (N + 1) + c[0]]
			if n > best_n:
				best_n = n
				best = c
		if best_n < MIN_CELLS:
			break    # nur noch Krümel (schmaler als ein Fensterbrett)
		rects.append(best)
		for z in range(best[1], best[3]):
			for x in range(best[0], best[2]):
				covered[z * N + x] = true
	return rects
