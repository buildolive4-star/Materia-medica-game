extends Node

signal quality_changed(preset_name: String)

var current_preset: String = "medium"

func apply_preset(preset_name: String) -> void:
	var vp := get_viewport()
	if vp == null:
		return
	var normalized := preset_name.to_lower()
	current_preset = normalized
	# Keep scaling_3d_scale at 1.0 and power-of-two shadow atlas for GL Compatibility Android stability
	vp.scaling_3d_scale = 1.0
	match normalized:
		"low":
			vp.msaa_3d = Viewport.MSAA_DISABLED
			RenderingServer.directional_shadow_atlas_set_size(512, false)
		"high":
			vp.msaa_3d = Viewport.MSAA_2X
			RenderingServer.directional_shadow_atlas_set_size(2048, true)
		_:
			current_preset = "medium"
			vp.msaa_3d = Viewport.MSAA_DISABLED
			RenderingServer.directional_shadow_atlas_set_size(1024, false)
	quality_changed.emit(current_preset)
