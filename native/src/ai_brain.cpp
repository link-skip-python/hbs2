#include "ai_brain.h"

#include <godot_cpp/classes/physics_direct_space_state3d.hpp>
#include <godot_cpp/classes/time.hpp>
#include <godot_cpp/classes/world3d.hpp>
#include <godot_cpp/core/class_db.hpp>
#include <godot_cpp/variant/utility_functions.hpp>

#include <cmath>

using namespace godot;
using namespace g2ai;
using Lib = G2BehaviourLibrary;

static constexpr uint32_t WORLD_MASK = 1 | 8;

G2Brain::G2Brain() {
	for (int i = 0; i < GRID; ++i) _head[i] = -1;
	_rng.s ^= (uint64_t)Time::get_singleton()->get_ticks_usec() * 0x2545F4914F6CDD1Dull;
}

void G2Brain::_bind_methods() {
	ClassDB::bind_method(D_METHOD("load_library", "dir"), &G2Brain::load_library);
	ClassDB::bind_method(D_METHOD("get_library"), &G2Brain::get_library);
	ClassDB::bind_method(D_METHOD("add_agent", "kind", "traits", "seed"), &G2Brain::add_agent);
	ClassDB::bind_method(D_METHOD("agent_count"), &G2Brain::agent_count);
	ClassDB::bind_method(D_METHOD("set_relation", "a", "b", "rel"), &G2Brain::set_relation);
	ClassDB::bind_method(D_METHOD("set_group", "agent", "group", "leader", "rel"), &G2Brain::set_group);
	ClassDB::bind_method(D_METHOD("group_members", "agent"), &G2Brain::group_members);
	ClassDB::bind_method(D_METHOD("add_place", "at", "tags"), &G2Brain::add_place);
	ClassDB::bind_method(D_METHOD("tag_places", "at", "radius", "tags"), &G2Brain::tag_places);
	ClassDB::bind_method(D_METHOD("place_count"), &G2Brain::place_count);
	ClassDB::bind_method(D_METHOD("set_memorials", "at"), &G2Brain::set_memorials);
	ClassDB::bind_method(D_METHOD("set_world", "night", "rain", "solo", "quiet_for", "police"), &G2Brain::set_world);
	ClassDB::bind_method(D_METHOD("set_players", "armed"), &G2Brain::set_players);
	ClassDB::bind_method(D_METHOD("update", "pos", "info", "flags"), &G2Brain::update);
	ClassDB::bind_method(D_METHOD("set_needs", "agent", "needs"), &G2Brain::set_needs);
	ClassDB::bind_method(D_METHOD("set_wound", "agent", "region", "side"), &G2Brain::set_wound);
	ClassDB::bind_method(D_METHOD("hear", "agent", "sound", "from", "scary"), &G2Brain::hear);
	ClassDB::bind_method(D_METHOD("note", "agent", "what"), &G2Brain::note);
	ClassDB::bind_method(D_METHOD("tick", "delta"), &G2Brain::tick);
	ClassDB::bind_method(D_METHOD("decide", "agent", "ctx"), &G2Brain::decide);
	ClassDB::bind_method(D_METHOD("decide_in", "agent", "family", "axis", "value"), &G2Brain::decide_in);
	ClassDB::bind_method(D_METHOD("target_of", "agent"), &G2Brain::target_of);
	ClassDB::bind_method(D_METHOD("focus_of", "agent"), &G2Brain::focus_of);
	ClassDB::bind_method(D_METHOD("other_of", "agent"), &G2Brain::other_of);
	ClassDB::bind_method(D_METHOD("mode_of", "agent"), &G2Brain::mode_of);
	ClassDB::bind_method(D_METHOD("take_requests"), &G2Brain::take_requests);
	ClassDB::bind_method(D_METHOD("feelings", "agent"), &G2Brain::feelings);
	ClassDB::bind_method(D_METHOD("archetype_of", "agent"), &G2Brain::archetype_of);
	ClassDB::bind_method(D_METHOD("describe", "agent"), &G2Brain::describe);
	ClassDB::bind_method(D_METHOD("stats"), &G2Brain::stats);
	ClassDB::bind_method(D_METHOD("set_budget", "thinks_per_tick", "rays_per_tick"), &G2Brain::set_budget);
}

int G2Brain::load_library(const String &dir) {
	_lib.instantiate();
	const int n = _lib->load(dir);
	for (Agent &a : _a) a.archetype = _choose_archetype(a);
	return n;
}

int G2Brain::_choose_archetype(const Agent &a) {
	if (_lib.is_null() || _lib->archetypes.empty()) return 0;
	int best = 0;
	float top = -1e9f;
	for (size_t k = 0; k < _lib->archetypes.size(); ++k) {
		const Lib::Archetype &ar = _lib->archetypes[k];
		float fit = 0.f;
		for (const auto &t : ar.traits) fit += 1.f - std::fabs(a.traits[t.first] - t.second) * 2.f;
		if (ar.traits.empty()) fit = 0.35f;
		fit += hashf(a.seed, 77u, (uint32_t)k) * 0.9f;
		if (fit > top) {
			top = fit;
			best = (int)k;
		}
	}
	return best;
}

int G2Brain::add_agent(int kind, const PackedFloat32Array &traits, int seed) {
	Agent a;
	a.kind = kind;
	a.seed = hash32((uint32_t)seed * 2654435761u + (uint32_t)_a.size());
	for (int t = 0; t < T_COUNT; ++t) a.traits[t] = t < traits.size() ? traits[t] : hashf(a.seed, 11u, (uint32_t)t);
	a.nerves = 0.5f + 1.9f * hashf(a.seed, 3u);
	a.archetype = _choose_archetype(a);
	a.next = _now + hashf(a.seed, 5u) * 0.5;
	a.last = _now;
	for (int k = 0; k < 9; ++k) a.needs[k] = hashf(a.seed, 21u, (uint32_t)k) * 0.5f;
	_a.push_back(a);
	_next.resize(_a.size());
	return (int)_a.size() - 1;
}

void G2Brain::set_relation(int a, int b, int rel) {
	if (a < 0 || b < 0 || a >= (int)_a.size() || b >= (int)_a.size()) return;
	_a[a].mate = b;
	_a[b].mate = a;
	_a[a].rel = _a[b].rel = rel;
}

void G2Brain::set_group(int agent, int group, bool leader, int rel) {
	if (agent < 0 || agent >= (int)_a.size()) return;
	_a[agent].group = group;
	_a[agent].leader = leader;
	if (rel != R_NONE) _a[agent].rel = rel;
}

PackedInt32Array G2Brain::group_members(int agent) const {
	PackedInt32Array out;
	if (agent < 0 || agent >= (int)_a.size() || _a[agent].group < 0) return out;
	for (size_t j = 0; j < _a.size(); ++j)
		if ((int)j != agent && _a[j].group == _a[agent].group) out.push_back((int)j);
	return out;
}

void G2Brain::add_place(const Vector3 &at, int tags) {
	Place p;
	p.at = at;
	p.tags = (uint32_t)tags;
	p.classified = (tags & (P_COVER | P_CORNER | P_OPEN)) != 0;
	_places.push_back(p);
}

void G2Brain::tag_places(const Vector3 &at, float radius, int tags) {
	for (Place &p : _places)
		if (p.at.distance_squared_to(at) < radius * radius) p.tags |= (uint32_t)tags;
}

void G2Brain::set_memorials(const PackedVector3Array &at) {
	_memorials.clear();
	for (int i = 0; i < at.size(); ++i) _memorials.push_back(at[i]);
}

void G2Brain::set_world(bool night, bool rain, bool solo, float quiet_for, bool police) {
	_night = night;
	_rain = rain;
	_solo = solo;
	_quiet = quiet_for;
	_police = police;
}

void G2Brain::set_players(const Array &armed) {
	_players.resize(armed.size());
	for (int i = 0; i < armed.size(); ++i) {
		const Dictionary d = armed[i];
		Player &p = _players[i];
		p.at = d.get("at", Vector3());
		p.dir = d.get("dir", Vector3(0, 0, -1));
		p.gun = d.get("gun", false);
		p.aiming = d.get("aiming", false);
		p.bloody = d.get("bloody", 0.0);
		p.weapon = d.get("weapon", -1);
	}
}

void G2Brain::update(const PackedVector3Array &pos, const PackedFloat32Array &info, const PackedInt32Array &flags) {
	const int n = (int)_a.size();
	const Vector3 *p = pos.ptr();
	const float *f = info.ptr();
	const int32_t *fl = flags.ptr();
	const int np = pos.size(), nf = flags.size(), ni = info.size();
	for (int i = 0; i < n; ++i) {
		Agent &a = _a[i];
		if (i < np) a.pos = p[i];
		if (i * 3 + 2 < ni) {
			const float yaw = f[i * 3];
			a.fwd = Vector3(-std::sin(yaw), 0.f, -std::cos(yaw));
			a.hp = f[i * 3 + 1];
			a.bleed = f[i * 3 + 2];
		}
		if (i < nf) {
			a.was = a.flags;
			a.flags = (uint32_t)fl[i];
			const bool died = (a.was & F_ALIVE) && !(a.flags & F_ALIVE) && (a.was & F_ACTIVE);
			if (died) {
				Death &d = _deaths[_death_i];
				_death_i = (_death_i + 1) % 16;
				d.at = a.pos;
				d.t = _now;
				d.who = i;
			}
			if (!(a.was & F_ALIVE) && (a.flags & F_ALIVE)) {
				a.fear = a.panic = a.shock = a.grief = a.anger = a.stress = 0.f;
				a.known_n = 0;
				a.bodies = 0;
				a.wound = W_NONE;
				a.recognises = false;
				a.threat_valid = false;
			}

			if (a.leader && a.group >= 0 && !(a.was & F_FLEE) && (a.flags & F_FLEE) && (a.flags & F_ALIVE)) {
				for (int j = 0; j < n; ++j)
					if (j != i && _a[j].group == a.group && (_a[j].flags & F_ALIVE) && !(_a[j].flags & (F_FLEE | F_DOWN | F_COWER)) &&
							_a[j].pos.distance_to(a.pos) < 25.f)
						_request(j, C_GROUP, 4.f);
			}
		}
	}
}

void G2Brain::set_needs(int agent, const PackedFloat32Array &needs) {
	if (agent < 0 || agent >= (int)_a.size()) return;
	for (int k = 0; k < 9 && k < needs.size(); ++k) _a[agent].needs[k] = needs[k];
}

void G2Brain::set_wound(int agent, int region, int side) {
	if (agent < 0 || agent >= (int)_a.size()) return;
	Agent &a = _a[agent];
	if (a.wound == W_NONE && region != W_NONE) {
		a.wound_next = _now + 1.6;
		a.shock = std::fmax(a.shock, 0.5f + 0.4f * (1.f - a.traits[T_stoic]));
		a.fear = 1.f;
	}
	a.wound = region;
	a.side = side;
}

void G2Brain::note(int agent, const String &what) {
	if (agent < 0 || agent >= (int)_a.size()) return;
	Agent &a = _a[agent];
	if (what == "spared") {
		a.fear *= 0.8f;
		a.recognises = true;
	} else if (what == "bumped") {
		a.anger = std::fmin(1.f, a.anger + 0.2f);
	} else if (what == "hit") {
		a.anger = std::fmin(1.f, a.anger + 0.4f * a.traits[T_temper]);
		a.fear = 1.f;
		a.recognises = true;
	} else if (what == "called") {
		a.stress = std::fmin(1.f, a.stress + 0.1f);
	}
}

void G2Brain::set_budget(int thinks_per_tick, int rays_per_tick) {
	_max_thinks = thinks_per_tick > 1 ? thinks_per_tick : 1;
	_ray_budget = rays_per_tick > 1 ? rays_per_tick : 1;
}

int G2Brain::_cell(float x, float z) {
	const int cx = (int)std::floor(x / CELL), cz = (int)std::floor(z / CELL);
	return (int)(hash32((uint32_t)cx * 73856093u ^ (uint32_t)cz * 19349663u) & (GRID - 1));
}

void G2Brain::_grid() {
	for (int i = 0; i < GRID; ++i) _head[i] = -1;
	for (int i = 0; i < (int)_a.size(); ++i) {
		if (!(_a[i].flags & F_ACTIVE)) continue;
		const int c = _cell(_a[i].pos.x, _a[i].pos.z);
		_next[i] = _head[c];
		_head[c] = i;
	}
}

#define G2_NEAR(at, r, BODY)                                                                     \
	{                                                                                            \
		const int r_cells = (int)std::ceil((r) / CELL);                                          \
		const int cx0 = (int)std::floor((at).x / CELL), cz0 = (int)std::floor((at).z / CELL);    \
		const float rr = (r) * (r);                                                              \
		for (int gx = -r_cells; gx <= r_cells; ++gx)                                             \
			for (int gz = -r_cells; gz <= r_cells; ++gz) {                                       \
				const int c = (int)(hash32((uint32_t)(cx0 + gx) * 73856093u ^ (uint32_t)(cz0 + gz) * 19349663u) & (GRID - 1)); \
				for (int j = _head[c]; j >= 0; j = _next[j]) {                                   \
					const float d2 = _a[j].pos.distance_squared_to(at);                          \
					if (d2 > rr) continue;                                                       \
					const int cxj = (int)std::floor(_a[j].pos.x / CELL), czj = (int)std::floor(_a[j].pos.z / CELL); \
					if (cxj != cx0 + gx || czj != cz0 + gz) continue;                            \
					BODY                                                                         \
				}                                                                                \
			}                                                                                    \
	}

bool G2Brain::_clear(const Vector3 &from, const Vector3 &to) {
	if (_space == nullptr || _ray.is_null()) return true;
	_rays_left--;
	_rays++;
	_ray->set_from(from);
	_ray->set_to(to);
	return _space->intersect_ray(_ray).is_empty();
}

int G2Brain::_nearest_player(const Vector3 &at, float &d) const {
	int best = -1;
	d = 1e9f;
	for (size_t k = 0; k < _players.size(); ++k) {
		const float dd = _players[k].at.distance_to(at);
		if (dd < d) {
			d = dd;
			best = (int)k;
		}
	}
	return best;
}

Vector3 G2Brain::_threat_of(int i) const {
	const Agent &a = _a[i];
	if (a.sees || !a.threat_valid) {
		float d;
		const int k = _nearest_player(a.pos, d);
		if (k >= 0 && (a.sees || !a.threat_valid)) return _players[k].at;
	}
	return a.threat_at;
}

void G2Brain::_spot(int i, const Vector3 &at, float w) {
	Agent &a = _a[i];
	int weakest = 0;
	for (int k = 0; k < 4; ++k) {
		if (a.spots[k].t > -1e8 && a.spots[k].at.distance_to(at) < 8.f) {
			a.spots[k].weight = std::fmin(5.f, a.spots[k].weight + w);
			a.spots[k].t = _now;
			a.spots[k].at = a.spots[k].at.lerp(at, 0.3f);
			return;
		}
		if (a.spots[k].weight < a.spots[weakest].weight || a.spots[k].t < -1e8) weakest = k;
	}
	a.spots[weakest] = { at, w, _now };
}

void G2Brain::_perceive(int i, float dt) {
	Agent &a = _a[i];
	const Vector3 eyes = a.pos + Vector3(0, 1.55f, 0);
	const bool tunnel = a.panic > 0.6f && (a.flags & F_FLEE);
	const float range = (_night ? 22.f : 34.f) * (tunnel ? 0.4f : 1.f);
	const float cone = tunnel ? 0.55f : -0.1f;

	a.sees = false;
	a.gun = false;
	float pd;
	const int pk = _nearest_player(a.pos, pd);
	a.player_d = pd;
	if (pk >= 0) {
		const Player &pl = _players[pk];
		Vector3 to = pl.at - a.pos;
		to.y = 0;
		const float d = to.length();
		bool in_view = d < 2.2f || (d < range && to.normalized().dot(a.fwd) > cone);
		if (in_view && _rays_left > 0) in_view = _clear(eyes, pl.at + Vector3(0, 1.5f, 0));
		else if (in_view) in_view = _now - a.seen_t < 1.0;
		if (in_view) {
			a.sees = true;
			a.seen_t = _now;
			a.threat_at = pl.at;
			a.threat_valid = true;
			a.gun = pl.gun;
			a.bloody = pl.bloody;
			if (pl.bloody > 0.35f && pl.gun) a.recognises = true;
			const Vector3 me = (a.pos + Vector3(0, 1.1f, 0) - pl.at - Vector3(0, 1.6f, 0)).normalized();
			const bool at_me = pl.gun && d < 14.f && pl.dir.dot(me) > (d < 4.f ? 0.9f : 0.975f);
			a.aimed = at_me ? std::fmin(1.f, a.aimed + dt * 1.5f) : std::fmax(0.f, a.aimed - dt);
			if (pl.gun) _spot(i, pl.at, dt * 0.3f);
		} else {
			a.aimed = std::fmax(0.f, a.aimed - dt);
		}
	}

	int fleeing = 0, around = 0, dense = 0, police_near = 0, idle_near = 0;
	int best_injured = -1;
	float injured_d = 20.f;
	int unseen_body = -1;
	float body_d = 12.f;
	G2_NEAR(a.pos, 15.f, {
		if (j == i) continue;
		const Agent &o = _a[j];
		const float d = std::sqrt(d2);
		if (!(o.flags & F_ALIVE)) {
			if (o.kind == K_CIVILIAN && d < body_d) {
				bool known = false;
				for (int k = 0; k < a.known_n; ++k)
					if (a.known[k] == j) known = true;
				if (!known) {
					unseen_body = j;
					body_d = d;
				}
			}
			continue;
		}
		if (o.kind == K_POLICE) {
			if (o.flags & F_DUTY) police_near++;
			continue;
		}
		around++;
		if (d < 3.f) dense++;
		if (o.flags & (F_FLEE | F_SCREAM)) fleeing += (o.flags & F_SCREAM) ? 2 : 1;
		if (o.flags & F_SCREAM) a.scream_t = _now;
		if (!(o.flags & (F_FLEE | F_COWER))) idle_near++;
		if ((o.flags & F_WOUNDED) && d < injured_d) {
			best_injured = j;
			injured_d = d;
		}

		if (o.recognises && !a.recognises && d < 3.f && hashf(a.seed, (uint32_t)(_now * 2.0), (uint32_t)j) < dt * 0.12f * (0.4f + a.traits[T_social]))
			a.recognises = true;
	})
	a.crowd_fleeing = around > 0 ? clamp01(fleeing / (float)(around + 1)) : 0.f;
	a.crowd_dense = clamp01(dense / 5.f);
	a.alone = idle_near == 0;
	a.police_near = police_near;

	if (best_injured >= 0 && _rays_left > 0 && _clear(eyes, _a[best_injured].pos + Vector3(0, 1.0f, 0))) {
		a.injured = best_injured;
		a.injured_d = injured_d;
		int by = 0;
		const Vector3 at = _a[best_injured].pos;
		G2_NEAR(at, 7.f, {
			if (j != i && j != best_injured && (_a[j].flags & F_ALIVE) && !(_a[j].flags & F_FLEE) && _a[j].kind == K_CIVILIAN) by++;
		})
		a.bystanders = by;
	} else if (a.injured >= 0 && (!_alive(a.injured) || !(_a[a.injured].flags & F_WOUNDED) || _a[a.injured].pos.distance_to(a.pos) > 30.f)) {
		a.injured = -1;
	}

	if (unseen_body >= 0 && _rays_left > 0) {
		const Vector3 at = _a[unseen_body].pos + Vector3(0, 0.25f, 0);
		Vector3 to = at - a.pos;
		to.y = 0;
		if ((to.length() < 2.f || to.normalized().dot(a.fwd) > cone) && _clear(eyes, at)) {
			if (a.known_n < 16) a.known[a.known_n++] = unseen_body;
			else a.known[_rng.next() % 16] = unseen_body;
			a.bodies++;
			a.body_t = _now;
			a.body_at = _a[unseen_body].pos;
			a.body_who = unseen_body;
			a.shock = std::fmin(1.f, a.shock + 0.25f * (1.2f - a.traits[T_stoic]));
			a.fear = std::fmax(a.fear, 0.45f + 0.25f * (1.f - a.traits[T_brave]));
			_spot(i, a.body_at, 1.f);
			if (unseen_body == a.mate) {
				a.mate_dead_known = true;
				a.grief = 1.f;
				a.anger = std::fmin(1.f, a.anger + 0.5f * a.traits[T_temper]);
			}
			if (!(a.flags & (F_FLEE | F_COWER | F_DOWN | F_BUSY))) _request(i, C_BODY, 2.f);
		}
	}

	for (int k = 0; k < 16; ++k) {
		const Death &d = _deaths[k];
		if (d.t <= a.last_death_seen || _now - d.t > 3.0 || d.who == i) continue;
		if (d.at.distance_to(a.pos) > 25.f || _rays_left <= 0) continue;
		Vector3 to = d.at - a.pos;
		to.y = 0;
		if (to.length() > 2.f && to.normalized().dot(a.fwd) < cone) continue;
		if (!_clear(eyes, d.at + Vector3(0, 1.0f, 0))) continue;
		a.last_death_seen = d.t;
		a.death_t = _now;
		a.shock = std::fmin(1.f, a.shock + 0.55f * (1.2f - a.traits[T_stoic]));
		a.fear = 1.f;
		_spot(i, d.at, 2.f);
		float dd;
		const int k2 = _nearest_player(d.at, dd);
		if (k2 >= 0 && dd < 18.f) {
			a.recognises = true;
			a.threat_at = _players[k2].at;
			a.threat_valid = true;
		}
		if (d.who == a.mate) {
			a.mate_dead_known = true;
			a.grief = 1.f;
			a.anger = std::fmin(1.f, a.anger + 0.6f * a.traits[T_temper]);
		}
	}
}

void G2Brain::_feel(int i, float dt) {
	Agent &a = _a[i];
	const float calm = a.traits[T_calm], brave = a.traits[T_brave], stoic = a.traits[T_stoic];
	float near = 0.f;
	if (a.threat_valid) near = 1.f - smooth(2.f, 40.f, a.pos.distance_to(_threat_of(i)));
	float stim = 0.f;
	if (a.sees && a.gun) stim = std::fmax(stim, 0.5f + 0.4f * near + 0.3f * a.aimed);
	if (a.sees && a.recognises) stim = std::fmax(stim, 0.35f + 0.4f * near);
	if (a.sees && a.bloody > 0.35f) stim = std::fmax(stim, 0.3f + 0.3f * near);
	if (_now - a.heard_t < 5.0) stim = std::fmax(stim, a.heard_power * (0.8f - 0.3f * calm));
	if (_now - a.scream_t < 3.0) stim = std::fmax(stim, 0.3f * (1.2f - calm));
	stim = std::fmax(stim, a.crowd_fleeing * (0.95f - 0.5f * calm) * (1.3f - 0.6f * brave));
	if (_now - a.death_t < 10.0) stim = std::fmax(stim, 0.9f);
	if (a.wound != W_NONE) stim = std::fmax(stim, 0.7f);
	stim = clamp01(stim);
	if (stim > a.fear) a.fear += (stim - a.fear) * std::fmin(1.f, dt * (2.f + 2.f * (1.f - calm)));
	else a.fear = std::fmax(0.f, a.fear - dt * (0.006f + 0.02f * calm));

	const float pt = clamp01(smooth(0.55f, 1.f, a.fear) * (1.25f - calm) + a.crowd_fleeing * 0.45f * (1.f - calm) + a.shock * 0.3f);
	if (pt > a.panic) a.panic += (pt - a.panic) * std::fmin(1.f, dt * 3.f);
	else a.panic = std::fmax(0.f, a.panic - dt * (0.03f + 0.05f * calm));

	a.anger = std::fmax(0.f, a.anger - dt * 0.015f);
	if (a.mate >= 0 && _alive(a.mate) && (_a[a.mate].flags & F_WOUNDED) && a.pos.distance_to(_a[a.mate].pos) < 25.f)
		a.anger = std::fmin(1.f, a.anger + dt * 0.05f * a.traits[T_temper]);
	a.grief = std::fmax(0.f, a.grief - dt * 0.0015f);
	const bool noise = _now - a.heard_t < 20.0 || _now - a.scream_t < 10.0;
	const float ct = clamp01((noise ? 0.6f : 0.f) + (a.injured >= 0 ? 0.4f : 0.f) + (_now - a.body_t < 60.0 ? 0.4f : 0.f)) * (0.3f + a.traits[T_nosy]) * (1.f - a.fear * 0.7f);
	a.curiosity += (ct - a.curiosity) * std::fmin(1.f, dt * 0.8f);
	a.shock = std::fmax(0.f, a.shock - dt * 0.006f * (0.5f + stoic));
	a.stress = clamp01(a.stress + dt * (a.fear * 0.02f - 0.003f));
	for (int k = 0; k < 4; ++k) a.spots[k].weight = std::fmax(0.f, a.spots[k].weight - dt * 0.004f);
}

void G2Brain::_request(int i, int ctx, float cool) {
	Agent &a = _a[i];
	if (_now < a.req_until && ctx != C_WOUNDED) return;
	a.req_until = _now + cool;
	_requests.push_back(i);
	_requests.push_back(ctx);
}

void G2Brain::_triggers(int i) {
	Agent &a = _a[i];
	if (a.kind != K_CIVILIAN || !(a.flags & F_ALIVE) || (a.flags & F_DOWN)) return;
	const bool moving_on = !(a.flags & (F_FLEE | F_COWER | F_FIGHT | F_BUSY | F_HIDING));
	if (a.wound != W_NONE && (a.flags & F_WOUNDED)) {
		if (_now > a.wound_next) {
			a.wound_next = _now + 6.0 + 5.0 * _rng.f();
			_request(i, C_WOUNDED, 0.f);
		}
		return;
	}
	if (a.flags & F_BUSY) return;

	if (moving_on && a.crowd_fleeing > 0.2f && a.panic > 0.45f) {
		_request(i, C_DANGER, 6.f);
		return;
	}

	if (moving_on && a.injured >= 0 && a.injured != a.injured_asked && a.injured_d < 16.f) {
		a.injured_asked = a.injured;
		_request(i, C_INJURED, 4.f);
		return;
	}

	if (moving_on && _quiet > 25.f && _now > a.after_next && (a.stress > 0.15f || a.grief > 0.2f || a.shock > 0.15f || a.bodies > 0)) {
		a.after_next = _now + 35.0 + 50.0 * _rng.f();
		_request(i, C_AFTER, 10.f);
		return;
	}

	if (moving_on && a.sees && a.recognises && !a.gun && a.player_d < 18.f && _now > a.recog_next) {
		a.recog_next = _now + 30.0 + 30.0 * _rng.f();
		_request(i, C_RECOGNISE, 8.f);
	}
}

void G2Brain::_think(int i, float dt) {
	Agent &a = _a[i];
	_thinks++;
	_thinks_last++;
	if (a.kind != K_CIVILIAN || !(a.flags & F_ALIVE)) return;
	_perceive(i, dt);
	_feel(i, dt);
	_triggers(i);
}

void G2Brain::tick(double delta) {
	const uint64_t t0 = Time::get_singleton()->get_ticks_usec();
	_now += delta;
	_ticks++;
	_thinks_last = 0;
	if (_ray.is_null()) {
		_ray.instantiate();
		_ray->set_collision_mask(WORLD_MASK);
	}
	_space = nullptr;
	if (is_inside_tree()) {
		Ref<World3D> w = get_world_3d();
		if (w.is_valid()) _space = w->get_direct_space_state();
	}
	_rays_left = _ray_budget;
	_grid();

	for (int k = 0; k < 6 && _classify_at < (int)_places.size() && _space; ++k, ++_classify_at) {
		Place &p = _places[_classify_at];
		if (p.classified) continue;
		p.classified = true;
		int walls = 0;
		uint32_t dirs = 0;
		for (int d = 0; d < 8; ++d) {
			const float ang = d * (float)3.14159265f / 4.f;
			const Vector3 from = p.at + Vector3(0, 0.8f, 0);
			const Vector3 to = from + Vector3(std::sin(ang), 0, std::cos(ang)) * 1.7f;
			if (!_clear(from, to)) {
				walls++;
				dirs |= 1u << d;
			}
		}
		if (walls > 0) p.tags |= P_COVER;
		const bool corner = ((dirs & 0x01) || (dirs & 0x10)) && ((dirs & 0x04) || (dirs & 0x40));
		if (corner) p.tags |= P_CORNER;
		if (walls == 0) p.tags |= P_OPEN;
	}
	const int n = (int)_a.size();
	int done = 0;
	int k = 0;
	for (; k < n && done < _max_thinks; ++k) {
		const int i = (_cursor + k) % n;
		Agent &a = _a[i];
		if (!(a.flags & F_ACTIVE) || _now < a.next) continue;
		const float dt = (float)std::fmin(3.0, _now - a.last);
		a.last = _now;
		_think(i, dt);
		done++;

		float every = a.player_d < 15.f ? 0.12f : a.player_d < 35.f ? 0.25f : a.player_d < 70.f ? 0.6f : 1.4f;
		if (!(a.flags & F_ONSCREEN) && a.player_d > 15.f) every *= 1.6f;
		if (a.flags & (F_FLEE | F_WOUNDED)) every *= 0.8f;
		a.next = _now + every * (0.85 + 0.3 * _rng.f());
	}
	if (n > 0) _cursor = (_cursor + k) % n;
	_usec += (int64_t)(Time::get_singleton()->get_ticks_usec() - t0);
}

int G2Brain::hear(int agent, int sound, const Vector3 &from, float scary) {
	if (agent < 0 || agent >= (int)_a.size()) return 2;
	Agent &a = _a[agent];
	const float d = from.distance_to(a.pos);
	const float reach = sound == S_BLAST ? 160.f : sound == S_SHOT ? 90.f : sound == S_SCREAM ? 30.f : 25.f;

	if (_ray.is_null()) {
		_ray.instantiate();
		_ray->set_collision_mask(WORLD_MASK);
	}
	_space = nullptr;
	if (is_inside_tree()) {
		Ref<World3D> w = get_world_3d();
		if (w.is_valid()) _space = w->get_direct_space_state();
	}

	const bool open = _clear(from + Vector3(0, 1.4f, 0), a.pos + Vector3(0, 1.6f, 0));
	_rays_left++;
	float power = clamp01(1.f - d / reach) * (open ? 1.f : 0.45f);
	if (a.flags & F_INDOORS) power *= 0.6f;
	const float calm = a.traits[T_calm], brave = a.traits[T_brave];
	a.sound_at = from;
	if (sound == S_SHOT || sound == S_BLAST) {
		int lately = 0;
		for (double t : a.shots)
			if (_now - t < 12.0) lately++;
		a.shots[a.shot_i] = _now;
		a.shot_i = (a.shot_i + 1) % 6;
		a.heard_t = _now;
		a.heard_power = std::fmax(power, sound == S_BLAST ? 0.9f : 0.f);
		_spot(agent, from, 0.6f + power);
		if (!a.threat_valid || power > 0.5f) {
			a.threat_at = from;
			a.threat_valid = true;
		}
		a.fear = std::fmax(a.fear, power * (0.7f + 0.3f * (1.f - calm)) * (lately > 0 ? 1.4f : 1.f));
		if (sound == S_BLAST) return 2;
		if (lately == 0 && a.fear < 0.35f && (d > 15.f + calm * 8.f || !open)) return 1;
		if (power < 0.04f) return 0;
		return 2;
	}

	a.scream_t = sound == S_SCREAM ? _now : a.scream_t;
	a.curiosity = std::fmin(1.f, a.curiosity + 0.4f * power * (0.4f + a.traits[T_nosy]));
	a.fear = std::fmax(a.fear, a.fear + 0.2f * power * (1.2f - brave));
	if (power < 0.03f) return 0;
	return _rng.f() < scary * (1.2f - brave) * (0.6f + a.fear) ? 2 : 1;
}

void G2Brain::_blackboard(int i) {
	const Agent &a = _a[i];
	float *in = _in;
	for (int k = 0; k < I_COUNT; ++k) in[k] = 0.f;
	in[I_fear] = a.fear;
	in[I_panic] = a.panic;
	in[I_anger] = a.anger;
	in[I_grief] = a.grief;
	in[I_curiosity] = a.curiosity;
	in[I_shock] = a.shock;
	in[I_stress] = a.stress;
	const double since = _now - std::fmax(a.seen_t, a.heard_t);
	in[I_threat_known] = a.threat_valid ? 1.f - smooth(30.f, 120.f, (float)since) : 0.f;
	in[I_threat_seen] = _now - a.seen_t < 2.0 ? 1.f : 0.f;
	float td = 1e9f;
	if (a.threat_valid || !_players.empty()) td = a.pos.distance_to(_threat_of(i));
	in[I_threat_near] = in[I_threat_known] > 0.f || in[I_threat_seen] > 0.f ? 1.f - smooth(2.f, 40.f, td) : 0.f;
	in[I_threat_far] = smooth(12.f, 40.f, td);
	in[I_aimed] = a.aimed;
	in[I_gun_seen] = a.sees && a.gun ? 1.f : 0.f;
	in[I_recognised] = a.recognises ? 1.f : 0.f;
	in[I_bloody_player] = a.sees ? clamp01(a.bloody * 1.5f) : 0.f;
	in[I_heard] = 1.f - smooth(2.f, 15.f, (float)(_now - a.heard_t));
	int shots = 0;
	for (double t : a.shots)
		if (_now - t < 15.0) shots++;
	in[I_shots] = clamp01(shots / 5.f);
	in[I_scream_near] = 1.f - smooth(1.f, 8.f, (float)(_now - a.scream_t));
	in[I_bodies] = clamp01(a.bodies / 3.f);
	in[I_body_near] = a.body_who >= 0 && !_alive(a.body_who) ? 1.f - smooth(2.f, 12.f, a.pos.distance_to(_a[a.body_who].pos)) : 0.f;
	in[I_fresh_death] = 1.f - smooth(2.f, 20.f, (float)(_now - a.death_t));
	in[I_injured_near] = a.injured >= 0 ? 1.f - smooth(3.f, 20.f, a.injured_d) : 0.f;
	in[I_bystanders] = clamp01(a.bystanders / 5.f);
	const bool mate = a.mate >= 0;
	in[I_has_mate] = mate && _alive(a.mate) ? 1.f : 0.f;
	in[I_mate_near] = mate && _alive(a.mate) && _a[a.mate].pos.distance_to(a.pos) < 25.f ? 1.f : 0.f;
	in[I_mate_hurt] = mate && _alive(a.mate) && (_a[a.mate].flags & F_WOUNDED) ? 1.f : 0.f;
	in[I_mate_dead] = mate && !_alive(a.mate) && a.mate_dead_known ? 1.f : 0.f;
	if (a.group >= 0) {
		int live = 0, fleeing = 0, missing = 0;
		for (size_t j = 0; j < _a.size(); ++j) {
			if ((int)j == i || _a[j].group != a.group || !_alive((int)j)) continue;
			live++;
			if (_a[j].flags & F_FLEE) fleeing++;
			if (_a[j].pos.distance_to(a.pos) > 30.f) missing++;
		}
		in[I_in_group] = live > 0 ? 1.f : 0.f;
		in[I_group_fleeing] = fleeing > 0 ? 1.f : 0.f;
		in[I_group_missing] = missing > 0 ? 1.f : 0.f;
	}
	in[I_leader] = a.leader ? 1.f : 0.f;
	in[I_rel_couple] = a.rel == R_COUPLE;
	in[I_rel_friends] = a.rel == R_FRIENDS;
	in[I_rel_cowork] = a.rel == R_COWORK;
	in[I_rel_family] = a.rel == R_FAMILY;
	in[I_crowd_fleeing] = a.crowd_fleeing;
	in[I_crowd_dense] = a.crowd_dense;
	in[I_alone] = a.alone ? 1.f : 0.f;
	float cover = 1e9f, car = 1e9f, lawn = 1e9f, exit = 1e9f;
	for (const Place &p : _places) {
		const float d2 = p.at.distance_squared_to(a.pos);
		if ((p.tags & P_COVER) && d2 < cover) cover = d2;
		if ((p.tags & P_CAR) && d2 < car) car = d2;
		if ((p.tags & P_LAWN) && d2 < lawn) lawn = d2;
		if ((p.tags & P_EXIT) && d2 < exit) exit = d2;
	}
	in[I_cover_near] = cover < 15.f * 15.f;
	in[I_car_near] = car < 20.f * 20.f;
	in[I_lawn_near] = lawn < 20.f * 20.f;
	in[I_exit_near] = exit < 45.f * 45.f;
	in[I_police] = _police;
	in[I_police_near] = a.police_near > 0;
	for (const Vector3 &m : _memorials)
		if (m.distance_to(a.pos) < 40.f) in[I_memorial_near] = 1.f;
	float scene = 0.f;
	for (const Spot &s : a.spots) scene = std::fmax(scene, s.weight);
	in[I_scene_known] = scene > 0.3f;
	in[I_indoors] = (a.flags & F_INDOORS) != 0;
	in[I_has_home] = (a.flags & F_HOME) != 0;
	in[I_night] = _night;
	in[I_rain] = _rain;
	in[I_solo] = _solo;
	in[I_quiet] = smooth(0.f, 60.f, _quiet);
	in[I_shaken] = clamp01(std::fmax(a.stress * 1.5f, std::fmax(a.shock, a.grief)));
	in[I_wary] = clamp01(std::fmax(std::fmax(in[I_recognised] * in[I_threat_seen], in[I_gun_seen] * (1.f - in[I_threat_far])), in[I_shaken] * 0.7f));
	in[I_wounded] = a.wound != W_NONE && (a.flags & F_WOUNDED);
	in[I_w_arm] = a.wound == W_ARM;
	in[I_w_leg] = a.wound == W_LEG;
	in[I_w_belly] = a.wound == W_BELLY;
	in[I_w_chest] = a.wound == W_CHEST;
	in[I_w_neck] = a.wound == W_NECK;
	in[I_w_head] = a.wound == W_HEAD;
	in[I_w_left] = a.side == 1;
	in[I_bleeding] = clamp01(a.bleed / 30.f);
	const bool crawl = (a.flags & F_CRAWL) != 0;
	in[I_crawling] = crawl;
	in[I_mobile] = crawl ? 0.15f : a.wound == W_LEG ? 0.5f : a.wound != W_NONE ? 0.8f : 1.f;
	in[I_hp] = a.hp;
	for (int k = 0; k < 8; ++k) in[I_bored + k] = clamp01(a.needs[k]);
	in[I_smoker] = a.needs[8] > 0.5f;
	in[I_near_player] = a.player_d < 4.f;
	in[I_random] = _rng.f();
}

int G2Brain::_mode_of(int i, int ctx) const {
	const Agent &a = _a[i];
	const bool hurt = a.wound != W_NONE && (a.flags & F_WOUNDED);
	switch (ctx) {
		case C_IDLE: return (a.stress > 0.2f || a.grief > 0.2f) && _quiet > 20.f ? M_AFTER : M_CALM;
		case C_DANGER: return hurt ? M_WOUNDED : M_DANGER;
		case C_GROUP: return hurt ? M_WOUNDED : M_DANGER;
		case C_ALERT: return M_ALERT;
		case C_WOUNDED: return M_WOUNDED;
		case C_AFTER: return M_AFTER;
		case C_RECOGNISE: return M_CALM;
		case C_BODY: return a.fear > 0.75f || _quiet < 10.f ? M_DANGER : M_AFTER;
		case C_INJURED: return _quiet < 8.f && a.fear > 0.6f ? M_DANGER : M_AFTER;
		default: break;
	}
	if (hurt) return M_WOUNDED;
	if (a.fear > 0.55f || a.panic > 0.45f || (a.sees && a.gun && a.player_d < 15.f)) return M_DANGER;
	if (_now - a.heard_t < 12.0 || _now - a.scream_t < 6.0 || a.curiosity > 0.5f) return M_ALERT;
	if (a.stress > 0.15f || a.grief > 0.2f || a.bodies > 0) return M_AFTER;
	return M_CALM;
}

static float pick_weight(float s) { return s * std::sqrt(s); }

int G2Brain::_pick(int i, int fam_only, int axis_only, int value_only, int ctx) {
	if (_lib.is_null() || _lib->behaviours.empty()) return -1;
	Agent &a = _a[i];
	_blackboard(i);
	const int mode = _mode_of(i, ctx);
	a.mode = mode;
	const int nf = (int)_lib->families.size();
	_fam_score.assign(nf, 0.f);
	const Lib::Archetype &arch = _lib->archetypes[a.archetype % _lib->archetypes.size()];
	float total = 0.f;
	for (int f = 0; f < nf; ++f) {
		const Lib::Family &fam = _lib->families[f];
		if (fam_only >= 0 ? f != fam_only : (!(fam.modes & (1u << mode)) || !(fam.ctx & (1u << ctx)))) continue;
		float s = fam.s.eval(_in, a.traits);
		if (s <= 0.f) continue;
		s *= f < (int)arch.fam.size() ? arch.fam[f] : 1.f;
		s *= 0.6f + hashf(a.seed, 101u, (uint32_t)f);
		if (a.fam_hist[0] == f) s *= 0.45f;
		if (a.fam_hist[1] == f) s *= 0.75f;
		s *= 0.8f + 0.4f * _rng.f();
		_fam_score[f] = pick_weight(s);
		total += _fam_score[f];
	}
	for (int tries = 0; tries < 4 && total > 0.f; ++tries) {
		float roll = _rng.f() * total;
		int f = -1;
		for (int k = 0; k < nf; ++k) {
			if (_fam_score[k] <= 0.f) continue;
			roll -= _fam_score[k];
			f = k;
			if (roll <= 0.f) break;
		}
		if (f < 0) break;
		const Lib::Family &fam = _lib->families[f];

		for (size_t ax = 0; ax < fam.axes.size(); ++ax) {
			const Lib::Axis &axis = fam.axes[ax];
			for (size_t v = 0; v < axis.values.size() && v < (size_t)MAX_VALUES; ++v) {
				float s = axis.values[v].s.eval(_in, a.traits);
				if ((int)ax == axis_only && (int)v != value_only) s = 0.f;
				s *= 0.5f + hashf(a.seed, (uint32_t)(f * 31 + ax), (uint32_t)v);
				_axis_score[ax][v] = s;
			}
		}
		_beh_score.assign(fam.count, 0.f);
		float sum = 0.f;
		for (int b = 0; b < fam.count; ++b) {
			const Lib::Behaviour &be = _lib->behaviours[fam.first + b];
			float s = 1.f;
			for (size_t ax = 0; ax < fam.axes.size() && s > 0.f; ++ax) s *= _axis_score[ax][be.v[ax]];
			if (s <= 0.f) continue;
			for (int h = 0; h < 3; ++h)
				if (a.beh_hist[h] == fam.first + b) s *= 0.15f;
			_beh_score[b] = s;
			sum += s;
		}
		if (sum <= 0.f) {
			total -= _fam_score[f];
			_fam_score[f] = 0.f;
			continue;
		}
		float roll2 = _rng.f() * sum;
		int pick = -1;
		for (int b = 0; b < fam.count; ++b) {
			if (_beh_score[b] <= 0.f) continue;
			roll2 -= _beh_score[b];
			pick = b;
			if (roll2 <= 0.f) break;
		}
		if (pick < 0) continue;
		const int id = fam.first + pick;
		a.fam_hist[2] = a.fam_hist[1];
		a.fam_hist[1] = a.fam_hist[0];
		a.fam_hist[0] = f;
		a.beh_hist[2] = a.beh_hist[1];
		a.beh_hist[1] = a.beh_hist[0];
		a.beh_hist[0] = id;
		a.current = id;
		a.since = _now;
		int other = -1;
		a.target = _resolve(i, _lib->behaviours[id], other);
		a.other = other;
		_decisions++;
		return id;
	}
	return -1;
}

int G2Brain::decide(int agent, int ctx) {
	if (agent < 0 || agent >= (int)_a.size()) return -1;
	return _pick(agent, -1, -1, -1, ctx < 0 || ctx >= C_COUNT ? C_AUTO : ctx);
}

int G2Brain::decide_in(int agent, const String &family, const String &axis, const String &value) {
	if (agent < 0 || agent >= (int)_a.size() || _lib.is_null()) return -1;
	const int f = _lib->find_family(family);
	if (f < 0) return -1;
	int ax = -1, v = -1;
	const Lib::Family &fam = _lib->families[f];
	for (size_t k = 0; k < fam.axes.size(); ++k)
		if (fam.axes[k].name == axis) {
			ax = (int)k;
			for (size_t j = 0; j < fam.axes[k].values.size(); ++j)
				if (fam.axes[k].values[j].key == value) v = (int)j;
		}
	return _pick(agent, f, ax, v, C_GROUP);
}

Vector3 G2Brain::_away(int i, const Vector3 &from, float lo, float hi, uint32_t tags, bool need_cover) {
	const Agent &a = _a[i];
	Vector3 best = a.pos;
	float top = -1e9f;
	const int np = (int)_places.size();
	if (np == 0) return a.pos + (a.pos - from).normalized() * 15.f;
	Vector3 to_threat = from - a.pos;
	to_threat.y = 0;
	const float threat_d = to_threat.length();
	if (threat_d > 0.01f) to_threat /= threat_d;
	const int tries = tags ? np : (np < 40 ? np : 40);
	int rays = need_cover ? 6 : 0;
	for (int t = 0; t < tries; ++t) {
		const Place &p = _places[tags ? t : (int)(_rng.next() % np)];
		if (tags && !(p.tags & tags)) continue;
		Vector3 off = p.at - a.pos;
		off.y = 0;
		const float d = off.length();
		if (d < lo || d > hi || std::fabs(p.at.y - a.pos.y) > 1.2f) continue;
		const float toward = threat_d > 0.01f && d > 0.01f ? (off / d).dot(to_threat) : 0.f;
		if (toward > 0.45f && threat_d < 40.f) continue;
		float s = p.at.distance_to(from) - 0.35f * d - toward * 10.f;
		for (const Spot &sp : a.spots)
			if (sp.weight > 0.2f) s -= std::fmax(0.f, 12.f - p.at.distance_to(sp.at)) * sp.weight;
		if (p.at.distance_to(from) < 7.f) s -= 40.f;
		if (s <= top) continue;
		if (need_cover) {
			if (rays <= 0 || _rays_left <= 0) continue;
			rays--;
			if (_clear(from + Vector3(0, 1.6f, 0), p.at + Vector3(0, 0.7f, 0))) continue;
		}
		top = s;
		best = p.at;
	}
	return best;
}

Vector3 G2Brain::_resolve(int i, const Lib::Behaviour &b, int &other) {
	Agent &a = _a[i];
	const Vector3 threat = _threat_of(i);
	Vector3 at = a.pos;
	other = -1;
	a.focus = threat;
	auto standoff = [&](const Vector3 &p) -> Vector3 {
		a.focus = p;
		if (b.near <= 0.f) return p;
		Vector3 off = a.pos - p;
		off.y = 0;
		if (off.length() < 0.01f) off = Vector3(1, 0, 0);
		return p + off.normalized() * b.near;
	};
	switch (b.target) {
		case TG_here: at = a.pos; break;
		case TG_away:
		case TG_zigzag:
		case TG_home: at = _away(i, threat, 10.f, 50.f, 0, false); break;
		case TG_exit: {
			at = _away(i, threat, 8.f, 80.f, P_EXIT, false);
			if (at == a.pos) at = _away(i, threat, 10.f, 50.f, 0, false);
		} break;
		case TG_cover:
		case TG_cover_car:
		case TG_corner:
		case TG_lawn:
		case TG_along_wall:
		case TG_door: {
			const uint32_t tag = b.target == TG_cover_car ? P_CAR : b.target == TG_corner ? P_CORNER : b.target == TG_lawn ? P_LAWN :
					b.target == TG_door ? P_DOOR : P_COVER;
			at = _away(i, threat, b.target == TG_along_wall ? 8.f : 2.f, b.target == TG_along_wall ? 40.f : 26.f, tag, b.target != TG_along_wall);
			if (at == a.pos && tag != P_COVER) at = _away(i, threat, 2.f, 26.f, P_COVER, true);
			if (at == a.pos) at = _away(i, threat, 10.f, 50.f, 0, false);
		} break;
		case TG_mate:
		case TG_mate_body:
			if (a.mate >= 0) {
				other = a.mate;
				at = standoff(_a[a.mate].pos);
			} else at = _away(i, threat, 10.f, 50.f, 0, false);
			break;
		case TG_group:
		case TG_leader: {
			Vector3 sum;
			int n = 0, lead = -1;
			for (size_t j = 0; j < _a.size(); ++j) {
				if ((int)j == i || a.group < 0 || _a[j].group != a.group || !_alive((int)j)) continue;
				if (_a[j].leader) lead = (int)j;
				sum += _a[j].pos;
				n++;
			}
			if (b.target == TG_leader && lead >= 0) {
				other = lead;
				const Agent &l = _a[lead];
				Vector3 side = l.fwd.cross(Vector3(0, 1, 0)).normalized() * (b.near > 0.f ? b.near : 0.9f) * ((i & 1) ? 1.f : -1.f);
				at = ((l.flags & F_FLEE) ? l.target : l.pos) + side;
			} else if (n > 0) {
				at = sum / (float)n;
				other = lead;
			} else at = _away(i, threat, 10.f, 50.f, 0, false);
		} break;
		case TG_police: {
			float best = 1e9f;
			for (size_t j = 0; j < _a.size(); ++j)
				if (_a[j].kind == K_POLICE && (_a[j].flags & F_DUTY) && (_a[j].flags & F_ALIVE)) {
					const float d = _a[j].pos.distance_to(a.pos);
					if (d < best) {
						best = d;
						other = (int)j;
					}
				}
			at = other >= 0 ? standoff(_a[other].pos) : _away(i, threat, 10.f, 50.f, 0, false);
		} break;
		case TG_crowd: {
			Vector3 sum;
			int n = 0;
			G2_NEAR(a.pos, 18.f, {
				if (j != i && (_a[j].flags & F_FLEE) && (_a[j].flags & F_ALIVE)) {
					sum += _a[j].target;
					n++;
				}
			})
			at = n > 0 ? sum / (float)n + Vector3(_rng.range(-2.f, 2.f), 0, _rng.range(-2.f, 2.f)) : _away(i, threat, 10.f, 50.f, 0, false);
		} break;
		case TG_threat: at = standoff(threat); break;
		case TG_sound: at = standoff(a.sound_at != Vector3() ? a.sound_at : threat); break;
		case TG_scene: {
			float w = -1.f;
			Vector3 s = threat;
			for (const Spot &sp : a.spots)
				if (sp.weight > w) {
					w = sp.weight;
					s = sp.at;
				}
			at = standoff(s);
		} break;
		case TG_body:
			if (a.body_who >= 0) {
				other = a.body_who;
				at = standoff(_a[a.body_who].pos);
			}
			break;
		case TG_injured: {
			int who = a.injured;
			if (a.mate >= 0 && _alive(a.mate) && (_a[a.mate].flags & F_WOUNDED)) who = a.mate;
			if (who >= 0) {
				other = who;
				at = standoff(_a[who].pos);
			}
		} break;
		case TG_memorial: {
			float best = 1e9f;
			for (const Vector3 &m : _memorials)
				if (m.distance_to(a.pos) < best) {
					best = m.distance_to(a.pos);
					at = m;
				}
			at = standoff(at);
		} break;
		case TG_people: {
			int best = -1, most = 0;
			G2_NEAR(a.pos, 30.f, {
				if (j == i || !(_a[j].flags & F_ALIVE) || (_a[j].flags & F_FLEE)) continue;
				const int n = 1 + (_a[j].kind == K_POLICE ? 3 : 0) + (int)(_a[j].crowd_dense * 5.f);
				if (n > most) {
					most = n;
					best = j;
				}
			})
			if (best >= 0) {
				other = best;
				at = standoff(_a[best].pos);
			} else at = _away(i, threat, 10.f, 50.f, 0, false);
		} break;
		default: break;
	}
	return at;
}

Vector3 G2Brain::target_of(int agent) const { return agent >= 0 && agent < (int)_a.size() ? _a[agent].target : Vector3(); }
Vector3 G2Brain::focus_of(int agent) const { return agent >= 0 && agent < (int)_a.size() ? _a[agent].focus : Vector3(); }
int G2Brain::other_of(int agent) const { return agent >= 0 && agent < (int)_a.size() ? _a[agent].other : -1; }
int G2Brain::mode_of(int agent) const { return agent >= 0 && agent < (int)_a.size() ? _mode_of(agent, C_AUTO) : 0; }

PackedInt32Array G2Brain::take_requests() {
	PackedInt32Array out = _requests;
	_requests = PackedInt32Array();
	return out;
}

PackedFloat32Array G2Brain::feelings(int agent) const {
	PackedFloat32Array out;
	if (agent < 0 || agent >= (int)_a.size()) return out;
	const Agent &a = _a[agent];
	out.resize(7);
	out.set(0, a.fear);
	out.set(1, a.panic);
	out.set(2, a.anger);
	out.set(3, a.grief);
	out.set(4, a.curiosity);
	out.set(5, a.shock);
	out.set(6, a.stress);
	return out;
}

String G2Brain::archetype_of(int agent) const {
	if (agent < 0 || agent >= (int)_a.size() || _lib.is_null() || _lib->archetypes.empty()) return "";
	return _lib->archetypes[_a[agent].archetype % _lib->archetypes.size()].name;
}

String G2Brain::describe(int agent) const {
	if (agent < 0 || agent >= (int)_a.size()) return "";
	const Agent &a = _a[agent];
	String s = archetype_of(agent) + String(" ") + MODE_NAMES[_mode_of(agent, C_AUTO)];
	s += vformat(" fear %.2f panic %.2f anger %.2f grief %.2f curious %.2f shock %.2f stress %.2f", a.fear, a.panic, a.anger, a.grief, a.curiosity, a.shock, a.stress);
	if (a.recognises) s += " knows-who";
	if (a.bodies) s += vformat(" bodies %d", a.bodies);
	if (a.current >= 0 && _lib.is_valid() && a.current < _lib->size()) s += String(" -> ") + _lib->behaviours[a.current].name;
	return s;
}

Dictionary G2Brain::stats() const {
	Dictionary d;
	d["agents"] = (int)_a.size();
	d["places"] = (int)_places.size();
	d["thinks"] = _thinks;
	d["thinks_last_tick"] = _thinks_last;
	d["decisions"] = _decisions;
	d["rays"] = _rays;
	d["ticks"] = _ticks;
	d["usec_total"] = _usec;
	d["usec_per_tick"] = _ticks ? (double)_usec / (double)_ticks : 0.0;
	d["behaviours"] = _lib.is_valid() ? _lib->size() : 0;
	return d;
}
