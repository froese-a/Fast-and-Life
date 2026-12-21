extends SceneTree
var main: Node3D
var frame := 0
func _initialize() -> void:
	SaveGame.disabled = true
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
func _save(n: String) -> void:
	root.get_texture().get_image().save_png("/mnt/project-files/shots_foot/%s.png" % n)
func _process(_d: float) -> bool:
	frame += 1
	match frame:
		5:
			main.hud._help.visible = false
			main.save.money = 5000
			main._open_casino()
			main.casino_ui._rng.seed = 7
			main.casino_ui.bj_deal()
		30:
			_save("casino_bj")
			main.casino_ui.bj_stand()
			main.casino_ui._show_page("poker")
			main.casino_ui.poker_action()
		60:
			main.casino_ui._pk_hold[1] = true
			main.casino_ui._pk_hold[3] = true
			main.casino_ui._pk_redraw()
		70:
			_save("casino_poker")
			main.casino_ui._show_page("slot")
			main.casino_ui.slot_spin()
		160:
			_save("casino_slots")
			quit()
	return false
