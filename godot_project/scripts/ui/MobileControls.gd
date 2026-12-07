extends Control

signal move_changed(direction: Vector2)
signal look_delta(delta: Vector2)
signal jump_pressed
signal interact_pressed

var _joy_touch_index: int = -1
var _look_touch_index: int = -1
var _joy_center: Vector2 = Vector2.ZERO
var _joy_knob: Vector2 = Vector2.ZERO
var _joy_radius: float = 82.0
var _interact_btn: Button
var _jump_btn: Button
var _look_hint: Label

func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_PASS
	_build_action_buttons()

func _build_action_buttons() -> void:
	var btn_style := StyleBoxFlat.new()
	btn_style.bg_color = Color(0.11, 0.24, 0.19, 0.88)
	btn_style.border_color = Color(0.92, 0.75, 0.34, 0.95)
	btn_style.set_border_width_all(3)
	btn_style.set_corner_radius_all(56)

	var btn_pressed := btn_style.duplicate()
	btn_pressed.bg_color = Color(0.89, 0.72, 0.30, 0.92)

	_jump_btn = Button.new()
	_jump_btn.text = "JUMP"
	_jump_btn.custom_minimum_size = Vector2(114, 114)
	_jump_btn.set_anchors_preset(PRESET_BOTTOM_RIGHT)
	_jump_btn.offset_left = -144
	_jump_btn.offset_top = -148
	_jump_btn.offset_right = -30
	_jump_btn.offset_bottom = -34
	_jump_btn.add_theme_font_size_override("font_size", 22)
	_jump_btn.add_theme_stylebox_override("normal", btn_style)
	_jump_btn.add_theme_stylebox_override("hover", btn_style)
	_jump_btn.add_theme_stylebox_override("pressed", btn_pressed)
	_jump_btn.pressed.connect(func(): jump_pressed.emit())
	add_child(_jump_btn)

	var interact_style := StyleBoxFlat.new()
	interact_style.bg_color = Color(0.88, 0.68, 0.24, 0.96)
	interact_style.border_color = Color(1.0, 0.94, 0.72, 1.0)
	interact_style.set_border_width_all(2)
	interact_style.set_corner_radius_all(30)

	_interact_btn = Button.new()
	_interact_btn.text = "INTERACT"
	_interact_btn.visible = false
	_interact_btn.custom_minimum_size = Vector2(230, 62)
	_interact_btn.set_anchors_preset(PRESET_BOTTOM_RIGHT)
	_interact_btn.offset_left = -392
	_interact_btn.offset_top = -124
	_interact_btn.offset_right = -162
	_interact_btn.offset_bottom = -62
	_interact_btn.add_theme_font_size_override("font_size", 19)
	_interact_btn.add_theme_color_override("font_color", Color(0.06, 0.12, 0.09))
	_interact_btn.add_theme_stylebox_override("normal", interact_style)
	_interact_btn.add_theme_stylebox_override("hover", interact_style)
	_interact_btn.pressed.connect(func(): interact_pressed.emit())
	add_child(_interact_btn)

	_look_hint = Label.new()
	_look_hint.text = "Swipe right side gently to rotate camera"
	_look_hint.set_anchors_preset(PRESET_BOTTOM_RIGHT)
	_look_hint.offset_left = -380
	_look_hint.offset_top = -34
	_look_hint.offset_right = -28
	_look_hint.offset_bottom = -8
	_look_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_look_hint.add_theme_font_size_override("font_size", 14)
	_look_hint.modulate = Color(1.0, 0.95, 0.78, 0.72)
	add_child(_look_hint)

func set_interact_prompt(prompt: String) -> void:
	if prompt.is_empty():
		_interact_btn.visible = false
	else:
		_interact_btn.text = prompt
		_interact_btn.visible = true

func _get_default_base() -> Vector2:
	return Vector2(140.0, get_viewport_rect().size.y - 134.0)

func _filter_joystick_vector(raw_norm: Vector2) -> Vector2:
	var mag := raw_norm.length()
	if mag < 0.16:
		return Vector2.ZERO
	var rescaled_mag := clampf((mag - 0.16) / 0.84, 0.0, 1.0)
	var v := raw_norm.normalized() * rescaled_mag

	# Forward/backward straight-axis stabilization cone:
	# prevents accidental left/right turning when pushing forward with a thumb
	if abs(v.y) > 0.35:
		var ratio := abs(v.x) / maxf(0.001, abs(v.y))
		if ratio < 0.28:
			v.x = 0.0
		elif ratio < 0.55:
			var t := (ratio - 0.28) / 0.27
			v.x *= t
	return v.limit_length(1.0)

func _input(event: InputEvent) -> void:
	if not visible:
		return

	var half_w := get_viewport_rect().size.x * 0.45
	if event is InputEventScreenTouch:
		var touch := event as InputEventScreenTouch
		if touch.pressed:
			if touch.position.x < half_w and _joy_touch_index == -1:
				_joy_touch_index = touch.index
				var default_base := _get_default_base()
				if touch.position.distance_to(default_base) <= 128.0:
					_joy_center = default_base
					var offset := (touch.position - _joy_center).limit_length(_joy_radius)
					_joy_knob = _joy_center + offset
					move_changed.emit(_filter_joystick_vector(offset / _joy_radius))
				else:
					_joy_center = touch.position
					_joy_knob = touch.position
					move_changed.emit(Vector2.ZERO)
				queue_redraw()
			elif touch.position.x >= half_w and _look_touch_index == -1:
				if not _is_over_button(touch.position):
					_look_touch_index = touch.index
		else:
			if touch.index == _joy_touch_index:
				_joy_touch_index = -1
				move_changed.emit(Vector2.ZERO)
				queue_redraw()
			elif touch.index == _look_touch_index:
				_look_touch_index = -1

	elif event is InputEventScreenDrag:
		var drag := event as InputEventScreenDrag
		if drag.index == _joy_touch_index:
			var offset := drag.position - _joy_center
			if offset.length() > _joy_radius:
				offset = offset.normalized() * _joy_radius
			_joy_knob = _joy_center + offset
			move_changed.emit(_filter_joystick_vector(offset / _joy_radius))
			queue_redraw()
		elif drag.index == _look_touch_index:
			if is_instance_valid(_look_hint) and _look_hint.visible:
				_look_hint.visible = false
			look_delta.emit(drag.relative)

func _is_over_button(pos: Vector2) -> bool:
	if _jump_btn.get_global_rect().has_point(pos):
		return true
	if _interact_btn.visible and _interact_btn.get_global_rect().has_point(pos):
		return true
	return false

func _draw() -> void:
	var default_base := _get_default_base()
	var center := default_base if _joy_touch_index == -1 else _joy_center
	var knob := default_base if _joy_touch_index == -1 else _joy_knob
	var ring_col := Color(0.92, 0.76, 0.35, 0.75) if _joy_touch_index == -1 else Color(0.96, 0.82, 0.40, 0.96)
	var bg_alpha := 0.42 if _joy_touch_index == -1 else 0.56

	draw_circle(center, _joy_radius, Color(0.08, 0.18, 0.14, bg_alpha))
	draw_arc(center, _joy_radius, 0.0, TAU, 36, ring_col, 3.2)
	# Subtle directional ticks (forward/back/left/right)
	for dir_vec in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]:
		draw_line(center + dir_vec * (_joy_radius - 12.0), center + dir_vec * (_joy_radius - 2.0), ring_col, 2.4)
	draw_circle(knob, 31.0, ring_col)
