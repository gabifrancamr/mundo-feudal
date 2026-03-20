extends Control
class_name Board

signal landed_on_tile(player, tile)

@export var tile_scene: PackedScene
@export var player_scene: PackedScene

var tiles: Array[Tile] = []
var player_nodes: Dictionary = {}
var tile_data_cache: Array = []

@onready var tiles_container: Control = $TilesContainer
@onready var players_container: Node2D = $PlayersContainer

func build_board(tile_data: Array) -> void:
	tile_data_cache = tile_data.duplicate(true)
	for child in tiles_container.get_children():
		child.queue_free()
	tiles.clear()

	var positions = _build_tile_positions(tile_data.size())
	for i in tile_data.size():
		var tile_instance: Tile = tile_scene.instantiate()
		tiles_container.add_child(tile_instance)
		tile_instance.position = positions[i]
		tile_instance.setup_tile(i, tile_data[i])
		tiles.append(tile_instance)

func spawn_players(players: Array) -> void:
	for child in players_container.get_children():
		child.queue_free()
	player_nodes.clear()

	for p in players:
		var player_node: NoblePlayer = player_scene.instantiate()
		players_container.add_child(player_node)
		player_node.setup_player(p.player_id, p.noble_name, p.color, p.gold)
		player_node.position = _get_player_position(0, p.player_id)
		player_nodes[p.player_id] = player_node

func get_tile(index_value: int) -> Tile:
	if index_value < 0 or index_value >= tiles.size():
		return null
	return tiles[index_value]

func move_player(player: NoblePlayer, steps: int) -> Dictionary:
	var previous_index: int = player.tile_index
	var tile_count: int = tiles.size()
	var next_index: int = posmod(previous_index - steps, tile_count)
	# Em sentido horario, cruza o portao ao "passar" do indice 0 para o ultimo.
	# Sair do proprio portao no inicio do turno nao conta como cruzar.
	var passed_start: bool = steps > previous_index and previous_index > 0

	player.tile_index = next_index
	player.position = _get_player_position(next_index, player.player_id)
	var visual_player: NoblePlayer = get_player_node(player.player_id)
	if visual_player != null:
		visual_player.tile_index = next_index
		visual_player.position = _get_player_position(next_index, player.player_id)

	var landed: Tile = get_tile(next_index)
	emit_signal("landed_on_tile", player, landed)
	return {
		"tile": landed,
		"passed_start": passed_start
	}

func send_player_to_tile(player: NoblePlayer, tile_index_value: int) -> Tile:
	player.tile_index = tile_index_value
	player.position = _get_player_position(tile_index_value, player.player_id)
	var visual_player: NoblePlayer = get_player_node(player.player_id)
	if visual_player != null:
		visual_player.tile_index = tile_index_value
		visual_player.position = _get_player_position(tile_index_value, player.player_id)
	var landed: Tile = get_tile(tile_index_value)
	emit_signal("landed_on_tile", player, landed)
	return landed

func get_player_node(player_id: int) -> NoblePlayer:
	return player_nodes.get(player_id)

func _build_tile_positions(count: int) -> Array[Vector2]:
	var side: int = 5
	var cell_size: int = 120
	var left: int = 20
	var top: int = 20
	var points: Array[Vector2] = []

	for x in side:
		points.append(Vector2(left + x * cell_size, top + (side - 1) * cell_size))
	for y in range(side - 2, -1, -1):
		points.append(Vector2(left + (side - 1) * cell_size, top + y * cell_size))
	for x in range(side - 2, -1, -1):
		points.append(Vector2(left + x * cell_size, top))
	for y in range(1, side - 1):
		points.append(Vector2(left, top + y * cell_size))

	if count <= points.size():
		return points.slice(0, count)

	while points.size() < count:
		points.append(points[points.size() % 16])
	return points

func _get_player_position(tile_index_value: int, player_id_value: int) -> Vector2:
	var tile_node: Tile = get_tile(tile_index_value)
	if tile_node == null:
		return Vector2.ZERO
	var offsets: Array[Vector2] = [
		Vector2(10, 10),
		Vector2(56, 10),
		Vector2(10, 56),
		Vector2(56, 56)
	]
	return tile_node.position + offsets[player_id_value % offsets.size()]
