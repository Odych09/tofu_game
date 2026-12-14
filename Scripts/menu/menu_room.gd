extends Node3D

enum Mode { ROOM, MOVING, TV }

const ZOOM_TIME := 1.5

@onready var camera: Camera3D = $Camera
@onready var viewport: SubViewport = $ScreenViewport
@onready var tv_ui: TvScreen = $ScreenViewport/TvScreen
@onready var screen: MeshInstance3D = $Tv/Screen
@onready var room_view: Marker3D = $Views/Room
@onready var tv_view: Marker3D = $Views/Tv
@onready var prompt: Label = $Overlay/Prompt
@onready var fade: ColorRect = $Overlay/Fade
@onready var music: AudioStreamPlayer = $Music

var mode := Mode.ROOM
var screen_material: ShaderMaterial
var blink: Tween
var time := 0.0
var sway := 1.0
var look := Vector2.ZERO


func _ready() -> void:
	screen_material = screen.material_override as ShaderMaterial
	screen_material.set_shader_parameter("screen_tex", viewport.get_texture())
	tv_ui.exit_requested.connect(leave_tv)
	tv_ui.page_changed.connect(flash_static.bind(0.55, 0.18))
	music.stream.loop = true
	music.play()
	camera.global_transform = room_view.global_transform
	fade.color.a = 1.0
	create_tween().tween_property(fade, "color:a", 0.0, 0.9)
	start_blink()


func _process(delta: float) -> void:
	time += delta
	if mode != Mode.ROOM:
		return
	sway = move_toward(sway, 1.0, delta * 1.5)
	var size := get_viewport().get_visible_rect().size
	var mouse := (get_viewport().get_mouse_position() / size - Vector2(0.5, 0.5)).clamp(Vector2(-0.5, -0.5), Vector2(0.5, 0.5))
	look = look.lerp(mouse, delta * 3.0)
	var offset := Vector3(sin(time * 0.35) * 0.05 + look.x * 0.25, sin(time * 0.27) * 0.03 - look.y * 0.15, 0.0) * sway
	camera.global_basis = room_view.global_basis
	camera.global_position = room_view.global_position + room_view.global_basis * offset


func _input(event: InputEvent) -> void:
	if mode == Mode.ROOM:
		if event.is_action_pressed("ui_cancel"):
			ScreenWipe.quit_game(get_tree())
		elif is_start_event(event):
			enter_tv()
	elif mode == Mode.TV:
		forward_to_tv(event)


func is_start_event(event: InputEvent) -> bool:
	if event is InputEventMouseButton:
		return event.pressed and event.button_index == MOUSE_BUTTON_LEFT
	return event.is_action_pressed("ui_accept") or event.is_action_pressed("jump")


func forward_to_tv(event: InputEvent) -> void:
	if event is InputEventMouse:
		var uv := screen_uv(event.position)
		if uv.x < 0.0:
			return
		var mapped := event.duplicate() as InputEventMouse
		mapped.position = uv * Vector2(viewport.size)
		mapped.global_position = mapped.position
		viewport.push_input(mapped, true)
	else:
		viewport.push_input(event)
	get_viewport().set_input_as_handled()


func screen_uv(point: Vector2) -> Vector2:
	var origin := camera.project_ray_origin(point)
	var direction := camera.project_ray_normal(point)
	var hit: Variant = Plane(screen.global_basis.z, screen.global_position).intersects_ray(origin, direction)
	if hit == null:
		return Vector2(-1.0, -1.0)
	var local := screen.to_local(hit)
	var size := (screen.mesh as PlaneMesh).size
	var uv := Vector2(local.x / size.x + 0.5, 0.5 - local.y / size.y)
	return uv if Rect2(0.0, 0.0, 1.0, 1.0).has_point(uv) else Vector2(-1.0, -1.0)


func start_blink() -> void:
	blink = create_tween().set_loops()
	blink.tween_property(prompt, "modulate:a", 0.3, 0.7)
	blink.tween_property(prompt, "modulate:a", 1.0, 0.7)


func enter_tv() -> void:
	mode = Mode.MOVING
	blink.kill()
	create_tween().tween_property(prompt, "modulate:a", 0.0, 0.25)
	fly_camera(tv_view.global_transform, ZOOM_TIME)
	get_tree().create_timer(ZOOM_TIME * 0.55).timeout.connect(func() -> void:
		tv_ui.show_page(TvScreen.HOME_PAGE, false)
		flash_static(1.0, 0.5))
	await get_tree().create_timer(ZOOM_TIME).timeout
	mode = Mode.TV


func leave_tv() -> void:
	mode = Mode.MOVING
	sway = 0.0
	fly_camera(room_view.global_transform, ZOOM_TIME * 0.8)
	get_tree().create_timer(0.3).timeout.connect(func() -> void:
		tv_ui.show_page(TvScreen.FIRST_PAGE, false)
		flash_static(1.0, 0.4))
	await get_tree().create_timer(ZOOM_TIME * 0.8).timeout
	mode = Mode.ROOM
	prompt.modulate.a = 1.0
	start_blink()


func fly_camera(target: Transform3D, duration: float) -> void:
	var from := camera.global_transform
	var tween := create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tween.tween_method(func(t: float) -> void: camera.global_transform = from.interpolate_with(target, t), 0.0, 1.0, duration)


func flash_static(amount: float, duration: float) -> void:
	var tween := create_tween()
	tween.tween_method(func(value: float) -> void: screen_material.set_shader_parameter("static_amount", value), amount, 0.0, duration)
