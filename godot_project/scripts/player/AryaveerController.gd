extends CharacterBody3D

signal nearby_interactable_changed(prompt_text: String, target_node: Node)

@export var walk_speed: float = 5.5
@export var run_speed: float = 8.8
@export var jump_velocity: float = 6.2
@export var gravity: float = 16.0
@export var camera_sensitivity: float = 0.006

var move_input: Vector2 = Vector2.ZERO
var _yaw: float = 0.0
var _pitch: float = -0.32
var _manual_cam_timer: float = 0.0
var _stride_time: float = 0.0
var _last_step_half: int = 0
var _was_in_air: bool = false
var _interactables: Array[Node] = []

var _camera_pivot: Node3D
var _spring_arm: SpringArm3D
var _camera: Camera3D
var _visual_root: Node3D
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
	_spring_arm.spring_length = 6.2
	_spring_arm.collision_mask = 1
	_spring_arm.add_excluded_object(get_rid())
	_camera_pivot.add_child(_spring_arm)

	_camera = Camera3D.new()
	_camera.current = true
	_camera.fov = 68.0
	_camera.near = 0.1
	_camera.far = 220.0
	_spring_arm.add_child(_camera)

func _build_aryaveer_visual() -> void:
	_visual_root = Node3D.new()
	_visual_root.name = "AryaveerVisual"
	_visual_root.rotation.y = PI
	add_child(_visual_root)

	# Try Cloudinary GLB override if cached
	var custom_model := AssetManager.instantiate_cached_glb("aryaveer_hero")
	if custom_model != null:
		_visual_root.add_child(custom_model)
		return

	var mat_armor := _make_mat(Color(0.12, 0.28, 0.68), 0.35, 0.45)
	var mat_gold := _make_mat(Color(0.89, 0.72, 0.30), 0.85, 0.25)
	var mat_skin := _make_mat(Color(0.76, 0.56, 0.42), 0.0, 0.75)
	var mat_hair := _make_mat(Color(0.08, 0.07, 0.08), 0.0, 0.8)
	var mat_cloth := _make_mat(Color(0.09, 0.16, 0.36), 0.0, 0.85)

	# Torso (blue & golden armor)
	var torso := _make_box(Vector3(0.56, 0.68, 0.34), mat_armor)
	torso.position = Vector3(0.0, 1.16, 0.0)
	_visual_root.add_child(torso)

	# Golden chest crest & belt
	var belt := _make_box(Vector3(0.58, 0.11, 0.36), mat_gold)
	belt.position = Vector3(0.0, 0.86, 0.0)
	_visual_root.add_child(belt)

	for side in [-1.0, 1.0]:
		var pauldron := _make_sphere(0.15, mat_gold)
		pauldron.position = Vector3(0.35 * side, 1.44, 0.0)
		_visual_root.add_child(pauldron)

	# Head, hair, light beard, forehead tilak
	var head := _make_sphere(0.20, mat_skin)
	head.position = Vector3(0.0, 1.68, 0.0)
	_visual_root.add_child(head)

	var hair := _make_box(Vector3(0.36, 0.34, 0.32), mat_hair)
	hair.position = Vector3(0.0, 1.72, -0.05)
	_visual_root.add_child(hair)

	var beard := _make_box(Vector3(0.22, 0.12, 0.14), mat_hair)
	beard.position = Vector3(0.0, 1.56, 0.12)
	_visual_root.add_child(beard)

	var tilak := _make_box(Vector3(0.03, 0.07, 0.02), _make_mat(Color(0.95, 0.25, 0.12), 0.0, 0.4))
	tilak.position = Vector3(0.0, 1.72, 0.19)
	_visual_root.add_child(tilak)

	# Sword on waist + Bow on back
	var sword := _make_box(Vector3(0.05, 0.65, 0.07), mat_gold)
	sword.position = Vector3(-0.34, 0.78, 0.05)
	sword.rotation_degrees = Vector3(25.0, 0.0, 12.0)
	_visual_root.add_child(sword)

	var bow := _make_box(Vector3(0.06, 0.92, 0.08), mat_gold)
	bow.position = Vector3(0.08, 1.25, -0.22)
	bow.rotation_degrees = Vector3(0.0, 0.0, -28.0)
	_visual_root.add_child(bow)

	# Articulated limbs
	_left_arm = _make_limb(Vector3(-0.37, 1.38, 0.0), Vector3(0.14, 0.56, 0.14), Vector3(0.0, -0.24, 0.0), mat_skin)
	_right_arm = _make_limb(Vector3(0.37, 1.38, 0.0), Vector3(0.14, 0.56, 0.14), Vector3(0.0, -0.24, 0.0), mat_skin)
	_left_leg = _make_limb(Vector3(-0.15, 0.78, 0.0), Vector3(0.18, 0.74, 0.18), Vector3(0.0, -0.37, 0.0), mat_cloth)
	_right_leg = _make_limb(Vector3(0.15, 0.78, 0.0), Vector3(0.18, 0.74, 0.18), Vector3(0.0, -0.37, 0.0), mat_cloth)

func set_move_input(vec: Vector2) -> void:
	move_input = vec

func add_camera_delta(delta_px: Vector2) -> void:
	_yaw -= delta_px.x * camera_sensitivity
	_pitch = clamp(_pitch - delta_px.y * camera_sensitivity, -0.90, 0.15)
	_manual_cam_timer = 1.25

func trigger_jump() -> void:
	if is_on_floor():
		velocity.y = jump_velocity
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

	# Combine keyboard + mobile joystick input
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
		AudioManager.play_sfx("footstep", -10.0)

	var cam_basis := Basis(Vector3.UP, _yaw)
	var move_dir := (cam_basis * Vector3(combined.x, 0.0, combined.y))
	move_dir.y = 0.0
	var mag := combined.length()

	if mag > 0.05:
		var spd := run_speed if mag > 0.72 else walk_speed
		var dir_norm := move_dir.normalized()
		velocity.x = dir_norm.x * spd * mag
		velocity.z = dir_norm.z * spd * mag
		var target_angle := atan2(dir_norm.x, dir_norm.z)
		_visual_root.rotation.y = lerp_angle(_visual_root.rotation.y, target_angle, clamp(delta * 10.0, 0.0, 1.0))
		_animate_walk(delta, mag, spd)
	else:
		velocity.x = move_toward(velocity.x, 0.0, 20.0 * delta)
		velocity.z = move_toward(velocity.z, 0.0, 20.0 * delta)
		_animate_idle(delta)

	# Keep third-person camera smoothly behind Aryaveer's back
	if _manual_cam_timer <= 0.0:
		var behind_yaw := wrapf(_visual_root.rotation.y - PI, -PI, PI)
		var follow_speed := 3.2 if mag > 0.05 else 2.0
		_yaw = lerp_angle(_yaw, behind_yaw, clamp(delta * follow_speed, 0.0, 1.0))
		_pitch = lerp(_pitch, -0.32, clamp(delta * 2.0, 0.0, 1.0))

	_camera_pivot.rotation = Vector3(_pitch, _yaw, 0.0)
	move_and_slide()

func _animate_walk(delta: float, mag: float, spd: float) -> void:
	if _left_arm == null:
		return
	_stride_time += delta * (spd * 1.45)
	var swing := sin(_stride_time) * 0.65 * mag
	_left_leg.rotation.x = swing
	_right_leg.rotation.x = -swing
	_left_arm.rotation.x = -swing * 0.75
	_right_arm.rotation.x = swing * 0.75

	if is_on_floor():
		var half := int(floor(_stride_time / PI))
		if half != _last_step_half:
			_last_step_half = half
			AudioManager.play_sfx("footstep", -18.0)

func _animate_idle(delta: float) -> void:
	if _left_arm == null:
		return
	_stride_time += delta * 2.0
	var breath := sin(_stride_time) * 0.04
	_left_leg.rotation.x = lerp(_left_leg.rotation.x, 0.0, delta * 8.0)
	_right_leg.rotation.x = lerp(_right_leg.rotation.x, 0.0, delta * 8.0)
	_left_arm.rotation.x = lerp(_left_arm.rotation.x, breath, delta * 6.0)
	_right_arm.rotation.x = lerp(_right_arm.rotation.x, -breath, delta * 6.0)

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
	_visual_root.add_child(pivot)
	var mesh := _make_box(size, mat)
	mesh.position = mesh_offset
	pivot.add_child(mesh)
	return pivot
