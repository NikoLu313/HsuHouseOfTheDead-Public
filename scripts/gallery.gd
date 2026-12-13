extends Control

signal closed()
signal motion_requested(mode: int)
signal stage_selected(stage: int)
signal ending_requested()
const Campaign := preload("res://scripts/campaign.gd")
const Scenery := preload("res://scripts/scenery_motion.gd")
const SCENE_HINTS := {
	"platform": "右上簷燈搖晃，左下泛起水紋",
	"last-train": "左側車窗有人影走過",
	"ticket-hall": "左側售票窗的簾子升降",
	"gate": "左上紅葉輕擺，外側旗面起伏",
	"banquet": "燭芯上的火苗各自明滅",
	"belfry": "左上銅鐘牽動長繩",
	"wharf": "左上吊鉤隨海流搖擺",
	"theater": "左上水母收傘上浮",
	"beacon": "右上塔燈掃過深水",
	"paper-ferry": "右上魚燈擺尾，流蘇跟著晃",
	"paper-alley": "兩側紙人各自搖擺",
	"paper-shrine": "祠門兩側的紅綢隨風翻動",
	"printshop": "抬頭看晾在繩上的車票",
}
const BossMotion := preload("res://scripts/boss_motion.gd")
const LevelGame := preload("res://scripts/level_game.gd")
const WORD_END := BossMotion.PREVIEW_WORD
const BITE_END := WORD_END + LevelGame.BOSS_BITE_TIME
const CYCLE := BITE_END + LevelGame.BOSS_HURT_TIME
var boss_motion := BossMotion.new()
const Creature := preload("res://scripts/station_creature.gd")

var stage := 0
var entry := 0
var elapsed := 0.0
var creature: Creature
var studio: SubViewport
var camera: Camera3D
var entries: Array[Dictionary] = []
var hint_fade: Tween
var scenery := Scenery.preview()
var motion := 2
var _skip_frame := false


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	resized.connect(_fit_book)
	visibility_changed.connect(_update_studio)
	_fit_book()
	%Page.gui_input.connect(_on_art_input)
	%ZoomView.gui_input.connect(_on_art_input)
	%Return.pressed.connect(closed.emit)
	%EndingReplay.pressed.connect(_request_ending)
	%Motion.pressed.connect(_cycle_motion)
	%Previous.pressed.connect(_turn.bind(-1))
	%Next.pressed.connect(_turn.bind(1))
	for i in Campaign.STAGES.size():
		var world: int = Campaign.STAGES[i].world
		if i == 0 or Campaign.STAGES[i - 1].world != world:
			_tab(%WorldTabs, Campaign.WORLDS[world], _select_stage.bind(i))


func _fit_book() -> void:
	# 保留七個項目與翻頁列，短視窗優先讓出圖片高度。
	var compact := size.y < 620.0
	for side in ["margin_top", "margin_bottom"]:
		$Margin.add_theme_constant_override(side, 5 if compact else 12)
	$Margin/Book.add_theme_constant_override("separation", 3 if compact else 7)
	$Margin/Book/Head/Title.add_theme_font_size_override("font_size", 24 if compact else 30)
	$Margin/Book/Spread/Sidebar.add_theme_constant_override("separation", 2 if compact else 5)


func _update_studio() -> void:
	if studio:
		# 等材質被看到才更新會讓剛翻到的第一幀空白，離開角色頁就停畫。
		var active: bool = is_visible_in_tree() and %Actor.visible
		studio.render_target_update_mode = SubViewport.UPDATE_ALWAYS if active else SubViewport.UPDATE_DISABLED


# 設定集與實戰共用同一名 3D 演員。
func _display_creature(id: String) -> void:
	if studio == null:
		studio = SubViewport.new()
		studio.size = Vector2i(528, 528)
		studio.own_world_3d = true
		studio.transparent_bg = true
		add_child(studio)
		camera = Camera3D.new()
		camera.set_orthogonal(2.56, 0.1, 10.0)
		studio.add_child(camera)
	creature = Creature.new()
	studio.add_child(creature)
	creature.setup(id, 0)
	creature.face_right(id != "porter")
	camera.size = 2.56
	camera.position = Vector3(0, 1.08, 4)
	if Campaign.WALKING_BOSSES.has(id):
		# 快攻首領身高 2.25。以整格原畫留邊，展翼、伸手與倒地都不另裁切。
		var figure: Sprite3D = creature._figure
		var cell := figure.texture.get_size() / Vector2(figure.hframes, figure.vframes)
		camera.size = maxf(2.70, maxf(cell.x, cell.y) * figure.pixel_size + 0.16)
		camera.position.y = figure.position.y
	%Actor.texture = studio.get_texture()


func open() -> void:
	show()
	_select_stage(stage)
	_set_zoomed(false)


func set_ending_unlocked(unlocked: bool) -> void:
	%EndingReplay.disabled = not unlocked
	%EndingReplay.text = "重看破關動畫  R" if unlocked else "破關動畫　正篇通關後解鎖"
	%EndingReplay.mouse_default_cursor_shape = CURSOR_POINTING_HAND if unlocked else CURSOR_ARROW
	%EndingReplay.focus_mode = FOCUS_ALL if unlocked else FOCUS_NONE


func _request_ending() -> void:
	# 放大檢視時隱藏標題列，快捷鍵也一併停用。播放前後保留選中的景與頁。
	if %EndingReplay.is_visible_in_tree() and not %EndingReplay.disabled:
		ending_requested.emit()


func _cycle_motion() -> void:
	if %Motion.visible:
		motion_requested.emit(posmod(motion - 1, Scenery.MODES.size()))


func set_motion(mode: int) -> void:
	motion = mode
	%Motion.text = "%s  F3" % Scenery.MODES[mode]
	if is_visible_in_tree() and not entries.is_empty():
		_draw_frame()
		if %ZoomView.visible:
			_show_zoom_hint()


func _on_art_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		accept_event()
		_set_zoomed(not %ZoomView.visible)


func _set_zoomed(zoomed: bool) -> void:
	%ZoomView.visible = zoomed
	$Margin.visible = not zoomed
	if not zoomed:
		%Next.grab_focus()
		return
	_sync_zoom()
	if entries[entry].has("boss"):
		_draw_boss(entries[entry])
	_show_zoom_hint()


func _show_zoom_hint() -> void:
	var hint := $ZoomView/ZoomHint
	var mode := "　　%s F3" % Scenery.MODES[motion] if %Motion.visible else ""
	hint.text = "← → 翻頁　　PgUp / PgDn 換場景%s　　點圖或按 Esc 縮回" % mode
	if hint_fade:
		hint_fade.kill()
	hint.modulate.a = 1.0
	hint_fade = create_tween()
	hint_fade.tween_property(hint, "modulate:a", 0.0, 0.4).set_delay(2.4)


func _sync_zoom() -> void:
	%ZoomScenery.visible = %Actor.visible
	%ZoomScenery.texture = %Backdrop.texture if %Actor.visible else null
	%ZoomScenery.material = scenery if %Actor.visible else null
	%ZoomImage.material = scenery if entry == 0 else null
	var art: TextureRect = %Actor if %Actor.visible else %Backdrop
	%ZoomImage.texture_filter = art.texture_filter
	%ZoomImage.texture = art.texture


func _tab(row: Container, caption: String, action: Callable) -> Button:
	var button := Button.new()
	button.text = caption
	button.toggle_mode = true
	button.add_theme_font_size_override("font_size", 16)
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.pressed.connect(action)
	row.add_child(button)
	return button


func _clear(row: Container) -> void:
	for node in row.get_children():
		row.remove_child(node)
		node.queue_free()


func _select_stage(index: int) -> void:
	stage = posmod(index, Campaign.STAGES.size())
	var place: Dictionary = Campaign.STAGES[stage]
	Scenery.select(scenery, stage)
	for i in %WorldTabs.get_child_count():
		%WorldTabs.get_child(i).set_pressed_no_signal(i == place.world)
	_clear(%StageTabs)
	for i in Campaign.STAGES.size():
		var data: Dictionary = Campaign.STAGES[i]
		if data.world == place.world:
			var tab := _tab(%StageTabs, data.code + "　" + data.name, _select_stage.bind(i))
			tab.set_pressed_no_signal(stage == i)
	entries.assign([{"kind": "場景", "name": place.name, "description": place.description, "picture": place.picture}])
	for id: String in place.kinds:
		var mob: Dictionary = Campaign.MOBS[id]
		entries.append({"kind": "小怪", "name": mob.name, "description": mob.description,
			"mob_id": id})
	var forms := Campaign.forms(stage)
	for i in forms.size():
		var id: String = forms[i]
		var description := "%s每十隻出現一位首領。困難屍潮則由十五位首領輪流快攻。" % Campaign.WORLDS[place.world]
		if stage == Campaign.FINAL_STAGE:
			description = "末代鑄字師的第%s形態。\n在無字印刷所的困難屍潮中，與其他首領輪流快攻。" % ["一", "二", "三"][i]
		entries.append({"kind": "屍潮首領",
			"name": Campaign.BOSSES[id].name + "・小怪版", "description": description,
			"mob_id": Campaign.walker_for_boss(id), "boss_id": id})
	for id: String in forms:
		var boss: Dictionary = Campaign.BOSSES[id]
		entries.append({"kind": "末代鑄字師" if stage == Campaign.FINAL_STAGE else "首領",
			"name": boss.name, "description": boss.description, "boss": boss, "boss_id": id})
	_clear(%Entries)
	for i in entries.size():
		var tab := _tab(%Entries, entries[i].name, _select_entry.bind(i))
		tab.alignment = HORIZONTAL_ALIGNMENT_LEFT
		# 保留原字級，收窄上下留白，讓 900×550 也能一次看完七頁目錄。
		for state in [&"normal", &"hover", &"pressed"]:
			var style: StyleBox = tab.get_theme_stylebox(state).duplicate()
			style.content_margin_top = 5
			style.content_margin_bottom = 5
			tab.add_theme_stylebox_override(state, style)
	_select_entry(0)
	if is_visible_in_tree():
		stage_selected.emit(stage)


func _turn(step: int) -> void:
	_select_entry(posmod(entry + step, entries.size()))


func _select_entry(index: int) -> void:
	entry = index
	elapsed = 0.0
	var data := entries[entry]
	%Category.text = "%s　／　%s" % [Campaign.STAGES[stage].code, data.kind]
	%Name.text = data.name
	%Name.add_theme_font_size_override("font_size", 21 if data.has("mob_id") and data.has("boss_id") else 23)
	%Description.text = data.description
	for i in %Entries.get_child_count():
		%Entries.get_child(i).set_pressed_no_signal(i == entry)
	%Backdrop.material = null if data.has("boss") else scenery
	%ZoomImage.material = null
	%ZoomScenery.material = null
	%Backdrop.texture = Campaign.STAGES[stage].picture
	if creature:
		creature.free()
		%Actor.texture = null
	%Shade.visible = data.has("mob_id")
	%Actor.visible = data.has("mob_id")
	if %Actor.visible:
		_display_creature(data.mob_id)
	_update_studio()
	if %ZoomView.visible:
		_sync_zoom()
		_show_zoom_hint()
	_draw_frame()


func resume_preview() -> void:
	_skip_frame = true
	set_process(true)


func _process(delta: float) -> void:
	if _skip_frame:
		_skip_frame = false
		return
	if not is_visible_in_tree() or entries.is_empty():
		return
	elapsed += delta
	_draw_frame()


func _draw_frame() -> void:
	var data := entries[entry]
	if not data.has("boss"):
		# 圖鑑沒有擊殺事件，每輪在第 3 秒示範一次紙城的短演出。
		var event := 0.0
		if Campaign.STAGES[stage].id in Scenery.PAPER_STAGES:
			event = Scenery.omen_at(fmod(elapsed, 6.0) - 3.0)
		Scenery.advance(scenery, motion, elapsed, event)
	if data.has("mob_id"):
		%Pose.text = creature.preview_at(elapsed, motion)
	elif data.has("boss"):
		_draw_boss(data)
	else:
		if motion == 0:
			%Pose.text = "按 F3 播放動景"
		elif motion == 2 and Campaign.STAGES[stage].id == "wharf":
			%Pose.text = "吊鉤搖擺，右上魚群游過船頂"
		elif motion == 2 and Campaign.STAGES[stage].id == "belfry":
			%Pose.text = "蝙蝠掠過血月，兩側燈火明滅"
		elif motion == 2 and Campaign.STAGES[stage].id == "paper-ferry":
			%Pose.text = "左側樹梢輕擺，右上魚燈擺尾"
		else:
			%Pose.text = SCENE_HINTS[Campaign.STAGES[stage].id]


func _draw_boss(data: Dictionary) -> void:
	# 四秒待機、三秒蓄勢，再分別示範撲擊與受擊。放大共用同一幀。
	var moment := fmod(elapsed, CYCLE)
	var phase := "word"
	var start := 0.0
	var art: Texture2D = data.boss.stance
	var caption := "貼臉對峙"
	if moment >= BITE_END:
		phase = "hurt"
		start = BITE_END
		art = data.boss.hit
		caption = data.boss.recoil
	elif moment >= WORD_END:
		phase = "bite"
		start = WORD_END
		art = data.boss.attack
		caption = data.boss.attack_name
	elif moment >= BossMotion.PREVIEW_IDLE:
		caption = "出手預兆"
	%Pose.text = caption
	%Backdrop.texture = art
	boss_motion.preview(data.boss_id, phase, moment - start, motion, floori(elapsed / CYCLE))
	%Backdrop.material = boss_motion.material
	if %ZoomView.visible:
		%ZoomImage.texture = art
		%ZoomImage.material = boss_motion.material


func handle_key(key: int) -> bool:
	match key:
		KEY_ESCAPE:
			if %ZoomView.visible:
				_set_zoomed(false)
			else:
				closed.emit()
		KEY_SPACE: _set_zoomed(not %ZoomView.visible)
		KEY_R: _request_ending()
		KEY_F3: _cycle_motion()
		KEY_LEFT: _turn(-1)
		KEY_RIGHT: _turn(1)
		KEY_PAGEUP: _select_stage(stage - 1)
		KEY_PAGEDOWN: _select_stage(stage + 1)
		_: return false
	return true
