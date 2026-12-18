extends RefCounted

# 只累計有牌可打的時間。每個中文字結算一次，聲調也算一鍵。
const WINDOW := 8
const MIN_SAMPLES := 3
const MAX_HANDOFF_SECONDS := 6.0
const FACTOR_STEP := 0.05

var measured_rate := 0.0
var accuracy := 1.0
var samples := 0
var _window: Array[Dictionary] = []
var _elapsed := 0.0
var _extra_keys := 0
var _factor := 1.0
var _campaign := false
var _seed_rate := 0.0
var _relief := 0


# 每種題型只取最近一場有足夠樣本的尾段，不混入換場、另一種題型或整場平均。
static func recent_rate(entries: Array, boss: bool, newer_than := "", minimum := 6) -> float:
	for entry in entries:
		if newer_than != "" and str(entry.get("time", "")) <= newer_than:
			continue
		var keys := 0
		var seconds := 0.0
		var chars := 0
		var windows := 0
		var timeline: Array = entry.timeline
		for i in range(timeline.size() - 1, -1, -1):
			var row: Dictionary = timeline[i]
			var count := int(row.boss_chars if boss else row.mob_chars)
			if count == 0 or count != row.characters or row.active_seconds <= 0.0:
				continue
			keys += int(row.effective_keys)
			seconds += row.active_seconds
			chars += count
			windows += 1
			if windows == 3:
				break
		if chars >= minimum and keys > 0:
			return clampf(keys / seconds, 0.5, 6.5)
	return 0.0


func begin_campaign(rate: float) -> void:
	_campaign = true
	_seed_rate = rate
	if rate > 0.0:
		_factor = _campaign_factor(rate)


func ability() -> float:
	if _seed_rate > 0.0:
		return lerpf(_seed_rate, measured_rate, minf(1.0, float(samples) / WINDOW))
	return measured_rate if samples >= MIN_SAMPLES else 0.0


func _campaign_factor(rate: float) -> float:
	if _relief > 0 or accuracy < 0.90:
		return 1.12
	return clampf(1.55 / maxf(0.5, rate), 0.58, 1.20)


func boss_limit(keys: int, pressure: float, fallback: float, base: float) -> float:
	var speed := ability()
	if speed <= 0.0:
		speed = fallback
	if speed <= 0.0:
		return base
	var budget := keys / (speed * pressure)
	if _relief > 0 or accuracy < 0.90:
		budget *= 1.18
	return clampf(budget, maxf(5.0, 1.5 + 0.26 * keys), base * 1.25)


func advance(delta: float) -> void:
	if delta > 0.0 and is_finite(delta):
		_elapsed += delta


func key(correct: bool) -> void:
	if not correct:
		_extra_keys += 1


func backspace() -> void:
	# 被刪去的那一鍵算一次失誤，重打不增加有效鍵數。
	_extra_keys += 1


func finish(keys: int) -> void:
	var elapsed := _elapsed
	var extra := _extra_keys
	_elapsed = 0.0
	_extra_keys = 0
	if keys <= 0 or elapsed <= 0.0:
		return
	samples += 1
	_window.append({"keys": keys, "seconds": elapsed, "extra": extra})
	if _window.size() > WINDOW:
		_window.pop_front()
	# 用總量相除，讓長短字、讀牌和更正都按實際耗時加權。
	var valid := 0
	var mistakes := 0
	var seconds := 0.0
	for item in _window:
		valid += item.keys
		mistakes += item.extra
		seconds += item.seconds
	measured_rate = valid / seconds
	accuracy = float(valid) / (valid + mistakes)
	if _campaign:
		if ability() > 0.0:
			_factor = move_toward(_factor, _campaign_factor(ability()), FACTOR_STEP)
		_relief = maxi(0, _relief - 1)
	elif samples >= MIN_SAMPLES:
		# 每秒兩鍵維持原間隔。準確率未達九成時，就算很快也不催怪。
		var speed_factor := 1.0 + 0.2 * (2.0 - measured_rate)
		var accuracy_factor := 1.0 + 2.0 * (0.90 - accuracy)
		var desired := clampf(maxf(speed_factor, accuracy_factor), 0.8, 1.2)
		_factor = move_toward(_factor, desired, FACTOR_STEP)


func handoff_seconds(remaining_keys: int, fallback: float = 2.5) -> float:
	if samples < MIN_SAMPLES:
		return fallback
	var reaction := 1.25 + 1.0 / measured_rate
	var completion := remaining_keys / measured_rate + 0.20
	return minf(MAX_HANDOFF_SECONDS, maxf(reaction, completion))


func spawn_factor() -> float:
	return _factor


func hit() -> void:
	# 受傷直接延長後續出怪間隔，再逐字恢復，保留實測手速。
	_relief = 4
	_factor = minf(1.2, maxf(1.1, _factor + 0.1))
