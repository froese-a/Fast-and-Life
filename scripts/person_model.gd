class_name PersonModel
extends RefCounted
## Spielfigur und Passanten: menschliche 3D-Modelle mit Skelett und echten
## Lauf-/Renn-Animationen (Quaternius "Ultimate Modular Characters", CC0).
## Das T-Shirt (bzw. der Pullover) bekommt die gewählte Farbe, die Hose die zweite Farbe.

const MODELS := ["res://assets/models/people/man.glb", "res://assets/models/people/man_hoodie.glb", "res://assets/models/people/woman.glb"]
## Welche Fläche ist Oberteil bzw. Hose: [Mesh-Endung, Flächennummer]
const SHIRT := ["_Body", 1]
const PANTS := {"res://assets/models/people/man.glb": ["_Legs", 0], "res://assets/models/people/man_hoodie.glb": ["_Legs", 1], "res://assets/models/people/woman.glb": ["_Legs", 0]}


## variant: 0 = Spieler (Mann, T-Shirt), -1 = zufällig
static func build(shirt: Color, pants: Color, _skin := Color(0.9, 0.72, 0.58), variant := 0) -> Node3D:
	var path: String = MODELS[randi() % MODELS.size()] if variant < 0 else MODELS[clampi(variant, 0, MODELS.size() - 1)]
	var root: Node3D = load(path).instantiate()
	for mi in root.find_children("*", "MeshInstance3D", true, false):
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		if mi.name.ends_with(SHIRT[0]):
			_recolor(mi, SHIRT[1], shirt, 0.75)
		var pk: Array = PANTS[path]
		if mi.name.ends_with(pk[0]):
			_recolor(mi, pk[1], pants.lightened(0.15), 0.85)
		for si in mi.mesh.get_surface_count():
			var m := mi.get_active_material(si) as BaseMaterial3D
			if m and m.resource_name.begins_with("Skin"):
				var sm := m.duplicate() as BaseMaterial3D
				sm.roughness = 0.6
				sm.rim_enabled = true      # weicher Lichtsaum wie bei Haut
				sm.rim = 0.25
				sm.rim_tint = 0.6
				mi.set_surface_override_material(si, sm)
	var ap := root.find_child("AnimationPlayer", true, false) as AnimationPlayer
	if ap:
		for a in ["Idle", "Walk", "Run"]:
			if ap.has_animation(a):
				ap.get_animation(a).loop_mode = Animation.LOOP_LINEAR
		ap.play("Idle")
	root.set_meta("anim", ap)
	return root


## phase wird nicht mehr gebraucht (die Animation läuft selbst), amount 0..1: Tempo
static func animate(root: Node3D, _phase: float, amount: float) -> void:
	var ap: AnimationPlayer = root.get_meta("anim", null)
	if ap == null:
		return
	var want := "Idle"
	if amount > 0.75:
		want = "Run"
	elif amount > 0.08:
		want = "Walk"
	if ap.current_animation != want:
		ap.play(want, 0.2)
	# Schritte passen zum Tempo, damit die Füße nicht rutschen
	if want == "Walk":
		ap.speed_scale = clampf(amount / 0.5, 0.6, 1.4)
	elif want == "Run":
		ap.speed_scale = clampf(amount, 0.8, 1.3)
	else:
		ap.speed_scale = 1.0


static func _recolor(mi: MeshInstance3D, surface: int, col: Color, rough: float) -> void:
	if surface >= mi.mesh.get_surface_count():
		return
	var src := mi.get_active_material(surface) as BaseMaterial3D
	var m: BaseMaterial3D = src.duplicate() if src else StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = rough
	mi.set_surface_override_material(surface, m)
