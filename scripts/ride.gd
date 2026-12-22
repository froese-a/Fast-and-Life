class_name Ride
extends Node3D
## Alles, was man zu Fuß besteigt und das kein Auto ist: Boote, Jetskis, Flugzeuge, Hubschrauber.
## Main merkt sich das aktuelle Gefährt in "riding", HUD und Kamera lesen Tempo und Richtung.

var main: Node3D
var is_player := false
var speed := 0.0              ## m/s entlang der Fahrtrichtung
var speed_kmh := 0.0
var linear_velocity := Vector3.ZERO
var reverse_mode := false
var gear := 0
var cam_distance := 9.5
var cam_height := 3.4
var enter_radius := 6.5       ## so nah muss man zum Einsteigen stehen
var exit_side := 1.9          ## Abstand zur Mitte beim Aussteigen


func set_player(on: bool) -> void:
	is_player = on


## Figur in der Innenansicht ausblenden
func show_person(on: bool) -> void:
	var p: Node3D = get("_person")
	if p:
		p.visible = on


func enter_label() -> String:
	return "Einsteigen"


func exit_label() -> String:
	return "Aussteigen"


## Kameraposition in der Innenansicht
func cockpit_xf() -> Transform3D:
	return global_transform * Transform3D(Basis(Vector3.UP, PI), Vector3(0.0, 1.25, 0.8))


## Lenkung -1..1 (+1 = links) aus Tasten, Lenkrad und Controller
func steer_input() -> float:
	var s := Input.get_action_strength("steer_left") - Input.get_action_strength("steer_right")
	if GameSettings.steer_mode == "wheel" and main != null and main.hud != null and main.hud.wheel.visible:
		s += main.hud.wheel.value
	return clampf(s, -1.0, 1.0)
