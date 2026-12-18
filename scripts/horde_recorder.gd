extends "res://scripts/round_recorder.gd"

const MAX_DECISIONS := 256
const MAX_WAVES := 160
const MAX_DAMAGE := 256
const ACTIONS := ["skipped", "calibrate", "slow_pair", "raise", "warmup", "blocked", "ease", "hold"]

const DENSITY := ["density_seconds", "far_avg", "mid_avg", "near_avg", "far_empty_seconds"]
var crowd := Vector3i(-1, 0, 0)
var _decisions: Array[Dictionary] = []
var _waves: Array[Dictionary] = []
var _damage: Array[Dictionary] = []
var _lunging_id := -1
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
	_totals.merge({"lunges": 0, "heals": 0, "select_seconds": 0.0, "input_seconds": 0.0, "urgent_first": 0,
		"close_calls": 0, "added_seconds": 0.0, "slowdowns": 0,
		"best_streak": 0, "bursts": 0, "arrivals": 0, "cancelled": 0, "pending": 0, "rate": rate})
	_next_window()
	record_rate(rate, measured_rate)


func _next_window() -> void:
	if not _timeline.is_empty():
		_timeline[-1].slack_median = _median(_interval_slack)
		_interval_slack.clear()
	super()
	_timeline[-1].merge({"lunges": 0, "heals": 0, "bursts": 0, "arrivals": 0,
		"rate_min": _totals.rate, "rate_max": _totals.rate,
		"select_seconds": 0.0, "input_seconds": 0.0, "slack_median": 0.0, "slack_min": 0.0,
		"close_calls": 0, "slowdowns": 0, "fast_drops": 0, "shadow_bursts": 0,
		"added_seconds": 0.0, "added_refill": 0.0, "added_lock": 0.0, "added_slow": 0.0, "added_hit": 0.0,
		"blocked_window": 0, "blocked_accuracy": 0, "blocked_slack": 0, "blocked_hit": 0,
		"rate": _totals.rate})
	_timeline[-1].measured_rate = _totals.measured_rate if _totals.kills else 0.0


func correct_key(first: bool, urgent: bool, seconds: float) -> void:
	accepted_key()
	if first:
		# 即使退格清空，遊戲仍鎖定同一隻，修正時間因此算在輸入階段。
		_selection = seconds
		_urgent = urgent


func wrong_key(unlocked: bool, waiting: bool) -> void:
	super(unlocked, waiting)
	_word_wrong += 1


func backspace() -> void:
	super()
	_word_backspaces += 1


func completed(keys: int, seconds: float, slack: float, decision: Dictionary) -> void:
	_count("kills")
	var segment := _timeline[-1]
	_count("effective_keys", keys)
	_totals.select_seconds += _selection
	_totals.input_seconds += seconds - _selection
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


# 只算最先到達的怪進入出手段。長幀跨過十秒邊界時只拆戰報計時。
func advance_front(now: float, step: float, front: Dictionary, strike: float) -> void:
	if front.is_empty():
		_lunging_id = -1
		advance(now, step, false)
		return
	var until_lunge := float(front.seconds_left) - strike
	if until_lunge > 0.0:
		_lunging_id = -1
	if until_lunge <= step and _lunging_id != front.id:
		var lead := maxf(0.0, until_lunge)
		advance(now - step + lead, lead, true)
		_count("lunges")
		_lunging_id = front.id
		step -= lead
	advance(now, step, true)


func healed() -> void:
	_count("heals")


func hit(before: float, after: float) -> void:
	_lunging_id = -1
	_count("hits")
	_word_hits += 1
	if _damage.size() >= MAX_DAMAGE:
		_damage.pop_front()
	_damage.append({"seconds": _totals.seconds, "before": before, "after": after})


func record_rate(rate: float, measured_rate: float) -> void:
	_totals.rate = rate
	_totals.measured_rate = measured_rate
	_timeline[-1].rate = rate
	_timeline[-1].rate_min = minf(_timeline[-1].rate_min, rate)
	_timeline[-1].rate_max = maxf(_timeline[-1].rate_max, rate)
	# 開局沿用上場的基準，但完成第一字之前，HUD 還在量測本場手速。
	_timeline[-1].measured_rate = measured_rate if _totals.kills else 0.0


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


# 用各幀的戰鬥秒數加權，暫停不計。只在產生副本時換算平均。
func _elapsed(duration: float, _playable: bool) -> void:
	if crowd.x < 0 or duration <= 0.0:
		return
	for row in [_totals, _timeline[-1]]:
		if not row.has("density_seconds"):
			for field in DENSITY:
				row[field] = 0.0
		row.density_seconds += duration
		row.far_avg += crowd.x * duration
		row.mid_avg += crowd.y * duration
		row.near_avg += crowd.z * duration
		if crowd.x == 0:
			row.far_empty_seconds += duration


func _average(row: Dictionary) -> void:
	if row.has("density_seconds"):
		row.far_avg /= row.density_seconds
		row.mid_avg /= row.density_seconds
		row.near_avg /= row.density_seconds


func snapshot() -> Dictionary:
	var result := super()
	_average(result)
	for bucket in result.timeline:
		_average(bucket)
	result.timeline[-1].slack_median = _median(_interval_slack)
	result.slack_median = _median(_slack)
	result.decisions = _decisions.duplicate(true)
	result.waves = _waves.duplicate(true)
	result.damage = _damage.duplicate(true)
	return result
