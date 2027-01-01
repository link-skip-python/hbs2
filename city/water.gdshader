shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx, cull_disabled;

uniform float waves = 1.0;

vec2 slope(vec2 p, float t) {
	vec2 d = vec2(0.0);
	d += vec2(0.8, 0.6) * cos(dot(p, vec2(0.8, 0.6)) * 0.35 + t * 1.1) * 0.35;
	d += vec2(-0.3, 0.95) * cos(dot(p, vec2(-0.3, 0.95)) * 0.9 + t * 1.7) * 0.18;
	d += vec2(0.6, -0.8) * cos(dot(p, vec2(0.6, -0.8)) * 2.3 + t * 2.6) * 0.08;
	d += vec2(0.99, 0.1) * cos(dot(p, vec2(0.99, 0.1)) * 5.1 + t * 3.9) * 0.04;
	return d * waves;
}

void fragment() {
	vec3 w = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec2 d = slope(w.xz, TIME);
	vec3 n = normalize(vec3(-d.x, 1.0, -d.y));
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	float fres = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 4.0);
	ALBEDO = mix(vec3(0.02, 0.07, 0.08), vec3(0.05, 0.12, 0.14), fres);
	ROUGHNESS = 0.06;
	METALLIC = 0.0;
	SPECULAR = 0.6;
}
