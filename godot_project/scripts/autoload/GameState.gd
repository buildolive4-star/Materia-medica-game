extends Node

signal state_updated
signal mission_task_completed(task_id: String, xp_gained: int)
signal mission_01_finished(total_xp: int)
signal knowledge_unlocked(card_id: String)

var save_data: Dictionary = {}

const KNOWLEDGE_DB := {
	"aconitum_napellus": {
		"id": "aconitum_napellus",
		"full_name": "Aconitum napellus L.",
		"common_names": "Monkshood, Wolfsbane, Aconite",
		"plant_family": "Ranunculaceae (Buttercup Family)",
		"botanical_identity": "Perennial herbaceous plant with deeply lobed leaves and tall racemes of hooded violet-blue flowers.",
		"natural_source": "Temperate highland meadows and alpine regions across Europe and parts of Asia.",
		"historical_background": "Recorded in classical European and Asian botanical herbals and historical materia medica texts. Noted for potent alkaloids such as aconitine; raw plant material is poisonous.",
		"educational_note": "Presented strictly for botanical and historical education, not as medical evidence or treatment advice."
	}
}

const MISSION_TASKS := [
	{"id": "explore_village", "label": "Explore the Ancient Village Square", "xp": 40},
	{"id": "find_rishi", "label": "Locate Rishi Vedant at his Ashram", "xp": 50},
	{"id": "talk_rishi", "label": "Speak with Rishi Vedant", "xp": 60},
	{"id": "collect_scroll", "label": "Collect the First Knowledge Scroll", "xp": 100},
	{"id": "discover_temple", "label": "Discover the Ancient Temple", "xp": 100}
]

func _ready() -> void:
	save_data = SaveManager.load_data()
	QualityManager.apply_preset(str(save_data.get("quality_preset", "medium")))
	AudioManager.set_enabled(bool(save_data.get("audio_enabled", true)))

func start_mission_01() -> void:
	if not bool(save_data.get("mission_01_started", false)):
		save_data["mission_01_started"] = true
		_persist()

func complete_task(task_id: String) -> void:
	var tasks: Dictionary = save_data.get("tasks", {})
	if bool(tasks.get(task_id, false)):
		return
	tasks[task_id] = true
	save_data["tasks"] = tasks

	var xp_gain := 50
	for t in MISSION_TASKS:
		if t["id"] == task_id:
			xp_gain = int(t["xp"])
			break

	add_xp(xp_gain)
	mission_task_completed.emit(task_id, xp_gain)

	if _all_mission_01_tasks_done() and not bool(save_data.get("mission_01_completed", false)):
		save_data["mission_01_completed"] = true
		add_xp(100)
		AudioManager.play_sfx("mission_complete", -4.0)
		mission_01_finished.emit(int(save_data.get("xp", 0)))

	_persist()

func unlock_knowledge_scroll(card_id: String) -> void:
	var unlocked: Array = save_data.get("unlocked_knowledge", [])
	if not unlocked.has(card_id):
		unlocked.append(card_id)
		save_data["unlocked_knowledge"] = unlocked
		add_inventory_item("Scroll: Aconitum Napellus")
		AudioManager.play_sfx("scroll_collect", -4.0)
		knowledge_unlocked.emit(card_id)
	complete_task("collect_scroll")

func add_inventory_item(item_name: String) -> void:
	var inv: Array = save_data.get("inventory", [])
	if not inv.has(item_name):
		inv.append(item_name)
		save_data["inventory"] = inv
		_persist()

func add_xp(amount: int) -> void:
	var current_xp := int(save_data.get("xp", 0)) + amount
	save_data["xp"] = current_xp
	save_data["level"] = 1 + int(current_xp / 250)
	state_updated.emit()

func _all_mission_01_tasks_done() -> bool:
	var tasks: Dictionary = save_data.get("tasks", {})
	for t in MISSION_TASKS:
		if not bool(tasks.get(t["id"], false)):
			return false
	return true

func is_task_done(task_id: String) -> bool:
	var tasks: Dictionary = save_data.get("tasks", {})
	return bool(tasks.get(task_id, false))

func is_knowledge_unlocked(card_id: String) -> bool:
	var unlocked: Array = save_data.get("unlocked_knowledge", [])
	return unlocked.has(card_id)

func reset_progress() -> void:
	save_data = SaveManager.default_data()
	_persist()

func _persist() -> void:
	SaveManager.save_data(save_data)
	FirebaseManager.sync_save_to_firestore(save_data)
	state_updated.emit()
