extends RefCounted

# 只接收模擬時間、數值與判定結果，不保留敵人、詞牌或按鍵內容。
const WINDOW_SECONDS := 10
const MAX_WINDOWS := 360

var _totals := {
	"seconds": 0.0, "active_seconds": 0.0, "wait_seconds": 0.0,
	"kills": 0, "hits": 0, "correct": 0, "wrong": 0, "wrong_before": 0,
	"wrong_waiting": 0, "backspaces": 0, "effective_keys": 0,
	"measured_rate": 0.0, "timeline_start": 0
}
var _timeline: Array[Dictionary] = []


func _next_window() -> void:
	if _timeline.size() == MAX_WINDOWS:
		_timeline.pop_front()
		_totals.timeline_start += WINDOW_SECONDS
	_timeline.append({"kills": 0, "hits": 0, "wrong": 0, "effective_keys": 0, "measured_rate": 0.0})


func advance(now: float, step: float, playable: bool) -> void:
	_totals.seconds = now
	if playable:
		_totals.active_seconds += step
	else:
		_totals.wait_seconds += step
	# 正好在第十秒的事件歸前一段。長幀跨界時，正篇有題秒數分攤到各段。
	var edge: float = _totals.timeline_start + _timeline.size() * WINDOW_SECONDS
	var start := now - step
	while now > edge + 0.000001:
		_elapsed(maxf(0.0, edge - start), playable)
		start = maxf(start, edge)
		_next_window()
		edge += WINDOW_SECONDS
	_elapsed(now - start, playable)


func _elapsed(duration: float, playable: bool) -> void:
	if playable and _timeline[-1].has("active_seconds"):
		_timeline[-1].active_seconds += duration


func _count(event: String, amount: int = 1) -> void:
	_totals[event] += amount
	_timeline[-1][event] += amount


func accepted_key() -> void:
	_totals.correct += 1


func wrong_key(unlocked: bool, waiting: bool) -> void:
	_count("wrong")
	if unlocked:
		_totals.wrong_before += 1
		if waiting:
			_totals.wrong_waiting += 1


func backspace() -> void:
	_totals.backspaces += 1


func snapshot() -> Dictionary:
	var result := _totals.duplicate()
	result.timeline = _timeline.duplicate(true)
	return result
