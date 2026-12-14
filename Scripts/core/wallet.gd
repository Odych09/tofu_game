class_name Wallet
extends RefCounted

const FAMILY_DISCOUNT := 0.5


static func scrap() -> int:
	return int(DialFox.variables.get("scrap", 0))


static func set_scrap(amount: int) -> void:
	amount = maxi(amount, 0)
	DialFox.variables["scrap"] = amount
	DialFox.variable_changed.emit("scrap", amount)


static func add_scrap(amount: int) -> void:
	set_scrap(scrap() + amount)


static func spend_scrap(amount: int) -> bool:
	if scrap() < amount:
		return false
	set_scrap(scrap() - amount)
	return true


static func free_spins() -> int:
	return int(DialFox.variables.get("free_spins", 0))


static func add_free_spins(amount: int) -> void:
	DialFox.variables["free_spins"] = free_spins() + amount
	DialFox.variable_changed.emit("free_spins", free_spins())


static func use_free_spin() -> bool:
	if free_spins() <= 0:
		return false
	add_free_spins(-1)
	return true


static func discounted(price: int) -> int:
	if Cheats.is_active(&"mafia"):
		return ceili(price * FAMILY_DISCOUNT)
	return price
