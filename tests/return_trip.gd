extends SceneTree

const Main := preload("res://scenes/main.tscn")
const Save := preload("res://scripts/campaign_save.gd")
const Campaign := preload("res://scripts/campaign.gd")
var scratch := "user://return-trip-%d-%d" % [OS.get_process_id(), Time.get_ticks_usec()]
var failures := 0
var main


func _initialize() -> void:
	run.call_deferred()


func check(ok: bool, what: String) -> void:
	if not ok:
		failures += 1
		push_error(what)


func tap(code: Key) -> void:
	for down in [true, false]:
		var event := InputEventKey.new()
		event.pressed = down
		event.keycode = code
		root.push_input(event, true)


func win() -> void:
	var g = main.game
	for i in 1000:
		if g.state != "boss":
			break
		if g.boss_phase == "word":
			for key in g.keys():
				main._process(0.08)
				check(g.press(key), "Rejected last sentence")
		else:
			main._process(g.boss_phase_left + 0.01)
	check(g.state == "victory", "Did not finish final battle")


func open_game() -> void:
	main = Main.instantiate()
	main.save_path = scratch + "-save.json"
	main.history_path = scratch + "-horde.json"
	main.campaign_history_path = scratch + "-story.json"
	main.horde_speed_path = scratch + "-speed.json"
	root.add_child(main)
	main.set_process(false)
	main.loading.enabled = false


func gallery_replay(sentence: String) -> void:
	var saved := FileAccess.get_sha256(main.save_path)
	var reports := FileAccess.get_sha256(main.campaign_history_path)
	main.title_menu.open_gallery()
	var book: Control = main.gallery
	var replay: Button = book.get_node("%EndingReplay")
	check(not replay.disabled, "Gallery still locked after victory")
	tap(KEY_PAGEDOWN)
	tap(KEY_RIGHT)
	var page := Vector2i(main.gallery.stage, main.gallery.entry)
	tap(KEY_SPACE)
	tap(KEY_R)
	check(not main.ending.playing, "Gallery zoom started a replay")
	tap(KEY_ESCAPE)
	for skip in [true, false]:
		if skip:
			tap(KEY_R)
		else:
			replay.pressed.emit()
		check(main.ending.playing and not book.is_visible_in_tree(), "Gallery replay failed")
		check(main.ending._ticket.sentence == sentence, "Replay used a different route")
		if skip:
			tap(KEY_ESCAPE)
		else:
			main._process(15.0)
		check(not main.ending.visible and book.is_visible_in_tree() and main.game.state == "ready", "Gallery did not resume")
		check(Vector2i(main.gallery.stage, main.gallery.entry) == page, "Gallery lost its page")
		check(not main.get_node("%Overlay").visible and not main.ending._score.playing, "Leaked victory overlay or audio")
		check(FileAccess.get_sha256(main.save_path) == saved and FileAccess.get_sha256(main.campaign_history_path) == reports,
			"Gallery replay changed save or history")
	tap(KEY_ESCAPE)


func run() -> void:
	open_game()
	var trip = main.ending
	var resumed := {"stage": Campaign.STAGES[Campaign.FINAL_STAGE].id, "encounter": "boss",
		"score": 25000, "kills": 132, "form": 2, "boss_id": "final_press", "version": 1}
	# 預覽回首頁，保留進度。
	main._save_point(resumed)
	var digest := FileAccess.get_sha256(main.save_path)
	main.title_menu.hide()
	trip.play("票面最後兩個字是回程", 1)
	tap(KEY_ESCAPE)
	check(main.title_menu.visible and not trip.visible and main.game.state == "ready", "Preview did not return home")
	check(FileAccess.get_sha256(main.save_path) == digest and main.campaign_history.entries.is_empty(), "Preview wrote data")
	main._start_boss_challenge(Campaign.FINAL_STAGE, 2)
	win()
	main._return_to_title()
	main.title_menu.open_gallery()
	tap(KEY_R)
	main.gallery.ending_requested.emit()
	check(main.gallery.get_node("%EndingReplay").disabled and not trip.playing, "Practice unlocked replay")
	tap(KEY_ESCAPE)
	var last_line := ""
	for attempt in 3:
		resumed.story_route = ["surname", "shadow", "surname"][attempt]
		main.saved_point = resumed
		main._continue_from_title()
		win()
		check(trip.playing and not main.get_node("%Overlay").visible, "Missing film or overlay covering film")
		check(trip._ticket.sentence == main.game.passage[-1][0], "Wrong ending for the chosen story")
		last_line = main.game.passage[-1][0]
		check(Save.read(main.save_path).is_empty() and main.saved_point.is_empty(), "Victory kept checkpoint")
		check(main.campaign_history.entries.size() == attempt + 1 and main.history.entries.is_empty(), "Missing or duplicate run")
		var row: Dictionary = main.campaign_history.entries[0]
		check(row.reason == "victory" and row.boss_lines == 4 and row.kills == 1 and row.start_form == 2,
			"Wrong victory snapshot on continued run")
		check(row.boss_chars > 0 and row.mob_chars == 0 and row.active_seconds > 0, "Missing boss keys")
		var data := FileAccess.get_sha256(main.campaign_history_path)
		if attempt == 0:
			main._process(2.5)
			check(trip._slot.visible and not trip._ticket.stamped, "Ticket feed timing")
			main._process(0.35)
			check(trip._ticket.stamped, "Ticket was not stamped")
			main._process(4.0)
			check(not trip._slot.visible and trip.playing, "Train shot failed")
			main._process(8.0)
		elif attempt == 1:
			tap(KEY_ENTER)
		else:
			tap(KEY_F2)
			check(main.get_node("%HordeReport").visible, "No victory report")
			tap(KEY_ESCAPE)
		check(not trip.playing and main.game.state == "victory" and main.get_node("%Overlay").visible, "Ending left no results")
		check(main.get_node("%Review").visible and not trip._score.playing, "Missing review or lingering score")
		main.get_node("%WatchAgain").pressed.emit()
		check(trip.playing and trip.elapsed == 0.0 and not trip._ticket.stamped, "Movie did not reset")
		tap(KEY_ESCAPE)
		check(main.campaign_history.entries.size() == attempt + 1 and not trip.playing, "Replay duplicated result")
		main._return_to_title()
		check(not trip.visible and data == FileAccess.get_sha256(main.campaign_history_path), "Result was saved twice")
		gallery_replay(last_line)
	main._start_boss_challenge(Campaign.FINAL_STAGE, 2)
	win()
	check(not trip.visible and not main.get_node("%Review").visible, "Practice triggered story ending")
	check(main.campaign_history.entries.size() == 3, "Practice wrote a record")
	main._return_to_title()
	main._start_level()
	main._return_to_title()
	main.free()
	open_game()
	check(not main.saved_point.is_empty(), "New checkpoint missing")
	gallery_replay(last_line)
	var legacy := {"completed": {"final_press": ["final_press/surname"]}}
	check(Save.write({"story_history": legacy}, main.save_path) == OK, "Legacy write")
	main.free()
	open_game()
	gallery_replay(last_line)
	for invalid in [false, [], ["final_press/classic1", "four_arm/shadow", 1]]:
		legacy.completed.final_press = invalid
		legacy.shown = {"final_press": ["final_press/shadow"]}
		legacy.ending_route = "shadow"
		check(Save.write({"story_history": legacy}, main.save_path) == OK, "Invalid case write")
		check(Save.read_story_history(main.save_path).ending_route == "", "Invalid or unfinished story unlocked gallery")
	await create_timer(1.1).timeout
	main.free()
	for file in [scratch + "-save.json", scratch + "-story.json", Save.boss_words_path(scratch + "-save.json", "final_press")]:
		if FileAccess.file_exists(file):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(file))
	print("Return trip: campaign clear, replay, gallery lock, old saves, victory report and challenge isolation. Failures = ", failures)
	quit(int(failures > 0))
