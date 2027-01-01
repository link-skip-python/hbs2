shader_type spatial;
render_mode cull_disabled;

uniform vec4 cuts[5];
uniform vec4 waist = vec4(0.0);
uniform vec4 keep = vec4(0.0, 0.0, 0.0, -1.0);
uniform float blood : hint_range(0, 1) = 0.6;

varying vec3 rest;
varying float head;
varying vec4 limbs;
varying flat int tissue;
varying flat float piece;

#include "res://gore/cap.gdshaderinc"

float hash(vec3 p) {
	p = fract(p * 0.3183099 + 0.1);
	p *= 17.0;
	return fract(p.x * p.y * p.z * (p.x + p.y + p.z));
}

float noise(vec3 x) {
	vec3 i = floor(x);
	vec3 f = fract(x);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(hash(i), hash(i + vec3(1, 0, 0)), f.x), mix(hash(i + vec3(0, 1, 0)), hash(i + vec3(1, 1, 0)), f.x), f.y),
		mix(mix(hash(i + vec3(0, 0, 1)), hash(i + vec3(1, 0, 1)), f.x), mix(hash(i + vec3(0, 1, 1)), hash(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}

void vertex() {
	rest = CUSTOM0.xyz;
	limbs = CUSTOM1;
	head = CUSTOM2.x;
	tissue = int(CUSTOM2.y + 0.5);
	piece = CUSTOM2.z;
}

#include "res://gore/tissue.gdshaderinc"

void fragment() {
	float fine = noise(rest * 130.0 + 10.0) * 0.6 + noise(rest * 310.0 + 10.0) * 0.4;
	float wide = noise(rest * 34.0 + 10.0) * 0.6 + noise(rest * 85.0 + 10.0) * 0.4;
	float ragged = ((fine - 0.5) * 0.012 + (wide - 0.5) * 0.022) * 0.4 - 0.002;
#ifdef BACK
	DEPTH = FRAGCOORD.z;
#endif
	float part[5] = float[](head, limbs.x, limbs.y, limbs.z, limbs.w);
	for (int i = 0; i < 5; i++) {
		if (part[i] > 0.3 && dot(rest, cuts[i].xyz) - cuts[i].w + ragged > 0.0) {
			discard;
		}
	}
	if (waist != vec4(0.0) && limbs.x + limbs.y < 0.3 && head < 0.5 && dot(rest, waist.xyz) - waist.w + ragged > 0.0) {
		discard;
	}
	if (dot(rest, keep.xyz) - keep.w - ragged < 0.0) {
		discard;
	}
	vec3 color;
	float rough;
	float h;
#ifndef BACK
	color = tissue_face(tissue, rest, piece, rough, h) * 0.8;
#else

	float best;
	vec3 at;
	int which = cap_find((INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz, CAMERA_POSITION_WORLD, head, limbs, best, at);
	if (which < 0) {
		discard;
	}
	color = tissue_face(tissue, at, piece, rough, h);
	vec3 view = cap_view(VERTEX, best);
	vec4 clip = PROJECTION_MATRIX * vec4(view, 1.0);
	DEPTH = clip.z / clip.w;
	vec3 sx = dFdx(view);
	vec3 sy = dFdy(view);
	vec3 flat_n = cross(sx, sy);
	if (dot(flat_n, flat_n) > 1e-24) {
		flat_n = normalize(flat_n);
		NORMAL = dot(flat_n, view) > 0.0 ? -flat_n : flat_n;
	}

	float pool = smoothstep(0.55, 0.15, h + (noise(at * 90.0) - 0.5) * 0.6) * blood;
	color = mix(color, vec3(0.18, 0.009, 0.007), pool * 0.6);
	rough = mix(rough, 0.08, pool);
#endif
	ALBEDO = color;
	ROUGHNESS = rough;
	SPECULAR = 0.5;
}
