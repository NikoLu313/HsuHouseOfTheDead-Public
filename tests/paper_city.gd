extends SceneTree

# Run with --path <project> or --main-pack <exe> and an external --script path.
const MainScene := preload("res://scenes/main.tscn")
const Model := preload("res://scripts/level_game.gd")
const Campaign := preload("res://scripts/campaign.gd")
const Save := preload("res://scripts/campaign_save.gd")
const BossMotion := preload("res://scripts/boss_motion.gd")
const MAPS := ["paper-ferry", "paper-alley", "paper-shrine"]
const BOSSES := ["soul_lantern", "shadow_cutter", "vermilion_palanquin"]
const OMEN_KILLS := [4, 5, 7]

var main
var game: Model
var portrait: TextureRect
var scenery: ShaderMaterial
var motion := 2
var failures := 0
var replay: Array = []
var baseline: Array = []


func _initialize() -> void:
	run.call_deferred()


func check(ok: bool, message: String) -> bool:
	if not ok:
		failures += 1
		if failures <= 12:
			push_error("motion=%d %s %s: %s" % [motion, game.encounter_name(), game.boss_phase, message])
	return ok


func tick(seconds: float) -> void:
	main._process(seconds)


func pose(parameter: String) -> float:
	if not check(portrait.material is ShaderMaterial, "Missing paper material for " + parameter):
		return -1.0
	return float(portrait.material.get_shader_parameter(parameter))


func record(label: String) -> void:
	replay.append([label, game.state, game.stage_index, game.boss_phase, game.boss_hp,
		game.hp, game.kills, game.score, game.target_id, game.boss_time_left])


# Leave only the final physical key pending, including the space for a first tone.
func prepare_card() -> String:
	var card := game.suggested_target()
	if not check(not card.is_empty(), "Missing target"):
		return ""
	var sequence := ""
	var before := game.score
	var first: int = card.char_index
	for i in range(first, card.word.length()):
		var keys := game.keys()
		if not check(not keys.is_empty(), "Empty key sequence for " + card.word):
			return ""
		for j in keys.size():
			var key: String = keys[j]
			sequence += key
			if i == card.word.length() - 1 and j == keys.size() - 1:
				replay.append([card.word, card.id, sequence])
				check(game.score == before + 100 * (i - first), "Scored an incomplete syllable")
				return key
			if not check(game.press(key), "Rejected key for " + card.word):
				return ""
			if i == first and j == 0:
				check(game.target_id == card.id, "First key locked the wrong target")
				if game.state == "combat":
					check(card.first_key == key, "Displayed first key disagrees with input")
	return ""


func finish_card(seconds: float = -1.0) -> void:
	var last := prepare_card()
	if last.is_empty():
		return
	var hp := game.hp
	var score := game.score
	var boss_hp := game.boss_hp
	var fighting := game.state == "boss"
	if seconds > 0.0:
		if seconds < 3.0:
			tick(game.boss_time_left - 1.8)
			var warning := pose("warning")
			var breath := pose("breath")
			var partial := game.typed.duplicate()
			check(is_equal_approx(warning, 0.5), "Missing midpoint warning")
			game.pause()
			tick(5.0)
			check(game.typed == partial and is_equal_approx(game.boss_time_left, 1.8), "Pause consumed time or input")
			check(pose("warning") == warning and pose("breath") == breath, "Boss moved while paused")
			game.resume()
		tick(game.boss_time_left - seconds)
		check(is_equal_approx(game.boss_time_left, seconds), "Wrong boundary time")
		check(is_equal_approx(pose("warning"), 0.0 if seconds == 3.0 else 1.0), "Warning boundary")
	check(game.press(last), "Rejected the last key")
	check(game.hp == hp and game.score == score + (100 if fighting else 200), "Completion cost health or scored twice")
	if fighting:
		check(game.boss_hp == boss_hp - 1 and game.boss_phase == "hurt", "Completion lost to timeout")
		if seconds > 0.0:
			check(pose("warning") == 0.0 and pose("lunge") == 0.0 and pose("recoil") > 0.99, "Hit did not cancel warning")
	record("completed")


func district(index: int, hp: int) -> void:
	if not check(game.state == "travel" and game.stage_index == Campaign.stage_for_id(MAPS[index]), "Wrong arrival"):
		return
	check(game.hp == hp and main.run_point.stage == MAPS[index], "Arrival changed health or checkpoint")
	check(scenery.get_shader_parameter("district") == index and is_zero_approx(scenery.get_shader_parameter("omen")), "Previous background leaked")
	tick(game.travel_duration + 0.01)
	tick(game.spawn_times.back() + Model.WALK_IN_TIME + 0.1)
	check(is_equal_approx(scenery.get_shader_parameter("movement"), 0.5 * motion), "Motion setting did not reach stage")
	for n in Model.WAVE_SIZE:
		finish_card()
		if failures: return
		if n + 1 == OMEN_KILLS[index]:
			tick(0.4)
			var time: float = scenery.get_shader_parameter("clock_s")
			var omen: float = scenery.get_shader_parameter("omen")
			check(is_equal_approx(omen, 1.0 if motion == 2 else 0.0), "Wrong kill-triggered effect")
			game.pause()
			tick(2.0)
			check(scenery.get_shader_parameter("clock_s") == time and scenery.get_shader_parameter("omen") == omen, "Scenery moved while paused")
			game.resume()
			tick(0.41)
			check(is_zero_approx(scenery.get_shader_parameter("omen")), "Effect never ended")
	if not check(game.state == "boss" and game.boss_id == BOSSES[index] and game.hp == hp, "Wrong boss handoff"):
		return
	check(pose("role") == index and pose("intro") == 1.0, "Wrong entrance pose")
	tick(game.intro_duration())
	tick(0.4)
	check(is_equal_approx(pose("breath"), sin(1.0) * 0.5 * motion), "Unexpected breathing strength")
	for line in Model.BOSS_MAX_HP:
		finish_card(3.0 if line % 2 == 0 else 0.6)
		if failures: return
		tick(Model.BOSS_HURT_TIME)
		var leaving_city := index == MAPS.size() - 1 and line == Model.BOSS_MAX_HP - 1
		var expected_hp := mini(hp + 1, 3) if leaving_city else hp
		check(game.hp == expected_hp, "Unexpected health after boss recoil")
	record("cleared")


func story(hp: int) -> void:
	# Finish the beacon with one or three hearts. Each world crossing restores at most one.
	main.practice = true
	game.restore({"stage": "beacon", "encounter": "boss", "form": 0, "kills": 98, "score": 10000}, main.practice)
	check(game.story_route.is_empty(), "Practice selected a campaign route")
	tick(game.intro_duration())
	for miss in range(3 - hp):
		tick(game.boss_time_left + 0.01)
		tick(Model.BOSS_BITE_TIME)
	check(game.hp == hp, "Wrong health before leaving the beacon")
	for line in Model.BOSS_MAX_HP:
		finish_card()
		if failures: return
		tick(Model.BOSS_HURT_TIME)
	var paper_hp := mini(hp + 1, 3)
	check(game.recovered_hp == (hp < 3), "Wrong recovery entering the ferry")
	for index in MAPS.size():
		district(index, paper_hp)
		if failures: return
		if index < MAPS.size() - 1:
			check(not game.recovered_hp, "Recovered within the same world")
	check(game.recovered_hp == (paper_hp < 3), "Wrong recovery entering the printshop")
	tick(game.travel_duration + 0.01)
	check(game.final_encounter and game.boss_id == "type_picker" and game.kills == 132 and game.hp == mini(paper_hp + 1, 3), "Lost progress entering printshop")
	check(portrait.material.shader == BossMotion.shader_for("type_picker") and scenery.get_shader_parameter("district") == -1, "Paper artwork leaked into printshop")
	record("printshop")


func timeout_and_retry(index: int) -> void:
	main._start_boss_challenge(Campaign.stage_for_id(MAPS[index]))
	tick(game.intro_duration())
	for key in game.keys():
		check(game.press(key), "Failed to type the opening character")
	var score := game.score
	tick(game.boss_time_left + 0.01)
	tick(0.25)
	check(game.hp == 2 and game.boss_phase == "bite" and pose("lunge") > 0.99, "Timeout did not strike once")
	record("timeout")
	tick(Model.BOSS_BITE_TIME)
	check(game.boss_phase == "word" and game.boss_target.char_index == 1 and game.score == score and game.hp == 2, "Timeout lost progress")
	tick(game.boss_time_left - 0.5)
	check(pose("warning") == 1.0, "No warning on resumed line")
	game.pause()
	main._retry_checkpoint()
	check(game.hp == 3 and game.boss_id == BOSSES[index] and game.boss_phase == "intro", "Retry changed boss")
	for parameter in ["warning", "recoil", "lunge", "damage"]:
		check(is_zero_approx(pose(parameter)), "Stale retry pose " + parameter)
	record("retry")
	main._start_boss_challenge(Campaign.stage_for_id("platform"))
	check(portrait.material.shader == BossMotion.shader_for("ticket_maw"), "Normal boss kept the paper shader")


func threats() -> void:
	for id in MAPS:
		main._start_level(Campaign.stage_for_id(id), true)
		tick(game.travel_duration + 0.01)
		tick(8.0)
		var lead := game.nearest_enemy()
		var actor = main.world._actors[lead.id]
		var sheet := Campaign.mob_sheet(lead.kind)
		for kind in Campaign.STAGES[game.stage_index].kinds:
			check(Campaign.mob_sheet(kind).get_size() == Vector2(2288,352), "Missing attack atlas " + kind)
		tick(game.seconds_left(lead) - 1.1)
		check(actor._figure.texture == sheet and actor._figure.frame == 12, "No windup")
		check(main.plates[lead.id].theme_type_variation == &"WarningPlate", "No attack key indication")
		for enemy in game.enemies:
			var other = main.world._actors[enemy.id]
			if enemy.id != lead.id:
				check(other._figure.frame < 12, "Non-leader warned")
			check(other.in_shadow == (enemy.slot < 0), "Rear contrast did not match visible cards")
		var anchor: Vector3 = actor.marker_position()
		game.pause()
		var key := InputEventKey.new()
		key.pressed = true
		key.physical_keycode = KEY_F3
		for i in 3:
			main._input(key)
			check(main.world.motion == posmod(motion - i - 1, 3), "F3 missed motion setting")
			check(main.boss_duel.motion == main.world.motion, "Duel motion not synchronized")
			tick(1.0)
		check(is_equal_approx(game.seconds_left(lead), 1.1), "Changing motion advanced the attack")
		check(actor.marker_position().is_equal_approx(anchor), "Paused marker moved")
		game.resume()
		tick(0.91)
		check(actor._figure.texture == sheet and actor._figure.frame == 15, "No attack")
		# 撲擊時牌尖應落在當格的頭頂，鏡像時也要跟著換邊。
		var head: Vector2i = actor.HEADS[lead.kind][5]
		var direction := -1 if actor._figure.flip_h else 1
		var expected := Vector3((head.x - 88) * direction, 172 - head.y, 0) * float(actor._figure.pixel_size)
		check(actor.marker_position().is_equal_approx(expected), "Attack lost its head marker")
		for k in game.keys_for_enemy(lead):
			check(game.press(k), "Could not counterattack")
		check(actor._figure.texture == sheet and actor._figure.frame == 18, "Attack was not interrupted")
		tick(0.09)
		var face: Rect2 = main.world.face_rect(lead.id, 0.0)
		for plate in main.plates.values():
			check(not face.intersects(plate.get_rect()), "Another plate hid the recoiling face")
		tick(0.21)
		check(main.plates[lead.id].theme_type_variation == &"LockedPlate", "Attack color remained after interrupt")
		check(game.hp == 3 and not actor.dying and actor._figure.frame in range(4, 12), "Stagger did not return to walk")


func run() -> void:
	for mode in [2, 1, 0]:
		motion = mode
		var scratch := "user://verify-paper-%d-%d.json" % [OS.get_process_id(), Time.get_ticks_usec()]
		main = MainScene.instantiate()
		main.save_path = scratch
		root.add_child(main)
		main.set_process(false)
		game = main.game
		main.world.motion = motion
		main.boss_duel.motion = motion
		portrait = main.boss_duel.get_node("%Portrait")
		scenery = main.world._scenery
		replay = []
		seed(60123)
		for hp in [1, 3]:
			story(hp)
			if failures: break
		if not failures:
			for i in MAPS.size():
				timeout_and_retry(i)
			threats()
		if motion == 2:
			baseline = replay
		else:
			check(replay == baseline, "Motion changed cards, keys, locks, score, timer or outcome")
		check(not FileAccess.file_exists(scratch), "Practice wrote a campaign checkpoint")
		check(game.route_history.is_empty() and game.story_word_history.is_empty() and game.story_completed.is_empty(), "Practice changed story history")
		await create_timer(1.1).timeout
		main.queue_free()
		await process_frame
		for id: String in Campaign.BOSSES:
			var path := Save.boss_words_path(scratch, id)
			if FileAccess.file_exists(path):
				DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
		if failures: break
	print("Paper city: 1/3 HP, 3.0/0.6 s, scenery, timeout, retry, motion 2/1/0; failures = ", failures)
	quit(1 if failures else 0)
