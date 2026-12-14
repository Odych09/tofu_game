extends CanvasLayer

@onready var scrap_label: Label = %ScrapLabel
@onready var item_label: Label = %ItemLabel

var item_tween: Tween


func _ready() -> void:
	item_label.modulate.a = 0.0
	update_scrap(DialFox.variables.get("scrap", 0))
	DialFox.variable_changed.connect(on_variable_changed)
	DialFox.register_command("give_item", on_give_item)


func _exit_tree() -> void:
	DialFox.variable_changed.disconnect(on_variable_changed)
	DialFox.unregister_command("give_item")


func on_variable_changed(variable_name: String, value: Variant) -> void:
	if variable_name == "scrap":
		update_scrap(value)


func update_scrap(amount: int) -> void:
	scrap_label.text = "SCRAP  %d" % amount


func on_give_item(args: Array) -> void:
	show_message("GOT  %s" % " ".join(args).to_upper())


func show_message(text: String) -> void:
	item_label.text = text
	if item_tween:
		item_tween.kill()
	item_tween = create_tween()
	item_tween.tween_property(item_label, "modulate:a", 1.0, 0.15)
	item_tween.tween_interval(2.2)
	item_tween.tween_property(item_label, "modulate:a", 0.0, 0.5)
