extends Node3D

const Campaign := preload("res://scripts/campaign.gd")
const Fragments := preload("res://scripts/creature_fragments.gd")
const HIT_SECONDS := 0.21
const WINDUP_SECONDS := 1.25
const STRIKE_SECONDS := 0.26
const HORDE_RUSH := 2.25
const HORDE_READY := 1.5
const HORDE_STRIKE := preload("res://scripts/endless_horde.gd").STRIKE_SECONDS
const FALL_SECONDS := 0.58
const SOLE_MARGIN := 4.0 # 以原圖底部往上四像素為接地線。
const PREVIEW_WALK := 1.5
const PREVIEW_WINDUP := 3.3
const PREVIEW_HIT := PREVIEW_WINDUP + WINDUP_SECONDS
const PREVIEW_FALL := PREVIEW_HIT + 0.73
const PREVIEW_END := PREVIEW_FALL + FALL_SECONDS
# 一般怪各用 13 × 2 格的圖集。每格 176px，接地線 y=172，懸空動作另留高度。
const MOB_WALK := 4
const MOB_READY := 12
const MOB_REACH := 15
const MOB_HIT := 18
const MOB_FALL := 21
const MOB_IDLE := [0, 1, 2, 2, 1, 3]

# 未鏡像圖集中的頭頂、帽沿、橫桿或面板。走路和待機各固定一點，預警與撲擊按原畫重心定位。
# 每列依序是走路、待機、預警 12–14、出手 15–17，單位為原圖像素。
const HEADS := {
	# 車站
	"ticket_punch": [Vector2i(90, 29), Vector2i(95, 33), Vector2i(102, 41), Vector2i(81, 31), Vector2i(87, 47), Vector2i(100, 35), Vector2i(91, 37), Vector2i(102, 47)],
	"guard": [Vector2i(102, 17), Vector2i(101, 17), Vector2i(106, 17), Vector2i(114, 31), Vector2i(121, 50), Vector2i(106, 33), Vector2i(116, 41), Vector2i(121, 48)],
	"porter": [Vector2i(46, 16), Vector2i(49, 17), Vector2i(40, 32), Vector2i(33, 32), Vector2i(37, 50), Vector2i(50, 37), Vector2i(57, 58), Vector2i(43, 39)],
	"whistle": [Vector2i(110, 19), Vector2i(100, 15), Vector2i(104, 21), Vector2i(106, 25), Vector2i(112, 40), Vector2i(109, 37), Vector2i(108, 33), Vector2i(107, 31)],
	"signal": [Vector2i(83, 20), Vector2i(87, 26), Vector2i(84, 27), Vector2i(85, 30), Vector2i(94, 47), Vector2i(83, 35), Vector2i(77, 31), Vector2i(77, 29)],
	"door_puppet": [Vector2i(89, 54), Vector2i(89, 55), Vector2i(89, 60), Vector2i(88, 61), Vector2i(98, 87), Vector2i(84, 59), Vector2i(94, 60), Vector2i(100, 63)],
	"stoker": [Vector2i(84, 37), Vector2i(84, 40), Vector2i(93, 48), Vector2i(66, 41), Vector2i(91, 62), Vector2i(86, 49), Vector2i(83, 69), Vector2i(65, 53)],
	"rack_imp": [Vector2i(100, 50), Vector2i(99, 49), Vector2i(100, 60), Vector2i(99, 53), Vector2i(104, 71), Vector2i(106, 48), Vector2i(109, 37), Vector2i(112, 51)],
	"abacus": [Vector2i(96, 30), Vector2i(93, 31), Vector2i(96, 40), Vector2i(80, 38), Vector2i(106, 58), Vector2i(98, 39), Vector2i(99, 39), Vector2i(85, 41)],
	"flip_board": [Vector2i(99, 61), Vector2i(101, 68), Vector2i(101, 74), Vector2i(101, 85), Vector2i(99, 100), Vector2i(104, 66), Vector2i(100, 63), Vector2i(97, 70)],
	"lost_property": [Vector2i(104, 31), Vector2i(107, 34), Vector2i(101, 38), Vector2i(105, 43), Vector2i(109, 55), Vector2i(110, 39), Vector2i(93, 44), Vector2i(101, 42)],
	"stamp_clerk": [Vector2i(93, 28), Vector2i(89, 27), Vector2i(84, 30), Vector2i(82, 30), Vector2i(111, 52), Vector2i(83, 35), Vector2i(92, 30), Vector2i(99, 43)],
	# 古堡
	"hound": [Vector2i(123, 73), Vector2i(119, 66), Vector2i(119, 85), Vector2i(120, 100), Vector2i(117, 111), Vector2i(127, 51), Vector2i(128, 78), Vector2i(126, 76)],
	"trapper": [Vector2i(102, 61), Vector2i(99, 62), Vector2i(92, 58), Vector2i(98, 60), Vector2i(107, 82), Vector2i(94, 73), Vector2i(94, 76), Vector2i(104, 82)],
	"archer": [Vector2i(110, 48), Vector2i(101, 48), Vector2i(100, 56), Vector2i(89, 51), Vector2i(113, 74), Vector2i(122, 68), Vector2i(118, 62), Vector2i(128, 68)],
	"raven_keeper": [Vector2i(104, 16), Vector2i(98, 13), Vector2i(104, 27), Vector2i(108, 32), Vector2i(115, 47), Vector2i(105, 19), Vector2i(107, 21), Vector2i(106, 24)],
	"footman": [Vector2i(102, 42), Vector2i(102, 43), Vector2i(103, 44), Vector2i(98, 45), Vector2i(89, 48), Vector2i(114, 62), Vector2i(92, 65), Vector2i(97, 74)],
	"candle_dancer": [Vector2i(92, 16), Vector2i(96, 15), Vector2i(91, 22), Vector2i(91, 46), Vector2i(58, 39), Vector2i(98, 19), Vector2i(74, 10), Vector2i(90, 36)],
	"hoop_spider": [Vector2i(91, 43), Vector2i(94, 46), Vector2i(91, 54), Vector2i(91, 74), Vector2i(76, 51), Vector2i(79, 48), Vector2i(61, 55), Vector2i(78, 60)],
	"mirror_wraith": [Vector2i(103, 14), Vector2i(101, 16), Vector2i(101, 22), Vector2i(107, 38), Vector2i(115, 63), Vector2i(111, 42), Vector2i(117, 46), Vector2i(119, 56)],
	"bat_monk": [Vector2i(89, 16), Vector2i(89, 16), Vector2i(89, 16), Vector2i(89, 16), Vector2i(89, 16), Vector2i(89, 16), Vector2i(89, 16), Vector2i(89, 16)],
	"bell_bearer": [Vector2i(103, 23), Vector2i(102, 26), Vector2i(101, 29), Vector2i(99, 33), Vector2i(104, 45), Vector2i(99, 40), Vector2i(92, 39), Vector2i(95, 59)],
	"gargoyle": [Vector2i(114, 19), Vector2i(114, 21), Vector2i(116, 41), Vector2i(115, 27), Vector2i(114, 27), Vector2i(114, 28), Vector2i(112, 22), Vector2i(114, 36)],
	"clock_owl": [Vector2i(111, 39), Vector2i(111, 41), Vector2i(116, 57), Vector2i(118, 67), Vector2i(123, 84), Vector2i(122, 54), Vector2i(123, 29), Vector2i(125, 79)],
	# 深海
	"crab_sailor": [Vector2i(111, 41), Vector2i(102, 46), Vector2i(114, 67), Vector2i(115, 79), Vector2i(106, 64), Vector2i(104, 57), Vector2i(90, 57), Vector2i(100, 66)],
	"buoy_watch": [Vector2i(107, 45), Vector2i(103, 48), Vector2i(115, 66), Vector2i(116, 69), Vector2i(126, 76), Vector2i(120, 73), Vector2i(122, 75), Vector2i(116, 86)],
	"net_vendor": [Vector2i(99, 47), Vector2i(97, 51), Vector2i(98, 50), Vector2i(90, 46), Vector2i(92, 46), Vector2i(100, 52), Vector2i(98, 57), Vector2i(96, 66)],
	"oyster_monger": [Vector2i(124, 39), Vector2i(123, 25), Vector2i(122, 48), Vector2i(123, 55), Vector2i(124, 76), Vector2i(136, 60), Vector2i(143, 70), Vector2i(146, 75)],
	"shell_fiddler": [Vector2i(87, 30), Vector2i(83, 30), Vector2i(89, 36), Vector2i(79, 37), Vector2i(83, 31), Vector2i(88, 36), Vector2i(94, 39), Vector2i(87, 39)],
	"jelly_puppet": [Vector2i(88, 16), Vector2i(88, 16), Vector2i(88, 16), Vector2i(88, 16), Vector2i(88, 16), Vector2i(88, 16), Vector2i(88, 16), Vector2i(88, 16)],
	"hollow_diver": [Vector2i(104, 23), Vector2i(104, 29), Vector2i(99, 35), Vector2i(104, 55), Vector2i(117, 34), Vector2i(110, 34), Vector2i(107, 34), Vector2i(102, 38)],
	"conch_singer": [Vector2i(121, 17), Vector2i(110, 8), Vector2i(118, 21), Vector2i(115, 26), Vector2i(123, 35), Vector2i(115, 31), Vector2i(106, 37), Vector2i(117, 44)],
	"angler": [Vector2i(114, 41), Vector2i(115, 33), Vector2i(120, 53), Vector2i(120, 43), Vector2i(118, 31), Vector2i(117, 37), Vector2i(126, 34), Vector2i(126, 39)],
	"shell_guard": [Vector2i(95, 50), Vector2i(95, 51), Vector2i(98, 55), Vector2i(94, 64), Vector2i(102, 71), Vector2i(104, 66), Vector2i(112, 67), Vector2i(118, 71)],
	"glass_crawler": [Vector2i(110, 68), Vector2i(108, 63), Vector2i(108, 74), Vector2i(110, 87), Vector2i(110, 96), Vector2i(94, 55), Vector2i(95, 55), Vector2i(103, 83)],
	"fresnel_crab": [Vector2i(56, 54), Vector2i(57, 54), Vector2i(54, 62), Vector2i(56, 63), Vector2i(54, 69), Vector2i(43, 69), Vector2i(44, 66), Vector2i(46, 63)],
	# 紙城
	"paper_attendant": [Vector2i(85, 10), Vector2i(85, 8), Vector2i(86, 11), Vector2i(84, 14), Vector2i(84, 12), Vector2i(78, 16), Vector2i(79, 14), Vector2i(80, 13)],
	"lantern_fish": [Vector2i(93, 51), Vector2i(92, 61), Vector2i(92, 69), Vector2i(87, 57), Vector2i(91, 38), Vector2i(90, 66), Vector2i(89, 61), Vector2i(89, 64)],
	"straw_ghost": [Vector2i(94, 11), Vector2i(91, 11), Vector2i(88, 11), Vector2i(80, 8), Vector2i(83, 3), Vector2i(105, 31), Vector2i(96, 26), Vector2i(91, 19)],
	"geta_boat": [Vector2i(89, 68), Vector2i(88, 70), Vector2i(86, 74), Vector2i(85, 66), Vector2i(86, 61), Vector2i(84, 79), Vector2i(89, 90), Vector2i(85, 73)],
	"hopping_corpse": [Vector2i(83, 5), Vector2i(91, 7), Vector2i(97, 32), Vector2i(111, 52), Vector2i(68, 31), Vector2i(82, 19), Vector2i(86, 22), Vector2i(94, 35)],
	"string_doll": [Vector2i(92, 13), Vector2i(93, 8), Vector2i(90, 13), Vector2i(89, 14), Vector2i(95, 11), Vector2i(89, 16), Vector2i(92, 20), Vector2i(101, 35)],
	"bamboo_hound": [Vector2i(126, 36), Vector2i(135, 13), Vector2i(123, 58), Vector2i(118, 63), Vector2i(127, 75), Vector2i(118, 34), Vector2i(115, 25), Vector2i(120, 67)],
	"umbrella_granny": [Vector2i(117, 32), Vector2i(114, 30), Vector2i(98, 28), Vector2i(98, 32), Vector2i(101, 33), Vector2i(116, 28), Vector2i(107, 27), Vector2i(110, 27)],
	"red_sleeve": [Vector2i(100, 13), Vector2i(96, 14), Vector2i(104, 18), Vector2i(114, 19), Vector2i(128, 24), Vector2i(100, 22), Vector2i(99, 26), Vector2i(99, 30)],
	"ash_ghost": [Vector2i(108, 27), Vector2i(105, 34), Vector2i(108, 45), Vector2i(108, 45), Vector2i(107, 44), Vector2i(110, 42), Vector2i(101, 37), Vector2i(98, 44)],
	"drum_child": [Vector2i(92, 13), Vector2i(93, 18), Vector2i(94, 27), Vector2i(92, 21), Vector2i(90, 14), Vector2i(97, 23), Vector2i(97, 24), Vector2i(99, 40)],
	"hollow_lion": [Vector2i(102, 43), Vector2i(103, 52), Vector2i(105, 73), Vector2i(89, 55), Vector2i(95, 43), Vector2i(98, 48), Vector2i(107, 61), Vector2i(110, 73)],
	# 快攻
	"midnight_walker": [Vector2i(100, 18), Vector2i(95, 18), Vector2i(92, 29), Vector2i(91, 32), Vector2i(94, 25), Vector2i(91, 21), Vector2i(92, 22), Vector2i(103, 31)],
	"semaphore_walker": [Vector2i(108, 18), Vector2i(108, 18), Vector2i(109, 26), Vector2i(106, 23), Vector2i(106, 21), Vector2i(112, 30), Vector2i(116, 49), Vector2i(114, 65)],
	"ticket_maw_walker": [Vector2i(106, 17), Vector2i(100, 11), Vector2i(99, 26), Vector2i(94, 21), Vector2i(89, 21), Vector2i(109, 21), Vector2i(116, 29), Vector2i(110, 45)],
	"wolf_king_walker": [Vector2i(108, 17), Vector2i(103, 16), Vector2i(108, 35), Vector2i(104, 28), Vector2i(105, 23), Vector2i(107, 27), Vector2i(111, 24), Vector2i(114, 35)],
	"countess_walker": [Vector2i(100, 20), Vector2i(95, 14), Vector2i(95, 26), Vector2i(94, 23), Vector2i(98, 21), Vector2i(99, 29), Vector2i(102, 34), Vector2i(107, 43)],
	"blood_duke_walker": [Vector2i(103, 20), Vector2i(99, 11), Vector2i(106, 25), Vector2i(108, 28), Vector2i(108, 31), Vector2i(116, 38), Vector2i(118, 42), Vector2i(116, 44)],
	"anchor_captain_walker": [Vector2i(116, 18), Vector2i(111, 7), Vector2i(119, 26), Vector2i(114, 25), Vector2i(109, 17), Vector2i(111, 18), Vector2i(102, 20), Vector2i(126, 23)],
	"tide_diva_walker": [Vector2i(100, 22), Vector2i(96, 17), Vector2i(97, 21), Vector2i(90, 21), Vector2i(90, 19), Vector2i(101, 21), Vector2i(100, 27), Vector2i(101, 31)],
	"lamp_keeper_walker": [Vector2i(105, 21), Vector2i(103, 14), Vector2i(103, 27), Vector2i(100, 27), Vector2i(100, 23), Vector2i(108, 22), Vector2i(104, 15), Vector2i(109, 24)],
	"soul_lantern_walker": [Vector2i(104, 34), Vector2i(100, 24), Vector2i(98, 40), Vector2i(102, 39), Vector2i(101, 45), Vector2i(104, 48), Vector2i(104, 50), Vector2i(105, 46)],
	"shadow_cutter_walker": [Vector2i(118, 21), Vector2i(111, 16), Vector2i(120, 24), Vector2i(107, 23), Vector2i(81, 19), Vector2i(106, 26), Vector2i(111, 26), Vector2i(117, 31)],
	"vermilion_palanquin_walker": [Vector2i(99, 20), Vector2i(92, 6), Vector2i(94, 30), Vector2i(86, 28), Vector2i(75, 15), Vector2i(77, 17), Vector2i(94, 20), Vector2i(104, 19)],
	"type_picker_walker": [Vector2i(108, 30), Vector2i(101, 22), Vector2i(105, 33), Vector2i(102, 32), Vector2i(99, 27), Vector2i(107, 37), Vector2i(104, 39), Vector2i(112, 43)],
	"four_arm_walker": [Vector2i(99, 20), Vector2i(96, 15), Vector2i(95, 19), Vector2i(96, 28), Vector2i(100, 29), Vector2i(101, 25), Vector2i(107, 32), Vector2i(110, 43)],
	"final_press_walker": [Vector2i(87, 21), Vector2i(86, 17), Vector2i(82, 25), Vector2i(81, 26), Vector2i(96, 20), Vector2i(96, 23), Vector2i(101, 32), Vector2i(102, 42)],
}

var dying := false
var in_shadow := false
var waiting := false
var motion := 2

var _figure := Sprite3D.new()
var _fragments: Fragments
var _enemy_id := 0
var _world := 0
var _markers: Array[Vector3] = []
var _clock := 0.0
var _seconds := INF
var rushing := false
var _contact := false
var _step_rate := 0.0
var _attack_frame := -1
var _drawn_facing_right := false
var _face_offset := Vector3.ZERO
var _step_time := 0.0
var _hit_left := 0.0
var _fall_time := 0.0


func setup(kind: String, enemy_id: int) -> void:
	var walker := Campaign.WALKING_BOSSES.has(kind)
	var art: Dictionary = Campaign.WALKING_BOSSES[kind] if walker else Campaign.MOBS[kind]
	var height := 2.25 if walker else 2.0
	_enemy_id = enemy_id
	if walker:
		_world = art.world
	else:
		for place: Dictionary in Campaign.STAGES:
			if kind in place.kinds:
				_world = place.world
				break
	_step_time = enemy_id * 0.17
	_clock = _step_time
	_drawn_facing_right = kind != "porter"
	_figure.texture = Campaign.mob_sheet(kind)
	_figure.hframes = 13
	_figure.vframes = 2
	_step_rate = art.fps
	var frame := _figure.texture.get_size() / Vector2(_figure.hframes, _figure.vframes)
	var sole_y := frame.y - SOLE_MARGIN
	var unit := height / float(art.get("body_px", 156))
	_figure.pixel_size = unit
	_figure.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	_figure.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	_figure.alpha_cut = SpriteBase3D.ALPHA_CUT_OPAQUE_PREPASS
	_figure.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	face_right(false)
	var face_px: Vector2i = art.face_px
	_face_offset = Vector3(face_px.x - frame.x * 0.5, sole_y - face_px.y, 0.0) * unit
	for head: Vector2i in HEADS[kind]:
		_markers.append(Vector3(head.x - frame.x * 0.5, sole_y - head.y, 0.0) * unit)
	# 動作離地量由逐格原畫表現，臉部高度不改變接地線。
	_figure.position.y = (sole_y - frame.y * 0.5) * unit
	add_child(_figure)
	animate(0.0, false)


func face_right(right: bool) -> void:
	_figure.flip_h = right != _drawn_facing_right


func pose_lunge(seconds_to_hit: float = INF, contact: bool = false, horde := false) -> void:
	# 屍潮只重排演出時間，沿用原本三格蓄勢和三格出手。
	rushing = horde and not contact and seconds_to_hit > HORDE_READY and seconds_to_hit <= HORDE_RUSH
	if horde and seconds_to_hit <= HORDE_READY:
		if seconds_to_hit <= HORDE_STRIKE:
			seconds_to_hit *= STRIKE_SECONDS / HORDE_STRIKE
		else:
			seconds_to_hit = remap(seconds_to_hit, HORDE_STRIKE, HORDE_READY, STRIKE_SECONDS, WINDUP_SECONDS)
	_seconds = seconds_to_hit
	_contact = contact
	_attack_frame = -1
	if not contact and seconds_to_hit <= WINDUP_SECONDS:
		_attack_frame = 1 if seconds_to_hit <= STRIKE_SECONDS else 0


func is_attacking() -> bool:
	return _attack_frame >= 0 and not dying and _hit_left <= 0.0


func face_position() -> Vector3:
	var face := _face_offset
	if _figure.flip_h:
		face.x = -face.x
	return face


func marker_position() -> Vector3:
	var cell := _figure.frame
	var anchor := 1 if cell < MOB_WALK else 0
	if cell >= MOB_READY and cell < MOB_HIT:
		anchor = 2 + cell - MOB_READY
	var head := _markers[anchor]
	if _figure.flip_h:
		head.x = -head.x
	return head


func _start_fragments(eliminated: bool) -> void:
	if _fragments:
		_fragments.free()
	if motion < 2:
		return
	_fragments = Fragments.new()
	add_child(_fragments)
	var point := face_position() - Vector3.UP * 0.24
	point.y = clampf(point.y, 0.49, 1.50)
	_fragments.start(_world, eliminated, _enemy_id, point, _figure.flip_h != _drawn_facing_right)


func strike(eliminated: bool) -> void:
	rushing = false
	if dying:
		return
	dying = eliminated
	_hit_left = HIT_SECONDS
	_attack_frame = -1
	_start_fragments(eliminated)
	animate(0, false)


# 只切換圖格。攻擊預兆和出手各用三格，沿用實戰倒數，受擊可隨時打斷。
func _mob_frame(idle: bool) -> int:
	if dying:
		return MOB_FALL + clampi(floori(5.0 * _fall_time / FALL_SECONDS), 0, 4)
	if _hit_left > 0:
		return MOB_HIT + clampi(floori(3.0 * (1.0 - _hit_left / HIT_SECONDS)), 0, 2)
	if _contact:
		# 扣血後只保留撲擊末格，不延長詞牌預警。
		return MOB_REACH + 2
	if _attack_frame == 1:
		return MOB_REACH + clampi(floori(3.0 * (1.0 - _seconds / STRIKE_SECONDS)), 0, 2)
	if _attack_frame == 0:
		var elapsed := WINDUP_SECONDS - _seconds
		return MOB_READY + clampi(floori(3.0 * elapsed / (WINDUP_SECONDS - STRIKE_SECONDS)), 0, 2)
	if idle:
		return MOB_IDLE[floori(_clock * 4.0) % MOB_IDLE.size()]
	return MOB_WALK + floori(_step_time * _step_rate) % 8


func animate(delta: float, locked: bool) -> bool:
	_clock += delta
	_hit_left = maxf(0.0, _hit_left - delta)
	if _fragments:
		if motion < 2 or (not dying and _hit_left <= 0.0):
			_fragments.free()
		else:
			_fragments.update_at(_fall_time + delta if dying else HIT_SECONDS - _hit_left)
	var idle := waiting
	if dying:
		_fall_time += delta
		_figure.modulate = Color(1.0, 0.95, 0.90, 1.0 - smoothstep(0.39, FALL_SECONDS, _fall_time))
	elif _hit_left > 0.0:
		_figure.modulate = Color.WHITE.lerp(Color(1.30, 1.16, 0.93), _hit_left / HIT_SECONDS)
	else:
		if not idle and not is_attacking():
			_step_time += delta * (1.45 if rushing else 1.0)
		if is_attacking():
			_figure.modulate = Color(1.18, 1.02, 0.89)
		elif in_shadow:
			_figure.modulate = Color(0.62, 0.68, 0.74)
		else:
			_figure.modulate = Color(1.10, 1.02, 0.91) if locked else Color.WHITE
	_figure.frame = _mob_frame(idle)
	return _fall_time < FALL_SECONDS


# 設定集用絕對時間重播。放大、切換 F3 或跳幀都不改變這輪倒數和受擊點。
func preview_at(elapsed: float, mode: int) -> String:
	var t := fmod(elapsed, PREVIEW_END)
	motion = mode
	waiting = t < PREVIEW_WALK
	_clock = t
	_step_time = maxf(0.0, t - PREVIEW_WALK) - clampf(t - PREVIEW_WINDUP, 0.0, PREVIEW_HIT + HIT_SECONDS - PREVIEW_WINDUP)
	var fall := t >= PREVIEW_FALL
	var hit := t >= PREVIEW_HIT and t < PREVIEW_HIT + HIT_SECONDS
	if motion == 2 and (fall or hit) and (not _fragments or dying != fall):
		_start_fragments(fall)
	dying = fall
	_fall_time = t - PREVIEW_FALL if fall else 0.0
	_hit_left = HIT_SECONDS - (t - PREVIEW_HIT) if hit else 0.0
	pose_lunge(PREVIEW_HIT - t if t < PREVIEW_HIT else INF)
	animate(0.0, false)
	if fall:
		return "擊退"
	if hit:
		return "受擊"
	if is_attacking():
		return "出手預兆" if _attack_frame == 0 else "撲擊"
	return "待機" if waiting else "逼近"
