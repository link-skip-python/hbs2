#include "ai_library.h"

#include <godot_cpp/classes/dir_access.hpp>
#include <godot_cpp/classes/file_access.hpp>
#include <godot_cpp/classes/json.hpp>
#include <godot_cpp/core/class_db.hpp>
#include <godot_cpp/variant/utility_functions.hpp>

#include <algorithm>
#include <string>
#include <unordered_map>

using namespace godot;
using namespace g2ai;

void G2BehaviourLibrary::_bind_methods() {
	ClassDB::bind_method(D_METHOD("load", "dir"), &G2BehaviourLibrary::load);
	ClassDB::bind_method(D_METHOD("size"), &G2BehaviourLibrary::size);
	ClassDB::bind_method(D_METHOD("report"), &G2BehaviourLibrary::report);
	ClassDB::bind_method(D_METHOD("listing"), &G2BehaviourLibrary::listing);
	ClassDB::bind_method(D_METHOD("behaviour", "index"), &G2BehaviourLibrary::behaviour);
	ClassDB::bind_method(D_METHOD("family_of", "index"), &G2BehaviourLibrary::family_of);
	ClassDB::bind_method(D_METHOD("find_family", "id"), &G2BehaviourLibrary::find_family);
	ClassDB::bind_method(D_METHOD("problem_list"), &G2BehaviourLibrary::problem_list);
}

float G2BehaviourLibrary::Scorer::eval(const float *in, const float *tr) const {
	float v = w;
	for (const Consid &k : c) {
		const float x = in[k.input];
		float f = 1.f;
		switch (k.curve) {
			case CV_RISE: f = smooth(k.a, k.b, x); break;
			case CV_FALL: f = 1.f - smooth(k.a, k.b, x); break;
			case CV_BAND: f = (x >= k.a && x <= k.b) ? 1.f : 0.f; break;
			case CV_IS: f = x >= 0.5f ? 1.f : 0.f; break;
			case CV_NOT: f = x < 0.5f ? 1.f : 0.f; break;
		}
		v *= k.floor + (1.f - k.floor) * f;
		if (v <= 0.f) return 0.f;
	}
	if (tr) {
		for (const auto &t : traits) {
			const float f = 1.f + t.second * (2.f * tr[t.first] - 1.f);
			v *= f < 0.05f ? 0.05f : f;
		}
	}
	return v;
}

bool G2BehaviourLibrary::_scorer(const Variant &w, const Variant &s, const Variant &t, Scorer &out, const String &where) {
	out.w = w.get_type() == Variant::NIL ? 1.f : (float)w;
	if (s.get_type() == Variant::ARRAY) {
		const Array list = s;
		for (int i = 0; i < list.size(); ++i) {
			const Array one = list[i];
			if (one.size() < 2) {
				problems.push_back(where + String(": a consideration needs [input, curve, ...]"));
				continue;
			}
			Consid k;
			const String in = one[0];
			k.input = index_of(INPUT_NAMES, I_COUNT, in);
			if (k.input < 0) {
				problems.push_back(where + String(": unknown input '") + in + String("'"));
				continue;
			}
			const String curve = one[1];
			static const char *const CURVES[] = { "rise", "fall", "band", "is", "not" };
			k.curve = index_of(CURVES, 5, curve);
			if (k.curve < 0) {
				problems.push_back(where + String(": unknown curve '") + curve + String("'"));
				continue;
			}
			if (k.curve == CV_IS || k.curve == CV_NOT) {
				k.floor = one.size() > 2 ? (float)one[2] : 0.f;
			} else {
				k.a = one.size() > 2 ? (float)one[2] : 0.f;
				k.b = one.size() > 3 ? (float)one[3] : 1.f;
				k.floor = one.size() > 4 ? (float)one[4] : 0.f;
			}
			out.c.push_back(k);
		}
	}
	if (t.get_type() == Variant::DICTIONARY) {
		const Dictionary d = t;
		const Array keys = d.keys();
		for (int i = 0; i < keys.size(); ++i) {
			const String name = keys[i];
			const int ti = index_of(TRAIT_NAMES, T_COUNT, name);
			if (ti < 0) {
				problems.push_back(where + String(": unknown trait '") + name + String("'"));
				continue;
			}
			out.traits.push_back({ ti, (float)d[keys[i]] });
		}
	}
	return true;
}

float G2BehaviourLibrary::_near(const Variant &v) const {
	if (v.get_type() == Variant::FLOAT || v.get_type() == Variant::INT) return (float)v;
	if (v.get_type() == Variant::STRING && nears.has(v)) return (float)nears[v];
	return 0.f;
}

int G2BehaviourLibrary::find_family(const String &id) const {
	for (size_t i = 0; i < families.size(); ++i)
		if (families[i].id == id) return (int)i;
	return -1;
}

void G2BehaviourLibrary::_family(const Dictionary &d, const String &file) {
	Family f;
	f.id = d.get("id", "");
	f.exec = d.get("exec", "act");
	f.file = file;
	const String where = file + String(":") + f.id;
	if (f.id.is_empty()) {
		problems.push_back(file + String(": a family without an id"));
		return;
	}
	const Array modes = d.get("modes", Array());
	for (int i = 0; i < modes.size(); ++i) {
		const int m = index_of(MODE_NAMES, M_COUNT, String(modes[i]));
		if (m < 0) problems.push_back(where + String(": unknown mode '") + String(modes[i]) + String("'"));
		else f.modes |= 1u << m;
	}
	if (d.has("ctx")) {
		f.ctx = 0;
		const Array ctx = d["ctx"];
		for (int i = 0; i < ctx.size(); ++i) {
			const int c = index_of(CTX_NAMES, C_COUNT, String(ctx[i]));
			if (c < 0) problems.push_back(where + String(": unknown ctx '") + String(ctx[i]) + String("'"));
			else f.ctx |= 1u << c;
		}
	}
	_scorer(d.get("w", 1.0), d.get("s", Variant()), d.get("t", Variant()), f.s, where);
	f.fixed = d.get("fixed", Dictionary());
	const Array axes = d.get("axes", Array());
	for (int i = 0; i < axes.size() && i < 8; ++i) {
		const Array pair = axes[i];
		Axis ax;
		ax.name = pair[0];
		const Dictionary vals = pair[1];
		const Array keys = vals.keys();
		for (int k = 0; k < keys.size(); ++k) {
			Value v;
			v.key = keys[k];
			const Dictionary vd = vals[keys[k]];
			_scorer(vd.get("w", 1.0), vd.get("s", Variant()), vd.get("t", Variant()), v.s, where + String("/") + ax.name + String("=") + v.key);
			v.set = vd.get("set", Dictionary());
			ax.values.push_back(v);
		}
		if (ax.values.empty()) problems.push_back(where + String(": empty axis ") + ax.name);
		else f.axes.push_back(ax);
	}
	auto axis_of = [&f](const String &n) -> int {
		for (size_t i = 0; i < f.axes.size(); ++i)
			if (f.axes[i].name == n) return (int)i;
		return -1;
	};
	auto values_of = [&f, &where, this](int ax, const Array &names, std::vector<int> &out) {
		for (int i = 0; i < names.size(); ++i) {
			int found = -1;
			for (size_t v = 0; v < f.axes[ax].values.size(); ++v)
				if (f.axes[ax].values[v].key == String(names[i])) found = (int)v;
			if (found < 0) problems.push_back(where + String(": rule names unknown value '") + String(names[i]) + String("' of ") + f.axes[ax].name);
			else out.push_back(found);
		}
	};
	const Array rules = d.get("rules", Array());
	for (int i = 0; i < rules.size(); ++i) {
		const Dictionary r = rules[i];
		const Dictionary iff = r.get("if", Dictionary());
		const bool forbid = r.has("not");
		const Dictionary only = forbid ? Dictionary(r["not"]) : Dictionary(r.get("only", Dictionary()));
		if (iff.size() != 1 || only.size() != 1) {
			problems.push_back(where + String(": a rule needs one 'if' axis and one 'only'/'not' axis"));
			continue;
		}
		Rule rule;
		rule.forbid = forbid;
		rule.if_axis = axis_of(iff.keys()[0]);
		rule.only_axis = axis_of(only.keys()[0]);
		if (rule.if_axis < 0 || rule.only_axis < 0) {
			problems.push_back(where + String(": a rule names an unknown axis"));
			continue;
		}
		values_of(rule.if_axis, iff.values()[0], rule.if_vals);
		values_of(rule.only_axis, only.values()[0], rule.only_vals);
		f.rules.push_back(rule);
	}
	families.push_back(f);
}

static void apply_set(const Dictionary &set, G2BehaviourLibrary::Behaviour &b, String &target, Variant &near, const G2BehaviourLibrary *lib) {
	const Array keys = set.keys();
	for (int i = 0; i < keys.size(); ++i) {
		const String k = keys[i];
		const Variant v = set[keys[i]];
		if (k == "exec") b.exec = v;
		else if (k == "clip") b.clip = v;
		else if (k == "gait") b.gait = v;
		else if (k == "look") b.look = v;
		else if (k == "voice") b.voice = v;
		else if (k == "then") b.then = v;
		else if (k == "wound") b.wound = v;
		else if (k == "target") target = v;
		else if (k == "near") near = v;
		else if (k == "dur") {
			const Array a = v;
			if (a.size() == 2) {
				b.dur_lo = a[0];
				b.dur_hi = a[1];
			}
		}
	}
}

void G2BehaviourLibrary::_generate(int fi) {
	Family &f = families[fi];
	f.first = (int)behaviours.size();
	const int na = (int)f.axes.size();
	int at[8] = {};
	while (true) {
		bool ok = true;
		for (const Rule &r : f.rules) {
			if (std::find(r.if_vals.begin(), r.if_vals.end(), at[r.if_axis]) == r.if_vals.end()) continue;
			const bool in = std::find(r.only_vals.begin(), r.only_vals.end(), at[r.only_axis]) != r.only_vals.end();
			if (r.forbid == in) {
				ok = false;
				break;
			}
		}
		f.made++;
		if (!ok) {
			f.dropped++;
		} else {
			Behaviour b;
			b.family = fi;
			b.exec = f.exec;
			String target = "here";
			Variant near;
			apply_set(f.fixed, b, target, near, this);
			String name = f.id;
			for (int a = 0; a < na; ++a) {
				b.v[a] = (uint8_t)at[a];
				const Value &v = f.axes[a].values[at[a]];
				apply_set(v.set, b, target, near, this);
				name += String("/") + v.key;
			}
			b.target = index_of(TARGET_NAMES, TG_COUNT, target);
			if (b.target < 0) {
				problems.push_back(f.id + String(": unknown target '") + target + String("'"));
				b.target = TG_here;
			}
			b.near = _near(near);
			if (b.target == TG_here) b.gait = "";
			b.name = name;
			const String sig = b.exec + String("|") + b.clip + String("|") + b.gait + String("|") + String(TARGET_NAMES[b.target]) + String("|") + b.look + String("|") + b.voice + String("|") +
					b.then + String("|") + b.wound + String("|") + String::num(b.near, 1);
			const CharString key = sig.utf8();
			std::unordered_map<std::string, int> &all = _seen;
			if (all.count(key.get_data())) {
				f.same++;
			} else {
				all[key.get_data()] = (int)behaviours.size();
				behaviours.push_back(b);
			}
		}
		int a = 0;
		for (; a < na; ++a) {
			if (++at[a] < (int)f.axes[a].values.size()) break;
			at[a] = 0;
		}
		if (a == na) break;
	}
	f.count = (int)behaviours.size() - f.first;
}

int G2BehaviourLibrary::load(const String &dir) {
	families.clear();
	behaviours.clear();
	archetypes.clear();
	problems.clear();
	nears = Dictionary();
	PackedStringArray files;
	if (dir.ends_with(".json")) {
		files.push_back(dir);
	} else {
		const PackedStringArray names = DirAccess::get_files_at(dir);
		for (int i = 0; i < names.size(); ++i)
			if (names[i].ends_with(".json")) files.push_back(dir.path_join(names[i]));
		files.sort();
	}
	for (int i = 0; i < files.size(); ++i) {
		const String text = FileAccess::get_file_as_string(files[i]);
		const Variant parsed = JSON::parse_string(text);
		if (parsed.get_type() != Variant::DICTIONARY) {
			problems.push_back(files[i] + String(": not a JSON object"));
			continue;
		}
		const Dictionary d = parsed;
		if (d.has("near")) nears.merge(d["near"], true);
		const Array arch = d.get("archetypes", Array());
		for (int k = 0; k < arch.size(); ++k) {
			const Dictionary a = arch[k];
			Archetype at;
			at.name = a.get("name", "?");
			Scorer tmp;
			_scorer(1.0, Variant(), a.get("t", Variant()), tmp, files[i] + String(":") + at.name);
			at.traits = tmp.traits;
			at.fam_raw = a.get("fam", Dictionary());
			archetypes.push_back(at);
		}
		const Array fams = d.get("families", Array());
		for (int k = 0; k < fams.size(); ++k) _family(fams[k], files[i].get_file());
	}
	_seen.clear();
	for (size_t i = 0; i < families.size(); ++i) _generate((int)i);
	_seen.clear();
	for (Archetype &a : archetypes) {
		a.fam.assign(families.size(), 1.f);
		const Array keys = a.fam_raw.keys();
		for (int k = 0; k < keys.size(); ++k) {
			const int fi = find_family(keys[k]);
			if (fi < 0) problems.push_back(String("archetype ") + a.name + String(": unknown family '") + String(keys[k]) + String("'"));
			else a.fam[fi] = a.fam_raw[keys[k]];
		}
	}
	if (archetypes.empty()) {
		Archetype plain;
		plain.name = "plain";
		plain.fam.assign(families.size(), 1.f);
		archetypes.push_back(plain);
	}
	for (int i = 0; i < problems.size(); ++i) UtilityFunctions::push_warning("[ai] ", problems[i]);
	return (int)behaviours.size();
}

Dictionary G2BehaviourLibrary::report() const {
	Dictionary out;
	out["total"] = (int)behaviours.size();
	Dictionary fams, by_exec, by_mode, by_file;
	int made = 0, dropped = 0, same = 0;
	for (const Family &f : families) {
		Dictionary one;
		one["count"] = f.count;
		one["combinations"] = f.made;
		one["dropped_by_rules"] = f.dropped;
		one["same_as_another"] = f.same;
		one["exec"] = f.exec;
		one["file"] = f.file;
		Array modes;
		for (int m = 0; m < M_COUNT; ++m)
			if (f.modes & (1u << m)) {
				modes.push_back(MODE_NAMES[m]);
				by_mode[MODE_NAMES[m]] = (int)by_mode.get(MODE_NAMES[m], 0) + f.count;
			}
		one["modes"] = modes;
		PackedStringArray axes;
		for (const Axis &a : f.axes) axes.push_back(a.name + String("(") + String::num_int64((int64_t)a.values.size()) + String(")"));
		one["axes"] = String(" x ").join(axes);
		fams[f.id] = one;
		by_exec[f.exec] = (int)by_exec.get(f.exec, 0) + f.count;
		by_file[f.file] = (int)by_file.get(f.file, 0) + f.count;
		made += f.made;
		dropped += f.dropped;
		same += f.same;
	}
	out["families"] = fams;
	out["by_exec"] = by_exec;
	out["by_mode"] = by_mode;
	out["by_file"] = by_file;
	out["combinations"] = made;
	out["dropped_by_rules"] = dropped;
	out["same_as_another"] = same;
	out["archetypes"] = (int)archetypes.size();
	out["problems"] = problems;
	return out;
}

PackedStringArray G2BehaviourLibrary::listing() const {
	PackedStringArray out;
	for (size_t i = 0; i < behaviours.size(); ++i) {
		const Behaviour &b = behaviours[i];
		String line = String::num_int64((int64_t)i) + String("\t") + b.name + String("\t") + b.exec + String(" clip=") + (b.clip.is_empty() ? "-" : b.clip) +
				" gait=" + (b.gait.is_empty() ? "-" : b.gait) + String(" to=") + TARGET_NAMES[b.target] +
				(b.near > 0.f ? String("@") + String::num(b.near, 0) + String("m") : "") + String(" look=") + (b.look.is_empty() ? "-" : b.look) +
				" say=" + (b.voice.is_empty() ? "-" : b.voice) + String(" then=") + (b.then.is_empty() ? "-" : b.then) +
				(b.wound.is_empty() ? "" : String(" wound=") + b.wound);
		out.push_back(line);
	}
	return out;
}

Dictionary G2BehaviourLibrary::behaviour(int i) const {
	Dictionary d;
	if (i < 0 || i >= (int)behaviours.size()) return d;
	const Behaviour &b = behaviours[i];
	d["id"] = i;
	d["name"] = b.name;
	d["family"] = families[b.family].id;
	d["exec"] = b.exec;
	d["clip"] = b.clip;
	d["gait"] = b.gait;
	d["target"] = TARGET_NAMES[b.target];
	d["look"] = b.look;
	d["voice"] = b.voice;
	d["then"] = b.then;
	d["wound"] = b.wound;
	d["near"] = b.near;
	d["dur_lo"] = b.dur_lo;
	d["dur_hi"] = b.dur_hi;
	return d;
}
