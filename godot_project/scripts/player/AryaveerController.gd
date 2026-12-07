extends CharacterBody3D

signal nearby_interactable_changed(prompt_text: String, target_node: Node)

@export var walk_speed: float = 5.4
@export var run_speed: float = 8.6
@export var jump_velocity: float = 6.6
@export var jump_forward_speed: float = 4.6
@export var gravity: float = 16.0
@export var camera_sensitivity: float = 0.0045

var move_input: Vector2 = Vector2.ZERO
var _yaw: float = 0.0
var _pitch: float = -0.30
var _manual_cam_timer: float = 0.0
var _jump_glide_timer: float = 0.0
var _stride_time: float = 0.0
var _last_step_half: int = 0
var _was_in_air: bool = false
var _interactables: Array[Node] = []

var _camera_pivot: Node3D
var _spring_arm: SpringArm3D
var _camera: Camera3D
var _visual_root: Node3D
var _model_holder: Node3D
var _using_rigged_glb: bool = false
var _anim_players: Array[AnimationPlayer] = []
var _anim_idle: String = ""
var _anim_walk: String = ""
var _anim_run: String = ""
var _anim_jump: String = ""
var _current_anim_state: String = ""

var _skel: Skeleton3D = null
var _bone_ids: Dictionary = {}
var _bone_rest: Dictionary = {}

var _left_arm: Node3D
var _right_arm: Node3D
var _left_leg: Node3D
var _right_leg: Node3D

func _ready() -> void:
	collision_layer = 2
	collision_mask = 1
	_setup_collision()
	_setup_camera_rig()
	_build_aryaveer_visual()
	LODManager.register_player(self)

func _setup_collision() -> void:
	var col := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.42
	cap.height = 1.75
	col.shape = cap
	col.position = Vector3(0.0, 0.9, 0.0)
	add_child(col)

func _setup_camera_rig() -> void:
	_camera_pivot = Node3D.new()
	_camera_pivot.position = Vector3(0.0, 1.65, 0.0)
	add_child(_camera_pivot)

	_spring_arm = SpringArm3D.new()
	_spring_arm.spring_length = 6.4
	_spring_arm.collision_mask = 1
	_spring_arm.add_excluded_object(get_rid())
	_camera_pivot.add_child(_spring_arm)

	_camera = Camera3D.new()
	_camera.current = false
	_camera.fov = 68.0
	_camera.near = 0.1
	_camera.far = 115.0
	_spring_arm.add_child(_camera)

func activate_camera() -> void:
	if is_instance_valid(_camera):
		_camera.current = true

func _build_aryaveer_visual() -> void:
	_visual_root = Node3D.new()
	_visual_root.name = "AryaveerVisual"
	_visual_root.rotation.y = PI
	add_child(_visual_root)

	_model_holder = Node3D.new()
	_visual_root.add_child(_model_holder)

	# Load rigged anime character GLB from Cloudinary cache
	var custom_model := AssetManager.instantiate_cached_glb("aryaveer_hero")
	if custom_model != null:
		_model_holder.add_child(custom_model)
		_using_rigged_glb = true
		_setup_rigged_animations(custom_model)
		return

	var mat_armor := _make_mat(Color(0.12, 0.28, 0.68), 0.35, 0.45)
	var mat_gold := _make_mat(Color(0.89, 0.72, 0.30), 0.85, 0.25)
	var mat_skin := _make_mat(Color(0.76, 0.56, 0.42), 0.0, 0.75)
	var mat_hair := _make_mat(Color(0.08, 0.07, 0.08), 0.0, 0.8)
	var mat_cloth := _make_mat(Color(0.09, 0.16, 0.36), 0.0, 0.85)

	var torso := _make_box(Vector3(0.56, 0.68, 0.34), mat_armor)
	torso.position = Vector3(0.0, 1.16, 0.0)
	_model_holder.add_child(torso)

	var belt := _make_box(Vector3(0.58, 0.11, 0.36), mat_gold)
	belt.position = Vector3(0.0, 0.86, 0.0)
	_model_holder.add_child(belt)

	for side in [-1.0, 1.0]:
		var pauldron := _make_sphere(0.15, mat_gold)
		pauldron.position = Vector3(0.35 * side, 1.44, 0.0)
		_model_holder.add_child(pauldron)

	var head := _make_sphere(0.20, mat_skin)
	head.position = Vector3(0.0, 1.68, 0.0)
	_model_holder.add_child(head)

	var hair := _make_box(Vector3(0.36, 0.34, 0.32), mat_hair)
	hair.position = Vector3(0.0, 1.72, -0.05)
	_model_holder.add_child(hair)

	var beard := _make_box(Vector3(0.22, 0.12, 0.14), mat_hair)
	beard.position = Vector3(0.0, 1.56, 0.12)
	_model_holder.add_child(beard)

	var tilak := _make_box(Vector3(0.03, 0.07, 0.02), _make_mat(Color(0.95, 0.25, 0.12), 0.0, 0.4))
	tilak.position = Vector3(0.0, 1.72, 0.19)
	_model_holder.add_child(tilak)

	var sword := _make_box(Vector3(0.05, 0.65, 0.07), mat_gold)
	sword.position = Vector3(-0.34, 0.78, 0.05)
	sword.rotation_degrees = Vector3(25.0, 0.0, 12.0)
	_model_holder.add_child(sword)

	var bow := _make_box(Vector3(0.06, 0.92, 0.08), mat_gold)
	bow.position = Vector3(0.08, 1.25, -0.22)
	bow.rotation_degrees = Vector3(0.0, 0.0, -28.0)
	_model_holder.add_child(bow)

	_left_arm = _make_limb(Vector3(-0.37, 1.38, 0.0), Vector3(0.14, 0.56, 0.14), Vector3(0.0, -0.24, 0.0), mat_skin)
	_right_arm = _make_limb(Vector3(0.37, 1.38, 0.0), Vector3(0.14, 0.56, 0.14), Vector3(0.0, -0.24, 0.0), mat_skin)
	_left_leg = _make_limb(Vector3(-0.15, 0.78, 0.0), Vector3(0.18, 0.74, 0.18), Vector3(0.0, -0.37, 0.0), mat_cloth)
	_right_leg = _make_limb(Vector3(0.15, 0.78, 0.0), Vector3(0.18, 0.74, 0.18), Vector3(0.0, -0.37, 0.0), mat_cloth)

func _setup_rigged_animations(model_node: Node) -> void:
	_skel = _find_skeleton(model_node)
	if _skel != null:
		_cache_mixamo_bones(_skel)
	_anim_players = AssetManager.find_animation_players(model_node)
	if _anim_players.is_empty():
		return

	var valid_clips: Array[String] = []
	for ap in _anim_players:
		for raw_name in ap.get_animation_list():
			var cname := str(raw_name)
			var low := cname.to_lower()
			if low == "reset" or ("t-pose" in low) or ("tpose" in low):
				continue
			if not valid_clips.has(cname):
				valid_clips.append(cname)

	for cname in valid_clips:
		var low := cname.to_lower()
		if _anim_idle.is_empty() and ("idle" in low or "stand" in low or "breath" in low or "wait" in low):
			_anim_idle = cname
		elif _anim_walk.is_empty() and ("walk" in low or "step" in low or "move" in low):
			_anim_walk = cname
		elif _anim_run.is_empty() and ("run" in low or "sprint" in low or "jog" in low or "dash" in low):
			_anim_run = cname
		elif _anim_jump.is_empty() and ("jump" in low or "leap" in low or "hop" in low or "fall" in low or "air" in low):
			_anim_jump = cname

	# Smart fallbacks if GLB uses generic clip names (e.g., Animation, Take 001, Mixamo)
	if _anim_idle.is_empty() and not valid_clips.is_empty():
		for cname in valid_clips:
			if cname != _anim_walk and cname != _anim_run and cname != _anim_jump:
				_anim_idle = cname
				break
		if _anim_idle.is_empty():
			_anim_idle = valid_clips[0]

	if _anim_walk.is_empty():
		if not _anim_run.is_empty():
			_anim_walk = _anim_run
		elif valid_clips.size() > 1:
			for cname in valid_clips:
				if cname != _anim_idle and cname != _anim_jump:
					_anim_walk = cname
					break
		if _anim_walk.is_empty():
			_anim_walk = _anim_idle

	if _anim_run.is_empty():
		_anim_run = _anim_walk

	if _anim_jump.is_empty():
		for cname in valid_clips:
			if cname != _anim_idle and cname != _anim_walk and cname != _anim_run:
				_anim_jump = cname
				break
		if _anim_jump.is_empty():
			_anim_jump = _anim_run

	for ap in _anim_players:
		for cname in [_anim_idle, _anim_walk, _anim_run]:
			if not cname.is_empty() and ap.has_animation(cname):
				var a := ap.get_animation(cname)
				if a != null:
					a.loop_mode = Animation.LOOP_LINEAR
		if not _anim_jump.is_empty() and _anim_jump != _anim_idle and _anim_jump != _anim_walk and _anim_jump != _anim_run and ap.has_animation(_anim_jump):
			var ja := ap.get_animation(_anim_jump)
			if ja != null:
				ja.loop_mode = Animation.LOOP_NONE

	_play_rigged_state("idle", 1.0)

func _play_rigged_state(state_key: String, speed: float) -> void:
	if _anim_players.is_empty():
		return
	var target_clip := _anim_idle
	match state_key:
		"walk":
			target_clip = _anim_walk
		"run":
			target_clip = _anim_run
		"jump":
			target_clip = _anim_jump

	if target_clip.is_empty():
		return

	if _current_anim_state != state_key:
		_current_anim_state = state_key
		for ap in _anim_players:
			if is_instance_valid(ap) and ap.has_animation(target_clip):
				ap.speed_scale = speed
				ap.play(target_clip, 0.16)
	else:
		for ap in _anim_players:
			if is_instance_valid(ap):
				ap.speed_scale = speed

func set_move_input(vec: Vector2) -> void:
	move_input = vec

func add_camera_delta(delta_px: Vector2) -> void:
	_yaw -= delta_px.x * camera_sensitivity
	_pitch = clamp(_pitch - delta_px.y * camera_sensitivity, -0.88, 0.15)
	_manual_cam_timer = 2.0

func trigger_jump() -> void:
	if is_on_floor():
		velocity.y = jump_velocity
		_jump_glide_timer = 0.44
		# Give forward horizontal momentum on every jump (even from a standstill)
		var horiz_vel := Vector3(velocity.x, 0.0, velocity.z)
		if horiz_vel.length() > 0.6:
			var forward_dir := horiz_vel.normalized()
			var boosted_spd := maxf(horiz_vel.length() * 1.12, walk_speed)
			velocity.x = forward_dir.x * boosted_spd
			velocity.z = forward_dir.z * boosted_spd
		else:
			var facing := Vector3(sin(_visual_root.rotation.y), 0.0, cos(_visual_root.rotation.y)).normalized()
			velocity.x = facing.x * jump_forward_speed
			velocity.z = facing.z * jump_forward_speed
		if _using_rigged_glb:
			_play_rigged_state("jump", 1.05)
		AudioManager.play_sfx("ui_click", -14.0)

func register_interactable(node: Node) -> void:
	if not _interactables.has(node):
		_interactables.append(node)
		_refresh_prompt()

func unregister_interactable(node: Node) -> void:
	_interactables.erase(node)
	_refresh_prompt()

func trigger_interact() -> void:
	if _interactables.is_empty():
		return
	var target := _get_closest_interactable()
	if target != null and target.has_method("interact"):
		target.interact(self)

func _get_closest_interactable() -> Node:
	var best: Node = null
	var best_dist := INF
	for item in _interactables:
		if not is_instance_valid(item):
			continue
		if item is Node3D:
			var d := global_position.distance_to(item.global_position)
			if d < best_dist:
				best_dist = d
				best = item
	return best

func _refresh_prompt() -> void:
	var target := _get_closest_interactable()
	if target != null and target.has_method("get_prompt_text"):
		nearby_interactable_changed.emit(str(target.get_prompt_text()), target)
	else:
		nearby_interactable_changed.emit("", null)

func _physics_process(delta: float) -> void:
	if _manual_cam_timer > 0.0:
		_manual_cam_timer -= delta
	if _jump_glide_timer > 0.0:
		_jump_glide_timer -= delta

	var combined := move_input
	var kb := Vector2(
		Input.get_axis("ui_left", "ui_right"),
		Input.get_axis("ui_up", "ui_down")
	)
	if kb.length() > 0.05:
		combined = kb.limit_length(1.0)

	if Input.is_action_just_pressed("ui_accept") and is_on_floor():
		trigger_jump()

	if not is_on_floor():
		velocity.y -= gravity * delta
		_was_in_air = true
	elif _was_in_air:
		_was_in_air = false
		_jump_glide_timer = 0.0
		AudioManager.play_sfx("footstep", -10.0)

	var cam_basis := Basis(Vector3.UP, _yaw)
	var move_dir := cam_basis * Vector3(combined.x, 0.0, combined.y)
	move_dir.y = 0.0
	var mag := combined.length()

	if mag > 0.06:
		var spd := run_speed if mag > 0.72 else walk_speed
		var dir_norm := move_dir.normalized()
		if is_on_floor():
			velocity.x = dir_norm.x * spd * mag
			velocity.z = dir_norm.z * spd * mag
		else:
			velocity.x = lerp(velocity.x, dir_norm.x * spd * mag, clamp(delta * 6.0, 0.0, 1.0))
			velocity.z = lerp(velocity.z, dir_norm.z * spd * mag, clamp(delta * 6.0, 0.0, 1.0))

		var target_angle := atan2(dir_norm.x, dir_norm.z)
		_visual_root.rotation.y = lerp_angle(_visual_root.rotation.y, target_angle, clamp(delta * 8.5, 0.0, 1.0))

		if not is_on_floor():
			_animate_airborne(delta)
		else:
			_animate_walk(delta, mag, spd)
	else:
		if is_on_floor():
			velocity.x = move_toward(velocity.x, 0.0, 20.0 * delta)
			velocity.z = move_toward(velocity.z, 0.0, 20.0 * delta)
			_animate_idle(delta)
		else:
			# Preserve forward momentum while airborne instead of stopping in place
			velocity.x = move_toward(velocity.x, 0.0, 1.8 * delta)
			velocity.z = move_toward(velocity.z, 0.0, 1.8 * delta)
			_animate_airborne(delta)

	# Slow, silky-smooth third-person camera behind Aryaveer (no rapid whipping or steering fight)
	if _manual_cam_timer <= 0.0:
		var behind_yaw := wrapf(_visual_root.rotation.y - PI, -PI, PI)
		var follow_speed := 0.35
		if mag <= 0.06:
			follow_speed = 0.55
		elif combined.y < -0.15 and abs(combined.x) < 0.45:
			follow_speed = 0.78
		_yaw = lerp_angle(_yaw, behind_yaw, clamp(delta * follow_speed, 0.0, 1.0))
		_pitch = lerp(_pitch, -0.30, clamp(delta * 0.85, 0.0, 1.0))

	_camera_pivot.rotation = Vector3(_pitch, _yaw, 0.0)
	move_and_slide()

func _animate_airborne(delta: float) -> void:
	if _using_rigged_glb:
		_play_rigged_state("jump", 1.05)
		if _anim_players.is_empty() and _skel != null:
			_apply_mixamo_pose(-0.42, 0.55, 0.35, 0.25, -0.45, 0.45, 0.14, delta * 9.0)
		_model_holder.position.y = lerp(_model_holder.position.y, 0.0, delta * 8.0)
		_model_holder.rotation.x = lerp(_model_holder.rotation.x, 0.08, delta * 6.0)
		return
	if _left_arm != null:
		_left_leg.rotation.x = lerp(_left_leg.rotation.x, -0.35, delta * 8.0)
		_right_leg.rotation.x = lerp(_right_leg.rotation.x, 0.42, delta * 8.0)
		_left_arm.rotation.x = lerp(_left_arm.rotation.x, -0.55, delta * 8.0)
		_right_arm.rotation.x = lerp(_right_arm.rotation.x, 0.35, delta * 8.0)

func _animate_walk(delta: float, mag: float, spd: float) -> void:
	_stride_time += delta * (spd * 1.45)
	if is_on_floor():
		var half := int(floor(_stride_time / PI))
		if half != _last_step_half:
			_last_step_half = half
			AudioManager.play_sfx("footstep", -18.0)

	if _using_rigged_glb:
		if mag > 0.72:
			_play_rigged_state("run", clampf(mag * 1.15, 0.9, 1.25))
		else:
			_play_rigged_state("walk", clampf(mag * 1.25, 0.8, 1.15))
		if _anim_players.is_empty() and _skel != null:
			var s := sin(_stride_time)
			var amp := 0.62 * mag
			var l_knee := maxf(0.0, -s) * 0.55 * mag
			var r_knee := maxf(0.0, s) * 0.55 * mag
			_apply_mixamo_pose(s * amp, -s * amp, l_knee, r_knee, -s * amp * 0.72, s * amp * 0.72, 0.08 * mag, delta * 14.0)
			_model_holder.position.y = abs(s) * 0.045 * mag
			_model_holder.rotation.x = 0.0
		elif _anim_walk == _anim_idle:
			_model_holder.position.y = abs(sin(_stride_time)) * 0.05 * mag
			_model_holder.rotation.x = 0.06 * mag
		else:
			_model_holder.position.y = lerp(_model_holder.position.y, 0.0, delta * 10.0)
			_model_holder.rotation.x = lerp(_model_holder.rotation.x, 0.0, delta * 10.0)
		return

	if _left_arm == null:
		return
	var swing := sin(_stride_time) * 0.65 * mag
	_left_leg.rotation.x = swing
	_right_leg.rotation.x = -swing
	_left_arm.rotation.x = -swing * 0.75
	_right_arm.rotation.x = swing * 0.75

func _animate_idle(delta: float) -> void:
	if _using_rigged_glb:
		_play_rigged_state("idle", 1.0)
		if _anim_players.is_empty() and _skel != null:
			_stride_time += delta * 2.0
			var br := sin(_stride_time) * 0.03
			_apply_mixamo_pose(0.0, 0.0, 0.0, 0.0, br, -br, br * 0.5, delta * 8.0)
		_model_holder.position.y = lerp(_model_holder.position.y, 0.0, delta * 10.0)
		_model_holder.rotation.x = lerp(_model_holder.rotation.x, 0.0, delta * 10.0)
		return

	if _left_arm == null:
		return
	_stride_time += delta * 2.0
	var breath := sin(_stride_time) * 0.04
	_left_leg.rotation.x = lerp(_left_leg.rotation.x, 0.0, delta * 8.0)
	_right_leg.rotation.x = lerp(_right_leg.rotation.x, 0.0, delta * 8.0)
	_left_arm.rotation.x = lerp(_left_arm.rotation.x, breath, delta * 6.0)
	_right_arm.rotation.x = lerp(_right_arm.rotation.x, -breath, delta * 6.0)

func _find_skeleton(node: Node) -> Skeleton3D:
	if node is Skeleton3D:
		return node as Skeleton3D
	for ch in node.get_children():
		var found := _find_skeleton(ch)
		if found != null:
			return found
	return null

func _cache_mixamo_bones(skel: Skeleton3D) -> void:
	_bone_ids.clear()
	_bone_rest.clear()
	var targets := {
		"leftupleg": "l_hip",
		"rightupleg": "r_hip",
		"leftleg": "l_knee",
		"rightleg": "r_knee",
		"leftarm": "l_arm",
		"rightarm": "r_arm",
		"spine": "spine"
	}
	for i in range(skel.get_bone_count()):
		var bname := skel.get_bone_name(i).to_lower()
		for suffix in targets.keys():
			var key: String = targets[suffix]
			if not _bone_ids.has(key) and bname.ends_with(suffix):
				_bone_ids[key] = i
				_bone_rest[key] = skel.get_bone_pose_rotation(i)

func _apply_mixamo_pose(lh: float, rh: float, lk: float, rk: float, la: float, ra: float, sp: float, w: float) -> void:
	var angles := {
		"l_hip": Vector3(lh, 0.0, 0.0),
		"r_hip": Vector3(rh, 0.0, 0.0),
		"l_knee": Vector3(lk, 0.0, 0.0),
		"r_knee": Vector3(rk, 0.0, 0.0),
		"l_arm": Vector3(la, 0.0, 0.0),
		"r_arm": Vector3(ra, 0.0, 0.0),
		"spine": Vector3(sp, 0.0, 0.0)
	}
	var wt := clampf(w, 0.0, 1.0)
	for key in angles.keys():
		if _bone_ids.has(key):
			var idx: int = _bone_ids[key]
			var rest_q: Quaternion = _bone_rest[key]
			var target_q := rest_q * Quaternion.from_euler(angles[key])
			var cur_q := _skel.get_bone_pose_rotation(idx)
			_skel.set_bone_pose_rotation(idx, cur_q.slerp(target_q, wt))

func _make_mat(col: Color, metallic: float, roughness: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.metallic = metallic
	m.roughness = roughness
	return m

func _make_box(size: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = mat
	return mi

func _make_sphere(radius: float, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = radius
	sm.height = radius * 2.0
	mi.mesh = sm
	mi.material_override = mat
	return mi

func _make_limb(pivot_pos: Vector3, size: Vector3, mesh_offset: Vector3, mat: Material) -> Node3D:
	var pivot := Node3D.new()
	pivot.position = pivot_pos
	_model_holder.add_child(pivot)
	var mesh := _make_box(size, mat)
	mesh.position = mesh_offset
	pivot.add_child(mesh)
	return pivot
