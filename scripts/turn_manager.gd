extends Node
class_name TurnManager

signal turn_started(player)
signal turn_ended(player)

var players: Array = []
var current_index: int = -1

func setup(new_players: Array) -> void:
	players = new_players.duplicate()
	current_index = -1

func start_first_turn() -> void:
	if players.is_empty():
		return
	current_index = 0
	emit_signal("turn_started", players[current_index])

func get_current_player():
	if current_index < 0 or current_index >= players.size():
		return null
	return players[current_index]

func advance_turn() -> void:
	if players.is_empty():
		return
	var current_player = get_current_player()
	if current_player != null:
		emit_signal("turn_ended", current_player)

	var attempts: int = 0
	while attempts < players.size():
		current_index = (current_index + 1) % players.size()
		var candidate = players[current_index]
		if candidate != null and not candidate.is_bankrupt:
			emit_signal("turn_started", candidate)
			return
		attempts += 1
