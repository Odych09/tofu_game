extends Area2D



func _on_body_entered(body: Node2D) -> void:
	if body.is_in_group("player"):
		DialFox.start("res://resources/dialogues/testing.dlg")
		print("Ew")
