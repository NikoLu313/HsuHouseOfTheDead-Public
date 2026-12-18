extends SceneTree

const Game := preload("res://scripts/level_game.gd")
var failures := 0


func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		if failures <= 10:
			push_error(message)


func finish_char(g: Game) -> void:
	var sequence := g.keys()
	for i in range(g.typed.size(), sequence.size()):
		check(g.press(sequence[i]), "Input rejected during lock")


func check_lock(stage: int) -> void:
	var g := Game.new()
	g.start(stage)
	var place: Dictionary = Game.STAGES[stage]
	var tag: String = place.code
	var opening := ""
	for candidate: String in g._wave_bank():
		if candidate.length() >= 4:
			opening = candidate
			break
	g.start(stage, opening)
	g.advance(3.0)
	var locked := g.nearest_enemy()
	var id: int = locked.id
	check(g.press(g.keys()[0]), tag + " first key")
	g.advance(g.seconds_left(locked) - 0.5)
	finish_char(g)
	check(locked.char_index == 1 and locked.get("close_pressure", false), tag + " lost close pose")
	check(is_equal_approx(g.seconds_left(locked), 0.5 + Game.KNOCKBACK_SECONDS), tag + " recoil")
	check(g.press(g.keys()[0]) and g.backspace(), tag + " backspace")
	check(g.target_id == id and g.typed.is_empty(), tag + " backspace unlocked")
	check(g.press(g.keys()[0]) and not g.press("q"), tag + " wrong key accepted")
	var partial := g.typed.duplicate()
	var left := g.seconds_left(locked)
	g.pause()
	g.advance(30.0)
	g.resume()
	check(g.seconds_left(locked) == left, tag + " pause changed contact time")
	g.advance(left + 0.01)
	check(g.hp == 2 and g.target_id == id and locked.char_index == 1 and g.typed == partial,
		tag + " lost word or partial input on hit")
	check(g.attacking_enemy().id == id and g.nearest_enemy().id != id, tag + " guard handed off on hit")
	g.advance(g.seconds_left(locked) - 0.01)
	check(g.hp == 2 and g.attacking_enemy().id == id, tag + " another enemy stole a hit")
	g.advance(0.02)
	check(g.hp == 1 and g.target_id == id, tag + " waiting under lock gave immunity")
	for i in opening.length():
		if g.target_id != id:
			break
		finish_char(g)
	check(g.stage_kills == 1 and g.score == 100 * (opening.length() + 1), tag + " duplicate kill")
	check(g.seconds_left(g.nearest_enemy()) >= 2.49999, tag + " no handoff")


func check_far_lock(stage: int) -> void:
	var g := Game.new()
	g.start(stage)
	g.advance(4.0 + Game.STAGES[stage].group_interval)
	var first := g.nearest_enemy()
	var distant: Dictionary = {}
	for enemy in g.enemies:
		if enemy.slot >= 0 and enemy.id != first.id:
			distant = enemy
	var tag: String = Game.STAGES[stage].code
	first.progress = 1.0 - 0.2 / g.approach_seconds
	distant.progress = 1.0 - 6.0 / g.approach_seconds
	check(g.press(distant.first_key) and g.attacking_enemy().id == distant.id, tag + " far lock")
	g.advance(0.5)
	check(g.hp == 3, tag + " hit while locked on farther card")
	var before := {}
	for enemy in g.enemies:
		if enemy.slot >= 0 and enemy.id != distant.id:
			before[enemy.id] = g.seconds_left(enemy)
	for i in distant.word.length():
		if g.target_id == -1:
			break
		finish_char(g)
	for enemy in g.enemies:
		if before.has(enemy.id):
			check(is_equal_approx(g.seconds_left(enemy), maxf(2.5, before[enemy.id])), tag + " buffer stacked")
	g.advance(2.49)
	check(g.hp == 3, tag + " hit inside grace period")
	g.advance(0.02)
	check(g.hp == 2, tag + " no pressure while unlocked")


func idle_target(stage: int) -> Game:
	var g := Game.new()
	g.start(stage)
	# 第一字保留兩個以上的未完成鍵，方便分辨重打與真正的新進度。
	for word: String in g._wave_bank():
		var reading: String = g._wave_bank()[word].get_slice(" ", 0).get_slice("/", 0)
		if word.length() >= 2 and g._keys_for_reading(reading).size() >= 3:
			g.start(stage, word)
			break
	g.advance(g.travel_duration + 0.70)
	check(g.press(g.keys()[0]), "Could not lock for idle check")
	return g


func check_idle_input(stage: int) -> void:
	var g := idle_target(stage)
	var tag: String = Game.STAGES[stage].code
	var locked := g.target()
	var start: float = locked.progress
	g.advance(2.8)
	check(is_equal_approx((locked.progress - start) * g.approach_seconds, 2.8), tag + " sped up an active typist")
	check(not g.press("q"), tag + " accepted an invalid key")
	check(g.backspace() and g.press(g.keys()[0]), tag + " retype first key")
	g.pause()
	g.advance(120.0)
	g.resume()
	g.advance(2.0)
	# 2 秒線性加速從 1 倍升到 1.125 倍，這段多走 0.125 秒的距離。
	check(is_equal_approx((locked.progress - start) * g.approach_seconds, 4.925), tag + " wrong key, retype or pause reset pressure")
	var before: float = locked.progress
	check(g.press(g.keys()[1]), tag + " second key")
	check(locked.progress == before, tag + " valid partial key moved the enemy")
	g.advance(2.6)
	check(is_equal_approx((locked.progress - before) * g.approach_seconds, 2.6), tag + " did not resume normal speed")
	finish_char(g)
	before = locked.progress
	g.advance(2.6)
	check(is_equal_approx((locked.progress - before) * g.approach_seconds, 2.6), tag + " did not reset on completed character")


func check_idle_timing(stage: int) -> void:
	var whole := idle_target(stage)
	var frames := idle_target(stage)
	var tag: String = Game.STAGES[stage].code
	var locked := whole.target()
	var distance: float = (1.0 - locked.progress) * whole.approach_seconds
	# 2.8 秒原速、8 秒平均 1.25 倍、其後 1.5 倍，最後 2.5 秒固定原速。
	var eta := 2.8 + 8.0 + (distance - 2.8 - 10.0 - 2.5) / 1.5 + 2.5
	check(is_equal_approx(whole.seconds_left(locked), eta), tag + " wrong idle deadline")
	whole.advance(eta - 1.25)
	var remaining := eta - 1.25
	while remaining > 0.0:
		var step := minf(remaining, 1.0 / 60.0)
		frames.advance(step)
		remaining -= step
	check(is_equal_approx(locked.progress, frames.target().progress), tag + " frame-dependent idle approach")
	for g in [whole, frames]:
		var target: Dictionary = g.target()
		check(is_equal_approx(g.seconds_left(target), 1.25), tag + " warning desynchronized")
		check(is_equal_approx((1.0 - target.progress) * g.approach_seconds, 1.25), tag + " warning distance changed")
		g.advance(1.24)
		check(g.hp == 3, tag + " early idle hit")
		g.advance(0.02)
		check(g.hp == 2 and g.target_id == target.id and g.typed.size() == 1, tag + " idle hit lost lock")
	# 中距離就在加速途中接上最後 2.5 秒。未鎖定時仍照原速，旁邊的牌也不能跟著加速。
	var mid := Game.new()
	mid.start(stage)
	mid.advance(4.0)
	var lead := mid.nearest_enemy()
	var other: Dictionary = mid.enemies[1]
	lead.progress = 1.0 - 9.8 / mid.approach_seconds
	var before: float = other.progress
	check(is_equal_approx(mid.seconds_left(lead), 9.8), tag + " unlocked pressure")
	check(mid.press(lead.first_key) and is_equal_approx(mid.seconds_left(lead), 9.3), tag + " mid-ramp deadline")
	mid.advance(6.8)
	check(is_equal_approx(mid.seconds_left(lead), 2.5), tag + " wrong final approach")
	check(is_equal_approx((other.progress - before) * mid.approach_seconds, 6.8), tag + " accelerated another enemy")


func check_wave(stage: int, trial: int) -> void:
	seed(4600 + trial)
	var g := Game.new()
	g.start(stage)
	g.advance(g.travel_duration + 0.70)
	var tag: String = Game.STAGES[stage].code
	var seen := {}
	var long_count := 0
	for step in 400:
		if g.state != "combat":
			break
		var four_plus := 0
		var reserved := {}
		for enemy in g.enemies:
			if enemy.slot < 0:
				continue
			for key in enemy.first_keys:
				check(not reserved.has(key), tag + " overlapping first key")
				reserved[key] = true
			if enemy.word.length() >= 4:
				four_plus += 1
		check(four_plus <= 2, tag + " more than two 4+ cards")
		var next := g.suggested_target()
		if next.is_empty():
			g.advance(0.25)
			continue
		if next.char_index == 0:
			check(not seen.has(next.word), tag + " duplicate")
			seen[next.word] = true
			long_count += int(next.word.length() >= 3)
		finish_char(g)
		g.advance(0.55)
	check(g.state == "boss" and seen.size() == 10, tag + " incomplete wave")
	check(long_count == Game.STAGES[stage].long_words, tag + " long quota")


func check_pressure(endless: bool) -> void:
	var g := Game.new()
	seed(793)
	if endless:
		g.start_horde(1)
	else:
		g.start(1)
	g.advance(2.0 if endless else g.travel_duration + 6.0)
	var tag := "Horde" if endless else "Campaign"
	var a: Dictionary = g.enemies[3]
	var b: Dictionary = g.enemies[0]
	var health := 5 if endless else 3
	var attacker := g.nearest_enemy() if endless else a
	var waiting := a if endless else b
	var ordinary_time := g.seconds_left(attacker)
	check(g.press(a.first_key), tag + " lock")
	var predicted := g.seconds_left(attacker)
	check(g.attacking_enemy().id == attacker.id and g.target_id == a.id, tag + " wrong lock or attacker")
	if endless:
		check(attacker.id != a.id and is_equal_approx(predicted, ordinary_time), "Horde first key changed attack")
	else:
		check(predicted < ordinary_time, "Campaign no pressure on far lock")
	var before := g.combat_time
	g.advance(3.0)
	check(g.backspace() and g.press(a.first_key), tag + " retype")
	check(not g.press("q"), tag + " accepted invalid key")
	check(is_equal_approx(g.seconds_left(attacker), predicted - 3.0), tag + " same prefix refreshed protection")
	g.advance(predicted - 3.01)
	var hold := float(waiting.progress)
	check(g.hp == health and g.attacking_enemy().id == attacker.id and attacker.progress > 0.99, tag + " wrong attacker")
	g.advance(0.02)
	check(g.hp == health - 1 and attacker.progress < 0.3 and is_equal_approx(attacker.get("contact_at", -1.0), before + predicted),
		tag + " hit timing or recoil")
	check(waiting.progress >= hold and not waiting.has("contact_at") and g.target_id == a.id, tag + " queue retreated or attacked")
	check(g.pace.samples == 0, tag + " counted a partial word")
	g.advance(0.15)
	check(g.hp == health - 1, tag + " double hit")


func check_cadence() -> void:
	for speed: float in [1.0, 4.0]:
		var g := Game.new()
		seed(799)
		g.start(0)
		g.advance(g.travel_duration + Game.WALK_IN_TIME)
		var opening := g.spawn_times.duplicate()
		for i in 3:
			for key in g.keys():
				g.advance(1.0 / speed)
				check(g.press(key), "Could not type cadence sample")
		check(g.pace.samples == 3 and is_equal_approx(g.pace.measured_rate, speed), "Bad active time")
		check(g.spawn_times[0] == 0.0 and g.spawn_times[1] == opening[1], "Changed opening group")
		check(g.spawn_times.back() < opening.back() if speed > 2.0 else g.spawn_times.back() > opening.back(),
			"Upcoming groups did not respond to typing")
		check(is_equal_approx(g.spawn_times[-1] - g.spawn_times[-2], Game.GROUP_STEP), "Split a pair")
		var previous := g.pace
		g._enter_stage(1, "travel")
		check(g.pace == previous and is_equal_approx(g.group_interval, Game.STAGES[1].group_interval * previous.spawn_factor()),
			"Lost cadence between scenes")
		g.start_horde(0)
		check(g.pace.samples == 0, "Campaign measurement leaked to horde")
		g.advance(Game.WALK_IN_TIME)
		for key in g.keys():
			g.advance(1.0 / speed)
			check(g.press(key), "Rejected horde input")
		check(is_equal_approx(g.pace.measured_rate, speed) and is_equal_approx(g.horde.measured_rate, speed),
			"Different physical key rate in horde")


func _initialize() -> void:
	check_pressure(false)
	check_pressure(true)
	check_cadence()
	seed(4137)
	for stage in Game.Campaign.FINAL_STAGE:
		check_lock(stage)
		check_far_lock(stage)
		check_idle_input(stage)
		check_idle_timing(stage)
		for trial in 48:
			check_wave(stage, trial)
	print("Campaign handoff: ", Game.Campaign.FINAL_STAGE, " stages, 48 decks each, ", failures, " failures")
	quit(int(failures > 0))
