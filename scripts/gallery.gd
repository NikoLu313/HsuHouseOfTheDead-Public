extends Control

signal closed()
const Campaign := preload("res://scripts/campaign.gd")
const WALK_FRAMES := [0, 1, 2, 1, 0, 1, 2, 1, 3, 3, 4, 4]

var stage := 0
var entry := 0
var elapsed := 0.0
var atlas := AtlasTexture.new()
var entries: Array[Dictionary] = []
var hint_fade: Tween


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	%Page.gui_input.connect(_on_art_input)
	%ZoomView.gui_input.connect(_on_art_input)
	%Return.pressed.connect(closed.emit)
	%Previous.pressed.connect(_turn.bind(-1))
	%Next.pressed.connect(_turn.bind(1))
	for i in Campaign.WORLDS.size():
		_tab(%WorldTabs, Campaign.WORLDS[i], _select_stage.bind(i * 3))


func open() -> void:
	show()
	_select_stage(stage)
	_set_zoomed(false)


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
	var hint := $ZoomView/ZoomHint
	if hint_fade:
		hint_fade.kill()
	hint.modulate.a = 1.0
	hint_fade = create_tween()
	hint_fade.tween_property(hint, "modulate:a", 0.0, 0.4).set_delay(2.4)


func _sync_zoom() -> void:
	%ZoomScenery.visible = %Actor.visible
	%ZoomScenery.texture = %Backdrop.texture if %Actor.visible else null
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
		entries.append({"kind": "小怪", "name": mob.name, "description": mob.description, "sheet": mob.sheet})
	for id: String in Campaign.forms(stage):
		var boss: Dictionary = Campaign.BOSSES[id]
		entries.append({"kind": "末代鑄字師" if stage == Campaign.FINAL_STAGE else "首領",
			"name": boss.name, "description": boss.description, "boss": boss})
	_clear(%Entries)
	for i in entries.size():
		var tab := _tab(%Entries, entries[i].name, _select_entry.bind(i))
		tab.alignment = HORIZONTAL_ALIGNMENT_LEFT
	_select_entry(0)


func _turn(step: int) -> void:
	_select_entry(posmod(entry + step, entries.size()))


func _select_entry(index: int) -> void:
	entry = index
	elapsed = 0.0
	var data := entries[entry]
	%Category.text = "%s　／　%s" % [Campaign.STAGES[stage].code, data.kind]
	%Name.text = data.name
	%Description.text = data.description
	for i in %Entries.get_child_count():
		%Entries.get_child(i).set_pressed_no_signal(i == entry)
	%Backdrop.texture = Campaign.STAGES[stage].picture
	%Shade.visible = data.has("sheet")
	%Actor.visible = data.has("sheet")
	if %Actor.visible:
		atlas.atlas = data.sheet
		%Actor.texture = atlas
	_draw_frame()
	if %ZoomView.visible:
		_sync_zoom()


func _process(delta: float) -> void:
	if not is_visible_in_tree() or entries.is_empty():
		return
	elapsed += delta
	_draw_frame()


func _draw_frame() -> void:
	var data := entries[entry]
	if data.has("sheet"):
		var frame: int = WALK_FRAMES[floori(elapsed * 4.5) % WALK_FRAMES.size()]
		var side := atlas.atlas.get_height()
		atlas.region = Rect2(frame * side, 0, side, side)
		%Pose.text = "移動" if frame < 3 else ("受擊" if frame == 3 else "倒地")
	elif data.has("boss"):
		var moment := fmod(elapsed, 3.8)
		if moment < 1.8:
			%Backdrop.texture = data.boss.stance
			%Pose.text = "貼臉對峙"
		elif moment < 2.7:
			%Backdrop.texture = data.boss.hit
			%Pose.text = "命中後仰"
		else:
			%Backdrop.texture = data.boss.attack
			%Pose.text = data.boss.attack_name
		if %ZoomView.visible:
			%ZoomImage.texture = %Backdrop.texture
	else:
		%Pose.text = ""


func handle_key(key: int) -> bool:
	match key:
		KEY_ESCAPE:
			if %ZoomView.visible:
				_set_zoomed(false)
			else:
				closed.emit()
		KEY_SPACE: _set_zoomed(not %ZoomView.visible)
		KEY_LEFT: _turn(-1)
		KEY_RIGHT: _turn(1)
		KEY_PAGEUP: _select_stage(stage - 1)
		KEY_PAGEDOWN: _select_stage(stage + 1)
		_: return false
	return true
