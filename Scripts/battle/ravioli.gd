class_name Ravioli
extends Node2D
## The rat. Owns his HP, his face and his animations. The battle just tells him what to feel.

signal hp_changed(current: int, maximum: int)

const HP_BAR_WIDTH := 220.0

@export var max_hp := 100
## Expression name -> full body texture. Missing expressions fall back to "neutral".
@export var expression_textures: Dictionary[StringName, Texture2D] = {}

var hp := 100

var _talk_time_left := 0.0

@onready var sprite: Sprite2D = $Body/Sprite
@onready var animation_player: AnimationPlayer = $AnimationPlayer
@onready var hp_bar: Node2D = $HpBar
@onready var hp_fill: ColorRect = $HpBar/Fill


func _ready() -> void:
	hp = max_hp
	hp_bar.modulate.a = 0.0
	set_expression(&"neutral")


func set_expression(expression: StringName) -> void:
	var texture: Texture2D = expression_textures.get(expression, expression_textures.get(&"neutral"))
	if texture != null:
		sprite.texture = texture


func play_reaction(animation_name: StringName) -> void:
	animation_player.play(animation_name)
	# Possum is Ravioli's death pose, so do not get back up into idle afterward.
	if animation_name != &"possum":
		animation_player.queue(&"idle")


func play_and_wait(animation_name: StringName) -> void:
	animation_player.play(animation_name)
	await animation_player.animation_finished


func talk_for(seconds: float) -> void:
	_talk_time_left = seconds
	animation_player.play(&"talk")


func take_damage(amount: int) -> void:
	hp = maxi(hp - amount, 0)
	hp_changed.emit(hp, max_hp)
	hp_fill.size.x = HP_BAR_WIDTH * float(hp) / float(max_hp)
	var tween := create_tween()
	tween.tween_property(hp_bar, "modulate:a", 1.0, 0.1)
	tween.tween_interval(1.4)
	tween.tween_property(hp_bar, "modulate:a", 0.0, 0.4)


func get_hp_ratio() -> float:
	return float(hp) / float(max_hp)


func _process(delta: float) -> void:
	if _talk_time_left <= 0.0:
		return
	_talk_time_left -= delta
	if _talk_time_left <= 0.0 and animation_player.current_animation == &"talk":
		animation_player.play(&"idle")
