shader_type spatial;
render_mode cull_disabled;

uniform vec4 items[40];
uniform int item_count = 0;
uniform vec4 muscles[16];
uniform int muscle_count = 0;
uniform float scale = 1.0;
uniform float fat = 0.008;
uniform float blood = 0.5;

varying float depth;

float hash2(vec2 p) {
	p = fract(p * vec2(0.1031, 0.1030));
	p += dot(p, p.yx + 33.33);
	return fract((p.x + p.y) * p.x);
}

float noise(vec2 x) {
	vec2 i = floor(x);
	vec2 f = fract(x);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash2(i), hash2(i + vec2(1, 0)), f.x), mix(hash2(i + vec2(0, 1)), hash2(i + vec2(1, 1)), f.x), f.y);
}

float fbm(vec2 x) {
	return noise(x) * 0.5 + noise(x * 2.03 + 7.1) * 0.3 + noise(x * 4.1 + 3.3) * 0.2;
}

vec3 cells(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	float d1 = 8.0;
	float d2 = 8.0;
	float id = 0.0;
	for (int y = -1; y <= 1; y++) {
		for (int x = -1; x <= 1; x++) {
			vec2 g = vec2(float(x), float(y));
			vec2 o = vec2(hash2(i + g), hash2(i + g + 17.3)) * 0.8 + 0.1;
			float d = length(g + o - f);
			if (d < d1) {
				d2 = d1;
				d1 = d;
				id = hash2(i + g + 3.7);
			} else if (d < d2) {
				d2 = d;
			}
		}
	}
	return vec3(d1, d2 - d1, id);
}

void vertex() {
	depth = UV2.x;
}

const vec3 MUSCLE = vec3(0.50, 0.060, 0.048);
const vec3 FAT = vec3(0.78, 0.60, 0.26);
const vec3 FASCIA = vec3(0.78, 0.70, 0.66);
const vec3 IVORY = vec3(0.80, 0.72, 0.56);
const vec3 CLOT = vec3(0.18, 0.009, 0.007);

void fragment() {
	vec2 w = UV;
	vec2 p = w / scale;
	vec3 color = MUSCLE;
	float rough = 0.32;
	float wet = 0.0;
	float sss = 0.25;
	float h = 0.0;
	float jag = (fbm(w * 260.0) - 0.5) * 0.0012;
	float d = depth + jag;
	if (d < 0.0016) {
		color = mix(vec3(0.62, 0.38, 0.30), vec3(0.82, 0.60, 0.54), smoothstep(0.0002, 0.0007, d));
		rough = 0.5;
		h = 0.7;
		sss = 0.5;
	} else if (d < fat + 0.0016) {
		vec3 c = cells(w * 280.0 + vec2(fbm(w * 90.0), fbm(w * 90.0 + 3.0)) * 0.6);
		color = FAT * mix(0.9, 1.1, c.z) * mix(0.92, 1.06, fbm(w * 700.0));
		color = mix(color, vec3(0.80, 0.50, 0.36), (1.0 - smoothstep(0.015, 0.05, c.y)) * 0.45);
		color = mix(color, vec3(0.35, 0.03, 0.02), step(0.985, hash2(floor(w * 2400.0))) * 0.8);
		rough = 0.12;
		h = 0.55 + 0.35 * smoothstep(0.0, 0.3, c.y);
		sss = 0.7;
	} else if (d < fat + 0.0026) {
		color = FASCIA;
		rough = 0.18;
		h = 0.35;
	} else {

		float d1 = 9.0;
		float d2 = 9.0;
		float shade = 1.0;
		vec2 warp = (vec2(fbm(p * 60.0), fbm(p * 60.0 + 5.2)) - 0.5) * 0.010;
		for (int i = 0; i < muscle_count; i++) {
			float m = distance(p + warp, muscles[i].xy);
			if (m < d1) {
				d2 = d1;
				d1 = m;
				shade = muscles[i].z;
			} else if (m < d2) {
				d2 = m;
			}
		}
		float edge = (d2 - d1) * scale;
		vec3 bundles = cells(w * 330.0 + vec2(shade * 13.0));
		vec3 fine = cells(w * 1100.0 + vec2(shade * 7.0));
		float marble = fbm(w * vec2(420.0, 160.0) + shade * 9.0);
		color = MUSCLE * shade * mix(0.85, 1.12, bundles.z) * mix(0.85, 1.12, marble);
		color = mix(color, vec3(0.62, 0.24, 0.20), (1.0 - smoothstep(0.015, 0.05, bundles.y)) * 0.22);
		h = 0.15 + 0.55 * smoothstep(0.0, 0.006, edge) * (0.8 + 0.2 * shade) + 0.12 * smoothstep(0.0, 0.12, bundles.y) + 0.05 * fine.y;
		float sheath = 1.0 - smoothstep(0.0005, 0.0011, edge);
		color = mix(color, FASCIA, sheath * 0.9);

		float between = (1.0 - smoothstep(0.001, 0.004, edge)) * smoothstep(0.55, 0.75, fbm(w * 140.0 + shade));
		color = mix(color, FAT, between);
		rough = mix(0.30, 0.2, sheath);
		sss = 0.35;
		wet = 0.15 * smoothstep(0.5, 0.8, fbm(w * 90.0));
	}

	for (int i = 0; i < item_count; i++) {
		vec4 it = items[i];
		int kind = int(it.w + 0.5);
		vec2 q = p - it.xy;
		float r = it.z;
		if (kind == 2 || kind == 6) {
			q *= vec2(0.65, 1.7);
		}
		if (kind == 12) {
			q *= vec2(0.82, 1.15);
		}
		float l = length(q);
		float t = l / r;
		float ragged = 1.0 + (noise(normalize(q + 1e-6) * 3.0 + it.xy * 300.0) - 0.5) * 0.10;
		if (t > ragged) {
			continue;
		}
		float lm = l * scale;
		if (kind == 4) {
			float shell = 0.36;
			if (t > 0.94) {
				color = vec3(0.70, 0.42, 0.36);
				h = 0.9;
			} else if (t > 1.0 - shell) {
				color = IVORY * (0.92 + 0.08 * sin(lm * 9000.0 + fbm(w * 800.0) * 3.0));
				h = 1.0;
			} else {
				vec3 c = cells(w * 900.0);
				color = mix(vec3(0.42, 0.10, 0.06), vec3(0.75, 0.52, 0.25), smoothstep(0.3, 0.7, fbm(w * 350.0)));
				color = mix(color, IVORY * 0.85, (1.0 - smoothstep(0.04, 0.10, c.y)) * 0.6);
				wet = 0.3;
				h = 0.55 + 0.2 * c.y;
			}
			rough = 0.38;
			sss = 0.1;
		} else if (kind == 1) {
			if (t > 0.58) {
				color = mix(vec3(0.84, 0.62, 0.55), vec3(0.72, 0.46, 0.40), smoothstep(0.85, 1.0, t));
				rough = 0.2;
				h = 0.9;
			} else {
				color = CLOT * (0.8 + 0.6 * fbm(w * 600.0));
				rough = 0.05;
				wet = 1.0;
				h = 0.0;
			}
		} else if (kind == 2) {
			if (t > 0.80) {
				color = vec3(0.42, 0.24, 0.34);
				h = 0.5;
			} else {
				color = vec3(0.09, 0.006, 0.016) * (0.8 + 0.5 * fbm(w * 500.0));
				h = 0.1;
				wet = 1.0;
				rough = 0.05;
			}
		} else if (kind == 3) {
			vec3 c = cells(q * scale * (2.6 / max(r * scale, 1e-4)) + it.xy * 100.0);
			color = mix(vec3(0.90, 0.84, 0.66), vec3(0.80, 0.72, 0.52), smoothstep(0.35, 0.15, c.x));
			color = mix(color, vec3(0.72, 0.52, 0.42), (1.0 - smoothstep(0.03, 0.09, c.y)) * 0.6);
			color = mix(color, vec3(0.86, 0.80, 0.70), smoothstep(0.85, 0.95, t));
			h = 0.75 + 0.2 * smoothstep(0.35, 0.0, c.x);
			rough = 0.25;
			sss = 0.4;
		} else if (kind == 13) {
			color = vec3(0.88, 0.85, 0.80) * (0.92 + 0.08 * noise(vec2(lm * 9000.0, 0.0)));
			rough = 0.15;
		} else if (kind == 5) {
			float back = smoothstep(-0.55, -0.75, q.y / r);
			if (t > 0.70) {
				color = mix(vec3(0.80, 0.82, 0.84), vec3(0.45, 0.12, 0.10), back);
				rough = 0.2;
				h = 1.0;
			} else if (t > 0.60) {
				color = vec3(0.80, 0.45, 0.45);
			} else {
				color = vec3(0.006, 0.002, 0.002);
				rough = 0.6;
				h = -1.0;
			}
		} else if (kind == 6) {
			float a = atan(q.y, q.x);
			float fold = 0.30 + 0.12 * cos(a * 5.0 + 0.6);
			if (t > 0.62) {
				color = MUSCLE * 1.2;
			} else if (t > fold) {
				color = vec3(0.86, 0.58, 0.54);
			} else {
				color = vec3(0.35, 0.10, 0.08);
				h = -0.3;
			}
		} else if (kind == 7) {
			vec2 c = q / r;
			if (t > 0.86) {
				color = FAT;
			} else if (t > 0.76) {
				color = vec3(0.86, 0.82, 0.76);
			} else {
				color = vec3(0.92, 0.86, 0.78);
				vec2 a = abs(c);
				float grey = max(step(a.x, 0.38) * step(a.y, 0.10), step(abs(a.x - 0.24), 0.10) * step(a.y, 0.42));
				color = mix(color, vec3(0.62, 0.48, 0.46), grey);
				color = mix(color, vec3(0.3, 0.05, 0.05), step(length(c), 0.04));
			}
			rough = 0.3;
		} else if (kind == 8) {
			if (t > 0.90) {
				color = IVORY;
			} else {
				vec3 c = cells(w * 700.0);
				color = mix(vec3(0.45, 0.12, 0.08), IVORY * 0.9, (1.0 - smoothstep(0.05, 0.14, c.y)));
				wet = 0.3;
			}
			rough = 0.4;
		} else if (kind == 9) {
			color = vec3(0.40, 0.10, 0.08) * (0.8 + 0.4 * hash2(floor(w * 3000.0)));
			rough = 0.25;
		} else if (kind == 10) {
			if (t > 0.78) {
				color = vec3(0.80, 0.52, 0.44);
				h = 0.8;
			} else if (t > 0.55) {
				color = vec3(0.70, 0.36, 0.32) * (0.85 + 0.3 * noise(w * 3000.0));
			} else {
				color = mix(vec3(0.38, 0.30, 0.12), vec3(0.25, 0.14, 0.06), fbm(w * 400.0 + it.xy * 50.0));
				rough = 0.1;
				h = 0.1;
			}
		} else if (kind == 11) {
			if (t > 0.9) {
				color = vec3(0.70, 0.50, 0.45);
			} else if (t > 0.65) {
				color = vec3(0.32, 0.06, 0.05);
			} else if (t > 0.30) {
				float a = atan(q.y, q.x);
				color = mix(vec3(0.42, 0.10, 0.09), vec3(0.55, 0.20, 0.18), step(0.5, fract(a * 4.0)));
			} else {
				color = FAT;
			}
		} else if (kind == 12) {
			vec3 c = cells(w * 160.0);
			color = mix(vec3(0.62, 0.30, 0.26), FAT, smoothstep(0.45, 0.7, fbm(w * 70.0)));
			color = mix(color, vec3(0.45, 0.12, 0.10), (1.0 - smoothstep(0.02, 0.06, c.y)) * 0.5);
			h = 0.2;
			color = mix(color, vec3(0.30, 0.02, 0.02), step(0.97, hash2(floor(w * 1500.0))));
			rough = 0.2;
		}
		break;
	}

	float low = 1.0 - smoothstep(0.1, 0.45, h);
	float film = clamp(blood * (smoothstep(0.35, 0.8, fbm(w * 55.0)) * 0.7 + low * 0.8), 0.0, 1.0);
	color = mix(color, CLOT * mix(1.2, 2.2, fbm(w * 300.0)), film * 0.75);
	rough = mix(rough, 0.04, max(film, wet * 0.6));
	h = mix(h, 0.25, film * 0.5);

	vec3 dpx = dFdx(VERTEX);
	vec3 dpy = dFdy(VERTEX);
	float hx = dFdx(h);
	float hy = dFdy(h);
	vec3 r1 = cross(dpy, NORMAL);
	vec3 r2 = cross(NORMAL, dpx);
	float det = dot(dpx, r1);
	vec3 grad = sign(det) * (hx * r1 + hy * r2);
	NORMAL = normalize(abs(det) * NORMAL - grad * 0.0025 / max(scale, 0.2));
	AO = 0.55 + 0.45 * clamp(h + 0.3, 0.0, 1.0);
	ALBEDO = color;
	ROUGHNESS = rough;
	SPECULAR = 0.5;
	SSS_STRENGTH = sss;
	if (!FRONT_FACING) {
		ALBEDO = vec3(0.06, 0.004, 0.003);
	}
}
