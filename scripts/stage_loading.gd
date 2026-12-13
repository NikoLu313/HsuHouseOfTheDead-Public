extends Control

# 先把提示送上螢幕，再讓實際材質在提示後方繪製。第一次編譯可能阻塞繪圖執行緒。
signal prepare_frame
signal finished

const Campaign := preload("res://scripts/campaign.gd")
enum Phase { IDLE, NOTICE, DRAW, SETTLE }
var enabled := DisplayServer.get_name() != "headless"
var busy: bool:
	get: return _phase != Phase.IDLE
var _phase := Phase.IDLE
var _warmed := {}
var _stage := 0
var _key := ""
var _portrait := false
var _skip_delta := false


func _ready() -> void:
	hide()
	RenderingServer.frame_post_draw.connect(frame_presented)


func begin(stage: int, gallery: bool, portrait := false) -> bool:
	var key: String = ("gallery/" if gallery else "world/") + Campaign.STAGES[stage].id
	if not enabled or busy or _warmed.has(key):
		return false
	_key = key
	_stage = stage
	_portrait = portrait
	_phase = Phase.NOTICE
	show()
	queue_redraw()
	return true


func frame_presented() -> void:
	match _phase:
		Phase.NOTICE:
			_phase = Phase.DRAW
			prepare_frame.emit()
		Phase.DRAW:
			# 仍擋住編譯期間排隊的按鍵，不能讓連按的 Enter 穿透到遊戲。
			_phase = Phase.SETTLE
		Phase.SETTLE:
			_warmed[_key] = true
			_phase = Phase.IDLE
			_skip_delta = true
			hide()
			finished.emit()


func hold_clock() -> bool:
	if busy:
		return true
	if _skip_delta:
		_skip_delta = false
		return true
	return false


func _draw() -> void:
	var place: Dictionary = Campaign.STAGES[_stage]
	var font := get_theme_default_font()
	var gold := Color("ffc884")
	var center := (size * 0.5).floor()
	var loading_text := "正在準備場景…"
	if _portrait:
		# 直接挑戰一開場就看得到首領。
		draw_rect(Rect2(center.x - 94, 16, 188, 38), Color("091213ed"))
		draw_string(font, Vector2(center.x - 94, 42), loading_text, HORIZONTAL_ALIGNMENT_CENTER, 188, 18, gold)
		return
	var art: Texture2D = place.picture
	var extent := art.get_size()
	extent *= maxf(size.x / extent.x, size.y / extent.y)
	draw_texture_rect(art, Rect2(center - extent * 0.5, extent), false, Color(0.34, 0.36, 0.38))
	var panel := Rect2(center - Vector2(212, 82), Vector2(424, 164))
	draw_rect(panel, Color("091213ef"))
	draw_rect(panel, Color("ac8652"), false, 1.0)
	var x := panel.position.x
	var w := panel.size.x
	draw_string(font, Vector2(x, center.y - 42), place.code, HORIZONTAL_ALIGNMENT_CENTER, w, 18, gold)
	draw_line(center + Vector2(-150, -49), center + Vector2(-48, -49), Color("88673e"))
	draw_line(center + Vector2(48, -49), center + Vector2(150, -49), Color("88673e"))
	draw_string(font, Vector2(x, center.y + 10), place.name, HORIZONTAL_ALIGNMENT_CENTER, w, 34, Color("fff4df"))
	draw_string(font, Vector2(x, center.y + 53), loading_text, HORIZONTAL_ALIGNMENT_CENTER, w, 18, gold)
