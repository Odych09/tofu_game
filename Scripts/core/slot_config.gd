class_name SlotConfig
extends Resource

@export var spin_cost := 3
@export var lose_weight := 55.0
@export var duplicate_refund := 5
@export var symbols: Array[SlotSymbol] = []
@export var prizes: Array[SlotPrize] = []


func roll_prize() -> SlotPrize:
	var total := lose_weight
	for prize in prizes:
		total += prize.weight
	var roll := randf() * total
	for prize in prizes:
		roll -= prize.weight
		if roll < 0.0:
			return prize
	return null


func texture_for(symbol_id: StringName) -> Texture2D:
	for symbol in symbols:
		if symbol.id == symbol_id:
			return symbol.texture
	return null


func random_symbol_id() -> StringName:
	return symbols[randi() % symbols.size()].id


func losing_middle_ids() -> Array[StringName]:
	var ids: Array[StringName] = []
	while ids.size() < 3 or (ids[0] == ids[1] and ids[1] == ids[2]):
		ids.clear()
		for index in 3:
			ids.append(random_symbol_id())
	return ids
