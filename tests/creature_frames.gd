extends SceneTree

# 需有繪圖裝置。比對實際彩色像素和剪影，避免只有改色，或換頁後仍是前一隻。
const Main := preload("res://scenes/main.tscn")
const Campaign := preload("res://scripts/campaign.gd")
var failures := 0
var shots := ""
var main


func _initialize() -> void:
	run.call_deferred()


func check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		push_error(label)


func save_picture(label: String) -> void:
	if not shots.is_empty():
		check(root.get_texture().get_image().save_png(shots.path_join(label + ".png")) == OK, label)


func sample(book, t: float, label := "") -> Image:
	book.elapsed = t
	book._draw_frame()
	await RenderingServer.frame_post_draw
	if not label.is_empty():
		save_picture(label)
	return book.studio.get_texture().get_image()


func silhouette_change(a: Image, b: Image) -> int:
	var diff := 0
	for y in range(0, a.get_height(), 3):
		for x in range(0, a.get_width(), 3):
			if absf(a.get_pixel(x, y).a - b.get_pixel(x, y).a) > 0.5:
				diff += 1
	return diff


func check_atlas(kind: String) -> void:
	var sheet: Image = Campaign.mob_sheet(kind).get_image()
	var seen := {}
	for i in 26:
		var frame := sheet.get_region(Rect2i((i % 13) * 176, (i / 13) * 176, 176, 176))
		var box := frame.get_used_rect()
		check(box.end.y <= 173 and box.end.y >= 136 and box.position.y > 0,
			"%s floor or hat at frame %d" % [kind, i])
		check(box.position.x > 0 and box.end.x < 176, "%s clipped at frame %d" % [kind, i])
		seen[hash(frame.get_data())] = true
	check(seen.size() == 26, kind + " has duplicate drawings")


func run() -> void:
	if DisplayServer.get_name() == "headless":
		push_error("creature_frames needs a rendering display")
		quit(1)
		return
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--shots="):
			shots = arg.trim_prefix("--shots=")
			DirAccess.make_dir_recursive_absolute(shots)
	main = Main.instantiate()
	main.save_path = "user://creature-frames-%d.json" % OS.get_process_id()
	root.add_child(main)
	main.set_process(false)
	main.loading.enabled = false
	root.focus_exited.disconnect(main._focus_exited)
	main.title_menu.open_gallery()
	var book = main.gallery
	book.set_process(false)
	await process_frame
	for stage in Campaign.FINAL_STAGE:
		book._select_stage(stage)
		var kinds: Array = Campaign.STAGES[stage].kinds
		for i in kinds.size():
			var id: String = kinds[i]
			check_atlas(id)
			book._select_entry(i + 1)
			await process_frame
			var show: bool = i == 3 or id == "guard" or (i == 0 and stage in [0, 4, 6, 9])
			var a := await sample(book, 0.18, id + "-idle" if show else "")
			var b := await sample(book, 1.03)
			var walk := await sample(book, 1.85)
			var ready := await sample(book, 4.19, id + "-ready" if show else "")
			var attack := await sample(book, 4.42, id + "-attack" if show else "")
			var hit := await sample(book, 4.64, id + "-hit" if show else "")
			var fall := await sample(book, 5.54, id + "-fall" if show else "")
			var idle := silhouette_change(a, b)
			var lunge := silhouette_change(ready, attack)
			check(a.get_used_rect().size.y > 100, id + " empty actor")
			check(idle > 20, id + " frozen idle")
			check(silhouette_change(a, walk) > 70, id + " frozen stride")
			check(lunge > 180, id + " missing lunge")
			check(silhouette_change(attack, hit) > 200, id + " missing recoil")
			check(silhouette_change(hit, fall) > 200, id + " missing fall")
			print(id, " idle / lunge changed samples ", idle, " / ", lunge)
		if stage == 0:
			book._set_zoomed(true)
			await sample(book, 2.1, "zoom")
			book._set_zoomed(false)
	book.closed.emit()
	seed(71039)
	for stage in [0, 4, 6, 9]:
		main._start_level(stage, true)
		main._process(4.0)
		var lead: Dictionary = main.game.attacking_enemy()
		main._process(main.game.seconds_left(lead) - 1.26)
		for i in 35:
			main._process(1.0 / 30.0)
		await RenderingServer.frame_post_draw
		save_picture("battle-%d" % stage)
		check(main.world.attack_visible(lead.id), "no warning at " + str(stage))
		main._return_to_title()
	main.queue_free()
	await process_frame
	print("Creature frames: 48 mobs, failures = ", failures)
	quit(1 if failures else 0)
