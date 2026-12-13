extends MultiMeshInstance3D

# 單次受擊共用一組圖塊。座標為小怪本地單位，身高約 2，前方是 +Z。
enum { STATION, CASTLE, OCEAN, PAPER, GLINT }
const INKS := [
	[Color("542f20"), Color("d07d31"), Color("f4bd64"), Color("ffefbf")],
	[Color("590f24"), Color("ad1936"), Color("ef404b"), Color("ffab86")],
	[Color("246d81"), Color("49b6ba"), Color("9df2ea"), Color("f6ffff")],
	[Color("702a20"), Color("d35131"), Color("f2ab62"), Color("fff2c7")],
	[Color("aa6529"), Color("f1be72"), Color("fff5bd"), Color.WHITE],
]
const PIXELS := [
	[ # 剪過孔的半截車票
		"111111111111.",
		"1433333333341",
		"131113133.331",
		".3333313...31",
		"131333133.331",
		"1232222222321",
		".11111111111.",
	],
	[ # 捲邊玫瑰瓣
		"...111.11.",
		"..14331331",
		".143333231",
		".133332321",
		"1333323221",
		"133323221.",
		"13223221..",
		"1222211...",
		"12111.....",
		"11........",
	],
	[ # 透明泡膜，左上兩級高光、底緣折光
		"...22222...",
		"..344...2..",
		".34......2.",
		"24........1",
		"24........1",
		"2.........1",
		"2........21",
		"1.......321",
		".1.....321.",
		"..1222321..",
		"...11111...",
	],
	[ # 飄散的紅印摺紙，紙角翻出背面
		"........34.",
		"......3443.",
		"....344443.",
		"..34442243.",
		"3444422433.",
		".344243332.",
		"..34333222.",
		"...3222211.",
		"...21.11...",
		"...1.......",
	],
	[
		"....2....",
		"....3....",
		"....4....",
		"...343...",
		"234444432",
		"...343...",
		"....4....",
		"....3....",
		"....2....",
	],
]
static var _tiles := {}

var _world: int = STATION
var _eliminated := false
var _phase := 0.0
var _away := 1.0


static func _tile(kind: int) -> QuadMesh:
	if _tiles.has(kind):
		return _tiles[kind]
	var rows: Array = PIXELS[kind]
	var image := Image.create(rows[0].length(), rows.size(), false, Image.FORMAT_RGBA8)
	image.fill(Color.TRANSPARENT)
	for y in rows.size():
		for x in image.get_width():
			var ink := "1234".find(rows[y][x])
			if ink >= 0:
				image.set_pixel(x, y, INKS[kind][ink])
	var ink_material := StandardMaterial3D.new()
	ink_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ink_material.cull_mode = BaseMaterial3D.CULL_DISABLED
	ink_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	ink_material.vertex_color_use_as_albedo = true
	ink_material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	ink_material.albedo_texture = ImageTexture.create_from_image(image)
	var tile := QuadMesh.new()
	tile.material = ink_material
	tile.size = Vector2(image.get_size()) / image.get_width()
	_tiles[kind] = tile
	return tile


func start(world_index: int, eliminated: bool, seed_id: int, origin: Vector3, facing_right: bool) -> void:
	_world = world_index
	_eliminated = eliminated
	_phase = fmod(float(seed_id) * 2.39996, TAU)
	_away = -1.0 if facing_right else 1.0
	position = origin + Vector3(0, 0, 0.065)
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_colors = true
	multimesh.mesh = _tile(_world if eliminated else GLINT)
	multimesh.instance_count = 7 if eliminated else 3
	update_at(0.0)


# 由宿主提供累計秒數，不讀取引擎時鐘或抽題亂數。暫停、重播與低幀率走同一條弧線。
func update_at(age: float) -> void:
	var duration := 0.58 if _eliminated else 0.21
	visible = age > 0.0 and age < duration
	if not visible:
		return
	for i in multimesh.instance_count:
		var delay := float(i % 3) * 0.012
		var t := clampf((age - delay) / (duration - delay), 0.0, 1.0)
		var spread := t * (2.0 - t)
		var phase := _phase + i * 2.39996
		var side := _away if i % 2 == 0 else -_away
		var strength := 0.5 + 0.5 * sin(phase)
		var alpha := smoothstep(0.0, 0.08, t) * (1.0 - smoothstep(0.55, 1.0, t))
		var tint := Color.WHITE
		var angle := phase + side * t * (3.2 + 2.8 * strength)
		var tilt := sin(phase + 9.0 * t) * 1.24
		var width := 0.10 + 0.08 * strength
		var x := (0.49 + strength * 0.37) * side * spread
		var y := (1.35 + 0.55 * cos(phase)) * t - 1.72 * t * t
		if not _eliminated:
			tint = INKS[_world][2].lightened(0.5)
			angle = 0.3 * side * t
			tilt = 0.0
			width *= 0.8 - 0.4 * t
			x *= 0.5
			y = cos(phase) * 0.34 * spread
		elif _world == OCEAN:
			# 先向外散開，水阻減速後交給浮力。高光保持朝上。
			x = x * 0.67 + 0.07 * sin(phase + t * TAU) * spread
			y = (0.65 + 0.24 * cos(phase)) * t * t + 0.14 * spread
			angle = 0.0
			tilt = 0.0
			width *= 0.67 + 0.42 * t
		elif _world == CASTLE:
			x += 0.12 * sin(phase + t * 8.0) * spread
			y += 0.19 * t * t
			angle *= 0.66
		elif _world == PAPER:
			# 灰燼托住紙角，向背風處滑出。
			x += _away * 0.22 * t * t
			y += 0.45 * t * t + 0.08 * sin(phase + t * 12.0) * spread
			angle = side * (0.7 + 0.8 * sin(phase + 7.0 * t))
		# 落地或飄到字牌下緣前收掉，低伏與躍起中的怪都依實際擊中高度判斷。
		var height := position.y + y
		tint.a = alpha * smoothstep(0.02, 0.16, height) * (1.0 - smoothstep(1.9, 2.1, height))
		var axes := Basis(Vector3.BACK, angle) * Basis(Vector3.RIGHT, tilt)
		var offset := Vector3(x, y, 0.04 * strength * spread)
		multimesh.set_instance_transform(i, Transform3D(axes.scaled(Vector3.ONE * width), offset))
		multimesh.set_instance_color(i, tint)
