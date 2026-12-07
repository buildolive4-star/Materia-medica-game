extends Node

const VillageBuilderScript = preload("res://scripts/world/Zone01VillageBuilder.gd")
const HudScript = preload("res://scripts/ui/GameHUD.gd")

var _world: Node3D
var _hud: CanvasLayer

func _ready() -> void:
	_hud = HudScript.new()
	add_child(_hud)

	_hud.start_game_requested.connect(_on_start_game)
	_hud.quit_to_menu_requested.connect(_on_quit_to_menu)

func _on_start_game() -> void:
	_hud.show_loading("Syncing Cloudinary Asset Manifest...", 0.25)
	AssetManager.sync_cloudinary_assets()
	await get_tree().create_timer(0.35).timeout

	_hud.show_loading("Building Zone 01 – Ancient Village...", 0.70)
	await get_tree().process_frame

	if _world != null and is_instance_valid(_world):
		_world.queue_free()
		await get_tree().process_frame

	LODManager.clear_registered()
	_world = VillageBuilderScript.new()
	add_child(_world)

	_world.dialogue_triggered.connect(func(n, r, l, cb): _hud.show_dialogue(n, r, l, cb))
	_world.status_toast.connect(func(msg): _hud.show_toast(msg))

	var player = _world.player
	if player != null:
		player.nearby_interactable_changed.connect(func(prompt, _target):
			_hud.mobile_controls.set_interact_prompt(prompt)
		)
		_hud.mobile_controls.move_changed.connect(func(vec): player.set_move_input(vec))
		_hud.mobile_controls.look_delta.connect(func(d): player.add_camera_delta(d))
		_hud.mobile_controls.jump_pressed.connect(func(): player.trigger_jump())
		_hud.mobile_controls.interact_pressed.connect(func(): player.trigger_interact())

	_hud.show_loading("Ready!", 1.0)
	await get_tree().create_timer(0.15).timeout
	_hud.show_gameplay_hud()

func _on_quit_to_menu() -> void:
	LODManager.clear_registered()
	if _world != null and is_instance_valid(_world):
		_world.queue_free()
		_world = null
	_hud.show_main_menu()
