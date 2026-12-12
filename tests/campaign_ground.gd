extends SceneTree

const Main := preload("res://scenes/main.tscn")
const Campaign := preload("res://scripts/campaign.gd")
const STEP := 1.0 / 30.0


func _initialize() -> void:
	run.call_deferred()


func run() -> void:
	var main = Main.instantiate()
	root.add_child(main)
	main.set_process(false)
	var failed := false
	for stage in Campaign.FINAL_STAGE:
		seed(317 + stage)
		main._start_level(stage, true)
		var game = main.game
		var place: Dictionary = Campaign.STAGES[stage]
		var seen := {}
		var lit := {}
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
			for enemy in game.enemies:
				var actor: Node3D = main.world._actors[enemy.id]
				var foot := cam.unproject_position(actor.global_position)
				var u: float = 0.5 + (foot.x - view.x * 0.5) / (view.y * main.world.ART_ASPECT)
				var ground_y: float = main.world._ground_edge_y(u)
				max_above_px = maxf(max_above_px, (ground_y - foot.y / view.y) * 720.0)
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
		if seen.size() != game.WAVE_SIZE or lit.size() != game.WAVE_SIZE or max_above_px > 0.5 or game.state != "boss" or game.hp != 3:
			push_error("Campaign ground check failed for " + place.id)
			failed = true
	await create_timer(1.1).timeout
	main.queue_free()
	await process_frame
	quit(1 if failed else 0)
