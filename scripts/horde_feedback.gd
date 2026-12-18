extends Control

# Only HUD coordinates and elapsed time. Cosmetic effects must not consume gameplay RNG.
const MINT := Color("80ffbb")
const GOLD := Color("ffbf48")
const RED := Color("ff632e")
var bursts: Array[Dictionary] = []
var heal_age := 2.0
var remaining := 0
var motion := 2


func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)


func reset() -> void:
	bursts.clear()
	heal_age = 2.0
	remaining = 0
	queue_redraw()


func update_count(count: int) -> void:
	if count != remaining:
		remaining = count
		queue_redraw()


func burst(plate: Control, healing: bool, nearest: bool) -> void:
	var color: Color = plate.get_node("Pointer").color
	if plate.theme_type_variation == &"WarningPlate":
		color = RED
	elif nearest:
		color = GOLD
	bursts.append({"age": 0.0, "box": plate.get_rect(), "ink": color,
		"word": plate.get_node("%Word").text, "heal": healing})
	queue_redraw()


func advance(delta: float) -> void:
	if bursts.is_empty() and heal_age >= 1.2:
		return
	heal_age += delta
	for i in range(bursts.size() - 1, -1, -1):
		bursts[i].age += delta
		if motion == 0 or bursts[i].age >= (0.55 if motion == 2 else 0.25):
			bursts.remove_at(i)
	queue_redraw()


func _draw() -> void:
	if heal_age < 0.5 and motion == 2:
		for n in 28:
			var shade := Color(MINT, 0.36 * pow(1.0 - n / 28.0, 2) * (1.0 - heal_age * 2))
			draw_rect(Rect2(Vector2.ZERO, size).grow(-n * 2.0), shade, false, 2.0)
	for item in bursts:
		_draw_burst(item)
	if remaining > 0:
		_caption("♥ 再擊退 %d 隻回血" % remaining, size.y - 128, 17, 1.0)
	if heal_age < 1.2:
		var rise := 22.0 * smoothstep(0.0, 0.7, heal_age) if motion == 2 else 0.0
		_caption("♥ 體力 +1", size.y - 138 - rise, 28, 1.0 - smoothstep(0.8, 1.2, heal_age))


func _caption(text: String, y: float, px: int, alpha: float) -> void:
	var font := get_theme_default_font()
	var bounds := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px)
	var rect := Rect2((Vector2(size.x, y * 2) - bounds) * 0.5, bounds).grow_individual(12, 3, 12, 3)
	draw_rect(rect, Color(0.015, 0.095, 0.075, alpha * 0.93))
	draw_rect(rect, Color(MINT, alpha * 0.8), false, 1.0)
	draw_string(font, rect.position + Vector2(12, 3 + font.get_ascent(px)), text,
		HORIZONTAL_ALIGNMENT_LEFT, -1, px, Color(MINT, alpha))


func _draw_burst(item: Dictionary) -> void:
	var box: Rect2 = item.box
	var center := box.get_center()
	var age: float = item.age
	var full := motion == 2
	var t := age / (0.55 if full else 0.25)
	var alpha := 1.0 - smoothstep(0.4, 1.0, t)
	var ink: Color = item.ink
	if age < 0.16:
		var fade := 1.0 - smoothstep(0.06, 0.16, age)
		draw_rect(box, Color(0.08, 0.05, 0.03, 0.82 * fade))
		if full and age < 0.08:
			draw_rect(box.grow(2), Color(1, 1, 0.9, 1.0 - age / 0.08), false, 5.0)
		draw_string(get_theme_default_font(), box.position + Vector2(0, box.size.y * 0.5 + 9),
			item.word, HORIZONTAL_ALIGNMENT_CENTER, box.size.x, 23, Color(Color.WHITE, fade))
	var travel := 1.0 - pow(1.0 - t, 3.0)
	for i in (20 if full else 10):
		var angle := i * TAU / (20 if full else 10)
		var dir := Vector2.from_angle(angle)
		var edge := dir / maxf(absf(dir.x), absf(dir.y)) * box.size * 0.5
		var point := center + edge + dir * travel * (35 + i * 11 % 21 if full else 9)
		var axis := dir.rotated(PI * 0.5 + t * (2.5 if i % 2 else -2.5))
		var tint := ink.lerp(Color.WHITE, 0.68 if i % 3 == 0 else 0.1)
		var span := axis * (4 + i % 5) * (1.0 - t * 0.55)
		draw_line(point - span, point + span, Color(ink.darkened(0.65), alpha), 6, true)
		draw_line(point - span, point + span, Color(tint, alpha), 3.5, true)
		if item.heal and full:
			var spark := center + dir * travel * (56 + i * 13 % 40) + Vector2.UP * t * 42
			draw_circle(spark, 5, Color(MINT, alpha * 0.35))
			draw_circle(spark, 2.5, Color(MINT, alpha))
