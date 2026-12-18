extends SceneTree

const Game := preload("res://scripts/level_game.gd")
const Recorder := preload("res://scripts/horde_recorder.gd")
var failures := 0


func _initialize() -> void:
	run.call_deferred()


func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		if failures <= 12:
			push_error(message)


func new_round(stage: int, recording: bool) -> Game:
	seed(621 + stage)
	var g := Game.new()
	g.record_horde = recording
	g.remembered_horde_rate = 2.0
	g.start_horde(stage)
	check((g.recorder != null) == recording, "Unexpected recorder state")
	return g


func replay(stage: int, recording: bool, inputs: Array[String]) -> Array:
	# Generate the inputs once, then replay them even if the recorder changes target order.
	var g := new_round(stage, recording)
	var trace := []
	g.advance(Game.WALK_IN_TIME)
	for step in 90:
		g.advance(1.2 if step % 17 == 0 else 0.5)
		if not recording:
			var keys := g.keys()
			var key: String = keys[g.typed.size()] if g.typed.size() < keys.size() else ""
			if step % 31 == 8:
				key = "q"
			elif step % 23 == 7 and not g.typed.is_empty():
				key = "backspace"
			inputs.append(key)
		var action := inputs[step]
		if action == "backspace":
			g.backspace()
		elif not action.is_empty():
			g.press(action)
		if recording:
			g.recorder.snapshot()
		trace.append([g.state, g.combat_time, g.hp, g.kills, g.score, g.target_id, g.typed.duplicate(),
			g.horde.rate, g.horde.measured_rate, g.horde.next_spawn, g.horde.next_burst_after,
			g.horde.burst_left, g.enemies.duplicate(true)])
	check(g.kills > 10, "Replay did not exercise repeated refills")
	g.advance(600.0)
	trace.append([g.state, g.combat_time, g.hp, g.next_id, g.remembered_horde_rate, randi()])
	return trace


func check_input() -> void:
	var g := new_round(0, true)
	g.horde.deck.erase("夜")
	g.horde.deck.push_front("夜")
	g.advance(Game.WALK_IN_TIME + 0.35)
	check(not g.press("q") and g.press("e"), "Expected wrong selection then lock")
	g.pause()
	var paused: Dictionary = g.recorder.snapshot()
	g.advance(25.0)
	check(not g.press("q") and not g.backspace(), "Pause accepted input")
	g.resume()
	check(paused == g.recorder.snapshot(), "Pause altered the report")
	check(not g.press("q"), "Accepted a wrong key after lock")
	g.advance(0.2)
	check(g.backspace() and not g.backspace(), "Only the first backspace was effective")
	g.advance(0.25)
	check(g.press("e"), "Failed to retype first key")
	g.advance(0.2)
	check(g.press("e"), "Failed to type second key")
	g.advance(0.2)
	var slack := g.seconds_left(g.nearest_enemy())
	check(g.press("j"), "Failed to complete word")
	var s: Dictionary = g.recorder.snapshot()
	check(s.kills == 1 and s.correct == 4 and s.effective_keys == 3 and s.backspaces == 1, "Correction counted as progress")
	check(s.wrong == 2 and s.wrong_before == 1, "Incorrect pre/post-lock error counts")
	check(is_equal_approx(s.wait_seconds, Game.WALK_IN_TIME) and is_equal_approx(s.active_seconds, 1.2), "Wrong active time")
	check(is_equal_approx(s.select_seconds, 0.35) and is_equal_approx(s.input_seconds, 0.85), "Retype replaced initial lock time")
	check(s.urgent_first == 1 and is_equal_approx(s.slack_median, slack), "Wrong target priority or final-key slack")
	check(s.rate == g.horde.rate and s.measured_rate == g.horde.measured_rate, "Report differs from actual rate")
	check(s.timeline[0].measured_rate == g.horde.measured_rate, "Missing interval speed")
	var d: Dictionary = s.decisions[0]
	check(d.wrong == 2 and d.backspaces == 1 and d.streak == 0, "Missing interruption before completion")
	check(is_equal_approx(d.select_seconds, 0.35) and is_equal_approx(d.input_seconds, 0.85), "Decision split at retype")
	check(d.after == s.rate and d.slack == s.timeline[0].slack_median, "Wrong decision timing")
	g.advance(1.8)
	check(g.press(g.keys()[0]), "Unfinished word did not lock")
	var partial: Dictionary = g.recorder.snapshot()
	check(partial.correct == 5 and partial.effective_keys == 3 and partial.kills == 1, "Unfinished input inflated totals")
	check(partial.slowdowns == 0, "Late first key triggered protection")
	var bucket: Dictionary = partial.timeline[0]
	check(bucket.added_slow == 0 and bucket.added_lock == 0 and bucket.slowdowns == 0 and bucket.fast_drops == 0, "Word relief misclassified")
	check(is_equal_approx(bucket.added_refill + bucket.added_lock + bucket.added_slow + bucket.added_hit,
		partial.added_seconds), "Extensions do not balance")
	# The report may be serialized while a letter is still locked.
	for field in partial:
		if field not in ["timeline", "decisions", "waves", "damage"]:
			check(typeof(partial[field]) in [TYPE_INT, TYPE_FLOAT], "Unexpected non-numeric recorder field " + field)
	for row in partial.timeline:
		for value in row.values():
			check(typeof(value) in [TYPE_INT, TYPE_FLOAT], "Unexpected non-numeric timeline sample")


func check_lunges() -> void:
	for stage in Game.STAGES.size():
		var g := new_round(stage, true)
		g.advance(2.0)
		g.advance(g.seconds_left(g.attacking_enemy()) - 0.51)
		check(g.recorder.snapshot().lunges == 0, "Counted a windup")
		for i in 20:
			g.advance(0.01)
		for key in g.keys():
			g.press(key)
		var s := g.recorder.snapshot()
		check(s.lunges == 1 and s.hits == 0 and s.kills == 1, "Interrupted lunge not counted once")
		g.advance(600.0)
		s = g.recorder.snapshot()
		var total := 0
		for row in s.timeline:
			total += row.lunges
		check(total == 6 and s.lunges == 6 and s.hits == 5, "Lost lunge on long frame")
	var rec := Recorder.new(1.0, 1.0)
	rec.advance_front(10.2, 10.2, {"id": 1, "seconds_left": 10.2}, 0.5)
	var windows: Array = rec.snapshot().timeline
	check(windows[0].lunges == 1 and windows[1].lunges == 0, "Lunge crossed interval")


func check_timeline() -> void:
	var g := new_round(0, true)
	g.advance(0.25)
	g.press("q")
	g.advance(9.70)
	g.press("q")
	g.advance(0.10)
	g.press("q")
	var s: Dictionary = g.recorder.snapshot()
	check(s.timeline.size() == 2 and s.timeline[0].wrong == 2 and s.timeline[1].wrong == 1, "Wrong ten-second bins")
	check(s.wrong_waiting == 1, "Did not distinguish a key pressed before any plate")
	check(s.timeline[0].measured_rate == 0, "Reported remembered speed before first completion")
	g.advance(600.0)
	var end: Dictionary = g.recorder.snapshot()
	var hits := 0
	for row in end.timeline:
		hits += int(row.hits)
	check(g.state == "defeat" and end.hits == 5 and hits == 5, "Missed damage or lethal hit")
	check(end.damage.size() == 5 and end.damage[0].before == end.damage[0].after, "Missing first hit")
	check(end.damage[1].before > end.damage[1].after and end.damage[-1].after == end.rate, "Bad hit rate change")
	check(is_equal_approx(end.seconds, g.combat_time) and is_equal_approx(end.seconds, end.wait_seconds + end.active_seconds), "Time continued after defeat")
	check(s.hits < end.hits and s.timeline.size() == 2, "A later event rewrote a previous snapshot")
	g.start_horde(1)
	var fresh: Dictionary = g.recorder.snapshot()
	check(fresh.seconds == 0 and fresh.wrong == 0 and fresh.hits == 0, "Retry retained previous totals")
	g.return_to_title()
	check(g.recorder == null, "Recorder active on title")
	g.start_horde(0)
	g.start(0)
	check(g.recorder == null, "Recorder active in campaign")


func check_burst(cancel: bool) -> void:
	var g := new_round(0, true)
	g.advance(Game.WALK_IN_TIME)
	for word in 16:
		for key in g.keys():
			g.advance(0.5)
			check(g.press(key), "Clean burst input rejected")
		if g.horde.burst_left > 0:
			break
	var start: Dictionary = g.recorder.snapshot()
	check(start.best_streak >= 6 and start.bursts == 1 and start.pending == 6 and start.arrivals == 0, "Trigger counted as arrivals")
	g.advance(0.25)
	if cancel:
		g.press("q")
	g.advance(1.7)
	var s: Dictionary = g.recorder.snapshot()
	check(s.bursts == 1 and s.pending == 0 and s.arrivals == (1 if cancel else 6), "Wrong reinforcement arrivals")
	check(s.cancelled == (5 if cancel else 0), "Wrong cancelled count")
	check(s.timeline[1].bursts == 1 and s.timeline[1].arrivals == s.arrivals, "Missing burst in timeline")
	var wave: Dictionary = s.waves[0]
	check(start.decisions[-1].streak >= 6 and start.decisions[-1].cooldown == 0, "Lost trigger conditions")
	check(wave.seconds == start.decisions[-1].seconds and wave.first_arrival > wave.seconds, "Bad wave start")
	check(start.waves[0].arrivals == 0 and wave.arrivals == s.arrivals, "Snapshot shares live wave data")
	if cancel:
		check(wave.cancel_reason == "wrong" and wave.cancel_time >= wave.last_arrival and wave.cancelled == 5,
			"Missing cause or timing of partial cancellation")
	else:
		check(wave.last_arrival > wave.first_arrival and wave.cancel_reason.is_empty(), "Incomplete arrival timing")


func check_rate_trace() -> void:
	var g := new_round(6, true)
	var h := g.horde
	var now := 0.0
	# Four ordinary words, two slow ones, then rapid input during the rebuilt window.
	for i in 14:
		h.active_seconds = 4.0 if i in [4, 5] else 1.5
		now += h.active_seconds
		g.recorder.advance(now, h.active_seconds, true)
		if i == 6:
			for miss in 3:
				h.note_key(false)
				g.recorder.wrong_key(false, false)
			h.break_streak()
		h.finished(3, now, 3.0)
	var s: Dictionary = g.recorder.snapshot()
	var drop: Dictionary = s.decisions[5]
	check(drop.action == "slow_pair" and drop.slow_words == 2 and drop.window == 6 and drop.retained == 2,
		"Lost the two-slow-word window reset")
	check(is_equal_approx(drop.after, 0.75 * 0.95) and s.timeline[1].fast_drops == 1, "Incorrect sharp drop")
	check(s.timeline[1].rate_min == drop.after and s.timeline[1].rate_max == drop.before, "Lost rate range")
	var blocked: Dictionary = s.decisions[6]
	check(blocked.action == "blocked" and blocked.blocked == ["window", "accuracy", "slack"],
		"Missed simultaneous recovery gates")
	check(s.timeline[1].blocked_window > 0 and s.timeline[1].blocked_accuracy > 0, "Missing gate totals")
	check(s.decisions[-1].action == "raise" and s.decisions[-1].after > drop.after, "Missing normal recovery")
	h.active_seconds = 0.05
	h.finished(3, now + 0.05, 1.0)
	var skipped: Dictionary = g.recorder.snapshot().decisions[-1]
	check(skipped.action == "skipped" and not skipped.has("pace") and skipped.before == skipped.after,
		"Too-short word received a window")


func check_candidate() -> void:
	var g := new_round(6, true)
	var h := g.horde
	for i in Recorder.MAX_DECISIONS + 2:
		var now := (i + 1) * 1.5
		g.recorder.advance(now, 1.5, true)
		if i % 4 == 3:
			h.break_streak()
			g.recorder.wrong_key(false, false)
			h.note_key(false)
		h.active_seconds = 1.5
		h.finished(3, now, 2.5)
		if i == 7:
			var s: Dictionary = g.recorder.snapshot()
			check(s.decisions[-1].qualified_last8 == 6 and s.decisions[-1].shadow_burst == 1,
				"Missed six of eight at opening cooldown")
			check(s.timeline[-1].shadow_bursts == 1 and s.bursts == 0 and h.burst_left == 0,
				"Candidate changed real waves")
	var result: Dictionary = g.recorder.snapshot()
	check(result.decisions.size() == Recorder.MAX_DECISIONS and result.decisions[0].word == 3,
		"Lost word indices after trace rotation")
	check(result.bursts == 0 and result.kills == Recorder.MAX_DECISIONS + 2, "Trace cap altered totals")
	var previous := 0.0
	for decision in result.decisions:
		if decision.shadow_burst:
			check(previous == 0 or decision.seconds - previous == 24.0, "Wrong candidate cooldown")
			previous = decision.seconds
	check(previous > 12.0, "Candidate stopped after its first wave")


func check_full_character() -> void:
	for stage in Game.STAGES.size():
		var g := new_round(stage, true)
		g.advance(4.0)
		check(g.hp == 5, "Horde must open with five HP")
		var front := g.attacking_enemy()
		var keys := g.keys()
		check(keys.size() >= 2, "Missing tone")
		front.seconds_left = 0.95
		var foot: float = front.progress
		for i in keys.size() - 1:
			check(g.press(keys[i]), "Prefix rejected")
			check(g.target_id == front.id and g.kills == 0 and g.score == 0, "Prefix struck enemy")
			check(front.seconds_left == 0.95 and front.progress == foot, "Prefix changed attack timing")
		check(not g.press("?") and g.backspace(), "Correction failed")
		check(g.press(keys[-2]) and front.seconds_left == 0.95, "Retype delayed attack")
		g.advance(0.25)
		check(is_equal_approx(front.seconds_left, 0.70) and front.progress > foot, "Locked attack stopped")
		check(g.press(keys[-1]) and g.kills == 1 and not g.enemies.has(front), "Tone did not clear target")
		var next := g.attacking_enemy()
		next.seconds_left = 0.10
		var other: Dictionary = g.enemies.filter(func(e): return e.slot >= 0 and e.id != next.id).front()
		check(g.press(other.first_key) and g.attacking_enemy().id == next.id, "Lock redirected attack")
		g.advance(0.11)
		check(g.hp == 4 and g.target_id == other.id and g.typed.size() == 1, "Partial input blocked hit or lost lock")
		var bucket: Dictionary = g.recorder.snapshot().timeline[0]
		check(bucket.added_lock == 0 and bucket.added_slow == 0, "Partial input added time")
		g.start()
		check(g.hp == 3, "Horde health leaked into campaign")


func check_density() -> void:
	var rec := Recorder.new(1.5, 1.5)
	rec.crowd = Vector3i(10, 8, 4)
	rec.advance(9.0, 9.0, true)
	rec.crowd = Vector3i(0, 15, 5)
	rec.advance(12.0, 3.0, true)
	var row := rec.snapshot()
	check(row.far_avg == 7.5 and row.mid_avg == 9.75 and row.near_avg == 4.25, "Weighted crowd counts")
	check(row.far_empty_seconds == 3.0 and row.timeline[0].far_empty_seconds == 1.0
		and row.timeline[1].far_empty_seconds == 2.0, "Empty seconds split at boundary")
	check(rec.snapshot().timeline[0].far_avg == 9.0, "Snapshot changed density sums")


func run() -> void:
	check_density()
	check_full_character()
	for stage in [0, 3, 6]:
		var inputs: Array[String] = []
		var baseline := replay(stage, false, inputs)
		check(baseline == replay(stage, true, inputs), "Recorder changed gameplay in stage %d" % stage)
	check_input()
	check_lunges()
	check_timeline()
	check_burst(false)
	check_burst(true)
	check_rate_trace()
	check_candidate()
	print("Horde records: three matched replays, input timing, timeline, damage and bursts, failures = ", failures)
	quit(1 if failures else 0)
