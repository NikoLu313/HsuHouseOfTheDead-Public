extends SceneTree

const Main := preload("res://scenes/main.tscn")
const Save := preload("res://scripts/campaign_save.gd")
var path := "user://campaign-report-%d-%d" % [OS.get_process_id(), Time.get_ticks_usec()]
var failures := 0


func _initialize() -> void:
	run.call_deferred()


func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)


func open_game():
	var main = Main.instantiate()
	main.save_path = path + "-checkpoint.json"
	main.horde_speed_path = path + "-speed.json"
	main.campaign_history_path = path + "-story.json"
	main.history_path = path + "-horde.json"
	root.add_child(main)
	main.set_process(false)
	return main


func key(code: Key) -> void:
	for down in [true, false]:
		var event := InputEventKey.new()
		event.keycode = code
		event.pressed = down
		root.push_input(event, true)


func one_char(game) -> void:
	for step in 100:
		game.advance(0.1)
		if game.state not in ["combat", "boss"] or game.keys().is_empty():
			continue
		for letter in game.keys():
			check(game.press(letter), "Suggested key not accepted")
		return
	check(false, "No playable card in " + game.state)


func reasons(entries: Array) -> Array:
	return entries.map(func(row): return row.reason)


func run() -> void:
	var m = open_game()
	var report = m.get_node("%HordeReport")
	var g = m.game
	key(KEY_F2)
	check(report.visible and report._campaign and report._empty.visible, "Title opens campaign history")
	key(KEY_ENTER)
	check(not report.visible and g.state == "ready", "Report close started a game")
	key(KEY_ENTER)
	one_char(g)
	key(KEY_F2)
	check(report.visible and g.state == "paused" and g.paused_from == "combat", "F2 did not pause campaign")
	check(report._campaign and reasons(report._entries) == ["live"] and report._entries[0].characters == 1,
		"Campaign preview")
	var before: float = g.combat_time
	m._process(100.0)
	key(KEY_ESCAPE)
	check(not report.visible and g.state == "paused" and g.combat_time == before, "Preview advanced play")
	var resume = m.get_node("%Action")
	check(resume.has_focus() and m.get_node("%Review").focus_mode == Control.FOCUS_NONE, "Pause focus")
	key(KEY_UP)
	key(KEY_LEFT)
	check(resume.has_focus(), "Direction escaped pause row")
	key(KEY_RIGHT)
	check(m.get_node("%Restart").has_focus(), "Pause right")
	key(KEY_RIGHT)
	key(KEY_DOWN)
	check(m.get_node("%ToTitle").has_focus(), "Pause right edge")
	key(KEY_ENTER)
	check(g.state == "combat" and not report.visible, "Enter must resume even from title button")
	key(KEY_ESCAPE)
	m.get_node("%Review").pressed.emit()
	check(report.visible, "Mouse report shortcut")
	key(KEY_F2)
	var saved := preload("res://scripts/horde_history.gd").new(true)
	saved.load_history(m.campaign_history_path)
	check(m.campaign_history.entries.is_empty() and reasons(saved.entries) == ["autosave"]
		and saved.entries[0].characters == 1, "Repeated pause did not preserve a single campaign snapshot")
	key(KEY_RIGHT)
	key(KEY_SPACE)
	one_char(g)
	m._return_to_title()
	check(reasons(m.campaign_history.entries) == ["title", "retry"], "Retry/title history")
	m.title_menu.get_node("%ContinueGame").pressed.emit()
	one_char(g)
	g.advance(300.0)
	key(KEY_F2)
	check(g.state == "defeat" and report.visible and reasons(report._entries) == ["defeat", "title", "retry"]
		and report._entries[0].hits == 3, "Defeat missing or duplicated")
	key(KEY_ESCAPE)
	key(KEY_ENTER)
	check(g.state == "travel" and g.hp == 3, "Retry from defeat")
	# Reach a real boss checkpoint. Its saved kills must not count towards the next attempt.
	for i in 50:
		if g.state == "boss":
			break
		one_char(g)
	check(g.state == "boss" and m.saved_point.get("encounter") == "boss", "Boss checkpoint")
	one_char(g)
	key(KEY_F2)
	check(report.visible and g.state == "paused" and report._entries[0].boss_chars == 1, "Live boss report")
	m.free()

	m = open_game()
	g = m.game
	report = m.get_node("%HordeReport")
	key(KEY_F2)
	check(report.visible and reasons(report._entries) == ["exit", "defeat", "title", "retry"]
		and report._entries[0].mob_kills == g.WAVE_SIZE, "Missing exit or duplicate on disk")
	key(KEY_ESCAPE)
	m.title_menu.get_node("%ContinueGame").pressed.emit()
	check(g.state == "boss" and g.kills == g.WAVE_SIZE, "Lost boss checkpoint on relaunch")
	one_char(g)
	m._return_to_title()
	var expected := ["title", "exit", "defeat", "title", "retry"]
	check(reasons(m.campaign_history.entries) == expected and m.campaign_history.entries[0].start_boss
		and m.campaign_history.entries[0].characters == 1 and m.campaign_history.entries[0].kills == 0,
		"Continuation inherited previous totals or duplicated history")
	var story_digest := FileAccess.get_sha256(m.campaign_history_path)
	check(not story_digest.is_empty() and not FileAccess.file_exists(m.history_path), "Shared history storage")

	m.title_menu.open_horde_picker()
	key(KEY_F2)
	check(report.visible and not report._campaign and report._empty.visible, "Picker opens horde history")
	key(KEY_ESCAPE)
	key(KEY_1)
	one_char(g)
	key(KEY_F2)
	check(g.state == "paused" and report.visible and not report._campaign
		and reasons(report._entries) == ["live"] and report._entries[0].kills == 1, "Live horde report")
	key(KEY_ESCAPE)
	check(g.state == "paused" and FileAccess.file_exists(m.history_path), "Missing horde pause snapshot")
	m._return_to_title()
	key(KEY_F2)
	check(report._campaign and reasons(report._entries) == expected, "Horde leaked into campaign UI")
	key(KEY_ESCAPE)
	var horde_digest := FileAccess.get_sha256(m.history_path)
	check(not horde_digest.is_empty() and reasons(m.history.entries) == ["title"], "Missing horde history")

	m._start_level(0, true)
	one_char(g)
	key(KEY_F2)
	check(g.state == "combat" and not report.visible and not m._recording(), "Practice created a report")
	m._return_to_title()
	m._start_boss_challenge()
	one_char(g)
	key(KEY_F2)
	check(g.state == "boss" and not report.visible and not m._recording(), "Challenge created a report")
	var words_path := Save.boss_words_path(m.save_path, g.boss_id)
	m.free()
	m = open_game()
	check(FileAccess.get_sha256(m.campaign_history_path) == story_digest and reasons(m.campaign_history.entries) == expected,
		"Other modes changed campaign history")
	check(FileAccess.get_sha256(m.history_path) == horde_digest and reasons(m.history.entries) == ["title"],
		"Other modes changed horde history")
	var files := [m.save_path, m.horde_speed_path, words_path, m.history_path, m.campaign_history_path]
	m.free()
	for file in files:
		if FileAccess.file_exists(file):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(file))
	print("Campaign report flow: preview, checkpoints, round boundaries, reload and mode isolation; failures = ", failures)
	quit(1 if failures else 0)
