extends SceneTree

const Game := preload("res://scripts/level_game.gd")
const Campaign := preload("res://scripts/campaign.gd")
const History := preload("res://scripts/horde_history.gd")
const Recorder := preload("res://scripts/campaign_recorder.gd")

var failures := 0


func _initialize() -> void:
	run.call_deferred()


func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		if failures <= 15:
			push_error(message)


func checkpoint(stage: int, form := 0) -> Dictionary:
	return {"stage": Campaign.STAGES[stage].id, "encounter": "boss", "form": form, "kills": 132, "score": 12000}


func type_char(g: Game) -> int:
	var sequence := g.keys()
	for i in range(g.typed.size(), sequence.size()):
		g.advance(0.04)
		check(g.press(sequence[i]), "Input rejected")
	return sequence.size()


func check_modes() -> void:
	var g := Game.new()
	g.start()
	check(g.campaign_recorder == null, "Campaign recording must be opt-in")
	g.record_campaign = true
	g.record_horde = true
	g.start(1, "", true)
	check(g.campaign_recorder == null, "Practice recorded")
	g.restore(checkpoint(1), true)
	check(g.campaign_recorder == null, "Practice checkpoint recorded")
	g.start_boss_challenge(0)
	check(g.campaign_recorder == null, "Boss challenge recorded")
	g.start()
	check(g.campaign_recorder != null and g.recorder == null, "Missing story recorder")
	g.start_horde(1)
	check(g.campaign_recorder == null and g.recorder != null, "Horde also recorded as campaign")
	g.start()
	g.return_to_title()
	check(g.campaign_recorder == null and g.recorder == null, "Title kept a live run")


func replay_wave(enabled: bool) -> Array:
	seed(71023)
	var g := Game.new()
	g.record_campaign = enabled
	g.start()
	g.advance(g.travel_duration + 0.2)
	check(not g.press("q"), "No-plate input accepted")
	g.advance(Game.WALK_IN_TIME - 0.2 + 0.35)
	var lead := g.suggested_target()
	var keys := g.keys()
	check(not g.press("q") and g.press(keys[0]), "Failed to lock")
	g.pause()
	var paused := g.campaign_recorder.snapshot() if enabled else {}
	g.advance(45.0)
	check(not g.press("q") and not g.backspace(), "Pause accepted input")
	g.resume()
	if enabled:
		check(paused == g.campaign_recorder.snapshot(), "Pause changed report")
	check(not g.press("q") and g.backspace() and not g.backspace(), "Locked correction failed")
	g.advance(0.25)
	type_char(g)
	if enabled:
		var row := g.campaign_recorder.snapshot()
		check(row.characters == 1 and row.mob_chars == 1 and row.kills == 0, "One character killed a long word")
		check(row.effective_keys == keys.size() and row.correct == keys.size() + 1 and row.backspaces == 1,
			"Correction inflated effective speed")
		check(row.wrong == 3 and row.wrong_before == 2 and row.wrong_waiting == 1, "Wrong error classification")
		check(is_equal_approx(row.wait_seconds, g.travel_duration + Game.WALK_IN_TIME), "Wrong wait time")
		check(is_equal_approx(row.active_seconds, 0.6 + keys.size() * 0.04), "Wrong input time")
		check(is_equal_approx(row.measured_rate, row.effective_keys / row.active_seconds), "Wrong speed")
	for i in range(1, lead.word.length()):
		type_char(g)
	if enabled:
		var row := g.campaign_recorder.snapshot()
		check(row.mob_kills == 1 and row.boss_kills == 0 and row.mob_chars == lead.word.length(), "Wrong mob counts")
	g.advance(300.0)
	var trace := [g.state, g.kills, g.score, g.hp, g.combat_time, g.enemies.duplicate(true), randi()]
	if enabled:
		var end := g.campaign_recorder.snapshot()
		check(g.state == "defeat" and end.hits == 3 and end.kills == 1, "Missing lethal mob hit")
		g.advance(10.0)
		check(end == g.campaign_recorder.snapshot(), "Defeat kept running")
		g.start()
		check(g.campaign_recorder.snapshot().seconds == 0 and g.campaign_recorder.snapshot().kills == 0,
			"Restart carried totals")
	return trace


func check_boss_resume() -> void:
	var g := Game.new()
	g.record_campaign = true
	g.restore(checkpoint(Campaign.FINAL_STAGE, 1))
	var recorder := g.campaign_recorder
	g.advance(g.intro_duration() + 1.0)
	var start := recorder.snapshot()
	check(start.start_boss and start.start_stage == Campaign.FINAL_STAGE and start.start_form == 1,
		"Wrong checkpoint identity")
	check(start.kills == 0 and g.kills == 132 and start.active_seconds == 0, "Inherited checkpoint credit or intro time")
	check(g.boss_cards.size() == 2 and not g.press("q"), "Expected double card")
	var accepted := type_char(g)
	var remaining := g.boss_time_left
	check(g.press(g.keys()[0]), "Partial input failed")
	g.advance(remaining + 1.0)
	var bite := recorder.snapshot()
	check(bite.hits == 1 and bite.boss_chars == 1 and bite.effective_keys == accepted, "Lost progress on bite")
	check(bite.wrong_waiting == 0 and bite.wrong_before == 1, "Boss input classified as empty lane")
	check(is_equal_approx(bite.active_seconds, g.boss_time_limit), "Bite counted as typing time")
	g.advance(Game.BOSS_BITE_TIME + 0.5)
	check(recorder.snapshot().active_seconds == bite.active_seconds and g.typed.is_empty(), "Bite animation or partial key counted")
	var line: String = g.passage[0][0]
	for card in g.boss_cards:
		for i in range(card.char_index, card.word.length()):
			type_char(g)
		if card == g.boss_cards[0]:
			check(recorder.snapshot().boss_lines == 0, "First half of double card counted as a line")
	var row := recorder.snapshot()
	check(row.boss_chars == line.length() and row.boss_lines == 1 and row.kills == 0, "Sentence counted as defeat")
	g.advance(Game.BOSS_HURT_TIME)
	check(recorder.snapshot().active_seconds == row.active_seconds, "Hurt animation counted")
	for step in 300:
		if g.state == "victory":
			break
		if g.boss_phase == "word":
			type_char(g)
		else:
			g.advance(g.boss_phase_left)
	var end := recorder.snapshot()
	check(g.state == "victory" and end.boss_lines == 8 and end.boss_kills == 2 and end.form == 2,
		"Final forms not counted independently")
	check(end.kills == 2 and end.mob_chars == 0 and end.characters == end.boss_chars, "Resume imported earlier credit")
	check(start.kills == 0 and start.timeline[0].characters == 0, "Snapshot shares mutable data")
	g.restore(checkpoint(0))
	for hit in 3:
		g.advance(g.boss_phase_left)
		g.advance(g.boss_time_left)
	g.advance(g.boss_phase_left)
	check(g.state == "defeat" and g.campaign_recorder.snapshot().hits == 3 and g.campaign_recorder.snapshot().kills == 0,
		"Boss defeat incorrectly counted")


func full_campaign() -> Dictionary:
	var g := Game.new()
	g.record_campaign = true
	g.start()
	var recorder := g.campaign_recorder
	var keys := 0
	var mob_chars := 0
	var boss_chars := 0
	for step in 5000:
		if g.state in ["victory", "defeat"]:
			break
		if g.state == "travel":
			g.advance(g.travel_duration)
		elif g.state == "boss" and g.boss_phase != "word":
			g.advance(g.boss_phase_left)
		elif g.suggested_target().is_empty():
			g.advance(0.1)
		else:
			if g.state == "boss":
				boss_chars += 1
			else:
				mob_chars += 1
			keys += type_char(g)
	var row := recorder.snapshot()
	check(g.state == "victory" and recorder == g.campaign_recorder and not row.start_boss,
		"Changed recorder across stages")
	check(row.mob_kills == 120 and row.boss_kills == 15 and row.kills == 135 and row.boss_lines == 60,
		"Expected 120 mobs and 15 completed bosses")
	check(row.mob_chars == mob_chars and row.boss_chars == boss_chars and row.characters == mob_chars + boss_chars,
		"Character classification")
	check(row.correct == keys and row.effective_keys == keys and row.hits == 0, "Full campaign inputs")
	for field in ["hits", "kills", "characters", "effective_keys", "active_seconds"]:
		var sum := 0.0
		for segment in row.timeline:
			sum += segment[field]
		check(is_equal_approx(sum, row[field]), "Timeline mismatch " + field)
	row.stage = g.stage_index
	row.reason = "victory"
	row.time = "2026-12-13 12:30:00"
	row.version = ProjectSettings.get_setting("application/config/version")
	return row


func check_intervals() -> void:
	var recorder := Recorder.new(0, 0, false)
	recorder.elapse(1.5, false)
	recorder.elapse(8.5, true)
	recorder.wrong_key(true, false)
	recorder.elapse(10.5, true)
	var row := recorder.snapshot()
	check(row.timeline.size() == 3 and row.timeline[0].wrong == 1, "Incorrect boundary")
	check(row.timeline[0].active_seconds == 8.5 and row.timeline[1].active_seconds == 10.0
		and row.timeline[2].active_seconds == 0.5, "Long frame crossed timeline incorrectly")
	recorder.elapse(3600.0, false)
	row = recorder.snapshot()
	check(row.timeline_start == 30 and row.timeline.size() == Recorder.MAX_WINDOWS and row.wrong == 1,
		"Interval limit changed totals")


func check_history(row: Dictionary) -> void:
	var path := "user://campaign-records-%d-%d.json" % [OS.get_process_id(), Time.get_ticks_usec()]
	var history := History.new(true)
	history.load_history(path)
	row.typed = ["secret"]
	row.timeline[0].word = "secret"
	check(history.append(row), "Failed to save victory")
	check("secret" not in FileAccess.get_file_as_string(path), "Unexpected key or word content saved")
	var stale := History.new(true)
	stale.load_history(path)
	var restored: Dictionary = stale.entries[0]
	check(restored.characters == row.characters and restored.boss_kills == 15 and restored.reason == "victory",
		"Lost campaign statistics on load")
	var horde := History.new()
	horde.load_history(path)
	check(horde.entries.is_empty() and not horde.error_message.is_empty(), "Loaded a campaign as a horde")
	for i in History.LIMIT:
		row.reason = ["retry", "defeat", "title", "exit"][i % 4]
		row.time = "2026-12-13 12:31:%02d" % i
		check(history.append(row), "Reason or retention failure")
	var another := row.duplicate(true)
	another.time = "2026-12-13 12:32:00"
	check(stale.append(another), "Concurrent campaign write failed")
	history.load_history(path)
	check(history.entries.size() == History.LIMIT and history.entries[0].time == another.time
		and history.entries[1].time == row.time and history.entries[-1].time.ends_with("31:01"), "Incorrect retention order")
	for field in ["characters", "start_stage", "form", "active_seconds", "start_boss", "reason"]:
		var bad := row.duplicate(true)
		bad[field] = -1
		check(not history.append(bad), "Accepted broken field " + field)
	var corrupt := JSON.parse_string(FileAccess.get_file_as_string(path)) as Dictionary
	corrupt.entries[-1].timeline[0].boss_chars = -1
	check(History.Save.write(corrupt, path) == OK, "Test history write failed")
	var digest := FileAccess.get_sha256(path)
	history.load_history(path)
	check(history.entries.is_empty() and not history.append(row) and FileAccess.get_sha256(path) == digest,
		"Corrupt history overwritten")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


func check_act_heal() -> void:
	for stage in Campaign.FINAL_STAGE:
		for initial in [1, 2, 3]:
			var g := Game.new()
			g.restore(checkpoint(stage))
			g.hp = initial
			g.boss_phase = "hurt"
			g.boss_hp = 0
			g.boss_phase_left = 0.01
			g.advance(0.02)
			var expected: int = mini(3, initial + 1) if stage in [2, 5, 8, 11] else initial
			check(g.stage_index == stage + 1 and g.hp == expected, "HP after stage %d from %d" % [stage, initial])
			check(g.recovered_hp == (expected > initial), "Incorrect recovery notice")
			g.advance(g.travel_duration + 0.1)
			check(g.hp == expected, "Duplicate recovery")


func check_adaptive() -> void:
	var mob := {"characters":6, "mob_chars":6, "boss_chars":0, "active_seconds":10.0, "effective_keys":20}
	var boss := {"characters":6, "mob_chars":0, "boss_chars":6, "active_seconds":10.0, "effective_keys":16}
	var g := Game.new()
	g.remember_campaign([{"timeline":[mob]}, {"timeline":[boss]}])
	g.start()
	check(g.pace.ability() == 2.0 and is_equal_approx(g.boss_pace.ability(), 1.6), "Separate replay speeds")
	check(g.approach_seconds < 25.0 and g.pace.spawn_factor() < 1.0, "Replay pressure missing in 1-1")
	var walk := g.approach_seconds
	for i in 8:
		var before := g.pace.ability()
		g.pace.advance(1.0)
		g.pace.finish(3)
		check(g.pace.ability() > before and g.approach_seconds == walk, "Per-character adjustment")
	check(g.pace.ability() == 3.0, "Old history still weighted")
	g.restore(checkpoint(0))
	g.advance(g.boss_phase_left)
	var limit := g.boss_time_limit
	type_char(g)
	check(limit > 0.0 and limit == g.boss_time_limit, "Deadline changed mid-sentence")
	g.start_horde(1)
	check(g.pace.ability() == 0.0 and g.pace.spawn_factor() == 1.0, "Campaign leaked into horde")


func check_horde_seed() -> void:
	var g := Game.new()
	g.remembered_horde_rate = 0.79
	var row := {"characters": 8, "mob_chars": 8, "boss_chars": 0, "active_seconds": 10.0, "effective_keys": 20}
	var history := [{"time": "2026-12-18 11:44:39", "timeline": [row]}]
	g.remember_campaign(history)
	g.start_horde(0)
	check(is_equal_approx(g.horde.rate, 1.7), "Opening missed campaign speed")
	g.horde_sample_time = "2026-12-18 12:00:00"
	g.remembered_horde_rate = 2.4
	g.remember_campaign(history)
	check(g.remembered_horde_rate == 2.4, "Older campaign overrode horde")
	history[0].time = "2026-12-18 12:01:00"
	row.characters = 7
	row.mob_chars = 7
	g.remember_campaign(history)
	check(g.remembered_horde_rate == 2.4, "Seven characters overrode horde")


func run() -> void:
	check_horde_seed()
	check_act_heal()
	check_adaptive()
	check_modes()
	check(replay_wave(false) == replay_wave(true), "Recording changed input, spawn, damage or RNG")
	check_boss_resume()
	check_intervals()
	check_history(full_campaign())
	print("Campaign records: opt-in, checkpoints, dual cards, 120 mobs, 15 bosses, storage, failures = ", failures)
	quit(int(failures > 0))
