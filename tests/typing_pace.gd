extends SceneTree

const TypingPace := preload("res://scripts/typing_pace.gd")
var failures := 0


func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)


func type_char(pace: TypingPace, keys: int, duration: float, mistakes := 0, corrections := 0) -> void:
	for i in mistakes:
		pace.key(false)
	for i in corrections:
		pace.key(true)
		pace.backspace()
	for i in keys:
		pace.advance(duration / keys)
		pace.key(true)
	pace.finish(keys)


func check_samples() -> void:
	var pace := TypingPace.new()
	pace.advance(-1.0)
	pace.key(false)
	pace.finish(3)
	pace.advance(5.0)
	pace.finish(0)
	check(pace.samples == 0 and pace.measured_rate == 0.0 and pace.accuracy == 1.0, "Invalid samples counted")
	type_char(pace, 2, 1.0, 1)
	type_char(pace, 3, 1.0, 0, 1)
	check(pace.samples == 2 and pace.spawn_factor() == 1.0, "Changed cadence with too few samples")
	check(pace.handoff_seconds(4) == 2.5 and pace.handoff_seconds(1, 1.6) == 1.6, "Warm-up fallback")
	type_char(pace, 4, 2.5)
	check(pace.samples == 3 and is_equal_approx(pace.measured_rate, 2.0), "Expected nine effective keys in 4.5 seconds")
	check(is_equal_approx(pace.accuracy, 9.0 / 11.0), "Wrong and deleted keys must each count once")
	check(is_equal_approx(pace.handoff_seconds(1), 1.75), "Short card must allow reaction time")
	check(is_equal_approx(pace.handoff_seconds(4), 2.20), "Long card must allow completion")
	check(pace.spawn_factor() > 1.0, "Mistakes should slow the next group")
	for i in TypingPace.WINDOW:
		type_char(pace, 3, 1.0)
	check(is_equal_approx(pace.measured_rate, 3.0) and pace.accuracy == 1.0, "Old samples never expired")


func check_rates() -> void:
	var cases := {1.0: 1.20, 1.5: 1.10, 2.0: 1.00, 3.8: 0.80}
	for rate: float in cases:
		var pace := TypingPace.new()
		for i in 12:
			var before := pace.spawn_factor()
			type_char(pace, 3, 3.0 / rate)
			check(absf(pace.spawn_factor() - before) <= 0.05001, "Single character changed cadence too far")
		check(is_equal_approx(pace.measured_rate, rate), "Wrong effective rate at %.1f" % rate)
		check(is_equal_approx(pace.spawn_factor(), cases[rate]), "Wrong spawn factor at %.1f" % rate)
		check(is_equal_approx(pace.handoff_seconds(4), maxf(1.25 + 1.0 / rate, 4.0 / rate + 0.20)),
			"Wrong handoff at %.1f" % rate)
	var slow := TypingPace.new()
	for i in 4:
		type_char(slow, 3, 30.0)
	check(slow.handoff_seconds(4) == 6.0, "Extremely slow typing must not stall play")


func check_recovery() -> void:
	var pace := TypingPace.new()
	for i in 10:
		type_char(pace, 3, 0.75)
	pace.hit()
	check(pace.spawn_factor() >= 1.1 and pace.measured_rate == 4.0, "Taking damage must ease cadence and retain speed")
	pace.hit()
	check(is_equal_approx(pace.spawn_factor(), 1.2), "Repeated damage must stay bounded")
	type_char(pace, 3, 0.75)
	check(pace.spawn_factor() > 1.0, "Relief vanished after a single character")
	for i in 10:
		type_char(pace, 3, 0.75)
	check(is_equal_approx(pace.spawn_factor(), 0.8), "Accurate typing did not restore cadence")
	for i in 16:
		type_char(pace, 3, 0.75, 1)
	check(is_equal_approx(pace.spawn_factor(), 1.2), "Frequent mistakes should ease even a fast player")
	var fresh := TypingPace.new()
	check(fresh.samples == 0 and fresh.spawn_factor() == 1.0 and fresh.handoff_seconds(4) == 2.5,
		"New run inherited previous pace")


func _initialize() -> void:
	check_samples()
	check_rates()
	check_recovery()
	print("Typing pace: weighted speed, accuracy, handoff, group intervals and recovery, ", failures, " failures")
	quit(int(failures > 0))
