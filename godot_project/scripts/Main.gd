extends Node

const VillageBuilderScript = preload("res://scripts/world/Zone01VillageBuilder.gd")
const HudScript = preload("res://scripts/ui/GameHUD.gd")

var _world: Node3D
var _hud: CanvasLayer
var _downloads_done: bool = false
var _loading_active: bool = false
var _last_detail: String = ""

func _ready() -> void:
	_hud = HudScript.new()
	add_child(_hud)

	_hud.start_game_requested.connect(_on_start_game)
	_hud.quit_to_menu_requested.connect(_on_quit_to_menu)
	AssetManager.download_progress.connect(_on_download_progress)
	AssetManager.all_downloads_finished.connect(_on_downloads_finished)

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		SaveManager.save_data(GameState.save_data)
		AudioManager.set_enabled(false)
		if is_instance_valid(_world) and is_instance_valid(_hud):
			_hud.show_pause_menu()
	elif what == NOTIFICATION_APPLICATION_RESUMED or what == NOTIFICATION_APPLICATION_FOCUS_IN:
		AudioManager.set_enabled(bool(GameState.save_data.get("audio_enabled", true)))
		if is_instance_valid(_world):
			AudioManager.start_village_ambience()
	elif what == NOTIFICATION_WM_GO_BACK_REQUEST:
		if is_instance_valid(_world) and is_instance_valid(_hud):
			_hud.show_pause_menu()

func _log_stage(msg: String) -> void:
	_last_detail = msg
	if is_instance_valid(_hud):
		_hud.set_loading_detail(msg)

func _on_download_progress(ready_count: int, total_remote: int, asset_id: String) -> void:
	if _loading_active and total_remote > 0:
		var pct := 0.15 + 0.50 * (float(ready_count) / float(total_remote))
		_hud.show_loading("Downloading 3D Assets (%d/%d): %s" % [ready_count, total_remote, asset_id], pct)
		_log_stage("Cached %d/%d GLBs (%s)" % [ready_count, total_remote, asset_id])

func _on_downloads_finished(ready_count: int, total_remote: int) -> void:
	_downloads_done = true
	_log_stage("Downloads complete: %d/%d ready" % [ready_count, total_remote])

func _on_start_game() -> void:
	if _loading_active:
		return
	_loading_active = true
	_downloads_done = false
	_hud.show_loading("Checking Cloudinary 3D Assets...", 0.15)
	_log_stage("Syncing Cloudinary manifest...")
	AssetManager.sync_cloudinary_assets()

	var elapsed := 0.0
	while not _downloads_done and elapsed < 35.0:
		await get_tree().create_timer(0.1).timeout
		elapsed += 0.1
		if not is_inside_tree():
			return

	if not _downloads_done:
		_log_stage("Download timeout reached; continuing with cached/fallback models")

	# Parse cached GLB templates 1-per-frame so Android UI never freezes
	var to_parse := AssetManager.get_cached_pending_parse_ids()
	var total_parse := to_parse.size()
	for i in range(total_parse):
		var asset_id := to_parse[i]
		var pct := 0.66 + 0.21 * (float(i) / float(maxi(1, total_parse)))
		_hud.show_loading("Preparing 3D Model (%d/%d): %s" % [i + 1, total_parse, asset_id], pct)
		_log_stage("Parsing & optimizing %s (%d/%d)..." % [asset_id, i + 1, total_parse])
		await get_tree().process_frame
		if not is_inside_tree():
			return
		var ok := AssetManager.prepare_template(asset_id)
		_log_stage("%s: %s" % [asset_id, "OK" if ok else "fallback"])

	_hud.show_loading("Building Zone 01 – Ancient Village...", 0.88)
	_log_stage("Starting async village builder...")
	await get_tree().process_frame

	if _world != null and is_instance_valid(_world):
		_world.queue_free()
		await get_tree().process_frame

	LODManager.clear_registered()
	_world = VillageBuilderScript.new()
	_world.build_progress.connect(func(msg: String, pct: float):
		if _loading_active:
			_hud.show_loading(msg, pct)
			_log_stage(msg)
	)
	_world.dialogue_triggered.connect(func(n, r, l, cb): _hud.show_dialogue(n, r, l, cb))
	_world.status_toast.connect(func(msg): _hud.show_toast(msg))
	add_child(_world)

	var build_wait := 0.0
	while not _world.build_done and build_wait < 20.0:
		await get_tree().create_timer(0.05).timeout
		build_wait += 0.05
		if not is_inside_tree():
			return

	var player = _world.player
	if player != null:
		player.nearby_interactable_changed.connect(func(prompt, _target):
			_hud.mobile_controls.set_interact_prompt(prompt)
		)
		_hud.mobile_controls.move_changed.connect(func(vec): player.set_move_input(vec))
		_hud.mobile_controls.look_delta.connect(func(d): player.add_camera_delta(d))
		_hud.mobile_controls.jump_pressed.connect(func(): player.trigger_jump())
		_hud.mobile_controls.interact_pressed.connect(func(): player.trigger_interact())

	_hud.show_loading("Activating Village Camera...", 1.0)
	_log_stage("Activating camera & entering village...")
	await get_tree().process_frame
	if not is_inside_tree():
		return

	_loading_active = false
	_hud.show_gameplay_hud()
	if player != null and player.has_method("activate_camera"):
		player.activate_camera()

func _on_quit_to_menu() -> void:
	_loading_active = false
	LODManager.clear_registered()
	if _world != null and is_instance_valid(_world):
		_world.queue_free()
		_world = null
	_hud.show_main_menu()
