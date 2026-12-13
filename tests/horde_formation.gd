extends SceneTree

const Main := preload("res://scenes/main.tscn")
const Game := preload("res://scripts/level_game.gd")
var failures := 0
var main


func _initialize() -> void:
	run.call_deferred()


func check(ok: bool, message: String) -> void:
	if not ok:
		if failures < 8:
			push_error(message)
		failures += 1


func inspect(stage: int) -> void:
	var world = main.world
	var front: Array[float] = []
	var first_keys := {}
	var waiting: Array[Vector3] = []
	var heights_by_depth: Array[Vector2] = []
	var place: Dictionary = Game.Campaign.STAGES[stage]
	var edge: Array = place.ground_edge
	var viewport_size := Vector2(world.camera.get_viewport().get_visible_rect().size)
	for enemy in main.game.enemies:
		var actor = world._actors[enemy.id]
		var pos: Vector3 = actor.position
		var foot := Vector2(world.camera.unproject_position(pos))
		# Compare the same length of sprite in the actual camera, independent of gait or species.
		var apparent_height: float = foot.y - world.camera.unproject_position(actor.to_global(Vector3.UP)).y
		heights_by_depth.append(Vector2(world.CAMERA_HOME.z - pos.z, apparent_height))
		# Screen Y and horizontal crop must match the reference artwork in the shader.
		var v := foot.y / viewport_size.y
		var u: float = 0.5 + (foot.x - viewport_size.x * 0.5) / (viewport_size.y * world.ART_ASPECT)
		var sample := clampf(u, 0.0, 1.0) * (edge.size() - 1)
		var left := mini(floori(sample), edge.size() - 2)
		var boundary := lerpf(edge[left], edge[left + 1], sample - left)
		check(v >= boundary - 0.003, "%s: %s feet above painted ground at (%.3f, %.3f), edge %.3f" % [place.id, enemy.kind, u, v, boundary])
		if place.id == "gate":
			var stone_road := 0.72 if u < 0.14 or u > 0.86 else 0.64
			check(v >= stone_road, "Gate: feet over fence or castle wall")
		elif place.id == "wharf":
			check(v >= 0.55 and boundary <= 0.59, "Wharf: feet or boundary outside the paved plaza")
		if enemy.slot < 0:
			check(v <= maxf(0.43, boundary) + 0.115, "%s: waiting mob left rear ground" % place.id)
			if place.world == 0:
				var height := apparent_height / viewport_size.y
				check(height >= 0.08 and height <= 0.145, "%s: rear unit height %.3f outside station range" % [place.id, height])
			for other in waiting:
				check(pos.distance_to(other) > 0.1, "Waiting enemies share a position")
			waiting.append(pos)
		else:
			front.append(foot.x / viewport_size.x)
			for key in enemy.first_keys:
				check(not first_keys.has(key), "%s: duplicate first key %s" % [place.id, key])
				check(main.game.nearest_enemy(key).get("id") == enemy.id, "%s: unreachable card %s" % [place.id, enemy.word])
				first_keys[key] = true
			check(main.plates[enemy.id].visible, "Promoted enemy has no visible plate")
			var plate: Rect2 = main.plates[enemy.id].get_rect()
			for other in main.game.enemies:
				if other.slot >= 0 and other.id != enemy.id:
					check(not plate.intersects(main.plates[other.id].get_rect()), "Two word plates overlap")
					check(not plate.intersects(world.face_rect(other.id, 0.0)), "Plate covers another target's face")
	front.sort()
	heights_by_depth.sort()
	for i in range(1, heights_by_depth.size()):
		var near := heights_by_depth[i - 1]
		var far := heights_by_depth[i]
		check(near.y + 0.1 >= far.y, "%s: more distant mob appears larger" % place.id)
		if far.x - near.x < 0.04:
			check(absf(near.y - far.y) < far.y * 0.02, "%s: inconsistent size at matching depths" % place.id)
	check(front.size() >= 3 and front.size() <= 4 and waiting.size() >= 8, "Expected an occupied front and a crowd")
	for i in range(1, front.size()):
		check(front[i] - front[i - 1] > 0.10, "Approaching enemies crossed in stage %d" % stage)


func tick(seconds: float) -> void:
	for frame in roundi(seconds * 60.0):
		main._process(1.0 / 60.0)


func check_approach(stage: int) -> void:
	# Track both flanks from the last unlit frame through promotion into the approach.
	var place: Dictionary = Game.Campaign.STAGES[stage]
	seed(320)
	main.game.remembered_horde_rate = 1.8
	main._start_horde(stage)
	var cam: Camera3D = main.world.camera
	var view := cam.get_viewport().get_visible_rect().size
	var rear := {}
	var revealed := {}
	var advanced := {}
	for frame in 420:
		main._process(1.0 / 60.0)
		if main.game.hp < 3:
			break
		for enemy in main.game.enemies:
			if enemy.id > 2 or advanced.has(enemy.side):
				continue
			var actor: Node3D = main.world._actors[enemy.id]
			var foot := cam.unproject_position(actor.global_position)
			var head := cam.unproject_position(actor.to_global(Vector3.UP))
			var sample := Vector3(foot.x / view.x, foot.y / view.y, (foot.y - head.y) / view.y)
			if enemy.slot < 0:
				rear[enemy.side] = sample
			elif not revealed.has(enemy.side):
				check(main.plates.has(enemy.id) and main.plates[enemy.id].is_visible_in_tree(), "%s: card hidden on promotion" % place.id)
				revealed[enemy.side] = sample
			elif enemy.progress >= 0.45:
				advanced[enemy.side] = sample
		if advanced.size() == 2:
			break
	for side in [-1, 1]:
		if not (rear.has(side) and revealed.has(side) and advanced.has(side)):
			check(false, "%s: missing flank approach on side %d" % [place.id, side])
			continue
		var before: Vector3 = rear[side]
		var card: Vector3 = revealed[side]
		var walk: Vector3 = advanced[side]
		print("%s horde side %d (screen x, foot y, unit height): " % [place.id, side], before, " -> ", card, " -> ", walk)
		check(before.distance_to(card) < 0.01, "%s: sudden position or scale jump on promotion" % place.id)
		if place.id == "wharf":
			check(card.y >= 0.55 and card.y <= 0.70 and card.z >= 0.07 and card.z <= 0.13, "Wharf: wrong rear depth or scale")
			check((card.x - 0.5) * side > 0.25 and (card.x - walk.x) * side > 0.02, "Wharf: no inward diagonal from flank")
		elif place.world == 3:
			var u: float = 0.5 + (card.x - 0.5) * view.x / (view.y * main.world.ART_ASPECT)
			var edge: float = main.world._ground_edge_y(u)
			check(card.y >= edge - 0.003 and card.y <= edge + 0.115, "%s: first card off rear ground" % place.id)
			check(card.z >= 0.07 and card.z <= 0.13, "%s: wrong first-card scale" % place.id)
			check((card.x - 0.5) * side > 0.25 and (card.x - walk.x) * side > 0.02, "%s: no inward approach" % place.id)
		else:
			check(card.z >= 0.08 and card.z <= 0.145, "%s: wrong first-card scale" % place.id)
		check(walk.y > card.y + 0.04 and walk.z > card.z * 1.10, "%s: lit attacker did not grow with depth" % place.id)


func check_crossing() -> void:
	var horde := Game.EndlessHorde.new(1)
	var arriving := {"berth": 3, "side": -1, "entry_time": -8.0, "id": 3, "kind": "hound"}
	var crossing := {"id": 1, "slot": 0, "progress": 0.0, "route_from": 0.54, "route_to": 0.31, "seconds_left": 7.0}
	var sites := [0.10, 0.30, 0.54, 0.84]
	check(horde.choose_landing(arriving, sites, [], 0.0) == 0.54, "Empty route rejected")
	check(horde.choose_landing(arriving, sites, [crossing], 0.0) < 0, "Allowed crossing with separated endpoints")


func check_refills() -> void:
	var full := 0
	var samples := 0
	var longest_gap := 0.0
	for stage in Game.Campaign.FINAL_STAGE:
		var game := Game.new()
		seed(317 + stage)
		game.start_horde(stage)
		var used := {}
		var gap := 0.0
		for frame in 900:
			game.advance(0.1)
			if frame % 3 == 0 and not game.suggested_target().is_empty():
				game.press(game.keys()[game.typed.size()])
			if game.enemies.size() < 10:
				continue
			var cards := 0
			for enemy in game.enemies:
				if enemy.slot >= 0:
					used[enemy.route_to] = true
					cards += 1
			samples += 1
			if cards == 4:
				full += 1
				gap = 0.0
			else:
				gap += 0.1
				longest_gap = maxf(longest_gap, gap)
		check(game.state == "combat" and game.kills > 35, "Refill trial stopped typing early")
		check(used.size() > 4, "Stage %d kept the same four destinations" % stage)
	var fraction := float(full) / maxi(samples, 1)
	print("Crowded play: four visible %.1f%%, longest vacancy %.1f s" % [fraction * 100.0, longest_gap])
	check(fraction >= 0.95 and longest_gap <= 4.0, "Frequent or prolonged empty slots with a waiting crowd")


func run() -> void:
	check_crossing()
	check_refills()
	main = Main.instantiate()
	main.horde_speed_path = "user://verify-formation-%d.json" % OS.get_process_id()
	root.add_child(main)
	main.set_process(false)
	main.practice = true
	if "--horde-gate" in OS.get_cmdline_user_args() or "--horde-gate-fixed" in OS.get_cmdline_user_args():
		check(main.game.horde != null and main.game.stage_index == Game.Campaign.stage_for_id("gate"), "Gate practice entry failed")
	if "--horde-wharf" in OS.get_cmdline_user_args():
		check(main.game.horde != null and main.game.stage_index == Game.Campaign.stage_for_id("wharf"), "Wharf practice entry failed")
	for stage in Game.Campaign.FINAL_STAGE:
		seed(314 + stage)
		main.world.reset()
		main.game.start_horde(stage)
		var gate := stage == Game.Campaign.stage_for_id("gate")
		var capture := "--capture-formation" in OS.get_cmdline_user_args()
		tick(1.6)
		var early_pins := {}
		for enemy in main.game.enemies:
			if enemy.slot >= 0:
				early_pins[enemy.id] = main.world.camera.unproject_position(main.world._actors[enemy.id].position)
		if gate and capture:
			await RenderingServer.frame_post_draw
			var early_path := OS.get_temp_dir().path_join("hsu-gate-flank-early.png")
			check(root.get_texture().get_image().save_png(early_path) == OK, "Early capture failed")
		tick(2.7)
		var diagonal := 0
		for id in early_pins:
			var foot: Vector2 = main.world.camera.unproject_position(main.world._actors[id].position)
			var shift: Vector2 = foot - early_pins[id]
			# Compare the angle of travel: a slow typist sees the same diagonal over a longer time.
			if absf(shift.x) >= 4.0 and absf(shift.x) > absf(shift.y) * 0.14:
				diagonal += 1
		check(diagonal >= 2, "Fewer than two visible diagonal approaches in stage %d" % stage)
		inspect(stage)
		if capture:
			await RenderingServer.frame_post_draw
			var path := OS.get_temp_dir().path_join("hsu-%s-%s.png" % [Game.Campaign.STAGES[stage].id, ProjectSettings.get_setting("application/config/version")])
			check(root.get_texture().get_image().save_png(path) == OK, "Capture failed")
		# Clear all four original cards in quick succession and inspect their replacements.
		var front := {}
		for enemy in main.game.enemies:
			if enemy.slot >= 0:
				front[enemy.id] = main.game.keys_for_enemy(enemy)
		for keys: Array in front.values():
			for key in keys:
				main.game.press(key)
		tick(2.1)
		inspect(stage)
		# Fill the ordinary queue, then send six reinforcements through the burst scheduler.
		var g: Game = main.game
		while g.enemies.size() < g.horde.NORMAL_LIMIT:
			g._spawn_enemy()
		g.horde.burst_left = g.horde.BURST_SIZE
		g.horde.next_spawn = g.combat_time
		tick(1.9)
		check(g.enemies.size() == g.horde.QUEUE_LIMIT, "Burst did not fill all 30 positions")
		inspect(stage)
	for stage in Game.Campaign.FINAL_STAGE:
		var place: Dictionary = Game.Campaign.STAGES[stage]
		if place.world == 0 or place.id == "wharf" or place.world == 3:
			check_approach(stage)
	await create_timer(1.1).timeout
	main.queue_free()
	await process_frame
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://verify-formation-%d.json" % OS.get_process_id()))
	print("Horde formation, ", Game.Campaign.FINAL_STAGE, " stages before and after replacement: ", failures, " failures")
	quit(1 if failures else 0)
