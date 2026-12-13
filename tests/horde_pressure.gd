extends SceneTree

const Director := preload("res://scripts/endless_horde.gd")
const Main := preload("res://scenes/main.tscn")
var failures := 0


func _initialize() -> void:
	call_deferred("run")


func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)


func play_window(misses: int, ample: int) -> float:
	var h := Director.new(2, 2.0)
	for i in 10:
		for j in 3:
			h.note_key(true)
		if i < misses:
			h.note_key(false)
			h.break_streak()
		h.active_seconds = 1.0
		h.finished(3, 70.0 + i, 2.0 if i < ample else 1.5)
		if i < 9:
			check(is_equal_approx(h.rate, 1.6), "Raised pressure before ten completed cards")
	return h.rate


func check_pace() -> void:
	check(is_equal_approx(play_window(0, 6), 1.72), "Accurate with spare time should rise one step")
	check(is_equal_approx(play_window(1, 6), 1.72), "One typo prevented a stable pace")
	check(is_equal_approx(play_window(4, 10), 1.6), "Too many errors should block acceleration")
	check(is_equal_approx(play_window(0, 5), 1.6), "Too many close calls should block acceleration")
	var h := Director.new(2, 2.0)
	for pair in [[0, 0.80], [20, 0.85], [60, 0.90], [120, 0.95], [180, 1.0], [600, 1.0]]:
		check(is_equal_approx(h.load_factor(pair[0]), pair[1]), "Unexpected target at %s" % pair[0])
	h.active_seconds = 1.1
	check(not h.slowed_during_word(1), "Normal first key slowed the run")
	h.active_seconds = 2.0
	check(h.slowed_during_word(1) and is_equal_approx(h.rate, 1.6), "In-word relief changed baseline")
	var old := {"id": 1, "slot": 0, "key_count": 3, "seconds_left": 50.0}
	var next := {"id": 2, "kind": h.mob_pool.front(), "key_count": 3}
	var delay := h.arrival_budget(next, [old])
	old.seconds_left = 1.0
	check(is_equal_approx(delay, h.arrival_budget(next, [old])), "Refill inherited previous relief")
	h.finished(3, 60.0, 1.0)
	check(h._word_rate == 0.0, "Temporary slow key carried into the next card")
	h.take_hit(65.0)
	check(is_equal_approx(h.rate, 1.6), "First hit immediately cut the baseline")
	h.take_hit(74.0)
	check(is_equal_approx(h.rate, 1.28) and h.load_factor(85.0) == 0.8 and h.load_factor(86.0) > 0.8,
		"Consecutive-hit recovery size or duration")


func check_alert() -> void:
	seed(4991)
	var m = Main.instantiate()
	var base := "user://pressure-test-%d-%d" % [OS.get_process_id(), Time.get_ticks_usec()]
	m.save_path = base + "-campaign.json"
	m.horde_speed_path = base + "-speed.json"
	m.history_path = base + "-history.json"
	root.add_child(m)
	m.set_process(false)
	m._start_horde(6)
	m._process(2.0)
	# 模擬兩秒進場不會推動音訊執行緒，先讓進場提示播完再測增援提示。
	await wait_for_cue(m.audio.announcement)
	var g = m.game
	var alert = m.get_node("%HordeAlert")
	g.horde.begin_burst(g.combat_time)
	check(not alert.visible and g.horde.load_factor(g.combat_time) == 0.8, "Alert before arrival")
	m._process(0.25)
	check(alert.visible and g.horde.burst_left == 5, "No alert on first reinforcement")
	check(m.audio.announcement.stream == m.audio.tones["reinforcement"], "No reinforcement sound")
	var until: float = g.horde.burst_until
	check(g.horde.load_factor(until - 0.01) == 1.05 and g.horde.load_factor(until) == 0.8,
		"Burst pressure did not end after six seconds")
	g.pause()
	m._process(10.0)
	check(not alert.visible and g.horde.burst_left == 5, "Pause advanced the wave")
	g.resume()
	m._process(0.1)
	check(alert.visible, "Lost alert on resume")
	m._process(1.6)
	check(g.recorder.snapshot().arrivals == 6 and g.horde.burst_left == 0, "Incomplete burst")
	m._process(0.6)
	check(not alert.visible, "Alert stuck or restarted for each enemy")
	await wait_for_cue(m.audio.announcement)
	await wait_for_cue(m.audio.feedback)
	m.queue_free()
	await process_frame
	await create_timer(0.25).timeout


func wait_for_cue(player: AudioStreamPlayer) -> void:
	var deadline := Time.get_ticks_msec() + 4000
	while player.playing and Time.get_ticks_msec() < deadline:
		await process_frame
	check(not player.playing, "Audio playback did not finish before teardown")


func run() -> void:
	check_pace()
	await check_alert()
	print("Horde pressure, in-word protection and reinforcement alert, failures = ", failures)
	quit(1 if failures else 0)
