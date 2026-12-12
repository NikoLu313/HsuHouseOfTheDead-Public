extends SceneTree

const Campaign := preload("res://scripts/campaign.gd")
const Save := preload("res://scripts/campaign_save.gd")
const Model := preload("res://scripts/level_game.gd")
const MainScene := preload("res://scenes/main.tscn")

var main
var g: Model
var failures := 0
var scratch := "user://verify-campaign-%d.json" % OS.get_process_id()


func _initialize() -> void:
	create_timer(45.0).timeout.connect(func():
		push_error("Campaign verification timed out.")
		quit(1))
	call_deferred("run")


func check(condition: bool, message: String) -> bool:
	if not condition:
		failures += 1
		push_error(message)
	return condition


func boot() -> void:
	main = MainScene.instantiate()
	main.save_path = scratch
	root.add_child(main)
	main.set_process(false)
	g = main.game


func tap(code: int) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.pressed = true
	main._input(event)


func type_char() -> void:
	var sequence := g.keys()
	for i in range(g.typed.size(), sequence.size()):
		tap(String(sequence[i]).to_upper().unicode_at(0))


func tick(seconds: float) -> void:
	main._process(seconds)


func click_center(control: Control) -> void:
	for down in [true, false]:
		var event := InputEventMouseButton.new()
		event.position = control.get_global_rect().get_center()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = down
		root.push_input(event, true)


func gallery_zoom(menu: Control, book) -> void:
	book.get_node("%WorldTabs").get_child(2).pressed.emit()
	# Wait for the new entries and the nested containers to settle.
	await process_frame
	await process_frame
	var screen := menu.get_global_rect()
	var page: Control = book.get_node("%Page")
	var zoom: Control = book.get_node("%ZoomView")
	var image: TextureRect = book.get_node("%ZoomImage")
	check(book.get_global_rect().is_equal_approx(screen) and book.get_node("Margin").get_global_rect().is_equal_approx(screen), "Gallery does not fill the title menu")
	check(page.size.x >= root.get_visible_rect().size.x * 0.6 and page.size.y >= screen.size.y * 0.6, "Gallery preview too small")
	check(book.get_node("%Backdrop").size.is_equal_approx(page.size), "Gallery picture does not fill preview")
	click_center(page)
	await process_frame
	check(zoom.is_visible_in_tree() and zoom.get_global_rect().is_equal_approx(screen), "Gallery image did not expand")
	check(image.is_visible_in_tree() and image.texture == Campaign.STAGES[6].picture, "Wrong enlarged wharf picture")
	click_center(zoom)
	check(not zoom.visible and book.visible and book.stage == 6 and book.entry == 0, "Click should restore the wharf page")
	tap(KEY_SPACE)
	check(zoom.visible, "Space should enlarge the picture")
	tap(KEY_RIGHT)
	check(zoom.visible and book.entry == 1 and image.texture == book.atlas, "Enlarged creature navigation")
	tap(KEY_PAGEDOWN)
	check(zoom.visible and book.stage == 7 and image.texture == Campaign.STAGES[7].picture, "Enlarged scene navigation")
	tap(KEY_LEFT)
	check(zoom.visible and image.texture == book.entries.back().boss.stance, "Enlarged boss navigation")
	book._process(2.0)
	check(image.texture == book.entries.back().boss.hit, "Enlarged boss animation")
	tap(KEY_ESCAPE)
	check(not zoom.visible and book.visible and book.stage == 7 and book.entry == book.entries.size() - 1, "Escape should keep the current gallery page")


func books() -> void:
	var menu: Control = main.title_menu
	var version := "v%s" % ProjectSettings.get_setting("application/config/version")
	check(menu.get_node("%Version").text == version and main.get_window().title.ends_with(version), "Title version mismatch")
	var buttons: Array = menu.get_node("%MenuOptions").get_children()
	var expected := ["StartGame", "ContinueGame", "HordeMode", "BossChallenge", "HowTo", "GalleryButton", "ExitGame"]
	var captions := ["START", "CONTINUE", "HORDE", "BOSS FIGHT", "CONTROLS", "GALLERY", "QUIT"]
	for i in buttons.size():
		var button: Button = buttons[i]
		var english: Label = button.get_node("English")
		check(is_equal_approx(english.position.x + english.size.x, button.size.x - 15.0)
			and is_equal_approx(english.size.y, button.size.y), "Menu caption alignment: " + button.text)
		check(button.name == StringName(expected[i]) and button.get_node("English").text == captions[i], "Menu order or caption")
		check(button.get_theme_font_size("font_size") == 20 and button.get_node("English").get_theme_font_size("font_size") == 13, "Menu type size")
	var resume: Button = menu.get_node("%ContinueGame")
	var left := resume.get_theme_stylebox("normal").get_margin(SIDE_LEFT)
	var caption: Label = resume.get_node("English")
	var caption_width := caption.get_theme_font("font").get_string_size(caption.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x
	for stage in Campaign.STAGES.size():
		for form in Campaign.forms(stage).size():
			menu.open(main._point_name({"stage": Campaign.STAGES[stage].id, "encounter": "boss", "form": form}))
			var width := resume.get_theme_font("font").get_string_size(resume.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x
			check(left + width + 8.0 < buttons[0].get_parent().custom_minimum_size.x - 15.0 - caption_width, "Continue caption overlap: " + resume.text)
	menu.open()
	menu.get_node("%StartGame").grab_focus()
	tap(KEY_DOWN)
	check(root.gui_get_focus_owner() == menu.get_node("%HordeMode"), "Empty checkpoint should skip Continue")
	tap(KEY_DOWN)
	check(root.gui_get_focus_owner() == menu.get_node("%BossChallenge"), "Boss option should follow Horde")
	menu.get_node("%HowTo").pressed.emit()
	check(menu.get_node("%HowToPanel").visible, "Guide not shown")
	var keyboard: Container = menu.get_node("%Keyboard")
	var observed := {}
	for row in keyboard.get_children():
		for panel in row.get_children():
			var box: VBoxContainer = panel.get_child(0)
			var letter: String = box.get_child(0).text
			for glyph in box.get_child(1).text.split(" "):
				observed[glyph] = letter.to_lower()
	for symbol: String in Model.HSU:
		if symbol != "一聲":
			check(observed.get(symbol) == Model.HSU[symbol], "Incorrect key for " + symbol)
	check("空白  一聲" in menu.get_node("%Tones").text, "Space tone missing")
	tap(KEY_ESCAPE)
	menu.get_node("%GalleryButton").pressed.emit()
	var book = menu.get_node("%Gallery")
	var counts := {"場景": 0, "小怪": 0, "首領": 0, "末代鑄字師": 0}
	var scenes_seen := {}
	var sheets_seen := {}
	for stage in Campaign.STAGES.size():
		check(book.stage == stage, "Gallery stage navigation")
		var place: Dictionary = Campaign.STAGES[stage]
		var count: int = 1 + place.kinds.size() + Campaign.forms(stage).size()
		check(book.entries.size() == count, "Gallery roster " + place.id)
		for i in count:
			var data: Dictionary = book.entries[i]
			counts[data.kind] += 1
			check(book.entry == i and book.get_node("%Name").text == data.name, "Gallery entry name")
			if i == 0:
				var texture: Texture2D = book.get_node("%Backdrop").texture
				check(texture == place.picture, "Gallery location picture")
				scenes_seen[texture.resource_path] = true
			elif data.has("sheet"):
				check(book.atlas.atlas == Campaign.MOBS[place.kinds[i-1]].sheet, "Gallery sprite sheet")
				sheets_seen[data.sheet.resource_path] = true
				var frame: Rect2 = book.atlas.region
				book._process(0.25)
				check(frame != book.atlas.region, "Static gallery creature " + data.name)
			else:
				check(book.get_node("%Backdrop").texture == data.boss.stance, "Gallery stance")
				book._process(2.0)
				check(book.get_node("%Backdrop").texture == data.boss.hit, "Gallery recoil")
				book._process(1.0)
				check(book.get_node("%Backdrop").texture == data.boss.attack, "Gallery attack")
			tap(KEY_RIGHT)
		tap(KEY_PAGEDOWN)
	check(counts == {"場景":10, "小怪":27, "首領":9, "末代鑄字師":3}, "Wrong gallery totals")
	check(scenes_seen.size() == 10 and sheets_seen.size() == 27, "Reused scene or monster art")
	await gallery_zoom(menu, book)
	tap(KEY_ESCAPE)
	check(not book.visible, "Gallery return")
	print("Checked 42 Hsu symbols and tones, 10 scenes, 27 animated monsters, 9 bosses and 3 final forms")


func boss_picker() -> void:
	var menu: Control = main.title_menu
	var choices := menu.get_node("%BossChoices")
	var index := 0
	for stage in Campaign.STAGES.size():
		for form in Campaign.forms(stage).size():
			menu.get_node("%BossChallenge").grab_focus()
			tap(KEY_ENTER)
			if not check(menu.get_node("%BossPicker").is_visible_in_tree() and choices.get_child_count() == 12, "Home BOSS FIGHT must offer twelve choices"):
				return
			for column in index % 3:
				tap(KEY_RIGHT)
			for row in floori(index / 3.0):
				tap(KEY_DOWN)
			var id: String = Campaign.forms(stage)[form]
			var option := root.gui_get_focus_owner() as Button
			check(option == choices.get_child(index) and option.text.contains(Campaign.BOSSES[id].name), "Picker focus " + id)
			tap(KEY_ENTER)
			check(g.boss_challenge_only and g.state == "boss" and g.boss_id == id, "Picker started wrong boss " + id)
			check(main.boss_duel.get_node("%Portrait").texture == Campaign.BOSSES[id].stance, "Picker portrait " + id)
			tick(g.intro_duration())
			type_char()
			var progress := int(g.boss_target.char_index)
			tick(g.boss_time_left + 1.0)
			tick(Model.BOSS_BITE_TIME)
			if not g.passage.is_empty():
				check(g.boss_target.char_index == progress, "Timeout erased passage progress")
			for segment in Model.BOSS_MAX_HP:
				if g.boss_cards.size() == 2:
					tick(0.8)
				for stroke in 50:
					if g.boss_phase != "word": break
					type_char()
				tick(2.0)
			check(g.state == "boss" and g.boss_id == id and g.kills == 1 and g.hp == 2, "Loop did not preserve health or boss: " + id)
			tick(g.intro_duration())
			for miss in 2:
				tick(g.boss_time_left + 1.0)
				tick(Model.BOSS_BITE_TIME)
			check(g.state == "defeat" and g.hp == 0, "Loop survived zero HP")
			main._replay()
			check(g.boss_id == id, "Practice replay changed selection " + id)
			main._return_to_title()
			index += 1
	menu.get_node("%BossChallenge").pressed.emit()
	tap(KEY_ESCAPE)
	check(root.gui_get_focus_owner() == menu.get_node("%BossChallenge") and g.state == "ready", "Picker cancel")


func waves(stage: int) -> void:
	var place: Dictionary = Campaign.STAGES[stage]
	check(g.stage_index == stage and g.state == "travel", "Wrong stage entrance " + place.id)
	check(Save.read(scratch).get("stage") == place.id, "Missing wave checkpoint")
	tick(3.1)
	if not check(g.state == "combat" and not g.keys().is_empty(), "Wave missing " + place.id):
		return
	tap(String(g.keys()[0]).to_upper().unicode_at(0))
	var locked := g.target_id
	var partial := g.typed.duplicate()
	var far_marker: Vector3 = main.world.marker_position(locked)
	tick(g.spawn_times.back() - g.combat_time + 0.05)
	check(g.target_id == locked and g.typed == partial, "Reinforcement interrupted typing")
	var cast := {}
	var physical_keys := {}
	for e: Dictionary in g.enemies:
		cast[e.kind] = true
		if e.slot >= 0:
			physical_keys[e.first_key] = true
	check(g.enemies.size() == 10 and physical_keys.size() == 4, "Incorrect crowd/front count")
	for id: String in place.kinds:
		check(cast.has(id), "Missing actor " + id)
	check(cast.size() == 3, "Unexpected actor")
	var lead := g.nearest_enemy()
	var hp_before := g.hp
	tick((1.0 - float(lead.progress)) * g.approach_seconds - 0.15)
	check(g.hp == hp_before and g.target_id == locked and g.typed == partial, "Lost partial input before contact " + place.id)
	check(main.world.marker_position(locked).z > far_marker.z + 3.0, "Missing foreground lunge " + place.id)
	var before_hit := float(lead.progress)
	type_char()
	check(is_equal_approx((before_hit - lead.progress) * g.approach_seconds, Model.KNOCKBACK_SECONDS), "Word did not interrupt the lunge " + place.id)
	check((1.0 - g.nearest_enemy().progress) * g.approach_seconds >= Model.ATTACK_HANDOFF_SECONDS - 0.001, "Next attacker had no warning")
	for i in 100:
		if g.state != "combat": break
		type_char()
	check(g.stage_kills == 10 and g.boss_phase == "intro", "Wave did not lead to boss")
	check(Save.read(scratch).get("encounter") == "boss", "Missing boss checkpoint")


func duel(form: int, story: bool = true) -> void:
	var style: Dictionary = Campaign.BOSSES[g.boss_id]
	var portrait: TextureRect = main.boss_duel.get_node("%Portrait")
	var view := root.get_visible_rect().size
	check(main.boss_duel.size.is_equal_approx(view), "Boss layer must fill the viewport")
	check(portrait.size.x >= minf(view.x, view.y * 1.9) - 1.0 and portrait.size.y >= minf(view.y, view.x / 1.45) - 1.0, "Boss portrait has no visible frame")
	if not check(g.boss_phase == "intro" and g.boss_form == form, "Boss intro missing"):
		return
	check(portrait.texture == style.stance and g.boss_time_left == 0.0, "Boss intro must begin in close-up with timer stopped")
	if not g.final_encounter:
		check(main.boss_duel.is_visible_in_tree() and main.boss_duel.modulate.a == 1.0, "Boss must be visible on its first frame")
	if story:
		check(Save.read(scratch).get("form") == form, "Wrong saved final form")
	tick(g.intro_duration() + 0.02)
	for hp in range(Model.BOSS_MAX_HP, 0, -1):
		if not check(g.boss_phase == "word" and g.boss_hp == hp, "Boss word / HP"):
			return
		var first := g.boss_target
		var duration := g.boss_time_left
		tap(KEY_ESCAPE)
		tick(3.0)
		check(g.state == "paused" and g.boss_time_left == duration, "Pause changed deadline")
		tap(KEY_ESCAPE)
		if g.boss_id == "four_arm":
			var first_key: String = g.keys_for_enemy(g.boss_cards[0])[0]
			var second_key: String = g.keys_for_enemy(g.boss_cards[1])[0]
			check(first_key != second_key, "Collision between two type arms")
			if hp % 2 == 0:
				tap(first_key.to_upper().unicode_at(0))
				var partial := g.typed.duplicate()
				tick(0.8)
				check(is_same(first, g.boss_target) and g.typed == partial, "Second type arm broke input")
			else:
				tick(0.8)
				tap(second_key.to_upper().unicode_at(0))
				check(is_same(g.boss_cards[1], g.boss_target), "Cannot select second type arm first")
			var selected := g.boss_target
			for i in selected.word.length():
				type_char()
			check(g.boss_phase == "word" and g.boss_hp == hp and not is_same(g.boss_target, selected), "Both cards must complete")
		elif g.split_order:
			type_char()
			type_char()
			check(g.boss_target.char_index == 2 and g.boss_time_left == duration, "Second order reset deadline")
		elif g.midnight_master or g.boss_id == "anchor_captain":
			tick(2.4)
			var before := g.boss_time_left
			type_char()
			var bonus := 1.5 if g.midnight_master else 2.0
			check(is_equal_approx(g.boss_time_left - before, bonus), "Wrong clock bonus")
		elif g.boss_id == "lamp_keeper":
			check(main.boss_duel.get_node("%Remaining").text == first.word.substr(1), "Passage clipped or hidden")
			type_char()
			check("·" not in main.boss_duel.get_node("%Remaining").text, "Lamp did not reveal word")
		elif g.boss_id == "type_picker":
			type_char()
			var tile: Label = main.boss_duel.get_node("%TypeCase").get_child(0).get_child(0)
			check(tile.text == first.word[0] and tile.position.y < 0.0, "First lead type did not drop")
		elif g.boss_id == "final_press" and hp == 1:
			check(g.boss_target.word.ends_with("回程") and g.boss_target.word.length() >= 8, "Wrong last word")
		for i in str(g.passage[g.passage_line][0]).length():
			if g.boss_phase != "word": break
			type_char()
		check(g.boss_phase == "hurt" and g.boss_hp == hp - 1 and portrait.texture == style.hit, "Hit did not use close-up recoil")
		if g.boss_id == "final_press" and hp == 1:
			check(main.boss_duel.get_node("%Ticket").visible, "Return ticket not printed")
		tick(2.0)


func tap_keys(letters: String) -> void:
	for letter in letters:
		tap(letter.to_upper().unicode_at(0))


func word_readings() -> void:
	for claw_keys in ["jxyf", "jwf"]:
		main._start_level(Campaign.stage_for_id("gate"), true, "爪痕")
		tick(2.5)
		if not check(g.suggested_target().get("word") == "爪痕", "Practice must open with claw marks"):
			return
		check(main.get_node("%Reading").text == "ㄓㄨㄚˇ／ㄓㄠˇ", "Both claw readings must be visible")
		tap_keys("jw")
		check(g.keys() == ["j", "w", "f"] and g.reading() == "ㄓㄠˇ", "Key hints did not follow alternate reading")
		tap(KEY_BACKSPACE)
		tap_keys("xw")
		check(g.typed == ["j", "x"], "Mixed readings incorrectly accepted")
		tick(4.0)
		tap(KEY_BACKSPACE)
		tap_keys(claw_keys.substr(1))
		check(g.reading() == "ㄏㄣˊ" and g.score == 100, "Claw reading or backspace failed")
		tap_keys("hnd")
		check(g.stage_kills == 1 and g.score == 300, "Claw marks did not complete")

	for example in [
		["gate", "捕獸夾", "bxfcojjey "], ["beacon", "玻璃", "bh les"],
		["banquet", "玻璃杯", "bh lesba "], ["belfry", "血月", "cuejuej"]
	]:
		main._start_level(Campaign.stage_for_id(example[0]), true, example[1])
		tick(2.5)
		tap_keys(example[2])
		check(g.stage_kills == 1, "Alternate tone failed for " + example[1])

	g.boss_word_history.blood_duke = Model.CampaignLexicon.PASSAGES.blood_duke.slice(1).map(func(article: Array): return article[0][0])
	main._start_boss_challenge(Campaign.stage_for_id("belfry"))
	tick(g.intro_duration() + 0.02)
	tap_keys("cuej")
	check(g.boss_target.word.begins_with("血紅雙翼") and g.boss_target.char_index == 1, "Boss rejected alternate blood reading")
	for i in range(1, g.boss_target.word.length()):
		type_char()
	check(g.boss_hp == Model.BOSS_MAX_HP - 1, "Boss word did not finish")

	g.boss_word_history.anchor_captain = Model.CampaignLexicon.PASSAGES.anchor_captain.slice(1).map(func(article: Array): return article[0][0])
	main._start_boss_challenge(Campaign.stage_for_id("wharf"))
	tick(g.intro_duration() + 0.02)
	tap_keys("jxmj")
	check(g.boss_target.char_index == 1, "Winch rejected fourth tone")
	main._start_level(Campaign.stage_for_id("platform"), true, "轉乘通道")
	tick(2.5)
	tap_keys("jxmj")
	check(g.target().word == "轉乘通道" and g.target().char_index == 0, "Winch reading leaked into transfer passage")
	tap(KEY_F)
	check(g.target().char_index == 1, "Transfer passage rejected third tone")


func run() -> void:
	seed(50217)
	boot()
	await process_frame
	await process_frame
	await books()
	main.title_menu.get_node("%StartGame").grab_focus()
	tap(KEY_ENTER)
	if not check(g.state == "travel", "Title did not launch campaign"):
		finish()
		return
	var last_score := 0
	for stage in 9:
		waves(stage)
		if failures > 0: break
		duel(0)
		check(g.kills == (stage + 1) * 11 and g.score > last_score, "Story totals or transition")
		last_score = g.score
		print("Stage ", Campaign.STAGES[stage].code, " cleared, ", g.kills, " defeated")
	if failures == 0:
		tick(2.0)
		check(g.final_encounter and g.enemies.is_empty(), "Printshop must go directly to boss")
		duel(0)
		# A fresh main scene reads the on-disk checkpoint as if the game had closed.
		var seen_picker: Array = g.boss_word_history.type_picker.duplicate()
		var point := Save.read(scratch)
		main.queue_free()
		await process_frame
		boot()
		check(g.boss_word_history.type_picker == seen_picker and not seen_picker.is_empty(), "Lost boss words on relaunch")
		check(main.title_menu.has_checkpoint, "Saved game not offered on relaunch")
		tap(KEY_ENTER)
		check(g.state == "boss" and g.stage_index == 9 and g.boss_form == 1 and g.hp == 3, "Continue at transformation")
		check(g.score == point.score and g.kills == point.kills, "Continue restored wrong score")
		for miss in 3:
			tick(3.0)
			tick(100.0)
			check(g.boss_phase == "bite" and main.boss_duel.get_node("%Portrait").texture == Campaign.BOSSES.four_arm.attack, "Timeout missing attack portrait")
			tick(1.0)
		check(g.state == "defeat", "No defeat after three misses")
		tap(KEY_ENTER)
		check(g.hp == 3 and g.boss_form == 1 and g.score == point.score, "Defeat did not restore checkpoint")
		duel(1)
		duel(2)
		check(g.state == "victory" and g.kills == 100, "Final victory or final count")
		check(Save.read(scratch).is_empty(), "Completed save still offered")
		check(main.get_node("%Title").text == "拿到回程車票", "Missing ending")
	if failures == 0:
		main._start_level(4)
		var preserved := FileAccess.get_file_as_string(scratch)
		main._return_to_title()
		boss_picker()
		main._start_level(6, true)
		tick(3)
		tick(150)
		check(g.state == "defeat", "Wave defeat")
		tap(KEY_ENTER)
		check(g.stage_index == 6 and g.hp == 3 and g.state == "travel", "Practice retry")
		for stage in 10:
			main._start_boss_challenge(stage)
			tick(3.0)
			tick(100.0)
			check(main.boss_duel.get_node("%Portrait").texture == Campaign.BOSSES[g.boss_id].attack, "Practice timeout " + str(stage))
			check(g.hp == 2, "Practice damage")
		word_readings()
		check(FileAccess.get_file_as_string(scratch) == preserved, "Practice overwrote campaign")
	await create_timer(1.1).timeout
	main.queue_free()
	await process_frame
	finish()


func finish() -> void:
	for id: String in Campaign.BOSSES:
		var path := Save.boss_words_path(scratch, id)
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	if FileAccess.file_exists(scratch):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(scratch))
	if failures == 0:
		print("PASS full campaign, dual cards, checkpoints, guide and gallery")
	quit(1 if failures else 0)
