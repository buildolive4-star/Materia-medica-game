extends Node3D

@export var move_speed: float = 2.4
@export var turn_speed: float = 4.5

var waypoints: Array[Vector3] = [
	Vector3(1.8, 0.0, 46.0),
	Vector3(1.8, 0.0, 10.0),
	Vector3(6.8, 0.0, 0.0),
	Vector3(1.8, 0.0, -10.0),
	Vector3(1.8, 0.0, -32.0),
	Vector3(-1.8, 0.0, -32.0),
	Vector3(-1.8, 0.0, -10.0),
	Vector3(-6.8, 0.0, 0.0),
	Vector3(-1.8, 0.0, 10.0),
	Vector3(-1.8, 0.0, 46.0)
]

var _wp_idx: int = 1
var _cow_pivot: Node3D
var _cart_pivot: Node3D
var _cart_anim_players: Array[AnimationPlayer] = []
var _cow_anim_players: Array[AnimationPlayer] = []
var _walk_phase: float = 0.0
var _player_ref: Node3D = null

func set_player_ref(p: Node3D) -> void:
	_player_ref = p

func _ready() -> void:
	position = waypoints[0]
	_build_cow_and_cart()
	LODManager.register_lod_node(self, 110.0)

func _build_cow_and_cart() -> void:
	# Cow leads at the front (-Z forward)
	_cow_pivot = Node3D.new()
	_cow_pivot.position = Vector3(0.0, 0.0, -1.75)
	add_child(_cow_pivot)

	var cow_model := AssetManager.instantiate_cached_glb("npc_cow", 2.35)
	if cow_model != null:
		# Rotate 180 deg if glTF faces +Z so cow looks forward along -Z
		cow_model.rotation_degrees.y = 180.0
		_cow_pivot.add_child(cow_model)
		_cow_anim_players = AssetManager.play_embedded_animations(cow_model, 1.15)
	else:
		_build_fallback_cow(_cow_pivot)

	# Animated Hand Cart hitched behind the cow
	_cart_pivot = Node3D.new()
	_cart_pivot.position = Vector3(0.0, 0.0, 1.45)
	add_child(_cart_pivot)

	var cart_model := AssetManager.instantiate_cached_glb("prop_hand_cart", 3.2)
	if cart_model != null:
		cart_model.rotation_degrees.y = 180.0
		_cart_pivot.add_child(cart_model)
		_cart_anim_players = AssetManager.play_embedded_animations(cart_model, 1.0)
	else:
		_build_fallback_cart(_cart_pivot)

	# Wooden harness poles connecting the cow to the cart
	var mat_wood := StandardMaterial3D.new()
	mat_wood.albedo_color = Color(0.38, 0.24, 0.14)
	mat_wood.roughness = 0.85
	for side in [-0.42, 0.42]:
		var pole := MeshInstance3D.new()
		var pm := BoxMesh.new()
		pm.size = Vector3(0.09, 0.09, 2.2)
		pole.mesh = pm
		pole.material_override = mat_wood
		pole.position = Vector3(side, 0.82, -0.35)
		add_child(pole)

	var yoke := MeshInstance3D.new()
	var ym := BoxMesh.new()
	ym.size = Vector3(1.05, 0.11, 0.12)
	yoke.mesh = ym
	yoke.material_override = mat_wood
	yoke.position = Vector3(0.0, 0.92, -1.35)
	add_child(yoke)

	# Subtle floating village label
	var lbl := Label3D.new()
	lbl.text = "Village Supply Cart"
	lbl.position = Vector3(0.0, 2.55, 0.0)
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lbl.font_size = 24
	lbl.modulate = Color(0.95, 0.86, 0.58)
	lbl.outline_size = 5
	add_child(lbl)

func _physics_process(delta: float) -> void:
	if waypoints.is_empty():
		return

	# Politely pause if Aryaveer stands directly in front of the cow
	var paused_for_player := false
	if _player_ref != null and is_instance_valid(_player_ref):
		var cow_world := _cow_pivot.global_position
		if cow_world.distance_to(_player_ref.global_position) < 2.8:
			paused_for_player = true

	if paused_for_player:
		_set_anim_speed(0.0)
		return

	_set_anim_speed(1.0)
	var target := waypoints[_wp_idx]
	var to_target := target - global_position
	to_target.y = 0.0
	var dist := to_target.length()

	if dist < 0.45:
		_wp_idx = (_wp_idx + 1) % waypoints.size()
		return

	var dir := to_target.normalized()
	global_position += dir * move_speed * delta

	var target_yaw := atan2(-dir.x, -dir.z)
	rotation.y = lerp_angle(rotation.y, target_yaw, clamp(delta * turn_speed, 0.0, 1.0))

	# Natural stride bob for the cow and gentle bounce for the cart
	_walk_phase += delta * 6.5
	if _cow_anim_players.is_empty():
		_cow_pivot.position.y = abs(sin(_walk_phase)) * 0.055
		_cow_pivot.rotation.z = sin(_walk_phase * 0.5) * 0.025
	_cart_pivot.position.y = abs(sin(_walk_phase + 0.6)) * 0.025

func _set_anim_speed(spd: float) -> void:
	for ap in _cart_anim_players:
		if is_instance_valid(ap):
			ap.speed_scale = spd
	for ap in _cow_anim_players:
		if is_instance_valid(ap):
			ap.speed_scale = spd * 1.15

func _build_fallback_cow(parent: Node3D) -> void:
	var mat_body := StandardMaterial3D.new()
	mat_body.albedo_color = Color(0.92, 0.90, 0.86)
	var body := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.85, 0.85, 1.6)
	body.mesh = bm
	body.material_override = mat_body
	body.position = Vector3(0, 0.85, 0)
	parent.add_child(body)

func _build_fallback_cart(parent: Node3D) -> void:
	var mat_cart := StandardMaterial3D.new()
	mat_cart.albedo_color = Color(0.52, 0.34, 0.18)
	var bed := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(1.5, 0.7, 2.2)
	bed.mesh = bm
	bed.material_override = mat_cart
	bed.position = Vector3(0, 0.75, 0)
	parent.add_child(bed)
