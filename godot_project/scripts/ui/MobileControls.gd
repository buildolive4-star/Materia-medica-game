extends Control

signal move_changed(direction: Vector2)
signal look_delta(delta: Vector2)
signal jump_pressed
signal interact_pressed

var _joy_touch_index: int = -1
var _look_touch_index: int = -1
var _joy_center: Vector2 = Vector2.ZERO
var _joy_knob: Vector2 = Vector2.ZERO
var _joy_radius: float = 76.0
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
	_jump_btn.custom_minimum_size = Vector2(112, 112)
	_jump_btn.set_anchors_preset(PRESET_BOTTOM_RIGHT)
	_jump_btn.offset_left = -142
	_jump_btn.offset_top = -146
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
	_interact_btn.offset_left = -388
	_interact_btn.offset_top = -122
	_interact_btn.offset_right = -158
	_interact_btn.offset_bottom = -60
	_interact_btn.add_theme_font_size_override("font_size", 19)
	_interact_btn.add_theme_color_override("font_color", Color(0.06, 0.12, 0.09))
	_interact_btn.add_theme_stylebox_override("normal", interact_style)
	_interact_btn.add_theme_stylebox_override("hover", interact_style)
	_interact_btn.pressed.connect(func(): interact_pressed.emit())
	add_child(_interact_btn)

	_look_hint = Label.new()
	_look_hint.text = "Swipe right side to rotate camera"
	_look_hint.set_anchors_preset(PRESET_BOTTOM_RIGHT)
	_look_hint.offset_left = -360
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

func _input(event: InputEvent) -> void:
	if not visible:
		return

	var half_w := get_viewport_rect().size.x * 0.45
	if event is InputEventScreenTouch:
		var touch := event as InputEventScreenTouch
		if touch.pressed:
			if touch.position.x < half_w and _joy_touch_index == -1:
				_joy_touch_index = touch.index
				_joy_center = touch.position
				_joy_knob = touch.position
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
			var norm := offset / _joy_radius
			move_changed.emit(Vector2(norm.x, norm.y))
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
	var default_base := Vector2(132.0, get_viewport_rect().size.y - 128.0)
	if _joy_touch_index == -1:
		draw_circle(default_base, _joy_radius, Color(0.08, 0.18, 0.14, 0.42))
		draw_arc(default_base, _joy_radius, 0.0, TAU, 36, Color(0.92, 0.76, 0.35, 0.72), 3.0)
		draw_circle(default_base, 30.0, Color(0.92, 0.76, 0.35, 0.75))
	else:
		draw_circle(_joy_center, _joy_radius, Color(0.08, 0.18, 0.14, 0.55))
		draw_arc(_joy_center, _joy_radius, 0.0, TAU, 36, Color(0.96, 0.82, 0.40, 0.95), 3.5)
		draw_circle(_joy_knob, 32.0, Color(0.96, 0.82, 0.40, 0.95))
