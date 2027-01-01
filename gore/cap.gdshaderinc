uniform vec4 cams[7];
uniform mat4 cap_world[7];
uniform mat4 cap_rest[7];
uniform vec4 cap_center[7];
uniform vec3 cap_side[7];
uniform vec3 cap_up[7];
uniform float cap_ring[252];

uniform highp sampler3D anat_index : filter_nearest;
uniform highp sampler3D anat_atlas : filter_nearest;
uniform vec4 anat_origin = vec4(0.0);
uniform vec3 anat_bricks;
uniform vec3 anat_atlas_n;

const float CAP_SQUEEZE = 0.002;

int anat_at(vec3 p, out int depth) {
	depth = 0;
	ivec3 c = ivec3(floor((p - anat_origin.xyz) / anat_origin.w));
	if (any(lessThan(c, ivec3(0)))) {
		return 0;
	}
	ivec3 b = c / 8;
	if (any(greaterThanEqual(b, ivec3(anat_bricks + 0.5)))) {
		return 0;
	}
	float id = texelFetch(anat_index, b, 0).r;
	if (id < -0.5) {
		return 0;
	}
	int k = int(id + 0.5);
	int ax = int(anat_atlas_n.x + 0.5);
	int ay = int(anat_atlas_n.y + 0.5);
	ivec3 at = ivec3(k % ax, (k / ax) % ay, k / (ax * ay)) * 8 + (c - b * 8);
	int v = int(texelFetch(anat_atlas, at, 0).r * 255.0 + 0.5);
	depth = v >> 5;
	return v & 31;
}

vec4 cap_plane(int i) {
	if (i < 5) return cuts[i];
	if (i == 5) return waist;
	return -keep;
}

bool cap_uses(int i, float head_, vec4 limbs_) {
	if (cams[i].w < 0.5) return false;
	if (i == 0) return head_ > 0.3;
	if (i < 5) return limbs_[i - 1] > 0.3;
	if (i == 5) return waist != vec4(0.0) && limbs_.x + limbs_.y < 0.3 && head_ < 0.5;
	return true;
}

bool cap_inside(int i, vec3 p) {
	if (anat_origin.w > 0.0) {
		int depth;
		return anat_at(p, depth) > 0;
	}
	if (cap_center[i].w < 0.5) return true;
	vec3 l = p - cap_center[i].xyz;
	vec2 q = vec2(dot(l, cap_side[i]), dot(l, cap_up[i]));
	float k = mod(atan(q.y, q.x) / 6.2831853 * 36.0 + 36.0, 36.0);
	int k0 = int(floor(k)) % 36;
	int k1 = (k0 + 1) % 36;
	float r = mix(cap_ring[i * 36 + k0], cap_ring[i * 36 + k1], fract(k));
	return length(q) < r * 1.04 + 0.006;
}

int cap_find(vec3 seen, vec3 eye, float head_, vec4 limbs_, out float best, out vec3 at) {
	best = -1.0;
	at = vec3(0.0);
	int which = -1;
	for (int i = 0; i < 7; i++) {
		if (!cap_uses(i, head_, limbs_)) {
			continue;
		}
		vec4 plane = cap_plane(i);
		vec3 n = normalize(mat3(cap_world[i]) * plane.xyz);
		vec3 on = (cap_world[i] * vec4(plane.xyz * plane.w, 1.0)).xyz;
		float across = dot(n, seen - eye);
		if (abs(across) < 1e-7 || dot(n, eye - on) <= 0.0) {
			continue;
		}
		float t = dot(n, on - eye) / across;
		if (t > 0.0 && t < 1.0 && t > best) {
			vec3 p = (cap_rest[i] * vec4(eye + (seen - eye) * t, 1.0)).xyz;
			if (cap_inside(i, p)) {
				best = t;
				which = i;
				at = p;
			}
		}
	}
	return which;
}

vec3 cap_view(vec3 vertex, float t) {
	float far = length(vertex);
	return normalize(vertex) * (t * far + CAP_SQUEEZE * (far - t * far));
}
