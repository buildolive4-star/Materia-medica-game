extends Node

const SAVE_PATH := "user://materia_medica_save.json"
const TEMP_PATH := "user://materia_medica_save.tmp"
const BACKUP_PATH := "user://materia_medica_save.bak"

signal save_completed(success: bool)
signal load_completed(data: Dictionary)

func default_data() -> Dictionary:
	return {
		"version": 1,
		"player_name": "Aryaveer",
		"level": 1,
		"xp": 0,
		"health": 100,
		"max_health": 100,
		"current_zone": "ZONE_01_VILLAGE",
		"mission_01_started": false,
		"mission_01_completed": false,
		"tasks": {
			"explore_village": false,
			"find_rishi": false,
			"talk_rishi": false,
			"collect_scroll": false,
			"discover_temple": false
		},
		"unlocked_knowledge": [],
		"inventory": [],
		"quality_preset": "medium",
		"audio_enabled": true,
		"updated_at": 0
	}

func save_data(payload: Dictionary) -> bool:
	var data_to_write := payload.duplicate(true)
	data_to_write["updated_at"] = int(Time.get_unix_time_from_system())
	var json_body := JSON.stringify(data_to_write)
	var envelope := {
		"checksum": json_body.sha256_text(),
		"payload": data_to_write
	}
	var encoded := JSON.stringify(envelope)

	var file := FileAccess.open(TEMP_PATH, FileAccess.WRITE)
	if file == null:
		push_warning("SaveManager: Failed to open temp save file")
		save_completed.emit(false)
		return false

	file.store_string(encoded)
	file.flush()
	file.close()

	var user_dir := DirAccess.open("user://")
	if user_dir == null:
		save_completed.emit(false)
		return false

	if FileAccess.file_exists(SAVE_PATH):
		user_dir.copy(SAVE_PATH, BACKUP_PATH)
		user_dir.remove(SAVE_PATH)

	var rename_err := user_dir.rename(TEMP_PATH, SAVE_PATH)
	var ok := rename_err == OK
	save_completed.emit(ok)
	return ok

func load_data() -> Dictionary:
	var primary := _try_read_verified(SAVE_PATH)
	if not primary.is_empty():
		load_completed.emit(primary)
		return primary

	var backup := _try_read_verified(BACKUP_PATH)
	if not backup.is_empty():
		push_warning("SaveManager: Recovered save from backup")
		load_completed.emit(backup)
		return backup

	var fresh := default_data()
	load_completed.emit(fresh)
	return fresh

func _try_read_verified(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return {}
	var raw := file.get_as_text()
	file.close()

	var parsed = JSON.parse_string(raw)
	if typeof(parsed) != TYPE_DICTIONARY:
		return {}
	if not parsed.has("checksum") or not parsed.has("payload"):
		return {}

	var payload: Dictionary = parsed["payload"]
	var expected_checksum: String = str(parsed["checksum"])
	var actual_checksum := JSON.stringify(payload).sha256_text()
	if expected_checksum != actual_checksum:
		push_warning("SaveManager: Checksum mismatch in %s" % path)
		return {}
	return payload
