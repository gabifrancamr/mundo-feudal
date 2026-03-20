extends RefCounted
class_name Dice

static func roll_two_dice() -> Dictionary:
	var die_a: int = randi_range(1, 6)
	var die_b: int = randi_range(1, 6)
	return {
		"die_a": die_a,
		"die_b": die_b,
		"total": die_a + die_b
	}
