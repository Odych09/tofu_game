class_name SlotPrize
extends Resource

enum Reward { SCRAP, ITEM, FREE_SPINS, LOSE_SCRAP }

@export var symbol_id := &"seven"
@export var weight := 1.0
@export var reward := Reward.SCRAP
@export var amount := 10
@export var item_variable := &""
@export var item_name := ""
@export var banner_text := "WINNER!"
@export var is_big_win := false
@export var achievement_id := &""
