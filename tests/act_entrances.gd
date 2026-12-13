extends SceneTree

const Campaign := preload("res://scripts/campaign.gd")
const MainScene := preload("res://scenes/main.tscn")
const ENTRIES := {"platform": "train", "gate": "carriage", "wharf": "submarine", "paper-ferry": "ferry"}

var main
var failures := 0
var sheet: Image
var capture_path := ""


func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--capture="):
			capture_path = arg.trim_prefix("--capture=")
			sheet = Image.create_empty(320 * ENTRIES.size(), 800, false, Image.FORMAT_RGB8)
	run.call_deferred()


func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)


func capture(column: int, row: int) -> void:
	if sheet == null:
		return
	await RenderingServer.frame_post_draw
	var frame := root.get_texture().get_image()
	frame.convert(Image.FORMAT_RGB8)
	frame.resize(320, 200, Image.INTERPOLATE_LANCZOS)
	sheet.blit_rect(frame, Rect2i(0, 0, 320, 200), Vector2i(column * 320, row * 200))


func run() -> void:
	main = MainScene.instantiate()
	root.add_child(main)
	main.set_process(false)
	var door: ColorRect = main.get_node("%ActEntrance")
	var column := 0
	for stage in Campaign.STAGES.size():
		var place: Dictionary = Campaign.STAGES[stage]
		main._start_level(stage, true)
		if not ENTRIES.has(place.id):
			check(not door.visible and main.get_node("%Transit").visible, place.id + ": ordinary transit")
			continue
		var seconds: float = main.game.ARRIVAL_TIME if place.id == "platform" else 1.8
		check(door.visible and not main.get_node("%Transit").visible, place.id + ": entrance missing")
		check(door.material.get_shader_parameter("panel_art") == main.ENTRANCE_ART[ENTRIES[place.id]], place.id + ": wrong cabin")
		check(main.world._scenery.get_shader_parameter("artwork") == place.picture, place.id + ": wrong backdrop on arrival")
		await capture(column, 0)
		main._process(seconds * 0.48)
		main.game.pause()
		main._process(2.0)
		check(door.visible and is_equal_approx(door.material.get_shader_parameter("progress"), 0.48), place.id + ": pause moved door")
		main.game.resume()
		await capture(column, 1)
		main._process(seconds * 0.26)
		check(main.game.state == "travel" and main.game.enemies.is_empty(), place.id + ": premature combat")
		await capture(column, 2)
		main._process(seconds * 0.26 + 0.001)
		check(main.game.state == "combat" and not door.visible and not main.game.enemies.is_empty(), place.id + ": missed combat handoff")
		await capture(column, 3)
		main._start_boss_challenge(stage)
		check(main.game.state == "boss" and not door.visible, place.id + ": boss entry")
		main.game.start_horde(stage)
		check(main.game.state == "combat" and not door.visible, place.id + ": horde entry")
		column += 1
	if sheet != null:
		check(sheet.save_png(capture_path) == OK, "Could not save entrance captures")
	await create_timer(1.1).timeout
	main.queue_free()
	await process_frame
	print("Act entrances: %d failures" % failures)
	quit(1 if failures else 0)
