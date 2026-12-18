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
			check(is_equal_approx(h.rate, 1.7), "Raised pressure before ten completed cards")
	return h.rate


func check_pace() -> void:
	check(is_equal_approx(play_window(0, 6), 1.82), "Accurate with spare time should rise one step")
	check(is_equal_approx(play_window(1, 6), 1.82), "One typo prevented a stable pace")
	check(is_equal_approx(play_window(4, 10), 1.7), "Too many errors should block acceleration")
	check(is_equal_approx(play_window(0, 5), 1.7), "Too many close calls should block acceleration")
	var h := Director.new(2, 2.0)
	var reserve := {"follow_progress": 0.0}
	h.clock = 1.0
	h.advance_follower(reserve, 0.5)
	var normal: float = reserve.follow_progress
	h.burst_until = 2.0
	h.advance_follower(reserve, 0.5)
	check(normal > 0.0 and is_equal_approx(reserve.follow_progress, 3.0 * normal), "Burst did not double follow speed")
	h.burst_until = -1.0
	var follow := {"id": 1, "slot": 0, "key_count": 3, "seconds_left": 7.0}
	h.follow_up([follow])
	check(follow.seconds_left >= 2.1 and follow.seconds_left < 3.2, "Missed ordinary follow-up")
	for pair in [[0, 0.85], [20, 0.85], [60, 0.90], [120, 0.95], [180, 1.0], [600, 1.0]]:
		check(is_equal_approx(h.load_factor(pair[0]), pair[1]), "Unexpected target at %s" % pair[0])
	h.active_seconds = 2.0
	var old := {"id": 1, "slot": 0, "key_count": 3, "seconds_left": 50.0}
	var next := {"id": 2, "kind": h.mob_pool.front(), "key_count": 3}
	var delay := h.arrival_budget(next, [old])
	old.seconds_left = 1.0
	check(is_equal_approx(delay, h.arrival_budget(next, [old])), "Refill inherited previous relief")
	h.finished(3, 60.0, 1.0)
	check(h.completed_words == 1, "Missing completed character")
	h.take_hit(65.0)
	check(is_equal_approx(h.rate, 1.7), "First hit immediately cut the baseline")
	h.take_hit(74.0)
	check(is_equal_approx(h.rate, 1.36) and h.load_factor(85.0) == 0.8 and h.load_factor(86.0) > 0.8,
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
	var front: Dictionary = g.attacking_enemy()
	var left: float = front.seconds_left
	g.horde.begin_burst(g.combat_time)
	check(not alert.visible and g.horde.load_factor(g.combat_time) == 0.85, "Alert before arrival")
	m._process(0.25)
	check(alert.visible and g.horde.burst_left == 5, "No alert on first reinforcement")
	check(front.seconds_left < left - 0.5, "Reinforcement did not accelerate the existing front")
	check(m.audio.announcement.stream == m.audio.tones["reinforcement"], "No reinforcement sound")
	var until: float = g.horde.burst_until
	check(g.horde.load_factor(until - 0.01) == 1.05 and g.horde.load_factor(until) == 0.85,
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
	g.hp = 3
	g.horde.heal_progress = 49
	m._refresh()
	check(m.horde_fx.remaining == 1, "Missing near-heal reminder")
	var health: Control = m.get_node("%HordeHealth")
	var value: Label = m.get_node("%HealthValue")
	check(health.visible and "3 / 5" in value.text, "Missing current health")
	var bar: ProgressBar = m.get_node("%HealBar")
	var tray: Rect2 = m.get_node("%Bottom").get_rect()
	check(health.position.x >= 0 and health.get_rect().end.x < tray.position.x, "Health overlaps input")
	check(bar.visible and bar.value == 49 and bar.max_value == 50, "Incorrect healing progress")
	check(bar.position.x == tray.position.x and bar.size.x == tray.size.x
		and bar.get_rect().end.y < tray.position.y, "Healing bar must sit above the input tray")
	for key in g.keys():
		g.press(key)
	check("4 / 5" in value.text, "Bottom health did not update after healing")
	check(m.horde_fx.remaining == 0 and m.horde_fx.heal_age == 0.0, "Missing heal feedback")
	check(m.horde_fx.bursts.size() == 1 and m.horde_fx.bursts[0].heal, "Missing healing shards")
	check(m.audio.recovery.playing and m.audio.feedback.playing, "Clear interrupted healing sound")
	m._process(0.35)
	check(not m.horde_fx.bursts.is_empty(), "Plate burst ended early")
	m._process(0.25)
	check(m.horde_fx.bursts.is_empty() and m.horde_fx.heal_age < 1.2, "Wrong feedback duration")
	await wait_for_cue(m.audio.recovery)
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


func check_healing() -> void:
	var game := preload("res://scripts/level_game.gd").new()
	game.record_horde = true
	for stage in game.STAGES.size():
		seed(8400 + stage)
		game.start_horde(stage)
		check(game.hp == 5 and game.horde.heal_progress == 0, "Carryover on stage %d" % stage)
		game.advance(2.0)
		for key in game.keys():
			game.press(key)
		check(game.kills == 1 and game.horde.heal_progress == 0, "Banked at full health")
		game.advance(game.seconds_left(game.attacking_enemy()) + 0.01)
		check(game.hp == 4, "Expected one hit")
		for count in 100:
			game.advance(0.2)
			if count == 49:
				game.advance(game.seconds_left(game.attacking_enemy()) + 0.01)
				check(game.hp == 3 and game.horde.heal_progress == 0, "Hit did not reset progress")
			if count == 98:
				game.press("q")
				game.press(game.keys()[0])
				game.backspace()
				check(game.horde.heal_progress == 49 and game.hp == 3, "Typing changed progress")
			for key in game.keys():
				game.press(key)
			if count == 98:
				check(game.hp == 4 and game.horde.heal_progress == 0, "No heal at 50")
		check(game.horde.heal_progress == 1, "Next streak did not start")
		if stage == game.STAGES.size() - 1:
			for i in 49:
				game.advance(0.2)
				for key in game.keys():
					game.press(key)
			check(game.hp == 5 and game.horde.heal_progress == 0, "Second heal failed")
			game.advance(600.0)
			check(game.recorder.snapshot().heals == 2, "Missing heals in report")
			var row := {}
			var history := preload("res://scripts/horde_history.gd")
			check(history._copy_events(game.recorder.snapshot(), row) and row.damage.size() == 7,
				"History rejected damage after healing")


func run() -> void:
	check_healing()
	check_pace()
	await check_alert()
	print("Horde pressure, in-word protection and reinforcement alert, failures = ", failures)
	quit(1 if failures else 0)
