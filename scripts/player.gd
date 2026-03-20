extends Node2D
class_name NoblePlayer

signal bankrupt(player)
signal gold_changed(player)

@export var player_id: int = 0
@export var noble_name: String = "Lorde"
@export var color: Color = Color(0.9, 0.2, 0.2)

var gold: int = 1500
var tile_index: int = 0
var owned_territories: Array[int] = []
var dungeon_turns_remaining: int = 0
var is_bankrupt: bool = false

@onready var token: ColorRect = $Token
@onready var name_label: Label = $NameLabel

func _ready() -> void:
	token.color = color
	name_label.text = "N%s" % str(player_id + 1)

func setup_player(id_value: int, name_value: String, color_value: Color, initial_gold: int) -> void:
	player_id = id_value
	noble_name = name_value
	color = color_value
	gold = initial_gold
	tile_index = 0
	owned_territories.clear()
	dungeon_turns_remaining = 0
	is_bankrupt = false

	if is_inside_tree():
		token.color = color
		name_label.text = "N%s" % str(player_id + 1)

func adjust_gold(amount: int) -> void:
	gold += amount
	if gold < 0:
		gold = 0
	emit_signal("gold_changed", self)
	if gold <= 0 and not is_bankrupt:
		is_bankrupt = true
		emit_signal("bankrupt", self)

func can_pay(amount: int) -> bool:
	return gold >= amount

func add_territory(tile_index_value: int) -> void:
	if not owned_territories.has(tile_index_value):
		owned_territories.append(tile_index_value)

func remove_territory(tile_index_value: int) -> void:
	owned_territories.erase(tile_index_value)
