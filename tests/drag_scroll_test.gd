extends SceneTree
## Autohaus: Liste mit dem Finger auf den Einträgen scrollen (nicht nur am Balken).
## Ziehen wählt kein Auto aus, Tippen schon.
var main: Node3D
var frame := 0
var fails := []
var dealer: Node
var scroll: ScrollContainer
var sel_before := ""
var p0 := Vector2.ZERO


func _initialize() -> void:
	SaveGame.disabled = true
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)


func _btn(pressed: bool, pos: Vector2) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.pressed = pressed
	e.button_mask = MOUSE_BUTTON_MASK_LEFT if pressed else 0
	e.position = pos
	e.global_position = pos
	root.push_input(e)


func _move(pos: Vector2, rel: Vector2) -> void:
	var e := InputEventMouseMotion.new()
	e.button_mask = MOUSE_BUTTON_MASK_LEFT
	e.position = pos
	e.global_position = pos
	e.relative = rel
	root.push_input(e)


func _center(c: Control) -> Vector2:
	return root.get_final_transform() * (c.get_global_transform_with_canvas() * (c.size * 0.5))


func _find_scroll(n: Node) -> ScrollContainer:
	for ch in n.get_children():
		if ch is ScrollContainer:
			return ch
		var r := _find_scroll(ch)
		if r:
			return r
	return null


func _process(_d: float) -> bool:
	frame += 1
	if frame == 10:
		main.hud._help.visible = false
		main._open_dealer()
	elif frame == 20:
		dealer = main.dealer_ui
		scroll = _find_scroll(dealer)
		sel_before = dealer.selected
		var item: Control = dealer._list.get_child(2)
		p0 = _center(item)
		_btn(true, p0)
	elif frame >= 21 and frame <= 30:
		# 25 Pixel (Spielfläche) pro Bild nach oben ziehen
		var step := root.get_final_transform().basis_xform(Vector2(0, -25))
		_move(p0 + step * (frame - 20), step)
	elif frame == 31:
		print("beim Loslassen: ", scroll.scroll_vertical, " max ", scroll.get_v_scroll_bar().max_value - scroll.size.y)
		_btn(false, p0 + root.get_final_transform().basis_xform(Vector2(0, -250)))
	elif frame == 36:
		print("gescrollt: %d px, Auswahl %s -> %s" % [scroll.scroll_vertical, sel_before, dealer.selected])
		if scroll.scroll_vertical < 200:
			fails.append("Liste lässt sich nicht auf den Einträgen scrollen (%d px)" % scroll.scroll_vertical)
		if dealer.selected != sel_before:
			fails.append("Ziehen hat ein Auto ausgewählt")
		# Tippen wählt weiter aus
		var item: Control = dealer._list.get_child(dealer._list.get_child_count() - 1)
		scroll.ensure_control_visible(item)
	elif frame == 40:
		var item: Control = dealer._list.get_child(dealer._list.get_child_count() - 1)
		p0 = _center(item)
		_btn(true, p0)
	elif frame == 41:
		_btn(false, p0)
	elif frame == 45:
		var last: String = (CarData.BIKES if dealer.bikes else CarData.ORDER)[-1]
		print("nach Tippen: ", dealer.selected)
		if dealer.selected != last:
			fails.append("Tippen wählt kein Auto mehr aus")
		print("FEHLER: ", "keine" if fails.is_empty() else ", ".join(fails))
		quit(1 if fails.size() > 0 else 0)
	return false
