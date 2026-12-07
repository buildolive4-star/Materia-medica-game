extends RefCounted
class_name ProceduralPbrLibrary

## Creates an ultra-realistic, mobile-safe PBR Crystal Glass ShaderMaterial
## Parameters tuned to optical crown glass: IOR 1.52, Metallic 0.0, Roughness 0.02-0.08
static func create_crystal_glass_material(
	tint: Color = Color(0.88, 0.96, 0.98, 1.0),
	roughness_min: float = 0.02,
	roughness_max: float = 0.075,
	ior: float = 1.52
) -> ShaderMaterial:
	var shader := Shader.new()
	shader.code = """
shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, specular_schlick_ggx;

uniform vec4 glass_tint : source_color = vec4(0.88, 0.96, 0.98, 1.0);
uniform vec4 edge_dispersion : source_color = vec4(0.75, 0.90, 1.0, 1.0);
uniform float ior = 1.52;
uniform float roughness_min = 0.02;
uniform float roughness_max = 0.075;
uniform float imperfection_strength = 0.018;

varying vec3 v_world_pos;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float noise2(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = hash21(i);
	float b = hash21(i + vec2(1.0, 0.0));
	float c = hash21(i + vec2(0.0, 1.0));
	float d = hash21(i + vec2(1.0, 1.0));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

void vertex() {
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	// Microscopic manufactured glass surface variation
	float micro_a = noise2(v_world_pos.xz * 18.0 + v_world_pos.y * 9.0);
	float micro_b = noise2(v_world_pos.xy * 37.0 - v_world_pos.z * 14.0);
	float micro = mix(micro_a, micro_b, 0.5);

	vec3 n_perturbed = normalize(NORMAL + vec3(
		(micro_a - 0.5) * imperfection_strength,
		(micro_b - 0.5) * imperfection_strength,
		0.0
	));
	NORMAL = n_perturbed;

	// Physically accurate Schlick Fresnel from IOR (1.52 -> F0 ~ 0.0426)
	float f0 = pow((ior - 1.0) / (ior + 1.0), 2.0);
	float ndotv = clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0);
	float fresnel = f0 + (1.0 - f0) * pow(1.0 - ndotv, 5.0);

	// Analytical sky + golden sun reflection for crisp optical highlights on mobile GLES3
	vec3 world_ref = reflect(-normalize(VIEW), normalize(NORMAL));
	float sky_grad = clamp(world_ref.y * 0.5 + 0.5, 0.0, 1.0);
	vec3 env_ref = mix(vec3(0.46, 0.42, 0.36), vec3(0.72, 0.88, 1.0), sky_grad);
	vec3 sun_dir = normalize(vec3(0.45, 0.72, 0.40));
	float sun_glint = pow(max(dot(world_ref, sun_dir), 0.0), 96.0) * 1.8;

	// Subtle edge dispersion & optical absorption
	vec3 base_glass = mix(glass_tint.rgb, edge_dispersion.rgb, fresnel * 0.65);
	ALBEDO = mix(base_glass * 0.25, env_ref, clamp(fresnel * 1.15, 0.08, 0.92));
	EMISSION = env_ref * fresnel * 0.38 + vec3(1.0, 0.96, 0.88) * sun_glint;

	METALLIC = 0.0;
	SPECULAR = 1.0;
	ROUGHNESS = mix(roughness_min, roughness_max, micro);
	CLEARCOAT = 1.0;
	CLEARCOAT_ROUGHNESS = 0.02;

	// Crystal-clear center transmission, reflective thick grazing edges
	ALPHA = clamp(0.11 + fresnel * 0.78 + sun_glint * 0.25, 0.10, 0.94);
}
"""
	var mat := ShaderMaterial.new()
	mat.shader = shader
	mat.set_shader_parameter("glass_tint", tint)
	mat.set_shader_parameter("ior", ior)
	mat.set_shader_parameter("roughness_min", roughness_min)
	mat.set_shader_parameter("roughness_max", roughness_max)
	return mat

## Creates a rich multi-biome Ancient Village terrain ShaderMaterial (lush grass, warm earth paths, moss & micro-normals)
static func create_ancient_ground_material() -> ShaderMaterial:
	var shader := Shader.new()
	shader.code = """
shader_type spatial;
render_mode specular_schlick_ggx;

varying vec3 v_world_pos;

float hash21(vec2 p) {
	p = fract(p * vec2(234.34, 435.345));
	p += dot(p, p + 34.23);
	return fract(p.x * p.y);
}

float noise2(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(
		mix(hash21(i), hash21(i + vec2(1.0, 0.0)), f.x),
		mix(hash21(i + vec2(0.0, 1.0)), hash21(i + vec2(1.0, 1.0)), f.x),
		f.y
	);
}

float fbm(vec2 p) {
	float v = 0.0;
	float a = 0.5;
	for (int k = 0; k < 4; k++) {
		v += a * noise2(p);
		p *= 2.07;
		a *= 0.5;
	}
	return v;
}

void vertex() {
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 wp = v_world_pos.xz;
	float macro = fbm(wp * 0.045);
	float mid = fbm(wp * 0.22 + vec2(12.4, 7.1));
	float micro = noise2(wp * 2.8);

	// Color palette: lush meadow green, vibrant sunlit grass, warm ancient earth, mossy shade
	vec3 grass_deep = vec3(0.15, 0.34, 0.14);
	vec3 grass_sun = vec3(0.32, 0.50, 0.20);
	vec3 earth_warm = vec3(0.48, 0.36, 0.22);
	vec3 moss_rich = vec3(0.20, 0.42, 0.22);

	vec3 grass_col = mix(grass_deep, grass_sun, smoothstep(0.30, 0.72, macro));
	grass_col = mix(grass_col, moss_rich, smoothstep(0.45, 0.85, mid) * 0.45);

	// Blend warm soil trails around village pathways & plaza edges
	float trail_mask = smoothstep(0.58, 0.78, macro * 0.7 + mid * 0.35);
	vec3 ground_col = mix(grass_col, earth_warm, trail_mask * 0.72);

	// Subtle pebble & blade contrast
	ground_col *= (0.86 + micro * 0.26);

	// Micro-normal relief for sunlit soil & turf texture
	float nx = (noise2(wp * 2.8 + vec2(0.15, 0.0)) - micro) * 0.45;
	float nz = (noise2(wp * 2.8 + vec2(0.0, 0.15)) - micro) * 0.45;
	NORMAL = normalize(NORMAL + vec3(nx, 0.0, nz));

	ALBEDO = ground_col;
	METALLIC = 0.0;
	ROUGHNESS = mix(0.78, 0.95, trail_mask * 0.5 + micro * 0.4);
	SPECULAR = 0.28;
}
"""
	var mat := ShaderMaterial.new()
	mat.shader = shader
	return mat

## Creates a carved sandstone cobblestone ShaderMaterial for roads & plazas
static func create_sandstone_road_material() -> ShaderMaterial:
	var shader := Shader.new()
	shader.code = """
shader_type spatial;
render_mode specular_schlick_ggx;

varying vec3 v_world_pos;

float hash21(vec2 p) {
	p = fract(p * vec2(127.1, 311.7));
	p += dot(p, p + 19.19);
	return fract(p.x * p.y);
}

void vertex() {
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 uv_tile = v_world_pos.xz * 0.72;
	float row = floor(uv_tile.y);
	uv_tile.x += mod(row, 2.0) * 0.5;

	vec2 cell = floor(uv_tile);
	vec2 f = fract(uv_tile);

	float rnd = hash21(cell);
	float seam_x = smoothstep(0.0, 0.07, f.x) * smoothstep(1.0, 0.93, f.x);
	float seam_y = smoothstep(0.0, 0.07, f.y) * smoothstep(1.0, 0.93, f.y);
	float tile_mask = seam_x * seam_y;

	vec3 stone_a = vec3(0.64, 0.54, 0.40);
	vec3 stone_b = vec3(0.52, 0.43, 0.31);
	vec3 mortar = vec3(0.27, 0.23, 0.17);

	vec3 stone_col = mix(stone_b, stone_a, rnd);
	ALBEDO = mix(mortar, stone_col, tile_mask);
	ROUGHNESS = mix(0.95, 0.68 + rnd * 0.18, tile_mask);
	METALLIC = 0.0;
	SPECULAR = 0.35;
}
"""
	var mat := ShaderMaterial.new()
	mat.shader = shader
	return mat

## Creates shimmering sacred pond water material
static func create_sacred_water_material() -> ShaderMaterial:
	var shader := Shader.new()
	shader.code = """
shader_type spatial;
render_mode blend_mix, specular_schlick_ggx;

varying vec3 v_world_pos;

void vertex() {
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	VERTEX.y += sin(v_world_pos.x * 2.2 + TIME * 2.0) * 0.025 + cos(v_world_pos.z * 2.5 + TIME * 1.6) * 0.025;
}

void fragment() {
	vec2 wp = v_world_pos.xz;
	float r1 = sin(wp.x * 3.5 + TIME * 2.2) * cos(wp.y * 3.5 - TIME * 1.8);
	float r2 = sin((wp.x + wp.y) * 5.0 - TIME * 2.6);
	float wave = (r1 + r2) * 0.5;

	NORMAL = normalize(NORMAL + vec3(wave * 0.09, 0.0, (r1 - r2) * 0.09));
	float ndotv = clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0);
	float fresnel = 0.03 + 0.97 * pow(1.0 - ndotv, 4.0);

	vec3 deep_teal = vec3(0.06, 0.28, 0.32);
	vec3 sky_teal = vec3(0.38, 0.72, 0.82);
	ALBEDO = mix(deep_teal, sky_teal, fresnel * 0.8);
	ROUGHNESS = 0.06;
	METALLIC = 0.05;
	SPECULAR = 0.95;
	ALPHA = clamp(0.72 + fresnel * 0.25, 0.70, 0.95);
}
"""
	var mat := ShaderMaterial.new()
	mat.shader = shader
	return mat
