extends Node

var _sample_timer: float = 0.0
var _low_fps_streak: int = 0
var auto_adapt_enabled: bool = true

func _ready() -> void:
	Engine.max_fps = 60

func _process(delta: float) -> void:
	if not auto_adapt_enabled:
		return
	_sample_timer += delta
	if _sample_timer < 3.0:
		return
	_sample_timer = 0.0
	var fps := Engine.get_frames_per_second()
	if fps > 0 and fps < 26 and QualityManager.current_preset != "low":
		_low_fps_streak += 1
		if _low_fps_streak >= 2:
			QualityManager.apply_preset("low")
			_low_fps_streak = 0
	else:
		_low_fps_streak = 0
