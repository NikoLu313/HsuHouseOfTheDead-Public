extends SceneTree

const MainScene := preload("res://scenes/main.tscn")
const Campaign := preload("res://scripts/campaign.gd")
const Creature := preload("res://scripts/station_creature.gd")
const Model := preload("res://scripts/level_game.gd")

var main
var game: Model
var failures := 0


func _initialize() -> void:
	run.call_deferred()


func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		if failures <= 12:
			push_error(message)


func check_anchor(actor: Creature, kind: String) -> void:
	var sprite := actor._figure
	var cell := sprite.frame
	var index := 1 if cell < 4 else 0
	if cell in range(12, 18):
		index = cell - 10
	var point: Vector2i = Creature.HEADS[kind][index]
	var expected := Vector3(point.x - 88, 172 - point.y, 0) * sprite.pixel_size
	if sprite.flip_h:
		expected.x *= -1.0
	check(actor.marker_position().is_equal_approx(expected), "%s wrong marker at frame %d" % [kind, cell])
	check(is_equal_approx(sprite.position.y, 84.0 * sprite.pixel_size), kind + " lifted off the lane")


func check_pose(kind: String) -> void:
	var actor := Creature.new()
	root.add_child(actor)
	actor.setup(kind, 7)
	actor.face_right(true)
	var right := actor.marker_position()
	actor.face_right(false)
	var left := actor.marker_position()
	check(is_equal_approx(right.x, -left.x) and is_equal_approx(right.y, left.y), kind + " mirrored anchor")
	actor.pose_lunge(1.251)
	actor.animate(0.16, false)
	check(not actor.is_attacking(), kind + " early warning")
	for seconds in [1.25, 0.261, 0.26, 0.01]:
		actor.pose_lunge(seconds)
		actor.animate(0.01, true)
		check(actor.is_attacking(), "%s attack at %.3f" % [kind, seconds])
		check_anchor(actor, kind)
		var frames := range(15, 18) if seconds <= 0.26 else range(12, 15)
		check(actor._figure.frame in frames, kind + " wrong attack frame")
	actor.strike(false)
	check(not actor.is_attacking() and actor._figure.frame == 18, kind + " hit did not interrupt")
	actor.pose_lunge()
	actor.animate(0.22, true)
	check(not actor.dying and actor._figure.frame in range(4, 12), kind + " failed to recover")
	actor.strike(true)
	check(actor.dying and actor.animate(0.57, false), kind + " disappeared too early")
	check(not actor.animate(0.02, false), kind + " did not finish falling")
	actor.free()


func check_frames(kind: String) -> void:
	var actor := Creature.new()
	root.add_child(actor)
	actor.setup(kind, 0)
	var sprite := actor._figure as Sprite3D
	check(sprite != null and sprite.material_override == null, kind + " should have no deformation shader")
	if not sprite:
		actor.free()
		return
	check(sprite.hframes == 13 and sprite.vframes == 2 and sprite.texture.get_size() == Vector2(2288, 352),
		"Wrong atlas or grid " + kind)
	var walker := Campaign.WALKING_BOSSES.has(kind)
	check(Creature.HEADS[kind].size() == 8, kind + " missing marker positions")
	var body_px := int(Campaign.MOBS.get(kind, {}).get("body_px", 156))
	check(is_equal_approx(sprite.pixel_size * body_px, 2.25 if walker else 2.0), kind + " scaled to silhouette")
	if walker:
		var art: Dictionary = Campaign.WALKING_BOSSES[kind]
		check(art.frames == 26 and sprite.texture.resource_path == "res://assets/actors/%s_walker.png" % art.boss_id,
			"Wrong walker art " + kind)
	var poses := {"待機": [0, 3], "逼近": [4, 11], "出手預兆": [12, 14], "撲擊": [15, 17],
			"受擊": [18, 20], "擊退": [21, 25]}
	for mode in 3:
		var seen := {}
		for right in [true, false]:
			actor.face_right(right)
			for tick in ceili(Creature.PREVIEW_END * 30):
				var state := actor.preview_at(tick / 30.0, mode)
				var bounds: Array = poses[state]
				check(sprite.frame >= bounds[0] and sprite.frame <= bounds[1], "pose mismatch " + state)
				check(sprite.flip_h == (right != (kind != "porter")) and sprite.scale == Vector3.ONE and sprite.rotation == Vector3.ZERO,
					"flipped or stretched")
				check_anchor(actor, kind)
				seen[sprite.frame] = true
			check(seen.size() == 26, kind + " is skipping frames")
			seen.clear()
			if kind in ["semaphore_walker", "midnight_walker"]:
				actor.preview_at(0.0, mode)
				actor.pose_lunge(0.05)
				check_anchor(actor, kind)
	actor.free()


func warnings(expected_id: int) -> void:
	for enemy in game.enemies:
		var tag: String = game.encounter_name() + " " + enemy.kind
		var expected: bool = enemy.id == expected_id
		check(main.world.attack_visible(enemy.id) == expected, tag + " wrong attacker")
		if enemy.slot >= 0:
			var plate: Control = main.plates[enemy.id]
			check((plate.theme_type_variation == &"WarningPlate") == expected, tag + " wrong plate")
			var bar: Polygon2D = plate.get_node("Countdown")
			check(bar.visible == expected, tag + " wrong countdown")
			if expected:
				var remaining := game.seconds_left(enemy) / (Creature.HORDE_RUSH if game.horde else Creature.WINDUP_SECONDS)
				check(absf(bar.scale.x - remaining * (plate.size.x - 8.0)) <= 1.0, tag + " countdown drift")
				var head: Vector2 = main.world.camera.unproject_position(main.world.marker_position(enemy.id))
				var tip: Vector2 = plate.position + plate.get_node("Pointer").position + Vector2.DOWN * 6.0
				check(absf(head.x - tip.x) <= 2.0 and absf(head.y - tip.y - 10.0) <= 2.0,
					tag + " warning pointer missed the attacker")


func check_stage(stage: int) -> void:
	main._set_motion(stage % 3)
	main._start_level(stage, true)
	main._process(4.0)
	var tag := game.encounter_name()
	var first := game.attacking_enemy()
	main._process(game.seconds_left(first) - 1.26)
	warnings(-1)
	main._process(0.04)
	warnings(first.id)

	# 在原來的怪已經預警後，改用另一張牌的首鍵鎖定。原目標更近，但不能再預告或扣血。
	var locked: Dictionary = {}
	for enemy in game.enemies:
		if enemy.slot >= 0 and enemy.id != first.id:
			locked = enemy
			break
	if locked.is_empty() or not game.press(locked.first_key):
		check(false, tag + " could not lock a different target")
		return
	main._process(0.0)
	check(game.attacking_enemy().id == locked.id, tag + " wrong lock")
	warnings(-1)
	main._process(game.seconds_left(locked) - 0.20)
	warnings(locked.id)
	var actor: Creature = main.world._actors[locked.id]
	var marker := actor.marker_position()
	var frame: int = actor._figure.frame
	game.pause()
	main._process(2.0)
	check(is_equal_approx(game.seconds_left(locked), 0.20), tag + " paused countdown")
	check(actor._figure.frame == frame and actor.marker_position() == marker, tag + " moved during pause")
	game.resume()
	main._process(0.19)
	check(game.hp == 3, tag + " premature hit")
	warnings(locked.id)
	main._process(0.02)
	check(game.hp == 2 and game.target_id == locked.id and game.typed.size() == 1, tag + " hit timing or lost lock")
	warnings(-1)
	game.pause()
	main._retry_checkpoint()
	check(game.hp == 3 and main.world._actors.is_empty() and main.plates.is_empty(), tag + " stale retry")


func check_flat_actors() -> void:
	# 以同一個近身落點檢查實際圖集。在張嘴、彎腰或抬腿時，扁型角色不可被補高。
	var world = main.world
	var view := root.get_visible_rect().size
	var camera: Camera3D = world.camera
	var depth: float = world._depth_at_art_y(1.0)
	var occupied: Array[Rect2] = []
	for kind in ["flip_board", "rack_imp", "geta_boat", "lantern_fish"]:
		var actor := Creature.new()
		world.add_child(actor)
		actor.setup(kind, 1)
		actor.transform = world._floor_pose(0.5, depth)
		actor.face_right(true)
		var sprite := actor._figure
		var atlas := sprite.texture.get_image()
		for i in 18:
			sprite.frame = i
			var cell := atlas.get_region(Rect2i(sprite.frame_coords * 176, Vector2i(176, 176)))
			var bounds := cell.get_used_rect()
			var lo := Vector3(bounds.position.x - 88, 88 - bounds.position.y, 0) * sprite.pixel_size
			var hi := Vector3(bounds.end.x - 88, 88 - bounds.position.y, 0) * sprite.pixel_size
			var left := camera.unproject_position(sprite.to_global(lo))
			var right := camera.unproject_position(sprite.to_global(hi))
			check(right.x - left.x < 0.42 * view.x, "%s frame %d too wide" % [kind, i])
			if kind in ["flip_board", "geta_boat"]:
				check(view.y - left.y < 0.42 * view.y, "%s frame %d too tall" % [kind, i])
			var pin := camera.unproject_position(actor.to_global(actor.marker_position()))
			var plate: Vector2 = main._free_plate_position(pin, Vector2(60, 36), view, occupied)
			var gap := pin.y - (plate.y + 36.0 + 6.0)
			check(gap >= 8.0 and gap <= 12.0, "%s incorrect pointer clearance" % kind)
		actor.free()


func check_horde() -> void:
	# 屍潮以各怪獨立的秒數判傷，後排雖然靠近也不能預告。
	main._set_motion(2)
	main._start_horde(Model.PLATFORM_STAGE)
	main._process(4.0)
	var front := game.attacking_enemy()
	check(game.enemies.size() > main.plates.size(), "Missing horde reserves")
	main._process(game.seconds_left(front) - 2.30)
	warnings(-1)
	main._process(0.10)
	warnings(front.id)
	check(main.world.rush_visible(front.id), "Missing orange approach")
	main._process(0.75)
	warnings(front.id)
	check(not main.world.rush_visible(front.id), "Missing red windup")
	main._process(1.35)
	warnings(front.id)
	check(game.hp == 5, "Premature horde hit")
	main._process(0.11)
	check(game.hp == 4 and not main.world.attack_visible(front.id), "Stale horde attack")


func check_roster(stage: int) -> void:
	var model := Model.new()
	var place: Dictionary = Campaign.STAGES[stage]
	var last := []
	for trial in 6:
		var wave := model._wave_cast(place)
		check(wave.size() == 10, "Wrong cast size " + place.id)
		for i in 4:
			check(wave.slice(0, 4).count(place.kinds[i]) == 1, "Missing kind " + place.id)
			check(wave[i + 4] == wave[(i + 1) % 4], "Did not change sides " + place.id)
		for i in range(1, 10):
			check(wave[i] != wave[i - 1], "Adjacent duplicate " + place.id)
		check(wave[8] not in last and wave[9] not in last, "Repeating tail pair " + place.id)
		last = wave.slice(8)


func run() -> void:
	# 角色與命中特效不應消耗出題或選角使用的全域亂數。
	seed(71039)
	var expected := randi()
	seed(71039)
	check(Campaign.MOBS.size() == 48, "Unexpected roster")
	var seen := {}
	for stage in Campaign.FINAL_STAGE:
		var kinds: Array = Campaign.STAGES[stage].kinds
		check(kinds.size() == 4, "Wrong roster size at " + str(stage))
		for kind: String in kinds:
			check(Campaign.MOBS.has(kind) and not seen.has(kind), "Missing or reused monster " + kind)
			seen[kind] = true
	for kind: String in Campaign.MOBS:
		check_frames(kind)
		check_pose(kind)
	check(Campaign.WALKING_BOSSES.size() == 15, "Missing boss variants")
	for kind: String in Campaign.WALKING_BOSSES:
		check_frames(kind)
		check_pose(kind)
	check(randi() == expected, "Creature animation consumed global RNG")
	main = MainScene.instantiate()
	main.save_path = "user://verify-creatures-%d-%d.json" % [OS.get_process_id(), Time.get_ticks_usec()]
	main.horde_speed_path = main.save_path + ".speed"
	root.add_child(main)
	main.set_process(false)
	main.loading.enabled = false
	game = main.game
	check_flat_actors()
	for stage in Campaign.FINAL_STAGE:
		check_roster(stage)
		check_stage(stage)
	check_horde()
	check(not FileAccess.file_exists(main.save_path), "Practice wrote a checkpoint")
	await create_timer(1.1).timeout
	main.queue_free()
	await process_frame
	print("Creature motion: 48 mobs, 15 boss variants, 12 stages and horde, failures = ", failures)
	quit(1 if failures else 0)
