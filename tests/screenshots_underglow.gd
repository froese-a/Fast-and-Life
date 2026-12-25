extends SceneTree
## Bilder der Unterbodenbeleuchtung: Autos, Motorrad und Schwebe-Bike bei Tag und Nacht, Turbo Garage
##   godot --fixed-fps 60 -s tests/screenshots_underglow.gd -- <Ordner> --karte=klein

## Name, Fahrzeug, Farbe, Tageszeit, Kamera (Fahrzeug-Koordinaten)
const SHOTS := [
	["schwebe-bike-nacht", "b_aether", "", 2, Vector3(3.2, 1.5, -3.6)],
	["schwebe-bike-tag", "b_aether", "", 1, Vector3(3.2, 1.5, -3.6)],
	["schwebe-bike-pink", "b_aether", "pink", 2, Vector3(3.2, 1.5, -3.6)],
	["auto-lila", "vortex_classic", "purple", 2, Vector3(4.2, 1.8, -5.0)],
	["auto-tag", "vortex_classic", "green", 1, Vector3(4.2, 1.8, -5.0)],
	["motorrad-rot", "b_comet", "red", 2, Vector3(3.0, 1.4, -3.4)],
	["monstertruck-gruen", "grizzly_titan", "green", 2, Vector3(5.5, 2.4, -6.5)],
]
const STEP := 30
var main: Node3D
var cam: Camera3D
var frame := 0
var out_dir := "user://shots"


func _initialize() -> void:
	var args: PackedStringArray = preload("res://tests/test_args.gd").own()
	if args.size() > 0:
		out_dir = args[0]
	DirAccess.make_dir_recursive_absolute(out_dir)
	SaveGame.disabled = true
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	cam = Camera3D.new()
	cam.fov = 50
	root.add_child(cam)


func _process(_delta: float) -> bool:
	frame += 1
	var i := (frame - 10) / STEP
	var f := (frame - 10) % STEP
	if frame < 10:
		return false
	if i < SHOTS.size():
		var s: Array = SHOTS[i]
		if f == 0:
			main.hud.visible = false
			Gfx.apply_time(s[3])
			main.save.tune(s[1])["glow"] = s[2]
			var pose: Dictionary = main.city.nearest_road_pose(Vector3(0, 0, -600))
			main._spawn_car(s[1], pose.pos, pose.dir)
		# Alles andere auf der Straße wegräumen, damit nichts vor der Kamera steht
		main.traffic.visible = false
		var c: Car = main.car
		cam.global_position = c.global_transform * (s[4] as Vector3)
		cam.look_at(c.global_position + Vector3(0, 0.45, 0))
		cam.current = true
		if f == STEP - 1:
			_save(s[0])
	elif i == SHOTS.size():
		if f == 0:
			main.save.money = 9000
			Rewards.data(main.save).glows.append("blue")
			main.save.current = "vortex_classic"
			main._open_garage()
		elif f == 5:
			main.garage_ui._buy_glow("pink")
		elif f == 15:
			var scroll: ScrollContainer = main.garage_ui._parts.get_parent()
			scroll.scroll_vertical = 330
		elif f == STEP - 1:
			_save("turbo-garage")
	else:
		quit()
	return false


func _save(name: String) -> void:
	root.get_texture().get_image().save_png("%s/%s.png" % [out_dir, name])
