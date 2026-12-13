extends Node3D

const Campaign := preload("res://scripts/campaign.gd")
const Fragments := preload("res://scripts/creature_fragments.gd")
const HIT_SECONDS := 0.21
const WINDUP_SECONDS := 1.25
const STRIKE_SECONDS := 0.26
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

var dying := false
var in_shadow := false
var waiting := false
var motion := 2

var _figure := Sprite3D.new()
var _fragments: Fragments
var _enemy_id := 0
var _world := 0
var _grounded := false
var _clock := 0.0
var _seconds := INF
var _contact := false
var _step_rate := 0.0
var _attack_frame := -1
var _drawn_facing_right := false
var _face_offset := Vector3.ZERO
var _center_above_sole := 0.0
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
		_grounded = kind in ["semaphore_walker", "midnight_walker"]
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
	_center_above_sole = (sole_y - frame.y * 0.5) * unit
	_figure.pixel_size = unit
	_figure.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	_figure.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	_figure.alpha_cut = SpriteBase3D.ALPHA_CUT_OPAQUE_PREPASS
	_figure.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	face_right(false)
	var face_px: Vector2i = art.face_px
	_face_offset = Vector3(face_px.x - frame.x * 0.5, sole_y - face_px.y, 0.0) * unit
	_figure.position.y = _center_above_sole
	add_child(_figure)
	animate(0.0, false)


func face_right(right: bool) -> void:
	_figure.flip_h = right != _drawn_facing_right


func pose_lunge(amount: float, seconds_to_hit: float = INF, contact: bool = false) -> void:
	_seconds = seconds_to_hit
	_contact = contact
	_attack_frame = -1
	if not contact and seconds_to_hit <= WINDUP_SECONDS:
		_attack_frame = 1 if seconds_to_hit <= STRIKE_SECONDS else 0
	# 低伏的獵犬與裙撐蜘蛛在最後一撲躍向鏡頭。接地陰影仍落在原來的路徑上。
	var rise := 0.0 if _grounded else maxf(0.0, 1.52 - _face_offset.y) * (1.0 if contact else amount)
	_figure.position.y = _center_above_sole + rise


func is_attacking() -> bool:
	return _attack_frame >= 0 and not dying and _hit_left <= 0.0


func face_position() -> Vector3:
	var face := _face_offset
	if _figure.flip_h:
		face.x = -face.x
	face.y += _figure.position.y - _center_above_sole
	return face


func marker_position() -> Vector3:
	var face := face_position()
	face.y += minf(0.65, 2.08 - _face_offset.y)
	return face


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
		_figure.position.y = move_toward(_figure.position.y, _center_above_sole, delta * 3.0)
		_figure.modulate = Color(1.0, 0.95, 0.90, 1.0 - smoothstep(0.39, FALL_SECONDS, _fall_time))
	elif _hit_left > 0.0:
		_figure.modulate = Color.WHITE.lerp(Color(1.30, 1.16, 0.93), _hit_left / HIT_SECONDS)
	else:
		if not idle and not is_attacking():
			_step_time += delta
		if in_shadow:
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
	pose_lunge(0.0, PREVIEW_HIT - t if t < PREVIEW_HIT else INF)
	animate(0.0, false)
	if fall:
		return "擊退"
	if hit:
		return "受擊"
	if is_attacking():
		return "出手預兆" if _attack_frame == 0 else "撲擊"
	return "待機" if waiting else "逼近"
