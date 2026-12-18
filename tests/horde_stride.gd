extends SceneTree

const Main := preload("res://scenes/main.tscn")
var failures := 0


func _initialize() -> void:
	run.call_deferred()


func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)


func run() -> void:
	var main = Main.instantiate()
	main.horde_speed_path = "user://verify-stride-%d.json" % OS.get_process_id()
	root.add_child(main)
	main.set_process(false)
	main.practice = true
	main.game.remembered_horde_rate = 1.8
	seed(317)
	main.game.start_horde(main.Campaign.stage_for_id("gate"))
	var feet: Array[Vector2] = []
	var heights: Array[float] = []
	var times: Array[float] = []
	var phase := 0
	var marks := [0.0, 0.22, 0.44, 0.66, 0.88, 0.98]
	var capture := "--capture-stride" in OS.get_cmdline_user_args()
	var sheet := Image.create_empty(500, 310 * marks.size(), false, Image.FORMAT_RGB8) if capture else null
	var row_spreads: Array[float] = []
	var first_id: int = main.game.enemies[0].id
	var starting_hp: int = main.game.hp
	var ready_y := -1.0
	var strike_left := -1.0
	var strike_foot := Vector2.ZERO
	var last_left := -1.0
	var last_foot := Vector2.ZERO
	for frame in 2400:
		main._process(1.0 / 60.0)
		var enemy: Dictionary = main.game.enemies[0]
		if enemy.id != first_id or main.game.hp != starting_hp:
			check(enemy.id == first_id and enemy.has("contact_at"), "Unexpected first attacker")
			break
		var actor = main.world._actors[enemy.id]
		var foot: Vector2 = main.world.camera.unproject_position(actor.position)
		if enemy.slot < 0:
			continue
		# 蓄力與飛撲按剩餘秒數切換，最後一幀取判傷前，避開受傷震動。
		if ready_y < 0.0 and enemy.seconds_left <= main.world.Creature.HORDE_READY:
			ready_y = foot.y
		if strike_left < 0.0 and enemy.seconds_left <= main.world.Creature.HORDE_STRIKE:
			strike_left = enemy.seconds_left
			strike_foot = foot
		last_left = enemy.seconds_left
		last_foot = foot
		if main.plates.size() == 4 and enemy.progress > 0.25 and enemy.progress < 0.75:
			var row: Array[float] = []
			for other in main.game.enemies:
				if other.slot >= 0:
					row.append(main.world.camera.unproject_position(main.world._actors[other.id].position).y)
			if row.size() == 4:
				row_spreads.append(row.max() - row.min())
		if phase == marks.size() or enemy.progress < marks[phase]:
			continue
		feet.append(foot)
		times.append(main.game.combat_time)
		heights.append(foot.y - main.world.camera.unproject_position(actor.to_global(actor.face_position())).y)
		if capture:
			await RenderingServer.frame_post_draw
			var pic := root.get_texture().get_image()
			pic.convert(Image.FORMAT_RGB8)
			pic.resize(500, 310, Image.INTERPOLATE_LANCZOS)
			sheet.blit_rect(pic, Rect2i(0, 0, 500, 310), Vector2i(0, 310 * phase))
		phase += 1
	check(phase == marks.size(), "First attacker did not approach continuously")
	check(main.game.hp == starting_hp - 1 and ready_y >= 0.0 and last_left >= 0.0
		and absf(strike_left - last_left - main.world.Creature.HORDE_STRIKE) <= 2.0 / 60.0,
		"Missing first strike or contact")
	if phase == marks.size():
		var steps: Array[float] = []
		var speeds: Array[float] = []
		for i in range(1, feet.size()):
			var step := feet[i].distance_to(feet[i - 1])
			steps.append(step)
			speeds.append(step / (times[i] - times[i - 1]))
		row_spreads.sort()
		var median_spread := row_spreads[floori(row_spreads.size() * 0.5)] if not row_spreads.is_empty() else 0.0
		print("Gate foot travel (px) at ", marks, ": ", steps, "; speeds (px/s): ", speeds,
			"; foot-to-face heights: ", heights, "; median front depth spread (px): ", median_spread)
		# 平時步速要穩；最後兩段跨入預警，需能辨認出手前向鏡頭的加速。
		var walking := speeds.slice(0, 3)
		check(walking.min() > 0 and walking.max() < 1.28 * walking.min(), "Uneven visible stride")
		if strike_left > last_left:
			var speed := strike_foot.distance_to(last_foot) / (strike_left - last_left)
			var travel := last_foot.y - ready_y
			print("Strike (px/s): ", speed, "; ready to contact (px): ", travel)
			check(speed > 1.5 * walking.max() and travel > root.get_visible_rect().size.y * 0.06,
				"Missing final rush")
		for i in range(1, heights.size()):
			check(heights[i] > heights[i - 1], "Attacker stopped growing before reaching the player")
		check(median_spread > root.get_visible_rect().size.y * 0.14, "Fronts still form a horizontal line")
	if capture:
		var path := OS.get_temp_dir().path_join("hsu-stride-%s.png" % ProjectSettings.get_setting("application/config/version"))
		check(sheet.save_png(path) == OK, "Could not save motion frames")
	main.queue_free()
	await process_frame
	quit(1 if failures else 0)
