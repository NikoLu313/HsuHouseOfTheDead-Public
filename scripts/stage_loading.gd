extends Node

# 場景立即顯示。第一次繪製可能編譯材質，這段時間不推進遊戲，也不接收連按。
signal finished

enum Phase { IDLE, DRAW, SETTLE }
var enabled := DisplayServer.get_name() != "headless"
var busy: bool:
	get: return _phase != Phase.IDLE
var _phase := Phase.IDLE
var _warmed := {}
var _key := Vector2i.ZERO
var _skip_delta := false


func _ready() -> void:
	RenderingServer.frame_post_draw.connect(frame_presented)


func begin(stage: int, gallery: bool) -> bool:
	# 設定集與實戰使用不同的著色器，各自記錄第一次繪製。
	var key := Vector2i(stage, int(gallery))
	if not enabled or busy or _warmed.has(key):
		return false
	_key = key
	_phase = Phase.DRAW
	return true


func frame_presented() -> void:
	match _phase:
		Phase.DRAW:
			# 再攔一幀，讓編譯期間排隊的按鍵先排空。
			_phase = Phase.SETTLE
		Phase.SETTLE:
			_warmed[_key] = true
			_phase = Phase.IDLE
			_skip_delta = true
			finished.emit()


func hold_clock() -> bool:
	if busy:
		return true
	if _skip_delta:
		_skip_delta = false
		return true
	return false
