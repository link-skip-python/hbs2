class_name Nature
extends RefCounted

var brave := randf()
var nosy := randf()
var kind := randf()
var temper := randf()
var social := randf()
var lively := randf()
var calm := randf()
var drinker := randf()
var homebody := randf()

var needs := {"bored": randf() * 0.6, "hungry": randf() * 0.5, "thirsty": randf() * 0.5, "tired": randf() * 0.4,
	"lonely": randf() * 0.5, "smoke": randf() * 0.5 if randf() < 0.35 else -1.0, "fit": randf() * 0.5, "tidy": randf() * 0.4}
const GROWS := {"bored": 0.012, "hungry": 0.004, "thirsty": 0.006, "tired": 0.003, "lonely": 0.006, "smoke": 0.01, "fit": 0.003, "tidy": 0.003}

func _init() -> void:

	match randi() % 6:
		0:
			brave *= 0.4
			calm *= 0.6
		1:
			brave = 1.0 - brave * 0.4
			temper = 1.0 - temper * 0.5
		2:
			nosy = 1.0 - nosy * 0.3
		3:
			kind = 1.0 - kind * 0.3
			calm = 1.0 - calm * 0.5

func tick(step: float) -> void:
	for need: String in needs:
		if needs[need] >= 0.0:
			needs[need] = minf(1.0, needs[need] + GROWS[need] * step)

func did(need: String, how_much := 0.6) -> void:
	if needs.get(need, -1.0) >= 0.0:
		needs[need] = maxf(0.0, needs[need] - how_much)
	needs.bored = maxf(0.0, needs.bored - 0.25)

func wants(act: Array) -> float:
	var need: String = act[4]
	var like: String = act[5]
	var w := 0.25 + (maxf(needs.get(need, 0.0), 0.0) * 2.0 if need != "" else 0.3)
	if need == "smoke" and needs.smoke < 0.0:
		return 0.0
	if like != "":
		w *= 0.3 + 1.4 * float(get(like))
	if need in ["thirsty"] and act[1] in ["chug", "martini"]:
		w *= 0.2 + drinker * 1.6
	return w
