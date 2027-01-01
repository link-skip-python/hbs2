#include "slicer.h"

#include <godot_cpp/classes/mesh.hpp>
#include <godot_cpp/core/class_db.hpp>
#include <godot_cpp/core/math.hpp>
#include <godot_cpp/variant/transform3d.hpp>

#include <algorithm>
#include <cmath>
#include <unordered_map>
#include <vector>

using namespace godot;

namespace {

struct Influence {
	int bone = 0;
	float w = 0.f;
};

struct Vert {
	Vector3 pos, nrm;
	float tan[4] = {1, 0, 0, 1};
	Color col = Color(1, 1, 1, 1);
	Vector2 uv, uv2;
	Influence inf[4];
};

struct Surface {
	bool has_nrm = false, has_tan = false, has_col = false, has_uv = false, has_uv2 = false, has_bones = false;
	int bones_per_vertex = 4;
	std::vector<Vert> verts;
	std::vector<int> index;
};

Surface read(const Array &a) {
	Surface s;
	const PackedVector3Array pos = a[Mesh::ARRAY_VERTEX];
	const int n = pos.size();
	s.verts.resize(n);
	for (int i = 0; i < n; ++i) s.verts[i].pos = pos[i];
	if (a[Mesh::ARRAY_NORMAL].get_type() == Variant::PACKED_VECTOR3_ARRAY) {
		const PackedVector3Array v = a[Mesh::ARRAY_NORMAL];
		s.has_nrm = v.size() == n;
		for (int i = 0; s.has_nrm && i < n; ++i) s.verts[i].nrm = v[i];
	}
	if (a[Mesh::ARRAY_TANGENT].get_type() == Variant::PACKED_FLOAT32_ARRAY) {
		const PackedFloat32Array v = a[Mesh::ARRAY_TANGENT];
		s.has_tan = v.size() == n * 4;
		for (int i = 0; s.has_tan && i < n; ++i)
			for (int k = 0; k < 4; ++k) s.verts[i].tan[k] = v[i * 4 + k];
	}
	if (a[Mesh::ARRAY_COLOR].get_type() == Variant::PACKED_COLOR_ARRAY) {
		const PackedColorArray v = a[Mesh::ARRAY_COLOR];
		s.has_col = v.size() == n;
		for (int i = 0; s.has_col && i < n; ++i) s.verts[i].col = v[i];
	}
	if (a[Mesh::ARRAY_TEX_UV].get_type() == Variant::PACKED_VECTOR2_ARRAY) {
		const PackedVector2Array v = a[Mesh::ARRAY_TEX_UV];
		s.has_uv = v.size() == n;
		for (int i = 0; s.has_uv && i < n; ++i) s.verts[i].uv = v[i];
	}
	if (a[Mesh::ARRAY_TEX_UV2].get_type() == Variant::PACKED_VECTOR2_ARRAY) {
		const PackedVector2Array v = a[Mesh::ARRAY_TEX_UV2];
		s.has_uv2 = v.size() == n;
		for (int i = 0; s.has_uv2 && i < n; ++i) s.verts[i].uv2 = v[i];
	}
	if (a[Mesh::ARRAY_BONES].get_type() == Variant::PACKED_INT32_ARRAY && a[Mesh::ARRAY_WEIGHTS].get_type() == Variant::PACKED_FLOAT32_ARRAY) {
		const PackedInt32Array b = a[Mesh::ARRAY_BONES];
		const PackedFloat32Array w = a[Mesh::ARRAY_WEIGHTS];
		if (n > 0 && b.size() == w.size() && (b.size() == n * 4 || b.size() == n * 8)) {
			s.has_bones = true;
			s.bones_per_vertex = b.size() / n;
			for (int i = 0; i < n; ++i) {

				Influence all[8];
				const int bp = s.bones_per_vertex;
				for (int k = 0; k < bp; ++k) all[k] = {b[i * bp + k], w[i * bp + k]};
				std::sort(all, all + bp, [](const Influence &x, const Influence &y) { return x.w > y.w; });
				float sum = 0;
				for (int k = 0; k < 4; ++k) sum += all[k].w;
				for (int k = 0; k < 4; ++k) s.verts[i].inf[k] = {all[k].bone, sum > 0 ? all[k].w / sum : (k == 0 ? 1.f : 0.f)};
			}
		}
	}
	if (a[Mesh::ARRAY_INDEX].get_type() == Variant::PACKED_INT32_ARRAY) {
		const PackedInt32Array v = a[Mesh::ARRAY_INDEX];
		s.index.assign(v.ptr(), v.ptr() + v.size());
	} else {
		s.index.resize(n);
		for (int i = 0; i < n; ++i) s.index[i] = i;
	}
	return s;
}

void blend_influences(const Vert &a, const Vert &b, float t, Influence out[4]) {
	Influence all[8];
	int n = 0;
	auto add = [&](int bone, float w) {
		if (w <= 0.f) return;
		for (int k = 0; k < n; ++k)
			if (all[k].bone == bone) { all[k].w += w; return; }
		all[n++] = {bone, w};
	};
	for (int k = 0; k < 4; ++k) add(a.inf[k].bone, a.inf[k].w * (1.f - t));
	for (int k = 0; k < 4; ++k) add(b.inf[k].bone, b.inf[k].w * t);
	std::sort(all, all + n, [](const Influence &x, const Influence &y) { return x.w > y.w; });
	float sum = 0;
	for (int k = 0; k < 4 && k < n; ++k) sum += all[k].w;
	for (int k = 0; k < 4; ++k) out[k] = k < n && sum > 0 ? Influence{all[k].bone, all[k].w / sum} : Influence{0, 0.f};
	if (n == 0) out[0] = {a.inf[0].bone, 1.f};
}

Vert lerp_vert(const Vert &a, const Vert &b, float t) {
	Vert v;
	v.pos = a.pos.lerp(b.pos, t);
	v.nrm = a.nrm.lerp(b.nrm, t);
	if (v.nrm.length_squared() > 1e-12) v.nrm.normalize();
	for (int k = 0; k < 4; ++k) v.tan[k] = Math::lerp(a.tan[k], b.tan[k], t);
	v.col = a.col.lerp(b.col, t);
	v.uv = a.uv.lerp(b.uv, t);
	v.uv2 = a.uv2.lerp(b.uv2, t);
	blend_influences(a, b, t, v.inf);
	return v;
}

Transform3D skin_of(const Vert &v, const std::vector<Transform3D> &skin) {
	if (skin.empty()) return Transform3D();
	Basis b(Vector3(0, 0, 0), Vector3(0, 0, 0), Vector3(0, 0, 0));
	Vector3 o;
	float total = 0;
	for (int k = 0; k < 4; ++k) {
		const Influence &in = v.inf[k];
		if (in.w <= 0.f || in.bone < 0 || in.bone >= (int)skin.size()) continue;
		const Transform3D &m = skin[in.bone];
		for (int r = 0; r < 3; ++r) b.rows[r] += m.basis.rows[r] * in.w;
		o += m.origin * in.w;
		total += in.w;
	}
	if (total <= 0.f) return Transform3D();
	return Transform3D(b, o);
}

struct Out {
	std::vector<Vert> verts;
	std::vector<int> index;
	std::unordered_map<long long, int> from_source;
	std::unordered_map<long long, int> from_edge;

	int source(const Surface &s, int i) {
		auto it = from_source.find(i);
		if (it != from_source.end()) return it->second;
		verts.push_back(s.verts[i]);
		return from_source[i] = (int)verts.size() - 1;
	}
	int edge(long long key, const Vert &v) {
		auto it = from_edge.find(key);
		if (it != from_edge.end()) return it->second;
		verts.push_back(v);
		return from_edge[key] = (int)verts.size() - 1;
	}
};

long long edge_key(int a, int b) {
	if (a > b) std::swap(a, b);
	return ((long long)a << 32) | (unsigned)b;
}

Array write(const Surface &like, const std::vector<Vert> &verts, const std::vector<int> &index, bool skinned) {
	Array a;
	a.resize(Mesh::ARRAY_MAX);
	if (index.empty()) return Array();
	const int n = (int)verts.size();
	PackedVector3Array pos;
	pos.resize(n);
	for (int i = 0; i < n; ++i) pos.set(i, verts[i].pos);
	a[Mesh::ARRAY_VERTEX] = pos;
	PackedVector3Array nrm;
	nrm.resize(n);
	for (int i = 0; i < n; ++i) nrm.set(i, verts[i].nrm);
	a[Mesh::ARRAY_NORMAL] = nrm;
	if (like.has_tan) {
		PackedFloat32Array t;
		t.resize(n * 4);
		for (int i = 0; i < n; ++i)
			for (int k = 0; k < 4; ++k) t.set(i * 4 + k, verts[i].tan[k]);
		a[Mesh::ARRAY_TANGENT] = t;
	}
	if (like.has_col) {
		PackedColorArray c;
		c.resize(n);
		for (int i = 0; i < n; ++i) c.set(i, verts[i].col);
		a[Mesh::ARRAY_COLOR] = c;
	}
	if (like.has_uv) {
		PackedVector2Array u;
		u.resize(n);
		for (int i = 0; i < n; ++i) u.set(i, verts[i].uv);
		a[Mesh::ARRAY_TEX_UV] = u;
	}
	if (like.has_uv2) {
		PackedVector2Array u;
		u.resize(n);
		for (int i = 0; i < n; ++i) u.set(i, verts[i].uv2);
		a[Mesh::ARRAY_TEX_UV2] = u;
	}
	if (skinned) {
		PackedInt32Array b;
		PackedFloat32Array w;
		b.resize(n * 4);
		w.resize(n * 4);
		for (int i = 0; i < n; ++i)
			for (int k = 0; k < 4; ++k) {
				b.set(i * 4 + k, verts[i].inf[k].bone);
				w.set(i * 4 + k, verts[i].inf[k].w);
			}
		a[Mesh::ARRAY_BONES] = b;
		a[Mesh::ARRAY_WEIGHTS] = w;
	}
	PackedInt32Array idx;
	idx.resize(index.size());
	for (size_t i = 0; i < index.size(); ++i) idx.set(i, index[i]);
	a[Mesh::ARRAY_INDEX] = idx;
	return a;
}

struct Cap {
	std::vector<Vert> verts;
	std::vector<int> index;
};

}

void G2Slicer::_bind_methods() {
	ClassDB::bind_static_method("G2Slicer", D_METHOD("slice", "arrays", "skin_xforms", "plane", "bake_b"), &G2Slicer::slice);
	ClassDB::bind_static_method("G2Slicer", D_METHOD("posed_vertices", "arrays", "skin_xforms"), &G2Slicer::posed_vertices);
}

PackedVector3Array G2Slicer::posed_vertices(const Array &arrays, const Array &skin_xforms) {
	const Surface s = read(arrays);
	std::vector<Transform3D> skin;
	for (int i = 0; i < skin_xforms.size(); ++i) skin.push_back(skin_xforms[i]);
	PackedVector3Array out;
	out.resize(s.verts.size());
	for (size_t i = 0; i < s.verts.size(); ++i)
		out.set(i, s.has_bones && !skin.empty() ? skin_of(s.verts[i], skin).xform(s.verts[i].pos) : s.verts[i].pos);
	return out;
}

Dictionary G2Slicer::slice(const Array &arrays, const Array &skin_xforms, const Plane &plane, bool bake_b) {
	Dictionary result;
	const Surface s = read(arrays);
	std::vector<Transform3D> skin;
	for (int i = 0; i < skin_xforms.size(); ++i) skin.push_back(skin_xforms[i]);
	const bool skinned = s.has_bones && !skin.empty();

	const int n = (int)s.verts.size();
	std::vector<Vector3> posed(n);
	std::vector<float> dist(n);
	for (int i = 0; i < n; ++i) {
		posed[i] = skinned ? skin_of(s.verts[i], skin).xform(s.verts[i].pos) : s.verts[i].pos;
		dist[i] = plane.distance_to(posed[i]);
	}

	Out A, B;
	struct Seg {
		long long e0, e1;
	};
	std::vector<Seg> segs;
	std::unordered_map<long long, Vert> edge_vert;
	std::unordered_map<long long, Vector3> edge_posed;

	auto cut_edge = [&](int i, int j) -> long long {
		const long long k = edge_key(i, j);
		if (edge_vert.find(k) == edge_vert.end()) {
			const int lo = std::min(i, j), hi = std::max(i, j);
			const float t = dist[lo] / (dist[lo] - dist[hi]);
			edge_vert[k] = lerp_vert(s.verts[lo], s.verts[hi], t);
			edge_posed[k] = posed[lo].lerp(posed[hi], t);
		}
		return k;
	};

	for (size_t f = 0; f + 2 < s.index.size(); f += 3) {
		const int v[3] = {s.index[f], s.index[f + 1], s.index[f + 2]};
		const bool up[3] = {dist[v[0]] >= 0.f, dist[v[1]] >= 0.f, dist[v[2]] >= 0.f};
		const int nup = up[0] + up[1] + up[2];
		if (nup == 3 || nup == 0) {
			Out &o = nup == 3 ? A : B;
			for (int k = 0; k < 3; ++k) o.index.push_back(o.source(s, v[k]));
			continue;
		}

		int lone = 0;
		for (int k = 0; k < 3; ++k)
			if ((nup == 1) == up[k]) lone = k;
		const int a = v[lone], b = v[(lone + 1) % 3], c = v[(lone + 2) % 3];
		const long long eab = cut_edge(a, b), eac = cut_edge(a, c);
		Out &one = up[lone] ? A : B;
		Out &two = up[lone] ? B : A;
		const int pa = one.source(s, a);
		const int pab1 = one.edge(eab, edge_vert[eab]), pac1 = one.edge(eac, edge_vert[eac]);
		one.index.insert(one.index.end(), {pa, pab1, pac1});
		const int pb = two.source(s, b), pc = two.source(s, c);
		const int pab2 = two.edge(eab, edge_vert[eab]), pac2 = two.edge(eac, edge_vert[eac]);
		two.index.insert(two.index.end(), {pab2, pb, pc});
		two.index.insert(two.index.end(), {pab2, pc, pac2});
		segs.push_back({eab, eac});
	}

	std::unordered_map<long long, std::vector<long long>> link;
	for (const Seg &g : segs) {
		link[g.e0].push_back(g.e1);
		link[g.e1].push_back(g.e0);
	}
	std::unordered_map<long long, bool> used;
	std::vector<std::vector<long long>> loops;
	for (const Seg &g : segs) {
		if (used[g.e0]) continue;
		std::vector<long long> loop{g.e0};
		used[g.e0] = true;
		long long cur = g.e0;
		for (;;) {
			long long next = -1;
			for (long long c : link[cur])
				if (!used[c]) { next = c; break; }
			if (next < 0) break;
			used[next] = true;
			loop.push_back(next);
			cur = next;
		}
		if (loop.size() >= 3) loops.push_back(loop);
	}

	Vector3 center_all;
	float area_all = 0, radius = 0;
	Cap capA, capB;
	const Vector3 N = plane.normal;
	Vector3 ax = N.cross(std::fabs(N.y) < 0.9f ? Vector3(0, 1, 0) : Vector3(1, 0, 0)).normalized();
	const Vector3 ay = N.cross(ax);
	for (const auto &loop : loops) {
		Vector3 c;
		for (long long e : loop) c += edge_posed[e];
		c /= (float)loop.size();
		float r = 0;
		for (long long e : loop) r = std::max(r, edge_posed[e].distance_to(c));
		center_all += c * r;
		area_all += r;
		radius = std::max(radius, r);
	}
	if (area_all > 0) center_all /= area_all;

	for (const auto &loop : loops) {
		Vector3 c;
		for (long long e : loop) c += edge_posed[e];
		c /= (float)loop.size();
		float r = 1e-4f;
		for (long long e : loop) r = std::max(r, edge_posed[e].distance_to(c));

		Vert mid = edge_vert[loop[0]];
		{
			Vector3 p;
			for (long long e : loop) p += edge_vert[e].pos;
			mid.pos = p / (float)loop.size();
			Vert acc = edge_vert[loop[0]];
			for (size_t k = 1; k < loop.size(); ++k) {
				Influence tmp[4];
				blend_influences(acc, edge_vert[loop[k]], 1.f / (float)(k + 1), tmp);
				for (int q = 0; q < 4; ++q) acc.inf[q] = tmp[q];
			}
			for (int q = 0; q < 4; ++q) mid.inf[q] = acc.inf[q];
		}
		auto cap_vert = [&](const Vert &src, const Vector3 &p, Cap &cap, bool facing_a, bool in_bind) {
			Vert v = src;

			Vector3 nn = facing_a ? -N : N;
			if (in_bind && skinned) {
				const Transform3D m = skin_of(src, skin);
				nn = m.basis.inverse().xform(nn).normalized();
			}
			v.nrm = nn;
			const Vector3 d = p - c;
			const float ang = std::atan2(d.dot(ay), d.dot(ax));
			v.uv = Vector2(d.length() / r, ang / 6.2831853f + 0.5f);
			v.uv2 = Vector2(p.dot(ax), p.dot(ay));
			v.tan[0] = ax.x; v.tan[1] = ax.y; v.tan[2] = ax.z; v.tan[3] = 1;
			v.col = Color(1, 1, 1, 1);
			if (!in_bind) v.pos = p;
			cap.verts.push_back(v);
			return (int)cap.verts.size() - 1;
		};
		for (int side = 0; side < 2; ++side) {
			const bool isA = side == 0;
			Cap &cap = isA ? capA : capB;
			const bool in_bind = isA || !bake_b;
			const int ci = cap_vert(mid, c, cap, isA, in_bind);
			const int first = (int)cap.verts.size();
			for (long long e : loop) cap_vert(edge_vert[e], edge_posed[e], cap, isA, in_bind);
			const int m = (int)loop.size();

			for (int k = 0; k < m; ++k) {
				const int i0 = first + k, i1 = first + (k + 1) % m;
				const Vector3 p0 = edge_posed[loop[k]], p1 = edge_posed[loop[(k + 1) % m]];
				const Vector3 fn = (p1 - c).cross(p0 - c);
				const bool faces = fn.dot(isA ? -N : N) > 0;
				if (faces) cap.index.insert(cap.index.end(), {ci, i0, i1});
				else cap.index.insert(cap.index.end(), {ci, i1, i0});
			}
		}
	}

	if (bake_b && skinned) {
		for (auto &v : B.verts) {
			const Transform3D m = skin_of(v, skin);
			v.pos = m.xform(v.pos);
			v.nrm = m.basis.xform(v.nrm).normalized();
		}
	}
	result["a"] = write(s, A.verts, A.index, skinned);
	result["b"] = write(s, B.verts, B.index, skinned && !bake_b);
	result["a_cap"] = write(s, capA.verts, capA.index, skinned);
	result["b_cap"] = write(s, capB.verts, capB.index, skinned && !bake_b);
	result["a_tris"] = (int)A.index.size() / 3;
	result["b_tris"] = (int)B.index.size() / 3;
	result["cap_center"] = center_all;
	result["cap_radius"] = radius;
	return result;
}
