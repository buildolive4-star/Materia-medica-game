extends Node

const CONFIG_PATH := "res://config/firebase_config.json"

signal auth_state_changed(signed_in: bool, message: String)
signal cloud_sync_finished(success: bool, message: String)

var project_id: String = ""
var web_api_key: String = ""
var remote_manifest_url: String = ""

var id_token: String = ""
var user_id: String = ""
var user_email: String = ""
var is_configured: bool = false

func _ready() -> void:
	_load_config()

func _load_config() -> void:
	if not FileAccess.file_exists(CONFIG_PATH):
		return
	var f := FileAccess.open(CONFIG_PATH, FileAccess.READ)
	if f == null:
		return
	var parsed = JSON.parse_string(f.get_as_text())
	f.close()
	if typeof(parsed) == TYPE_DICTIONARY:
		project_id = str(parsed.get("project_id", "")).strip_edges()
		web_api_key = str(parsed.get("web_api_key", "")).strip_edges()
		remote_manifest_url = str(parsed.get("remote_manifest_url", "")).strip_edges()
		is_configured = not project_id.is_empty() and not web_api_key.is_empty()

func is_signed_in() -> bool:
	return not id_token.is_empty() and not user_id.is_empty()

func sign_up_email(email: String, password: String) -> void:
	if not is_configured:
		auth_state_changed.emit(false, "Firebase config empty - running in local save mode.")
		return
	var url := "https://identitytoolkit.googleapis.com/v1/accounts:signUp?key=%s" % web_api_key
	_perform_auth_request(url, email, password)

func sign_in_email(email: String, password: String) -> void:
	if not is_configured:
		auth_state_changed.emit(false, "Firebase config empty - running in local save mode.")
		return
	var url := "https://identitytoolkit.googleapis.com/v1/accounts:signInWithPassword?key=%s" % web_api_key
	_perform_auth_request(url, email, password)

func sign_out() -> void:
	id_token = ""
	user_id = ""
	user_email = ""
	auth_state_changed.emit(false, "Signed out")

func _perform_auth_request(url: String, email: String, password: String) -> void:
	var req := HTTPRequest.new()
	add_child(req)
	var body := JSON.stringify({
		"email": email.strip_edges(),
		"password": password,
		"returnSecureToken": true
	})
	var headers := ["Content-Type: application/json"]
	req.request_completed.connect(func(result: int, code: int, _resp_headers: PackedStringArray, resp_body: PackedByteArray):
		req.queue_free()
		if result != HTTPRequest.RESULT_SUCCESS or code < 200 or code >= 300:
			var err_text := resp_body.get_string_from_utf8()
			auth_state_changed.emit(false, "Auth failed (%d): %s" % [code, err_text])
			return
		var parsed = JSON.parse_string(resp_body.get_string_from_utf8())
		if typeof(parsed) == TYPE_DICTIONARY:
			id_token = str(parsed.get("idToken", ""))
			user_id = str(parsed.get("localId", ""))
			user_email = str(parsed.get("email", email))
			auth_state_changed.emit(true, "Signed in as %s" % user_email)
		else:
			auth_state_changed.emit(false, "Invalid Firebase Auth response")
	)
	req.request(url, headers, HTTPClient.METHOD_POST, body)

func sync_save_to_firestore(save_payload: Dictionary) -> void:
	if not is_configured or not is_signed_in():
		cloud_sync_finished.emit(false, "Offline mode: saved locally only")
		return

	var url := "https://firestore.googleapis.com/v1/projects/%s/databases/(default)/documents/players/%s" % [project_id, user_id]
	var doc_body := {
		"fields": {
			"playerName": {"stringValue": str(save_payload.get("player_name", "Aryaveer"))},
			"level": {"integerValue": str(int(save_payload.get("level", 1)))},
			"xp": {"integerValue": str(int(save_payload.get("xp", 0)))},
			"currentZone": {"stringValue": str(save_payload.get("current_zone", "ZONE_01_VILLAGE"))},
			"mission01Completed": {"booleanValue": bool(save_payload.get("mission_01_completed", false))},
			"saveJson": {"stringValue": JSON.stringify(save_payload)},
			"updatedAt": {"integerValue": str(int(Time.get_unix_time_from_system()))}
		}
	}

	var req := HTTPRequest.new()
	add_child(req)
	var headers := [
		"Content-Type: application/json",
		"Authorization: Bearer %s" % id_token
	]
	req.request_completed.connect(func(result: int, code: int, _h: PackedStringArray, resp_body: PackedByteArray):
		req.queue_free()
		if result == HTTPRequest.RESULT_SUCCESS and code >= 200 and code < 300:
			cloud_sync_finished.emit(true, "Synced progress to Firebase Firestore")
		else:
			cloud_sync_finished.emit(false, "Firestore sync error (%d): %s" % [code, resp_body.get_string_from_utf8()])
	)
	req.request(url, headers, HTTPClient.METHOD_PATCH, JSON.stringify(doc_body))

func fetch_save_from_firestore(on_loaded: Callable) -> void:
	if not is_configured or not is_signed_in():
		cloud_sync_finished.emit(false, "Sign in to load cloud save")
		return

	var url := "https://firestore.googleapis.com/v1/projects/%s/databases/(default)/documents/players/%s" % [project_id, user_id]
	var req := HTTPRequest.new()
	add_child(req)
	var headers := ["Authorization: Bearer %s" % id_token]
	req.request_completed.connect(func(result: int, code: int, _h: PackedStringArray, resp_body: PackedByteArray):
		req.queue_free()
		if result != HTTPRequest.RESULT_SUCCESS or code < 200 or code >= 300:
			cloud_sync_finished.emit(false, "No cloud profile found yet (%d)" % code)
			return
		var parsed = JSON.parse_string(resp_body.get_string_from_utf8())
		if typeof(parsed) == TYPE_DICTIONARY and parsed.has("fields"):
			var fields: Dictionary = parsed["fields"]
			if fields.has("saveJson"):
				var raw_json := str(fields["saveJson"].get("stringValue", ""))
				var decoded = JSON.parse_string(raw_json)
				if typeof(decoded) == TYPE_DICTIONARY:
					on_loaded.call(decoded)
					cloud_sync_finished.emit(true, "Loaded progress from Firebase")
					return
		cloud_sync_finished.emit(false, "Cloud profile empty")
	)
	req.request(url, headers, HTTPClient.METHOD_GET)
