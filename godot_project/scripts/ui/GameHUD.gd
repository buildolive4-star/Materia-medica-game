extends CanvasLayer

signal start_game_requested
signal pause_requested
signal resume_requested
signal quit_to_menu_requested
signal skip_loading_requested

const MobileControlsScript = preload("res://scripts/ui/MobileControls.gd")

var mobile_controls: Control

var _ui_theme: Theme
var _main_menu: Control
var _loading_screen: Control
var _loading_bar: ProgressBar
var _loading_label: Label
var _loading_eta: Label
var _loading_detail: Label
var _safe_enter_btn: Button
var _loading_elapsed: float = 0.0
var _loading_progress_val: float = 0.0
var _detail_history: PackedStringArray = PackedStringArray()
var _hud_root: Control
var _hp_bar: ProgressBar
var _xp_bar: ProgressBar
var _level_label: Label
var _mission_panel: PanelContainer
var _mission_label: Label
var _mission_toggle_btn: Button
var _mission_expanded: bool = true
var _toast_label: Label
var _toast_timer: float = 0.0

var _dialogue_panel: PanelContainer
var _dlg_speaker: Label
var _dlg_text: Label
var _dlg_lines: Array = []
var _dlg_idx: int = 0
var _dlg_done_cb: Callable

var _knowledge_modal: PanelContainer
var _knowledge_body: RichTextLabel
var _inventory_modal: PanelContainer
var _inventory_label: Label
var _map_modal: PanelContainer
var _map_info: Label
var _pause_modal: PanelContainer
var _mission_complete_modal: PanelContainer
var _mission_complete_label: Label

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build_mobile_theme()
	_build_hud()
	_build_modals()
	_build_loading_screen()
	_build_main_menu()

	GameState.state_updated.connect(_refresh_hud)
	GameState.mission_01_finished.connect(_show_mission_complete)
	_refresh_hud()
	show_main_menu()

func _process(delta: float) -> void:
	if _toast_timer > 0.0:
		_toast_timer -= delta
		if _toast_timer <= 0.0:
			_toast_label.visible = false
	if is_instance_valid(_loading_screen) and _loading_screen.visible:
		_loading_elapsed += delta
		var pct_int := int(round(_loading_progress_val * 100.0))
		var eta_txt := "Calculating..."
		if _loading_progress_val >= 0.99:
			eta_txt = "Finalizing (~1s)"
		elif _loading_progress_val > 0.16 and _loading_elapsed > 1.2:
			var frac := (_loading_progress_val - 0.15) / 0.85
			if frac > 0.03:
				var est_rem := maxf(1.0, (_loading_elapsed / frac) * (1.0 - frac))
				eta_txt = "~%ds left" % int(ceil(est_rem))
		if is_instance_valid(_loading_eta):
			_loading_eta.text = "Progress: %d%%   |   Elapsed: %.1fs   |   %s" % [pct_int, _loading_elapsed, eta_txt]
		if is_instance_valid(_safe_enter_btn) and _loading_elapsed > 22.0 and _loading_progress_val >= 0.65:
			_safe_enter_btn.visible = true

func _build_mobile_theme() -> void:
	_ui_theme = Theme.new()
	_ui_theme.default_font_size = 20

	var panel_sb := StyleBoxFlat.new()
	panel_sb.bg_color = Color(0.08, 0.16, 0.13, 0.92)
	panel_sb.border_color = Color(0.88, 0.71, 0.33, 0.85)
	panel_sb.set_border_width_all(2)
	panel_sb.set_corner_radius_all(16)
	panel_sb.set_content_margin_all(14)
	_ui_theme.set_stylebox("panel", "PanelContainer", panel_sb)

	var btn_normal := StyleBoxFlat.new()
	btn_normal.bg_color = Color(0.14, 0.28, 0.22, 0.95)
	btn_normal.border_color = Color(0.88, 0.71, 0.33, 0.90)
	btn_normal.set_border_width_all(2)
	btn_normal.set_corner_radius_all(14)
	btn_normal.set_content_margin_all(10)

	var btn_pressed := btn_normal.duplicate()
	btn_pressed.bg_color = Color(0.88, 0.71, 0.33, 0.95)

	_ui_theme.set_stylebox("normal", "Button", btn_normal)
	_ui_theme.set_stylebox("hover", "Button", btn_normal)
	_ui_theme.set_stylebox("pressed", "Button", btn_pressed)
	_ui_theme.set_color("font_color", "Button", Color(0.97, 0.94, 0.86))
	_ui_theme.set_color("font_pressed_color", "Button", Color(0.06, 0.12, 0.09))
	_ui_theme.set_color("font_color", "Label", Color(0.96, 0.93, 0.86))

	var pb_bg := StyleBoxFlat.new()
	pb_bg.bg_color = Color(0.05, 0.09, 0.08, 0.95)
	pb_bg.set_corner_radius_all(8)
	var pb_fill := StyleBoxFlat.new()
	pb_fill.bg_color = Color(0.89, 0.72, 0.31, 1.0)
	pb_fill.set_corner_radius_all(8)
	_ui_theme.set_stylebox("background", "ProgressBar", pb_bg)
	_ui_theme.set_stylebox("fill", "ProgressBar", pb_fill)

func show_main_menu() -> void:
	_main_menu.visible = true
	_loading_screen.visible = false
	_hud_root.visible = false
	_pause_modal.visible = false

func reset_loading_timer() -> void:
	_loading_elapsed = 0.0
	_loading_progress_val = 0.0
	_detail_history.clear()
	if is_instance_valid(_safe_enter_btn):
		_safe_enter_btn.visible = false
	if is_instance_valid(_loading_detail):
		_loading_detail.text = "Starting MindVerse..."

func show_loading(text_val: String, progress: float) -> void:
	_main_menu.visible = false
	_loading_screen.visible = true
	_hud_root.visible = false
	_loading_progress_val = clampf(progress, 0.0, 1.0)
	_loading_label.text = text_val
	_loading_bar.value = _loading_progress_val * 100.0

func set_loading_detail(detail_text: String) -> void:
	if _detail_history.is_empty() or _detail_history[_detail_history.size() - 1] != detail_text:
		_detail_history.append(detail_text)
		if _detail_history.size() > 4:
			_detail_history.remove_at(0)
	if is_instance_valid(_loading_detail):
		_loading_detail.text = "\n".join(_detail_history)

func reveal_safe_enter_option() -> void:
	if is_instance_valid(_safe_enter_btn):
		_safe_enter_btn.visible = true

func show_pause_menu() -> void:
	if _hud_root.visible:
		_pause_modal.visible = true

func is_pause_menu_visible() -> bool:
	return is_instance_valid(_pause_modal) and _pause_modal.visible

func show_gameplay_hud() -> void:
	_main_menu.visible = false
	_loading_screen.visible = false
	_hud_root.visible = true
	_refresh_hud()

func show_toast(msg: String) -> void:
	_toast_label.text = msg
	_toast_label.visible = true
	_toast_timer = 3.2

func show_dialogue(npc_name: String, role: String, lines: Array, on_done: Callable) -> void:
	_dlg_lines = lines
	_dlg_idx = 0
	_dlg_done_cb = on_done
	_dlg_speaker.text = "%s · %s" % [npc_name, role]
	_dlg_text.text = str(_dlg_lines[0]) if not _dlg_lines.is_empty() else "..."
	_dialogue_panel.visible = true
	mobile_controls.visible = false

func _advance_dialogue() -> void:
	AudioManager.play_sfx("ui_click", -10.0)
	_dlg_idx += 1
	if _dlg_idx < _dlg_lines.size():
		_dlg_text.text = _dlg_lines[_dlg_idx]
	else:
		_dialogue_panel.visible = false
		mobile_controls.visible = true
		if _dlg_done_cb.is_valid():
			_dlg_done_cb.call()

func _refresh_hud() -> void:
	var data := GameState.save_data
	_hp_bar.max_value = float(data.get("max_health", 100))
	_hp_bar.value = float(data.get("health", 100))
	var xp := int(data.get("xp", 0))
	_xp_bar.max_value = 250.0
	_xp_bar.value = float(xp % 250)
	_level_label.text = "Aryaveer  Lv.%d  (%d XP)" % [int(data.get("level", 1)), xp]

	var done_count := 0
	var lines := PackedStringArray()
	for t in GameState.MISSION_TASKS:
		var done := GameState.is_task_done(t["id"])
		if done:
			done_count += 1
		var mark := "[OK]" if done else "[ ]"
		lines.append("%s %s" % [mark, t["label"]])
	_mission_toggle_btn.text = "Mission 01 (%d/5) %s" % [done_count, "▼" if _mission_expanded else "▶"]
	_mission_label.text = "\n".join(lines)
	_mission_label.visible = _mission_expanded

func _show_mission_complete(total_xp: int) -> void:
	_mission_complete_label.text = "Mission 01 – The Awakening Complete!\nReward: +100 Bonus XP (Total %d XP)\nAconitum Napellus unlocked in Knowledge Book." % total_xp
	_mission_complete_modal.visible = true

func _build_hud() -> void:
	_hud_root = Control.new()
	_hud_root.theme = _ui_theme
	_hud_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_hud_root.mouse_filter = Control.MOUSE_FILTER_PASS
	add_child(_hud_root)

	mobile_controls = MobileControlsScript.new()
	_hud_root.add_child(mobile_controls)

	# Top-left status card (Health, XP, Level)
	var top_left := PanelContainer.new()
	top_left.position = Vector2(20, 16)
	top_left.custom_minimum_size = Vector2(310, 108)
	_hud_root.add_child(top_left)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 6)
	top_left.add_child(vb)

	_level_label = Label.new()
	_level_label.text = "Aryaveer Lv.1"
	_level_label.add_theme_font_size_override("font_size", 19)
	_level_label.modulate = Color(0.97, 0.85, 0.45)
	vb.add_child(_level_label)

	_hp_bar = ProgressBar.new()
	_hp_bar.custom_minimum_size = Vector2(276, 18)
	_hp_bar.show_percentage = false
	_hp_bar.modulate = Color(0.35, 0.92, 0.58)
	vb.add_child(_hp_bar)

	_xp_bar = ProgressBar.new()
	_xp_bar.custom_minimum_size = Vector2(276, 14)
	_xp_bar.show_percentage = false
	vb.add_child(_xp_bar)

	# Top-right mobile toolbar
	var bar := HBoxContainer.new()
	bar.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	bar.offset_left = -460
	bar.offset_top = 16
	bar.offset_right = -20
	bar.offset_bottom = 72
	bar.add_theme_constant_override("separation", 10)
	_hud_root.add_child(bar)

	for btn_def in [
		["Book", func(): _open_knowledge_book()],
		["Bag", func(): _open_inventory()],
		["Map", func(): _open_map()],
		["Pause", func():
			_pause_modal.visible = true
			pause_requested.emit()]
	]:
		var b := Button.new()
		b.text = btn_def[0]
		b.custom_minimum_size = Vector2(102, 54)
		b.add_theme_font_size_override("font_size", 18)
		b.pressed.connect(btn_def[1])
		bar.add_child(b)

	# Collapsible Mission 01 tracker
	_mission_panel = PanelContainer.new()
	_mission_panel.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_mission_panel.offset_left = -380
	_mission_panel.offset_top = 82
	_mission_panel.offset_right = -20
	_mission_panel.offset_bottom = 260
	_hud_root.add_child(_mission_panel)

	var m_vb := VBoxContainer.new()
	m_vb.add_theme_constant_override("separation", 6)
	_mission_panel.add_child(m_vb)

	_mission_toggle_btn = Button.new()
	_mission_toggle_btn.text = "Mission 01 (0/5) ▼"
	_mission_toggle_btn.custom_minimum_size = Vector2(0, 40)
	_mission_toggle_btn.add_theme_font_size_override("font_size", 17)
	_mission_toggle_btn.pressed.connect(func():
		_mission_expanded = not _mission_expanded
		_refresh_hud())
	m_vb.add_child(_mission_toggle_btn)

	_mission_label = Label.new()
	_mission_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_mission_label.add_theme_font_size_override("font_size", 15)
	m_vb.add_child(_mission_label)

	# Toast banner
	_toast_label = Label.new()
	_toast_label.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_toast_label.offset_left = -300
	_toast_label.offset_top = 88
	_toast_label.offset_right = 300
	_toast_label.offset_bottom = 132
	_toast_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast_label.add_theme_font_size_override("font_size", 21)
	_toast_label.visible = false
	_toast_label.modulate = Color(1.0, 0.88, 0.45)
	_hud_root.add_child(_toast_label)

func _build_modals() -> void:
	# Dialogue Box (responsive bottom sheet)
	_dialogue_panel = PanelContainer.new()
	_dialogue_panel.theme = _ui_theme
	_dialogue_panel.anchor_left = 0.08
	_dialogue_panel.anchor_right = 0.92
	_dialogue_panel.anchor_top = 0.62
	_dialogue_panel.anchor_bottom = 0.96
	_dialogue_panel.visible = false
	add_child(_dialogue_panel)

	var d_vb := VBoxContainer.new()
	d_vb.add_theme_constant_override("separation", 10)
	_dialogue_panel.add_child(d_vb)
	_dlg_speaker = Label.new()
	_dlg_speaker.add_theme_font_size_override("font_size", 22)
	_dlg_speaker.modulate = Color(0.95, 0.80, 0.35)
	d_vb.add_child(_dlg_speaker)
	_dlg_text = Label.new()
	_dlg_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_dlg_text.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_dlg_text.add_theme_font_size_override("font_size", 20)
	d_vb.add_child(_dlg_text)
	var next_btn := Button.new()
	next_btn.text = "Continue"
	next_btn.custom_minimum_size = Vector2(180, 52)
	next_btn.pressed.connect(_advance_dialogue)
	d_vb.add_child(next_btn)

	# Knowledge Book Modal
	_knowledge_modal = _make_responsive_modal(0.10, 0.08, 0.90, 0.92)
	var k_vb := VBoxContainer.new()
	k_vb.add_theme_constant_override("separation", 10)
	_knowledge_modal.add_child(k_vb)
	var k_title := Label.new()
	k_title.text = "MATERIA MEDICA – KNOWLEDGE BOOK"
	k_title.add_theme_font_size_override("font_size", 23)
	k_title.modulate = Color(0.95, 0.80, 0.35)
	k_vb.add_child(k_title)
	_knowledge_body = RichTextLabel.new()
	_knowledge_body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_knowledge_body.bbcode_enabled = true
	_knowledge_body.add_theme_font_size_override("normal_font_size", 19)
	_knowledge_body.add_theme_font_size_override("bold_font_size", 21)
	k_vb.add_child(_knowledge_body)
	var k_close := Button.new()
	k_close.text = "Close Knowledge Book"
	k_close.custom_minimum_size = Vector2(0, 52)
	k_close.pressed.connect(func(): _knowledge_modal.visible = false)
	k_vb.add_child(k_close)

	# Inventory Modal
	_inventory_modal = _make_responsive_modal(0.20, 0.18, 0.80, 0.82)
	var i_vb := VBoxContainer.new()
	i_vb.add_theme_constant_override("separation", 10)
	_inventory_modal.add_child(i_vb)
	_inventory_label = Label.new()
	_inventory_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_inventory_label.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_inventory_label.add_theme_font_size_override("font_size", 20)
	i_vb.add_child(_inventory_label)
	var i_close := Button.new()
	i_close.text = "Close Inventory"
	i_close.custom_minimum_size = Vector2(0, 52)
	i_close.pressed.connect(func(): _inventory_modal.visible = false)
	i_vb.add_child(i_close)

	# Map Modal
	_map_modal = _make_responsive_modal(0.14, 0.12, 0.86, 0.88)
	var m_vb := VBoxContainer.new()
	m_vb.add_theme_constant_override("separation", 10)
	_map_modal.add_child(m_vb)
	_map_info = Label.new()
	_map_info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_map_info.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_map_info.add_theme_font_size_override("font_size", 19)
	m_vb.add_child(_map_info)
	var m_close := Button.new()
	m_close.text = "Close Map"
	m_close.custom_minimum_size = Vector2(0, 52)
	m_close.pressed.connect(func(): _map_modal.visible = false)
	m_vb.add_child(m_close)

	# Mission Complete Modal
	_mission_complete_modal = _make_responsive_modal(0.18, 0.22, 0.82, 0.78)
	var mc_vb := VBoxContainer.new()
	mc_vb.add_theme_constant_override("separation", 12)
	_mission_complete_modal.add_child(mc_vb)
	_mission_complete_label = Label.new()
	_mission_complete_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_mission_complete_label.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_mission_complete_label.add_theme_font_size_override("font_size", 22)
	mc_vb.add_child(_mission_complete_label)
	var mc_btn := Button.new()
	mc_btn.text = "Continue Exploring"
	mc_btn.custom_minimum_size = Vector2(0, 54)
	mc_btn.pressed.connect(func(): _mission_complete_modal.visible = false)
	mc_vb.add_child(mc_btn)

	# Pause Menu Modal
	_pause_modal = _make_responsive_modal(0.24, 0.10, 0.76, 0.90)
	var p_vb := VBoxContainer.new()
	p_vb.add_theme_constant_override("separation", 10)
	_pause_modal.add_child(p_vb)
	var p_title := Label.new()
	p_title.text = "GAME PAUSED"
	p_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	p_title.add_theme_font_size_override("font_size", 24)
	p_title.modulate = Color(0.95, 0.80, 0.35)
	p_vb.add_child(p_title)
	for item in [
		["Resume Game", func():
			_pause_modal.visible = false
			resume_requested.emit()],
		["Graphics: Low", func(): QualityManager.apply_preset("low")],
		["Graphics: Medium", func(): QualityManager.apply_preset("medium")],
		["Graphics: High", func(): QualityManager.apply_preset("high")],
		["Toggle Sound", func(): AudioManager.set_enabled(not AudioManager.enabled)],
		["Save & Main Menu", func():
			SaveManager.save_data(GameState.save_data)
			_pause_modal.visible = false
			quit_to_menu_requested.emit()]
	]:
		var pb := Button.new()
		pb.text = item[0]
		pb.custom_minimum_size = Vector2(0, 50)
		pb.pressed.connect(item[1])
		p_vb.add_child(pb)

func _build_loading_screen() -> void:
	_loading_screen = ColorRect.new()
	_loading_screen.theme = _ui_theme
	_loading_screen.color = Color(0.03, 0.06, 0.14, 1.0)
	_loading_screen.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_loading_screen.visible = false
	add_child(_loading_screen)

	var vb := VBoxContainer.new()
	vb.anchor_left = 0.14
	vb.anchor_right = 0.86
	vb.anchor_top = 0.10
	vb.anchor_bottom = 0.90
	vb.alignment = BoxContainer.ALIGNMENT_CENTER
	vb.add_theme_constant_override("separation", 12)
	_loading_screen.add_child(vb)

	var logo_tex := load("res://assets/mindverse_logo.png")
	if logo_tex != null:
		var logo_rect := TextureRect.new()
		logo_rect.texture = logo_tex
		logo_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		logo_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		logo_rect.custom_minimum_size = Vector2(124, 124)
		vb.add_child(logo_rect)

	_loading_label = Label.new()
	_loading_label.text = "Loading Zone 01 – Ancient Village..."
	_loading_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_loading_label.add_theme_font_size_override("font_size", 22)
	vb.add_child(_loading_label)

	_loading_bar = ProgressBar.new()
	_loading_bar.custom_minimum_size = Vector2(0, 26)
	vb.add_child(_loading_bar)

	_loading_eta = Label.new()
	_loading_eta.text = "Progress: 0%   |   Elapsed: 0.0s"
	_loading_eta.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_loading_eta.add_theme_font_size_override("font_size", 16)
	_loading_eta.modulate = Color(0.95, 0.84, 0.45, 0.95)
	vb.add_child(_loading_eta)

	var log_panel := PanelContainer.new()
	log_panel.custom_minimum_size = Vector2(0, 96)
	vb.add_child(log_panel)

	_loading_detail = Label.new()
	_loading_detail.text = "Initializing..."
	_loading_detail.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_loading_detail.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_loading_detail.add_theme_font_size_override("font_size", 14)
	_loading_detail.modulate = Color(0.80, 0.90, 0.96, 0.92)
	log_panel.add_child(_loading_detail)

	_safe_enter_btn = Button.new()
	_safe_enter_btn.text = "Enter Village Now (Safe Mode)"
	_safe_enter_btn.custom_minimum_size = Vector2(300, 48)
	_safe_enter_btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_safe_enter_btn.visible = false
	_safe_enter_btn.pressed.connect(func(): skip_loading_requested.emit())
	vb.add_child(_safe_enter_btn)

func _build_main_menu() -> void:
	_main_menu = ColorRect.new()
	_main_menu.theme = _ui_theme
	_main_menu.color = Color(0.04, 0.07, 0.15, 1.0)
	_main_menu.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_main_menu)

	var card := PanelContainer.new()
	card.anchor_left = 0.14
	card.anchor_right = 0.86
	card.anchor_top = 0.08
	card.anchor_bottom = 0.92
	_main_menu.add_child(card)

	var vb := VBoxContainer.new()
	vb.alignment = BoxContainer.ALIGNMENT_CENTER
	vb.add_theme_constant_override("separation", 12)
	card.add_child(vb)

	var menu_logo := load("res://assets/mindverse_logo.png")
	if menu_logo != null:
		var logo := TextureRect.new()
		logo.texture = menu_logo
		logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		logo.custom_minimum_size = Vector2(140, 140)
		vb.add_child(logo)

	var title := Label.new()
	title.text = "MINDVERSE"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 34)
	title.modulate = Color(0.95, 0.80, 0.35)
	vb.add_child(title)

	var sub := Label.new()
	sub.text = "Materia Medica · Level 01: Aconitum Napellus · Zone 01: Ancient Village"
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	sub.add_theme_font_size_override("font_size", 18)
	vb.add_child(sub)

	var play_btn := Button.new()
	play_btn.text = "ENTER ANCIENT VILLAGE (PLAY)"
	play_btn.custom_minimum_size = Vector2(0, 62)
	play_btn.add_theme_font_size_override("font_size", 21)
	play_btn.pressed.connect(func():
		AudioManager.play_sfx("ui_click", -8.0)
		start_game_requested.emit())
	vb.add_child(play_btn)

	var q_row := HBoxContainer.new()
	q_row.add_theme_constant_override("separation", 12)
	q_row.alignment = BoxContainer.ALIGNMENT_CENTER
	vb.add_child(q_row)

	for q in [["Low Graphics", "low"], ["Medium Graphics", "medium"], ["High Graphics", "high"]]:
		var qb := Button.new()
		qb.text = q[0]
		qb.custom_minimum_size = Vector2(180, 50)
		qb.pressed.connect(func():
			QualityManager.apply_preset(q[1])
			show_toast("Graphics set to " + q[0]))
		q_row.add_child(qb)

func _open_knowledge_book() -> void:
	if GameState.is_knowledge_unlocked("aconitum_napellus"):
		var card: Dictionary = GameState.KNOWLEDGE_DB["aconitum_napellus"]
		_knowledge_body.text = "[b]%s[/b]\nCommon Names: %s\nFamily: %s\n\n[b]Botanical Identity:[/b]\n%s\n\n[b]Natural Source:[/b]\n%s\n\n[b]Historical Background:[/b]\n%s\n\n[i]%s[/i]" % [
			card["full_name"], card["common_names"], card["plant_family"],
			card["botanical_identity"], card["natural_source"], card["historical_background"],
			card["educational_note"]
		]
	else:
		_knowledge_body.text = "No Knowledge Scrolls unlocked yet.\n\nVisit Rishi Vedant at the Ashram and collect the glowing Knowledge Scroll near the Knowledge House!"
	_knowledge_modal.visible = true

func _open_inventory() -> void:
	var inv: Array = GameState.save_data.get("inventory", [])
	if inv.is_empty():
		_inventory_label.text = "INVENTORY\n\nEmpty. Collect scrolls and explore Zone 01!"
	else:
		_inventory_label.text = "INVENTORY\n\n- " + "\n- ".join(PackedStringArray(inv))
	_inventory_modal.visible = true

func _open_map() -> void:
	_map_info.text = "ZONE 01 – ANCIENT VILLAGE (150m x 150m)\n\n• South (0, 58): Main Village Gate (Start)\n• Center (0, 0): Village Square & Sacred Banyan\n• West (-28, -14): Rishi Vedant Ashram\n• East (30, 8): Chandrapal's Village Market\n• North-East (24, -24): Knowledge House (Scroll #01)\n• North (0, -44): Ancient Temple & Sacred Bell\n• Far North (0, -68): Zone 02 Forest Exit (Locked)"
	_map_modal.visible = true

func _make_responsive_modal(l: float, t: float, r: float, b: float) -> PanelContainer:
	var p := PanelContainer.new()
	p.theme = _ui_theme
	p.anchor_left = l
	p.anchor_top = t
	p.anchor_right = r
	p.anchor_bottom = b
	p.visible = false
	add_child(p)
	return p
