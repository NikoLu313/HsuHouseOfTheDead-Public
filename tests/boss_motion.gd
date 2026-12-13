extends SceneTree

const MainScene := preload("res://scenes/main.tscn")
const Campaign := preload("res://scripts/campaign.gd")
const Model := preload("res://scripts/level_game.gd")
const Paper := preload("res://scripts/paper_duel.gd")
const Save := preload("res://scripts/campaign_save.gd")
const ARMS := ["left_done", "right_done"]

var main
var game: Model
var portrait: TextureRect
var failures := 0


func _initialize() -> void:
	run.call_deferred()


func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error("%s mode=%d phase=%s: %s" % [game.boss_id, main.boss_duel.motion, game.boss_phase, message])


func pose(key: String) -> float:
	var art := portrait.material as ShaderMaterial
	if art == null or art.get_shader_parameter(key) == null:
		check(false, "Missing uniform " + key)
		return -1.0
	return float(art.get_shader_parameter(key))


func check_intro(id: String) -> void:
	check(game.boss_id == id and game.boss_phase == "intro", "Wrong encounter")
	var art := portrait.material as ShaderMaterial
	if art == null or art.shader == null:
		check(false, "Missing portrait material")
		return
	if id in Paper.ROLES:
		check(art.shader == Paper.ART and pose("role") == Paper.ROLES.find(id), "Wrong paper role")
	else:
		check(art.shader.code.contains("#define " + id.to_upper()), "Wrong portrait shader")
		check(pose(ARMS[0]) == 0.0 and pose(ARMS[1]) == 0.0, "Arm state carried over")
	for key in ["clock_s", "pulse", "damage", "recoil", "lunge", "warning"]:
		check(is_zero_approx(pose(key)), "Stale " + key)


func finish_card(card: Dictionary) -> void:
	for i in range(card.char_index, card.word.length()):
		for key in game.keys_for_enemy(card):
			check(game.press(key), "Rejected key on " + card.word)


func duel(stage: int, form: int, mode: int, first: int) -> void:
	var id: String = Campaign.forms(stage)[form]
	main._start_boss_challenge(stage, form)
	check_intro(id)
	main._process(game.intro_duration())
	var start := pose("clock_s")
	main._process(2.4)
	var clock := pose("clock_s")
	var remaining := game.boss_time_left
	check(pose("movement") == mode * 0.5, "Wrong idle strength")
	check(is_equal_approx(clock - start, 2.4 if mode > 0 else 0.0), "Wrong idle clock")

	# 首個完整音節才觸發回饋。站長和船長的加秒不可讓待機動畫倒轉。
	var card := game.boss_cards[first]
	var keys := game.keys_for_enemy(card)
	for i in keys.size():
		check(pose("pulse") == 0.0, "Partial input triggered a pulse")
		check(game.press(keys[i]), "Rejected opening syllable")
	var bonus := 1.5 if game.midnight_master else (2.0 if id == "anchor_captain" else 0.0)
	check(is_equal_approx(game.boss_time_left, remaining + bonus), "Wrong time bonus")
	check(card.char_index == 1 and pose("pulse") == 1.0 and pose("clock_s") == clock, "First character response")
	game.pause()
	main._process(4.0)
	game.resume()
	check(pose("clock_s") == clock and pose("pulse") == 1.0, "Pose changed during pause")
	main._process(0.4)
	check(pose("pulse") == 0.0 and (mode == 0 or pose("clock_s") > clock), "Pulse did not settle")

	if id == "four_arm":
		remaining = game.boss_time_left
		finish_card(card)
		check(game.boss_time_left == remaining and game.boss_hp == Model.BOSS_MAX_HP, "First arm reset timer or cost HP")
		main._process(0.24)
		check(pose(ARMS[first]) == 1.0 and pose(ARMS[1 - first]) == 0.0, "Wrong arm retracted")
		check(is_same(game.boss_target, game.boss_cards[1 - first]), "Wrong second card")

	# 同一句先逾時，再在最後半秒打完。兩種結果須互斥。
	main._process(game.boss_time_left - 1.8)
	check(is_equal_approx(pose("warning"), 0.5), "Missing three-second warning")
	main._process(game.boss_time_left)
	main._process(0.25)
	check(game.hp == 2 and game.boss_phase == "bite" and pose("lunge") > 0.99 and pose("recoil") == 0.0, "Timeout")
	main._process(Model.BOSS_BITE_TIME)
	if id == "four_arm":
		check(pose(ARMS[first]) == 1.0, "Timeout reopened a completed arm")
	main._process(game.boss_time_left - 0.5)
	check(pose("warning") == 1.0 and pose("lunge") == 0.0, "Warning after timeout")
	finish_card(game.boss_target)
	check(game.hp == 2 and game.boss_hp == Model.BOSS_MAX_HP - 1 and game.boss_phase == "hurt", "Interrupted strike")
	check(pose("recoil") == 1.0 and pose("warning") == 0.0 and pose("lunge") == 0.0, "Stale attack on hit")
	main._process(Model.BOSS_HURT_TIME)
	check(pose("damage") == 1.0 and pose("pulse") == 0.0, "Damage did not persist into next line")
	# 帶著上一句的損傷及新字回饋重試或直接切王，檢查下一次登場。
	for key in game.keys():
		check(game.press(key), "Rejected new line")
	if mode == 2:
		game.pause()
		main._retry_checkpoint()
		check_intro(id)


func run() -> void:
	var scratch := "user://verify-motion-%d-%d.json" % [OS.get_process_id(), Time.get_ticks_usec()]
	main = MainScene.instantiate()
	main.save_path = scratch
	root.add_child(main)
	main.set_process(false)
	main.loading.enabled = false
	game = main.game
	portrait = main.boss_duel.get_node("%Portrait")
	seed(68015)
	for mode in [2, 1, 0]:
		main._set_motion(mode)
		var seen := {}
		for stage in Campaign.STAGES.size():
			for form in Campaign.forms(stage).size():
				var id: String = Campaign.forms(stage)[form]
				duel(stage, form, mode, 0)
				if id == "four_arm":
					duel(stage, form, mode, 1)
				seen[id] = true
		check(seen.size() == 15 and seen.size() == Campaign.BOSSES.size(), "Missing duel")
	check(not FileAccess.file_exists(scratch), "Practice wrote a checkpoint")
	for id: String in Campaign.BOSSES:
		var path := Save.boss_words_path(scratch, id)
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	# 模擬戰鬥的 _process() 不會推進音訊執行緒。等最後的進場與打字音播完再釋放場景。
	var deadline := Time.get_ticks_msec() + 4000
	for player: AudioStreamPlayer in [main.audio.announcement, main.audio.feedback]:
		while player.playing and Time.get_ticks_msec() < deadline:
			await process_frame
		check(not player.playing, "Audio playback did not finish before teardown")
	main.queue_free()
	await process_frame
	await create_timer(0.25).timeout
	print("Boss motion: 15 opponents, 3 modes, both arm orders, failures = ", failures)
	quit(1 if failures else 0)
