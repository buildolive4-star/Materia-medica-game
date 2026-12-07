extends CanvasLayer

signal start_game_requested
signal resume_requested
signal quit_to_menu_requested

const MobileControlsScript = preload("res://scripts/ui/MobileControls.gd")

var mobile_controls: Control

var _main_menu: Control
var _loading_screen: Control
var _loading_bar: ProgressBar
var _loading_label: Label
var _hud_root: Control
var _hp_bar: ProgressBar
var _xp_bar: ProgressBar
var _level_label: Label
var _mission_label: Label
var _toast_label: Label
var _toast_timer: float = 0.0

var _dialogue_panel: PanelContainer
var _dlg_speaker: Label
var _dlg_text: Label
var _dlg_lines: Array[String] = []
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
var _firebase_status_label: Label
var _email_input: LineEdit
var _password_input: LineEdit

func _ready() -> void:
	_build_hud()
	_build_modals()
	_build_loading_screen()
	_build_main_menu()

	GameState.state_updated.connect(_refresh_hud)
	GameState.mission_01_finished.connect(_show_mission_complete)
	FirebaseManager.auth_state_changed.connect(func(_ok, msg): _set_fb_status(msg))
	FirebaseManager.cloud_sync_finished.connect(func(_ok, msg): _set_fb_status(msg))
	_refresh_hud()
	show_main_menu()

func _process(delta: float) -> void:
	if _toast_timer > 0.0:
		_toast_timer -= delta
		if _toast_timer <= 0.0:
			_toast_label.visible = false

func show_main_menu() -> void:
	_main_menu.visible = true
	_loading_screen.visible = false
	_hud_root.visible = false
	_pause_modal.visible = false

func show_loading(text_val: String, progress: float) -> void:
	_main_menu.visible = false
	_loading_screen.visible = true
	_hud_root.visible = false
	_loading_label.text = text_val
	_loading_bar.value = progress * 100.0

func show_gameplay_hud() -> void:
	_main_menu.visible = false
	_loading_screen.visible = false
	_hud_root.visible = true
	_refresh_hud()

func show_toast(msg: String) -> void:
	_toast_label.text = msg
	_toast_label.visible = true
	_toast_timer = 3.2

func show_dialogue(npc_name: String, role: String, lines: Array[String], on_done: Callable) -> void:
	_dlg_lines = lines
	_dlg_idx = 0
	_dlg_done_cb = on_done
	_dlg_speaker.text = "%s (%s)" % [npc_name, role]
	_dlg_text.text = _dlg_lines[0] if not _dlg_lines.is_empty() else "..."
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

	var lines := PackedStringArray(["MISSION 01: THE AWAKENING"])
	for t in GameState.MISSION_TASKS:
		var mark := "[DONE]" if GameState.is_task_done(t["id"]) else "[ ]"
		lines.append("%s %s" % [mark, t["label"]])
	_mission_label.text = "\n".join(lines)

func _show_mission_complete(total_xp: int) -> void:
	_mission_complete_label.text = "Mission 01 – The Awakening Complete!\nReward: +100 Bonus XP (Total %d XP)\nAconitum Napellus unlocked in Knowledge Book." % total_xp
	_mission_complete_modal.visible = true

func _set_fb_status(msg: String) -> void:
	if is_instance_valid(_firebase_status_label):
		_firebase_status_label.text = "Firebase: " + msg

func _build_hud() -> void:
	_hud_root = Control.new()
	_hud_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_hud_root.mouse_filter = Control.MOUSE_FILTER_PASS
	add_child(_hud_root)

	mobile_controls = MobileControlsScript.new()
	_hud_root.add_child(mobile_controls)

	# Top-left status card (Health, XP, Level)
	var top_left := _make_panel(Vector2(20, 18), Vector2(310, 108))
	_hud_root.add_child(top_left)
	var vb := VBoxContainer.new()
	top_left.add_child(vb)

	_level_label = Label.new()
	_level_label.text = "Aryaveer Lv.1"
	vb.add_child(_level_label)

	_hp_bar = ProgressBar.new()
	_hp_bar.custom_minimum_size = Vector2(270, 18)
	_hp_bar.modulate = Color(0.35, 0.9, 0.55)
	vb.add_child(_hp_bar)

	_xp_bar = ProgressBar.new()
	_xp_bar.custom_minimum_size = Vector2(270, 14)
	_xp_bar.modulate = Color(0.95, 0.78, 0.30)
	vb.add_child(_xp_bar)

	# Top-right toolbar (Book, Inventory, Map, Pause)
	var bar := HBoxContainer.new()
	bar.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	bar.offset_left = -450
	bar.offset_top = 18
	bar.offset_right = -20
	bar.offset_bottom = 66
	bar.add_theme_constant_override("separation", 8)
	_hud_root.add_child(bar)

	for btn_def in [
		["Book", func(): _open_knowledge_book()],
		["Bag", func(): _open_inventory()],
		["Map", func(): _open_map()],
		["Pause", func(): _pause_modal.visible = true]
	]:
		var b := Button.new()
		b.text = btn_def[0]
		b.custom_minimum_size = Vector2(96, 46)
		b.pressed.connect(btn_def[1])
		bar.add_child(b)

	# Mission panel below top-right toolbar
	var mission_panel := PanelContainer.new()
	mission_panel.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	mission_panel.offset_left = -350
	mission_panel.offset_top = 76
	mission_panel.offset_right = -20
	mission_panel.offset_bottom = 240
	_hud_root.add_child(mission_panel)
	_mission_label = Label.new()
	_mission_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	mission_panel.add_child(_mission_label)

	# Center toast banner
	_toast_label = Label.new()
	_toast_label.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_toast_label.offset_left = -260
	_toast_label.offset_top = 84
	_toast_label.offset_right = 260
	_toast_label.offset_bottom = 124
	_toast_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast_label.visible = false
	_toast_label.modulate = Color(1.0, 0.88, 0.45)
	_hud_root.add_child(_toast_label)

func _build_modals() -> void:
	# Dialogue Box
	_dialogue_panel = PanelContainer.new()
	_dialogue_panel.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_dialogue_panel.offset_left = 80
	_dialogue_panel.offset_right = -80
	_dialogue_panel.offset_top = -190
	_dialogue_panel.offset_bottom = -24
	_dialogue_panel.visible = false
	add_child(_dialogue_panel)

	var d_vb := VBoxContainer.new()
	_dialogue_panel.add_child(d_vb)
	_dlg_speaker = Label.new()
	_dlg_speaker.modulate = Color(0.95, 0.80, 0.35)
	d_vb.add_child(_dlg_speaker)
	_dlg_text = Label.new()
	_dlg_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_dlg_text.custom_minimum_size = Vector2(0, 74)
	d_vb.add_child(_dlg_text)
	var next_btn := Button.new()
	next_btn.text = "Continue"
	next_btn.custom_minimum_size = Vector2(140, 44)
	next_btn.pressed.connect(_advance_dialogue)
	d_vb.add_child(next_btn)

	# Knowledge Book Modal
	_knowledge_modal = _make_centered_modal(Vector2(660, 440))
	var k_vb := VBoxContainer.new()
	_knowledge_modal.add_child(k_vb)
	var k_title := Label.new()
	k_title.text = "MATERIA MEDICA – KNOWLEDGE BOOK"
	k_title.modulate = Color(0.95, 0.80, 0.35)
	k_vb.add_child(k_title)
	_knowledge_body = RichTextLabel.new()
	_knowledge_body.custom_minimum_size = Vector2(620, 320)
	_knowledge_body.bbcode_enabled = true
	k_vb.add_child(_knowledge_body)
	var k_close := Button.new()
	k_close.text = "Close Knowledge Book"
	k_close.pressed.connect(func(): _knowledge_modal.visible = false)
	k_vb.add_child(k_close)

	# Inventory Modal
	_inventory_modal = _make_centered_modal(Vector2(440, 280))
	var i_vb := VBoxContainer.new()
	_inventory_modal.add_child(i_vb)
	_inventory_label = Label.new()
	_inventory_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_inventory_label.custom_minimum_size = Vector2(400, 190)
	i_vb.add_child(_inventory_label)
	var i_close := Button.new()
	i_close.text = "Close Inventory"
	i_close.pressed.connect(func(): _inventory_modal.visible = false)
	i_vb.add_child(i_close)

	# Map Modal
	_map_modal = _make_centered_modal(Vector2(540, 340))
	var m_vb := VBoxContainer.new()
	_map_modal.add_child(m_vb)
	_map_info = Label.new()
	_map_info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_map_info.custom_minimum_size = Vector2(500, 250)
	m_vb.add_child(_map_info)
	var m_close := Button.new()
	m_close.text = "Close Map"
	m_close.pressed.connect(func(): _map_modal.visible = false)
	m_vb.add_child(m_close)

	# Mission Complete Modal
	_mission_complete_modal = _make_centered_modal(Vector2(500, 240))
	var mc_vb := VBoxContainer.new()
	_mission_complete_modal.add_child(mc_vb)
	_mission_complete_label = Label.new()
	_mission_complete_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_mission_complete_label.custom_minimum_size = Vector2(460, 140)
	mc_vb.add_child(_mission_complete_label)
	var mc_btn := Button.new()
	mc_btn.text = "Continue Exploring"
	mc_btn.pressed.connect(func(): _mission_complete_modal.visible = false)
	mc_vb.add_child(mc_btn)

	# Pause Menu Modal
	_pause_modal = _make_centered_modal(Vector2(440, 360))
	var p_vb := VBoxContainer.new()
	p_vb.add_theme_constant_override("separation", 10)
	_pause_modal.add_child(p_vb)
	var p_title := Label.new()
	p_title.text = "GAME PAUSED"
	p_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	p_vb.add_child(p_title)
	for item in [
		["Resume", func():
			_pause_modal.visible = false
			resume_requested.emit()],
		["Quality: Low", func(): QualityManager.apply_preset("low")],
		["Quality: Medium", func(): QualityManager.apply_preset("medium")],
		["Quality: High", func(): QualityManager.apply_preset("high")],
		["Toggle Audio", func(): AudioManager.set_enabled(not AudioManager.enabled)],
		["Save & Main Menu", func():
			SaveManager.save_data(GameState.save_data)
			FirebaseManager.sync_save_to_firestore(GameState.save_data)
			_pause_modal.visible = false
			quit_to_menu_requested.emit()]
	]:
		var pb := Button.new()
		pb.text = item[0]
		pb.custom_minimum_size = Vector2(0, 42)
		pb.pressed.connect(item[1])
		p_vb.add_child(pb)

func _build_loading_screen() -> void:
	_loading_screen = ColorRect.new()
	_loading_screen.color = Color(0.06, 0.11, 0.09, 1.0)
	_loading_screen.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_loading_screen.visible = false
	add_child(_loading_screen)

	var vb := VBoxContainer.new()
	vb.set_anchors_preset(Control.PRESET_CENTER)
	vb.offset_left = -220
	vb.offset_top = -60
	vb.offset_right = 220
	vb.offset_bottom = 60
	_loading_screen.add_child(vb)

	_loading_label = Label.new()
	_loading_label.text = "Loading Zone 01 – Ancient Village..."
	_loading_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(_loading_label)

	_loading_bar = ProgressBar.new()
	_loading_bar.custom_minimum_size = Vector2(420, 26)
	vb.add_child(_loading_bar)

func _build_main_menu() -> void:
	_main_menu = ColorRect.new()
	_main_menu.color = Color(0.07, 0.13, 0.11, 1.0)
	_main_menu.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_main_menu)

	var vb := VBoxContainer.new()
	vb.set_anchors_preset(Control.PRESET_CENTER)
	vb.offset_left = -240
	vb.offset_top = -220
	vb.offset_right = 240
	vb.offset_bottom = 220
	vb.add_theme_constant_override("separation", 12)
	_main_menu.add_child(vb)

	var title := Label.new()
	title.text = "MATERIA MEDICA\nTHE LEGEND OF REMEDIES"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.modulate = Color(0.95, 0.80, 0.35)
	vb.add_child(title)

	var sub := Label.new()
	sub.text = "Level 01: Aconitum Napellus · Zone 01: Ancient Village"
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(sub)

	var play_btn := Button.new()
	play_btn.text = "ENTER ANCIENT VILLAGE (PLAY)"
	play_btn.custom_minimum_size = Vector2(0, 54)
	play_btn.pressed.connect(func():
		AudioManager.play_sfx("ui_click", -8.0)
		start_game_requested.emit())
	vb.add_child(play_btn)

	_firebase_status_label = Label.new()
	_firebase_status_label.text = "Firebase: Local Save Mode (Configure firebase_config.json for cloud)"
	_firebase_status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vb.add_child(_firebase_status_label)

	_email_input = LineEdit.new()
	_email_input.placeholder_text = "Firebase Email (optional)"
	vb.add_child(_email_input)

	_password_input = LineEdit.new()
	_password_input.placeholder_text = "Password"
	_password_input.secret = true
	vb.add_child(_password_input)

	var auth_row := HBoxContainer.new()
	auth_row.add_theme_constant_override("separation", 8)
	vb.add_child(auth_row)

	var sign_in_btn := Button.new()
	sign_in_btn.text = "Cloud Sign In"
	sign_in_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sign_in_btn.pressed.connect(func(): FirebaseManager.sign_in_email(_email_input.text, _password_input.text))
	auth_row.add_child(sign_in_btn)

	var sign_up_btn := Button.new()
	sign_up_btn.text = "Create Account"
	sign_up_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sign_up_btn.pressed.connect(func(): FirebaseManager.sign_up_email(_email_input.text, _password_input.text))
	auth_row.add_child(sign_up_btn)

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

func _make_panel(pos: Vector2, size: Vector2) -> PanelContainer:
	var p := PanelContainer.new()
	p.position = pos
	p.custom_minimum_size = size
	return p

func _make_centered_modal(size: Vector2) -> PanelContainer:
	var p := PanelContainer.new()
	p.set_anchors_preset(Control.PRESET_CENTER)
	p.offset_left = -size.x * 0.5
	p.offset_top = -size.y * 0.5
	p.offset_right = size.x * 0.5
	p.offset_bottom = size.y * 0.5
	p.visible = false
	add_child(p)
	return p
