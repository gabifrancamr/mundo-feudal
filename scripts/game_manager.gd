extends Node
class_name GameManager

const PLAYER_COLORS: Array[Color] = [
	Color(0.85, 0.2, 0.2),
	Color(0.2, 0.75, 0.25),
	Color(0.2, 0.45, 0.85),
	Color(0.85, 0.8, 0.2)
]
const PLAYER_NAMES: Array[String] = [
	"Lorde Rubro",
	"Dama Esmeralda",
	"Conde Safira",
	"Barao Dourado"
]

var players: Array[NoblePlayer] = []
var has_rolled_in_turn: bool = false
var awaiting_territory_choice: bool = false
var pending_tile: Tile = null
var game_started: bool = false
var dungeon_tile_index: int = 0

@onready var board: Board = get_node("../Board")
@onready var turn_manager: TurnManager = get_node("../TurnManager")
@onready var players_selector: OptionButton = get_node("../UI/Panel/Margin/VBox/PlayersSelector")
@onready var status_label: Label = get_node("../UI/Panel/Margin/VBox/StatusLabel")
@onready var current_label: Label = get_node("../UI/Panel/Margin/VBox/CurrentPlayerLabel")
@onready var gold_label: Label = get_node("../UI/Panel/Margin/VBox/GoldLabel")
@onready var owners_label: Label = get_node("../UI/Panel/Margin/VBox/OwnersLabel")
@onready var dice_label: Label = get_node("../UI/Panel/Margin/VBox/DiceLabel")
@onready var start_button: Button = get_node("../UI/Panel/Margin/VBox/Buttons/StartButton")
@onready var roll_button: Button = get_node("../UI/Panel/Margin/VBox/Buttons/RollButton")
@onready var buy_button: Button = get_node("../UI/Panel/Margin/VBox/Buttons/BuyButton")
@onready var pay_dungeon_button: Button = get_node("../UI/Panel/Margin/VBox/Buttons/PayDungeonButton")
@onready var end_turn_button: Button = get_node("../UI/Panel/Margin/VBox/Buttons/EndTurnButton")

func _ready() -> void:
	randomize()
	turn_manager.turn_started.connect(_on_turn_started)
	start_button.pressed.connect(_on_start_pressed)
	roll_button.pressed.connect(_on_roll_pressed)
	buy_button.pressed.connect(_on_buy_pressed)
	pay_dungeon_button.pressed.connect(_on_pay_dungeon_pressed)
	end_turn_button.pressed.connect(_on_end_turn_pressed)
	_set_buttons(false)
	status_label.text = "Selecione o numero de nobres e inicie a partida."

func _on_start_pressed() -> void:
	if game_started:
		return
	var tiles_data: Array = _load_json_array("res://data/tiles_data.json")
	if tiles_data.is_empty():
		status_label.text = "Falha ao carregar os dados de territorios."
		return

	dungeon_tile_index = _find_tile_index_by_type(tiles_data, "jail")
	board.build_board(tiles_data)
	_create_players(players_selector.get_selected_id() + 2)
	board.spawn_players(players)

	turn_manager.setup(players)
	game_started = true
	start_button.disabled = true
	_set_buttons(true)
	status_label.text = "Partida iniciada. O reino aguarda seu destino."
	turn_manager.start_first_turn()

func _create_players(player_count: int) -> void:
	players.clear()
	for i in player_count:
		var p_scene: PackedScene = preload("res://scenes/player.tscn")
		var p: NoblePlayer = p_scene.instantiate()
		p.setup_player(i, PLAYER_NAMES[i], PLAYER_COLORS[i], 1500)
		p.bankrupt.connect(_on_player_bankrupt)
		players.append(p)

func _on_turn_started(player: NoblePlayer) -> void:
	has_rolled_in_turn = false
	awaiting_territory_choice = false
	pending_tile = null
	dice_label.text = "Dados: -"

	if player.dungeon_turns_remaining > 0:
		roll_button.disabled = true
		buy_button.disabled = true
		pay_dungeon_button.disabled = false
		end_turn_button.disabled = false
		status_label.text = "%s esta no calabouco (%d turnos restantes)." % [player.noble_name, player.dungeon_turns_remaining]
	else:
		roll_button.disabled = false
		buy_button.disabled = true
		pay_dungeon_button.disabled = true
		end_turn_button.disabled = true
		status_label.text = "Turno de %s." % player.noble_name
	_update_player_panel(player)

func _on_roll_pressed() -> void:
	if not game_started or has_rolled_in_turn:
		return
	var player: NoblePlayer = turn_manager.get_current_player()
	if player == null:
		return

	var dice_result: Dictionary = Dice.roll_two_dice()
	has_rolled_in_turn = true
	dice_label.text = "Dados: %d + %d = %d" % [dice_result.die_a, dice_result.die_b, dice_result.total]

	var move_result: Dictionary = board.move_player(player, dice_result.total)
	var passed_message: String = ""
	if move_result.passed_start:
		player.adjust_gold(200)
		passed_message = "%s cruzou o portao do reino e recebeu 200 ouro de bonificacao de volta. " % player.noble_name
	elif move_result.tile != null and move_result.tile.tile_type == "start":
		player.adjust_gold(200)
		passed_message = "%s chegou ao portao do reino e recebeu 200 ouro de bonificacao de parada. " % player.noble_name

	_resolve_tile(player, move_result.tile)
	if passed_message != "" and status_label.text != "":
		status_label.text = passed_message + status_label.text
	elif passed_message != "":
		status_label.text = passed_message

	_update_player_panel(player)

func _resolve_tile(player: NoblePlayer, tile: Tile) -> void:
	if tile == null:
		return

	awaiting_territory_choice = false
	pending_tile = null
	buy_button.disabled = true
	end_turn_button.disabled = false

	match tile.tile_type:
		"start":
			status_label.text = "%s chegou ao portao do reino." % player.noble_name
		"territory":
			if tile.owner_id == -1:
				if player.can_pay(tile.cost):
					status_label.text = "%s chegou a %s. Pode comprar por %d ouro." % [player.noble_name, tile.tile_name, tile.cost]
					awaiting_territory_choice = true
					pending_tile = tile
					buy_button.disabled = false
				else:
					status_label.text = "%s chegou a %s, mas nao possui ouro para comprar." % [player.noble_name, tile.tile_name]
			else:
				if tile.owner_id == player.player_id:
					status_label.text = "%s visita seu proprio territorio: %s." % [player.noble_name, tile.tile_name]
				else:
					var territory_owner: NoblePlayer = _find_player_by_id(tile.owner_id)
					_process_tribute(player, territory_owner, tile)
		"tax":
			player.adjust_gold(-tile.tax_amount)
			status_label.text = "%s pagou %d ouro de taxa real." % [player.noble_name, tile.tax_amount]
		"gain_gold":
			_apply_gain_gold_tile(player, tile)
		"lose_gold":
			_apply_lose_gold_tile(player, tile)
		"move_to":
			_apply_move_to_tile(player, tile)
		"go_to_jail":
			_send_to_dungeon(player)
		"jail":
			_send_to_dungeon(player)

	_check_for_winner()
	_update_owners_panel()

func _process_tribute(player: NoblePlayer, territory_owner: NoblePlayer, tile: Tile) -> void:
	if territory_owner == null or territory_owner.is_bankrupt:
		status_label.text = "%s nao possui senhor ativo. Nenhum tributo cobrado." % tile.tile_name
		return

	var tribute_amount: int = tile.tribute
	player.adjust_gold(-tribute_amount)
	territory_owner.adjust_gold(tribute_amount)
	status_label.text = "%s pagou %d ouro de tributo a %s." % [player.noble_name, tribute_amount, territory_owner.noble_name]

func _apply_gain_gold_tile(player: NoblePlayer, tile: Tile) -> void:
	if tile.effect_values.is_empty():
		return
	var amount: int = int(tile.effect_values[randi() % tile.effect_values.size()])
	player.adjust_gold(amount)
	status_label.text = "%s recebeu %d ouro em %s." % [player.noble_name, amount, tile.tile_name]

func _apply_lose_gold_tile(player: NoblePlayer, tile: Tile) -> void:
	if tile.effect_values.is_empty():
		return
	var amount: int = int(tile.effect_values[randi() % tile.effect_values.size()])
	player.adjust_gold(-amount)
	status_label.text = "%s perdeu %d ouro em %s." % [player.noble_name, amount, tile.tile_name]

func _apply_move_to_tile(player: NoblePlayer, tile: Tile) -> void:
	if tile.move_targets.is_empty():
		return
	var destination: int = int(tile.move_targets[randi() % tile.move_targets.size()])
	var move_to_message: String = "%s recebeu ordem de marcha em %s e retornou ao portao do reino." % [player.noble_name, tile.tile_name]
	var landed = board.send_player_to_tile(player, destination)
	_resolve_tile(player, landed)
	if status_label.text != "":
		status_label.text = move_to_message + " " + status_label.text
	else:
		status_label.text = move_to_message

func _send_to_dungeon(player: NoblePlayer) -> void:
	player.dungeon_turns_remaining = 2
	board.send_player_to_tile(player, dungeon_tile_index)
	status_label.text = "%s foi enviado ao calabouco por 2 turnos." % player.noble_name

func _on_buy_pressed() -> void:
	if not awaiting_territory_choice or pending_tile == null:
		return
	var player: NoblePlayer = turn_manager.get_current_player()
	if player == null:
		return
	if pending_tile.owner_id != -1:
		return
	if not player.can_pay(pending_tile.cost):
		status_label.text = "%s nao tem ouro suficiente para comprar o territorio." % player.noble_name
		return

	player.adjust_gold(-pending_tile.cost)
	player.add_territory(pending_tile.tile_index)
	pending_tile.set_territory_owner(player.player_id)
	status_label.text = "%s comprou %s por %d ouro." % [player.noble_name, pending_tile.tile_name, pending_tile.cost]
	awaiting_territory_choice = false
	pending_tile = null
	buy_button.disabled = true
	_update_player_panel(player)
	_update_owners_panel()

func _on_pay_dungeon_pressed() -> void:
	var player: NoblePlayer = turn_manager.get_current_player()
	if player == null or player.dungeon_turns_remaining <= 0:
		return
	var bail_cost: int = 100
	if player.can_pay(bail_cost):
		player.adjust_gold(-bail_cost)
		player.dungeon_turns_remaining = 0
		status_label.text = "%s pagou 100 ouro e saiu do calabouco." % player.noble_name
		roll_button.disabled = false
		pay_dungeon_button.disabled = true
		end_turn_button.disabled = true
	else:
		status_label.text = "%s nao possui ouro para sair do calabouco." % player.noble_name

	_update_player_panel(player)

func _on_end_turn_pressed() -> void:
	var player: NoblePlayer = turn_manager.get_current_player()
	if player == null:
		return

	if player.dungeon_turns_remaining > 0:
		player.dungeon_turns_remaining -= 1
		status_label.text = "%s aguarda no calabouco." % player.noble_name

	turn_manager.advance_turn()

func _on_player_bankrupt(player: NoblePlayer) -> void:
	for tile in board.tiles:
		if tile.owner_id == player.player_id:
			tile.clear_owner()
	status_label.text = "%s perdeu todo o ouro e foi removido da disputa." % player.noble_name
	_check_for_winner()
	_update_owners_panel()

func _check_for_winner() -> void:
	var alive: Array[NoblePlayer] = []
	for p in players:
		if not p.is_bankrupt:
			alive.append(p)
	if alive.size() == 1 and game_started:
		status_label.text = "%s venceu e tornou-se soberano do reino!" % alive[0].noble_name
		_set_buttons(false)

func _find_player_by_id(player_id: int) -> NoblePlayer:
	for p in players:
		if p.player_id == player_id:
			return p
	return null

func _find_tile_index_by_type(tile_data: Array, tile_type: String) -> int:
	for i in tile_data.size():
		if tile_data[i].get("type", "") == tile_type:
			return i
	return 0

func _update_player_panel(player: NoblePlayer) -> void:
	current_label.text = "Nobre atual: %s" % player.noble_name
	gold_label.text = "Ouro: %d" % player.gold

func _update_owners_panel() -> void:
	var lines: Array[String] = []
	for tile in board.tiles:
		if tile.tile_type == "territory" and tile.owner_id != -1:
			lines.append("%s -> N%s" % [tile.tile_name, str(tile.owner_id + 1)])
	owners_label.text = "Territorios: nenhum"
	if not lines.is_empty():
		owners_label.text = "Territorios:\n%s" % "\n".join(lines)

func _set_buttons(enabled: bool) -> void:
	roll_button.disabled = not enabled
	buy_button.disabled = true
	pay_dungeon_button.disabled = true
	end_turn_button.disabled = not enabled

func _load_json_array(path: String) -> Array:
	if not FileAccess.file_exists(path):
		return []
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return []
	var parsed = JSON.parse_string(file.get_as_text())
	if parsed is Array:
		return parsed
	return []
