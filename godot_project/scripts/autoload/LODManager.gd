extends Node

var _tracked: Array[Dictionary] = []
var _player_node: Node3D = null
var _check_timer: float = 0.0

func register_player(player: Node3D) -> void:
	_player_node = player

func register_lod_node(node: Node3D, max_distance: float = 90.0, pause_when_hidden: bool = false) -> void:
	_tracked.append({"node": node, "max_dist": max_distance, "pause": pause_when_hidden})

func clear_registered() -> void:
	_tracked.clear()
	_player_node = null

func _process(delta: float) -> void:
	if _player_node == null or not is_instance_valid(_player_node):
		return
	_check_timer += delta
	if _check_timer < 0.25:
		return
	_check_timer = 0.0
	force_update_now()

func force_update_now() -> void:
	if _player_node == null or not is_instance_valid(_player_node):
		return
	var p_pos := _player_node.global_position
	var scale_factor := 0.7 if QualityManager.current_preset == "low" else 1.0
	for i in range(_tracked.size() - 1, -1, -1):
		var entry: Dictionary = _tracked[i]
		var n: Node3D = entry["node"]
		if n == null or not is_instance_valid(n):
			_tracked.remove_at(i)
			continue
		var limit: float = float(entry["max_dist"]) * scale_factor
		var dist := p_pos.distance_to(n.global_position)
		var is_vis := dist <= limit
		if n.visible != is_vis:
			n.visible = is_vis
			if bool(entry["pause"]):
				n.process_mode = Node.PROCESS_MODE_INHERIT if is_vis else Node.PROCESS_MODE_DISABLED
