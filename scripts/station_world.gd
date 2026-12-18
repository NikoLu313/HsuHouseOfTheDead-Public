extends Node3D

const Creature := preload("res://scripts/station_creature.gd")
const Campaign := preload("res://scripts/campaign.gd")
const HALL := preload("res://assets/station/ticket_hall.jpg")
const ART_ASPECT := 16.0 / 9.0
const CAMERA_HOME := Vector3(0, 4.25, 10)
const PITCH := 16.8
const FIELD_OF_VIEW := 45.5
const MAX_LATERAL_PER_SECOND := 0.14 # 畫面寬度比例
const MAX_DEPTH_PER_SECOND := 4.8
const MAX_SCALE_PER_SECOND := 0.95
# 正篇和屍潮共用。最後一段路留給亮紅牌的攻擊者，矮胖角色不按輪廓補高。
const REAR_Y := 0.54
const WINDUP_Y := 0.88
const MID_BODY_HEIGHT := 0.20
const WINDUP_BODY_HEIGHT := 0.45
const NEAR_BODY_HEIGHT := 0.62
const WALKER_SIDE_ROOM := 0.33
const HORDE_IMPACT_SECONDS := 0.065
const MIN_VIEW_ASPECT := 1.45
# 依最寬的完整攻擊姿勢留邊，避免隨步伐或張嘴逐格調整路線。
const CONTACT_SIDE_ROOM := 0.47
const WALKER_CONTACT_ROOM := 0.50
const WALL_Z := -8.8
const COLUMN_DISTANCE := 11.7
# For a point on the floor, its artwork Y is the horizon plus a term
# inversely proportional to its camera depth. The shader uses the same pitch and FOV.
const ART_HEIGHT_SPAN := 2.0 * tan(deg_to_rad(FIELD_OF_VIEW * 0.5))
const FLOOR_HORIZON := 0.5 - tan(deg_to_rad(PITCH)) / ART_HEIGHT_SPAN
const EYE_DEPTH_OFFSET := CAMERA_HOME.y * tan(deg_to_rad(PITCH))
const FLOOR_PROJECTION := CAMERA_HOME.y / (ART_HEIGHT_SPAN * cos(deg_to_rad(PITCH)) * cos(deg_to_rad(PITCH)))
const BACK_WALL_Y := FLOOR_HORIZON + FLOOR_PROJECTION / (CAMERA_HOME.z - WALL_Z - 0.25 + EYE_DEPTH_OFFSET)

var game
var camera := Camera3D.new()
var _projection_basis: Basis
var _scenery := ShaderMaterial.new()
var _column_ink := StandardMaterial3D.new()
var _plinth_ink := ShaderMaterial.new()
var _shadow := ShaderMaterial.new()
var _actors: Dictionary = {}
var _station_props: Array[Node3D] = []
var _station := -1
var _hurt_left := 0.0
var motion := 2
var _omen_start := -1.0
const Scenery := preload("res://scripts/scenery_motion.gd")
const PAPER_STAGES := Scenery.PAPER_STAGES

# 將同一張繪景從定點投到立牆和地面。攝影機平移時，
# 近處地磚會比遠處車廂移動得快，停靠時兩面則還原完整原畫。
var scenery_time := 0.0

# 石座及鑄鐵階梯斷面直接用世界單位繪製，近景仍保留邊角與粗礪顆粒。
const PLINTH_SHADER := """
shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled;
uniform vec4 stone : source_color = vec4(0.42, 0.39, 0.31, 1.0);
uniform vec4 iron : source_color = vec4(0.16, 0.25, 0.20, 1.0);
uniform float brightness = 1.0;
varying vec3 surface_point;
varying vec3 face_normal;
void vertex() {
	surface_point = VERTEX;
	face_normal = NORMAL;
}
float grain(vec3 cell) {
	cell = fract(cell * vec3(0.1031, 0.1030, 0.0973));
	cell += dot(cell, cell.yxz + 33.33);
	return fract((cell.x + cell.y) * cell.z);
}
void fragment() {
	float chips = grain(floor(surface_point * 102.0));
	float patches = grain(floor(surface_point * 25.0));
	float key = max(0.0, dot(normalize(face_normal), normalize(vec3(-0.44, 0.78, 0.68))));
	vec3 paint = mix(stone.rgb, iron.rgb, step(0.39, surface_point.y));
	float wear = 0.76 + 0.27 * chips + 0.12 * patches;
	ALBEDO = paint * wear * (vec3(0.56, 0.68, 0.67) + vec3(0.71, 0.59, 0.41) * key) * brightness;
}
"""

const SHADOW_SHADER := """
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, fog_disabled;
void fragment() {
	vec2 uv = (UV - vec2(0.5)) * 2.0;
	vec2 heel = (uv - vec2(0.13, 0.07)) * vec2(2.75, 5.4);
	vec2 penumbra = (uv - vec2(-0.06, -0.09)) * vec2(1.5, 2.45);
	float ink = 0.40 * exp(-dot(heel, heel)) + 0.33 * exp(-dot(penumbra, penumbra));
	ALBEDO = vec3(0.012, 0.019, 0.020);
	ALPHA = ink * (1.0 - smoothstep(0.80, 1.0, length(uv)));
}
"""


func _ready() -> void:
	camera.name = "PlatformCamera"
	camera.fov = FIELD_OF_VIEW
	camera.near = 0.08
	camera.far = 80.0
	camera.position = CAMERA_HOME
	camera.rotation.x = -deg_to_rad(PITCH)
	_projection_basis = camera.basis
	add_child(camera)
	camera.make_current()
	_build_set()
	reset()


func _select_scenery(stage: int) -> void:
	Scenery.select(_scenery, stage, true)
	_scenery.set_shader_parameter("eye", CAMERA_HOME)
	_scenery.set_shader_parameter("forward_axis", -_projection_basis.z)
	_scenery.set_shader_parameter("up_axis", _projection_basis.y)
	var span := 2.0 * tan(deg_to_rad(FIELD_OF_VIEW * 0.5))
	_scenery.set_shader_parameter("frame_span", Vector2(span * ART_ASPECT, span))


func _build_set() -> void:
	_select_scenery(0)
	var floor_mesh := PlaneMesh.new()
	floor_mesh.size = Vector2(80, 32)
	_mesh("PlatformFloor", floor_mesh, Vector3(0, 0, WALL_Z + 16.0), _scenery)
	var wall := QuadMesh.new()
	wall.size = Vector2(80, 28)
	_mesh("StationFacade", wall, Vector3(0, 14, WALL_Z), _scenery)

	var shade := Shader.new()
	shade.code = SHADOW_SHADER
	_shadow.shader = shade
	_shadow.render_priority = -2

	_column_ink.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_column_ink.cull_mode = BaseMaterial3D.CULL_DISABLED
	_column_ink.albedo_texture = HALL
	var patina := Shader.new()
	patina.code = PLINTH_SHADER
	_plinth_ink.shader = patina
	var plinth := _plinth_mesh()
	var column := _column_mesh()
	for side in [-1, 1]:
		var u := _pillar_u(side)
		var foot := _floor_point(u, COLUMN_DISTANCE)
		var pillar := _mesh("LeftUpright" if side < 0 else "RightUpright", column, foot, _column_ink)
		_station_props.append(pillar)
		# 繪景保留移軸拍攝的直立柱線，將柱面的剪切量換算回攝影機空間。
		var depth := (foot - CAMERA_HOME).dot(-camera.basis.z)
		var upright := pillar.basis
		upright.y.x = -foot.x * sin(deg_to_rad(PITCH)) / depth
		pillar.basis = upright
		var base := MeshInstance3D.new()
		base.name = "StonePlinth"
		base.mesh = plinth
		base.material_override = _plinth_ink
		base.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		pillar.add_child(base)
		var base_shadow := _shadow_mesh(Vector2(1.60, 0.93))
		_station_props.append(_mesh("PillarShadow", base_shadow, foot + Vector3(-0.12, 0.012, 0.09), _shadow))


func _mesh(label: String, mesh: Mesh, at: Vector3, material: Material) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.name = label
	node.mesh = mesh
	node.position = at
	node.material_override = material
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)
	return node


func _shadow_mesh(size: Vector2) -> PlaneMesh:
	var plane := PlaneMesh.new()
	plane.size = size
	return plane


# 依售票大廳原畫的鑄鐵柱逐段取輪廓。這兩座實體前柱可遮住後方人物。
func _column_mesh() -> ArrayMesh:
	var strips := [
		Vector3i(0, 572, 601), Vector3i(89, 570, 600), Vector3i(116, 566, 600),
		Vector3i(122, 566, 602), Vector3i(124, 557, 608), Vector3i(144, 557, 608),
		Vector3i(147, 569, 598), Vector3i(279, 568, 600), Vector3i(285, 566, 601)
	]
	var vertices := PackedVector3Array()
	var uv := PackedVector2Array()
	var triangles := PackedInt32Array()
	var source_size: Vector2 = HALL.get_size()
	for i in strips.size():
		var row: Vector3i = strips[i]
		for x in [row.y, row.z]:
			vertices.append(Vector3((x - 583) * 0.015, (318 - row.x) * 0.024, 0.14))
			uv.append(Vector2(x, row.x) / source_size)
		if i > 0:
			var end := i * 2
			triangles.append_array(PackedInt32Array([end - 2, end - 1, end, end, end - 1, end + 1]))
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_TEX_UV] = uv
	arrays[Mesh.ARRAY_INDEX] = triangles
	var result := ArrayMesh.new()
	result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return result


func _plinth_mesh() -> ArrayMesh:
	# 自下而上列出高度、半寬、半深。每圈切掉四個尖角，再接出石腳與鐵箍。
	var profile := [
		Vector3(0.00, 0.32, 0.29), Vector3(0.045, 0.36, 0.31), Vector3(0.085, 0.36, 0.31),
		Vector3(0.31, 0.32, 0.27), Vector3(0.36, 0.315, 0.27), Vector3(0.39, 0.28, 0.235),
		Vector3(0.395, 0.29, 0.243), Vector3(0.45, 0.30, 0.25), Vector3(0.48, 0.26, 0.21),
		Vector3(0.66, 0.235, 0.18), Vector3(0.70, 0.26, 0.205), Vector3(0.76, 0.26, 0.205),
		Vector3(0.82, 0.215, 0.16), Vector3(0.88, 0.20, 0.125), Vector3(7.65, 0.183, 0.12)
	]
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var previous := PackedVector3Array()
	for band: Vector3 in profile:
		var w := band.y
		var d := band.z
		var bevel := minf(w, d) * 0.22
		var ring := PackedVector3Array()
		for corner in [Vector2(-w + bevel, d), Vector2(w - bevel, d), Vector2(w, d - bevel),
				Vector2(w, -d + bevel), Vector2(w - bevel, -d), Vector2(-w + bevel, -d),
				Vector2(-w, -d + bevel), Vector2(-w, d - bevel)]:
			ring.append(Vector3(corner.x, band.x, corner.y))
		if not previous.is_empty():
			for side in ring.size():
				var next := (side + 1) % ring.size()
				var normal := (previous[next] - previous[side]).cross(ring[side] - previous[side]).normalized()
				for point in [previous[side], ring[side], previous[next], previous[next], ring[side], ring[next]]:
					tool.set_normal(normal)
					tool.add_vertex(point)
		previous = ring
	return tool.commit()


func _pillar_u(side: int) -> float:
	return 0.145 if side < 0 else 0.875


func _floor_width(distance: float) -> float:
	var pitch := deg_to_rad(PITCH)
	var depth := cos(pitch) * distance + sin(pitch) * CAMERA_HOME.y
	return 2.0 * tan(deg_to_rad(FIELD_OF_VIEW * 0.5)) * ART_ASPECT * depth


func _floor_point(u: float, distance: float) -> Vector3:
	return Vector3((u - 0.5) * _floor_width(distance), 0, CAMERA_HOME.z - distance)


func _limit_actor_motion(current: Transform3D, desired: Transform3D, delta: float) -> Transform3D:
	var previous_depth := CAMERA_HOME.z - current.origin.z
	var target_depth := CAMERA_HOME.z - desired.origin.z
	var previous_u := 0.5 + current.origin.x / _floor_width(previous_depth)
	var target_u := 0.5 + desired.origin.x / _floor_width(target_depth)
	var u := move_toward(previous_u, target_u, delta * MAX_LATERAL_PER_SECOND)
	var depth := move_toward(previous_depth, target_depth, delta * MAX_DEPTH_PER_SECOND)
	# Clamp the rendered foot after smoothing at its actual horizontal position.
	depth = minf(depth, _depth_at_art_y(maxf(BACK_WALL_Y, _ground_edge_y(u))))
	# 先沿原曲線限制縮放速度，再套落腳位置的倍率，避免放大量帶進前景。
	var size := _ground_scale(depth)
	if delta > 0.0:
		var previous_size := current.basis.get_scale().y / _reserve_scale(previous_depth)
		size = move_toward(previous_size, size, delta * MAX_SCALE_PER_SECOND)
	size *= _reserve_scale(depth)
	return Transform3D(Basis.from_scale(Vector3.ONE * size), _floor_point(u, depth))


func _ground_edge_y(u: float) -> float:
	var edge: Array = Campaign.STAGES[game.stage_index].ground_edge
	var sample := clampf(u, 0.0, 1.0) * (edge.size() - 1)
	var left := mini(floori(sample), edge.size() - 2)
	return lerpf(edge[left], edge[left + 1], sample - left)


func _depth_at_art_y(v: float) -> float:
	return FLOOR_PROJECTION / (v - FLOOR_HORIZON) - EYE_DEPTH_OFFSET


func _contact_y() -> float:
	var aspect := get_viewport().get_visible_rect().size.aspect()
	return 0.5 + 0.5 * maxf(1.0, MIN_VIEW_ASPECT / aspect)


func _attack_y(left: float) -> float:
	# 用實際判傷倒數走完最後一步，預備動作放慢、前傾時加速，扣血時抵達下緣。
	var step := 1.0 - smoothstep(0.0, Creature.WINDUP_SECONDS, left)
	return lerpf(WINDUP_Y, _contact_y(), step)


func _campaign_depth(enemy: Dictionary, distance: float, leading_id: int) -> float:
	if _horde_impact(enemy):
		return _depth_at_art_y(_contact_y())
	if enemy.slot < 0:
		return distance
	# 近處先候攻。最後一步由預警倒數決定，和擊退時回補的作答秒數分開。
	var left: float = game.seconds_left(enemy)
	var near := _depth_at_art_y(WINDUP_Y)
	var approach := 1.0 - smoothstep(Creature.WINDUP_SECONDS, 5.0, minf(left, (1.0 - _visible_progress(enemy)) * game.approach_seconds))
	var depth := lerpf(maxf(distance, near), near, approach)
	if leading_id == enemy.id and left <= Creature.WINDUP_SECONDS:
		return _depth_at_art_y(_attack_y(left))
	return depth


func _campaign_lane(u: float, depth: float) -> float:
	# 兩側候攻者也會走到前排。依鏡頭邊界留出整個袖口和手持物的位置。
	var aspect := maxf(MIN_VIEW_ASPECT, get_viewport().get_visible_rect().size.aspect())
	var half_span := (0.5 * aspect - 0.395) / ART_ASPECT
	var inside := clampf(u, 0.5 - half_span, 0.5 + half_span)
	# 1-2 的爐火司機在深度 8.3 已會跨出左緣，從中景就開始收線。
	return lerpf(u, inside, 1.0 - smoothstep(6.1, 10.35, depth))


func _ground_scale(depth: float) -> float:
	# 後援和亮牌怪都依實際落腳深度求投影身高。
	var floor_y := minf(1.0, FLOOR_HORIZON + FLOOR_PROJECTION / (depth + EYE_DEPTH_OFFSET))
	var height: float
	if floor_y < 0.60:
		height = lerpf(0.16, MID_BODY_HEIGHT, clampf(inverse_lerp(REAR_Y, 0.60, floor_y), 0.0, 1.0))
	elif floor_y <= WINDUP_Y:
		height = lerpf(MID_BODY_HEIGHT, WINDUP_BODY_HEIGHT, inverse_lerp(0.60, WINDUP_Y, floor_y))
	else:
		height = lerpf(WINDUP_BODY_HEIGHT, NEAR_BODY_HEIGHT, inverse_lerp(WINDUP_Y, 1.0, floor_y))
	# 俯視鏡頭下頭頂比腳底靠近相機，反推投影成 height 所需的等比縮放。
	var distance := (depth + EYE_DEPTH_OFFSET) * cos(deg_to_rad(PITCH))
	var vertical := depth / (distance * ART_HEIGHT_SPAN)
	return height * distance / (2.0 * (vertical + height * sin(deg_to_rad(PITCH))))


# 屍潮遠、中景的額外倍率。腳底到前景界線時完全回到原尺寸。
const RESERVE_BOOST := {
	"banquet": Vector2(0.15, 0.07),
	"beacon": Vector2(0.18, 0.09),
	"paper-shrine": Vector2(0.12, 0.06),
}


func _reserve_scale(depth: float) -> float:
	if not game or not game.horde:
		return 1.0
	var place: String = Campaign.STAGES[game.stage_index].id
	if not RESERVE_BOOST.has(place):
		return 1.0
	var boost: Vector2 = RESERVE_BOOST[place]
	var y := FLOOR_HORIZON + FLOOR_PROJECTION / (depth + EYE_DEPTH_OFFSET)
	if y < 0.72:
		return 1.0 + lerpf(boost.x, boost.y, smoothstep(0.66, 0.72, y))
	return 1.0 + boost.y * (1.0 - smoothstep(0.72, 0.78, y))


func _floor_pose(u: float, depth: float) -> Transform3D:
	var scale_factor := _ground_scale(depth) * _reserve_scale(depth)
	return Transform3D(Basis.from_scale(Vector3.ONE * scale_factor), _floor_point(u, depth))


func _plaza_entry(enemy: Dictionary, age: float) -> Vector2:
	var mark: Vector2 = enemy.plaza_mark
	var entry := clampf(age / game.WALK_IN_TIME, 0.0, 1.0)
	var place: Dictionary = Campaign.STAGES[game.stage_index]
	var offset: float = place.get("entry_offset", 0.065)
	var u := mark.x + float(enemy.side) * offset * (1.0 - entry)
	var row := mark.y
	if game.horde:
		row += 0.014 * smoothstep(game.WALK_IN_TIME, 8.0, age)
	var rear_y := _rear_row(_rear_column(mark.x) if game.horde else mark.x, row)
	var start := _rear_row(u, 0.0) if game.horde else maxf(REAR_Y, _ground_edge_y(u))
	return Vector2(u, lerpf(start + 0.004, rear_y, entry))


# 先預留角色半寬，再依背景實際可行走範圍安排兩翼。亮牌與未亮牌沿用相同位置。
func _rear_column(u: float) -> float:
	var aspect := get_viewport().get_visible_rect().size.aspect()
	var span := minf(0.38, (maxf(aspect, MIN_VIEW_ASPECT) * 0.5 - 0.176) / ART_ASPECT)
	var side := signf(u - 0.5)
	while span > 0.20 and _ground_edge_y(0.5 + side * span) > 0.635:
		span -= 0.01
	return 0.5 + (u - 0.5) * minf(1.0, span / 0.41)


func _rear_row(u: float, row: float) -> float:
	var edge := maxf(BACK_WALL_Y + 0.008 if game.horde else REAR_Y, _ground_edge_y(u))
	# Keep the banquet wings clear of the table skirts, blending into the central aisle.
	if Campaign.STAGES[game.stage_index].id == "banquet":
		edge += 0.012 * smoothstep(0.18, 0.30, absf(u - 0.5))
	return edge + minf(0.12, maxf(0.0, 0.66 - edge)) * clampf(row / 0.12, 0.0, 1.0)


func _plaza_campaign_pose(enemy: Dictionary, leading_id: int) -> Transform3D:
	var point := _plaza_entry(enemy, game.combat_time - enemy.entry_time)
	if enemy.slot >= 0:
		var contact_y := FLOOR_HORIZON + FLOOR_PROJECTION / (6.05 + EYE_DEPTH_OFFSET)
		point = point.lerp(Vector2(0.185 + 0.21 * int(enemy.slot), contact_y), _visible_progress(enemy))
	var depth := _campaign_depth(enemy, _depth_at_art_y(point.y), leading_id)
	if enemy.id == leading_id or _horde_impact(enemy):
		var remaining: float = (1.0 - _visible_progress(enemy)) * game.approach_seconds
		var close_in := 1.0 - smoothstep(0.87, 5.0, remaining)
		point.x = lerpf(point.x, 0.5, close_in * 0.66)
	return _floor_pose(_campaign_lane(point.x, depth), depth)


func _visible_progress(enemy: Dictionary) -> float:
	if _horde_impact(enemy):
		return 1.0
	if enemy.get("close_pressure", false):
		return maxf(enemy.progress, 1.0 - game.ATTACK_HANDOFF_SECONDS / game.approach_seconds)
	return enemy.progress


func _walker_landing(destination: float, aspect: float) -> float:
	# 以整輪最寬的姿勢留邊，不跟著每格輪廓左右晃。相鄰落點仍須保留通行距離。
	var limit := (maxf(aspect, MIN_VIEW_ASPECT) * 0.5 - WALKER_SIDE_ROOM) / ART_ASPECT
	var room: float = game.horde.LANDING_GAP - game.horde.PASSING_GAP
	var inside := clampf(destination, 0.5 - limit, 0.5 + limit)
	return move_toward(destination, inside, room)


func _horde_impact(enemy: Dictionary) -> bool:
	return enemy.has("contact_at") and game.combat_time - enemy.contact_at < HORDE_IMPACT_SECONDS


func _lane_limit(kind: String, aspect: float, attacking := true) -> float:
	# 出手者預留整輪動作的寬度，其餘怪只走到候攻線，可向兩側讓路。
	var room := WALKER_CONTACT_ROOM if Campaign.WALKING_BOSSES.has(kind) else CONTACT_SIDE_ROOM
	if not attacking:
		room *= WINDUP_BODY_HEIGHT / NEAR_BODY_HEIGHT
	return (0.5 * maxf(aspect, MIN_VIEW_ASPECT) - room) / ART_ASPECT


# 後排依入場時間錯步前進。亮牌後用揭牌當下的進度當路徑起點。
func _rear_steps(enemy: Dictionary, age: float) -> float:
	var delay := 0.32 * ((int(enemy.id) * 5) % 9)
	var cycle := maxf(0.0, age - game.WALK_IN_TIME - delay) / 3.6
	return minf(8.0, floorf(cycle) + smoothstep(0.0, 0.42, fmod(cycle, 1.0)))


# 以畫面中線為基準，左右各六個後援位置。兩排錯列，讓中央也有後援。
# 宴廳兩翼保留桌裙空間；燈塔及祠堂將較寬的怪群向兩側展開。
const RESERVE_COLUMNS := {
	"banquet": [[0.19, 0.415, 0.30, 0.473, 0.242, 0.354], [0.218, 0.444, 0.327, 0.488, 0.272, 0.385]],
	"beacon": [[0.135, 0.397, 0.263, 0.467, 0.19, 0.33], [0.162, 0.432, 0.298, 0.488, 0.226, 0.364]],
	"paper-shrine": [[0.194, 0.395, 0.264, 0.47, 0.13, 0.325], [0.23, 0.434, 0.294, 0.488, 0.16, 0.365]],
}


func _horde_pose(enemy: Dictionary, leading_id: int = -1) -> Transform3D:
	var waiting: bool = enemy.slot < 0
	var sample_time: float = game.combat_time if waiting else enemy.revealed_at
	var age := sample_time - float(enemy.entry_time)
	var berth := int(enemy.berth)
	var rank := floori(float(berth) / game.horde.REAR_X.size())
	var origin_u: float
	var rear_y: float
	if enemy.has("plaza_mark"):
		var point := _plaza_entry(enemy, age)
		origin_u = point.x
		rear_y = point.y
	else:
		# Stagger the wing entrances in depth independently of left/right and card slot.
		origin_u = game.horde.waiting_x(enemy, sample_time)
		var row := 0.014 + 0.016 * (berth % 3) + 0.026 * rank
		row += 0.008 * smoothstep(0.0, 6.0, age) + 0.001 * sin(age * 0.52 + enemy.id)
		rear_y = _rear_row(_rear_column(origin_u), row)
	var aspect := get_viewport().get_visible_rect().size.aspect()
	var inset := _rear_column(origin_u) - origin_u
	var steps := _rear_steps(enemy, age)
	var place: String = Campaign.STAGES[game.stage_index].id
	if waiting and enemy.id > game.horde.FRONT_SLOTS and RESERVE_COLUMNS.has(place):
		var columns: Array = RESERVE_COLUMNS[place][rank % 2]
		var wing: float = columns[berth % columns.size()] + 0.014 * floori(rank / 2.0)
		var margin := maxf(0.0, 0.5 - (maxf(aspect, MIN_VIEW_ASPECT) * 0.5 - 0.115) / ART_ASPECT)
		var dest := 0.5 + float(enemy.side) * (0.5 - maxf(wing, margin))
		var shift := smoothstep(0.0, game.WALK_IN_TIME, age) * (1.0 - smoothstep(0.0, 0.5, enemy.get("follow_progress", 0.0)))
		inset = lerpf(inset, dest - origin_u, shift)
		rear_y = maxf(rear_y, _rear_row(origin_u + inset, 0.0))
	# 最外側的大型後援靠近時斜向收線，保留揮動手臂的空間。
	if Campaign.WALKING_BOSSES.has(enemy.kind):
		var column := origin_u + inset
		inset += (clampf(column, 0.23, 0.77) - column) * steps / 8.0
	if rank == 0:
		# 遠景沿各地圖的地面邊緣短步前進，只有被選為跟進者才離開遠景。
		var offset := 0.006 + 0.009 * (berth % 3) + 0.018 * steps / 8.0
		var edge := _rear_row(origin_u + inset, offset)
		rear_y = lerpf(rear_y, edge, smoothstep(0.0, game.WALK_IN_TIME, age))
	else:
		if rank >= 2:
			rear_y = maxf(rear_y, 0.648)
		var destination := 0.662 + 0.012 * ((int(enemy.id) * 3 + berth) % 5)
		rear_y = lerpf(rear_y, maxf(rear_y, destination), steps / 8.0)
	if enemy.has("follow_progress"):
		# 亮牌後保留同一個起點，接手時不退回出生線。
		var advance := smoothstep(0.0, 1.0, float(enemy.follow_progress))
		var room := 0.265 if Campaign.WALKING_BOSSES.has(enemy.kind) else 0.20
		var lane := clampf(float(enemy.follow_lane), room, 1.0 - room)
		inset += (lane - origin_u - inset) * advance
		rear_y = lerpf(rear_y, 0.748 + 0.012 * (int(enemy.id) % 3), advance)
	if waiting:
		return _floor_pose(origin_u + inset, _depth_at_art_y(rear_y))

	# 錯開沿途的前後距離，所有出場序號、左右路線都要在扣血時踏到畫面下緣。
	var p := 1.0 if _horde_impact(enemy) else float(enemy.progress)
	var stagger := float(((int(enemy.id) - 1) * 3 + rank) % 7) / 6.0
	var walk := p * (1.0 - stagger * (1.0 - p))
	var contact_y := _contact_y()
	# 換牌補秒保留已走過的路程，只有真正會判傷的那隻可以越過候攻線。
	var waiting_y := maxf(WINDUP_Y, rear_y)
	var floor_y := lerpf(rear_y, waiting_y, walk)
	if p >= 1.0:
		floor_y = contact_y
	elif enemy.id == leading_id and enemy.seconds_left <= Creature.HORDE_RUSH:
		# 最後半秒留出撲擊距離，判傷當刻才抵達接觸線。
		var left: float = enemy.seconds_left
		var rush := 1.0 - smoothstep(Creature.HORDE_READY, Creature.HORDE_RUSH, left)
		var ready := 1.0 - smoothstep(Creature.HORDE_STRIKE, Creature.HORDE_READY, left)
		var strike := 1.0 - smoothstep(0.0, Creature.HORDE_STRIKE, left)
		floor_y = lerpf(waiting_y, contact_y, 0.28 * rush + 0.12 * ready + 0.60 * strike)
	else:
		var closest := float(enemy.get("closest_time", enemy.seconds_left))
		# 用走過的時間和預警前剩餘路程分配步幅，避免中途突然加速。
		var elapsed: float = game.combat_time - float(enemy.revealed_at)
		var approach := elapsed / maxf(0.001, elapsed + maxf(0.0, closest - Creature.HORDE_RUSH))
		var stride := approach * (1.0 - stagger * (1.0 - approach))
		floor_y = lerpf(rear_y, waiting_y, maxf(walk, stride))
	var end := float(enemy.route_to)
	if Campaign.WALKING_BOSSES.has(enemy.kind):
		end = _walker_landing(end, aspect)
	var depth := _depth_at_art_y(floor_y)
	var limit := _lane_limit(enemy.kind, aspect)
	end = clampf(end, 0.5 - limit, 0.5 + limit)
	var u := lerpf(enemy.route_from + inset, end, p)
	return _floor_pose(u, depth)


# 只排已亮牌的前排。固定路線次序，避免新亮牌、折返或展翼讓鄰居突然換邊。
func _front_poses(leading_id: int) -> Dictionary:
	var front: Array[Dictionary] = []
	var aspect := get_viewport().get_visible_rect().size.aspect()
	for enemy in game.enemies:
		if enemy.slot < 0:
			continue
		var pose := _horde_pose(enemy, leading_id)
		var depth := CAMERA_HOME.z - pose.origin.z
		var u := 0.5 + pose.origin.x / _floor_width(depth)
		var limit := _lane_limit(enemy.kind, aspect, enemy.id == leading_id or _horde_impact(enemy))
		# 從畫面兩側入場時先沿原路走，避免亮牌瞬間被拉到內側。
		var near := smoothstep(0.2, 0.85, float(enemy.progress))
		limit = maxf(limit, absf(u - 0.5))
		front.append({"id": enemy.id, "order": enemy.route_to, "u": u, "limit": limit,
			"depth": depth, "gap": lerpf(0.10, 0.19, near)})
	front.sort_custom(func(a, b): return a.order < b.order)
	# 四隻同時靠近時，將兩翼之間可用的距離平均分給每個間隔。
	if front.size() > 1:
		var span: float = front.front().limit + front.back().limit
		for item in front:
			item.gap = minf(item.gap, span / (front.size() - 1))
	# 左右各掃一次。外側空間不足時讓內側鄰居分攤，不改沿途深度或扣血時機。
	for direction in [1, -1]:
		for i in range(front.size() - 1):
			var left := front[i if direction == 1 else front.size() - 2 - i]
			var right := front[i + 1 if direction == 1 else front.size() - 1 - i]
			var missing := maxf(left.gap, right.gap) - float(right.u - left.u)
			if missing <= 0.0:
				continue
			var shift := minf(missing * 0.5, left.u - (0.5 - left.limit))
			var move := minf(missing - shift, 0.5 + right.limit - right.u)
			left.u = maxf(left.u - (missing - move), 0.5 - left.limit)
			right.u += move
	var result := {}
	for item in front:
		result[item.id] = _floor_pose(item.u, item.depth)
	return result


func _enemy_pose(enemy: Dictionary, leading_id: int) -> Transform3D:
	if game.horde:
		return _horde_pose(enemy, leading_id)
	if enemy.has("plaza_mark"):
		return _plaza_campaign_pose(enemy, leading_id)
	var place: Dictionary = Campaign.STAGES[game.stage_index]
	var station: bool = place.world == 0
	var back: float = place.rear_distance
	var width: float = place.entry_width
	var front_distance := 7.2 if station else 6.05
	var side := int(enemy.side)
	var pair := floori((enemy.id - 1) / 2.0)
	var rear_u := 0.5 + side * width * (0.625 if pair % 2 == 0 else 0.25)
	var rear_distance := minf(back + (0.8 if station else 0.24) * (pair % 3), _depth_at_art_y(REAR_Y + 0.014))
	var entry := smoothstep(0.0, game.WALK_IN_TIME, game.combat_time - enemy.entry_time)
	var u := lerpf(0.5 + width * side, rear_u, entry)
	var distance := lerpf(minf(back + (1.5 if station else 0.4), _depth_at_art_y(REAR_Y)), rear_distance, entry)
	if enemy.slot >= 0:
		var progress := _visible_progress(enemy)
		var lane := 0.17 + 0.22 * int(enemy.slot)
		var walk := 1.0 - pow(1.0 - progress, 1.65)
		u = lerpf(rear_u, lane, smoothstep(0.0, 0.22, progress))
		# 插值透視大小，使剛亮牌時也看得出向前移動。
		distance = 1.0 / lerpf(1.0 / rear_distance, 1.0 / front_distance, walk)
		if enemy.id == leading_id or _horde_impact(enemy):
			# 最先抵達的怪踏入鏡頭前，最後一步再撲近。其餘三張詞牌仍留在各自的走道。
			var seconds_left: float = (1.0 - progress) * game.approach_seconds
			var close_in := 1.0 - smoothstep(0.87, 5.0, seconds_left)
			u = lerpf(u, 0.5 + (lane - 0.5) * 0.34, close_in)
	distance = _campaign_depth(enemy, distance, leading_id)
	return _floor_pose(_campaign_lane(u, distance), distance)


func _pose_stage(station: int, brightness := 1.0) -> void:
	if _station != station:
		_station = station
		_omen_start = -1.0
		scenery_time = 0.0
		_select_scenery(station)
		for prop in _station_props:
			prop.visible = station < 3
	_scenery.set_shader_parameter("brightness", brightness)
	_column_ink.albedo_color = Color(0.91, 0.94, 0.91) * brightness
	_plinth_ink.set_shader_parameter("brightness", brightness)
	var shake := _hurt_left / 0.26
	camera.position = CAMERA_HOME + Vector3(sin(_hurt_left * 61.0) * 0.068 * shake, shake * 0.022, 0)
	camera.rotation_degrees = Vector3(-PITCH, 0, sin(_hurt_left * 45.0) * shake * 0.72)
	var view := get_viewport().get_visible_rect().size
	# 狹長視窗保留兩側的敵人，詞牌仍由同一台相機投影。
	var fit := maxf(1.0, MIN_VIEW_ASPECT * view.y / maxf(view.x, 1.0))
	camera.fov = rad_to_deg(2.0 * atan(tan(deg_to_rad(FIELD_OF_VIEW * 0.5)) * fit)) if fit > 1.0 else FIELD_OF_VIEW


func _make_actor(kind: String, id: int) -> Node3D:
	var actor := Creature.new()
	add_child(actor)
	actor.setup(kind, id)
	var shadow := MeshInstance3D.new()
	shadow.name = "ContactShadow"
	shadow.mesh = _shadow_mesh(Vector2(2.0, 1.13) if Campaign.WALKING_BOSSES.has(kind) else Vector2(1.72, 0.95))
	shadow.material_override = _shadow
	shadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	shadow.position = Vector3(-0.06, 0.015, 0.05)
	actor.add_child(shadow)
	return actor


func _sync_actors(delta: float) -> void:
	var present := {}
	var lead: Dictionary = game.attacking_enemy()
	var leading_id := int(lead.get("id", -1))
	var follow := 1.0 - exp(-8.0 * delta)
	var front := _front_poses(leading_id) if game.horde else {}
	for enemy in game.enemies:
		var id := int(enemy.id)
		present[id] = true
		var pose: Transform3D = front[id] if front.has(id) else _enemy_pose(enemy, leading_id)
		if not _actors.has(id):
			_actors[id] = _make_actor(enemy.kind, id)
			_actors[id].transform = pose
		var actor: Creature = _actors[id]
		actor.waiting = (enemy.slot < 0 and game.combat_time - enemy.entry_time > game.WALK_IN_TIME) or (
			enemy.slot >= 0 and id != leading_id and game.seconds_left(enemy) <= game.ATTACK_HANDOFF_SECONDS + 0.00001)
		if game.horde and actor.waiting and enemy.slot < 0:
			var steps := _rear_steps(enemy, game.combat_time - enemy.entry_time)
			actor.waiting = is_equal_approx(steps, floorf(steps))
			if enemy.has("follow_slot"):
				actor.waiting = enemy.follow_progress >= 1.0
		# 未亮牌的後援留在場景陰影裡。補位只改明暗，不額外縮放。
		actor.in_shadow = enemy.slot < 0 and (
			_station < 3 or _station == Campaign.FINAL_STAGE or Campaign.STAGES[_station].id in PAPER_STAGES)
		if not front.has(id) or absf(pose.origin.x) > 0.12:
			actor.face_right(pose.origin.x < 0.0)

		actor.show()
		# 正常步伐與完成一字後沿來路退回都遵循同一條實體地面路徑。
		var impact := _horde_impact(enemy)
		var weight := follow
		if enemy.slot >= 0:
			# 最後一步取消平滑造成的延遲，避免模型已扣血，腳底還在半途。
			var timing: float = 1.0 - smoothstep(0.26, 1.25, game.seconds_left(enemy))
			weight = 1.0 if impact else lerpf(follow, 1.0, maxf(timing, smoothstep(0.78, 0.98, enemy.progress)))
		var desired := actor.transform.interpolate_with(pose, weight)
		actor.transform = _limit_actor_motion(actor.transform, desired, delta)
		# 只由即將造成傷害的那隻預告；計時、腳底和字牌錨點都由原本的路徑決定。
		var seconds: float = game.seconds_left(enemy) if id == leading_id else INF
		actor.pose_lunge(seconds, impact, game.horde != null)
	for id in _actors.keys():
		var actor: Creature = _actors[id]
		actor.motion = motion
		var animate_delta := 0.0 if game.state == "defeat" else delta
		if (not present.has(id) and not actor.dying) or not actor.animate(animate_delta, game.target_id == id):
			_actors.erase(id)
			actor.hide()
			actor.queue_free()


func reset() -> void:
	for actor in _actors.values():
		actor.hide()
		actor.queue_free()
	_actors.clear()
	_hurt_left = 0.0
	scenery_time = 0.0
	_omen_start = -1.0
	_pose_stage(2)


func sync(delta: float) -> void:
	if game == null or game.state == "paused":
		return
	var station: int = game.stage_index
	_hurt_left = maxf(0.0, _hurt_left - delta)
	# 一般換景保持鏡位，首幀就能看見新場景。亮度跟著進場時間，暫停時同步停住。
	var brightness := 1.0
	if game.state == "travel" and game.entrance.is_empty():
		brightness = lerpf(0.22, 1.0, smoothstep(0.0, 1.0, game.travel_progress))
	_pose_stage(station, brightness)
	# 進場就開始播放，與出題、首鍵及攻擊倒數分開計時。
	if game.state in ["travel", "combat", "boss"]:
		scenery_time += delta
	var event := Scenery.omen_at(game.combat_time - _omen_start) if _omen_start >= 0.0 else 0.0
	Scenery.advance(_scenery, motion, scenery_time, event)
	_sync_actors(delta)


func attack_visible(id: int) -> bool:
	return _actors.has(id) and (_actors[id].is_attacking() or _actors[id].rushing)


func rush_visible(id: int) -> bool:
	return _actors.has(id) and _actors[id].rushing


func marker_visible(id: int) -> bool:
	# 詞牌於交戰才啟用。在進站動畫的最後一段，演員已離開柱後。
	return _actors.has(id) and _actors[id].visible and not _actors[id].dying


# 以實際腳底落點分區，包含擊退位移，排除死亡殘影。
func crowd_counts() -> Vector3i:
	var counts := Vector3i.ZERO
	var rear_band := 0.055
	var front := _depth_at_art_y(0.78)
	for enemy in game.enemies:
		if marker_visible(enemy.id):
			var depth: float = CAMERA_HOME.z - _actors[enemy.id].position.z
			var u: float = 0.5 + _actors[enemy.id].position.x / _floor_width(depth)
			var rear := minf(0.66, _rear_row(u, 0.0) + rear_band)
			if depth >= _depth_at_art_y(rear):
				counts.x += 1
			elif depth > front:
				counts.y += 1
			else:
				counts.z += 1
	return counts


func marker_depth(id: int) -> float:
	# Use the rendered feet, including recoil, rather than the combat timer.
	return -camera.to_local(_actors[id].global_position).z if _actors.has(id) else INF


func marker_position(id: int) -> Vector3:
	if _actors.has(id):
		var actor: Creature = _actors[id]
		return actor.to_global(actor.marker_position())
	return camera.global_position - camera.global_transform.basis.z * 5.0


func face_rect(id: int, minimum_scale: float = 1.2) -> Rect2:
	var actor: Creature = _actors.get(id)
	if actor == null or actor.scale.y < minimum_scale:
		return Rect2()
	var face := actor.face_position()
	# 前傾時頭會低於原本的臉部中心，避讓區不可把自己的牌往上頂。
	var top := minf(face.y + 0.30, actor.marker_position().y)
	var upper := camera.unproject_position(actor.to_global(Vector3(face.x - 0.38, top, 0.0)))
	var lower := camera.unproject_position(actor.to_global(Vector3(face.x + 0.38, minf(face.y - 0.32, top - 0.32), 0.0)))
	return Rect2(upper, lower - upper)


func struck(id: int, eliminated: bool) -> void:
	if eliminated and not game.horde and motion == 2 and _hurt_left <= 0.0:
		var district := PAPER_STAGES.find(Campaign.STAGES[game.stage_index].id)
		if district >= 0 and game.stage_kills == [4, 5, 7][district]:
			_omen_start = game.combat_time
	if _actors.has(id):
		_actors[id].strike(eliminated)


func hurt() -> void:
	_omen_start = -1.0
	_hurt_left = 0.26
