shader_type spatial;
render_mode diffuse_burley;

global uniform vec3 sky_now;
uniform sampler2DArray walls_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2DArray walls_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2DArray walls_arm : filter_linear_mipmap_anisotropic, repeat_enable;
uniform float wall_metres[16];

varying vec4 data;
varying vec4 look;
varying vec2 wall;
varying vec3 w_normal;
varying vec3 w_tangent;
varying float is_roof;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

void vertex() {
	data = CUSTOM0;
	look = CUSTOM1;
	wall = UV2;
	w_normal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	w_tangent = normalize((MODEL_MATRIX * vec4(TANGENT, 0.0)).xyz);
	is_roof = step(0.7, w_normal.y);
}

vec3 room(vec3 p, vec3 d, vec3 size, float r, bool shop) {
	vec3 t;
	t.x = d.x > 0.0 ? (size.x - p.x) / max(d.x, 1e-4) : p.x / max(-d.x, 1e-4);
	t.y = d.y > 0.0 ? (size.y - p.y) / max(d.y, 1e-4) : p.y / max(-d.y, 1e-4);
	t.z = size.z / max(d.z, 1e-4);
	float hit = min(t.z, min(t.x, t.y));
	vec3 h = p + d * hit;
	vec3 paint = mix(vec3(0.78, 0.74, 0.66), vec3(0.62, 0.68, 0.72), hash(vec2(r, 3.1)));
	paint = mix(paint, vec3(0.55, 0.45, 0.38), step(0.8, hash(vec2(r, 5.7))));
	vec3 c;
	if (hit == t.z) {
		c = paint * 0.9;
		float door = step(abs(h.x - size.x * (0.3 + 0.4 * hash(vec2(r, 9.0)))), 0.5) * step(h.y, 2.1);
		c = mix(c, vec3(0.16, 0.12, 0.09), door * step(0.5, hash(vec2(r, 1.3))));
		if (shop) {
			float shelf = step(0.82, fract(h.y * 1.6)) ;
			vec3 goods = vec3(hash(vec2(floor(h.x * 3.0), floor(h.y * 1.6) + r)), hash(vec2(floor(h.x * 3.0) + 7.0, r)), hash(vec2(r, floor(h.x * 3.0))));
			c = mix(goods * 0.8 + 0.1, vec3(0.85), shelf) * step(h.y, 2.4) + c * step(2.4, h.y);
		} else {
			float frame = step(abs(h.x - size.x * 0.5), 0.45) * step(abs(h.y - 1.6), 0.35) * step(0.55, hash(vec2(r, 2.2)));
			c = mix(c, vec3(0.3, 0.32, 0.36), frame);
		}
	} else if (hit == t.x) {
		c = paint * 0.72;
	} else if (d.y < 0.0) {
		vec3 boards = vec3(0.36, 0.23, 0.13) * (0.85 + 0.3 * hash(vec2(floor(h.x * 4.0), r)));
		c = mix(boards, vec3(0.32, 0.33, 0.35), step(0.5, hash(vec2(r, 4.4))));
		c *= 0.8;
	} else {
		c = vec3(0.86, 0.85, 0.82);
		float lamp = step(abs(h.x - size.x * 0.5), 0.6) * step(abs(h.z - size.z * 0.5), 0.6);
		c = mix(c, vec3(1.6, 1.5, 1.3), lamp * (shop ? 1.0 : step(0.6, hash(vec2(r, 6.6)))));
	}

	if (!shop && hit > 0.0) {
		vec3 lo = vec3(size.x * 0.25, 0.0, size.z * 0.45);
		vec3 hi = vec3(size.x * 0.75, 0.8, size.z * 0.7);
		vec3 a = (lo - p) / d;
		vec3 b = (hi - p) / d;
		vec3 n1 = min(a, b);
		vec3 f1 = max(a, b);
		float enter = max(max(n1.x, n1.y), n1.z);
		float leave = min(min(f1.x, f1.y), f1.z);
		if (enter < leave && enter > 0.0 && enter < hit && hash(vec2(r, 8.8)) > 0.35) {
			c = mix(vec3(0.25, 0.2, 0.16), vec3(0.3, 0.3, 0.33), hash(vec2(r, 0.7))) * (n1.y >= max(n1.x, n1.z) ? 1.2 : 0.8);
			h.z = p.z + d.z * enter;
		}
	}
	float deep = clamp(h.z / size.z, 0.0, 1.0);
	c *= mix(1.0, 0.45, deep);
	bool lit = shop || hash(vec2(r, 7.7)) > 0.72;
	return c * (lit ? 1.15 : 0.55);
}

void fragment() {
	float seed = data.x;
	int layer = int(data.y + 0.5);
	float storey = max(data.z, 2.5);
	float shop_h = data.w;
	int kind = int(look.a + 0.5);
	vec2 m = UV;
	float tile = wall_metres[layer];
	vec3 tuv = vec3(vec2(m.x, -m.y) / tile + seed * 7.31, float(layer));
	vec3 alb = texture(walls_albedo, tuv).rgb * (is_roof > 0.5 ? vec3(1.0) : look.rgb);
	vec3 arm = texture(walls_arm, tuv).rgb;
	vec3 nmap = texture(walls_normal, tuv).rgb;
	float macro = noise(m * 0.08 + seed * 13.0) * 0.6 + noise(m * 0.37 + seed * 3.0) * 0.4;
	alb *= mix(0.8, 1.12, macro);
	float rough = mix(arm.g, 1.0, 0.1);
	float ao = arm.r;
	float metal = arm.b * 0.5;
	float spec = 0.4;
	vec3 emit = vec3(0.0);
	float daylight = (sky_now.x + sky_now.y + sky_now.z) / 3.0;

	if (is_roof < 0.5) {
		float W = wall.x;
		float H = wall.y;

		float splash = 1.0 - smoothstep(0.0, 0.5 + noise(vec2(m.x * 0.8, seed)) * 0.7, m.y);
		alb *= 1.0 - splash * 0.32;
		float streak = noise(vec2(m.x * 1.9 + seed * 5.0, m.y * 0.06));
		alb *= 1.0 - smoothstep(0.55, 0.92, streak) * 0.2 * smoothstep(H, H - 6.0, m.y + 3.0 * noise(vec2(m.x, seed)));

		float px = length(fwidth(m));
		float far = smoothstep(0.12, 0.45, px);

		bool glass = false;
		vec3 inside = vec3(0.0);
		vec3 frame_col = mix(vec3(0.08, 0.08, 0.09), vec3(0.85, 0.85, 0.82), step(0.55, hash(vec2(seed, 2.0))));

		vec3 eye_dir = normalize((INV_VIEW_MATRIX * vec4(-VIEW, 0.0)).xyz);
		vec3 d = vec3(dot(eye_dir, w_tangent), eye_dir.y, -dot(eye_dir, w_normal));

		if (shop_h > 0.0 && m.y < shop_h) {

			float n = max(1.0, floor(W / 4.6 + 0.5));
			float cw = W / n;
			float ci = floor(m.x / cw);
			float fu = m.x - ci * cw;
			float band = shop_h - 0.95;
			bool pillar = fu < 0.3 || fu > cw - 0.3;
			if (m.y > band) {
				alb = mix(alb, vec3(0.06, 0.06, 0.07), 0.85);
				rough = 0.35;
				spec = 0.5;
			} else if (!pillar && m.y > 0.35) {
				vec2 wp = vec2(fu - 0.3, m.y - 0.35);
				vec2 ws = vec2(cw - 0.6, band - 0.35);
				float edge = min(min(wp.x, ws.x - wp.x), min(wp.y, ws.y - wp.y));
				if (edge < 0.05) {
					alb = frame_col * 0.6;
					rough = 0.3;
					metal = 0.6;
				} else {
					glass = true;
					inside = room(vec3(fu, m.y, 0.0), d, vec3(cw, shop_h - 0.2, 7.0), seed * 31.0 + ci, true) * 1.8;
				}
			} else if (!pillar) {
				alb *= 0.55;
			}
		} else if (kind > 0 && m.y < H - 0.9) {
			float base = shop_h;
			float fy = (m.y - base) / storey;
			float fi = floor(fy);
			float fv = (fy - fi) * storey;
			bool whole = base + (fi + 1.0) * storey <= H - 0.6;
			float want = kind == 3 ? 1.6 : (kind == 4 ? 4.2 : (kind == 2 ? 3.3 : 3.0));
			float n = max(1.0, floor(W / want + 0.5));
			float cw = W / n;
			float ci = floor(m.x / cw);
			float fu = m.x - ci * cw;
			vec2 lo;
			vec2 hi;
			if (kind == 1) {
				float ww = min(1.35, cw - 0.8);
				lo = vec2((cw - ww) * 0.5, 0.9);
				hi = vec2((cw + ww) * 0.5, min(2.7, storey - 0.35));
			} else if (kind == 2) {
				lo = vec2(0.1, 0.95);
				hi = vec2(cw - 0.1, storey - 0.3);
			} else if (kind == 3) {
				lo = vec2(0.03, 0.1);
				hi = vec2(cw - 0.03, storey - 0.1);
			} else {
				float ww = min(1.3, cw - 1.2);
				lo = vec2((cw - ww) * 0.5, 0.95);
				hi = vec2((cw + ww) * 0.5, 2.25);
			}
			vec2 wp = vec2(fu, fv);
			bool in_win = whole && wp.x > lo.x && wp.x < hi.x && wp.y > lo.y && wp.y < hi.y;
			if (kind == 3) {

				alb = vec3(0.12, 0.13, 0.14);
				metal = 0.7;
				rough = 0.35;
				ao = 1.0;
				nmap = vec3(0.5, 0.5, 1.0);
			}
			if (in_win) {
				float edge = min(min(wp.x - lo.x, hi.x - wp.x), min(wp.y - lo.y, hi.y - wp.y));
				float bar = kind == 2 ? step(abs(fract((wp.x - lo.x) / 1.6) - 0.5), 0.02) : 0.0;
				if (edge < 0.055 || bar > 0.5) {
					alb = kind == 3 ? vec3(0.1) : frame_col;
					rough = 0.4;
					metal = kind == 3 ? 0.8 : 0.0;
					nmap = vec3(0.5, 0.5, 1.0);
				} else {
					glass = true;
					float rw = kind == 3 ? cw * 3.0 : cw;
					float rx = kind == 3 ? mod(m.x, rw) : fu;
					float rid = kind == 3 ? floor(m.x / rw) : ci;
					inside = room(vec3(rx, fv, 0.0), d, vec3(rw, storey, 3.5 + 3.0 * hash(vec2(rid, fi + seed))), seed * 17.0 + rid * 3.7 + fi * 11.3, false);

					float blind = hash(vec2(rid + seed, fi * 1.7));
					if (blind > 0.55) {
						float down = hi.y - (hi.y - lo.y) * (0.15 + 0.7 * hash(vec2(fi, rid * 2.1 + seed)));
						if (wp.y > down) {
							inside = mix(vec3(0.72, 0.68, 0.6), vec3(0.55, 0.57, 0.6), step(0.5, blind)) * (0.75 + 0.25 * step(0.5, fract(wp.y * 22.0))) * 0.6;
						}
					}
				}
			} else if (whole && kind != 3) {

				float around = max(max(lo.x - wp.x, wp.x - hi.x), max(lo.y - wp.y, wp.y - hi.y));
				if (around < 0.12 && wp.y > lo.y - 0.12) {
					ao *= 0.55;
				}
				if (wp.y < lo.y && wp.y > lo.y - 0.09 && wp.x > lo.x - 0.1 && wp.x < hi.x + 0.1) {
					alb = vec3(0.62, 0.6, 0.56);
					rough = 0.7;
					nmap = vec3(0.5, 0.5, 1.0);
				}
			}
			if (kind == 3 && !in_win) {
				alb = vec3(0.1);
			}
		}

		if (glass) {
			float fres = pow(1.0 - clamp(abs(d.z), 0.0, 1.0), 4.0);
			alb = kind == 3 ? vec3(0.05, 0.07, 0.08) : vec3(0.015);
			rough = 0.03;
			metal = kind == 3 ? 0.25 : 0.0;
			spec = 0.6;
			ao = 1.0;
			nmap = vec3(0.5, 0.5, 1.0);
			emit = inside * daylight * 0.32 * (1.0 - fres * 0.8) * (kind == 3 ? 0.55 : 1.0);
		}

		if (kind > 0 && far > 0.0) {
			vec3 avg_alb = kind == 3 ? vec3(0.06, 0.07, 0.08) : alb * 0.85;
			alb = mix(alb, avg_alb, far * 0.6);
			emit *= 1.0 - far * 0.5;
			rough = mix(rough, kind == 3 ? 0.1 : 0.6, far);
		}
	} else {

		alb *= 0.85;
		rough = 0.95;
	}
	ALBEDO = alb;
	ROUGHNESS = rough;
	METALLIC = metal;
	SPECULAR = spec;
	AO = ao;
	AO_LIGHT_AFFECT = 0.3;
	NORMAL_MAP = nmap;
	NORMAL_MAP_DEPTH = 0.8;
	EMISSION = emit;
}
