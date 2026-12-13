extends Control

# 紙票在出紙口後整張移動。印刷紋理僅在出票與落印時重畫，不消耗遊戲亂數。
const PAPER := Color("f2d096")
const INK := Color("143738")
const VERMILION := Color("a22217")
const BODY := Rect2(14, 0, 756, 332)
const SEAL := Vector2(651, 172)
var sentence := ""
var stamped := false
var _font := SystemFont.new()


func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	_font.font_names = PackedStringArray(["Noto Serif TC", "Source Han Serif TC", "PMingLiU", "Songti TC", "MingLiU"])
	_font.font_weight = 900


func _text(content: String, x: float, baseline: float, pixels: int, width: float, ink := INK) -> void:
	if pixels >= 38:
		draw_string_outline(_font, Vector2(x, baseline), content, HORIZONTAL_ALIGNMENT_CENTER, width, pixels, 2, ink)
	draw_string(_font, Vector2(x, baseline), content, HORIZONTAL_ALIGNMENT_CENTER, width, pixels, ink)


func _wheel(center: Vector2, radius: float, ink: Color) -> void:
	draw_arc(center, radius, 0, TAU, 40, ink, 3, true)
	for i in 10:
		draw_line(center, center + Vector2.from_angle(i * TAU / 10) * radius, ink, 2, true)
	draw_circle(center, radius * 0.3, ink)
	for side in [-1, 1]:
		for line in 3:
			var p := center + Vector2(side * radius, -8 + line * 8)
			draw_line(p, p + Vector2(side * (46 - 10 * line), -4) * (radius / 16.0), ink, 4, true)


func _draw() -> void:
	draw_rect(Rect2(18, 11, 762, 336), Color(0.03, 0.012, 0.006, 0.62))
	draw_rect(BODY, PAPER)
	draw_rect(Rect2(534, 0, 236, 332), Color("e2ac73"))
	var rng := RandomNumberGenerator.new()
	rng.seed = 710
	for i in 1800:
		var p := Vector2(rng.randf_range(15, 765), rng.randf_range(1, 330))
		draw_line(p, p + Vector2(rng.randf_range(1, 4), 0.7), Color(0.28, 0.1, 0.01, rng.randf_range(0.025, 0.13)))
	# 車票的底紋與齒孔。
	for i in 24:
		var line := PackedVector2Array()
		for j in 140:
			line.append(Vector2(34 + j * 3.45, 110 + i * 4.5 + sin(j * 0.19 + i * 0.42) * 16))
		draw_polyline(line, Color(0.16, 0.28, 0.19, 0.16), 1.0, true)
	for x in [15, 769]:
		for y in range(12, 331, 14):
			draw_circle(Vector2(x, y), 3.5, Color("30211b"))
	for y in range(8, 331, 12):
		draw_circle(Vector2(534, y), 2.4, Color("603817"))
	draw_rect(BODY.grow(-16), INK, false, 4)
	draw_rect(BODY.grow(-23), INK, false, 1.5)
	for y in [81, 248]:
		draw_line(Vector2(37, y), Vector2(511, y), INK, 2)
	_wheel(Vector2(274, 55), 16, INK)
	_text("無字印刷所", 45, 66, 23, 150)
	_text("第 壹 月 臺", 351, 66, 23, 148)
	_text("回　程", 38, 194, 101, 472)
	_text("R  E  T  U  R  N     T  I  C  K  E  T", 38, 232, 19, 472)
	_text(sentence, 38, 290, 27, 472)
	_text("末班車站", 541, 69, 28, 202)
	_text("NO.  00  01", 541, 291, 22, 202, VERMILION)
	if not stamped:
		return
	draw_set_transform(SEAL, -0.19)
	for r in [77, 69]:
		draw_arc(Vector2.ZERO, r, 0, TAU, 80, VERMILION, 5 if r == 77 else 2, true)
	for y in [-29, 29]:
		draw_line(Vector2(-60, y), Vector2(60, y), VERMILION, 3, true)
	_text("驗 訖", -65, 15, 40, 130, VERMILION)
	_text("通　行", -49, -38, 17, 98, VERMILION)
	_wheel(Vector2(0, 47), 10, VERMILION)
	draw_set_transform(Vector2.ZERO)
