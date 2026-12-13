extends Control

# 按受擊原畫對齊碎片起點。預設座標為 960×600，不消耗抽題亂數。
const Model := preload("res://scripts/level_game.gd")
enum { TICKET, SPARK, SHARD, BUBBLE, PETAL, TYPE, PAPER }
# 剪影匠和站長以受擊原畫座標定位，隨畫框裁切和鏡頭退讓換算。
const PAPER_GAPS := [Vector2(574, 416), Vector2(690, 446), Vector2(912, 347), Vector2(723, 325)]
const SCRAPS := [
	[Vector2(-9,-2), Vector2(-3,-1), Vector2(0,-4), Vector2(5,-3), Vector2(8,1), Vector2(1,2), Vector2(-3,4)],
	[Vector2(-6,2), Vector2(-4,-4), Vector2(1,-1), Vector2(10,-2), Vector2(3,2), Vector2(1,1), Vector2(-2,4)],
	[Vector2(-8,0), Vector2(-2,-2), Vector2(4,-5), Vector2(3,-2), Vector2(7,2), Vector2(0,3), Vector2(-2,1)],
]
const IMPACTS := {
	"ticket_maw": [TICKET, Vector2(535, 346), Color("ffd08a")],
	"signal_chief": [SPARK, Vector2(380, 288), Color("ffac52")],
	"midnight_master": [SHARD, Vector2(463, 198), Color("ffe2a0")],
	"wolf_king": [SPARK, Vector2(523, 331), Color("ffd290")],
	"countess": [SHARD, Vector2(455, 337), Color("fde6e1")],
	"blood_duke": [PETAL, Vector2(490, 244), Color("e14c44")],
	"anchor_captain": [BUBBLE, Vector2(409, 312), Color("abefe8")],
	"tide_diva": [BUBBLE, Vector2(496, 351), Color("e4baff")],
	"lamp_keeper": [BUBBLE, Vector2(247, 278), Color("b7ffb7")],
	"soul_lantern": [SPARK, Vector2(499, 330), Color("ffa251")],
	"shadow_cutter": [PAPER, Vector2.ZERO, Color("edbf89")],
	"vermilion_palanquin": [PETAL, Vector2(482, 229), Color("f24e32")],
	"type_picker": [TYPE, Vector2(393, 276), Color("ffdfa5")],
	"four_arm": [TYPE, Vector2(490, 278), Color("e2bf78")],
	"final_press": [SPARK, Vector2(473, 316), Color("ffb437")],
}

var _impact: Array
var _age := 0.0
var _origin := Vector2.ZERO


func _init() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	visible = false


func present(game: Model, mode: int, portrait: TextureRect) -> void:
	visible = mode == 2 and game.boss_phase == "hurt"
	if visible:
		_impact = IMPACTS[game.boss_id]
		var duration := 1.8 if game.boss_id == "final_press" and game.boss_hp == 0 else Model.BOSS_HURT_TIME
		_age = duration - game.boss_phase_left
		visible = _age < Model.BOSS_HURT_TIME
		if game.boss_id in ["shadow_cutter", "midnight_master"]:
			var point: Vector2 = _impact[1]
			if game.boss_id == "shadow_cutter":
				point = PAPER_GAPS[Model.BOSS_MAX_HP - game.boss_hp - 1]
			var art := portrait.texture.get_size()
			var fit := portrait.size / art
			var local := portrait.size * 0.5 + (point - art * 0.5) * maxf(fit.x, fit.y)
			_origin = portrait.get_transform() * local
		else:
			var point: Vector2 = _impact[1]
			_origin = size * 0.5 + (point - Vector2(480, 300)) * maxf(size.x / 960.0, size.y / 600.0)
		queue_redraw()


func _draw() -> void:
	if _impact.is_empty():
		return
	var kind: int = _impact[0]
	var scale_px := maxf(size.x / 960.0, size.y / 600.0)
	if kind == PAPER:
		_paper_scraps(scale_px)
		return
	for i in (18 if kind == SPARK else 10):
		var t := _age - float(i % 4) * 0.016
		if t <= 0.0:
			continue
		var side := -1.0 if i % 2 else 1.0
		var speed := 0.7 + 0.5 * sin(i * 8.93)
		var velocity := Vector2(side * (128.0 + 302.0 * speed), -98.0 - 300.0 * absf(cos(i * 5.7)))
		var drift := velocity * t + Vector2.DOWN * 495.0 * t * t
		var angle := velocity.angle() + 0.5 * side * t
		var radius := 0.65 + 0.45 * speed
		if kind == BUBBLE:
			drift = Vector2(velocity.x * t * 0.68 + 6.0 * sin(t * 13.0 + i), velocity.y * t * 0.79)
			angle = 0.0
		elif kind != SPARK:
			angle += i * 2.4 + t * side * (5.0 + speed * 7.0)
			radius *= 0.74 + 0.28 * sin(t * 11.0 + i)
		var color: Color = _impact[2]
		color.a = (1.0 - smoothstep(0.28, 0.67, _age)) * 0.91
		draw_set_transform(_origin + drift * scale_px, angle, Vector2.ONE * scale_px * radius)
		_piece(kind, color)


func _paper_scraps(scale_px: float) -> void:
	# 裂縫張開才飄出紙屑。紙背較暗，翻到側面只露出薄邊。
	for i in 6:
		var t := _age - (0.235 + 0.028 * i)
		if t <= 0.0:
			continue
		var side := -1.0 if i % 2 else 1.0
		var wind := 7.0 * sin(t * 15.0 + i) * smoothstep(0.0, 0.18, t)
		var drift := Vector2(side * (68.0 + 15.0 * i) * t + wind, t * (394.0 * t - 117.0 + 16.0 * i))
		var roll := sin(t * (13.0 + i) + i * 2.7)
		var color: Color = _impact[2]
		color = color.darkened(0.26 - 0.26 * roll)
		color.a = smoothstep(0.0, 0.04, t) * (1.0 - smoothstep(0.47, 0.70, _age))
		var shape := Vector2(1.0, 0.16 + 0.84 * absf(roll)) * (0.98 - 0.084 * i)
		draw_set_transform(_origin + drift * scale_px, i * 2.4 + t * side * 6.2, shape * scale_px)
		var scrap := PackedVector2Array(SCRAPS[i % SCRAPS.size()])
		draw_colored_polygon(scrap, color)
		draw_line(scrap[1], scrap[2], color.lightened(0.49), 0.7, true)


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
