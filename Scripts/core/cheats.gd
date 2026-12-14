extends Node

signal cheat_unlocked(data: CheatData)
signal cheat_changed(id: StringName, is_on: bool)

enum CodeResult { WRONG, UNLOCKED, ALREADY_UNLOCKED }

const GAMBLING_FREE_SPINS := 5
const GAMBLING_SCRAP := 20
const PRICE_VARIABLES := {
	"sauce_price": "sauce_base",
	"pick_price": "pick_base",
}

@onready var debug_overlay: CanvasLayer = $DebugOverlay

var last_entered: CheatData


func _ready() -> void:
	DialFox.dialogue_started.connect(sync_dialogue_variables)
	cheat_changed.connect(on_cheat_changed)
	debug_overlay.visible = is_active(&"code")
	sync_dialogue_variables()


func all_cheats() -> Array[CheatData]:
	return Game.CHEATS.cheats


func find_cheat(id: StringName) -> CheatData:
	for data in all_cheats():
		if data.id == id:
			return data
	return null


func is_unlocked(id: StringName) -> bool:
	return SaveData.config.get_value("cheats_unlocked", id, false)


func is_active(id: StringName) -> bool:
	return SaveData.config.get_value("cheats_active", id, false)


func unlocked_count() -> int:
	var count := 0
	for data in all_cheats():
		if is_unlocked(data.id):
			count += 1
	return count


func blocks_records() -> bool:
	for data in all_cheats():
		if data.blocks_records and is_active(data.id):
			return true
	return false


func enter_code(text: String) -> CodeResult:
	last_entered = null
	var cleaned := text.to_lower().strip_edges().replace(" ", "").replace("'", "").replace("-", "")
	for data in all_cheats():
		if data.code != cleaned:
			continue
		last_entered = data
		if is_unlocked(data.id):
			return CodeResult.ALREADY_UNLOCKED
		unlock(data)
		return CodeResult.UNLOCKED
	return CodeResult.WRONG


func unlock(data: CheatData) -> void:
	SaveData.config.set_value("cheats_unlocked", data.id, true)
	cheat_unlocked.emit(data)
	Achievements.show_banner("CHEAT UNLOCKED", data.title)
	if data.kind == CheatData.Kind.ONE_SHOT:
		redeem(data)
		SaveData.save()
	else:
		set_active(data.id, true)
	if unlocked_count() == all_cheats().size():
		Achievements.unlock(&"code_master")


func set_active(id: StringName, is_on: bool) -> void:
	SaveData.config.set_value("cheats_active", id, is_on)
	SaveData.save()
	cheat_changed.emit(id, is_on)


func redeem(data: CheatData) -> void:
	if data.id == &"gambling":
		Wallet.add_free_spins(GAMBLING_FREE_SPINS)
		Wallet.add_scrap(GAMBLING_SCRAP)


func on_cheat_changed(id: StringName, is_on: bool) -> void:
	if id == &"code":
		debug_overlay.visible = is_on
	elif id == &"mafia":
		sync_dialogue_variables()


func sync_dialogue_variables() -> void:
	for price_variable in PRICE_VARIABLES:
		var base_price: int = int(DialFox.variables.get(PRICE_VARIABLES[price_variable], 0))
		DialFox.variables[price_variable] = Wallet.discounted(base_price)
	DialFox.variables["family"] = is_active(&"mafia")
