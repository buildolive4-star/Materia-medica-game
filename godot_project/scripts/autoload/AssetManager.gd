extends Node

const LOCAL_MANIFEST_PATH := "res://manifest/zone_01_manifest.json"
const CACHE_DIR := "user://assets_cache"
const CACHE_INDEX_PATH := "user://assets_cache/index.json"

signal manifest_ready(asset_count: int)
signal asset_downloaded(asset_id: String, local_path: String)
signal all_downloads_finished(ready_count: int, total_remote: int)

var _manifest: Dictionary = {}
var _cache_index: Dictionary = {}
var _pending_queue: Array = []
var _downloading: bool = false
var _remote_total: int = 0
var _remote_ready: int = 0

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

func sync_cloudinary_assets() -> void:
	_pending_queue.clear()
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
		if FileAccess.file_exists(local_path) and int(_cache_index.get(asset_id, 0)) == ver:
			_remote_ready += 1
			asset_downloaded.emit(asset_id, local_path)
		else:
			_pending_queue.append(item)

	if _pending_queue.is_empty():
		all_downloads_finished.emit(_remote_ready, _remote_total)
	elif not _downloading:
		_process_next_download()

func _process_next_download() -> void:
	if _pending_queue.is_empty():
		_downloading = false
		_save_cache_index()
		all_downloads_finished.emit(_remote_ready, _remote_total)
		return

	_downloading = true
	var item: Dictionary = _pending_queue.pop_front()
	var asset_id := str(item.get("id", ""))
	var ver := int(item.get("version", 1))
	var url := str(item.get("url", "")).strip_edges()
	var local_path := "%s/%s_v%d.glb" % [CACHE_DIR, asset_id, ver]

	var req := HTTPRequest.new()
	add_child(req)
	req.download_file = local_path
	req.request_completed.connect(func(result: int, code: int, _h: PackedStringArray, _b: PackedByteArray):
		req.queue_free()
		if result == HTTPRequest.RESULT_SUCCESS and code >= 200 and code < 300 and FileAccess.file_exists(local_path):
			_cache_index[asset_id] = ver
			_remote_ready += 1
			asset_downloaded.emit(asset_id, local_path)
		else:
			push_warning("AssetManager: Failed to download %s (code %d)" % [asset_id, code])
		_process_next_download()
	)
	req.request(url)

func instantiate_cached_glb(asset_id: String) -> Node3D:
	if not _cache_index.has(asset_id):
		return null
	var ver := int(_cache_index[asset_id])
	var local_path := "%s/%s_v%d.glb" % [CACHE_DIR, asset_id, ver]
	if not FileAccess.file_exists(local_path):
		return null

	var gltf := GLTFDocument.new()
	var state := GLTFState.new()
	var err := gltf.append_from_file(local_path, state)
	if err != OK:
		push_warning("AssetManager: GLTF parse error for %s" % asset_id)
		return null
	var scene := gltf.generate_scene(state)
	return scene as Node3D
