shader_type canvas_item;

uniform sampler2D screen : hint_screen_texture, filter_linear_mipmap;
uniform int count = 0;
uniform vec4 drops[24];
uniform float aspect = 1.78;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(41.3, 289.1))) * 43758.5);
}

float noise(vec2 x) {
	vec2 i = floor(x);
	vec2 f = fract(x);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

float blob(vec2 q, float r, float soft) {
	float d = length(q) / max(r, 1e-5);
	return smoothstep(1.0 + soft, 1.0 - soft, d) * sqrt(max(0.0, 1.0 - min(d, 1.0) * min(d, 1.0)) * 0.7 + 0.3);
}

vec3 field(vec2 p) {
	float thick = 0.0;
	float dry = 0.0;
	float trail = 0.0;
	for (int i = 0; i < count; i++) {
		vec4 d = drops[i];
		vec2 q = p - vec2(d.x * aspect, d.y);
		float reach = d.z * 7.0 + 0.25;
		if (dot(q, q) > reach * reach) {
			continue;
		}
		float own = hash(vec2(float(i) * 3.1 + floor(d.x * 91.0), d.y * 7.0));
		float there = smoothstep(0.0, 0.04, d.w) * (1.0 - smoothstep(8.0, 13.0, d.w));
		float t = 0.0;

		vec2 away = vec2(cos(own * 40.0), sin(own * 40.0));
		float g = d.z * 0.75;
		vec2 w = q - away * d.z * 1.2;
		for (int k = 0; k < 9; k++) {
			vec2 id = floor(w / g) + vec2(float(k % 3) - 1.0, float(k / 3) - 1.0);
			float h = hash(id + own * 17.0);
			vec2 at = (id + 0.15 + 0.7 * vec2(hash(id * 1.3 + 4.0), hash(id * 2.1 + own))) * g;
			float far = length(at) / (d.z * 3.2);
			if (h < 0.85 * exp(-far * far * 1.6)) {
				float r = g * mix(0.06, 0.32, pow(hash(id + 9.0 + own), 3.0));
				t = max(t, blob(w - at, r, 0.6) * 0.45);
			}
		}

		float big = smoothstep(0.006, 0.012, d.z);
		float run = big * (0.015 + 0.22 * own * own) * (1.0 - exp(-d.w * (0.10 + 0.35 * own)));
		float wave = (noise(vec2(q.y * 22.0, own * 40.0)) - 0.5) * 0.012 * smoothstep(0.0, 0.04, q.y);
		vec2 head = vec2(wave, run);
		float lump = 0.85 + 0.3 * noise(q * 70.0 + own * 50.0);
		float size = d.z * mix(1.0, 0.75, smoothstep(0.0, 0.2, run));
		vec2 hq = (q - head) / lump;
		hq.y *= hq.y < 0.0 ? mix(1.0, 0.55, smoothstep(0.0, 0.05, run)) : 1.0;
		float drop_ = big * blob(hq, size, 0.3);

		float along = clamp(q.y, 0.0, run);
		float side = abs(q.x - (noise(vec2(along * 22.0, own * 40.0)) - 0.5) * 0.012 * smoothstep(0.0, 0.04, along));
		float share = run > 0.0 ? along / run : 0.0;
		float wide_ = size * mix(0.10, 0.42, share) * (0.75 + 0.5 * noise(vec2(along * 60.0, own * 9.0)));
		float tr = big * smoothstep(-0.004, 0.0, q.y) * step(q.y, run) * smoothstep(wide_, wide_ * 0.3, side) * (0.10 + 0.10 * noise(vec2(along * 140.0, own)));
		t = max(t, max(drop_, tr));
		t *= there;
		if (t > thick) {
			thick = t;
			dry = smoothstep(2.5, 9.0, d.w);
			trail = tr > drop_ ? 1.0 : 0.0;
		}
	}
	return vec3(thick, dry, trail);
}

void fragment() {
	vec2 p = vec2(UV.x * aspect, UV.y);
	vec3 f = field(p);
	float h = f.x;
	if (h < 0.01) {
		discard;
	}
	vec2 e = vec2(0.0016, 0.0);
	vec2 n = vec2(field(p + e.xy).x - field(p - e.xy).x, field(p + e.yx).x - field(p - e.yx).x) / 0.0032;

	vec2 bent = SCREEN_UV - n * 0.012 * vec2(1.0 / aspect, 1.0);
	vec3 behind = textureLod(screen, bent, 1.5 + 2.0 * h).rgb;

	vec3 absorb = mix(vec3(0.35, 4.2, 4.8), vec3(1.4, 4.0, 4.6), f.y);
	float depth = h * mix(0.55, 1.2, f.y);
	vec3 color = behind * exp(-absorb * depth) * 1.25;
	color += vec3(0.16, 0.008, 0.006) * h * (1.0 - f.y);

	vec3 nn = normalize(vec3(-n * 0.05, 1.0));
	float shine = pow(max(0.0, dot(nn, normalize(vec3(-0.35, -0.55, 0.76)))), 60.0) * (1.0 - f.y) * smoothstep(0.15, 0.5, h);
	color += vec3(0.8, 0.7, 0.68) * shine * 0.45;
	float edge = smoothstep(0.01, 0.12, h);
	COLOR = vec4(color, edge * mix(1.0, 0.8, f.y));
}
