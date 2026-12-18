extends SceneTree

const History := preload("res://scripts/horde_history.gd")
const Campaign := preload("res://scripts/campaign.gd")
const Recorder := preload("res://scripts/horde_recorder.gd")
var failures := 0
var path := "user://history-test-%d-%d.json" % [OS.get_process_id(), Time.get_ticks_usec()]


func _initialize() -> void:
	call_deferred("run")


func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)


func sample(kills: int) -> Dictionary:
	return {
		"time": "2026-12-12 10:15:30", "version": "0.5.7", "stage": kills % 9, "reason": "retry",
		"seconds": 8.5, "kills": kills, "hits": 1, "correct": 3 * kills, "wrong": 2,
		"wrong_before": 1, "wrong_waiting": 1, "backspaces": 1, "effective_keys": 3 * kills,
		"active_seconds": 8.0, "wait_seconds": 0.5, "select_seconds": 3.25, "input_seconds": 4.75,
		"urgent_first": 0, "slack_median": 1.53, "close_calls": 0, "added_seconds": 3.5,
		"slowdowns": 1, "best_streak": 0, "bursts": 0, "arrivals": 0, "cancelled": 0,
		"pending": 0, "rate": 1.8, "measured_rate": 2.1, "timeline_start": 0,
		"timeline": [{"kills": kills, "hits": 1, "wrong": 2, "bursts": 0, "arrivals": 0,
			"rate": 1.8, "measured_rate": 2.1}]
	}


func check_persistence() -> void:
	var history := History.new()
	history.load_history(path)
	check(history.entries.is_empty() and history.error_message.is_empty(), "First use should be empty")
	var original := sample(1)
	original.raw_input = "never-store"
	original.timeline[0].extra = "never-store"
	check(history.append(original), "First history save failed")
	original.timeline[0].kills = 999
	check(history.entries[0].timeline[0].kills == 1, "Record retains a reference to live data")
	check(not FileAccess.get_file_as_string(path).contains("never-store"), "Unknown fields reached disk")
	for i in range(2, History.LIMIT + 3):
		check(history.append(sample(i)), "Replacing history failed")
	var loaded := History.new()
	loaded.load_history(path)
	check(loaded.entries.size() == History.LIMIT and loaded.error_message.is_empty(), "History limit or reload failed")
	if loaded.entries.is_empty():
		return
	check(loaded.entries[0].kills == History.LIMIT + 2 and loaded.entries.back().kills == 3, "Wrong retention order")
	check(loaded.entries[0].timeline[0].hits == 1 and loaded.entries[0].select_seconds == 3.25, "Lost metrics")
	check(loaded.entries[0].timeline[0].measured_rate == 2.1, "Lost historical typing speed")
	var invalid := sample(2)
	invalid.stage = Campaign.STAGES.size()
	var saved := FileAccess.get_sha256(path)
	check(not loaded.append(invalid) and FileAccess.get_sha256(path) == saved, "Invalid stage was saved")
	check(history.append(sample(3)), "Independent writer failed")
	check(loaded.append(sample(4)), "Stale writer failed to merge")
	loaded.load_history(path)
	check(loaded.entries[0].kills == 4 and loaded.entries[1].kills == 3, "Lost concurrent results")
	# The nine original stages keep their numeric indexes. New maps append after them.
	for id in ["paper-ferry", "paper-alley", "paper-shrine"]:
		var paper := sample(1)
		paper.stage = Campaign.stage_for_id(id)
		paper.version = ProjectSettings.get_setting("application/config/version")
		check(history.append(paper), "New stage was rejected: " + id)
	loaded.load_history(path)
	if loaded.entries.size() >= 4:
		check(loaded.entries[0].stage == 11 and loaded.entries[1].stage == 10 and loaded.entries[2].stage == 9, "Lost paper maps")
		check(loaded.entries[3].stage == 4 and loaded.entries[4].stage == 3 and loaded.entries[3].version == "0.5.7", "Legacy map changed")
	else:
		check(false, "Could not reload mixed history")
	var hard := sample(15)
	hard.stage = Campaign.stage_for_id("printshop")
	hard.version = ProjectSettings.get_setting("application/config/version")
	check(history.append(hard), "Printshop was rejected")
	loaded.load_history(path)
	check(loaded.entries.size() >= 2 and loaded.entries[0].stage == Campaign.FINAL_STAGE
		and loaded.entries[1].stage == 11, "Printshop changed the map indexes")


func detailed_sample() -> Dictionary:
	var row := sample(2)
	row.lunges = 0
	row.heals = 0
	row.version = ProjectSettings.get_setting("application/config/version")
	row.timeline[0].merge(Recorder.new(1.0, 0.0).snapshot().timeline[0])
	row.timeline[0].blocked_accuracy = 1
	row.timeline[0].added_lock = 0.25
	var skipped := {"word": 1, "seconds": 0.55, "sample": 6.5, "slack": 3.0, "before": 1.8,
		"after": 1.8, "measured_rate": 2.0, "streak": 0, "burst_threshold": 1.76, "cooldown": 11.45,
		"qualified_last8": 0, "shadow_burst": 0, "wrong": 0, "backspaces": 0, "hits": 0,
		"keys": 3, "select_seconds": 0.02, "input_seconds": 0.03, "action": "skipped", "blocked": []}
	var blocked := skipped.duplicate(true)
	blocked.merge({"word": 2, "seconds": 2.0, "sample": 2.07, "action": "blocked",
		"blocked": ["window", "accuracy"], "window": 1, "retained": 1, "correct_in_window": 3,
		"wrong_in_window": 1, "ample": 1, "slow_words": 0, "pace": 2.07, "factor": 1.0,
		"desired": 2.07, "hit_cooldown": 0.0}, true)
	row.decisions = [skipped, blocked]
	row.waves = [{"size": 6, "arrivals": 1, "cancelled": 5, "seconds": 2.5, "first_arrival": 2.75,
		"last_arrival": 2.75, "cancel_time": 2.8, "cancel_reason": "wrong"}]
	row.damage = [{"seconds": 8.0, "before": 1.8, "after": 1.8}]
	return row


func check_details() -> void:
	var history := History.new()
	history.load_history(path)
	var row := detailed_sample()
	for field in ["decisions", "waves", "damage"]:
		row[field][0].raw_input = "never-store"
	if not history.append(row):
		check(false, "Detailed history save failed")
		return
	check(not FileAccess.get_file_as_string(path).contains("never-store"), "Event retained unknown data")
	row.decisions[1].blocked.clear()
	check(history.entries[0].decisions[1].blocked.size() == 2, "History retained a live list of blockers")
	history.load_history(path)
	if history.entries.size() < 2 or not history.entries[0].has("decisions"):
		check(false, "Detailed history did not reload")
		return
	var loaded := history.entries[0]
	var legacy := history.entries[1]
	check(not legacy.has("decisions") and not legacy.timeline[0].has("rate_min"), "Legacy metrics invented")
	check(JSON.stringify(loaded) == JSON.stringify(detailed_sample()), "Detailed history lost values during round trip")
	var saved := FileAccess.get_sha256(path)
	for field in History.EVENT_LIMITS:
		var oversized := detailed_sample()
		oversized[field].resize(History.EVENT_LIMITS[field] + 1)
		oversized[field].fill(loaded[field][0])
		check(not history.append(oversized), "Accepted oversized " + field)
	var invalid := detailed_sample()
	invalid.decisions[1].blocked.append("window")
	check(not history.append(invalid), "Accepted duplicate gate")
	invalid.decisions[1].blocked = ["never-store"]
	check(not history.append(invalid), "Accepted unknown gate")
	invalid = detailed_sample()
	invalid.decisions[0].action = "never-store"
	check(not history.append(invalid), "Accepted unknown action")
	invalid = detailed_sample()
	invalid.waves[0].cancel_reason = "never-store"
	check(not history.append(invalid), "Accepted unknown cancellation")
	invalid = detailed_sample()
	invalid.timeline[0].blocked_hit = 0.5
	check(not history.append(invalid), "Accepted fractional count")
	invalid = detailed_sample()
	invalid.damage[0].after = "never-store"
	check(not history.append(invalid), "Accepted malformed damage")
	check(FileAccess.get_sha256(path) == saved, "Invalid detail overwrote good history")


func check_bad_file(content: String) -> void:
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		check(false, "Cannot prepare malformed history")
		return
	file.store_string(content)
	file.close()
	var history := History.new()
	history.load_history(path)
	check(history.entries.is_empty() and not history.error_message.is_empty(), "Bad history accepted")
	check(not history.append(sample(1)) and history.entries.size() == 1, "Bad file prevented session results")
	check(FileAccess.get_file_as_string(path) == content, "Bad history was overwritten")


func check_shared_rounds() -> void:
	var shared := path + ".shared"
	var a := History.new()
	var b := History.new()
	a.load_history(shared)
	b.load_history(shared)
	var first := sample(1)
	first.round_id = "a".repeat(32)
	first.reason = "autosave"
	var second := first.duplicate(true)
	second.round_id = "b".repeat(32)
	check(a.append(first, true) and b.append(second, true), "Same-second save failed")
	a.refresh(first.round_id)
	check(a.entries.size() == 1 and a.entries[0].round_id == second.round_id, "Live duplicate or missing peer")
	first.reason = "exit"
	first.kills = 2
	var lock := ProjectSettings.globalize_path(shared + ".lock")
	check(DirAccess.make_dir_absolute(lock) == OK, "Cannot simulate busy writer")
	var marker := lock.path_join("%d-%s" % [int(Time.get_unix_time_from_system()), "f".repeat(32)])
	check(DirAccess.make_dir_absolute(marker) == OK, "Simulated lock marker failed")
	check(a.append(first) and a._pending_files().size() == 1, "No durable fallback")
	var fresh := History.new()
	fresh.load_history(shared)
	check(fresh.entries.size() == 2 and fresh.entries[0].reason == "exit" and DirAccess.dir_exists_absolute(marker),
		"Busy reader lost fallback or stole lock")
	check(DirAccess.rename_absolute(marker, lock.path_join("1234567890-" + "f".repeat(32))) == OK, "Cannot age lock")
	fresh.load_history(shared)
	check(fresh.entries.size() == 2 and fresh.entries[0].kills == 2 and fresh._pending_files().is_empty(),
		"Restart did not merge deferred final")
	second.reason = "defeat"
	check(b.append(second), "Second player could not finish")
	a.refresh()
	check(a.entries.size() == 2 and a.entries[0].reason == "defeat" and a.entries[1].reason == "exit",
		"Other window's final was lost")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(shared))


func run() -> void:
	check_shared_rounds()
	check_persistence()
	check_details()
	var truncated := detailed_sample()
	truncated.decisions[1].erase("retained")
	check_bad_file(JSON.stringify({"schema": 1, "entries": [sample(1), truncated]}))
	check_bad_file("{")
	check_bad_file(JSON.stringify({"schema": 2, "entries": []}))
	var bad := sample(3)
	bad.timeline[0].rate = "invalid"
	check_bad_file(JSON.stringify({"schema": 1, "entries": [sample(1), bad]}))
	var failed_write := History.new()
	failed_write.load_history(path + ".missing/history.json")
	check(not failed_write.append(sample(1)) and failed_write.entries.size() == 1, "Write failure lost result")
	check(not failed_write.error_message.is_empty(), "Write failure needs a visible warning")
	if FileAccess.file_exists(path):
		check(DirAccess.remove_absolute(ProjectSettings.globalize_path(path)) == OK, "History cleanup failed")
	print("Horde history: persistence, retention, privacy, invalid data and write failure; failures = ", failures)
	quit(1 if failures else 0)
