extends Node3D

signal dialogue_triggered(npc_name: String, role: String, lines: Array[String], callback: Callable)
signal status_toast(message: String)

const AryaveerScript = preload("res://scripts/player/AryaveerController.gd")
const NpcScript = preload("res://scripts/npc/NpcController.gd")

var player: CharacterBody3D
var _scroll_node: Node3D
var _mat_stone: StandardMaterial3D
var _mat_gold: StandardMaterial3D
var _mat_wood: StandardMaterial3D
var _mat_plaster: StandardMaterial3D
var _mat_roof: StandardMaterial3D
var _mat_leaf: StandardMaterial3D

func _ready() -> void:
	_init_materials()
	_build_environment()
	_build_terrain_and_roads()
	_build_landmarks_and_houses()
	_build_trees_rocks_lamps()
	_build_mission_triggers()
	_build_npcs()
	_spawn_aryaveer()
	AudioManager.start_village_ambience()

func _init_materials() -> void:
	_mat_stone = _mat(Color(0.45, 0.41, 0.35), 0.05, 0.9)
	_mat_gold = _mat(Color(0.88, 0.70, 0.28), 0.7, 0.3)
	_mat_wood = _mat(Color(0.36, 0.22, 0.13), 0.0, 0.85)
	_mat_plaster = _mat(Color(0.84, 0.76, 0.62), 0.0, 0.9)
	_mat_roof = _mat(Color(0.58, 0.24, 0.16), 0.0, 0.8)
	_mat_leaf = _mat(Color(0.16, 0.42, 0.21), 0.0, 0.85)

func _build_environment() -> void:
	var env_node := WorldEnvironment.new()
	var env := Environment.new()
	var sky := Sky.new()
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color(0.24, 0.52, 0.86)
	sky_mat.sky_horizon_color = Color(0.92, 0.80, 0.58)
	sky_mat.ground_bottom_color = Color(0.20, 0.28, 0.18)
	sky_mat.ground_horizon_color = Color(0.68, 0.58, 0.42)
	sky.sky_material = sky_mat
	env.sky = sky
	env.background_mode = Environment.BG_SKY
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.76, 0.72, 0.64)
	env.ambient_light_energy = 0.85
	env.fog_enabled = true
	env.fog_light_color = Color(0.84, 0.79, 0.69)
	env.fog_density = 0.0018
	env_node.environment = env
	add_child(env_node)

	var sun := DirectionalLight3D.new()
	sun.light_color = Color(1.0, 0.94, 0.80)
	sun.light_energy = 1.45
	sun.rotation_degrees = Vector3(-42.0, 32.0, 0.0)
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 75.0
	add_child(sun)

	var fill := DirectionalLight3D.new()
	fill.light_color = Color(0.72, 0.82, 1.0)
	fill.light_energy = 0.40
	fill.rotation_degrees = Vector3(25.0, -140.0, 0.0)
	fill.shadow_enabled = false
	add_child(fill)

func _build_terrain_and_roads() -> void:
	# 150m x 150m Village Ground
	var ground := StaticBody3D.new()
	ground.collision_layer = 1
	add_child(ground)

	var g_mesh := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(150.0, 1.0, 150.0)
	g_mesh.mesh = box
	g_mesh.material_override = _mat(Color(0.22, 0.34, 0.18), 0.0, 0.95)
	g_mesh.position = Vector3(0.0, -0.5, 0.0)
	ground.add_child(g_mesh)

	var g_col := CollisionShape3D.new()
	var g_shape := BoxShape3D.new()
	g_shape.size = Vector3(150.0, 1.0, 150.0)
	g_col.shape = g_shape
	g_col.position = Vector3(0.0, -0.5, 0.0)
	ground.add_child(g_col)

	# Perimeter boundary walls (150m x 150m)
	for wall_def in [
		[Vector3(0, 2.5, 74.5), Vector3(150, 5, 1.5)],
		[Vector3(0, 2.5, -74.5), Vector3(150, 5, 1.5)],
		[Vector3(74.5, 2.5, 0), Vector3(1.5, 5, 150)],
		[Vector3(-74.5, 2.5, 0), Vector3(1.5, 5, 150)]
	]:
		_add_static_box(wall_def[0], wall_def[1], _mat_stone)

	# 5 Stone Road segments + Central Square Plaza
	var mat_road := _mat(Color(0.52, 0.47, 0.39), 0.0, 0.92)
	for road_def in [
		[Vector3(0, 0.03, 0), Vector3(16, 0.06, 16)],
		[Vector3(0, 0.03, 33), Vector3(5.5, 0.06, 52)],
		[Vector3(0, 0.03, -36), Vector3(5.5, 0.06, 58)],
		[Vector3(-22, 0.03, -6), Vector3(32, 0.06, 4.5)],
		[Vector3(24, 0.03, -6), Vector3(36, 0.06, 4.5)]
	]:
		var road := MeshInstance3D.new()
		var rm := BoxMesh.new()
		rm.size = road_def[1]
		road.mesh = rm
		road.material_override = mat_road
		road.position = road_def[0]
		add_child(road)

func _build_landmarks_and_houses() -> void:
	# 1. Main Village Gate (0, 0, 58)
	_build_gate(Vector3(0, 0, 58), "Main Village Gate", "building_village_gate", false)
	# 2. Main Exit Gate (0, 0, -68) - Locked to Zone 02
	_build_gate(Vector3(0, 0, -68), "Zone 02 Forest Exit (Locked)", "building_exit_gate", true)
	# 3. Ancient Temple (0, 0, -44)
	_build_temple(Vector3(0, 0, -44))
	# 4. Rishi Vedant Ashram (-28, 0, -14)
	_build_structure(Vector3(-28, 0, -14), Vector3(9, 4.2, 8), "Rishi Vedant Ashram", "building_rishi_ashram", Color(0.85, 0.64, 0.34))
	# 5. Village Market (30, 0, 8)
	_build_structure(Vector3(30, 0, 8), Vector3(10, 3.6, 7), "Village Market", "building_village_market", Color(0.75, 0.32, 0.22))
	# 6. Knowledge House (24, 0, -24)
	_build_structure(Vector3(24, 0, -24), Vector3(8, 4.5, 8), "Knowledge House", "building_knowledge_house", Color(0.28, 0.38, 0.68))

	# 7. Five Village Houses
	var house_positions := [
		Vector3(-28, 0, 22),
		Vector3(-38, 0, 4),
		Vector3(28, 0, 30),
		Vector3(42, 0, -12),
		Vector3(-22, 0, -38)
	]
	for i in range(house_positions.size()):
		_build_structure(house_positions[i], Vector3(6.5, 3.4, 6.0), "Village House %d" % (i + 1), "building_house_variant_a", _mat_roof.albedo_color)

	# 8. Eight Stone Pillars around Village Square & Temple approach
	var pillar_coords := [
		Vector3(-7, 0, -7), Vector3(7, 0, -7), Vector3(-7, 0, 7), Vector3(7, 0, 7),
		Vector3(-4, 0, -26), Vector3(4, 0, -26), Vector3(-4, 0, 26), Vector3(4, 0, 26)
	]
	for p in pillar_coords:
		_add_static_box(p + Vector3(0, 2.1, 0), Vector3(0.85, 4.2, 0.85), _mat_stone, 85.0)

func _build_gate(pos: Vector3, title: String, asset_id: String, locked: bool) -> void:
	var root := Node3D.new()
	root.position = pos
	add_child(root)
	LODManager.register_lod_node(root, 120.0)

	var custom := AssetManager.instantiate_cached_glb(asset_id)
	if custom != null:
		root.add_child(custom)
	else:
		_add_static_box(pos + Vector3(-4.2, 3.0, 0), Vector3(1.6, 6.0, 1.6), _mat_stone)
		_add_static_box(pos + Vector3(4.2, 3.0, 0), Vector3(1.6, 6.0, 1.6), _mat_stone)
		_add_static_box(pos + Vector3(0, 6.2, 0), Vector3(10.5, 1.4, 2.0), _mat_gold)
		if locked:
			_add_static_box(pos + Vector3(0, 2.2, 0), Vector3(6.8, 4.4, 0.5), _mat_wood)

	_add_world_label(pos + Vector3(0, 7.6, 0), title)

func _build_temple(pos: Vector3) -> void:
	var root := Node3D.new()
	root.position = pos
	add_child(root)
	LODManager.register_lod_node(root, 130.0)

	var custom := AssetManager.instantiate_cached_glb("building_ancient_temple")
	if custom != null:
		root.add_child(custom)
	else:
		_add_static_box(pos + Vector3(0, 0.6, 0), Vector3(14, 1.2, 14), _mat_stone)
		_add_static_box(pos + Vector3(0, 3.6, -1.5), Vector3(10, 5.0, 9), _mat_plaster)
		_add_static_box(pos + Vector3(0, 7.2, -1.5), Vector3(6.5, 2.5, 6.0), _mat_gold)
		_add_static_box(pos + Vector3(0, 9.6, -1.5), Vector3(3.4, 2.4, 3.2), _mat_gold)

	_add_world_label(pos + Vector3(0, 11.8, -1.5), "Ancient Temple")

	# Interactive Temple Bell
	var bell_node := _create_interactable_node(
		pos + Vector3(0, 2.0, 4.2),
		"Ring Ancient Temple Bell",
		func():
			AudioManager.play_sfx("temple_bell", -2.0)
			GameState.complete_task("discover_temple")
			status_toast.emit("Sacred Temple Bell resonates across the village!")
	)
	var bell_mesh := MeshInstance3D.new()
	var bm := CylinderMesh.new()
	bm.top_radius = 0.2
	bm.bottom_radius = 0.45
	bm.height = 0.6
	bell_mesh.mesh = bm
	bell_mesh.material_override = _mat_gold
	bell_node.add_child(bell_mesh)

func _build_structure(pos: Vector3, size: Vector3, title: String, asset_id: String, roof_col: Color) -> void:
	var root := Node3D.new()
	root.position = pos
	add_child(root)
	LODManager.register_lod_node(root, 115.0)

	var custom := AssetManager.instantiate_cached_glb(asset_id)
	if custom != null:
		root.add_child(custom)
	else:
		_add_static_box(pos + Vector3(0, size.y * 0.5, 0), size, _mat_plaster)
		_add_static_box(pos + Vector3(0, size.y + 0.45, 0), Vector3(size.x + 1.1, 0.9, size.z + 1.1), _mat(roof_col, 0.05, 0.78))

	_add_world_label(pos + Vector3(0, size.y + 2.0, 0), title)

func _build_trees_rocks_lamps() -> void:
	# 10 Trees
	var tree_coords := [
		Vector3(-12, 0, -10), Vector3(14, 0, 14), Vector3(-18, 0, 34), Vector3(18, 0, 42),
		Vector3(-42, 0, -28), Vector3(44, 0, 22), Vector3(-48, 0, 14), Vector3(48, 0, -34),
		Vector3(-14, 0, -52), Vector3(16, 0, -50)
	]
	for t in tree_coords:
		var tree := Node3D.new()
		tree.position = t
		add_child(tree)
		LODManager.register_lod_node(tree, 95.0)

		var trunk := MeshInstance3D.new()
		var tc := CylinderMesh.new()
		tc.top_radius = 0.35
		tc.bottom_radius = 0.55
		tc.height = 3.8
		trunk.mesh = tc
		trunk.material_override = _mat_wood
		trunk.position = Vector3(0, 1.9, 0)
		tree.add_child(trunk)

		var canopy := MeshInstance3D.new()
		var cs := SphereMesh.new()
		cs.radius = 2.6
		cs.height = 4.0
		canopy.mesh = cs
		canopy.material_override = _mat_leaf
		canopy.position = Vector3(0, 4.6, 0)
		tree.add_child(canopy)

	# 5 Rocks
	var rock_coords := [
		Vector3(-11, 0.5, 16), Vector3(13, 0.5, -18), Vector3(-34, 0.6, -42),
		Vector3(36, 0.6, 44), Vector3(-52, 0.7, -8)
	]
	for r in rock_coords:
		_add_static_box(r, Vector3(2.2, 1.2, 1.8), _mat_stone, 80.0)

	# 6 Warm Lamps
	var lamp_coords := [
		Vector3(-5, 0, 20), Vector3(5, 0, 20),
		Vector3(-5, 0, -20), Vector3(5, 0, -20),
		Vector3(-18, 0, -8), Vector3(18, 0, -8)
	]
	var mat_glow := _mat(Color(1.0, 0.78, 0.32), 0.0, 0.2)
	mat_glow.emission_enabled = true
	mat_glow.emission = Color(1.0, 0.72, 0.25)
	mat_glow.emission_energy_multiplier = 2.4

	for l in lamp_coords:
		var post := Node3D.new()
		post.position = l
		add_child(post)
		LODManager.register_lod_node(post, 85.0)

		var stand := MeshInstance3D.new()
		var sc := CylinderMesh.new()
		sc.top_radius = 0.12
		sc.bottom_radius = 0.18
		sc.height = 2.6
		stand.mesh = sc
		stand.material_override = _mat_stone
		stand.position = Vector3(0, 1.3, 0)
		post.add_child(stand)

		var flame := MeshInstance3D.new()
		var fs := SphereMesh.new()
		fs.radius = 0.22
		fs.height = 0.44
		flame.mesh = fs
		flame.material_override = mat_glow
		flame.position = Vector3(0, 2.75, 0)
		post.add_child(flame)

func _build_mission_triggers() -> void:
	# Task 1: Explore Village Square trigger
	_create_zone_trigger(Vector3(0, 1, 0), 8.5, func():
		if not GameState.is_task_done("explore_village"):
			GameState.complete_task("explore_village")
			status_toast.emit("Village Square discovered! (+40 XP)")
	)

	# Task 5: Discover Ancient Temple trigger
	_create_zone_trigger(Vector3(0, 1, -38), 9.0, func():
		if not GameState.is_task_done("discover_temple"):
			GameState.complete_task("discover_temple")
			status_toast.emit("Ancient Temple discovered! (+100 XP)")
	)

	# Task 4: Collectible First Knowledge Scroll at Knowledge House
	if not GameState.is_knowledge_unlocked("aconitum_napellus"):
		_scroll_node = _create_interactable_node(
			Vector3(24, 1.3, -18),
			"Collect Knowledge Scroll (Aconitum Napellus)",
			func():
				GameState.unlock_knowledge_scroll("aconitum_napellus")
				status_toast.emit("Unlocked Aconitum Napellus in Knowledge Book!")
				if is_instance_valid(_scroll_node):
					_scroll_node.queue_free()
		)
		var scroll_mat := _mat(Color(0.45, 0.58, 1.0), 0.2, 0.2)
		scroll_mat.emission_enabled = true
		scroll_mat.emission = Color(0.35, 0.50, 1.0)
		scroll_mat.emission_energy_multiplier = 2.6

		var scroll_mesh := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.22
		cm.bottom_radius = 0.22
		cm.height = 0.9
		scroll_mesh.mesh = cm
		scroll_mesh.rotation_degrees = Vector3(0, 0, 75)
		scroll_mesh.material_override = scroll_mat
		_scroll_node.add_child(scroll_mesh)
		_add_world_label(Vector3(24, 2.7, -18), "Knowledge Scroll #01")

func _build_npcs() -> void:
	_spawn_npc(
		"npc_rishi_vedant", "Rishi Vedant", "Guide & Teacher",
		Vector3(-23, 0, -10), Color(0.88, 0.52, 0.16),
		[
			"Welcome to the Ancient Village, Aryaveer. Our kingdom's sacred botanical knowledge has been scattered.",
			"Mission 01 – The Awakening: Explore the Village Square, retrieve the Knowledge Scroll at the Knowledge House, and visit the Ancient Temple.",
			"Guard this knowledge carefully. Every plant carries history, identity, and respect."
		],
		"talk_rishi"
	)

	_spawn_npc(
		"npc_maharaj_rudrasen", "Maharaj Rudrasen", "Kingdom Ruler",
		Vector3(-10, 0, 20), Color(0.62, 0.16, 0.24),
		[
			"Aryaveer, you arrive at a crucial hour. Long ago, scholars recorded Materia Medica across these sacred halls.",
			"Assist Rishi Vedant in Zone 01 so the path to the Mystery Forest may soon open."
		]
	)

	_spawn_npc(
		"npc_chandrapal", "Chandrapal", "Village Merchant",
		Vector3(24, 0, 8), Color(0.18, 0.54, 0.44),
		[
			"Namaste warrior! My stalls are preparing supplies for your journey beyond the village.",
			"Check the Knowledge House just north of here—a glowing scroll was sighted near its entrance!"
		]
	)

	_spawn_npc(
		"npc_village_guard", "Village Guard", "Gate Protector",
		Vector3(4, 0, -64), Color(0.24, 0.34, 0.58),
		[
			"Halt! Beyond this exit gate lies Zone 02 – The Mystery Forest.",
			"Complete Mission 01 inside the Ancient Village before venturing into the forest."
		]
	)

func _spawn_npc(id: String, p_name: String, role: String, pos: Vector3, col: Color, lines: Array[String], task_id: String = "") -> void:
	var npc := NpcScript.new()
	npc.position = pos
	npc.setup_npc(id, p_name, role, col, lines, task_id)
	npc.dialogue_requested.connect(func(n, r, l, cb): dialogue_triggered.emit(n, r, l, cb))
	add_child(npc)

func _spawn_aryaveer() -> void:
	player = AryaveerScript.new()
	player.position = Vector3(0.0, 0.2, 50.0)
	add_child(player)

func _create_zone_trigger(pos: Vector3, radius: float, on_enter: Callable) -> void:
	var area := Area3D.new()
	area.position = pos
	area.collision_layer = 0
	area.collision_mask = 2
	add_child(area)

	var col := CollisionShape3D.new()
	var sph := SphereShape3D.new()
	sph.radius = radius
	col.shape = sph
	area.add_child(col)
	area.body_entered.connect(func(_b): on_enter.call())

func _create_interactable_node(pos: Vector3, prompt: String, on_interact: Callable) -> Node3D:
	var holder := _InteractableHolder.new()
	holder.position = pos
	holder.prompt_text = prompt
	holder.on_interact_cb = on_interact
	add_child(holder)

	var area := Area3D.new()
	area.collision_layer = 0
	area.collision_mask = 2
	holder.add_child(area)
	var col := CollisionShape3D.new()
	var sph := SphereShape3D.new()
	sph.radius = 3.0
	col.shape = sph
	area.add_child(col)

	area.body_entered.connect(func(b):
		if b.has_method("register_interactable"):
			b.register_interactable(holder)
	)
	area.body_exited.connect(func(b):
		if b.has_method("unregister_interactable"):
			b.unregister_interactable(holder)
	)
	return holder

func _add_static_box(pos: Vector3, size: Vector3, mat: Material, lod_dist: float = 0.0) -> void:
	var sb := StaticBody3D.new()
	sb.position = pos
	sb.collision_layer = 1
	add_child(sb)
	if lod_dist > 0.0:
		LODManager.register_lod_node(sb, lod_dist)

	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = mat
	sb.add_child(mi)

	var col := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size
	col.shape = bs
	sb.add_child(col)

func _add_world_label(pos: Vector3, text_val: String) -> void:
	var lbl := Label3D.new()
	lbl.position = pos
	lbl.text = text_val
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lbl.font_size = 34
	lbl.modulate = Color(0.95, 0.85, 0.52)
	lbl.outline_size = 6
	add_child(lbl)

func _mat(col: Color, metallic: float, roughness: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.metallic = metallic
	m.roughness = roughness
	return m

class _InteractableHolder extends Node3D:
	var prompt_text: String = "Interact"
	var on_interact_cb: Callable

	func get_prompt_text() -> String:
		return prompt_text

	func interact(_player: Node3D) -> void:
		if on_interact_cb.is_valid():
			on_interact_cb.call()
