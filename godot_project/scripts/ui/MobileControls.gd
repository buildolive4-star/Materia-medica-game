extends Control

signal move_changed(direction: Vector2)
signal look_delta(delta: Vector2)
signal jump_pressed
signal interact_pressed

var _joy_touch_index: int = -1
var _look_touch_index: int = -1
var _joy_center: Vector2 = Vector2.ZERO
var _joy_knob: Vector2 = Vector2.ZERO
var _joy_radius: float = 68.0
var _interact_btn: Button
var _jump_btn: Button

func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_PASS
	_build_action_buttons()

func _build_action_buttons() -> void:
	_jump_btn = Button.new()
	_jump_btn.text = "JUMP"
	_jump_btn.custom_minimum_size = Vector2(96, 96)
	_jump_btn.set_anchors_preset(PRESET_BOTTOM_RIGHT)
	_jump_btn.offset_left = -132
	_jump_btn.offset_top = -136
	_jump_btn.offset_right = -36
	_jump_btn.offset_bottom = -40
	_jump_btn.pressed.connect(func(): jump_pressed.emit())
	add_child(_jump_btn)

	_interact_btn = Button.new()
	_interact_btn.text = "INTERACT"
	_interact_btn.visible = false
	_interact_btn.custom_minimum_size = Vector2(180, 56)
	_interact_btn.set_anchors_preset(PRESET_BOTTOM_RIGHT)
	_interact_btn.offset_left = -332
	_interact_btn.offset_top = -116
	_interact_btn.offset_right = -148
	_interact_btn.offset_bottom = -60
	_interact_btn.pressed.connect(func(): interact_pressed.emit())
	add_child(_interact_btn)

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
			look_delta.emit(drag.relative)

func _is_over_button(pos: Vector2) -> bool:
	if _jump_btn.get_global_rect().has_point(pos):
		return true
	if _interact_btn.visible and _interact_btn.get_global_rect().has_point(pos):
		return true
	return false

func _draw() -> void:
	var default_base := Vector2(124.0, get_viewport_rect().size.y - 124.0)
	if _joy_touch_index == -1:
		draw_circle(default_base, _joy_radius, Color(0.9, 0.85, 0.65, 0.14))
		draw_arc(default_base, _joy_radius, 0.0, TAU, 32, Color(0.9, 0.75, 0.35, 0.45), 2.5)
		draw_circle(default_base, 26.0, Color(0.9, 0.75, 0.35, 0.45))
	else:
		draw_circle(_joy_center, _joy_radius, Color(0.9, 0.85, 0.65, 0.20))
		draw_arc(_joy_center, _joy_radius, 0.0, TAU, 32, Color(0.95, 0.80, 0.38, 0.75), 3.0)
		draw_circle(_joy_knob, 28.0, Color(0.95, 0.80, 0.38, 0.85))
