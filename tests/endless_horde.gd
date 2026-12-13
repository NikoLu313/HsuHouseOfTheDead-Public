extends SceneTree

const Game := preload("res://scripts/level_game.gd")
const World := preload("res://scripts/station_world.gd")
const Main := preload("res://scenes/main.tscn")
var failures := 0


func _initialize() -> void:
	call_deferred("run")


func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		if failures <= 12:
			push_error(message)


func check_plates(game: Game) -> void:
	var taken := {}
	for enemy in game.enemies:
		if enemy.slot < 0:
			continue
		var physical: String = game.keys_for_enemy(enemy)[0]
		check(enemy.word.length() == 1 and physical == enemy.first_key, "Invalid single-character plate")
		check(not taken.has(physical), "Two lit plates accept the same physical key")
		taken[physical] = true
	check(taken.size() <= 4 and game.enemies.size() <= game.horde.QUEUE_LIMIT, "Unbounded reinforcements")


func lock_and_tone() -> void:
	var g := Game.new()
	g.start_horde(0)
	# 夜 E E J；同時亮出剪 J，末鍵仍要收在夜的四聲。
	g.horde.deck.erase("夜")
	g.horde.deck.erase("剪")
	g.horde.deck.push_front("剪")
	g.horde.deck.push_front("夜")
	g.advance(0.7)
	check(g.press("e"), "Cannot lock 夜")
	g.advance(0.7)
	check_plates(g)
	check(g.nearest_enemy("j").get("word") == "剪" and g.target_id == 1 and g.typed == ["e"], "Reinforcement stole lock")
	var before := g.horde.active_seconds
	g.pause()
	g.advance(80)
	g.resume()
	check(g.horde.active_seconds == before and g.typed == ["e"], "Pause changed timing or input")
	check(not g.press("j") and g.target_id == 1, "Wrong key switched targets")
	check(g.press("e") and g.backspace() and g.typed == ["e"], "Backspace lost progress")
	check(g.press("e") and g.press("j") and g.kills == 1 and g.target_id == -1, "Fourth tone switched targets")
	check(g.press("j") and g.target_id == 2, "Next card could not be selected")
	g.advance(600)
	check(g.state == "defeat" and g.hp == 0, "Idling should end a horde run")


func play(stage: int, speed: float, slowdown: bool, remembered: float = 0.0) -> float:
	var g := Game.new()
	g.remembered_horde_rate = remembered
	g.start_horde(stage)
	var kinds := {}
	var bosses := {}
	var before_slowdown := 0.0
	var max_slots := 0
	for step in 3000:
		if g.kills >= 72 or g.state != "combat":
			break
		var current_speed := 0.6 if slowdown and g.kills >= 44 else speed
		if g.target_id == -1:
			g.advance(0.28)
		g.advance(1.0 / current_speed)
		check_plates(g)
		var card := g.suggested_target()
		if card.is_empty():
			continue
		for enemy in g.enemies:
			if enemy.slot < 0:
				continue
			if Game.Campaign.WALKING_BOSSES.has(enemy.kind):
				bosses[enemy.kind] = true
			else:
				kinds[enemy.kind] = true
				check(enemy.kind in g.horde.mob_pool, "Monster from another act")
		max_slots = maxi(max_slots, g.enemies.filter(func(e): return e.slot >= 0).size())
		var old_rate := g.horde.rate
		check(g.press(g.keys()[g.typed.size()]), "Simulated key rejected")
		check(g.horde.rate - old_rate <= 0.12001, "Pace jumped after a single input")
		if g.kills == 44 and g.target_id == -1:
			before_slowdown = g.horde.rate
	var expected_kinds := 12 if Game.STAGES[stage].world == 3 else 9
	check(kinds.size() == expected_kinds and bosses.size() == Game.Campaign.WALKING_BOSSES.size(), "Incomplete act or walking boss roster")
	check(g.kills == 72 and g.hp == 3, "Unavoidable damage at stage %d, %.2f keys/s" % [stage, speed])
	if slowdown:
		check(g.horde.rate < before_slowdown * 0.6, "Pace stayed high after slowing down")
	if speed >= 3.0:
		check(max_slots == 4, "Fast typist never saw a full front row")
	return g.horde.rate


func check_picker(main) -> void:
	var menu: Control = main.title_menu
	var start: Button = menu.get_node("%HordeMode")
	var panel: Control = menu.get_node("%HordePicker")
	var grid: GridContainer = menu.get_node("%HordeChoices")
	var g: Game = main.game
	if "--horde" in OS.get_cmdline_user_args():
		check(panel.is_visible_in_tree() and g.state == "ready" and g.horde == null, "CLI skipped horde picker")
		menu.handle_key(KEY_ESCAPE)
	start.grab_focus()
	menu.handle_key(KEY_ENTER)
	var shortcuts := "1234567890-="
	check(panel.is_visible_in_tree() and grid.columns == 3 and grid.get_child_count() == shortcuts.length(), "Expected twelve horde maps")
	if grid.get_child_count() != Game.Campaign.FINAL_STAGE:
		return
	menu.handle_key(KEY_ESCAPE)
	check(not panel.visible and root.gui_get_focus_owner() == start and g.state == "ready", "Horde picker cancel")
	start.pressed.emit()
	menu.get_node("%HordeBack").pressed.emit()
	check(not panel.visible and root.gui_get_focus_owner() == start, "Horde picker back button")
	for stage in Game.Campaign.FINAL_STAGE:
		start.pressed.emit()
		var option: Button = grid.get_child(stage)
		var place: Dictionary = Game.STAGES[stage]
		check(panel.is_visible_in_tree() and g.horde == null and g.state == "ready", "Horde started before selection")
		var caption: String = option.get_node("Caption").text
		check(place.code in caption and place.name in caption, "Wrong horde option " + place.id)
		check(option.get_node("Preview").texture == place.picture, "Wrong horde thumbnail " + place.id)
		check(option.get_node("Key").text == shortcuts[stage], "Shortcut label " + place.id)
		menu.handle_key(shortcuts.unicode_at(stage))
		check(g.horde != null and g.state == "combat" and g.stage_index == stage, "Horde shortcut " + place.id)
		main._process(1.0 / 60.0)
		check(main.world._station == stage and place.name in main.get_node("%Stop").text, "Horde backdrop or HUD " + place.id)
		main._retry_checkpoint()
		check(g.horde != null and g.stage_index == stage, "Horde retry changed map " + place.id)
		main._return_to_title()
	start.pressed.emit()
	check(root.gui_get_focus_owner() == grid.get_child(grid.get_child_count() - 1), "Forgot last horde stage")
	menu.handle_key(KEY_UP)
	menu.handle_key(KEY_LEFT)
	menu.handle_key(KEY_ENTER)
	check(g.horde != null and g.stage_index == Game.Campaign.stage_for_id("theater"), "Horde arrow navigation")
	main._return_to_title()
	start.pressed.emit()
	menu.handle_key(KEY_KP_0)
	check(g.horde != null and g.stage_index == Game.Campaign.stage_for_id("paper-ferry"), "Keypad zero did not start paper ferry")
	main._return_to_title()
	start.pressed.emit()
	await process_frame
	await process_frame
	var wharf: Button = grid.get_child(Game.Campaign.stage_for_id("wharf"))
	for down in [true, false]:
		var event := InputEventMouseButton.new()
		event.position = wharf.get_global_rect().get_center()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = down
		root.push_input(event, true)
	check(g.horde != null and g.stage_index == Game.Campaign.stage_for_id("wharf"), "Mouse did not start wharf")


func ui() -> void:
	var main = Main.instantiate()
	main.save_path = "user://horde-verification-%d.json" % OS.get_process_id()
	var profile := "user://verify-horde-speed-%d.json" % OS.get_process_id()
	main.horde_speed_path = profile
	root.add_child(main)
	main.set_process(false)
	check_motion(main.world)
	var saved := {"stage": "gate", "encounter": "travel", "form": 0, "kills": 33, "score": 400}
	main.saved_point = saved.duplicate()
	await check_picker(main)
	var g: Game = main.game
	if g.horde == null:
		main.queue_free()
		return
	var selected := g.stage_index
	main._process(1.6)
	check(main.plates.size() >= 3 and main.plates.size() <= 4 and main.get_node("%HordeStats").visible and "量測中" in main.get_node("%Speed").text, "Missing opening horde plates or HUD")
	main._process(2.6)
	check(g.enemies.size() >= 16 and main.plates.size() == 4, "Opening crowd or front-row limit")
	check(("在場 %d" % g.enemies.size()) in main.get_node("%Speed").text, "Incorrect crowd count")
	for key in g.keys():
		main._process(0.25)
		g.press(key)
	var remembered := g.remembered_horde_rate
	check(("手速 %.1f 鍵/秒" % remembered) in main.get_node("%Speed").text, "Measured key rate missing")
	check(remembered > 0.0 and FileAccess.file_exists(profile), "Typing sample was not saved")
	if "--capture-horde" in OS.get_cmdline_user_args():
		main._process(0.3)
		await RenderingServer.frame_post_draw
		var path := OS.get_temp_dir().path_join("hsu-endless-horde-v046.png")
		check(root.get_texture().get_image().save_png(path) == OK, "Screenshot failed")
		print("Rendered horde: ", path)
	g.pause()
	check("屍潮" in main.get_node("%Restart").text and "鍵/秒" in main.get_node("%Intro").text, "Missing horde pause feedback")
	main._retry_checkpoint()
	check(g.horde != null and g.kills == 0 and g.stage_index == selected, "Retry did not restart the selected horde")
	check(is_equal_approx(g.horde.rate, remembered * 0.8), "Retry missed the 80% opening speed")
	main._process(600)
	check(g.state == "defeat" and "屍潮" in main.get_node("%Action").text, "Missing horde result")
	main._act()
	check(g.horde != null and g.hp == 3 and g.stage_index == selected, "Defeat replay failed")
	main._return_to_title()
	check(g.horde == null and main.saved_point == saved and not FileAccess.file_exists(main.save_path), "Campaign checkpoint changed")
	var reopened = Main.instantiate()
	reopened.horde_speed_path = profile
	reopened.save_path = main.save_path
	root.add_child(reopened)
	reopened.set_process(false)
	reopened._start_horde(selected)
	check(is_equal_approx(reopened.game.horde.rate, remembered * 0.8), "Relaunch lost the measured rate")
	reopened._start_horde(selected)
	check(is_equal_approx(reopened.game.horde.rate, remembered * 0.8), "Unplayed retry compounded the discount")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(profile))
	# 讓最後的合成音效在場景釋放前播完。
	await create_timer(1.1).timeout
	reopened.queue_free()
	main.queue_free()
	await process_frame


func check_burst() -> void:
	var g := Game.new()
	g.start_horde(0)
	var director := g.horde
	for i in 5:
		director.active_seconds = 1.0
		director.finished(3, 12.0 + i)
	director.break_streak()
	director.active_seconds = 1.0
	director.finished(3, 17.0)
	check(director.burst_left == 0, "Mistake or damage should reset burst streak")
	for i in 6:
		director.active_seconds = 1.0
		director.finished(3, 18.0 + i)
	check(director.burst_left == 6, "Clean streak did not trigger modest burst")
	for i in director.BURST_SIZE:
		director.spawned(30 + i, 24.0 + i * 0.32, 25 + i)
	check(director.burst_left == 0, "Burst did not terminate")
	for i in 6:
		director.active_seconds = 1.0
		director.finished(3, 26.0 + i)
	check(director.burst_left == 0, "Bursts ignored cooldown")


func check_motion(world: World) -> void:
	var start := Transform3D(Basis.IDENTITY, world._floor_point(0.1, 17.0))
	var end := Transform3D(Basis.from_scale(Vector3.ONE * 2.0), world._floor_point(0.85, 5.0))
	for fps: float in [30.0, 60.0, 120.0]:
		var pose := world._limit_actor_motion(start, end, 1.0 / fps)
		var depth := world.CAMERA_HOME.z - pose.origin.z
		var u := 0.5 + pose.origin.x / world._floor_width(depth)
		check(absf(u - 0.1) * fps <= world.MAX_LATERAL_PER_SECOND + 0.001, "Projected lateral speed exceeded cap")
		check((17.0 - depth) * fps <= world.MAX_DEPTH_PER_SECOND + 0.001, "Depth exceeded cap")
		check((pose.basis.get_scale().y - 1.0) * fps <= world.MAX_SCALE_PER_SECOND + 0.001, "Size change exceeded cap")


func run() -> void:
	check_burst()
	var retry := Game.new()
	var drawn := {}
	for stage in [0, 1]:
		retry.start_horde(stage)
		while retry.kills < 30:
			retry.advance(0.25)
			var enemy := retry.suggested_target()
			if not enemy.is_empty():
				check(not drawn.has(enemy.word), "Repeating a themed character on same-act retry")
				drawn[enemy.word] = true
				for key in retry.keys():
					retry.press(key)
	lock_and_tone()
	var model := Game.new()
	model.start_horde(0)
	model.advance(4.2)
	check(model.horde.recent_arrivals(model.combat_time) == model.next_id - 1, "Recent arrival window missed opening group")
	model.pause()
	model.advance(30.0)
	check(model.horde.recent_arrivals(model.combat_time) >= 16, "Pause advanced arrival window")
	check(model.horde.recent_arrivals(model.combat_time + 10.0) == 0, "Stale arrival counter")
	for trial in 4:
		seed(42042 + trial)
		for stage in Game.Campaign.FINAL_STAGE:
			var slow := play(stage, 0.65, false)
			var fast := play(stage, 3.8, false)
			check(fast > 2 * slow, "Speed estimates did not distinguish players")
			play(stage, 3.8, true)
			play(stage, 0.65, false, 4.0)
	await ui()
	print("Endless horde: ", Game.Campaign.FINAL_STAGE, " backgrounds x 4 typing profiles x 4 seeds, 72 kills each; failures = ", failures)
	quit(1 if failures else 0)
