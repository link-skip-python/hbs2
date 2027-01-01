#pragma once

#include <cstdint>
#include <cstring>

namespace g2ai {

#define G2_INPUTS(X) \
	X(fear) X(panic) X(anger) X(grief) X(curiosity) X(shock) X(stress) \
	X(threat_known) X(threat_seen) X(threat_near) X(threat_far) X(aimed) X(gun_seen) X(recognised) X(bloody_player) \
	X(heard) X(shots) X(scream_near) X(bodies) X(body_near) X(fresh_death) X(injured_near) X(bystanders) \
	X(has_mate) X(mate_near) X(mate_hurt) X(mate_dead) X(in_group) X(leader) X(group_fleeing) X(group_missing) \
	X(rel_couple) X(rel_friends) X(rel_cowork) X(rel_family) \
	X(crowd_fleeing) X(crowd_dense) X(alone) \
	X(cover_near) X(car_near) X(lawn_near) X(exit_near) X(police) X(police_near) X(memorial_near) X(scene_known) \
	X(indoors) X(has_home) X(night) X(rain) X(solo) \
	X(quiet) X(shaken) X(wary) \
	X(wounded) X(w_arm) X(w_leg) X(w_belly) X(w_chest) X(w_neck) X(w_head) X(w_left) X(bleeding) X(mobile) X(crawling) X(hp) \
	X(bored) X(hungry) X(thirsty) X(tired) X(lonely) X(smoke) X(fit) X(tidy) X(smoker) \
	X(near_player) X(random)

enum Input {
#define G2_ENUM(n) I_##n,
	G2_INPUTS(G2_ENUM)
#undef G2_ENUM
	I_COUNT
};

static const char *const INPUT_NAMES[] = {
#define G2_NAME(n) #n,
	G2_INPUTS(G2_NAME)
#undef G2_NAME
};

#define G2_TRAITS(X) X(brave) X(nosy) X(kind) X(temper) X(social) X(lively) X(calm) X(drinker) X(homebody) X(stoic) X(loyal) X(phone)

enum Trait {
#define G2_ENUM(n) T_##n,
	G2_TRAITS(G2_ENUM)
#undef G2_ENUM
	T_COUNT
};

static const char *const TRAIT_NAMES[] = {
#define G2_NAME(n) #n,
	G2_TRAITS(G2_NAME)
#undef G2_NAME
};

enum Mode { M_CALM, M_ALERT, M_DANGER, M_WOUNDED, M_AFTER, M_COUNT };
static const char *const MODE_NAMES[] = { "calm", "alert", "danger", "wounded", "after" };

enum Ctx { C_AUTO, C_IDLE, C_DANGER, C_ALERT, C_WOUNDED, C_AFTER, C_BODY, C_INJURED, C_RECOGNISE, C_GROUP, C_NEXT, C_COUNT };
static const char *const CTX_NAMES[] = { "auto", "idle", "danger", "alert", "wounded", "after", "body", "injured", "recognise", "group", "next" };

#define G2_TARGETS(X) \
	X(here) X(away) X(exit) X(home) X(mate) X(group) X(leader) X(police) X(crowd) X(along_wall) X(zigzag) \
	X(cover) X(cover_car) X(corner) X(lawn) X(threat) X(sound) X(scene) X(body) X(mate_body) X(injured) \
	X(memorial) X(people) X(door)

enum Target {
#define G2_ENUM(n) TG_##n,
	G2_TARGETS(G2_ENUM)
#undef G2_ENUM
	TG_COUNT
};

static const char *const TARGET_NAMES[] = {
#define G2_NAME(n) #n,
	G2_TARGETS(G2_NAME)
#undef G2_NAME
};

enum Curve { CV_RISE, CV_FALL, CV_BAND, CV_IS, CV_NOT };

enum PlaceTag { P_COVER = 1, P_CAR = 2, P_CORNER = 4, P_LAWN = 8, P_EXIT = 16, P_DOOR = 32, P_OPEN = 64, P_MEMORIAL = 128 };

template <typename T>
static int index_of(const char *const *names, int count, const T &name) {
	for (int i = 0; i < count; ++i)
		if (name == names[i]) return i;
	return -1;
}

static inline float clamp01(float x) { return x < 0.f ? 0.f : x > 1.f ? 1.f : x; }
static inline float smooth(float a, float b, float x) {
	if (b == a) return x >= b ? 1.f : 0.f;
	float t = clamp01((x - a) / (b - a));
	return t * t * (3.f - 2.f * t);
}

struct Rng {
	uint64_t s = 0x9E3779B97F4A7C15ull;
	uint32_t next() {
		s ^= s << 13; s ^= s >> 7; s ^= s << 17;
		return (uint32_t)(s >> 16);
	}
	float f() { return (next() & 0xFFFFFF) / float(0x1000000); }
	float range(float a, float b) { return a + (b - a) * f(); }
};

static inline uint32_t hash32(uint32_t x) {
	x ^= x >> 16; x *= 0x7feb352d; x ^= x >> 15; x *= 0x846ca68b; x ^= x >> 16;
	return x;
}
static inline float hashf(uint32_t a, uint32_t b, uint32_t c = 0) {
	return (hash32(a * 73856093u ^ hash32(b * 19349663u ^ hash32(c + 83492791u))) & 0xFFFFFF) / float(0x1000000);
}

}
