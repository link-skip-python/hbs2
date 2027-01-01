#pragma once

#include "ai_defs.h"

#include <godot_cpp/classes/ref_counted.hpp>
#include <godot_cpp/variant/dictionary.hpp>
#include <godot_cpp/variant/packed_string_array.hpp>
#include <godot_cpp/variant/string.hpp>

#include <string>
#include <unordered_map>
#include <vector>

namespace godot {

class G2BehaviourLibrary : public RefCounted {
	GDCLASS(G2BehaviourLibrary, RefCounted)

public:
	struct Consid {
		int input = 0;
		int curve = g2ai::CV_RISE;
		float a = 0, b = 1, floor = 0;
	};
	struct Scorer {
		float w = 1.f;
		std::vector<Consid> c;
		std::vector<std::pair<int, float>> traits;
		float eval(const float *in, const float *traits_) const;
	};
	struct Value {
		String key;
		Scorer s;
		Dictionary set;
	};
	struct Axis {
		String name;
		std::vector<Value> values;
	};
	struct Rule {
		int if_axis = -1;
		std::vector<int> if_vals;
		int only_axis = -1;
		std::vector<int> only_vals;
		bool forbid = false;
	};
	struct Family {
		String id, exec, file;
		uint32_t modes = 0, ctx = 0xFFFFFFFF;
		Scorer s;
		Dictionary fixed;
		std::vector<Axis> axes;
		std::vector<Rule> rules;
		int first = 0, count = 0, made = 0, dropped = 0, same = 0;
	};
	struct Behaviour {
		int family = 0;
		uint8_t v[8] = {};
		String name;
		String exec, clip, gait, look, voice, then, wound;
		int target = g2ai::TG_here;
		float near = 0.f;
		float dur_lo = 4.f, dur_hi = 10.f;
	};
	struct Archetype {
		String name;
		std::vector<std::pair<int, float>> traits;
		Dictionary fam_raw;
		std::vector<float> fam;
	};

	std::vector<Family> families;
	std::vector<Behaviour> behaviours;
	std::vector<Archetype> archetypes;
	Dictionary nears;
	PackedStringArray problems;

protected:
	static void _bind_methods();

private:
	bool _scorer(const Variant &w, const Variant &s, const Variant &t, Scorer &out, const String &where);
	void _family(const Dictionary &d, const String &file);
	void _generate(int fi);
	float _near(const Variant &v) const;
	std::unordered_map<std::string, int> _seen;

public:

	int load(const String &dir);
	int size() const { return (int)behaviours.size(); }

	Dictionary report() const;

	PackedStringArray listing() const;
	Dictionary behaviour(int i) const;
	int family_of(int i) const { return i >= 0 && i < (int)behaviours.size() ? behaviours[i].family : -1; }
	int find_family(const String &id) const;
	PackedStringArray problem_list() const { return problems; }
};

}
