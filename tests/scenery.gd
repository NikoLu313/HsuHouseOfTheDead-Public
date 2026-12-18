extends SceneTree

# GPU regression test. Use --script tests/scenery.gd with a window, optionally
# -- --shots=<directory>. The QA harness provides an isolated user profile.
const Main := preload("res://scenes/main.tscn")
const Campaign := preload("res://scripts/campaign.gd")
var main
var book
var failures := 0
var shots := ""


func _initialize() -> void:
	run.call_deferred()


func check(condition: bool, context: String) -> void:
	if not condition:
		failures += 1
		push_error(context)


func frame(label: String = "") -> Image:
	await process_frame
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	if not shots.is_empty() and not label.is_empty():
		check(img.save_png(shots.path_join(label + ".png")) == OK, "Cannot save " + label)
	return img


# Count pixels with a visible channel change. Ignore the bottom strip with controls.
func changed(a: Image, b: Image) -> int:
	var count := 0
	for y in range(0, a.get_height() - 42, 3):
		for x in range(0, a.get_width(), 3):
			var diff := a.get_pixel(x, y) - b.get_pixel(x, y)
			if maxf(absf(diff.r), maxf(absf(diff.g), absf(diff.b))) > 0.035:
				count += 1
	return count


# Map the original artwork into the centred, aspect-preserving zoom view.
func area_changes(a: Image, b: Image, area: Rect2, threshold: float = 0.012) -> int:
	var view := Vector2(a.get_size())
	var scale := minf(view.x / 1440.0, view.y / 810.0)
	var origin := (view - Vector2(1440,810)*scale) * 0.5
	var start := Vector2i((origin + area.position*scale).ceil())
	var end := Vector2i((origin + area.end*scale).floor())
	var count := 0
	for y in range(start.y, end.y):
		for x in range(start.x, end.x):
			var d := a.get_pixel(x,y) - b.get_pixel(x,y)
			if maxf(absf(d.r),maxf(absf(d.g),absf(d.b))) > threshold:
				count += 1
	return count


func check_scene_details(id: String, a: Image, b: Image) -> void:
	var locked := []
	match id:
		"gate":
			# Leave both hems just above the fire fixed. Check away from the sparks.
			locked = [Rect2(601,388,41,23), Rect2(807,388,41,23),
					Rect2(84,151,50,51), Rect2(507,379,11,20), Rect2(907,382,7,15)]
			check(area_changes(a,b,Rect2(306,48,72,60)) > 0, "Gate leaves are frozen")
			check(area_changes(a,b,Rect2(504,338,25,26)) > 0, "Missing left fire")
			check(area_changes(a,b,Rect2(834,338,25,26)) > 0, "Missing right fire")
			check(area_changes(a,b,Rect2(264,306,20,38)) > 0, "Missing outer banner")
		"banquet":
			# Candle stems, candelabra, hanging fixture and window mullions.
			locked = [Rect2(128,299,10,32), Rect2(1302,299,10,32),
					Rect2(189,270,6,22), Rect2(302,340,6,24), Rect2(1134,340,6,24),
					Rect2(644,60,6,22), Rect2(789,60,6,22), Rect2(586,104,268,72)]
			check(area_changes(a,b,Rect2(96,277,74,46)) > 0, "Missing left candle flames")
			check(area_changes(a,b,Rect2(1271,277,74,46)) > 0, "Missing right candle flames")
			check(area_changes(a,b,Rect2(568,37,302,66)) > 0, "Missing chandelier flames")
		"belfry":
			# Clouds and straight cord either side of the moving silhouette.
			locked = [Rect2(322,162,11,37), Rect2(591,180,24,60), Rect2(492,357,82,40),
					Rect2(316,207,5,144), Rect2(393,425,133,12), Rect2(386,41,109,28)]
			check(area_changes(a,b,Rect2(348,168,89,77)) > 0, "Bell is frozen")
			check(area_changes(a,b,Rect2(141,141,34,32)) > 0, "Missing lamp light")
			check(area_changes(a,b,Rect2(1318,141,34,32)) > 0, "Missing second lamp")
		"printshop":
			# Gaps between proofs, window bars below them, clips and the two pillars.
			for x in [126, 173, 216, 253]:
				for u in [x, 1440-x]:
					locked.append(Rect2(u-2, 68, 4, 152))
			for u in [88, 1152]:
				locked.append(Rect2(u, 202, 200, 76))
			for u in [307, 1090]:
				locked.append(Rect2(u, 50, 39, 190))
			locked.append(Rect2(426, 35, 584, 35))
			for u in [105,151,197,237,275,498,940,1165,1203,1243,1289,1335]:
				check(area_changes(a,b,Rect2(u-6,78,12,116)) > 0, "Frozen proof at %d" % u)
		"wharf":
			locked = [Rect2(1070,57,42,85), Rect2(1112,120,16,33)]
			check(area_changes(a,b,Rect2(1165,65,132,50)) > 20, "Frozen school")
		"theater":
			locked = [Rect2(1014,276,14,36), Rect2(590,273,12,38), Rect2(1165,222,24,83)]
			for x in [513,1062]:
				check(area_changes(a,b,Rect2(x,231,53,75)) > 20, "Frozen drape")
		"beacon":
			locked = [Rect2(997,94,49,86), Rect2(978,162,55,29)]
			check(area_changes(a,b,Rect2(729,103,147,119)) > 20, "Frozen searchlight")
		"paper-ferry":
			# Normalized to the same 16:9 rectangle as the castle checks.
			locked = [Rect2(405,224,29,48), Rect2(338,260,45,24), Rect2(507,59,61,37)]
			# Below the lantern glow, immediately beside the swinging fringe.
			locked.append(Rect2(1279,268,24,13))
			check(area_changes(a,b,Rect2(1220,173,60,105)) > 20, "Frozen lantern")
			check(area_changes(a,b,Rect2(374,118,92,48)) > 0, "Ferry tree is frozen")
		"platform":
			check(area_changes(a,b,Rect2(676,105,220,126)) > 0, "Missing platform rain")
	for rect in locked:
		check(area_changes(a,b,rect) == 0, "%s shifted fixed detail at %s" % [id,rect])


func check_gallery(stage: int) -> void:
	var id: String = Campaign.STAGES[stage].id
	book._select_stage(stage)
	book._set_zoomed(false)
	await process_frame
	await process_frame
	var first := await frame(id + "-book")
	book._process(0.8)
	var page := changed(first, await frame())
	book._set_zoomed(true)
	book.hint_fade.kill()
	book.get_node("ZoomView/ZoomHint").modulate.a = 0.0
	var later := await frame(id + "-b")
	book.elapsed = 0.0
	book._draw_frame()
	var original := await frame(id + "-a")
	var full := changed(original, later)
	if id in ["wharf", "theater", "beacon", "printshop", "gate", "banquet", "belfry", "paper-ferry", "platform"]:
		check_scene_details(id,original,later)
		if id == "belfry":
			# Only silhouettes cross the bright moon with this much contrast. Ignore the cloud veil.
			check(area_changes(original,later,Rect2(821,122,91,74),0.58) > 10, "Missing bats over moon")
			# At ~2.24s the bell reaches the other extreme of its swing.
			book._process(2.24)
			check_scene_details(id,later,await frame("belfry-extreme"))
			book.elapsed = 0.0
			book._draw_frame()
	book.handle_key(KEY_F3)
	var low := await frame()
	book._process(0.8)
	var low_later := await frame()
	var reduced := changed(low, low_later)
	if id == "paper-shrine":
		# Reduced mode isolates the two ribbons from drifting sparks.
		for x in [427,990]:
			check(area_changes(low,low_later,Rect2(x,316,20,58)) == 0, "Shrine lattice moved")
		for x in [462,945]:
			check(area_changes(low,low_later,Rect2(x,278,38,71)) > 2, "Frozen shrine ribbon")
	book.handle_key(KEY_F3)
	var still := await frame()
	if id == "gate":
		# The fixed arch must stay put when the player switches motion modes.
		var arch := Rect2(626,196,106,66)
		for mode_frame in [original, low]:
			check(area_changes(mode_frame, still, arch) == 0, "Gate moved in static mode")
	book._process(1.1)
	var idle := changed(still, await frame())
	check(page > 2 and full > 4 and reduced > 1 and idle == 0, id + " gallery motion")
	book.handle_key(KEY_F3)
	print(id, " gallery / full / reduced / static: ", [page, full, reduced, idle])


func check_battle_motion(label: String) -> void:
	# 只推進場景時鐘。印刷所同時有世界和首領開場兩層，沿用遊戲每幀的同步順序。
	main.world.scenery_time = 0.0
	main._process(0.0)
	var before := await frame()
	main.world.scenery_time = 0.8
	main._process(0.0)
	var difference := changed(before, await frame(label + "-play"))
	check(difference > 2, label + " battle is still")
	print(label, " battle: ", difference)


func check_battle(stage: int) -> void:
	var id: String = Campaign.STAGES[stage].id
	main._start_level(stage, true)
	var world = main.world
	var mat: ShaderMaterial = world._scenery
	if stage == Campaign.FINAL_STAGE:
		main._process(main.game.travel_duration)
		main._process(0.04)
		check(main.game.boss_phase == "intro" and main.boss_duel.get_node("%IntroArt").material == main.boss_duel.printshop, "Missing animated press in intro")
		await check_battle_motion(id + "-intro")
		# 也查改版前固定取樣的 1.84 秒，這時開場圖已開始讓位給首領。
		main._process(1.84 - main.game.travel_duration - 0.04)
	else:
		for i in 46:
			main._process(0.04)
	check(mat.get_shader_parameter("location_index") == stage, id + " battle location")
	await check_battle_motion(id)
	main.game.pause()
	world.sync(1.0)
	check(is_equal_approx(mat.get_shader_parameter("clock_s"), 0.8), id + " moved during pause")
	var key := InputEventKey.new()
	key.pressed = true
	key.physical_keycode = KEY_F3
	for mode in [1, 0, 2]:
		main._input(key)
		check(world.motion == mode and book.motion == mode, id + " motion control")
	main._return_to_title()


func check_horde(stage: int) -> void:
	main._start_horde(stage)
	for i in 105:
		main._process(0.04)
	var world = main.world
	var id: String = Campaign.STAGES[stage].id
	var mat: ShaderMaterial = world._scenery
	check(mat.get_shader_parameter("location_index") == stage, id + " horde background")
	# The simulation above runs in a single UI frame. Let the first horde
	# stats and word labels finish layout before comparing identical poses.
	await process_frame
	await process_frame
	world.sync(0.0)
	main._position_plates()
	var positions := {}
	for key in main.plates:
		positions[key] = [main.plates[key].position, world.marker_position(key)]
	check(not positions.is_empty(), id + " no visible plates")
	var before := await frame()
	world.sync(0.0)
	main._position_plates()
	for key in positions:
		check(positions[key][0].is_equal_approx(main.plates[key].position), id + " plate moved with clock fixed")
	world.scenery_time += 0.85
	world.sync(0.0)
	main._position_plates()
	var count := changed(before, await frame())
	check(count > 2, id + " horde motion")
	for key in positions:
		check(positions[key][0].is_equal_approx(main.plates[key].position),
				"%s moving plate %s to %s" % [id, positions[key][0], main.plates[key].position])
		check(positions[key][1].is_equal_approx(world.marker_position(key)), id + " moving anchor")
	print(id, " horde: ", count, " plates: ", positions.size())
	main._return_to_title()


func run() -> void:
	if DisplayServer.get_name() == "headless":
		push_error("Use a rendering display for scenery.gd")
		quit(1)
		return
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--shots="):
			shots = arg.trim_prefix("--shots=")
			DirAccess.make_dir_recursive_absolute(shots)
	main = Main.instantiate()
	root.add_child(main)
	main.set_process(false)
	main.title_menu.open_gallery()
	book = main.gallery
	book.set_process(false)
	for stage in Campaign.STAGES.size():
		await check_gallery(stage)
	book._set_zoomed(false)
	book.closed.emit()
	for stage in Campaign.STAGES.size():
		await check_battle(stage)
	for stage in Campaign.STAGES.size():
		await check_horde(stage)
	main.queue_free()
	await process_frame
	print("Scenery ", ProjectSettings.get_setting("application/config/version"), " failures: ", failures)
	quit(1 if failures else 0)
