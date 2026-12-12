extends RefCounted

# 只接收模擬時鐘、數值與判定結果，不保留敵人、詞牌或按鍵內容。
const WINDOW_SECONDS := 10
const MAX_WINDOWS := 360
const MAX_DECISIONS := 256
const MAX_WAVES := 160
const ACTIONS := ["skipped", "calibrate", "slow_pair", "raise", "warmup", "blocked", "ease", "hold"]

var _totals := {
	"seconds": 0.0, "active_seconds": 0.0, "wait_seconds": 0.0,
	"kills": 0, "hits": 0, "correct": 0, "wrong": 0, "wrong_before": 0,
	"wrong_waiting": 0, "backspaces": 0, "effective_keys": 0,
	"select_seconds": 0.0, "input_seconds": 0.0, "urgent_first": 0,
	"close_calls": 0, "added_seconds": 0.0, "slowdowns": 0,
	"best_streak": 0, "bursts": 0, "arrivals": 0, "cancelled": 0, "pending": 0,
	"rate": 0.0, "measured_rate": 0.0, "timeline_start": 0
}
var _timeline: Array[Dictionary] = []
var _decisions: Array[Dictionary] = []
var _waves: Array[Dictionary] = []
var _damage: Array[Dictionary] = []
var _recent_clean: Array[bool] = []
var _shadow_ready := 12.0
var _word_wrong := 0
var _word_backspaces := 0
var _word_hits := 0
var _selection := 0.0
var _urgent := false
# 一個完成字只留一筆倒數，用來在結算時求整場中位數。
var _slack := PackedFloat64Array()
var _interval_slack := PackedFloat64Array()


func _init(rate: float, measured_rate: float) -> void:
	_totals.rate = rate
	_next_window()
	record_rate(rate, measured_rate)


func _next_window() -> void:
	if not _timeline.is_empty():
		_timeline[-1].slack_median = _median(_interval_slack)
		_interval_slack.clear()
	if _timeline.size() == MAX_WINDOWS:
		_timeline.pop_front()
		_totals.timeline_start += WINDOW_SECONDS
	_timeline.append({"kills": 0, "hits": 0, "wrong": 0, "bursts": 0, "arrivals": 0,
		"rate_min": _totals.rate, "rate_max": _totals.rate, "effective_keys": 0,
		"select_seconds": 0.0, "input_seconds": 0.0, "slack_median": 0.0, "slack_min": 0.0,
		"close_calls": 0, "slowdowns": 0, "fast_drops": 0, "shadow_bursts": 0,
		"added_seconds": 0.0, "added_refill": 0.0, "added_lock": 0.0, "added_slow": 0.0, "added_hit": 0.0,
		"blocked_window": 0, "blocked_accuracy": 0, "blocked_slack": 0, "blocked_hit": 0,
		"rate": _totals.rate, "measured_rate": _totals.measured_rate if _totals.kills else 0.0})


func advance(now: float, step: float, playable: bool) -> void:
	_totals.seconds = now
	if playable:
		_totals.active_seconds += step
	else:
		_totals.wait_seconds += step
	# 以模擬事件為界。正好在第 10 秒的事件屬於第一段，避免產生空的尾段。
	while now > _totals.timeline_start + _timeline.size() * WINDOW_SECONDS + 0.000001:
		_next_window()


func _count(event: String) -> void:
	_totals[event] += 1
	_timeline[-1][event] += 1


func correct_key(first: bool, urgent: bool, seconds: float) -> void:
	_totals.correct += 1
	if first:
		# 即使退格清空，遊戲仍鎖定同一隻，修正時間因此算在輸入階段。
		_selection = seconds
		_urgent = urgent


func wrong_key(unlocked: bool, waiting: bool) -> void:
	_count("wrong")
	_word_wrong += 1
	if unlocked:
		_totals.wrong_before += 1
		if waiting:
			_totals.wrong_waiting += 1


func backspace() -> void:
	_totals.backspaces += 1
	_word_backspaces += 1


func completed(keys: int, seconds: float, slack: float, decision: Dictionary) -> void:
	_count("kills")
	var segment := _timeline[-1]
	_totals.effective_keys += keys
	_totals.select_seconds += _selection
	_totals.input_seconds += seconds - _selection
	segment.effective_keys += keys
	segment.select_seconds += _selection
	segment.input_seconds += seconds - _selection
	if _urgent:
		_totals.urgent_first += 1
	_slack.append(slack)
	_interval_slack.append(slack)
	segment.slack_min = slack if segment.kills == 1 else minf(segment.slack_min, slack)
	if slack <= 1.0:
		_count("close_calls")
	if decision.action == "slow_pair" and decision.after < decision.before:
		segment.fast_drops += 1
	for reason in decision.blocked:
		segment["blocked_" + reason] += 1
	decision.merge({"word": _totals.kills, "keys": keys, "slack": slack,
		"select_seconds": _selection, "input_seconds": seconds - _selection,
		"wrong": _word_wrong, "backspaces": _word_backspaces, "hits": _word_hits})
	_word_wrong = 0
	_word_backspaces = 0
	_word_hits = 0
	_track_candidate(decision)
	if _decisions.size() == MAX_DECISIONS:
		_decisions.pop_front()
	_decisions.append(decision)


# 同一批實際達標結果套用「最近八字六字達標」，試算冷卻獨立於真正的增援。
func _track_candidate(decision: Dictionary) -> void:
	_recent_clean.append(decision.streak > 0)
	if _recent_clean.size() > 8:
		_recent_clean.pop_front()
	decision.qualified_last8 = _recent_clean.count(true)
	decision.shadow_burst = 0
	if _recent_clean.size() == 8 and decision.qualified_last8 >= 6 and decision.seconds >= _shadow_ready:
		decision.shadow_burst = 1
		_timeline[-1].shadow_bursts += 1
		_shadow_ready = decision.seconds + 24.0


func hit(before: float, after: float) -> void:
	_count("hits")
	_word_hits += 1
	_damage.append({"seconds": _totals.seconds, "before": before, "after": after})


func record_rate(rate: float, measured_rate: float) -> void:
	_totals.rate = rate
	_totals.measured_rate = measured_rate
	_timeline[-1].rate = rate
	_timeline[-1].rate_min = minf(_timeline[-1].rate_min, rate)
	_timeline[-1].rate_max = maxf(_timeline[-1].rate_max, rate)
	# 開局沿用上場的基準，但完成第一字之前，HUD 還在量測本場手速。
	_timeline[-1].measured_rate = measured_rate if _totals.kills else 0.0


func slowdown(rate: float, measured_rate: float) -> void:
	_count("slowdowns")
	record_rate(rate, measured_rate)


func extended(seconds: float, reason: String) -> void:
	# 四張牌各自延長的秒數總和，與玩家實際經過的時間不同。
	_totals.added_seconds += seconds
	_timeline[-1].added_seconds += seconds
	_timeline[-1]["added_" + reason] += seconds


func streak(words: int) -> void:
	_totals.best_streak = maxi(_totals.best_streak, words)


func burst(size: int, now: float) -> void:
	_count("bursts")
	_totals.pending = size
	if _waves.size() == MAX_WAVES:
		_waves.pop_front()
	_waves.append({"seconds": now, "size": size, "first_arrival": 0.0, "last_arrival": 0.0,
		"arrivals": 0, "cancelled": 0, "cancel_time": 0.0, "cancel_reason": ""})


func arrival(remaining: int) -> void:
	_count("arrivals")
	_totals.pending = remaining
	var wave := _waves[-1]
	if wave.arrivals == 0:
		wave.first_arrival = _totals.seconds
	wave.last_arrival = _totals.seconds
	wave.arrivals += 1


func cancelled(remaining: int, reason: String) -> void:
	_totals.cancelled += remaining
	_totals.pending = 0
	var wave := _waves[-1]
	wave.cancelled = remaining
	wave.cancel_time = _totals.seconds
	wave.cancel_reason = reason


static func _median(values: PackedFloat64Array) -> float:
	if values.is_empty():
		return 0.0
	var samples := values.duplicate()
	samples.sort()
	var mid := samples.size() >> 1
	return samples[mid] if samples.size() % 2 == 1 else (samples[mid - 1] + samples[mid]) * 0.5


func snapshot() -> Dictionary:
	var result := _totals.duplicate()
	result.timeline = _timeline.duplicate(true)
	result.timeline[-1].slack_median = _median(_interval_slack)
	result.slack_median = _median(_slack)
	result.decisions = _decisions.duplicate(true)
	result.waves = _waves.duplicate(true)
	result.damage = _damage.duplicate(true)
	return result
