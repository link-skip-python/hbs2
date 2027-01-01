#pragma once

#include "ai_library.h"

#include <godot_cpp/classes/node3d.hpp>
#include <godot_cpp/classes/physics_ray_query_parameters3d.hpp>
#include <godot_cpp/variant/packed_float32_array.hpp>
#include <godot_cpp/variant/packed_int32_array.hpp>
#include <godot_cpp/variant/packed_vector3_array.hpp>

#include <vector>

namespace godot {

class PhysicsDirectSpaceState3D;

class G2Brain : public Node3D {
	GDCLASS(G2Brain, Node3D)

public:
	enum Flag {
		F_ALIVE = 1, F_ACTIVE = 2, F_FLEE = 4, F_COWER = 8, F_SCREAM = 16, F_ONSCREEN = 32, F_INDOORS = 64, F_DUTY = 128,
		F_WOUNDED = 256, F_CRAWL = 512, F_FIGHT = 1024, F_FILM = 2048, F_PHONE = 4096, F_HIDING = 8192, F_DOWN = 16384,
		F_HOME = 32768, F_BUSY = 65536
	};
	enum Kind { K_CIVILIAN = 0, K_POLICE = 1 };
	enum Rel { R_NONE = 0, R_COUPLE = 1, R_FRIENDS = 2, R_COWORK = 3, R_FAMILY = 4 };
	enum Sound { S_SHOT = 0, S_SCREAM = 1, S_NOISE = 2, S_BLAST = 3 };
	enum Wound { W_NONE = 0, W_ARM, W_LEG, W_BELLY, W_CHEST, W_NECK, W_HEAD };

	struct Spot {
		Vector3 at;
		float weight = 0.f;
		double t = -1e9;
	};
	struct Agent {
		int kind = K_CIVILIAN;
		Vector3 pos, fwd = Vector3(0, 0, -1);
		uint32_t flags = 0, was = 0;
		float hp = 1.f, bleed = 0.f;
		float traits[g2ai::T_COUNT] = {};
		int archetype = 0;
		uint32_t seed = 0;
		float nerves = 1.f;

		float fear = 0, panic = 0, anger = 0, grief = 0, curiosity = 0, shock = 0, stress = 0;
		float needs[9] = {};

		double seen_t = -1e9, heard_t = -1e9, scream_t = -1e9, death_t = -1e9, body_t = -1e9;
		Vector3 threat_at, sound_at, body_at;
		bool threat_valid = false, sees = false, recognises = false, mate_dead_known = false, gun = false;
		float heard_power = 0.f, aimed = 0.f, bloody = 0.f;
		double shots[6] = { -1e9, -1e9, -1e9, -1e9, -1e9, -1e9 };
		int shot_i = 0;
		int known[16];
		int known_n = 0, bodies = 0, body_who = -1;
		int injured = -1, injured_asked = -1, bystanders = 0;
		float injured_d = 1e9f;
		Spot spots[4];
		double last_death_seen = -1e9;

		int mate = -1, group = -1, rel = R_NONE;
		bool leader = false;

		int wound = W_NONE, side = 0;

		double next = 0, last = 0, req_until = 0, wound_next = 0, after_next = 0, recog_next = 0;
		float crowd_fleeing = 0, crowd_dense = 0, player_d = 1e9f;
		int alone = 1, police_near = 0;
		int fam_hist[3] = { -1, -1, -1 }, beh_hist[3] = { -1, -1, -1 };
		int current = -1;
		double since = 0;
		Vector3 target, focus;
		int other = -1;
		int mode = g2ai::M_CALM;
	};
	struct Place {
		Vector3 at;
		uint32_t tags = 0;
		bool classified = false;
	};
	struct Player {
		Vector3 at, dir;
		bool gun = false, aiming = false;
		float bloody = 0.f;
		int weapon = -1;
	};
	struct Death {
		Vector3 at;
		double t = -1e9;
		int who = -1;
	};

private:
	Ref<G2BehaviourLibrary> _lib;
	std::vector<Agent> _a;
	std::vector<Place> _places;
	std::vector<Player> _players;
	std::vector<Vector3> _memorials;
	Death _deaths[16];
	int _death_i = 0;
	g2ai::Rng _rng;
	double _now = 0.0;
	bool _night = false, _rain = false, _solo = true, _police = false;
	float _quiet = 1e6f;
	int _cursor = 0, _classify_at = 0;
	int _rays_left = 0;
	PackedInt32Array _requests;
	Ref<PhysicsRayQueryParameters3D> _ray;
	PhysicsDirectSpaceState3D *_space = nullptr;

	static constexpr int GRID = 1024;
	static constexpr float CELL = 4.f;
	int _head[GRID];
	std::vector<int> _next;

	std::vector<float> _fam_score, _beh_score;
	static constexpr int MAX_VALUES = 192;
	float _axis_score[8][MAX_VALUES];
	float _in[g2ai::I_COUNT];

	int64_t _thinks = 0, _decisions = 0, _rays = 0, _usec = 0, _ticks = 0;
	int _thinks_last = 0;
	int _max_thinks = 48, _ray_budget = 64;

	static int _cell(float x, float z);
	bool _clear(const Vector3 &from, const Vector3 &to);
	void _grid();
	void _think(int i, float dt);
	void _perceive(int i, float dt);
	void _feel(int i, float dt);
	void _triggers(int i);
	void _request(int i, int ctx, float cool);
	void _blackboard(int i);
	int _mode_of(int i, int ctx) const;
	int _pick(int i, int fam_only, int axis, int value, int ctx);
	Vector3 _resolve(int i, const G2BehaviourLibrary::Behaviour &b, int &other);
	Vector3 _away(int i, const Vector3 &from, float lo, float hi, uint32_t tags, bool need_cover);
	Vector3 _threat_of(int i) const;
	int _nearest_player(const Vector3 &at, float &d) const;
	void _spot(int i, const Vector3 &at, float w);
	int _choose_archetype(const Agent &a);
	bool _alive(int j) const { return j >= 0 && j < (int)_a.size() && (_a[j].flags & F_ALIVE); }
	bool _active(int j) const { return j >= 0 && j < (int)_a.size() && (_a[j].flags & F_ACTIVE); }

protected:
	static void _bind_methods();

public:
	G2Brain();

	int load_library(const String &dir);
	Ref<G2BehaviourLibrary> get_library() const { return _lib; }

	int add_agent(int kind, const PackedFloat32Array &traits, int seed);
	int agent_count() const { return (int)_a.size(); }
	void set_relation(int a, int b, int rel);
	void set_group(int agent, int group, bool leader, int rel);
	PackedInt32Array group_members(int agent) const;
	void add_place(const Vector3 &at, int tags);
	void tag_places(const Vector3 &at, float radius, int tags);
	int place_count() const { return (int)_places.size(); }
	void set_memorials(const PackedVector3Array &at);
	void set_world(bool night, bool rain, bool solo, float quiet_for, bool police);
	void set_players(const Array &armed);

	void update(const PackedVector3Array &pos, const PackedFloat32Array &info, const PackedInt32Array &flags);
	void set_needs(int agent, const PackedFloat32Array &needs);
	void set_wound(int agent, int region, int side);

	int hear(int agent, int sound, const Vector3 &from, float scary);
	void note(int agent, const String &what);
	void tick(double delta);

	int decide(int agent, int ctx);
	int decide_in(int agent, const String &family, const String &axis, const String &value);
	Vector3 target_of(int agent) const;
	Vector3 focus_of(int agent) const;
	int other_of(int agent) const;
	int mode_of(int agent) const;
	PackedInt32Array take_requests();
	PackedFloat32Array feelings(int agent) const;
	String archetype_of(int agent) const;
	String describe(int agent) const;
	Dictionary stats() const;
	void set_budget(int thinks_per_tick, int rays_per_tick);
};

}
