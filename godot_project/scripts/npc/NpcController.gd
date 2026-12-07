extends Node3D

signal dialogue_requested(npc_name: String, role: String, lines: Array[String], callback: Callable)

var npc_id: String = ""
var npc_name: String = "Villager"
var npc_role: String = "Guide"
var robe_color: Color = Color(0.85, 0.55, 0.2)
var dialogue_lines: Array[String] = []
var mission_task_on_talk: String = ""

var _visual_anchor: Node3D
var _label: Label3D

func setup_npc(
	p_id: String,
	p_name: String,
	p_role: String,
	p_color: Color,
	p_lines: Array[String],
	p_task_id: String = ""
) -> void:
	npc_id = p_id
	npc_name = p_name
	npc_role = p_role
	robe_color = p_color
	dialogue_lines = p_lines
	mission_task_on_talk = p_task_id

func _ready() -> void:
	_build_visual()
	_build_interaction_area()
	LODManager.register_lod_node(self, 95.0)

func _build_visual() -> void:
	_visual_anchor = Node3D.new()
	_visual_anchor.name = "VisualAnchor"
	add_child(_visual_anchor)

	var custom_glb := AssetManager.instantiate_cached_glb(npc_id)
	if custom_glb != null:
		_visual_anchor.add_child(custom_glb)
	else:
		var mat_robe := StandardMaterial3D.new()
		mat_robe.albedo_color = robe_color
		mat_robe.roughness = 0.85

		var mat_skin := StandardMaterial3D.new()
		mat_skin.albedo_color = Color(0.75, 0.56, 0.42)

		var body := MeshInstance3D.new()
		var cyl := CylinderMesh.new()
		cyl.top_radius = 0.24
		cyl.bottom_radius = 0.38
		cyl.height = 1.35
		body.mesh = cyl
		body.material_override = mat_robe
		body.position = Vector3(0.0, 0.68, 0.0)
		_visual_anchor.add_child(body)

		var head := MeshInstance3D.new()
		var sph := SphereMesh.new()
		sph.radius = 0.21
		sph.height = 0.42
		head.mesh = sph
		head.material_override = mat_skin
		head.position = Vector3(0.0, 1.56, 0.0)
		_visual_anchor.add_child(head)

	_label = Label3D.new()
	_label.text = "%s\n[%s]" % [npc_name, npc_role]
	_label.position = Vector3(0.0, 2.25, 0.0)
	_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_label.font_size = 28
	_label.modulate = Color(0.96, 0.87, 0.56)
	_label.outline_size = 6
	add_child(_label)

func _build_interaction_area() -> void:
	var area := Area3D.new()
	area.collision_layer = 0
	area.collision_mask = 2
	add_child(area)

	var col := CollisionShape3D.new()
	var sph := SphereShape3D.new()
	sph.radius = 3.2
	col.shape = sph
	area.add_child(col)

	area.body_entered.connect(func(body: Node3D):
		if body.has_method("register_interactable"):
			if npc_id == "npc_rishi_vedant":
				GameState.complete_task("find_rishi")
			body.register_interactable(self)
	)
	area.body_exited.connect(func(body: Node3D):
		if body.has_method("unregister_interactable"):
			body.unregister_interactable(self)
	)

func get_prompt_text() -> String:
	return "Talk to %s" % npc_name

func interact(player: Node3D) -> void:
	var dir := player.global_position - global_position
	dir.y = 0.0
	if dir.length() > 0.1:
		look_at(global_position + dir.normalized(), Vector3.UP)
	AudioManager.play_sfx("dialogue", -8.0)

	var on_done := func():
		if npc_id == "npc_rishi_vedant":
			GameState.start_mission_01()
		if not mission_task_on_talk.is_empty():
			GameState.complete_task(mission_task_on_talk)

	dialogue_requested.emit(npc_name, npc_role, dialogue_lines, on_done)
