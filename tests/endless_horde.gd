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


func check_cast(world: int) -> void:
	var horde := Game.EndlessHorde.new(world)
	var mobs := []
	var bosses := []
	for place in Game.STAGES:
		if place.world == world:
			mobs.append_array(place.kinds)
			bosses.append(place.boss_id)
	check(mobs.size() == 12 and bosses.size() == 3 and horde.elite_pool.size() == 3, "Incomplete act roster")
	# 每大關連抽兩輪，每十隻一次快攻，三位首領各出場一次才重洗。
	var remaining := []
	for id in range(1, 61):
		var kind := horde.kind(id)
		if id % 10 != 0:
			check(kind in mobs, "Wrong ordinary spawn: " + kind)
			continue
		var walker: Dictionary = Game.Campaign.WALKING_BOSSES.get(kind, {})
		if remaining.is_empty():
			remaining = bosses.duplicate()
		check(walker.get("world") == world and walker.get("boss_id") in remaining,
			"Wrong act or repeated fast spawn: " + kind)
		remaining.erase(walker.get("boss_id"))


func check_hard_cast() -> void:
	var game := Game.new()
	game.start_horde(Game.Campaign.FINAL_STAGE)
	var horde := game.horde
	check(horde != null and horde.bosses_only and not game.final_encounter, "Hard horde opened the campaign finale")
	if horde == null:
		return
	check(horde.mob_pool.is_empty() and horde.elite_pool.size() == 15, "Wrong hard mode cast")
	var union := {}
	for world in Game.EndlessHorde.CHARACTERS.size():
		var local := Game.EndlessHorde.new(world)
		check(not local.bosses_only, "Regular horde became hard mode")
		for glyph in local.bank:
			check(horde.bank.get(glyph) == local.bank[glyph], "Changed single-character reading: " + glyph)
		union.merge(local.bank)
	check(horde.bank.size() == union.size(), "Unexpected printshop character")
	var first: Dictionary = game.enemies[0]
	var ordinary := first.duplicate()
	ordinary.kind = Game.STAGES[0].kinds[0]
	var normal_time := horde.arrival_budget(ordinary, [])
	var last := ""
	for cycle in 8:
		var seen := {}
		for i in 15:
			var id := cycle * 15 + i + 1
			var kind: String = first.kind if id == 1 else horde.kind(id)
			check(kind != last and not seen.has(kind), "Duplicate hard spawn: " + kind)
			seen[kind] = true
			last = kind
			var elite := first.duplicate()
			elite.kind = kind
			check(is_equal_approx(normal_time, horde.arrival_budget(elite, []) * 1.18),
				"Not a fast attacker: " + kind)
		for walker in Game.Campaign.WALKING_BOSSES:
			check(seen.has(walker), "Missing hard spawn: " + walker)
	game.advance(600)
	check(game.state == "defeat" and game.hp == 0, "Printshop did not reach defeat")
	game.start(Game.Campaign.FINAL_STAGE)
	check(game.final_encounter and game.horde == null, "Hard mode leaked into the finale")


func play(stage: int, speed: float, slowdown: bool, remembered: float = 0.0) -> float:
	var g := Game.new()
	var hard := stage == Game.Campaign.FINAL_STAGE
	g.remembered_horde_rate = remembered
	g.start_horde(stage)
	var kinds := {}
	var bosses := {}
	var before_slowdown := 0.0
	# 回血會改變剩餘體力，改用受傷事件確認校準後沒有再受傷。
	var damage := [0]
	g.hurt.connect(func(): damage[0] += 1)
	var settled_hits := 0
	var settled_hp := 5
	var max_slots := 0
	for step in 3000:
		if g.kills >= 72 or g.state != "combat":
			break
		# 從每秒 3.8 鍵突然降至 0.6，或帶入過快的舊手速時，未完成的字不會救場。
		if g.kills == (46 if slowdown else 2) and g.target_id == -1:
			settled_hp = g.hp
			settled_hits = damage[0]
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
				var walker: Dictionary = Game.Campaign.WALKING_BOSSES[enemy.kind]
				if not hard:
					check(walker.world == Game.STAGES[stage].world and walker.boss_id not in Game.Campaign.FINAL_FORMS,
						"Walking boss from another act: " + enemy.kind)
				bosses[walker.boss_id] = true
			else:
				kinds[enemy.kind] = true
				check(enemy.kind in g.horde.mob_pool, "Monster from another act")
		max_slots = maxi(max_slots, g.enemies.filter(func(e): return e.slot >= 0).size())
		var old_rate := g.horde.rate
		check(g.press(g.keys()[g.typed.size()]), "Simulated key rejected")
		check(g.horde.rate - old_rate <= 0.12001, "Pace jumped after a single input")
		if g.kills == 44 and g.target_id == -1:
			before_slowdown = g.horde.rate
	if hard:
		check(kinds.is_empty() and bosses.size() == 15, "Hard mode must field all fifteen bosses")
	else:
		check(kinds.size() == 12 and bosses.size() == 3, "Incomplete act or walking boss roster")
	check(g.kills == 72 and damage[0] == settled_hits, "Damage after calibration at stage %d, %.2f keys/s" % [stage, speed])
	if slowdown or remembered > speed:
		check(settled_hp >= 3, "Failed to recover after abrupt speed drop")
	else:
		check(g.hp == 5 and damage[0] == 0, "Unavoidable damage at steady speed")
	if slowdown:
		check(g.horde.rate < before_slowdown * 0.6, "Pace stayed high after slowing down")
	if speed >= 3.0:
		check(max_slots == 4, "Fast typist never saw a full front row")
	return g.horde.rate


func click_choice(option: Button) -> void:
	await process_frame
	await process_frame
	for down in [true, false]:
		var event := InputEventMouseButton.new()
		event.position = option.get_global_rect().get_center()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = down
		root.push_input(event, true)


func check_hard_picker(main) -> void:
	var menu: Control = main.title_menu
	var grid: GridContainer = menu.get_node("%HordeChoices")
	var hard: Button = menu.get_node("%HordeHard")
	var g: Game = main.game
	var place: Dictionary = Game.STAGES[Game.Campaign.FINAL_STAGE]
	check(hard.is_visible_in_tree() and hard.get_node("Preview").texture == place.picture,
		"Missing printshop preview")
	var caption: String = hard.get_node("Caption").text
	var detail: String = hard.get_node("Detail").text
	check(place.name in caption and "困難" in caption and "15 名 BOSS" in detail and "全員快攻" in detail,
		"Missing printshop difficulty or roster")
	check(caption in hard.accessibility_name and hard.get_node("Key").text == "H", "Missing printshop shortcut")
	for column in grid.columns:
		var option: Button = grid.get_child(grid.get_child_count() - grid.columns + column)
		option.grab_focus()
		menu.handle_key(KEY_DOWN)
		check(root.gui_get_focus_owner() == hard, "Down did not reach hard mode")
		menu.handle_key(KEY_UP)
		check(root.gui_get_focus_owner() == option, "Up lost the previous column")
	menu.handle_key(KEY_DOWN)
	menu.handle_key(KEY_DOWN)
	check(root.gui_get_focus_owner() == menu.get_node("%HordeBack"), "Down did not reach the header")
	menu.handle_key(KEY_UP)
	check(root.gui_get_focus_owner() == hard, "Header did not return to hard mode")
	menu.handle_key(KEY_ENTER)
	if g.horde == null or g.stage_index != Game.Campaign.FINAL_STAGE:
		check(false, "Enter did not start hard horde")
		return
	main._process(1.0 / 60.0)
	check(g.state == "combat" and main.world._station == Game.Campaign.FINAL_STAGE
		and place.name in main.get_node("%Stop").text, "Printshop opened the wrong encounter")
	main._retry_checkpoint()
	check(g.horde != null and g.stage_index == Game.Campaign.FINAL_STAGE, "Printshop retry changed map")
	main._return_to_title()
	menu.open_horde_picker()
	check(root.gui_get_focus_owner() == hard, "Forgot last printshop selection")
	menu.handle_key(KEY_RIGHT)
	check(root.gui_get_focus_owner() == grid.get_child(0), "Hard mode did not wrap to first stage")
	var shortcut := InputEventKey.new()
	shortcut.physical_keycode = KEY_H
	shortcut.pressed = true
	main._input(shortcut)
	check(g.horde != null and g.stage_index == Game.Campaign.FINAL_STAGE and g.horde.bosses_only,
		"H did not start hard horde")
	main._process(1.6)
	check("困難屍潮" in main.get_node("%Stop").text and not main.plates.is_empty(), "Missing hard horde HUD")
	for plate in main.plates.values():
		check(plate.get_node("%Key").text.begins_with("快攻 "), "Hard horde plate lost its fast spawn marker")
	for key: String in g.keys():
		main._process(0.25)
		var event := InputEventKey.new()
		event.physical_keycode = key.to_upper().unicode_at(0)
		event.pressed = true
		main._input(event)
	check(g.kills == 1 and g.hp == 5 and g.state == "combat", "Cannot type the first printshop card")
	main._return_to_title()
	menu.open_horde_picker()
	await click_choice(hard)
	check(g.horde != null and g.stage_index == Game.Campaign.FINAL_STAGE, "Mouse did not start hard horde")
	main._return_to_title()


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
	await check_hard_picker(main)
	start.pressed.emit()
	var wharf: Button = grid.get_child(Game.Campaign.stage_for_id("wharf"))
	await click_choice(wharf)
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
	check(("手速 %.1f 鍵/秒" % g.horde.measured_rate) in main.get_node("%Speed").text, "Measured key rate missing")
	for i in range(1, 8):
		check(g.remembered_horde_rate == 0.0 and not FileAccess.file_exists(profile), "Short round saved")
		for key in g.keys():
			main._process(0.25)
			g.press(key)
	var remembered := g.remembered_horde_rate
	check(remembered > 0.0 and FileAccess.file_exists(profile), "Typing sample was not saved")
	if "--capture-horde" in OS.get_cmdline_user_args():
		main._process(0.3)
		await RenderingServer.frame_post_draw
		var path := OS.get_temp_dir().path_join("hsu-endless-horde-v046.png")
		check(root.get_texture().get_image().save_png(path) == OK, "Screenshot failed")
		print("Rendered horde: ", path)
	g.pause()
	check(main.get_node("%Restart").text == "重新選關" and "鍵/秒" in main.get_node("%Intro").text, "Missing horde pause feedback")
	main.get_node("%Restart").pressed.emit()
	check(g.horde == null and main.title_menu.get_node("%HordePicker").is_visible_in_tree(), "Pause did not open picker")
	main.title_menu.handle_key(KEY_ENTER)
	check(g.horde != null and g.kills == 0 and g.stage_index == selected, "Picker lost last selection")
	check(is_equal_approx(g.horde.rate, remembered * 0.85), "Retry missed the 85% opening speed")
	main._process(600)
	check(g.state == "defeat" and "重新選關" in main.get_node("%Action").text, "Missing horde result")
	main._act()
	check(g.horde == null and main.title_menu.get_node("%HordePicker").is_visible_in_tree(), "Defeat did not open picker")
	main.title_menu.handle_key(KEY_ENTER)
	check(g.horde != null and g.hp == 5 and g.stage_index == selected, "Defeat replay failed")
	main._return_to_title()
	check(g.horde == null and main.saved_point == saved and not FileAccess.file_exists(main.save_path), "Campaign checkpoint changed")
	var reopened = Main.instantiate()
	reopened.horde_speed_path = profile
	reopened.save_path = main.save_path
	root.add_child(reopened)
	reopened.set_process(false)
	reopened._start_horde(selected)
	check(is_equal_approx(reopened.game.horde.rate, remembered * 0.85), "Relaunch lost the measured rate")
	reopened._start_horde(selected)
	check(is_equal_approx(reopened.game.horde.rate, remembered * 0.85), "Unplayed retry compounded the discount")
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
	for world in range(Game.Campaign.WORLDS.size() - 1):
		check_cast(world)
	check_hard_cast()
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
		for stage in Game.STAGES.size():
			var slow := play(stage, 0.65, false)
			var fast := play(stage, 3.8, false)
			check(fast > 2 * slow, "Speed estimates did not distinguish players")
			play(stage, 3.8, true)
			play(stage, 0.65, false, 4.0)
	await ui()
	print("Endless horde: ", Game.STAGES.size(), " backgrounds x 4 typing profiles x 4 seeds, 72 kills each; failures = ", failures)
	quit(1 if failures else 0)
