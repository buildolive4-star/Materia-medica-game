extends Node

signal quality_changed(preset_name: String)

var current_preset: String = "medium"

func apply_preset(preset_name: String) -> void:
	var vp := get_viewport()
	if vp == null:
		return
	var normalized := preset_name.to_lower()
	current_preset = normalized
	match normalized:
		"low":
			vp.scaling_3d_scale = 0.72
			vp.msaa_3d = Viewport.MSAA_DISABLED
			RenderingServer.directional_shadow_atlas_set_size(1024, false)
		"high":
			vp.scaling_3d_scale = 1.0
			vp.msaa_3d = Viewport.MSAA_2X
			RenderingServer.directional_shadow_atlas_set_size(2048, true)
		_:
			current_preset = "medium"
			vp.scaling_3d_scale = 0.85
			vp.msaa_3d = Viewport.MSAA_DISABLED
			RenderingServer.directional_shadow_atlas_set_size(1536, false)
	quality_changed.emit(current_preset)
