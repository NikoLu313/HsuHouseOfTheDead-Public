extends SceneTree

const Main := preload("res://scenes/main.tscn")
const Campaign := preload("res://scripts/campaign.gd")
const Scenery := preload("res://scripts/scenery_motion.gd")
const Save := preload("res://scripts/campaign_save.gd")
const CHECKPOINT := {
	"version": 1, "stage": "printshop", "encounter": "boss", "form": 1,
	"kills": 133, "score": 27000, "story_route": "shadow",
	"boss_id": "four_arm", "passage_id": "four_arm/shadow",
	"story_history": {"routes": ["shadow"], "shown": {}, "completed": {}}
}

var prefix := "user://stage-loading-%d-%d" % [OS.get_process_id(), Time.get_ticks_usec()]
var failures := 0
var main


func _initialize() -> void:
	run.call_deferred()


func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)


func boot(saved := false) -> void:
	main = Main.instantiate()
	main.save_path = prefix + ".json"
	main.horde_speed_path = prefix + "-speed.json"
	main.history_path = prefix + "-history.json"
	if saved:
		check(Save.write(CHECKPOINT, main.save_path) == OK, "Cannot prepare checkpoint")
	root.add_child(main)
	main.loading.enabled = true
	check(not main.loading.busy and not (main.loading is CanvasItem), "Loading must not draw over the game")
	check(not main.has_node("%Transit") and not main.has_node("%NextStop"), "Obsolete transit notice")


func close_game() -> void:
	var files := [main.save_path, main.horde_speed_path, main.history_path]
	# 結束模擬後回首頁，讓仍在播放的進場音效有機會自然結束。
	main._return_to_title()
	var deadline := Time.get_ticks_msec() + 2500
	while main.audio.announcement.playing or main.audio.feedback.playing:
		if Time.get_ticks_msec() >= deadline:
			check(false, "Stage cue did not finish")
			break
		await process_frame
	main.free()
	for path: String in files:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


func check_shaders() -> void:
	boot()
	var known := {}
	var sources := {}
	var materials := [main.gallery.scenery, main.world._scenery]
	for stage in Campaign.STAGES.size():
		main.gallery._select_stage(stage)
		main.world._pose_stage(stage)
		for projected in [false, true]:
			var material: ShaderMaterial = materials[int(projected)]
			var shader := Scenery.shader_for(stage, projected)
			check(not known.has(shader) and not sources.has(shader.code), "Shared shader: %s %s" % [stage, projected])
			known[shader] = [stage, projected]
			sources[shader.code] = true
			check(material.shader == shader, "Wrong shader selected: %d" % stage)
			check(material.get_shader_parameter("artwork") == Campaign.STAGES[stage].picture,
				"Lost artwork: %d" % stage)
	for stage in Campaign.STAGES.size():
		for projected in [false, true]:
			check(known.get(Scenery.shader_for(stage, projected)) == [stage, projected], "Rebuilt shader: %d" % stage)
	print("Stage shaders: ", known.size())
	await close_game()


func key(code: Key) -> void:
	for down in [true, false]:
		var event := InputEventKey.new()
		event.keycode = code
		event.pressed = down
		root.push_input(event, true)


func try_input() -> void:
	var state: String = main.game.state
	for code in [KEY_ESCAPE, KEY_ENTER, KEY_SPACE, KEY_A, KEY_BACKSPACE, KEY_F2, KEY_F3]:
		key(code)
		check(main.game.state == state, "Input changed state during loading: " + OS.get_keycode_string(code))
	for down in [true, false]:
		var click := InputEventMouseButton.new()
		click.position = main.get_node("%Pause").get_global_rect().get_center()
		click.button_index = MOUSE_BUTTON_LEFT
		click.pressed = down
		root.push_input(click, true)


func snapshot() -> Array:
	var g = main.game
	return [g.state, g.stage_index, g.story_route, g.hp, g.kills, g.score, g.travel_progress,
		g.combat_time, g.boss_phase, g.boss_phase_left, g.boss_time_left, g.passage_line,
		g.typed.duplicate(), g.target_id, main.world.scenery_time, main.world.motion,
		main.gallery.visible, main.gallery.stage, main.gallery.elapsed,
		g.recorder.snapshot() if g.recorder else {}]


func finish_loading(label: String) -> void:
	var loading = main.loading
	var gallery: bool = main.gallery.is_visible_in_tree()
	check(loading.busy, label + ": first draw not protected")
	check(main.gallery.modulate.a == 1.0 if gallery else main.world.is_visible_in_tree(),
		label + ": first frame hid the new scene")
	var stage: int = main.gallery.stage if gallery else main.game.stage_index
	var material: ShaderMaterial = main.gallery.scenery if gallery else main.world._scenery
	check(material.get_shader_parameter("artwork") == Campaign.STAGES[stage].picture,
		label + ": first frame showed the wrong backdrop")
	if not gallery:
		var entering: bool = main.game.state == "travel" and not main.game.entrance.is_empty()
		check(main.get_node("%ActEntrance").visible == entering, label + ": wrong first entrance frame")
	# headless 不會送出繪製訊號。同步模擬各幀，連同編譯完才送達的長幀一起驗。
	for i in 2:
		var before := snapshot()
		try_input()
		check(snapshot() == before and not main.get_node("%HordeReport").visible,
			label + ": input leaked during first draw")
		main._process(30.0)
		check(snapshot() == before, label + ": game ran during loading")
		loading.frame_presented()
		check(loading.busy == (i == 0), label + ": expected just the draw and input drain frames")
	var ready := snapshot()
	main._process(30.0)
	check(snapshot() == ready, label + ": first long frame consumed play time")
	if gallery:
		check(main.gallery.is_processing() and main.gallery.scenery.shader == Scenery.shader_for(main.gallery.stage, false),
			label + ": wrong gallery preview or still stopped")
	else:
		check(main.world._scenery.shader == Scenery.shader_for(main.game.stage_index, true),
			label + ": wrong scene prepared")
	main._process(0.1)


func restart_campaign() -> void:
	boot(true)
	var menu = main.title_menu
	var dialog: ConfirmationDialog = menu.get_node("%ConfirmNew")
	var start: Button = menu.get_node("%StartGame")
	var saved := FileAccess.get_file_as_string(main.save_path)
	start.pressed.emit()
	check(dialog.visible and not main.loading.busy, "Started before confirmation")
	dialog.get_cancel_button().pressed.emit()
	await process_frame
	check(not dialog.visible and not main.loading.busy and main.game.state == "ready", "Cancel started a game")
	check(FileAccess.get_file_as_string(main.save_path) == saved, "Cancel changed the save")
	start.pressed.emit()
	dialog.get_ok_button().pressed.emit()
	check(not dialog.visible, "Dialog covered the first scene")
	finish_loading("Restart")
	var g = main.game
	check(g.state == "travel" and g.stage_index == 0 and g.travel_progress > 0.0, "Train did not start")
	check(g.route_history.size() == 2 and Save.read(main.save_path).get("story_route") == g.story_route,
		"Restart failed to save exactly one route")
	key(KEY_ESCAPE)
	check(g.state == "paused", "Input still blocked after loading")
	main.get_node("%Restart").pressed.emit()
	check(not main.loading.busy and g.state == "travel", "Same scene loaded twice")
	await close_game()


func continue_campaign() -> void:
	boot(true)
	main.title_menu.get_node("%ContinueGame").pressed.emit()
	check(not main.audio.announcement.playing, "Started the intro cue during first draw")
	finish_loading("Continue")
	var g = main.game
	check(main.audio.announcement.stream == main.audio.tones["printshop"], "Wrong intro cue")
	check(g.state == "boss" and g.boss_id == "four_arm" and g.passage_id == CHECKPOINT.passage_id,
		"Wrong saved form or passage")
	check(g.score == CHECKPOINT.score and g.story_word_history.is_empty(), "Changed score or read ahead")
	check(is_equal_approx(g.boss_phase_left, g.intro_duration() - 0.1), "Shortened boss intro")
	await close_game()


func fresh_campaign() -> void:
	boot()
	main.title_menu.get_node("%GalleryButton").pressed.emit()
	check(not main.gallery.is_processing(), "Gallery clock running during loading")
	finish_loading("Gallery")
	key(KEY_PAGEDOWN)
	finish_loading("Next gallery page")
	key(KEY_PAGEUP)
	check(main.gallery.stage == 0 and not main.loading.busy, "Reloaded a gallery preview")
	key(KEY_ESCAPE)
	main.title_menu.get_node("%StartGame").grab_focus()
	key(KEY_ENTER)
	check(not main.title_menu.get_node("%ConfirmNew").visible, "Empty slot asked for confirmation")
	finish_loading("New game")
	var g = main.game
	check(g.state == "travel" and g.route_history.size() == 1, "New game started twice")
	# 跳過雜兵，從首領最後一擊的真實交接檢查自動換景。
	g._start_boss()
	g.changed.emit()
	check(not main.loading.busy, "Reloaded same backdrop for boss")
	main._process(g.intro_duration())
	for line in g.BOSS_MAX_HP:
		for card in g.boss_cards:
			for i in card.word.length():
				for k in g.keys_for_enemy(card):
					check(g.press(k), "Cannot finish first boss")
		main._process(g.BOSS_HURT_TIME + 0.01)
	check(g.state == "travel" and g.stage_index == 1 and g.travel_progress == 0.0, "Missed next stage")
	finish_loading("Next stage")
	check(is_equal_approx(g.travel_progress, 0.2) and g.combat_time == 0.0, "Transition did not resume")
	main._process(0.401)
	check(g.state == "combat" and is_equal_approx(g.combat_time, 0.001), "Wrong handoff time")
	key(KEY_A)
	check(main.feedback_seconds == 0.0 and g.typed.is_empty(), "Stray key before first plate")
	main._process(g.WALK_IN_TIME)
	check(main.get_node("%Bottom").visible and not g.keys().is_empty(), "Missing first plate")
	key(String(g.keys()[0]).to_upper().unicode_at(0))
	check(g.target_id == 1, "First visible key blocked")
	await close_game()


func practice() -> void:
	boot(true)
	var saved := FileAccess.get_file_as_string(main.save_path)
	main.title_menu.open_horde_picker()
	key(KEY_4)
	finish_loading("Horde")
	var g = main.game
	check(g.horde != null and g.stage_index == 3 and is_equal_approx(g.combat_time, 0.1),
		"Horde clock or picker failed")
	main._return_to_title()
	main._start_boss_challenge()
	check(main.boss_duel.is_visible_in_tree() and main.boss_duel.get_node("%Portrait").is_visible_in_tree(),
		"Missing ticket maw on the first frame")
	root.focus_exited.emit()
	check(g.state == "boss" and main.loading.busy, "Focus loss skipped loading")
	finish_loading("Ticket maw")
	check((g.state == "paused") == (not root.has_focus()), "Missing or stale pause after focus loss")
	main._return_to_title()
	main.title_menu.open_boss_picker()
	main.title_menu.get_node("%BossChoices").get_child(Campaign.FINAL_STAGE + 2).pressed.emit()
	finish_loading("Boss challenge")
	check(g.boss_id == "final_press" and g.loop_boss and g.passage.is_empty(), "Challenge form or draw changed")
	check(FileAccess.get_file_as_string(main.save_path) == saved, "Practice overwrote the campaign")
	await close_game()


func run() -> void:
	await check_shaders()
	await fresh_campaign()
	await restart_campaign()
	await continue_campaign()
	await practice()
	await process_frame
	print("Stage loading: ", failures, " failures")
	quit(1 if failures else 0)
