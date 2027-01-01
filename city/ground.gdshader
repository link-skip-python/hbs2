shader_type spatial;
render_mode diffuse_burley;

uniform sampler2D grass_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D grass_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D sand_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D sand_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D woods_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D woods_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;

varying vec3 blend;

void vertex() {
	blend = COLOR.rgb;
}

float noise(vec2 p) {
	return sin(p.x * 0.11 + sin(p.y * 0.07)) * 0.5 + sin(p.y * 0.13 + p.x * 0.05) * 0.5;
}

void fragment() {
	vec2 g = UV / 3.0;
	vec2 s = UV / 4.0;
	vec2 w = UV / 3.5;
	float n = noise(UV) * 0.25;
	float sand = clamp(blend.r + n * blend.r, 0.0, 1.0);
	float woods = clamp(blend.g + n, 0.0, 1.0) * (1.0 - sand);
	vec3 a = texture(grass_albedo, g).rgb * vec3(0.55, 0.82, 0.42);
	a = mix(a, texture(woods_albedo, w).rgb, woods);
	a = mix(a, texture(sand_albedo, s).rgb, sand);
	vec3 nm = texture(grass_normal, g).rgb;
	nm = mix(nm, texture(woods_normal, w).rgb, woods);
	nm = mix(nm, texture(sand_normal, s).rgb, sand);
	ALBEDO = a * mix(0.85, 1.05, noise(UV * 3.1) * 0.5 + 0.5);
	NORMAL_MAP = nm;
	ROUGHNESS = mix(0.95, 0.8, sand);
}
