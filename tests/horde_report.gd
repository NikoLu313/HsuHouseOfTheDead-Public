extends SceneTree

const Main := preload("res://scenes/main.tscn")
const Campaign := preload("res://scripts/campaign.gd")
var path := "user://report-test-%d-%d" % [OS.get_process_id(), Time.get_ticks_usec()]
var failures := 0


func _initialize() -> void:
	call_deferred("run")


func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)


func open_game():
	var main = Main.instantiate()
	main.history_path = path + ".json"
	main.horde_speed_path = path + "-speed.json"
	main.save_path = path + "-campaign.json"
	root.add_child(main)
	main.set_process(false)
	return main


func key(code: Key) -> void:
	for down in [true, false]:
		var e := InputEventKey.new()
		e.pressed = down
		e.keycode = code
		root.push_input(e, true)


func play(main) -> void:
	main._process(1.7)
	for k in main.game.keys():
		main._process(0.25)
		main.game.press(k)


func check_interval_details(report) -> void:
	# Exercise a busy interval and a pre-diagnostics report without touching the saved history.
	var row: Dictionary = report._entries[0].duplicate(true)
	report._entries[0] = row
	row.timeline_start = 3600
	row.seconds = 3610.0
	var bucket: Dictionary = row.timeline[0]
	bucket.merge({"kills": 12, "wrong": 11, "rate_min": 0.75, "rate_max": 1.85, "added_seconds": 123.4, "fast_drops": 1,
		"blocked_window": 2, "blocked_accuracy": 3, "blocked_slack": 4, "blocked_hit": 5}, true)
	report._set_interval(0)
	var label: Label = report._details
	check("範圍 0.75–1.85" in label.text and "各牌補秒 123.4 秒" in label.text and "連慢急降 1 次" in label.text, "Interval pressure")
	check("樣本不足 2  準確率 3  餘裕 4  受傷 5" in label.text, "Overlapping gates")
	var font := label.get_theme_font("font")
	var size := label.get_theme_font_size("font_size")
	for line in label.text.split("\n"):
		var width := font.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
		check(width <= label.size.x, "Clipped interval details (%.1f > %.1f)" % [width, label.size.x])
	check(label.get_global_rect().end.y <= root.get_visible_rect().end.y, "Report extends past viewport")
	row.timeline[0] = {"kills": 1, "wrong": 0, "hits": 0, "bursts": 0, "arrivals": 0, "rate": 1.25, "measured_rate": 1.5}
	report._set_interval(0)
	check("段末難度 1.25" in label.text and "範圍" not in label.text and "升速受阻" not in label.text, "Legacy interval invented data")


func run() -> void:
	var m = open_game()
	var report = m.get_node("%HordeReport")
	var g = m.game
	m.title_menu.open_horde_picker()
	m.title_menu.get_node("%HordeHistory").pressed.emit()
	check(report.visible and report._empty.visible, "First-use report")
	key(KEY_7)
	check(g.state == "ready", "Modal leaked stage selection")
	key(KEY_ESCAPE)
	check(not report.visible and m.title_menu.get_node("%HordePicker").is_visible_in_tree(), "Return to picker")
	key(KEY_7)
	check(g.stage_index == 6 and g.recorder != null, "Debug stage 3-1")
	play(m)
	m._report_elapsed = 9.95
	m._process(0.1)
	var periodic := preload("res://scripts/horde_history.gd").new()
	periodic.load_history(m.history_path)
	check(periodic.entries.size() == 1 and periodic.entries[0].reason == "autosave"
		and periodic.entries[0].kills == 1 and m.history.entries.is_empty(), "Periodic save missing")
	check(periodic.entries[0].has("far_avg") and periodic.entries[0].timeline[0].has("far_empty_seconds"), "Saved crowd data")
	key(KEY_ESCAPE)
	check(m.get_node("%Review").is_visible_in_tree(), "Pause report button")
	key(KEY_F2)
	var elapsed: float = g.combat_time
	m._process(20.0)
	check(report.visible and report._entries.size() == 1 and report._entries[0].kills == 1, "Live preview")
	check("後景空窗" in report._line.text and "遠景" in report._details.text, "Density UI")
	check("範圍" in report._details.text and "升速受阻" in report._details.text, "Live rate details")
	var disk := preload("res://scripts/horde_history.gd").new()
	disk.load_history(m.history_path)
	check(g.combat_time == elapsed and disk.entries.size() == 1 and disk.entries[0].reason == "autosave"
		and disk.entries[0].kills == 1, "Missing pause snapshot or preview advanced")
	key(KEY_ESCAPE)
	check(g.state == "paused", "Escape resumed the fight")
	key(KEY_RIGHT)
	key(KEY_KP_ENTER)
	check(g.state == "combat" and not report.visible, "Keypad Enter must resume horde")
	var before: Dictionary = g.recorder.snapshot()
	m._process(0.75)
	key(KEY_Q)
	check(g.combat_time == elapsed and g.recorder.snapshot() == before, "Preview changed clock or input")
	check(m.get_node("%Markers").is_visible_in_tree() and "準備" in m.get_node("%Hint").text, "No plate preview")
	m._process(0.35)
	check(is_equal_approx(g.combat_time, elapsed + 0.10), "Resume grace period differs from one second")
	key(KEY_ESCAPE)
	m._retry_checkpoint()
	check(m.history.entries.size() == 1 and m.history.entries[0].reason == "title", "Reselect log")
	key(KEY_7)
	play(m)
	m._process(600)
	check(g.state == "defeat" and m.history.entries.size() == 2, "Defeat log")
	var lethal := preload("res://scripts/horde_history.gd").new()
	lethal.load_history(m.history_path)
	check(lethal.entries.size() == 2 and lethal.entries[0].damage.size() == 5, "Fifth hit missing on disk")
	check(lethal.entries[0].lunges == 5 and lethal.entries[0].heals == 0, "Lunges missing on disk")
	m.get_node("%Review").pressed.emit()
	await process_frame
	check("飛撲 5" in report._axis.text and "飛撲" in report._details.text, "Missing attack counts")
	check(report.visible and "與同關上次相比" in report._comparison.text, "Compare same stage")
	var last: int = report._interval
	key(KEY_LEFT)
	check(last > 0 and report._interval == last - 1, "Browse timeline")
	key(KEY_DOWN)
	check(report._index == 1 and report._entries[1].reason == "title", "Browse history")
	key(KEY_F2)
	m._act()
	m._return_to_title()
	check(m.history.entries.size() == 2, "Duplicate defeat or empty attempt")
	m.title_menu.open_horde_picker()
	key(KEY_EQUAL)
	check(g.stage_index == Campaign.stage_for_id("paper-shrine"), "Paper shrine report shortcut")
	play(m)
	m._return_to_title()
	m.title_menu.open_horde_picker()
	key(KEY_H)
	check(g.stage_index == Campaign.FINAL_STAGE and g.recorder != null, "Hard horde report shortcut")
	play(m)
	m._return_to_title()
	m._start_level(6, true)
	key(KEY_F2)
	check(g.recorder == null and not report.visible, "Recording leaked into story")
	m._return_to_title()
	m._start_horde(6)
	play(m)
	m.free()
	m = open_game()
	var reasons := []
	for entry in m.history.entries:
		reasons.append(entry.reason)
	check(reasons == ["exit", "title", "title", "defeat", "title"], "Missing or duplicate records on disk")
	check(not FileAccess.file_exists(m.save_path), "History changed campaign save")
	m.title_menu.open_horde_picker()
	key(KEY_F2)
	report = m.get_node("%HordeReport")
	check("沉沒港灣" in report._heading.text and "與同關上次相比" in report._comparison.text, "Reload history")
	check(report._entries[0].get("decisions", []).size() == 1 and "升速受阻" in report._details.text, "Lost diagnostics on exit")
	await create_timer(0.5).timeout
	check_interval_details(report)
	key(KEY_DOWN)
	check("困難" in report._heading.text and "無字印刷所" in report._heading.text
		and "終戰" not in report._heading.text, "Wrong printshop report")
	check(report._art.texture == Campaign.STAGES[Campaign.FINAL_STAGE].picture, "Wrong printshop report art")
	check("與同關上次相比" not in report._comparison.text, "Hard horde compared with another stage")
	key(KEY_DOWN)
	check("4-3" in report._heading.text and "紅轎祠" in report._heading.text, "Wrong paper city report")
	check(report._art.texture == Campaign.STAGES[Campaign.stage_for_id("paper-shrine")].picture, "Wrong paper city report art")
	check("與同關上次相比" not in report._comparison.text, "Cross-stage report comparison")
	key(KEY_ESCAPE)
	m.title_menu.open_horde_picker()
	m.title_menu.get_node("%HordeChoices").get_child(0).grab_focus()
	key(KEY_UP)
	check(root.gui_get_focus_owner() == m.title_menu.get_node("%HordeRandom"), "Random button unreachable")
	key(KEY_RIGHT)
	check(root.gui_get_focus_owner() == m.title_menu.get_node("%HordeHistory"), "History navigation")
	key(KEY_R)
	check(m.game.horde != null and m.game.stage_index >= 0 and m.game.stage_index < Campaign.STAGES.size(), "Random shortcut failed")
	await create_timer(0.7).timeout
	m.free()
	for suffix in [".json", "-speed.json"]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path + suffix))
	print("Horde report: preview, keyboard, comparison, round boundaries and relaunch; failures = ", failures)
	quit(1 if failures else 0)
