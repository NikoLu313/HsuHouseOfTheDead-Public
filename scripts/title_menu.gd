extends Control

signal start_requested()
signal continue_requested()
signal boss_requested(stage: int, form: int)
signal horde_requested(stage: int)
signal exit_requested()

const LevelGame := preload("res://scripts/level_game.gd")
const ENGLISH_TITLE := "Hsu’s House of the Dead"
const HordeCard := preload("res://scenes/horde_card.tscn")
const HORDE_KEYS := [KEY_1, KEY_2, KEY_3, KEY_4, KEY_5, KEY_6, KEY_7, KEY_8, KEY_9, KEY_0, KEY_MINUS, KEY_EQUAL]
var has_checkpoint := false
var last_horde_stage := 0
var _hard_column := 1
@onready var _navigation_text: String = %NavigationHint.text


func _ready() -> void:
	# Anchor against the actual button after instancing the exported caption scene.
	for button: Button in %MenuOptions.get_children():
		var caption: Label = button.get_node("English")
		caption.set_anchors_and_offsets_preset(Control.PRESET_RIGHT_WIDE)
		caption.offset_left = -95.0
		caption.offset_right = -15.0
	%ChapterName.text = " ／ ".join(LevelGame.Campaign.WORLDS.slice(0, -1))
	%BrandTitle.accessibility_name = "%s　%s" % [ProjectSettings.get_setting("application/config/name"), ENGLISH_TITLE]
	%Version.text = "v%s" % ProjectSettings.get_setting("application/config/version")
	%StartGame.pressed.connect(_new_campaign)
	%ConfirmNew.confirmed.connect(start_requested.emit)
	%ContinueGame.pressed.connect(continue_requested.emit)
	%BossChallenge.pressed.connect(open_boss_picker)
	%BossBack.pressed.connect(_close_book.bind(%BossPicker, %BossChallenge))
	for stage in LevelGame.STAGES.size():
		var place: Dictionary = LevelGame.STAGES[stage]
		var forms := LevelGame.Campaign.forms(stage)
		for form in forms.size():
			var option := Button.new()
			var boss: Dictionary = LevelGame.Campaign.BOSSES[forms[form]]
			var code: String = place.code if forms.size() == 1 else "終戰 %d" % (form + 1)
			option.text = "%s　%s" % [code, boss.name]
			option.custom_minimum_size = Vector2(205, 46)
			option.pressed.connect(boss_requested.emit.bind(stage, form))
			%BossChoices.add_child(option)
	%HordeMode.pressed.connect(open_horde_picker)
	%HordeRandom.pressed.connect(func(): horde_requested.emit(randi_range(0, LevelGame.STAGES.size() - 1)))
	%HordeBack.pressed.connect(_close_book.bind(%HordePicker, %HordeMode))
	for stage in LevelGame.Campaign.FINAL_STAGE:
		var place: Dictionary = LevelGame.STAGES[stage]
		var card: Button = HordeCard.instantiate()
		# 900 × 550 視窗需同時容納四排縮圖、困難入口和底部操作提示。
		card.custom_minimum_size.y = 78
		card.get_node("Preview").texture = place.picture
		card.get_node("Caption").text = "%s　%s" % [place.code, place.name]
		card.get_node("Key").visible = stage < HORDE_KEYS.size()
		if stage < HORDE_KEYS.size():
			card.get_node("Key").text = String.chr(HORDE_KEYS[stage])
		card.accessibility_name = "%s %s" % [place.code, place.name]
		card.pressed.connect(horde_requested.emit.bind(stage))
		%HordeChoices.add_child(card)
	%HordeHard.get_node("Preview").texture = LevelGame.STAGES[LevelGame.Campaign.FINAL_STAGE].picture
	%HordeHard.accessibility_name = "%s　%s　H" % [%HordeHard.get_node("Caption").text, %HordeHard.get_node("Detail").text]
	%HordeHard.pressed.connect(horde_requested.emit.bind(LevelGame.Campaign.FINAL_STAGE))
	%HowTo.pressed.connect(open_guide)
	%GalleryButton.pressed.connect(open_gallery)
	%Gallery.closed.connect(_close_book.bind(%Gallery, %GalleryButton))
	%ExitGame.pressed.connect(exit_requested.emit)
	%Back.pressed.connect(_close_book.bind(%HowToPanel, %HowTo))
	_build_keyboard()
	resized.connect(_fit_poster)
	_fit_poster()


func _fit_poster() -> void:
	# 超寬時把站長留在右側，避免為了填滿寬度裁掉鐘面。
	$Artwork.offset_left = maxf(0.0, size.x - size.y * 2.0)
	# 字型行高依平台而異。先收標題與留白，七列中英按鈕、鍵盤提示保留原字級。
	var room := clampf((size.y - 550.0) / 90.0, 0.0, 1.0)
	var height := roundf(lerpf(98.0, 154.0, room))
	%BrandTitle.custom_minimum_size = Vector2(ceilf(height * %BrandTitle.texture.get_size().aspect()), height)
	$Poster/RuleSpace.add_theme_constant_override("margin_top", roundi(lerpf(6, 11, room)))
	$Poster/RuleSpace.add_theme_constant_override("margin_bottom", roundi(lerpf(4, 8, room)))
	$Poster/OptionsSpace.custom_minimum_size.y = roundf(lerpf(8, 19, room))
	%MenuOptions.add_theme_constant_override("separation", roundi(lerpf(2, 4, room)))
	$Poster/HintSpace.custom_minimum_size.y = roundf(lerpf(7, 12, room))
	$HowToPanel/Center/Sheet/Content.add_theme_constant_override("separation", roundi(lerpf(3, 9, room)))
	%HordePicker/Sheet/Content/Header/Subtitle.text = "選擇關卡" if size.x >= 1000 else ""
	%HordePicker/Sheet/Content.add_theme_constant_override("separation", roundi(lerpf(5, 8, room)))
	%HordeChoices.add_theme_constant_override("v_separation", roundi(lerpf(6, 10, room)))
	%HordeHard.custom_minimum_size.y = roundf(lerpf(46, 56, room))


func _build_keyboard() -> void:
	for letters: String in ["QWERTYUIOP", "ASDFGHJKL", "ZXCVBNM"]:
		var row := HBoxContainer.new()
		row.alignment = BoxContainer.ALIGNMENT_CENTER
		row.add_theme_constant_override("separation", 5)
		%Keyboard.add_child(row)
		for letter in letters:
			var panel := PanelContainer.new()
			panel.custom_minimum_size = Vector2(61, 43)
			row.add_child(panel)
			var box := VBoxContainer.new()
			box.add_theme_constant_override("separation", 0)
			panel.add_child(box)
			var cap := Label.new()
			cap.text = letter
			cap.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			cap.add_theme_color_override("font_color", Color("ffc884"))
			cap.add_theme_font_size_override("font_size", 16)
			box.add_child(cap)
			var signs := PackedStringArray()
			for symbol: String in LevelGame.HSU:
				if LevelGame.HSU[symbol] == letter.to_lower():
					signs.append(symbol)
			var glyphs := Label.new()
			glyphs.text = " ".join(signs) if not signs.is_empty() else "—"
			glyphs.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			glyphs.add_theme_font_size_override("font_size", 14)
			box.add_child(glyphs)
	var tones := PackedStringArray()
	for symbol: String in ["一聲", "ˊ", "ˇ", "ˋ", "˙"]:
		var key: String = LevelGame.HSU[symbol]
		tones.append("%s  %s" % ["空白" if key == " " else key.to_upper(), symbol])
	%Tones.text = "聲調　" + "　　 ".join(tones)


func english_title() -> String:
	return ENGLISH_TITLE


func _new_campaign() -> void:
	if has_checkpoint:
		%ConfirmNew.popup_centered()
	else:
		start_requested.emit()


func open(point_name: String = "", disk_error: bool = false) -> void:
	show()
	%BossPicker.hide()
	%HordePicker.hide()
	%Gallery.hide()
	%HowToPanel.hide()
	$Poster.show()
	has_checkpoint = not point_name.is_empty()
	%ContinueGame.disabled = not has_checkpoint
	%ContinueGame.get_node("English").modulate.a = 1.0 if has_checkpoint else 0.45
	%ContinueGame.text = "接關　" + point_name if has_checkpoint else "接關　尚無紀錄"
	%ContinueGame.tooltip_text = "從紀錄點恢復滿體力。未完成段落的分數會重算。"
	%NavigationHint.text = "存檔寫入失敗，本次仍可接關" if disk_error else _navigation_text
	if has_checkpoint:
		%ContinueGame.grab_focus()
	else:
		%StartGame.grab_focus()


func open_boss_picker() -> void:
	$Poster.hide()
	%BossPicker.show()
	%BossChoices.get_child(0).grab_focus()


func open_horde_picker() -> void:
	$Poster.hide()
	%HordePicker.show()
	if last_horde_stage == LevelGame.Campaign.FINAL_STAGE:
		%HordeHard.grab_focus()
	else:
		%HordeChoices.get_child(last_horde_stage).grab_focus()


func _picker_key(key: int, grid: GridContainer, back: Button) -> bool:
	var choices := grid.get_children()
	var regular := choices.size()
	var horde := grid == %HordeChoices
	if horde:
		choices.append(%HordeHard)
	var focused := get_viewport().gui_get_focus_owner()
	var pos := choices.find(focused)
	var columns := grid.columns
	match key:
		KEY_ESCAPE:
			back.pressed.emit()
		KEY_ENTER, KEY_KP_ENTER:
			if focused is Button:
				focused.pressed.emit()
		KEY_LEFT, KEY_RIGHT:
			if pos >= 0:
				choices[posmod(pos + (-1 if key == KEY_LEFT else 1), choices.size())].grab_focus()
			elif horde:
				var header := [%HordeRandom, back]
				if %HordeHistory.visible:
					header.insert(1, %HordeHistory)
				var step := -1 if key == KEY_LEFT else 1
				header[posmod(header.find(focused) + step, header.size())].grab_focus()
		KEY_UP, KEY_DOWN:
			if horde and focused == %HordeHard:
				if key == KEY_UP:
					choices[regular - columns + _hard_column].grab_focus()
				else:
					back.grab_focus()
			elif pos < 0:
				choices[0 if key == KEY_DOWN else (-1 if horde else -columns)].grab_focus()
			else:
				var next := pos + (-columns if key == KEY_UP else columns)
				if horde and next >= regular:
					_hard_column = pos % columns
					%HordeHard.grab_focus()
				elif horde and next < 0 and pos == 0:
					%HordeRandom.grab_focus()
				elif next < 0 or next >= regular:
					back.grab_focus()
				else:
					choices[next].grab_focus()
		_:
			return false
	return true


func open_guide() -> void:
	$Poster.hide()
	%HowToPanel.show()
	%Back.grab_focus()


func open_gallery() -> void:
	$Poster.hide()
	%Gallery.open()


func _close_book(book: Control, button: Button) -> void:
	book.hide()
	$Poster.show()
	button.grab_focus()


func handle_key(key: int) -> bool:
	if %HordePicker.visible:
		if key == KEY_R:
			%HordeRandom.pressed.emit()
			return true
		if key == KEY_H:
			%HordeHard.pressed.emit()
			return true
		if key >= KEY_KP_0 and key <= KEY_KP_9:
			key = KEY_0 + (key - KEY_KP_0)
		var stage := HORDE_KEYS.find(key)
		if stage >= 0 and stage < %HordeChoices.get_child_count():
			%HordeChoices.get_child(stage).pressed.emit()
			return true
		return _picker_key(key, %HordeChoices, %HordeBack)
	if %BossPicker.visible:
		return _picker_key(key, %BossChoices, %BossBack)
	if %Gallery.visible:
		return %Gallery.handle_key(key)
	if %HowToPanel.visible:
		if key in [KEY_ESCAPE, KEY_ENTER, KEY_KP_ENTER]:
			_close_book(%HowToPanel, %HowTo)
			return true
		return false
	var buttons: Array[Button] = []
	for button: Button in %MenuOptions.get_children():
		if not button.disabled:
			buttons.append(button)
	var index := buttons.find(get_viewport().gui_get_focus_owner())
	match key:
		KEY_UP, KEY_DOWN:
			var step := -1 if key == KEY_UP else 1
			buttons[posmod(index + step, buttons.size())].grab_focus()
		KEY_ENTER, KEY_KP_ENTER:
			buttons[maxi(index, 0)].pressed.emit()
		_:
			return false
	return true
