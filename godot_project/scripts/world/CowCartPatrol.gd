extends Node3D

@export var move_speed: float = 2.8
@export var turn_speed: float = 3.2

var waypoints: Array[Vector3] = [
	Vector3(2.2, 0.0, 40.0),
	Vector3(2.2, 0.0, 10.0),
	Vector3(7.2, 0.0, 0.0),
	Vector3(2.2, 0.0, -10.0),
	Vector3(2.2, 0.0, -32.0),
	Vector3(-2.2, 0.0, -32.0),
	Vector3(-2.2, 0.0, -10.0),
	Vector3(-7.2, 0.0, 0.0),
	Vector3(-2.2, 0.0, 10.0),
	Vector3(-2.2, 0.0, 40.0)
]

var _wp_idx: int = 1
var _cow_pivot: Node3D
var _cart_pivot: Node3D
var _cart_anim_players: Array[AnimationPlayer] = []
var _cow_anim_players: Array[AnimationPlayer] = []
var _cow_has_walk_clip: bool = false
var _walk_phase: float = 0.0
var _player_ref: Node3D = null

func set_player_ref(p: Node3D) -> void:
	_player_ref = p

func _ready() -> void:
	position = waypoints[0]
	_build_cow_and_cart()
	LODManager.register_lod_node(self, 120.0)

func _build_cow_and_cart() -> void:
	# Cow leads at the front (-Z forward)
	_cow_pivot = Node3D.new()
	_cow_pivot.position = Vector3(0.0, 0.0, -1.75)
	add_child(_cow_pivot)

	var cow_model := AssetManager.instantiate_cached_glb("npc_cow", 2.35)
	if cow_model != null:
		var cow_bounds := AssetManager.get_cached_bounds_size("npc_cow")
		# Align longest horizontal axis forward along -Z
		if cow_bounds.x > cow_bounds.z * 1.15:
			cow_model.rotation_degrees.y = 90.0
		else:
			cow_model.rotation_degrees.y = 180.0
		_cow_pivot.add_child(cow_model)
		_cow_anim_players = _play_preferred_loops(cow_model, PackedStringArray(["walk", "run", "move", "trot", "anim"]), 1.25)
		for ap in _cow_anim_players:
			for cname in ap.get_animation_list():
				var low := str(cname).to_lower()
				if "walk" in low or "run" in low or "move" in low or "trot" in low:
					_cow_has_walk_clip = true
					break
	else:
		_build_fallback_cow(_cow_pivot)

	# Animated Hand Cart hitched behind the cow
	_cart_pivot = Node3D.new()
	_cart_pivot.position = Vector3(0.0, 0.0, 1.55)
	add_child(_cart_pivot)

	var cart_model := AssetManager.instantiate_cached_glb("prop_hand_cart", 3.2)
	if cart_model != null:
		var cart_bounds := AssetManager.get_cached_bounds_size("prop_hand_cart")
		if cart_bounds.x > cart_bounds.z * 1.15:
			cart_model.rotation_degrees.y = 90.0
		else:
			cart_model.rotation_degrees.y = 180.0
		_cart_pivot.add_child(cart_model)
		_cart_anim_players = _play_preferred_loops(cart_model, PackedStringArray(["wheel", "roll", "move", "walk", "cart", "anim"]), 1.15)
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
		pole.position = Vector3(side, 0.82, -0.30)
		add_child(pole)

	var yoke := MeshInstance3D.new()
	var ym := BoxMesh.new()
	ym.size = Vector3(1.05, 0.11, 0.12)
	yoke.mesh = ym
	yoke.material_override = mat_wood
	yoke.position = Vector3(0.0, 0.92, -1.32)
	add_child(yoke)

	var lbl := Label3D.new()
	lbl.text = "Village Supply Cart"
	lbl.position = Vector3(0.0, 2.55, 0.0)
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lbl.font_size = 24
	lbl.modulate = Color(0.95, 0.86, 0.58)
	lbl.outline_size = 5
	add_child(lbl)

func _play_preferred_loops(root_node: Node, keywords: PackedStringArray, speed: float) -> Array[AnimationPlayer]:
	var players := AssetManager.find_animation_players(root_node)
	for ap in players:
		var anim_list := ap.get_animation_list()
		if anim_list.is_empty():
			continue
		var chosen := ""
		for kw in keywords:
			for cname in anim_list:
				var low := str(cname).to_lower()
				if kw in low and low != "reset":
					chosen = str(cname)
					break
			if not chosen.is_empty():
				break
		if chosen.is_empty():
			for cname in anim_list:
				var low := str(cname).to_lower()
				if low != "reset" and not ("t-pose" in low):
					chosen = str(cname)
					break
		if chosen.is_empty():
			chosen = str(anim_list[0])

		var anim := ap.get_animation(chosen)
		if anim != null:
			anim.loop_mode = Animation.LOOP_LINEAR
		ap.speed_scale = speed
		ap.play(chosen)
	return players

func _physics_process(delta: float) -> void:
	if waypoints.is_empty():
		return

	# Slow down politely if player stands directly in front of the cow, never permanently stall
	var speed_mult := 1.0
	if _player_ref != null and is_instance_valid(_player_ref):
		var to_player := _player_ref.global_position - _cow_pivot.global_position
		to_player.y = 0.0
		var dist_p := to_player.length()
		if dist_p < 1.8:
			var cow_forward := -global_transform.basis.z
			cow_forward.y = 0.0
			if cow_forward.length() > 0.01 and to_player.normalized().dot(cow_forward.normalized()) > 0.35:
				speed_mult = 0.15

	_set_anim_speed(speed_mult)
	var target := waypoints[_wp_idx]
	var to_target := target - global_position
	to_target.y = 0.0
	var dist := to_target.length()

	if dist < 0.5:
		_wp_idx = (_wp_idx + 1) % waypoints.size()
		return

	var dir := to_target.normalized()
	global_position += dir * (move_speed * speed_mult) * delta

	var target_yaw := atan2(-dir.x, -dir.z)
	rotation.y = lerp_angle(rotation.y, target_yaw, clamp(delta * turn_speed, 0.0, 1.0))

	# Natural stride bob & gentle rocking for cow and cart wheels/frame
	_walk_phase += delta * 7.2 * maxf(speed_mult, 0.25)
	if not _cow_has_walk_clip:
		_cow_pivot.position.y = abs(sin(_walk_phase)) * 0.06
		_cow_pivot.rotation.z = sin(_walk_phase * 0.5) * 0.035
		_cow_pivot.rotation.x = sin(_walk_phase) * 0.025
	_cart_pivot.position.y = abs(sin(_walk_phase + 0.6)) * 0.028
	_cart_pivot.rotation.z = sin(_walk_phase * 0.5 + 0.4) * 0.018

func _set_anim_speed(spd: float) -> void:
	for ap in _cart_anim_players:
		if is_instance_valid(ap):
			ap.speed_scale = spd * 1.15
	for ap in _cow_anim_players:
		if is_instance_valid(ap):
			ap.speed_scale = spd * 1.25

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
