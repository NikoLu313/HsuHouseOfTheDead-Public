extends Control

const DURATION := 2.15
const LIGHT_DURATION := 0.65
const GOLD := Color("#ffc36c")
const CREAM := Color("#fff0c5")

var _side := 0
var _age := 0.0


func show_wave(side: int) -> void:
	_side = side
	_age = 0.0
	self_modulate.a = 1.0
	show()
	queue_redraw()


# 使用戰鬥時計，暫停期間不消耗提示時間。
func advance(delta: float) -> void:
	if _side == 0:
		return
	_age += delta
	if _age >= DURATION:
		clear()
		return
	show()
	self_modulate.a = clampf((DURATION - _age) / 0.25, 0.0, 1.0)
	queue_redraw()


func clear() -> void:
	_side = 0
	hide()


func _draw() -> void:
	if _side == 0:
		return
	# 光從首隻增援進場的一側掠過，只照亮邊緣。整個圖層位於詞牌下方。
	if _age < LIGHT_DURATION:
		var strength := 1.0 - _age / LIGHT_DURATION
		var step := ceilf(size.x * 0.09 / 16.0)
		for i in 16:
			var x := i * step if _side < 0 else size.x - (i + 1) * step
			var light := Color("#ff6032").lerp(GOLD, strength)
			light.a = 0.52 * strength * pow(1.0 - i / 16.0, 2.0)
			draw_rect(Rect2(x, 0, step, size.y), light)

	# 空間只取頂列兩個 HUD 之間，詞牌可使用的區域從 y=57 開始。
	var left: float = %Top.get_rect().end.x + 8.0
	var right: float = %TopRight.position.x - 8.0
	var half := minf(124.0, floorf((right - left) * 0.5))
	var center := roundf(clampf(size.x * 0.5, left + half, right - half))
	var origin := center - half
	var width := half * 2.0
	var shadow := Color("#230f12")
	draw_rect(Rect2(origin + 5, 8, width - 10, 45), shadow)
	draw_rect(Rect2(origin, 13, width, 35), shadow)
	draw_rect(Rect2(origin + 6, 10, width - 12, 40), GOLD)
	draw_rect(Rect2(origin + 2, 14, width - 4, 32), GOLD)
	draw_rect(Rect2(origin + 7, 12, width - 14, 36), Color("#922d27"))
	draw_rect(Rect2(origin + 4, 16, width - 8, 28), Color("#922d27"))
	draw_rect(Rect2(origin + 8, 46, (width - 16) * (1.0 - _age / DURATION), 2), CREAM)

	var font := get_theme_font("font", "Heading")
	var baseline := roundf(30.0 + (font.get_ascent(24) - font.get_descent(24)) * 0.5)
	draw_string(font, Vector2(origin, baseline), "增援來襲", HORIZONTAL_ALIGNMENT_CENTER, width, 24, CREAM)
	# 兩側像素箭頭向內亮起，窄視窗自動減少箭頭數量。
	var count := clampi(floori((half - 62.0) / 16.0), 0, 3)
	for direction in [-1, 1]:
		for i in count:
			var ink := CREAM if i == int(_age * 5.0) % count else GOLD
			var edge := half - 16.0 - i * 16.0
			for row in range(-3, 4):
				var x: float = center + direction * (edge - 9 + 3 * absi(row))
				draw_rect(Rect2(x - 3, 29 + row * 3, 6, 3), ink)
