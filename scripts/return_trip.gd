extends Control

signal skip_requested

# 原畫座標。鏡頭、紙票、車身各自做剛體運動，齒孔與輪軌不隨背景拉伸。
const Ticket := preload("res://scripts/return_ticket.gd")
const ART := Vector2(1672, 941)
const SLOT := Vector2(444, 376)
const TRACK_Y := 484.0
const CUT := 5.42
const DURATION := 14.0
const STAMP := 2.72
const BELLS := [3.20, 3.88, 4.56]

var playing := false
var elapsed := 0.0
var _motion := 2
var _origin := Vector2.ZERO
var _zoom := 1.0
var _press: Texture2D
var _dawn: Texture2D
var _train: Texture2D
var _glow := GradientTexture2D.new()
var _slot := Control.new()
var _ticket := Ticket.new()
var _wash := ColorRect.new()
var _score := AudioStreamPlayer.new()
var _skip := Button.new()


func _ready() -> void:
	clip_contents = true
	_glow.gradient = Gradient.new()
	_glow.gradient.offsets = PackedFloat32Array([0.0, 0.16, 0.48, 1.0])
	_glow.gradient.colors = PackedColorArray([Color.WHITE, Color(1, 1, 1, 0.57), Color(1, 1, 1, 0.16), Color.TRANSPARENT])
	_glow.fill = GradientTexture2D.FILL_RADIAL
	_glow.fill_from = Vector2(0.5, 0.5)
	_glow.fill_to = Vector2(1, 0.5)
	_glow.width = 192
	_glow.height = 192
	add_child(_slot)
	_slot.clip_contents = true
	_slot.mouse_filter = MOUSE_FILTER_IGNORE
	_slot.size = Vector2(784, 399)
	_slot.add_child(_ticket)
	_ticket.size = _slot.size
	var lip := ColorRect.new()
	_slot.add_child(lip)
	lip.size = Vector2(784, 18)
	lip.color = Color(0.08, 0.03, 0.01, 0.39)
	add_child(_wash)
	_wash.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_wash.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(_score)
	add_child(_skip)
	_skip.text = "跳過　Esc"
	_skip.pressed.connect(skip_requested.emit)
	_skip.focus_mode = FOCUS_NONE
	_skip.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	_skip.add_theme_font_size_override("font_size", 14)
	_skip.add_theme_color_override("font_color", Color("ffedc1"))
	_skip.add_theme_color_override("font_hover_color", Color.WHITE)
	_skip.add_theme_color_override("font_pressed_color", Color("ffcc85"))
	for style in ["normal", "hover", "pressed"]:
		var box := StyleBoxFlat.new()
		box.bg_color = Color(0.02, 0.03, 0.04, 0.58 if style == "normal" else 0.88)
		box.set_corner_radius_all(4)
		_skip.add_theme_stylebox_override(style, box)
	_skip.set_anchors_and_offsets_preset(PRESET_BOTTOM_RIGHT)
	_skip.offset_left = -112
	_skip.offset_right = -16
	_skip.offset_top = -46
	_skip.offset_bottom = -14
	resized.connect(_layout_shot)


func play(sentence: String, motion: int) -> void:
	# 只在終幕載入這一組貼圖。回首頁會釋放，存檔與戰報不依賴播放是否完成。
	_press = load("res://assets/ending/press.png")
	_dawn = load("res://assets/ending/dawn.png")
	_train = load("res://assets/ending/train.png")
	_score.stream = load("res://assets/ending/return.ogg")
	_ticket.sentence = sentence
	_ticket.stamped = false
	_ticket.queue_redraw()
	_motion = motion
	elapsed = 0.0
	playing = true
	show()
	_skip.show()
	_layout_shot()
	_score.play()


func advance(delta: float) -> void:
	if not playing:
		return
	elapsed = minf(elapsed + delta, DURATION)
	if elapsed >= STAMP and not _ticket.stamped:
		_ticket.stamped = true
		_ticket.queue_redraw()
	_layout_shot()


func finish() -> void:
	playing = false
	elapsed = DURATION
	_skip.hide()
	_score.stop()
	_score.stream = null
	_press = null
	_train = null
	_layout_shot()


func reset() -> void:
	playing = false
	hide()
	_score.stop()
	_score.stream = null
	_press = null
	_train = null
	_dawn = null
	queue_redraw()


func _layout_shot() -> void:
	if not visible:
		return
	var first := elapsed < CUT
	var full := _motion == 2
	var base := minf(size.y / 866.0, maxf(size.x / ART.x, size.y / ART.y))
	var zoom := 1.0
	if full:
		zoom += 0.09 * smoothstep(0.0, 5.0, elapsed) if first else 0.17 * (1.0 - smoothstep(CUT, DURATION, elapsed))
	_zoom = base * zoom
	_origin = (size - ART * _zoom) * 0.5
	if first and full:
		var thump := maxf(0.0, elapsed - STAMP)
		_origin.y += 7.0 * sin(78.0 * thump) * exp(-18.0 * thump)
	_slot.visible = first
	if first:
		_slot.scale = Vector2.ONE * _zoom
		_slot.position = _origin + SLOT * _zoom
		var feed := smoothstep(0.68, 2.34, elapsed) * 13.0
		if full:
			feed = floorf(feed) + smoothstep(0.0, 0.77, fposmod(feed, 1.0))
		_ticket.position.y = lerpf(-355, 1, feed / 13.0)
	var light := smoothstep(4.83, CUT, elapsed) * (1.0 - smoothstep(CUT, 6.36, elapsed))
	_wash.color = Color("ffeaba") if _motion else Color("161a20")
	_wash.color.a = light
	_skip.modulate.a = smoothstep(0.4, 1.2, elapsed) * (1.0 - smoothstep(10.3, 11.2, elapsed))
	_skip.visible = playing and _skip.modulate.a > 0.0
	queue_redraw()


func _halo(p: Vector2, radius: Vector2, color: Color) -> void:
	draw_texture_rect(_glow, Rect2(p - radius, radius * 2), false, color)


func _draw() -> void:
	if not visible or not _dawn:
		return
	draw_rect(Rect2(Vector2.ZERO, size), Color("100e13"))
	draw_set_transform(_origin, 0, Vector2.ONE * _zoom)
	if elapsed < CUT:
		_machine()
	else:
		_valley()
	draw_set_transform(Vector2.ZERO)


func _machine() -> void:
	var t := elapsed
	var lit := lerpf(0.22, 1, smoothstep(0.0, 0.7, t))
	draw_texture(_press, Vector2.ZERO, Color(lit, lit, lit))
	for x in [520, 1152]:
		var strength := 0.18 + 0.39 * smoothstep(0.44, 0.76, t)
		if _motion:
			for bell: float in BELLS:
				if t >= bell:
					strength += 0.48 * exp(-5.0 * (t - bell))
		_halo(Vector2(x, 255), Vector2(130, 120), Color(1.0, 0.43, 0.05, strength))
		_halo(Vector2(x, 255), Vector2(36, 39), Color(1, 0.95, 0.51, strength))
	var heat := smoothstep(0.2, 0.75, t) * (1.0 - 0.75 * smoothstep(2.25, 2.69, t))
	_halo(Vector2(836, 381), Vector2(540, 41), Color(1.0, 0.49, 0.09, heat))
	if _motion == 2:
		# 三聲進站鈴依次喚醒輪徽。金屑從出票口逸出，速度受重力和阻力影響。
		for bell: float in BELLS:
			var age := t - bell
			if age >= 0.0 and age < 0.85:
				var fade := pow(1.0 - age / 0.85, 2)
				_halo(Vector2(836, 200), Vector2(415, 202), Color(1.0, 0.62, 0.17, 0.6 * fade))
				draw_arc(Vector2(836, 200), 71.0 + age * 155.0, 0, TAU, 100, Color(1.0, 0.84, 0.4, fade), 2.0, true)
		for i in 85:
			var age := t - STAMP - (i % 7) * 0.025
			if age < 0 or age > 1.8:
				continue
			var side := 1 if i % 2 else -1
			var pos := Vector2(836 + side * (401 + (90 + i % 11 * 27) * (1 - exp(-age * 1.9))),
				384 - (98 + i % 13 * 31) * age + 298 * age * age)
			draw_circle(pos, 1.1 + i % 3, Color(1, 0.74, 0.31, (1.0 - age / 1.8) * 0.84))


func _valley() -> void:
	var t := elapsed
	draw_texture(_dawn, Vector2.ZERO)
	if _motion == 2:
		# 山腹的晨霧與飛鳥分層移動，不改動橋面、天際線或遠山的輪廓。
		for i in 8:
			var x := fposmod(i * 379.0 + t * (6 + i % 3 * 5), 2090.0) - 209.0
			_halo(Vector2(x, 392 + sin(i * 13.7) * 38), Vector2(305, 43), Color(1, 0.94, 0.8, 0.19))
		for i in 7:
			var p := Vector2(1650 - (t - 5.6) * 143 + i * 51, 255 - (t - 5.6) * 14 + sin(i * 4.1) * 44)
			var flap := sin(t * (6.0 + i * 0.3) + i) * 5
			var span := 7 + i % 4
			draw_polyline(PackedVector2Array([p + Vector2(-span, flap), p + Vector2(-4, -2), p,
				p + Vector2(4, -2), p + Vector2(span, flap * 0.84)]), Color("4b3f47"), 2.0, true)
	if playing:
		# 素材車輪底緣 y=504。沿橋面等速通過，鏡頭緩慢向後拉。
		var journey := (t - 5.53) / 7.9
		var ratio := 0.35
		var length := _train.get_width() * ratio
		var front := lerpf(-22.0, ART.x + length + 22, journey)
		var corner := Vector2(front - length, TRACK_Y - 504 * ratio)
		draw_rect(Rect2(corner.x + 18, TRACK_Y - 3, length - 38, 5), Color(0.09, 0.04, 0.02, 0.50))
		draw_texture_rect(_train, Rect2(corner, _train.get_size() * ratio), false)
		_halo(corner + Vector2(2100, 402) * ratio, Vector2(73, 30), Color(1.0, 0.74, 0.25, 0.73))
		_halo(corner + Vector2(60, 403) * ratio, Vector2(19, 14), Color(1, 0.12, 0.03, 0.71))
		if _motion == 2:
			for i in 48:
				var drift := fposmod(t * 0.62 + i * 0.127, 1.0)
				var at := Vector2(front - 89 - drift * 530, TRACK_Y - 85 - drift * (60 + i % 8 * 9))
				_halo(at, Vector2(46, 18) * (0.41 + drift), Color(1, 0.91, 0.80, 0.14 * sin(PI * drift)))
	_halo(Vector2(1140, 300), Vector2(323, 243), Color(1, 0.81, 0.46, 0.33))
	if _motion == 2:
		for i in 26:
			var p := Vector2(1115 + 59 * sin(i * 7.73), 678 + i * 9)
			draw_line(p, p + Vector2(7 + i % 13, 0), Color(1, 1, 0.81, 0.44 + 0.4 * sin(t * 4 + i)), 2.0)
	if playing:
		var alpha := smoothstep(9.4, 10.7, t) * (1.0 - smoothstep(13.3, DURATION, t))
		_halo(Vector2(836, 803), Vector2(580, 150), Color(0.03, 0.04, 0.08, 0.95 * alpha))
		var end_text := "天亮了。這一站，回家。"
		var font := get_theme_font("font", "Heading")
		draw_string_outline(font, Vector2(0, 818), end_text, HORIZONTAL_ALIGNMENT_CENTER, ART.x, 42, 7, Color(0.1, 0.05, 0.02, 0.78 * alpha))
		draw_string(font, Vector2(0, 818), end_text, HORIZONTAL_ALIGNMENT_CENTER, ART.x, 42, Color(1, 0.95, 0.8, alpha))
