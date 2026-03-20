extends ColorRect
class_name Tile

var tile_index: int = -1
var tile_type: String = "start"
var tile_name: String = ""
var cost: int = 0
var tribute: int = 0
var tax_amount: int = 0
var owner_id: int = -1
var effect_values: Array = []
var move_targets: Array = []

@onready var title_label: Label = $VBox/Title
@onready var subtitle_label: Label = $VBox/SubTitle
@onready var owner_label: Label = $VBox/Owner

func setup_tile(index_value: int, data: Dictionary) -> void:
	tile_index = index_value
	tile_type = data.get("type", "start")
	tile_name = data.get("name", "Territorio")
	cost = data.get("cost", 0)
	tribute = data.get("tribute", 0)
	tax_amount = data.get("tax", 0)
	owner_id = int(data.get("owner", -1))
	effect_values = data.get("effect_values", [])
	move_targets = data.get("move_targets", [])

	color = _resolve_color(tile_type)
	_refresh_labels()

func set_territory_owner(new_owner_id: int) -> void:
	owner_id = new_owner_id
	_refresh_labels()

func clear_owner() -> void:
	owner_id = -1
	_refresh_labels()

func _refresh_labels() -> void:
	title_label.text = tile_name
	match tile_type:
		"territory":
			subtitle_label.text = "Custo %d | Tributo %d" % [cost, tribute]
		"tax":
			subtitle_label.text = "Taxa Real: %d ouro" % tax_amount
		"gain_gold":
			if effect_values.size() >= 2:
				subtitle_label.text = "Ganho: +%d ou +%d ouro" % [int(effect_values[0]), int(effect_values[1])]
			else:
				subtitle_label.text = "Ganho de ouro"
		"lose_gold":
			if effect_values.size() >= 2:
				subtitle_label.text = "Perda: -%d ou -%d ouro" % [int(effect_values[0]), int(effect_values[1])]
			else:
				subtitle_label.text = "Perda de ouro"
		"move_to":
			if move_targets.size() >= 2:
				subtitle_label.text = "Mova para indice %d ou %d" % [int(move_targets[0]), int(move_targets[1])]
			else:
				subtitle_label.text = "Movimento forçado"
		"go_to_jail":
			subtitle_label.text = "Acusacao Real: va ao calabouco"
		"jail":
			subtitle_label.text = "Calabouco"
		"start":
			subtitle_label.text = "Portao Inicial"
		_:
			subtitle_label.text = ""

	if owner_id == -1:
		owner_label.text = ""
	else:
		owner_label.text = "Senhor: N%s" % str(owner_id + 1)

func _resolve_color(kind: String) -> Color:
	match kind:
		"start":
			return Color(0.45, 0.75, 0.45)
		"territory":
			return Color(0.75, 0.65, 0.45)
		"tax":
			return Color(0.8, 0.35, 0.35)
		"event":
			return Color(0.45, 0.55, 0.85)
		"gain_gold":
			return Color(0.35, 0.65, 0.35)
		"lose_gold":
			return Color(0.75, 0.4, 0.4)
		"move_to":
			return Color(0.45, 0.55, 0.85)
		"go_to_jail":
			return Color(0.5, 0.5, 0.6)
		"jail":
			return Color(0.45, 0.45, 0.45)
		_:
			return Color(0.6, 0.6, 0.6)
