@tool
extends VBoxContainer

const Style := preload("ds_style.gd")

signal changed(prop: String)

var resource: Resource
var show_advanced: bool = true
var _refreshers: Array[Callable] = []
var _refreshing: bool = false
var _collapsed: Dictionary = {}


func build(res: Resource, schema: Array) -> void:
	for c in get_children():
		remove_child(c)
		c.queue_free()
	_refreshers.clear()
	resource = res
	if res == null:
		return
	add_theme_constant_override("separation", 4)
	var body: VBoxContainer = self
	var pending_title := ""
	for entry in schema:
		var e: Dictionary = entry
		if e.has("section"):
			pending_title = String(e["section"])
			body = null
			continue
		if bool(e.get("adv", false)) and not show_advanced:
			continue
		if body == null:
			body = _section(pending_title)
		_row(body, e)
	refresh()


func refresh() -> void:
	_refreshing = true
	for r in _refreshers:
		r.call()
	_refreshing = false


func _section(title: String) -> VBoxContainer:
	var wrap := VBoxContainer.new()
	wrap.add_theme_constant_override("separation", 2)
	add_child(wrap)
	var head := Button.new()
	head.flat = true
	head.toggle_mode = true
	head.alignment = HORIZONTAL_ALIGNMENT_LEFT
	head.text = title
	head.button_pressed = not _collapsed.get(title, false)
	wrap.add_child(head)
	var line := HSeparator.new()
	wrap.add_child(line)
	var body := VBoxContainer.new()
	body.add_theme_constant_override("separation", 5)
	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 6)
	margin.add_theme_constant_override("margin_top", 4)
	margin.add_theme_constant_override("margin_bottom", 12)
	margin.add_child(body)
	wrap.add_child(margin)
	var arrow := func(open: bool):
		var ic := Style.icon("GuiTreeArrowDown" if open else "GuiTreeArrowRight")
		if ic != null:
			head.icon = ic
		margin.visible = open
	arrow.call(head.button_pressed)
	head.toggled.connect(func(open: bool):
		_collapsed[title] = not open
		arrow.call(open))
	return body


func _row(parent: Control, e: Dictionary) -> void:
	var prop := String(e["prop"])
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	parent.add_child(row)
	var lab := Label.new()
	lab.text = String(e.get("label", Style.pretty(prop)))
	lab.custom_minimum_size.x = 150
	lab.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	lab.tooltip_text = String(e.get("tip", ""))
	lab.mouse_filter = Control.MOUSE_FILTER_PASS
	row.add_child(lab)
	var ctl: Control = null
	match String(e.get("type", "string")):
		"color": ctl = _color(prop)
		"bool": ctl = _bool(prop)
		"int": ctl = _number(prop, e, true)
		"float": ctl = _number(prop, e, false)
		"enum": ctl = _enum(prop, e)
		"vec2": ctl = _vec2(prop, e)
		"resource": ctl = _resource(prop, e)
		"text": ctl = _text(prop)
		_: ctl = _string(prop, e)
	ctl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if lab.tooltip_text != "":
		ctl.tooltip_text = lab.tooltip_text
	row.add_child(ctl)


func _commit(prop: String, value: Variant) -> void:
	if _refreshing or resource == null:
		return
	resource.set(prop, value)
	resource.emit_changed()
	changed.emit(prop)


func _color(prop: String) -> Control:
	var b := ColorPickerButton.new()
	b.edit_alpha = true
	b.custom_minimum_size = Vector2(0, 28)
	b.color_changed.connect(func(c: Color): _commit(prop, c))
	_refreshers.append(func(): b.color = resource.get(prop))
	return b


func _bool(prop: String) -> Control:
	var c := CheckButton.new()
	c.toggled.connect(func(on: bool): _commit(prop, on))
	_refreshers.append(func(): c.set_pressed_no_signal(bool(resource.get(prop))))
	return c


func _number(prop: String, e: Dictionary, is_int: bool) -> Control:
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 8)
	var has_range := e.has("min") and e.has("max")
	var step := float(e.get("step", 1.0 if is_int else 0.01))
	var spin := SpinBox.new()
	spin.step = step
	spin.allow_greater = not has_range
	spin.allow_lesser = not has_range
	spin.min_value = float(e.get("min", -100000.0))
	spin.max_value = float(e.get("max", 100000.0))
	spin.custom_minimum_size.x = 86
	var slider: HSlider = null
	if has_range:
		slider = HSlider.new()
		slider.min_value = float(e["min"])
		slider.max_value = float(e["max"])
		slider.step = step
		slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		hb.add_child(slider)
	else:
		spin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hb.add_child(spin)
	var apply := func(v: float):
		_commit(prop, int(round(v)) if is_int else v)
	spin.value_changed.connect(func(v: float):
		if slider != null:
			slider.set_value_no_signal(v)
		apply.call(v))
	if slider != null:
		slider.value_changed.connect(func(v: float):
			spin.set_value_no_signal(v)
			apply.call(v))
	_refreshers.append(func():
		var v := float(resource.get(prop))
		spin.set_value_no_signal(v)
		if slider != null:
			slider.set_value_no_signal(v))
	return hb


func _enum(prop: String, e: Dictionary) -> Control:
	var o := OptionButton.new()
	for opt in e.get("options", []):
		o.add_item(String(opt))
	o.item_selected.connect(func(i: int): _commit(prop, i))
	_refreshers.append(func(): o.select(int(resource.get(prop))))
	return o


func _vec2(prop: String, e: Dictionary) -> Control:
	var hb := HBoxContainer.new()
	var sx := SpinBox.new()
	var sy := SpinBox.new()
	for s: SpinBox in [sx, sy]:
		s.step = float(e.get("step", 1.0))
		s.allow_greater = true
		s.allow_lesser = true
		s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		s.min_value = -10000
		s.max_value = 10000
		hb.add_child(s)
	var push := func(_v: float): _commit(prop, Vector2(sx.value, sy.value))
	sx.value_changed.connect(push)
	sy.value_changed.connect(push)
	_refreshers.append(func():
		var v: Vector2 = resource.get(prop)
		sx.set_value_no_signal(v.x)
		sy.set_value_no_signal(v.y))
	return hb


func _resource(prop: String, e: Dictionary) -> Control:
	var p := EditorResourcePicker.new()
	p.base_type = String(e.get("base", "Resource"))
	p.resource_changed.connect(func(r: Resource): _commit(prop, r))
	_refreshers.append(func(): p.edited_resource = resource.get(prop))
	return p


func _string(prop: String, e: Dictionary) -> Control:
	var l := LineEdit.new()
	l.placeholder_text = String(e.get("placeholder", ""))
	l.text_changed.connect(func(t: String): _commit(prop, t))
	_refreshers.append(func():
		var v := String(resource.get(prop))
		if l.text != v:
			l.text = v)
	return l


func _text(prop: String) -> Control:
	var t := TextEdit.new()
	t.custom_minimum_size.y = 70
	t.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	t.text_changed.connect(func(): _commit(prop, t.text))
	_refreshers.append(func():
		var v := String(resource.get(prop))
		if t.text != v:
			t.text = v)
	return t
