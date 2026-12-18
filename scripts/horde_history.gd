extends RefCounted

const Save := preload("res://scripts/campaign_save.gd")
const Campaign := preload("res://scripts/campaign.gd")
const Recorder := preload("res://scripts/horde_recorder.gd")
const LIMIT := 30
const LOCK_TIMEOUT := 60
const SCHEMA := 1
const BASE_COUNTS := ["stage", "kills", "hits", "correct", "wrong", "wrong_before", "backspaces", "effective_keys"]
const BASE_MEASURES := ["seconds", "active_seconds", "wait_seconds", "measured_rate"]
const CAMPAIGN_PROGRESS := ["characters", "mob_chars", "boss_chars", "mob_kills", "boss_kills", "boss_lines"]
const CAMPAIGN_COUNTS := BASE_COUNTS + CAMPAIGN_PROGRESS + ["start_stage", "start_form", "form", "wrong_waiting", "timeline_start"]
const CAMPAIGN_SEGMENT := CAMPAIGN_PROGRESS + ["kills", "hits", "wrong", "effective_keys"]
const COUNTS := BASE_COUNTS + ["urgent_first", "close_calls", "slowdowns", "best_streak", "bursts",
	"arrivals", "cancelled", "pending"]
const MEASURES := BASE_MEASURES + ["select_seconds", "input_seconds", "slack_median", "added_seconds", "rate"]
const INTERVAL_COUNTS := ["kills", "hits", "wrong", "bursts", "arrivals"]
const PRESSURE_COUNTS := ["slowdowns", "fast_drops", "blocked_window", "blocked_accuracy",
	"blocked_slack", "blocked_hit", "close_calls", "shadow_bursts", "effective_keys"]
const PRESSURE_MEASURES := ["rate_min", "rate_max", "added_seconds", "added_refill", "added_lock",
	"added_slow", "added_hit", "select_seconds", "input_seconds", "slack_median", "slack_min"]
const DECISION_COUNTS := ["word", "streak", "qualified_last8", "shadow_burst", "wrong",
	"backspaces", "hits", "keys"]
const DECISION_MEASURES := ["seconds", "sample", "slack", "before", "after", "measured_rate",
	"burst_threshold", "cooldown", "select_seconds", "input_seconds"]
const WINDOW_COUNTS := ["window", "retained", "correct_in_window", "wrong_in_window", "ample", "slow_words"]
const WINDOW_MEASURES := ["pace", "factor", "desired", "hit_cooldown"]
const WAVE_COUNTS := ["size", "arrivals", "cancelled"]
const WAVE_MEASURES := ["seconds", "first_arrival", "last_arrival", "cancel_time"]
const CANCEL_REASONS := ["", "wrong", "backspace", "hit"]
const BLOCKERS := ["window", "accuracy", "slack", "hit"]
const EVENT_LIMITS := {"decisions": Recorder.MAX_DECISIONS, "waves": Recorder.MAX_WAVES, "damage": Recorder.MAX_DAMAGE}

var entries: Array[Dictionary] = []
# 畫面會隱藏自己的暫存場次，合併時必須以完整磁碟內容為準。
var _disk: Array[Dictionary] = []
var campaign := false
var error_message := ""
var _path := ""
var _digest := ""
var _can_write := false


func _init(for_campaign: bool = false) -> void:
	campaign = for_campaign


func load_history(path: String) -> void:
	_read_main(path)
	if _can_write and not _pending_files().is_empty():
		refresh()


func _read_main(path: String) -> void:
	entries.clear()
	_disk.clear()
	_path = path
	_digest = ""
	_can_write = false
	error_message = ""
	if path.is_empty():
		error_message = "未指定紀錄位置，本次僅暫存。"
		return
	if not FileAccess.file_exists(path):
		_can_write = true
		return
	_digest = FileAccess.get_sha256(path)
	if _digest.is_empty():
		error_message = "無法讀取紀錄，本次僅暫存。"
		return
	# 整份驗證完才採用，避免下次存檔時用部分資料覆蓋原檔。
	var json := JSON.new()
	if json.parse(FileAccess.get_file_as_string(path)) != OK or not _restore(json.data):
		error_message = "紀錄格式異常，已保留原檔。本次僅暫存。"
		return
	_can_write = true


func _restore(data: Variant) -> bool:
	if not data is Dictionary or typeof(data.get("schema")) not in [TYPE_INT, TYPE_FLOAT]:
		return false
	if data.schema != SCHEMA or not data.get("entries") is Array:
		return false
	# 屍潮 v1 沒有 mode。兩種空紀錄也不能相互覆蓋。
	var mode: Variant = data.get("mode", "horde")
	if not mode is String or mode != ("campaign" if campaign else "horde"):
		return false
	var records: Array[Dictionary] = []
	for item in data.entries:
		var record := _clean_record(item)
		if record.is_empty() or records.size() >= LIMIT:
			return false
		records.append(record)
	_disk.assign(records)
	entries.assign(records)
	return true


# 一場只佔一筆。較晚讀到的暫存不能蓋過結算，也不以開局秒數辨識場次。
static func _merge(records: Array[Dictionary], row: Dictionary) -> void:
	if row.has("round_id"):
		for i in records.size():
			var old := records[i]
			if old.get("round_id") != row.round_id:
				continue
			if old.reason != "autosave" or (row.reason == "autosave" and old.seconds > row.seconds):
				return
			records.remove_at(i)
			break
	records.push_front(row)
	if records.size() > LIMIT:
		records.pop_back()


func _pending_files() -> Array[String]:
	var files: Array[String] = []
	var folder := _path.get_base_dir()
	if not DirAccess.dir_exists_absolute(folder):
		return files
	var prefix := _path.get_file() + ".pending-"
	for name in DirAccess.get_files_at(folder):
		if name.begins_with(prefix) and name.ends_with(".json"):
			var token := name.trim_prefix(prefix).trim_suffix(".json")
			if token.length() == 64 and token.is_valid_hex_number():
				files.append(folder.path_join(name))
	return files


func _collect(records: Array[Dictionary]) -> Array[String]:
	var included: Array[String] = []
	for file in _pending_files():
		var data = JSON.parse_string(FileAccess.get_file_as_string(file))
		if not data is Dictionary or data.get("campaign") != campaign:
			continue
		var row := _clean_record(data.get("record"))
		if row.has("round_id") and file.begins_with(_path + ".pending-" + row.round_id):
			_merge(records, row)
			included.append(file)
	return included


func _publish(records: Array[Dictionary]) -> bool:
	var data := {"schema": SCHEMA, "entries": records}
	if campaign:
		data.mode = "campaign"
	# Windows 的另一個讀取者可能剛好占用主檔。短暫重試後仍失敗就另存。
	if Save.write(data, _path) == OK:
		return true
	OS.delay_msec(5)
	return Save.write(data, _path) == OK


func _commit(row: Dictionary, provisional: bool, owner: String) -> bool:
	var current := FileAccess.get_sha256(_path) if FileAccess.file_exists(_path) else ""
	var records := _disk.duplicate()
	if current != _digest:
		if current.is_empty():
			return false
		var fresh = get_script().new(campaign)
		fresh._read_main(_path)
		if not fresh._can_write:
			return false
		records = fresh.entries
	var included := _collect(records)
	if not row.is_empty():
		_merge(records, row)
	if not DirAccess.dir_exists_absolute(owner):
		return false
	if (not row.is_empty() or not included.is_empty()) and not _publish(records):
		return false
	_digest = FileAccess.get_sha256(_path)
	_disk = records
	entries = records.duplicate()
	# 每次另存使用不同檔名，只移除這次已讀入並寫入主檔的版本。
	for file in included:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(file))
	if provisional and row.has("round_id"):
		_hide_live(row.round_id)
	error_message = ""
	return true


func _hide_live(id: String) -> void:
	for i in entries.size():
		if entries[i].get("round_id") == id and entries[i].reason == "autosave":
			entries.remove_at(i)
			return


# Windows 上的 Godot 無法可靠辨認另一個獨立啟動的程序。近期的鎖一律保留，
# 過期才移除原持有者的唯一標記。等待期間仍能另存及讀取各場戰報。
static func _release_abandoned(lock: String) -> void:
	if not DirAccess.dir_exists_absolute(lock):
		return
	for marker in DirAccess.get_directories_at(lock):
		var parts := marker.split("-")
		if parts.size() != 2 or not parts[0].is_valid_int() or parts[1].length() != 32 or not parts[1].is_valid_hex_number():
			continue
		if Time.get_unix_time_from_system() - parts[0].to_int() < LOCK_TIMEOUT:
			return
		if DirAccess.remove_absolute(lock.path_join(marker)) == OK:
			DirAccess.remove_absolute(lock)
		return


func _sync(row: Dictionary, provisional: bool) -> bool:
	# 跨程序互斥。只有持有目錄的寫入者能做讀取、合併、替換。
	var lock := ProjectSettings.globalize_path(_path + ".lock")
	for attempt in 6:
		if DirAccess.make_dir_absolute(lock) == OK:
			var owner := lock.path_join("%d-%s" % [int(Time.get_unix_time_from_system()),
				Crypto.new().generate_random_bytes(16).hex_encode()])
			if DirAccess.make_dir_absolute(owner) != OK:
				DirAccess.remove_absolute(lock)
				return false
			var ok := _commit(row, provisional, owner)
			if DirAccess.remove_absolute(owner) == OK:
				DirAccess.remove_absolute(lock)
			return ok
		if attempt == 0:
			_release_abandoned(lock)
		OS.delay_msec(2)
	return false


func refresh(live_id := "") -> void:
	if not _can_write:
		return
	if not _sync({}, false):
		_collect(entries)
	_hide_live(live_id)


func append(record: Dictionary, provisional := false) -> bool:
	var clean := _clean_record(record)
	if clean.is_empty():
		error_message = "本場紀錄格式異常，已略過。"
		return false
	if _can_write and _sync(clean, provisional):
		return true
	if not provisional:
		_merge(entries, clean)
	# 另一個視窗仍在寫入，先獨立落盤。下次開啟、預覽或存檔再合併。
	if not _path.is_empty() and clean.has("round_id"):
		var token: String = clean.round_id + Crypto.new().generate_random_bytes(16).hex_encode()
		var file := _path + ".pending-" + token + ".json"
		if Save.write({"campaign": campaign, "record": clean}, file) == OK:
			error_message = "本場已另存，待合併戰報。"
			return true
	error_message = "紀錄寫入失敗，已保留原檔。本次僅暫存。"
	return false


static func _copy_numbers(source: Dictionary, target: Dictionary, fields: Array, whole: bool) -> bool:
	for field in fields:
		var n: Variant = source.get(field)
		if typeof(n) not in [TYPE_INT, TYPE_FLOAT] or not is_finite(n) or n < 0 or n > 2147483647:
			return false
		if whole and n != floorf(n):
			return false
		target[field] = int(n) if whole else float(n)
	return true


static func _copy_decision(source: Dictionary, target: Dictionary) -> bool:
	if not source.get("action") is String or source.action not in Recorder.ACTIONS:
		return false
	if not source.get("blocked") is Array or source.blocked.size() > BLOCKERS.size():
		return false
	target.action = source.action
	target.blocked = []
	for reason in source.blocked:
		if not reason is String or reason not in BLOCKERS or reason in target.blocked:
			return false
		target.blocked.append(reason)
	if not _copy_numbers(source, target, DECISION_COUNTS, true):
		return false
	if not _copy_numbers(source, target, DECISION_MEASURES, false):
		return false
	if source.action == "skipped":
		return true
	return _copy_numbers(source, target, WINDOW_COUNTS, true) and _copy_numbers(source, target, WINDOW_MEASURES, false)


static func _copy_events(item: Dictionary, row: Dictionary) -> bool:
	for field in EVENT_LIMITS:
		if not item.get(field) is Array or item[field].size() > EVENT_LIMITS[field]:
			return false
		var events: Array[Dictionary] = []
		for source in item[field]:
			if not source is Dictionary:
				return false
			var event := {}
			match field:
				"decisions":
					if not _copy_decision(source, event):
						return false
				"waves":
					if not source.get("cancel_reason") is String or source.cancel_reason not in CANCEL_REASONS:
						return false
					event.cancel_reason = source.cancel_reason
					if not _copy_numbers(source, event, WAVE_COUNTS, true):
						return false
					if not _copy_numbers(source, event, WAVE_MEASURES, false):
						return false
				"damage":
					if not _copy_numbers(source, event, ["seconds", "before", "after"], false):
						return false
			events.append(event)
		row[field] = events
	return true


static func _valid_progress(row: Dictionary) -> bool:
	return row.characters == row.mob_chars + row.boss_chars and row.kills == row.mob_kills + row.boss_kills


static func _copy_campaign(item: Dictionary, row: Dictionary) -> bool:
	if not item.get("start_boss") is bool or item.timeline.is_empty():
		return false
	row.start_boss = item.start_boss
	if not _copy_numbers(item, row, CAMPAIGN_COUNTS, true) or not _copy_numbers(item, row, BASE_MEASURES, false):
		return false
	if row.stage >= Campaign.STAGES.size() or row.start_stage > row.stage:
		return false
	if row.form >= Campaign.forms(row.stage).size() or row.start_form >= Campaign.forms(row.start_stage).size():
		return false
	if (not row.start_boss and row.start_form != 0) or (row.start_stage == row.stage and row.start_form > row.form):
		return false
	if not _valid_progress(row) or row.wrong_waiting > row.wrong_before or row.wrong_before > row.wrong:
		return false
	if row.effective_keys + row.backspaces > row.correct or not is_equal_approx(row.seconds, row.active_seconds + row.wait_seconds):
		return false
	for interval in item.timeline:
		var segment := {}
		if not interval is Dictionary or not _copy_numbers(interval, segment, CAMPAIGN_SEGMENT, true):
			return false
		if not _copy_numbers(interval, segment, ["active_seconds", "measured_rate"], false) or not _valid_progress(segment):
			return false
		row.timeline.append(segment)
	return true


# 只複製定義好的統計欄位，原始按鍵、詞牌或其他執行期資料不進入歷史。
static func _copy_density(source: Dictionary, row: Dictionary) -> bool:
	if not source.has("density_seconds"):
		return true
	if not _copy_numbers(source, row, Recorder.DENSITY, false):
		return false
	return row.density_seconds > 0 and row.far_empty_seconds <= row.density_seconds and row.far_avg + row.mid_avg + row.near_avg <= 32.0001


func _clean_record(item: Variant) -> Dictionary:
	if not item is Dictionary or not item.get("reason") is String:
		return {}
	if item.reason not in ["defeat", "retry", "title", "exit", "autosave"] and not (campaign and item.reason == "victory"):
		return {}
	if not item.get("time") is String or not item.get("version") is String or not item.get("timeline") is Array:
		return {}
	var stamp: String = item.time
	var version: String = item.version
	if stamp.length() != 19 or not stamp.replace("-", "").replace(" ", "").replace(":", "").is_valid_int():
		return {}
	if version.length() > 32 or not version.replace(".", "").is_valid_int():
		return {}
	var row := {"time": stamp, "version": version, "reason": item.reason, "timeline": []}
	if item.has("round_id"):
		var id = item.round_id
		if not id is String or id.length() != 32 or not id.is_valid_hex_number():
			return {}
		row.round_id = id
	if item.timeline.size() > Recorder.MAX_WINDOWS:
		return {}
	if campaign:
		return row if _copy_campaign(item, row) else {}
	if not _copy_numbers(item, row, COUNTS, true) or not _copy_numbers(item, row, MEASURES, false):
		return {}
	if row.stage >= Campaign.STAGES.size() or row.wrong_before > row.wrong:
		return {}
	for field in ["timeline_start", "wrong_waiting"]:
		if item.has(field) and not _copy_numbers(item, row, [field], true):
			return {}
		if not row.has(field):
			row[field] = 0
	# 舊場次保留原有欄位，避免把未量測的數據當成零。
	var detailed: bool = item.has("decisions") or item.has("waves") or item.has("damage")
	if item.has("lunges") and not _copy_numbers(item, row, ["lunges", "heals"], true):
		return {}
	if not _copy_density(item, row):
		return {}
	if detailed and not _copy_events(item, row):
		return {}
	for interval in item.timeline:
		var segment := {}
		if not interval is Dictionary or not _copy_numbers(interval, segment, INTERVAL_COUNTS, true):
			return {}
		if not _copy_numbers(interval, segment, ["rate", "measured_rate"], false):
			return {}
		if item.has("lunges") and not _copy_numbers(interval, segment, ["lunges", "heals"], true):
			return {}
		if not _copy_density(interval, segment):
			return {}
		if detailed:
			if not _copy_numbers(interval, segment, PRESSURE_COUNTS, true):
				return {}
			if not _copy_numbers(interval, segment, PRESSURE_MEASURES, false):
				return {}
		row.timeline.append(segment)
	return row
