class_name Bank
extends Node
## Sparkonto bei der Vegas Bank mit Zinseszins. Speichert nebenbei regelmäßig den Spielstand.

const INTEREST := 0.0025       ## Zins pro Minute auf dem Sparkonto (0,25 %)
const AUTOSAVE := 8.0          ## Sekunden zwischen zwei automatischen Speicherungen

var save: SaveGame
var _save_t := 0.0
var _interest_t := 0.0


func deposit(amount: int) -> void:
	amount = mini(amount, save.money)
	if amount <= 0:
		return
	save.money -= amount
	save.savings += amount
	save.save_game()


func withdraw(amount: int) -> void:
	amount = mini(amount, int(save.savings))
	if amount <= 0:
		return
	save.savings -= amount
	save.money += amount
	save.save_game()


func _process(delta: float) -> void:
	if save == null:
		return
	_interest_t += delta
	if _interest_t >= 60.0:
		_interest_t -= 60.0
		if save.savings > 0.0:
			save.savings *= 1.0 + INTEREST
	_save_t += delta
	if _save_t >= AUTOSAVE:
		_save_t -= AUTOSAVE
		save.save_game()
