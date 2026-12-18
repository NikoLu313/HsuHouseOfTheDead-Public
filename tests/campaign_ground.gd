extends SceneTree

const Main := preload("res://scenes/main.tscn")
const Campaign := preload("res://scripts/campaign.gd")
const STEP := 1.0 / 30.0


func _initialize() -> void:
	run.call_deferred()


func check_station(place: Dictionary, ids: Array, rear: Dictionary, revealed: Dictionary, advanced: Dictionary) -> bool:
	# Compare one projected body unit rather than the varying poses of individual sprites.
	if not rear.has_all(ids) or not revealed.has_all(ids) or advanced.size() < 2:
		push_error("%s: missing station arrivals, cards or sustained approaches" % place.id)
		return false
	for id in ids:
		var before: Vector3 = rear[id]
		var card: Vector3 = revealed[id]
		if before.z < 0.08 or before.z > 0.145 or before.distance_to(card) > 0.018:
			push_error("%s #%d: bad rear scale or jump at promotion: %s -> %s" % [place.id, id, before, card])
			return false
		if advanced.has(id):
			var walk: Vector3 = advanced[id]
			print("%s #%d (art x, foot y, unit height): " % [place.id, id], before, " -> ", card, " -> ", walk)
			if walk.y <= card.y + 0.04 or walk.z <= card.z * 1.15:
				push_error("%s #%d: no visible growth by mid-approach" % [place.id, id])
				return false
	return true


func check_station_edge(world) -> bool:
	# 1-2 種子 325，鎖第四隻後第 13.8 秒，爐火司機第 8 格的袖口曾超出左側。
	var actor := preload("res://scripts/station_creature.gd").new()
	world.add_child(actor)
	actor.setup("stoker", 1)
	var figure := actor._figure
	var cam: Camera3D = world.camera
	var width := cam.get_viewport().get_visible_rect().size.x
	var atlas := figure.texture.get_image()
	var margin := INF
	var depth := 8.33
	var scale: float = world._ground_scale(depth)
	for side in [-1, 1]:
		var u: float = world._campaign_lane(0.5 + side * 0.33, depth)
		actor.transform = Transform3D(Basis.from_scale(Vector3.ONE * scale), world._floor_point(u, depth))
		actor.face_right(side < 0)
		for y in 176:
			for x in 176:
				if atlas.get_pixel(8 * 176 + x, y).a < 0.5:
					continue
				var edge := Vector3(side * (88 - x), 88 - y, 0) * figure.pixel_size
				var px := cam.unproject_position(figure.to_global(edge))
				margin = minf(margin, px.x if side < 0 else width - px.x)
				break
	actor.free()
	print("Station middle approach sleeve margin (px): ", margin)
	if not is_finite(margin) or margin <= 0:
		push_error("Station stoker clipped while approaching")
		return false
	return true


func check_wharf(world, spawned: Dictionary, revealed: Dictionary, advanced: Dictionary) -> bool:
	# In the plaza artwork the quay runs across the entire frame at 55% height.
	# Detect a return to the narrow pier even if actors still obey its old boundary.
	for column in 33:
		var edge: float = world._ground_edge_y(column / 32.0)
		if edge < 0.55 or edge > 0.59:
			push_error("Wharf: edge %.3f outside plaza at column %d/32" % [edge, column])
			return false
	for side in [-1, 1]:
		if not (spawned.has(side) and revealed.has(side) and advanced.has(side)):
			push_error("Wharf: missing arrival, visible card or approach on side %d" % side)
			return false
		var start: Vector3 = spawned[side]
		var card: Vector3 = revealed[side]
		var walk: Vector3 = advanced[side]
		print("Wharf side %d (art x, foot y, unit height): " % side, start, " -> ", card, " -> ", walk)
		if (start.x - 0.5) * side < 0.28 or (start.x - walk.x) * side < 0.02:
			push_error("Wharf: expected an inward approach from side %d" % side)
			return false
		if start.y > 0.70 or card.y > 0.70 or card.z < 0.07 or card.z > 0.13:
			push_error("Wharf: incorrect rear depth or projected scale on side %d" % side)
			return false
		if walk.y <= card.y + 0.01 or walk.z <= card.z * 1.05:
			push_error("Wharf: lit attacker stopped advancing or growing on side %d" % side)
			return false
	return true


func check_paper(place: Dictionary, rear: Dictionary, revealed: Dictionary, advanced: Dictionary) -> bool:
	# 三張畫各自取樣地線。記錄亮牌前後的同一隻怪，浮空怪亦以地面投影為準。
	if place.ground_edge.size() < 9 or not rear.has_all(range(1, 11)) or not revealed.has_all(range(1, 11)):
		push_error("%s: missing ground samples or promotion frames" % place.id)
		return false
	for id in range(1, 11):
		var before: Vector3 = rear[id]
		var card: Vector3 = revealed[id]
		if before.distance_to(card) > 0.018 or card.z < 0.07 or card.z > 0.13:
			push_error("%s #%d: wrong rear size or jump on promotion: %s -> %s" % [place.id, id, before, card])
			return false
		if id <= 4:
			if not advanced.has(id):
				push_error("%s #%d: missing first-wave approach" % [place.id, id])
				return false
			var walk: Vector3 = advanced[id]
			print("%s #%d (art x, foot y, unit height): " % [place.id, id], before, " -> ", card, " -> ", walk)
			if walk.y <= card.y + 0.01 or walk.z <= card.z * 1.05:
				push_error("%s #%d: no visible approach" % [place.id, id])
				return false
	return true


func check_projection(world) -> bool:
	var cam: Camera3D = world.camera
	var view := cam.get_viewport().get_visible_rect().size
	var expected := {54: 0.16, 60: 0.20, 74: 0.325, 88: 0.45, 94: 0.535, 100: 0.62}
	for percent: int in expected:
		var depth: float = world._depth_at_art_y(percent / 100.0)
		var pose: Transform3D = world._floor_pose(0.5, depth)
		var foot := cam.unproject_position(pose.origin)
		var head := cam.unproject_position(pose * (2.0 * Vector3.UP))
		var height := (foot.y - head.y) / view.y
		if absf(height - float(expected[percent])) > 0.001:
			push_error("Body height %.3f at ground %d%%" % [height, percent])
			return false
	return true


func run() -> void:
	var main = Main.instantiate()
	root.add_child(main)
	main.set_process(false)
	var failed := not check_projection(main.world)
	for stage in Campaign.FINAL_STAGE:
		seed(317 + stage)
		main._start_level(stage, true)
		var game = main.game
		var place: Dictionary = Campaign.STAGES[stage]
		var station: bool = place.world == 0
		var paper: bool = place.world == 3
		var seen := {}
		var lit := {}
		var spawned := {}
		var revealed := {}
		var advanced := {}
		var max_above_px := 0.0
		var next_clear: float = game.spawn_times.back() + 0.5
		for frame in 1500:
			main._process(STEP)
			if game.state == "boss":
				break
			if game.state != "combat":
				continue
			var cam: Camera3D = main.world.camera
			var view := cam.get_viewport().get_visible_rect().size
			if place.id == "last-train" and seen.is_empty() and not game.enemies.is_empty():
				if not check_station_edge(main.world):
					failed = true
			for enemy in game.enemies:
				var actor: Node3D = main.world._actors[enemy.id]
				var foot := cam.unproject_position(actor.global_position)
				var u: float = 0.5 + (foot.x - view.x * 0.5) / (view.y * main.world.ART_ASPECT)
				var ground_y: float = main.world._ground_edge_y(u)
				max_above_px = maxf(max_above_px, (ground_y - foot.y / view.y) * 720.0)
				# Compare the last unlit frame with the first lit one, including refills.
				if station or paper or (place.id == "wharf" and enemy.id <= 2):
					var head := cam.unproject_position(actor.to_global(Vector3.UP))
					var sample := Vector3(u, foot.y / view.y, (foot.y - head.y) / view.y)
					var key: int = enemy.id if station or paper else enemy.side
					if enemy.slot < 0:
						if station or paper or not seen.has(enemy.id):
							spawned[key] = sample
					elif not lit.has(enemy.id):
						var shadow := actor.get_node_or_null("ContactShadow") as MeshInstance3D
						if paper and (shadow == null or not shadow.is_visible_in_tree()):
							push_error("%s: missing contact shadow for %s" % [place.id, enemy.kind])
							failed = true
						if main.plates.has(enemy.id) and main.plates[enemy.id].is_visible_in_tree():
							revealed[key] = sample
					elif enemy.progress >= (0.40 if station else 0.25) and not advanced.has(key):
						advanced[key] = sample
				seen[enemy.id] = true
				if enemy.slot >= 0:
					lit[enemy.id] = true
			if game.combat_time >= next_clear:
				if place.id == "wharf" and game.stage_kills == 0 and "--capture-ground" in OS.get_cmdline_user_args():
					await RenderingServer.frame_post_draw
					var path := OS.get_temp_dir().path_join("hsu-wharf-campaign-%s.png" % ProjectSettings.get_setting("application/config/version"))
					if root.get_texture().get_image().save_png(path) != OK:
						push_error("Could not save wharf frame")
						failed = true
				var target: Dictionary = game.suggested_target()
				if target.is_empty():
					push_error("No target to clear in " + place.id)
					failed = true
					break
				for character in target.word.length():
					for key in game.keys_for_enemy(target):
						game.press(key)
				next_clear += 0.7
		print("%s: %d seen, %d lit, max above ground %.2f px at 720p" % [place.id, seen.size(), lit.size(), max_above_px])
		if station and not check_station(place, seen.keys(), spawned, revealed, advanced):
			failed = true
		if paper and not check_paper(place, spawned, revealed, advanced):
			failed = true
		if place.id == "wharf" and not check_wharf(main.world, spawned, revealed, advanced):
			failed = true
		if seen.size() != game.WAVE_SIZE or lit.size() != game.WAVE_SIZE or max_above_px > 0.5 or game.state != "boss" or game.hp != 3:
			push_error("Campaign ground check failed for " + place.id)
			failed = true
	await create_timer(1.1).timeout
	main.queue_free()
	await process_frame
	quit(1 if failed else 0)
