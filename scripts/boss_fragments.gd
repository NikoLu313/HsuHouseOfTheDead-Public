extends Control

# 按受擊原畫對齊碎片起點。以 960×600 的座標描述每次命中，不消耗抽題亂數。
const Model := preload("res://scripts/level_game.gd")
enum { TICKET, SPARK, SHARD, BUBBLE, PETAL, TYPE }
const IMPACTS := {
	"ticket_maw": [TICKET, Vector2(535, 346), Color("ffd08a")],
	"signal_chief": [SPARK, Vector2(380, 288), Color("ffac52")],
	"midnight_master": [SHARD, Vector2(483, 234), Color("ffe2a0")],
	"wolf_king": [SPARK, Vector2(523, 331), Color("ffd290")],
	"countess": [SHARD, Vector2(455, 337), Color("fde6e1")],
	"blood_duke": [PETAL, Vector2(490, 244), Color("e14c44")],
	"anchor_captain": [BUBBLE, Vector2(409, 312), Color("abefe8")],
	"tide_diva": [BUBBLE, Vector2(496, 351), Color("e4baff")],
	"lamp_keeper": [BUBBLE, Vector2(247, 278), Color("b7ffb7")],
	"soul_lantern": [SPARK, Vector2(499, 330), Color("ffa251")],
	"shadow_cutter": [TICKET, Vector2(448, 263), Color("edd4a5")],
	"vermilion_palanquin": [PETAL, Vector2(482, 229), Color("f24e32")],
	"type_picker": [TYPE, Vector2(393, 276), Color("ffdfa5")],
	"four_arm": [TYPE, Vector2(490, 278), Color("e2bf78")],
	"final_press": [SPARK, Vector2(473, 316), Color("ffb437")],
}

var _impact: Array
var _age := 0.0


func _init() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	visible = false


func present(game: Model, mode: int) -> void:
	visible = mode == 2 and game.boss_phase == "hurt"
	if visible:
		_impact = IMPACTS[game.boss_id]
		var duration := 1.8 if game.boss_id == "final_press" and game.boss_hp == 0 else Model.BOSS_HURT_TIME
		_age = duration - game.boss_phase_left
		visible = _age < Model.BOSS_HURT_TIME
		queue_redraw()


func _draw() -> void:
	if _impact.is_empty():
		return
	var kind: int = _impact[0]
	var source: Vector2 = _impact[1]
	var scale_px := maxf(size.x / 960.0, size.y / 600.0)
	for i in (18 if kind == SPARK else 10):
		var t := _age - float(i % 4) * 0.016
		if t <= 0.0:
			continue
		var side := -1.0 if i % 2 else 1.0
		var speed := 0.7 + 0.5 * sin(i * 8.93)
		var velocity := Vector2(side * (128.0 + 302.0 * speed), -98.0 - 300.0 * absf(cos(i * 5.7)))
		var point := source + velocity * t + Vector2.DOWN * 495.0 * t * t
		var angle := velocity.angle() + 0.5 * side * t
		var radius := 0.65 + 0.45 * speed
		if kind == BUBBLE:
			point = source + Vector2(velocity.x * t * 0.68 + 6.0 * sin(t * 13.0 + i), velocity.y * t * 0.79)
			angle = 0.0
		elif kind != SPARK:
			angle += i * 2.4 + t * side * (5.0 + speed * 7.0)
			radius *= 0.74 + 0.28 * sin(t * 11.0 + i)
		var color: Color = _impact[2]
		color.a = (1.0 - smoothstep(0.28, 0.67, _age)) * 0.91
		draw_set_transform(size * 0.5 + (point - Vector2(480, 300)) * scale_px, angle, Vector2.ONE * scale_px * radius)
		_piece(kind, color)


func _piece(kind: int, color: Color) -> void:
	var dark := color.darkened(0.68)
	match kind:
		SPARK:
			draw_line(Vector2(-23, 0), Vector2.ZERO, Color(color, color.a * 0.24), 3.0, true)
			draw_line(Vector2(-13, 0), Vector2.ZERO, color, 1.3, true)
			draw_circle(Vector2.ZERO, 1.2, color.lightened(0.6))
		TICKET:
			draw_rect(Rect2(-15, -7, 30, 14), color)
			draw_rect(Rect2(-13, -5, 26, 10), dark, false, 0.9)
			draw_line(Vector2(-6, -5), Vector2(-6, 5), dark, 1.0)
			draw_circle(Vector2(8, 0), 2.1, dark)
		SHARD:
			draw_colored_polygon(PackedVector2Array([Vector2(-13, -4), Vector2(5, 5), Vector2(11, -2)]), Color(color, color.a * 0.6))
			draw_line(Vector2(-13, -4), Vector2(5, 5), color, 1.4, true)
		BUBBLE:
			draw_arc(Vector2.ZERO, 5.0, 0.0, TAU, 15, Color(color, color.a * 0.56), 1.0, true)
			draw_arc(Vector2.ZERO, 3.4, 3.6, 4.8, 6, color, 1.4, true)
		PETAL:
			draw_colored_polygon(PackedVector2Array([Vector2(-11, 0), Vector2(-1, -6), Vector2(7, -5), Vector2(8, 2), Vector2(1, 4)]), color)
			draw_line(Vector2(-11, 0), Vector2(6, -3), color.lightened(0.44), 1.0, true)
		TYPE:
			draw_rect(Rect2(-7, -6, 14, 15), dark)
			draw_rect(Rect2(-7, -8, 14, 13), color)
			draw_rect(Rect2(-4, -6, 8, 8), dark, false, 1.5)
			draw_line(Vector2(0, -7), Vector2(0, 4), dark, 1.6)
