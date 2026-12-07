extends Node

const LOCAL_MANIFEST_PATH := "res://manifest/zone_01_manifest.json"
const CACHE_DIR := "user://assets_cache"
const CACHE_INDEX_PATH := "user://assets_cache/index.json"
const MAX_CONCURRENT_DOWNLOADS := 4
const MAX_MOBILE_TEX_DIM := 384

signal manifest_ready(asset_count: int)
signal download_progress(ready_count: int, total_remote: int, asset_id: String)
signal asset_downloaded(asset_id: String, local_path: String)
signal all_downloads_finished(ready_count: int, total_remote: int)

var _manifest: Dictionary = {}
var _cache_index: Dictionary = {}
var _parsed_templates: Dictionary = {}
var _template_sizes: Dictionary = {}
var _pending_queue: Array = []
var _active_downloads: int = 0
var _remote_total: int = 0
var _remote_ready: int = 0
var _sync_session_id: int = 0

func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(CACHE_DIR)
	_load_cache_index()
	_load_local_manifest()

func _load_cache_index() -> void:
	if not FileAccess.file_exists(CACHE_INDEX_PATH):
		return
	var f := FileAccess.open(CACHE_INDEX_PATH, FileAccess.READ)
	if f == null:
		return
	var parsed = JSON.parse_string(f.get_as_text())
	f.close()
	if typeof(parsed) == TYPE_DICTIONARY:
		_cache_index = parsed

func _save_cache_index() -> void:
	var f := FileAccess.open(CACHE_INDEX_PATH, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(_cache_index))
		f.close()

func _load_local_manifest() -> void:
	if not FileAccess.file_exists(LOCAL_MANIFEST_PATH):
		return
	var f := FileAccess.open(LOCAL_MANIFEST_PATH, FileAccess.READ)
	if f == null:
		return
	var parsed = JSON.parse_string(f.get_as_text())
	f.close()
	if typeof(parsed) == TYPE_DICTIONARY:
		_manifest = parsed
		manifest_ready.emit(get_asset_entries().size())

func get_asset_entries() -> Array:
	var raw = _manifest.get("assets", [])
	return raw if typeof(raw) == TYPE_ARRAY else []

func _get_manifest_entry(asset_id: String) -> Dictionary:
	for item in get_asset_entries():
		if typeof(item) == TYPE_DICTIONARY and str(item.get("id", "")) == asset_id:
			return item
	return {}

func _is_valid_glb_file(path: String) -> bool:
	if not FileAccess.file_exists(path):
		return false
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return false
	var sz := f.get_length()
	if sz < 128:
		f.close()
		return false
	var hdr := f.get_buffer(4)
	f.close()
	# GLB magic bytes: "glTF" (0x67, 0x6C, 0x54, 0x46)
	return hdr.size() == 4 and hdr[0] == 0x67 and hdr[1] == 0x6C and hdr[2] == 0x54 and hdr[3] == 0x46

func sync_cloudinary_assets() -> void:
	_sync_session_id += 1
	var my_session := _sync_session_id
	_pending_queue.clear()
	_active_downloads = 0
	_remote_total = 0
	_remote_ready = 0

	for item in get_asset_entries():
		if typeof(item) != TYPE_DICTIONARY:
			continue
		var url := str(item.get("url", "")).strip_edges()
		if url.is_empty():
			continue
		_remote_total += 1
		var asset_id := str(item.get("id", ""))
		var ver := int(item.get("version", 1))
		var local_path := "%s/%s_v%d.glb" % [CACHE_DIR, asset_id, ver]
		if int(_cache_index.get(asset_id, 0)) == ver and _is_valid_glb_file(local_path):
			_remote_ready += 1
			asset_downloaded.emit(asset_id, local_path)
			download_progress.emit(_remote_ready, _remote_total, asset_id)
		else:
			if FileAccess.file_exists(local_path) and not _is_valid_glb_file(local_path):
				DirAccess.remove_absolute(local_path)
			_pending_queue.append(item)

	if _pending_queue.is_empty():
		all_downloads_finished.emit(_remote_ready, _remote_total)
		return

	var workers := mini(MAX_CONCURRENT_DOWNLOADS, _pending_queue.size())
	for _i in range(workers):
		_start_next_download(my_session)

func _start_next_download(session_id: int) -> void:
	if session_id != _sync_session_id:
		return
	if _pending_queue.is_empty():
		if _active_downloads == 0:
			_save_cache_index()
			all_downloads_finished.emit(_remote_ready, _remote_total)
		return

	var item: Dictionary = _pending_queue.pop_front()
	var asset_id := str(item.get("id", ""))
	var ver := int(item.get("version", 1))
	var url := str(item.get("url", "")).strip_edges()
	var local_path := "%s/%s_v%d.glb" % [CACHE_DIR, asset_id, ver]

	_active_downloads += 1
	var req := HTTPRequest.new()
	req.use_threads = false
	req.timeout = 18.0
	add_child(req)
	req.download_file = local_path
	req.request_completed.connect(func(result: int, code: int, _h: PackedStringArray, _b: PackedByteArray):
		req.queue_free()
		if session_id != _sync_session_id:
			return
		_active_downloads = maxi(0, _active_downloads - 1)
		if result == HTTPRequest.RESULT_SUCCESS and code >= 200 and code < 300 and _is_valid_glb_file(local_path):
			_cache_index[asset_id] = ver
			_save_cache_index()
			_remote_ready += 1
			asset_downloaded.emit(asset_id, local_path)
		else:
			if FileAccess.file_exists(local_path):
				DirAccess.remove_absolute(local_path)
			push_warning("AssetManager: Failed download %s (res=%d, code=%d)" % [asset_id, result, code])
		download_progress.emit(_remote_ready, _remote_total, asset_id)
		_start_next_download(session_id)
	)
	var err := req.request(url)
	if err != OK:
		req.queue_free()
		_active_downloads = maxi(0, _active_downloads - 1)
		download_progress.emit(_remote_ready, _remote_total, asset_id)
		_start_next_download(session_id)

## Returns cached GLB IDs that haven't been parsed into in-memory templates yet
func get_cached_pending_parse_ids() -> Array[String]:
	var ids: Array[String] = []
	for item in get_asset_entries():
		if typeof(item) != TYPE_DICTIONARY:
			continue
		var asset_id := str(item.get("id", ""))
		if asset_id.is_empty() or _parsed_templates.has(asset_id):
			continue
		if _cache_index.has(asset_id):
			var ver := int(_cache_index[asset_id])
			var local_path := "%s/%s_v%d.glb" % [CACHE_DIR, asset_id, ver]
			if _is_valid_glb_file(local_path):
				ids.append(asset_id)
	return ids

## Parses a single GLB cleanly into the template cache (called 1-per-frame on loading screen)
func prepare_template(asset_id: String, target_width_m: float = 0.0) -> bool:
	if _parsed_templates.has(asset_id) and is_instance_valid(_parsed_templates[asset_id]):
		return true
	if not _cache_index.has(asset_id):
		return false
	var ver := int(_cache_index[asset_id])
	var local_path := "%s/%s_v%d.glb" % [CACHE_DIR, asset_id, ver]
	if not _is_valid_glb_file(local_path):
		return false

	var gltf := GLTFDocument.new()
	var state := GLTFState.new()
	var err := gltf.append_from_file(local_path, state)
	if err != OK:
		push_warning("AssetManager: GLTF parse error for %s" % asset_id)
		return false
	var scene := gltf.generate_scene(state) as Node3D
	if scene == null:
		return false

	var entry := _get_manifest_entry(asset_id)
	var desired_w := target_width_m if target_width_m > 0.0 else float(entry.get("target_width_m", 0.0))
	var desired_h := float(entry.get("target_height_m", 0.0))
	var wrapper := _normalize_and_optimize_template(scene, desired_w, desired_h, asset_id)
	_parsed_templates[asset_id] = wrapper
	return true

## Returns lightweight duplicate from parsed in-memory template for zero-lag reuse
func instantiate_cached_glb(asset_id: String, target_width_m: float = 0.0) -> Node3D:
	if _parsed_templates.has(asset_id):
		var cached: Node3D = _parsed_templates[asset_id]
		if is_instance_valid(cached):
			return cached.duplicate() as Node3D
	if prepare_template(asset_id, target_width_m):
		var cached_new: Node3D = _parsed_templates[asset_id]
		if is_instance_valid(cached_new):
			return cached_new.duplicate() as Node3D
	return null

func get_cached_bounds_size(asset_id: String) -> Vector3:
	return _template_sizes.get(asset_id, Vector3(11.0, 5.5, 10.0))

func _normalize_and_optimize_template(scene: Node3D, desired_width: float, desired_height: float, asset_id: String) -> Node3D:
	var wrapper := Node3D.new()
	wrapper.name = asset_id
	wrapper.add_child(scene)

	var meshes: Array[MeshInstance3D] = []
	_collect_meshes(scene, meshes)

	var combined_aabb := AABB()
	var has_bounds := false
	var skip_shadows := asset_id in ["prop_road_stone", "prop_rock_wall", "prop_yard_grass", "prop_tree_aspen", "prop_tree_willow", "prop_tree_pink_wind"]
	var resized_tex_ids: Dictionary = {}

	for mi in meshes:
		if mi.mesh == null:
			continue
		_optimize_mesh_textures(mi, resized_tex_ids)
		var aabb_local := mi.mesh.get_aabb()
		if skip_shadows or aabb_local.size.length() < 1.2:
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var world_xf := _relative_transform(mi, wrapper)
		var transformed := _transform_aabb(aabb_local, world_xf)
		if not has_bounds:
			combined_aabb = transformed
			has_bounds = true
		else:
			combined_aabb = combined_aabb.merge(transformed)

	if has_bounds:
		var scale_factor := 1.0
		if desired_height > 0.0 and combined_aabb.size.y > 0.01:
			scale_factor = desired_height / combined_aabb.size.y
		elif desired_width > 0.0:
			var max_horiz := maxf(combined_aabb.size.x, combined_aabb.size.z)
			if max_horiz > 0.01:
				scale_factor = desired_width / max_horiz
		scene.scale = Vector3.ONE * scale_factor

		var scaled_min_y := combined_aabb.position.y * scale_factor
		var center_x := (combined_aabb.position.x + combined_aabb.size.x * 0.5) * scale_factor
		var center_z := (combined_aabb.position.z + combined_aabb.size.z * 0.5) * scale_factor
		scene.position = Vector3(-center_x, -scaled_min_y, -center_z)
		_template_sizes[asset_id] = combined_aabb.size * scale_factor

	return wrapper

func _optimize_mesh_textures(mi: MeshInstance3D, seen: Dictionary) -> void:
	if mi.mesh == null:
		return
	for s_idx in range(mi.mesh.get_surface_count()):
		var mat := mi.get_active_material(s_idx)
		if not (mat is BaseMaterial3D):
			continue
		var bm := mat as BaseMaterial3D
		for tex_prop in [
			BaseMaterial3D.TEXTURE_ALBEDO,
			BaseMaterial3D.TEXTURE_NORMAL,
			BaseMaterial3D.TEXTURE_ROUGHNESS,
			BaseMaterial3D.TEXTURE_METALLIC
		]:
			var tex := bm.get_texture(tex_prop)
			if not (tex is ImageTexture):
				continue
			var itex := tex as ImageTexture
			var rid_key := itex.get_instance_id()
			if seen.has(rid_key):
				continue
			seen[rid_key] = true
			var img := itex.get_image()
			if img == null or img.is_empty() or img.is_compressed():
				continue
			var w := img.get_width()
			var h := img.get_height()
			if w > MAX_MOBILE_TEX_DIM or h > MAX_MOBILE_TEX_DIM:
				var scale_down := float(MAX_MOBILE_TEX_DIM) / float(maxi(w, h))
				var nw := maxi(64, int(round(float(w) * scale_down)))
				var nh := maxi(64, int(round(float(h) * scale_down)))
				img.resize(nw, nh, Image.INTERPOLATE_BILINEAR)
				itex.update(img)

func play_embedded_animations(root_node: Node, speed_scale: float = 1.0) -> Array[AnimationPlayer]:
	var players: Array[AnimationPlayer] = []
	_find_animation_players(root_node, players)
	for ap in players:
		var anim_list := ap.get_animation_list()
		if anim_list.is_empty():
			continue
		var anim_name := anim_list[0]
		for candidate in anim_list:
			var low := str(candidate).to_lower()
			if low != "reset" and not ("t-pose" in low) and not ("tpose" in low):
				anim_name = candidate
				break
		var anim := ap.get_animation(anim_name)
		if anim != null:
			anim.loop_mode = Animation.LOOP_LINEAR
		ap.speed_scale = speed_scale
		ap.play(anim_name)
	return players

func find_animation_players(node: Node) -> Array[AnimationPlayer]:
	var players: Array[AnimationPlayer] = []
	_find_animation_players(node, players)
	return players

func _find_animation_players(node: Node, out: Array[AnimationPlayer]) -> void:
	if node is AnimationPlayer:
		out.append(node)
	for child in node.get_children():
		_find_animation_players(child, out)

func _collect_meshes(node: Node, out: Array[MeshInstance3D]) -> void:
	if node is MeshInstance3D:
		out.append(node)
	for child in node.get_children():
		_collect_meshes(child, out)

func _relative_transform(node: Node3D, ancestor: Node3D) -> Transform3D:
	var xf := Transform3D.IDENTITY
	var cur: Node = node
	while cur != null and cur != ancestor:
		if cur is Node3D:
			xf = (cur as Node3D).transform * xf
		cur = cur.get_parent()
	return xf

func _transform_aabb(aabb: AABB, xf: Transform3D) -> AABB:
	var p := aabb.position
	var s := aabb.size
	var corners := [
		p, p + Vector3(s.x, 0, 0), p + Vector3(0, s.y, 0), p + Vector3(0, 0, s.z),
		p + Vector3(s.x, s.y, 0), p + Vector3(s.x, 0, s.z), p + Vector3(0, s.y, s.z), p + s
	]
	var res := AABB(xf * corners[0], Vector3.ZERO)
	for i in range(1, corners.size()):
		res = res.expand(xf * corners[i])
	return res
