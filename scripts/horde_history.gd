extends RefCounted

const Save := preload("res://scripts/campaign_save.gd")
const Campaign := preload("res://scripts/campaign.gd")
const Recorder := preload("res://scripts/horde_recorder.gd")
const LIMIT := 30
const SCHEMA := 1
const COUNTS := ["stage", "kills", "hits", "correct", "wrong", "wrong_before", "backspaces",
	"effective_keys", "urgent_first", "close_calls", "slowdowns", "best_streak", "bursts",
	"arrivals", "cancelled", "pending"]
const MEASURES := ["seconds", "active_seconds", "wait_seconds", "select_seconds", "input_seconds",
	"slack_median", "added_seconds", "rate", "measured_rate"]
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
const EVENT_LIMITS := {"decisions": Recorder.MAX_DECISIONS, "waves": Recorder.MAX_WAVES, "damage": 3}

var entries: Array[Dictionary] = []
var error_message := ""
var _path := ""
var _digest := ""
var _can_write := false


func load_history(path: String) -> void:
	entries.clear()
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
		error_message = "無法讀取屍潮紀錄，本次僅暫存。"
		return
	# 整份驗證完才採用，避免下次存檔時用部分資料覆蓋原檔。
	var json := JSON.new()
	if json.parse(FileAccess.get_file_as_string(path)) != OK or not _restore(json.data):
		error_message = "紀錄格式異常，已保留原檔。本次僅暫存。"
		return
	_can_write = true


func _restore(data: Variant) -> bool:
	if not data is Dictionary or data.get("schema") != SCHEMA or not data.get("entries") is Array:
		return false
	var records: Array[Dictionary] = []
	for item in data.entries:
		var record := _clean_record(item)
		if record.is_empty() or records.size() >= LIMIT:
			return false
		records.append(record)
	entries.assign(records)
	return true


func append(record: Dictionary) -> bool:
	var clean := _clean_record(record)
	if clean.is_empty():
		error_message = "本場紀錄格式異常，已略過。"
		return false
	entries.push_front(clean)
	if entries.size() > LIMIT:
		entries.pop_back()
	if not _can_write:
		return false
	# 另一個視窗可能也在寫同一份歷史，保留磁碟上的異動。
	var current := FileAccess.get_sha256(_path) if FileAccess.file_exists(_path) else ""
	if current != _digest:
		_can_write = false
		error_message = "紀錄檔已變動，已保留原檔。本次僅暫存。"
		return false
	# 沿用先寫同目錄暫存檔、再重新命名的流程，不碰闖關和手速存檔。
	if Save.write({"schema": SCHEMA, "entries": entries}, _path) != OK:
		error_message = "屍潮紀錄寫入失敗，本次僅暫存。"
		return false
	_digest = FileAccess.get_sha256(_path)
	error_message = ""
	return true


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


# 只複製定義好的統計欄位，原始按鍵、詞牌或其他執行期資料不進入歷史。
static func _clean_record(item: Variant) -> Dictionary:
	if not item is Dictionary or item.get("reason") not in ["defeat", "retry", "title", "exit"]:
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
	if not _copy_numbers(item, row, COUNTS, true) or not _copy_numbers(item, row, MEASURES, false):
		return {}
	if row.stage >= Campaign.FINAL_STAGE or item.timeline.size() > Recorder.MAX_WINDOWS or row.wrong_before > row.wrong:
		return {}
	for field in ["timeline_start", "wrong_waiting"]:
		if item.has(field) and not _copy_numbers(item, row, [field], true):
			return {}
		if not row.has(field):
			row[field] = 0
	# 舊場次保留原有欄位，避免把未量測的數據當成零。
	var detailed: bool = item.has("decisions") or item.has("waves") or item.has("damage")
	if detailed and not _copy_events(item, row):
		return {}
	for interval in item.timeline:
		var segment := {}
		if not interval is Dictionary or not _copy_numbers(interval, segment, INTERVAL_COUNTS, true):
			return {}
		if not _copy_numbers(interval, segment, ["rate", "measured_rate"], false):
			return {}
		if detailed:
			if not _copy_numbers(interval, segment, PRESSURE_COUNTS, true):
				return {}
			if not _copy_numbers(interval, segment, PRESSURE_MEASURES, false):
				return {}
		row.timeline.append(segment)
	return row
