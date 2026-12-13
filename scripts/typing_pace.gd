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
	if samples >= MIN_SAMPLES:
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
	_factor = minf(1.2, maxf(1.1, _factor + 0.1))
