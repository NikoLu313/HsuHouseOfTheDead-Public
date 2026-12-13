extends Node3D

const Campaign := preload("res://scripts/campaign.gd")
# 五格依序為跨步、收步、另一腳跨步、踉蹌、倒地。每格 176px，鞋底齊於 y=172。
const WALK := [0, 1, 2, 1]
const HIT_FRAME := 3
const FALL_FRAME := 4
const HIT_SECONDS := 0.21
const WINDUP_SECONDS := 1.25
const STRIKE_SECONDS := 0.26
const FALL_SECONDS := 0.58
const CENTER_ABOVE_SOLE := 84.0 # 176px 單格中心到腳底的原圖距離。

var dying := false
var in_shadow := false

var _figure := Sprite3D.new()
var _walk_sheet: Texture2D
var _threat_sheet: Texture2D
var _attack_frame := -1
var _drawn_facing_right := false
var _face_offset := Vector3.ZERO
var _art_unit := 0.0
var _step_time := 0.0
var _step_rate := 5.5
var _hit_left := 0.0
var _fall_time := 0.0


func setup(kind: String, enemy_id: int) -> void:
	var elite := Campaign.WALKING_BOSSES.has(kind)
	var art: Dictionary = Campaign.WALKING_BOSSES[kind] if elite else Campaign.MOBS[kind]
	var height := 2.25 if elite else 2.0
	_art_unit = height / 156.0
	if elite:
		_step_rate *= 1.18
	_step_time = enemy_id * 0.17
	_drawn_facing_right = kind != "porter"
	face_right(false)
	_walk_sheet = art.sheet
	_threat_sheet = art.get("threat")
	_figure.texture = _walk_sheet
	_figure.hframes = 5
	_figure.pixel_size = _art_unit * 176.0 / _figure.texture.get_height()
	var face_px: Vector2i = art.face_px
	_face_offset = Vector3(face_px.x - 88, 172 - face_px.y, 0.0) * _art_unit
	_figure.position.y = CENTER_ABOVE_SOLE * _art_unit
	_figure.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	_figure.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	_figure.alpha_cut = SpriteBase3D.ALPHA_CUT_OPAQUE_PREPASS
	_figure.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_figure)
	animate(0.0, false)


func face_right(right: bool) -> void:
	_figure.flip_h = right != _drawn_facing_right


func pose_lunge(amount: float, seconds_to_hit: float = INF) -> void:
	_attack_frame = -1
	if _threat_sheet != null and seconds_to_hit <= WINDUP_SECONDS:
		_attack_frame = 1 if seconds_to_hit <= STRIKE_SECONDS else 0
	# 低伏的獵犬與裙撐蜘蛛在最後一撲躍向鏡頭。接地陰影仍落在原來的路徑上。
	var rise := maxf(0.0, 1.52 - _face_offset.y) * amount
	_figure.position.y = CENTER_ABOVE_SOLE * _art_unit + rise


func is_attacking() -> bool:
	return _threat_sheet != null and _figure.texture == _threat_sheet


func face_position() -> Vector3:
	var face := _face_offset
	if _figure.flip_h:
		face.x = -face.x
	face.y += _figure.position.y - CENTER_ABOVE_SOLE * _art_unit
	return face


func marker_position() -> Vector3:
	var face := face_position()
	face.y += minf(0.65, 2.08 - _face_offset.y)
	return face


func _show_pose(sheet: Texture2D, frame: int) -> void:
	if _figure.texture != sheet:
		_figure.frame = 0
		_figure.texture = sheet
		_figure.hframes = sheet.get_width() / sheet.get_height()
	_figure.frame = frame


func strike(eliminated: bool) -> void:
	if dying:
		return
	dying = eliminated
	_hit_left = HIT_SECONDS
	_attack_frame = -1
	_show_pose(_walk_sheet, HIT_FRAME)
	_figure.modulate = Color(1.30, 1.16, 0.93)


func animate(delta: float, locked: bool) -> bool:
	_hit_left = maxf(0.0, _hit_left - delta)
	if dying:
		_fall_time += delta
		_figure.position.y = move_toward(_figure.position.y, CENTER_ABOVE_SOLE * _art_unit, delta * 3.0)
		_figure.frame = HIT_FRAME if _fall_time < 0.11 else FALL_FRAME
		_figure.modulate = Color(1.0, 0.95, 0.90, 1.0 - smoothstep(0.39, FALL_SECONDS, _fall_time))
		return _fall_time < FALL_SECONDS
	if _hit_left > 0.0:
		_figure.modulate = Color.WHITE.lerp(Color(1.30, 1.16, 0.93), _hit_left / HIT_SECONDS)
		return true
	_step_time += delta
	if _attack_frame >= 0:
		_show_pose(_threat_sheet, _attack_frame)
	else:
		_show_pose(_walk_sheet, WALK[floori(_step_time * _step_rate) % WALK.size()])
	if in_shadow:
		_figure.modulate = Color(0.62, 0.68, 0.74)
	else:
		_figure.modulate = Color(1.10, 1.02, 0.91) if locked else Color.WHITE
	return true
