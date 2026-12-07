extends Node3D

signal dialogue_triggered(npc_name: String, role: String, lines: Array, callback: Callable)
signal status_toast(message: String)
signal build_progress(message: String, progress: float)
signal world_build_completed

const AryaveerScript = preload("res://scripts/player/AryaveerController.gd")
const NpcScript = preload("res://scripts/npc/NpcController.gd")
const PbrLib = preload("res://scripts/materials/ProceduralPbrLibrary.gd")
const CowCartScript = preload("res://scripts/world/CowCartPatrol.gd")

var player: CharacterBody3D
var build_done: bool = false
var _scroll_node: Node3D
var _mat_stone: StandardMaterial3D
var _mat_gold: StandardMaterial3D
var _mat_wood: StandardMaterial3D
var _mat_plaster: StandardMaterial3D
var _mat_roof: StandardMaterial3D
var _mat_leaf: StandardMaterial3D
var _mat_crystal_glass: ShaderMaterial
var _mat_ground: ShaderMaterial
var _mat_road: ShaderMaterial
var _mat_water: ShaderMaterial

func _ready() -> void:
	call_deferred("_build_world_async")

func _build_world_async() -> void:
	build_progress.emit("Sculpting Ancient Village Terrain...", 0.88)
	_init_materials()
	_build_environment()
	_build_terrain_and_roads()
	await get_tree().process_frame
	if not is_inside_tree():
		return

	build_progress.emit("Building Rock Boundary Walls...", 0.90)
	await _build_rock_boundary_walls()
	if not is_inside_tree():
		return

	build_progress.emit("Placing Village Houses & Temple...", 0.92)
	await _build_landmarks_and_houses()
	if not is_inside_tree():
		return

	build_progress.emit("Planting Trees & Animated Fields...", 0.95)
	await _build_trees_rocks_lamps()
	_build_animated_yard_grass()
	await get_tree().process_frame
	if not is_inside_tree():
		return

	build_progress.emit("Placing NPCs & Village Quests...", 0.97)
	_build_mission_triggers()
	_build_npcs()
	await get_tree().process_frame
	if not is_inside_tree():
		return

	build_progress.emit("Spawning Hero Character...", 0.98)
	_spawn_aryaveer()
	await get_tree().process_frame
	if not is_inside_tree():
		return

	await _build_carts_and_cows()
	if not is_inside_tree():
		return

	build_progress.emit("Optimizing Memory & Village Ambience...", 0.995)
	AssetManager.release_template_cache()
	AudioManager.start_village_ambience()
	LODManager.force_update_now()
	await get_tree().process_frame
	if not is_inside_tree():
		return

	build_done = true
	world_build_completed.emit()

func _init_materials() -> void:
	_mat_stone = _mat(Color(0.49, 0.44, 0.37), 0.05, 0.88)
	_mat_gold = _mat(Color(0.90, 0.72, 0.30), 0.75, 0.25)
	_mat_wood = _mat(Color(0.38, 0.23, 0.14), 0.0, 0.84)
	_mat_plaster = _mat(Color(0.86, 0.78, 0.64), 0.0, 0.88)
	_mat_roof = _mat(Color(0.62, 0.26, 0.17), 0.0, 0.78)
	_mat_leaf = _mat(Color(0.18, 0.45, 0.22), 0.0, 0.82)
	_mat_crystal_glass = PbrLib.create_crystal_glass_material()
	_mat_ground = PbrLib.create_ancient_ground_material()
	_mat_road = PbrLib.create_sandstone_road_material()
	_mat_water = PbrLib.create_sacred_water_material()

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
	sun.shadow_enabled = (QualityManager.current_preset == "high")
	sun.directional_shadow_max_distance = 55.0
	add_child(sun)

	var fill := DirectionalLight3D.new()
	fill.light_color = Color(0.72, 0.82, 1.0)
	fill.light_energy = 0.40
	fill.rotation_degrees = Vector3(25.0, -140.0, 0.0)
	fill.shadow_enabled = false
	add_child(fill)

func _build_terrain_and_roads() -> void:
	# 150m x 150m Multi-Biome Ancient Village Ground ("Jameen")
	var ground := StaticBody3D.new()
	ground.collision_layer = 1
	add_child(ground)

	var g_mesh := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(150.0, 150.0)
	plane.subdivide_width = 24
	plane.subdivide_depth = 24
	g_mesh.mesh = plane
	g_mesh.material_override = _mat_ground
	g_mesh.position = Vector3(0.0, 0.0, 0.0)
	ground.add_child(g_mesh)

	var g_col := CollisionShape3D.new()
	var g_shape := BoxShape3D.new()
	g_shape.size = Vector3(150.0, 1.0, 150.0)
	g_col.shape = g_shape
	g_col.position = Vector3(0.0, -0.5, 0.0)
	ground.add_child(g_col)

	# Carved Sandstone Roads & Stepped Central Mandapa Plaza
	for road_def in [
		[Vector3(0, 0.04, 0), Vector3(17, 0.08, 17)],
		[Vector3(0, 0.03, 33), Vector3(5.8, 0.06, 52)],
		[Vector3(0, 0.03, -36), Vector3(5.8, 0.06, 58)],
		[Vector3(-22, 0.03, -6), Vector3(32, 0.06, 4.8)],
		[Vector3(24, 0.03, -6), Vector3(36, 0.06, 4.8)]
	]:
		var road := MeshInstance3D.new()
		var rm := BoxMesh.new()
		rm.size = road_def[1]
		road.mesh = rm
		road.material_override = _mat_road
		road.position = road_def[0]
		add_child(road)

	# Raised golden sandstone curb borders along main avenue
	for side in [-3.1, 3.1]:
		var curb_s := MeshInstance3D.new()
		var cm := BoxMesh.new()
		cm.size = Vector3(0.35, 0.14, 52.0)
		curb_s.mesh = cm
		curb_s.material_override = _mat_gold
		curb_s.position = Vector3(side, 0.07, 33.0)
		add_child(curb_s)

		var curb_n := MeshInstance3D.new()
		var cm2 := BoxMesh.new()
		cm2.size = Vector3(0.35, 0.14, 58.0)
		curb_n.mesh = cm2
		curb_n.material_override = _mat_gold
		curb_n.position = Vector3(side, 0.07, -36.0)
		add_child(curb_n)

	# Central Village Square Crystal Relic Pedestal (Showcases PBR Crystal Glass IOR 1.52)
	_add_static_box(Vector3(0, 0.45, 0), Vector3(2.4, 0.9, 2.4), _mat_stone)
	_add_static_box(Vector3(0, 0.98, 0), Vector3(1.8, 0.18, 1.8), _mat_gold)
	var orb_core := MeshInstance3D.new()
	var oc_m := SphereMesh.new()
	oc_m.radius = 0.28
	oc_m.height = 0.56
	orb_core.mesh = oc_m
	var orb_glow := _mat(Color(0.35, 0.52, 1.0), 0.1, 0.2)
	orb_glow.emission_enabled = true
	orb_glow.emission = Color(0.38, 0.55, 1.0)
	orb_glow.emission_energy_multiplier = 2.2
	orb_core.material_override = orb_glow
	orb_core.position = Vector3(0, 1.55, 0)
	add_child(orb_core)

	var crystal_dome := MeshInstance3D.new()
	var cd_m := SphereMesh.new()
	cd_m.radius = 0.62
	cd_m.height = 1.24
	crystal_dome.mesh = cd_m
	crystal_dome.material_override = _mat_crystal_glass
	crystal_dome.position = Vector3(0, 1.55, 0)
	add_child(crystal_dome)

	# Sacred Temple Water Pond (Kund) beside the Ancient Temple
	_add_static_box(Vector3(-17, 0.12, -43), Vector3(12.8, 0.24, 10.8), _mat_stone)
	var pond := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(11.4, 9.4)
	pm.subdivide_width = 12
	pm.subdivide_depth = 12
	pond.mesh = pm
	pond.material_override = _mat_water
	pond.position = Vector3(-17, 0.26, -43)
	add_child(pond)

	_scatter_ground_details()

func _scatter_ground_details() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 108

	# 1) 260 Grass Tufts (1 GPU MultiMesh draw call)
	var grass_mm := MultiMeshInstance3D.new()
	var mm_g := MultiMesh.new()
	mm_g.transform_format = MultiMesh.TRANSFORM_3D
	mm_g.instance_count = 260
	var g_blade := BoxMesh.new()
	g_blade.size = Vector3(0.28, 0.42, 0.28)
	mm_g.mesh = g_blade
	grass_mm.multimesh = mm_g
	grass_mm.material_override = _mat(Color(0.24, 0.52, 0.21), 0.0, 0.85)
	var g_idx := 0
	var tries := 0
	while g_idx < 260 and tries < 900:
		tries += 1
		var x := rng.randf_range(-66.0, 66.0)
		var z := rng.randf_range(-66.0, 66.0)
		if abs(x) < 4.5 or (abs(z + 6.0) < 4.0 and abs(x) < 42.0):
			continue
		var s := rng.randf_range(0.7, 1.45)
		var xf := Transform3D(Basis().rotated(Vector3.UP, rng.randf_range(0.0, TAU)).scaled(Vector3(s, s, s)), Vector3(x, 0.18 * s, z))
		mm_g.set_instance_transform(g_idx, xf)
		g_idx += 1
	mm_g.visible_instance_count = g_idx
	add_child(grass_mm)

	# 2) 85 Aconitum Napellus & Sacred Wildflowers (1 GPU MultiMesh draw call)
	var flower_mm := MultiMeshInstance3D.new()
	var mm_f := MultiMesh.new()
	mm_f.transform_format = MultiMesh.TRANSFORM_3D
	mm_f.instance_count = 85
	var f_mesh := SphereMesh.new()
	f_mesh.radius = 0.18
	f_mesh.height = 0.36
	mm_f.mesh = f_mesh
	flower_mm.multimesh = mm_f
	var f_mat := _mat(Color(0.42, 0.48, 0.96), 0.0, 0.45)
	f_mat.emission_enabled = true
	f_mat.emission = Color(0.26, 0.34, 0.88)
	f_mat.emission_energy_multiplier = 0.65
	flower_mm.material_override = f_mat
	var f_idx := 0
	tries = 0
	while f_idx < 85 and tries < 500:
		tries += 1
		var fx := rng.randf_range(-60.0, 60.0)
		var fz := rng.randf_range(-60.0, 60.0)
		if abs(fx) < 3.8:
			continue
		var fs := rng.randf_range(0.75, 1.35)
		mm_f.set_instance_transform(f_idx, Transform3D(Basis().scaled(Vector3(fs, fs * 1.3, fs)), Vector3(fx, 0.22, fz)))
		f_idx += 1
	mm_f.visible_instance_count = f_idx
	add_child(flower_mm)

	# 3) 75 Natural River Pebbles along pathways (1 GPU MultiMesh draw call)
	var peb_mm := MultiMeshInstance3D.new()
	var mm_p := MultiMesh.new()
	mm_p.transform_format = MultiMesh.TRANSFORM_3D
	mm_p.instance_count = 75
	var p_mesh := SphereMesh.new()
	p_mesh.radius = 0.22
	p_mesh.height = 0.14
	mm_p.mesh = p_mesh
	peb_mm.multimesh = mm_p
	peb_mm.material_override = _mat(Color(0.56, 0.51, 0.44), 0.0, 0.88)
	for i in range(75):
		var side_sign := -1.0 if (i % 2 == 0) else 1.0
		var px := side_sign * rng.randf_range(3.3, 4.6)
		var pz := rng.randf_range(-62.0, 56.0)
		var ps := rng.randf_range(0.6, 1.5)
		mm_p.set_instance_transform(i, Transform3D(Basis().rotated(Vector3.UP, rng.randf_range(0.0, TAU)).scaled(Vector3(ps, ps * 0.6, ps)), Vector3(px, 0.05, pz)))
	add_child(peb_mm)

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

	# 7. Grand Village Neighborhoods: 12 Large Houses using all 5 Cloudinary GLB models
	var house_defs := [
		# South Main Avenue (left & right blocks)
		{"pos": Vector3(-18, 0, 40), "rot_y": 90.0, "w": 11.8, "title": "Adobe Courtyard Home", "id": "building_house_adobe"},
		{"pos": Vector3(18, 0, 40), "rot_y": -90.0, "w": 12.2, "title": "Minka Timber House", "id": "building_house_minka"},
		{"pos": Vector3(-19, 0, 18), "rot_y": 90.0, "w": 11.6, "title": "Heritage Village Home", "id": "building_house_old"},
		{"pos": Vector3(19, 0, 18), "rot_y": -90.0, "w": 12.0, "title": "Artisan Villa", "id": "building_house_modern"},
		# West Ashram Quarter
		{"pos": Vector3(-44, 0, 10), "rot_y": 180.0, "w": 11.5, "title": "West Adobe Dwelling", "id": "building_house_adobe"},
		{"pos": Vector3(-46, 0, -22), "rot_y": 0.0, "w": 11.2, "title": "Weathered Stone Cottage", "id": "building_house_abandoned"},
		{"pos": Vector3(-26, 0, 32), "rot_y": 0.0, "w": 12.0, "title": "Minka Elder House", "id": "building_house_minka"},
		# East Market & Knowledge Quarter
		{"pos": Vector3(44, 0, 24), "rot_y": 180.0, "w": 11.6, "title": "East Manor House", "id": "building_house_old"},
		{"pos": Vector3(46, 0, -18), "rot_y": 0.0, "w": 12.0, "title": "Scholar Residence", "id": "building_house_modern"},
		{"pos": Vector3(44, 0, -38), "rot_y": -90.0, "w": 11.4, "title": "East Adobe Home", "id": "building_house_adobe"},
		# North Temple Outskirts
		{"pos": Vector3(-34, 0, -48), "rot_y": 90.0, "w": 11.2, "title": "Ancient Ruins Cottage", "id": "building_house_abandoned"},
		{"pos": Vector3(24, 0, -48), "rot_y": -90.0, "w": 12.0, "title": "Temple Keeper Minka", "id": "building_house_minka"}
	]
	for idx in range(house_defs.size()):
		var h: Dictionary = house_defs[idx]
		_build_structure(h["pos"], Vector3(h["w"], 5.6, h["w"] * 0.9), h["title"], h["id"], _mat_roof.albedo_color, h["rot_y"])
		if idx % 4 == 3:
			await get_tree().process_frame
			if not is_inside_tree():
				return

	# 8. Roadside Carved Symbol Stones (lining main village avenues)
	_build_roadside_stones()

	# 9. Eight Stone Pillars around Village Square & Temple approach
	var pillar_coords := [
		Vector3(-7, 0, -7), Vector3(7, 0, -7), Vector3(-7, 0, 7), Vector3(7, 0, 7),
		Vector3(-4, 0, -26), Vector3(4, 0, -26), Vector3(-4, 0, 26), Vector3(4, 0, 26)
	]
	for p in pillar_coords:
		_add_static_box(p + Vector3(0, 2.1, 0), Vector3(0.85, 4.2, 0.85), _mat_stone, 85.0)

func _build_roadside_stones() -> void:
	var stone_placements := [
		# Along South Avenue
		{"pos": Vector3(-4.4, 0, 44), "rot_y": 90.0},
		{"pos": Vector3(4.4, 0, 44), "rot_y": -90.0},
		{"pos": Vector3(-4.4, 0, 18), "rot_y": 90.0},
		{"pos": Vector3(4.4, 0, 18), "rot_y": -90.0},
		# Along North Temple Avenue
		{"pos": Vector3(-4.4, 0, -16), "rot_y": 90.0},
		{"pos": Vector3(4.4, 0, -16), "rot_y": -90.0},
		# Along West & East Crossroads
		{"pos": Vector3(-16, 0, -2.6), "rot_y": 180.0},
		{"pos": Vector3(16, 0, -2.6), "rot_y": 180.0}
	]

	for s in stone_placements:
		var holder := Node3D.new()
		holder.position = s["pos"]
		holder.rotation_degrees.y = s["rot_y"]
		add_child(holder)
		LODManager.register_lod_node(holder, 60.0)

		var custom := AssetManager.instantiate_cached_glb("prop_road_stone", 1.35)
		if custom != null:
			holder.add_child(custom)
		else:
			var fallback := MeshInstance3D.new()
			var bm := BoxMesh.new()
			bm.size = Vector3(0.8, 1.9, 0.45)
			fallback.mesh = bm
			fallback.material_override = _mat_stone
			fallback.position = Vector3(0, 0.95, 0)
			holder.add_child(fallback)

		var sb := StaticBody3D.new()
		sb.collision_layer = 1
		holder.add_child(sb)
		var col := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = Vector3(1.0, 2.0, 0.8)
		col.shape = bs
		col.position = Vector3(0, 1.0, 0)
		sb.add_child(col)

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

func _build_structure(pos: Vector3, size: Vector3, title: String, asset_id: String, roof_col: Color, rot_y_deg: float = 0.0) -> void:
	var root := Node3D.new()
	root.position = pos
	root.rotation_degrees.y = rot_y_deg
	add_child(root)
	LODManager.register_lod_node(root, 110.0)

	var label_height := size.y + 2.4
	var custom := AssetManager.instantiate_cached_glb(asset_id, size.x)
	if custom != null:
		custom.position = Vector3(0.0, 0.18, 0.0)
		root.add_child(custom)

		# Carved stone plinth & matching collision box so player cannot walk through GLB walls
		var bounds := AssetManager.get_cached_bounds_size(asset_id)
		label_height = maxf(bounds.y + 1.8, size.y + 2.2)
		var plinth_sb := StaticBody3D.new()
		plinth_sb.collision_layer = 1
		root.add_child(plinth_sb)

		var plinth_mi := MeshInstance3D.new()
		var p_bm := BoxMesh.new()
		p_bm.size = Vector3(bounds.x + 0.8, 0.22, bounds.z + 0.8)
		plinth_mi.mesh = p_bm
		plinth_mi.material_override = _mat_stone
		plinth_mi.position = Vector3(0.0, 0.09, 0.0)
		plinth_sb.add_child(plinth_mi)

		var col := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = Vector3(maxf(bounds.x * 0.88, 4.0), maxf(bounds.y, 4.0), maxf(bounds.z * 0.88, 4.0))
		col.shape = bs
		col.position = Vector3(0.0, bs.size.y * 0.5, 0.0)
		plinth_sb.add_child(col)
	else:
		_add_static_box(pos + Vector3(0, size.y * 0.5, 0), size, _mat_plaster)
		_add_static_box(pos + Vector3(0, size.y + 0.45, 0), Vector3(size.x + 1.1, 0.9, size.z + 1.1), _mat(roof_col, 0.05, 0.78))

	_add_world_label(pos + Vector3(0, label_height, 0), title)

func _build_trees_rocks_lamps() -> void:
	# 14 Scenic Village Trees using Aspen, Willow, and Pink Wind GLBs
	var tree_placements := [
		{"pos": Vector3(-9.5, 0, 48), "id": "prop_tree_pink_wind", "rot": 15.0, "scale": 1.05},
		{"pos": Vector3(9.5, 0, 48), "id": "prop_tree_aspen", "rot": 40.0, "scale": 1.0},
		{"pos": Vector3(-9.5, 0, 29), "id": "prop_tree_willow", "rot": -30.0, "scale": 1.0},
		{"pos": Vector3(9.5, 0, 29), "id": "prop_tree_pink_wind", "rot": 110.0, "scale": 0.96},
		{"pos": Vector3(-10.5, 0, 11), "id": "prop_tree_aspen", "rot": 75.0, "scale": 1.05},
		{"pos": Vector3(10.5, 0, 11), "id": "prop_tree_willow", "rot": 195.0, "scale": 0.95},
		{"pos": Vector3(-11.5, 0, -15), "id": "prop_tree_pink_wind", "rot": -55.0, "scale": 1.0},
		{"pos": Vector3(11.5, 0, -15), "id": "prop_tree_aspen", "rot": 130.0, "scale": 1.05},
		{"pos": Vector3(-10.5, 0, -28), "id": "prop_tree_willow", "rot": 25.0, "scale": 1.0},
		{"pos": Vector3(10.5, 0, -28), "id": "prop_tree_pink_wind", "rot": -110.0, "scale": 1.02},
		{"pos": Vector3(-28, 0, -33), "id": "prop_tree_willow", "rot": 60.0, "scale": 1.08},
		{"pos": Vector3(13, 0, -57), "id": "prop_tree_aspen", "rot": -40.0, "scale": 1.05},
		{"pos": Vector3(-42, 0, 36), "id": "prop_tree_aspen", "rot": 20.0, "scale": 1.05},
		{"pos": Vector3(44, 0, 40), "id": "prop_tree_willow", "rot": 35.0, "scale": 1.05}
	]
	for idx in range(tree_placements.size()):
		var td: Dictionary = tree_placements[idx]
		var tree := _TreeWindSway.new()
		tree.phase = float(idx) * 0.9
		tree.position = td["pos"]
		tree.rotation_degrees.y = td["rot"]
		tree.scale = Vector3.ONE * float(td["scale"])
		add_child(tree)
		LODManager.register_lod_node(tree, 64.0, true)

		var tid := str(td["id"])
		var glb_tree := AssetManager.instantiate_cached_glb(tid)
		if glb_tree != null:
			tree.add_child(glb_tree)
			if tid == "prop_tree_aspen":
				AssetManager.play_embedded_animations(glb_tree, 0.85 + 0.1 * float(idx % 4))
		else:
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

		# Lightweight trunk collision so player walks around tree trunks cleanly
		var sb := StaticBody3D.new()
		sb.collision_layer = 1
		tree.add_child(sb)
		var col := CollisionShape3D.new()
		var cyl := CylinderShape3D.new()
		cyl.radius = 0.42
		cyl.height = 3.0
		col.shape = cyl
		col.position = Vector3(0, 1.5, 0)
		sb.add_child(col)
		if idx % 4 == 3:
			await get_tree().process_frame
			if not is_inside_tree():
				return

	# 5 Rocks in clear outer meadows
	var rock_coords := [
		Vector3(-12, 0.5, 56), Vector3(12, 0.5, 56), Vector3(-56, 0.6, -42),
		Vector3(36, 0.6, 52), Vector3(-56, 0.7, -6)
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
		fs.radius = 0.16
		fs.height = 0.32
		flame.mesh = fs
		flame.material_override = mat_glow
		flame.position = Vector3(0, 2.75, 0)
		post.add_child(flame)

		# Crystal Glass Lantern Housing (IOR 1.52)
		var lantern_glass := MeshInstance3D.new()
		var lg_m := BoxMesh.new()
		lg_m.size = Vector3(0.46, 0.52, 0.46)
		lantern_glass.mesh = lg_m
		lantern_glass.material_override = _mat_crystal_glass
		lantern_glass.position = Vector3(0, 2.75, 0)
		post.add_child(lantern_glass)

func _build_animated_yard_grass() -> void:
	# 12 lush Animated Yard Grass patches placed across meadows & temple/pond banks with LOD animation culling
	var occupied_centers := [
		Vector2(0, -44), Vector2(-17, -43), Vector2(-28, -14), Vector2(30, 8), Vector2(24, -24),
		Vector2(-18, 40), Vector2(18, 40), Vector2(-19, 18), Vector2(19, 18),
		Vector2(-44, 10), Vector2(-46, -22), Vector2(-26, 32),
		Vector2(44, 24), Vector2(46, -18), Vector2(44, -38),
		Vector2(-34, -48), Vector2(24, -48)
	]
	var rng := RandomNumberGenerator.new()
	rng.seed = 404
	var placed := 0
	var tries := 0
	while placed < 12 and tries < 260:
		tries += 1
		var gx := rng.randf_range(-52.0, 52.0)
		var gz := rng.randf_range(-52.0, 52.0)
		if abs(gx) < 5.0 or (abs(gz + 6.0) < 4.5 and abs(gx) < 44.0) or (abs(gx) < 10.5 and abs(gz) < 10.5):
			continue
		var too_close := false
		var p2 := Vector2(gx, gz)
		for oc in occupied_centers:
			if p2.distance_to(oc) < 8.8:
				too_close = true
				break
		if too_close:
			continue

		var grass_node := AssetManager.instantiate_cached_glb("prop_yard_grass")
		if grass_node == null:
			break
		grass_node.position = Vector3(gx, 0.0, gz)
		grass_node.rotation_degrees.y = rng.randf_range(0.0, 360.0)
		var gs := rng.randf_range(1.15, 1.55)
		grass_node.scale = Vector3(gs, gs * rng.randf_range(0.95, 1.25), gs)
		add_child(grass_node)
		AssetManager.play_embedded_animations(grass_node, rng.randf_range(0.85, 1.20))
		LODManager.register_lod_node(grass_node, 36.0, true)
		placed += 1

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
		cm.top_radius = 0.20
		cm.bottom_radius = 0.20
		cm.height = 0.85
		scroll_mesh.mesh = cm
		scroll_mesh.rotation_degrees = Vector3(0, 0, 75)
		scroll_mesh.material_override = scroll_mat
		_scroll_node.add_child(scroll_mesh)

		# Protective Ultra-Realistic PBR Crystal Glass Case around Knowledge Scroll
		var scroll_case := MeshInstance3D.new()
		var sc_m := SphereMesh.new()
		sc_m.radius = 0.62
		sc_m.height = 1.24
		scroll_case.mesh = sc_m
		scroll_case.material_override = _mat_crystal_glass
		_scroll_node.add_child(scroll_case)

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

func _spawn_npc(id: String, p_name: String, role: String, pos: Vector3, col: Color, lines: Array, task_id: String = "") -> void:
	var npc := NpcScript.new()
	npc.position = pos
	npc.setup_npc(id, p_name, role, col, lines, task_id)
	npc.dialogue_requested.connect(func(n, r, l, cb): dialogue_triggered.emit(n, r, l, cb))
	add_child(npc)

func _spawn_aryaveer() -> void:
	player = AryaveerScript.new()
	player.position = Vector3(0.0, 0.2, 50.0)
	add_child(player)

func _build_carts_and_cows() -> void:
	build_progress.emit("Preparing Moving Cow & Hand Cart...", 0.985)
	var patrol := CowCartScript.new()
	patrol.set_player_ref(player)
	add_child(patrol)
	await get_tree().process_frame
	if not is_inside_tree():
		return

	build_progress.emit("Placing Village Carts & Grazing Cow...", 0.991)
	var parked_carts := [
		{"pos": Vector3(22, 0, 14), "rot_y": -40.0},
		{"pos": Vector3(-9, 0, 38), "rot_y": 18.0},
		{"pos": Vector3(-20, 0, -14), "rot_y": 75.0},
		{"pos": Vector3(17, 0, -18), "rot_y": -25.0}
	]
	for c in parked_carts:
		var holder := Node3D.new()
		holder.position = c["pos"]
		holder.rotation_degrees.y = c["rot_y"]
		add_child(holder)
		LODManager.register_lod_node(holder, 75.0)

		var cart := AssetManager.instantiate_cached_glb("prop_medieval_cart", 3.4)
		if cart != null:
			holder.add_child(cart)
		else:
			var fallback := MeshInstance3D.new()
			var bm := BoxMesh.new()
			bm.size = Vector3(1.8, 1.1, 2.8)
			fallback.mesh = bm
			fallback.material_override = _mat_wood
			fallback.position = Vector3(0, 0.55, 0)
			holder.add_child(fallback)

		var sb := StaticBody3D.new()
		sb.collision_layer = 1
		holder.add_child(sb)
		var col := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = Vector3(2.2, 1.4, 3.0)
		col.shape = bs
		col.position = Vector3(0, 0.7, 0)
		sb.add_child(col)

	var cow_holder := Node3D.new()
	cow_holder.position = Vector3(-32, 0, -3)
	cow_holder.rotation_degrees.y = 45.0
	add_child(cow_holder)
	LODManager.register_lod_node(cow_holder, 75.0, true)
	var grazing_cow := AssetManager.instantiate_cached_glb("npc_cow", 2.3)
	if grazing_cow != null:
		cow_holder.add_child(grazing_cow)
		AssetManager.play_embedded_animations(grazing_cow, 0.7)
	await get_tree().process_frame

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

func _build_rock_boundary_walls() -> void:
	# Four lightweight invisible collision walls so 50+ visual rock fragments cause zero physics overhead
	for col_def in [
		[Vector3(0, 3.0, 71.5), Vector3(148, 6.0, 2.5)],
		[Vector3(0, 3.0, -68.5), Vector3(148, 6.0, 2.5)],
		[Vector3(72.0, 3.0, 1.5), Vector3(2.5, 6.0, 144)],
		[Vector3(-72.0, 3.0, 1.5), Vector3(2.5, 6.0, 144)]
	]:
		var sb := StaticBody3D.new()
		sb.position = col_def[0]
		sb.collision_layer = 1
		add_child(sb)
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = col_def[1]
		cs.shape = bs
		sb.add_child(cs)

	var sample := AssetManager.instantiate_cached_glb("prop_rock_wall", 12.0)
	var has_glb := sample != null
	var base_rot := 0.0
	var step_len := 10.5
	if has_glb:
		var bounds := AssetManager.get_cached_bounds_size("prop_rock_wall")
		if bounds.z > bounds.x:
			base_rot = 90.0
		step_len = clampf(maxf(bounds.x, bounds.z) * 0.88, 9.2, 12.0)
		sample.queue_free()

	var rng := RandomNumberGenerator.new()
	rng.seed = 2026

	# South Wall (z = +71.0, full width -70 to +70)
	_spawn_wall_line(Vector3(-68.0, 0.0, 71.0), Vector3(68.0, 0.0, 71.0), step_len, base_rot, has_glb, rng)
	await get_tree().process_frame
	if not is_inside_tree():
		return
	# North Wall (z = -68.0, left & right wings connecting cleanly to Zone 02 Exit Gate)
	_spawn_wall_line(Vector3(-68.0, 0.0, -68.0), Vector3(-11.0, 0.0, -68.0), step_len, base_rot, has_glb, rng)
	_spawn_wall_line(Vector3(11.0, 0.0, -68.0), Vector3(68.0, 0.0, -68.0), step_len, base_rot, has_glb, rng)
	await get_tree().process_frame
	if not is_inside_tree():
		return
	# West Wall (x = -72.0, z from -64 to +66)
	_spawn_wall_line(Vector3(-72.0, 0.0, -64.0), Vector3(-72.0, 0.0, 66.0), step_len, base_rot + 90.0, has_glb, rng)
	await get_tree().process_frame
	if not is_inside_tree():
		return
	# East Wall (x = +72.0, z from -64 to +66)
	_spawn_wall_line(Vector3(72.0, 0.0, -64.0), Vector3(72.0, 0.0, 66.0), step_len, base_rot + 90.0, has_glb, rng)
	await get_tree().process_frame

func _spawn_wall_line(start_pos: Vector3, end_pos: Vector3, step_len: float, wall_rot_deg: float, has_glb: bool, rng: RandomNumberGenerator) -> void:
	var total_dist := start_pos.distance_to(end_pos)
	var count := maxi(2, int(ceil(total_dist / step_len)) + 1)
	for i in range(count):
		var t := float(i) / float(maxi(1, count - 1))
		var pos := start_pos.lerp(end_pos, t)

		var seg := Node3D.new()
		seg.position = pos
		var flip := 180.0 if (i % 2 == 1) else 0.0
		seg.rotation_degrees.y = wall_rot_deg + flip + rng.randf_range(-4.0, 4.0)
		var sc := rng.randf_range(0.95, 1.08)
		seg.scale = Vector3(sc, rng.randf_range(0.92, 1.15), sc)
		add_child(seg)
		LODManager.register_lod_node(seg, 72.0)

		if has_glb:
			var model := AssetManager.instantiate_cached_glb("prop_rock_wall", 10.5)
			if model != null:
				seg.add_child(model)
		else:
			var fallback := MeshInstance3D.new()
			var bm := BoxMesh.new()
			bm.size = Vector3(step_len + 0.5, 4.4, 2.2)
			fallback.mesh = bm
			fallback.material_override = _mat_stone
			fallback.position = Vector3(0.0, 2.2, 0.0)
			seg.add_child(fallback)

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

class _TreeWindSway extends Node3D:
	var phase: float = 0.0
	var _t: float = 0.0

	func _process(delta: float) -> void:
		_t += delta
		rotation.z = sin(_t * 1.35 + phase) * 0.016
		rotation.x = cos(_t * 1.05 + phase) * 0.012
