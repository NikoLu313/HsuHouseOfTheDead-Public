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
	check(image.material == book.scenery and book.get_node("%Backdrop").material == image.material, "Zoom lost the live scene")
	var previous_time: float = book.scenery.get_shader_parameter("clock_s")
	book._process(0.75)
	check(book.scenery.get_shader_parameter("clock_s") > previous_time, "Still image in enlarged scene")
	for mode in [1, 0, 2]:
		tap(KEY_F3)
		check(book.scenery.get_shader_parameter("movement") == mode * 0.5, "Gallery F3 did not reach the scene")
	click_center(zoom)
	check(not zoom.visible and book.visible and book.stage == 6 and book.entry == 0, "Click should restore the wharf page")
	tap(KEY_SPACE)
	check(zoom.visible, "Space should enlarge the picture")
	tap(KEY_RIGHT)
	check(zoom.visible and book.entry == 1 and image.texture == book.studio.get_texture(), "Enlarged creature navigation")
	check(image.material == null and book.get_node("%ZoomScenery").material == book.scenery, "Creature should move over a live background")
	tap(KEY_LEFT)
	tap(KEY_LEFT)
	tap(KEY_LEFT)
	check(zoom.visible and book.entries[book.entry].mob_id == Campaign.walker_for_boss("anchor_captain"),
		"Missing enlarged fast spawn")
	check(image.texture == book.studio.get_texture() and image.material == null
		and book.get_node("%ZoomScenery").texture == Campaign.STAGES[6].picture, "Wrong enlarged fast spawn scene")
	tap(KEY_PAGEDOWN)
	check(zoom.visible and book.stage == 7 and image.texture == Campaign.STAGES[7].picture, "Enlarged scene navigation")
	tap(KEY_LEFT)
	check(zoom.visible and image.texture == book.entries.back().boss.stance, "Enlarged boss navigation")
	check(image.material == book.boss_motion.material and image.material != book.scenery and book.get_node("%Backdrop").material == image.material, "Zoom lost live duel material")
	book._process(book.BITE_END + 0.1)
	check(image.texture == book.entries.back().boss.hit, "Enlarged boss animation")
	tap(KEY_ESCAPE)
	check(not zoom.visible and book.visible and book.stage == 7 and book.entry == book.entries.size() - 1, "Escape should keep the current gallery page")
	book.get_node("%WorldTabs").get_child(3).pressed.emit()
	check(book.stage == Campaign.stage_for_id("paper-ferry"), "Paper city tab")
	tap(KEY_LEFT)
	tap(KEY_SPACE)
	check(zoom.visible and image.material != null and image.texture == Campaign.BOSSES.soul_lantern.stance, "Enlarged paper boss")
	tap(KEY_RIGHT)
	check(image.material == book.scenery and book.get_node("%Backdrop").material == book.scenery, "Paper boss material leaked onto scene")
	book._process(3.4)
	check(is_equal_approx(book.scenery.get_shader_parameter("omen"), 1.0), "Gallery omitted the special paper event")
	tap(KEY_ESCAPE)
	book.get_node("%WorldTabs").get_child(4).pressed.emit()
	check(book.stage == Campaign.FINAL_STAGE and book.entries.size() == 7, "Printshop tab")
	tap(KEY_SPACE)
	tap(KEY_RIGHT)
	check(zoom.visible and image.texture == book.studio.get_texture()
		and book.entries[book.entry].mob_id == Campaign.walker_for_boss("type_picker"), "Enlarged printshop figure")
	tap(KEY_PAGEUP)
	check(zoom.visible and book.entry == 0 and image.texture == Campaign.STAGES[Campaign.FINAL_STAGE - 1].picture,
		"Enlarged figure leaked onto previous stage")
	tap(KEY_ESCAPE)
	for stage in Campaign.STAGES.size():
		book._select_stage(stage)
		var backdrop: TextureRect = book.get_node("%Backdrop")
		check(backdrop.material == book.scenery and backdrop.texture == Campaign.STAGES[stage].picture, "Missing live scenery %d" % stage)
		check(book.scenery.get_shader_parameter("location_index") == stage, "Wrong location %d" % stage)
		check(is_zero_approx(book.scenery.get_shader_parameter("omen")), "Previous omen leaked")
		book._process(0.55)
		check(is_equal_approx(book.scenery.get_shader_parameter("clock_s"), 0.55), "Scene clock %d" % stage)
		book._set_zoomed(true)
		check(image.material == backdrop.material and image.texture == backdrop.texture, "Gallery zoom should continue scene %d" % stage)
		book._set_zoomed(false)


func small_menu(menu, book) -> void:
	# Constrain the menu alone so headless verification uses the same layout as a 900 × 550 window.
	var previous: Vector2 = menu.size
	menu.size = Vector2(900, 550)
	var area: Rect2 = menu.get_global_rect()
	await process_frame
	await process_frame
	check_title_size(menu, area)
	check(area.encloses(menu.get_node("%NavigationHint").get_global_rect()), "Home controls overflow at minimum size")
	check(area.encloses(menu.get_node("%ExitGame").get_global_rect()), "Exit button outside minimum size")
	check("F11" in menu.get_node("%NavigationHint").text, "Fullscreen shortcut lost")
	check(area.encloses(menu.get_node("%Version").get_global_rect()), "Chapter names displaced version")
	menu.open_horde_picker()
	await process_frame
	await process_frame
	check(area.encloses(menu.get_node("%HordePicker/Sheet").get_global_rect()), "Horde sheet overflow")
	for card: Button in menu.get_node("%HordeChoices").get_children():
		check(area.encloses(card.get_global_rect()) and card.get_node("Preview").size.y >= 38, "Horde thumbnail overflow")
	var hard: Button = menu.get_node("%HordeHard")
	var strip := hard.get_global_rect()
	var hint: Label = menu.get_node("%HordePicker/Sheet/Content/Hint")
	check(area.encloses(strip) and area.encloses(hint.get_global_rect()) and "H" in hint.text, "Hard horde hint clipped")
	check(menu.get_node("%HordeChoices").get_global_rect().end.y <= strip.position.y
		and strip.end.y <= hint.get_global_rect().position.y, "Hard entry overlaps grid or hint")
	for item: Control in hard.get_children():
		check(strip.encloses(item.get_global_rect()), "Hard horde overflow: " + item.name)
	check(hard.get_node("Caption").get_global_rect().end.x < hard.get_node("Detail").get_global_rect().position.x,
		"Hard horde labels overlap")
	tap(KEY_ESCAPE)
	menu.open_boss_picker()
	await process_frame
	await process_frame
	check(area.encloses(menu.get_node("%BossPicker/Sheet").get_global_rect()), "Boss sheet overflow")
	tap(KEY_ESCAPE)
	menu.open_gallery()
	for stage in Campaign.STAGES.size():
		book._select_stage(stage)
		var list: Control = book.get_node("%Entries")
		check(list.get_child_count() == 7, "Missing entries in compact gallery")
		for index in [1 + Campaign.STAGES[stage].kinds.size(), book.entries.size() - 1]:
			book._select_entry(index)
			await process_frame
			await process_frame
			for node in ["Margin", "%Next", "%Name", "%Description", "%Entries"]:
				check(area.encloses(book.get_node(node).get_global_rect()), "Gallery overflow %d %s" % [stage, node])
			check(book.get_node("%Description").get_global_rect().end.y <= list.get_child(0).get_global_rect().position.y,
				"Description overlaps the first gallery entry")
	tap(KEY_ESCAPE)
	menu.size = previous
	await process_frame


func check_title_size(menu: Control, area: Rect2) -> void:
	var brand: TextureRect = menu.get_node("%BrandTitle")
	var box := brand.get_global_rect()
	check(area.encloses(box) and box.size.y >= 98.0, "Title clipped or collapsed at " + str(area.size))
	check(box.position.y >= menu.get_node("%ChapterName").get_global_rect().end.y
		and box.end.y <= menu.get_node("%GameSubtitle").get_global_rect().position.y, "Title overlaps text at " + str(area.size))
	if check(brand.texture != null and brand.texture.get_width() > 0, "Title artwork missing"):
		check(absf(box.size.x - box.size.y * brand.texture.get_size().aspect()) <= 1.0, "Distorted title at " + str(area.size))


func resize_window() -> void:
	# 直接改根視窗，驗證同一次執行中來回縮放。圖形測試不移動玩家視窗。
	if DisplayServer.get_name() != "headless":
		return
	var previous := root.size
	var menu: Control = main.title_menu
	for pixels in [Vector2i(900, 550), Vector2i(900, 593), Vector2i(900, 600), Vector2i(1160, 720),
			Vector2i(1920, 1080), Vector2i(2560, 1440), Vector2i(3440, 1440), Vector2i(900, 1000),
			Vector2i(900, 550), previous]:
		root.size = pixels
		await process_frame
		await process_frame
		var area := root.get_visible_rect()
		var scale := maxf(1.0, minf(pixels.x / 1160.0, pixels.y / 720.0))
		check(is_equal_approx(root.content_scale_factor, scale), "Wrong UI scale at " + str(pixels))
		check(menu.get_global_rect().is_equal_approx(area), "HUD size at " + str(pixels))
		check_title_size(menu, area)
		for node in ["%ChapterName", "%Version", "%ExitGame", "%NavigationHint"]:
			check(area.encloses(menu.get_node(node).get_global_rect()), "%s clipped at %s" % [node, pixels])
		check(menu.get_node("%ExitGame").get_theme_font_size("font_size") == 20, "Button text shrank")
		var camera: Camera3D = main.world.camera
		var center := camera.unproject_position(camera.global_position - camera.global_basis.z * 5.0)
		check(center.distance_to(area.get_center()) < 1.0, "Camera and word plate coordinates diverged")
		if pixels == Vector2i(900, 550):
			menu.open_guide()
			await process_frame
			await process_frame
			check(area.encloses(menu.get_node("HowToPanel/Center/Sheet").get_global_rect()), "Guide clipped")
			tap(KEY_ESCAPE)
	print("Checked window resize, title controls, guide and 3D projection")


func check_preview(book, name: String, sheet: Texture2D) -> void:
	var actor: TextureRect = book.get_node("%Actor")
	var pose: Label = book.get_node("%Pose")
	var figure: Sprite3D = book.creature._figure
	check(actor.visible and actor.texture == book.studio.get_texture(), "Missing preview texture " + name)
	check(figure.texture == sheet and figure.hframes == 13 and figure.vframes == 2
		and sheet.get_size() == Vector2(2288, 352), "Wrong gallery atlas " + name)
	check(book.creature.waiting and pose.text == "待機", "Gallery idle " + name)
	book._process(1.51)
	var start := figure.frame
	check(not book.creature.waiting and pose.text == "逼近", "Missing walk " + name)
	check(start == 4, "Missing first stride " + name)
	book._process(0.31)
	check(figure.frame != start, "Static gallery creature " + name)
	book._process(1.7)
	check(book.creature.is_attacking() and figure.frame == 12, "Missing first windup " + name)
	book._process(0.9)
	check(pose.text == "撲擊" and figure.frame == 16, "Missing attack extension " + name)
	book._process(0.2)
	check(figure.texture == sheet and figure.frame in [18, 19] and pose.text == "受擊", "Lost gallery stagger " + name)
	book._process(0.87)
	check(book.creature.dying and figure.frame == 22 and pose.text == "擊退",
		"Lost gallery fall " + name)
	book._process(0.46)
	check(book.creature.waiting and not book.creature.dying, "Failed to loop " + name)


func books() -> void:
	var menu: Control = main.title_menu
	var version := "v%s" % ProjectSettings.get_setting("application/config/version")
	check(menu.get_node("%Version").text == version and main.get_window().title.ends_with(version), "Title version mismatch")
	for title in ["許氏鬼屋", "Hsu’s House of the Dead"]:
		check(title in main.get_window().title, "Missing window title " + title)
		check(title in menu.get_node("%BrandTitle").accessibility_name, "Missing accessible title " + title)
	check("紙城夜渡" in menu.get_node("%ChapterName").text, "Fourth chapter missing on title")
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
	check(book.get_node("%WorldTabs").get_child_count() == 5, "Gallery must include the four acts and printshop")
	var counts := {"場景": 0, "小怪": 0, "屍潮首領": 0, "首領": 0, "末代鑄字師": 0}
	var scenes_seen := {}
	var sheets_seen := {}
	for stage in Campaign.STAGES.size():
		check(book.stage == stage, "Gallery stage navigation")
		var place: Dictionary = Campaign.STAGES[stage]
		var forms := Campaign.forms(stage)
		var first_walker: int = 1 + place.kinds.size()
		var first_boss := first_walker + forms.size()
		var count := first_boss + forms.size()
		if not check(book.entries.size() == count, "Gallery roster " + place.id):
			return
		for i in count:
			var data: Dictionary = book.entries[i]
			counts[data.kind] += 1
			check(book.entry == i and book.get_node("%Name").text == data.name, "Gallery entry name")
			if i == 0:
				var texture: Texture2D = book.get_node("%Backdrop").texture
				check(texture == place.picture, "Gallery location picture")
				scenes_seen[texture.resource_path] = true
			elif i < first_boss:
				var sheet: Texture2D
				if i < first_walker:
					check(data.mob_id == place.kinds[i - 1], "Wrong gallery mob " + data.name)
					sheet = Campaign.mob_sheet(data.mob_id)
				else:
					var boss_id: String = forms[i - first_walker]
					var walker := Campaign.walker_for_boss(boss_id)
					var art: Dictionary = Campaign.WALKING_BOSSES[walker]
					check(data.mob_id == walker and art.world == place.world and art.boss_id == boss_id,
						"Wrong walker for " + boss_id)
					check(Campaign.BOSSES[boss_id].name in data.name and "小怪版" in data.name, "Unmarked figure " + boss_id)
					check(data.kind == "屍潮首領" and "困難屍潮" in data.description, "Missing hard horde role " + boss_id)
					if stage == Campaign.FINAL_STAGE:
						check("無字印刷所" in data.description and "快攻" in data.description, "Missing printshop role " + boss_id)
					else:
						check("每十隻" in data.description, "Missing regular horde cadence " + boss_id)
					check(art.frames == 26, "Incomplete walker atlas " + boss_id)
					sheet = Campaign.mob_sheet(walker)
				if not check(sheet != null and sheet.get_width() > 0, "Missing gallery sheet " + data.name):
					return
				check_preview(book, data.name, sheet)
				sheets_seen[sheet.resource_path] = true
			else:
				check(data.boss_id == forms[i - first_boss], "Wrong gallery portrait " + data.name)
				check(book.get_node("%Backdrop").texture == data.boss.stance, "Gallery stance")
				check(book.get_node("%Backdrop").material == book.boss_motion.material, "Missing duel animation")
				book._process(4.1)
				check(book.get_node("%Pose").text == "出手預兆", "Missing warning " + data.name)
				book._process(3.0)
				check(book.get_node("%Pose").text == data.boss.attack_name and book.get_node("%Backdrop").texture == data.boss.attack, "Gallery attack " + data.name)
				book._process(Model.BOSS_BITE_TIME)
				check(book.get_node("%Pose").text == data.boss.recoil and book.get_node("%Backdrop").texture == data.boss.hit, "Gallery recoil " + data.name)
				for cycle in range(1, Model.BOSS_MAX_HP + 1):
					book.elapsed = cycle * book.CYCLE + 0.2
					book._draw_frame()
					var hits := cycle % Model.BOSS_MAX_HP if data.boss_id in ["shadow_cutter", "midnight_master"] else 0
					var damage: float = book.boss_motion.material.get_shader_parameter("damage")
					check(is_equal_approx(damage, float(hits)), "Gallery damage %s cycle %d" % [data.name, cycle])
			tap(KEY_RIGHT)
		tap(KEY_PAGEDOWN)
	check(counts == {"場景":13, "小怪":48, "屍潮首領":15, "首領":12, "末代鑄字師":3}, "Wrong gallery totals")
	check(scenes_seen.size() == 13 and sheets_seen.size() == 63, "Reused scene or monster art")
	await gallery_zoom(menu, book)
	tap(KEY_ESCAPE)
	check(not book.visible, "Gallery return")
	await small_menu(menu, book)
	print("Checked 42 Hsu symbols and tones, 13 scenes, 48 mobs, 15 walkers, 12 bosses and 3 final forms")


func boss_picker() -> void:
	var menu: Control = main.title_menu
	var choices := menu.get_node("%BossChoices")
	var index := 0
	for stage in Campaign.STAGES.size():
		for form in Campaign.forms(stage).size():
			menu.get_node("%BossChallenge").grab_focus()
			tap(KEY_ENTER)
			if not check(menu.get_node("%BossPicker").is_visible_in_tree() and choices.get_child_count() == 15, "Home BOSS FIGHT must offer fifteen choices"):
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
			var preview: Label = main.boss_duel.get_node("%Context")
			check(preview.is_visible_in_tree() and preview.text == "下句　" + g.passage[1][0], "Practice preview " + id)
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
	tick(g.travel_duration + 1.3)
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
	check(cast.size() == 4, "Unexpected actor " + place.id)
	var lead := g.nearest_enemy()
	var hp_before := g.hp
	tick(g.seconds_left(lead) - 0.15)
	check(g.hp == hp_before and g.target_id == locked and g.typed == partial, "Lost partial input before contact " + place.id)
	check(main.world.marker_position(locked).z > far_marker.z + 3.0, "Missing foreground lunge " + place.id)
	var before_hit := float(lead.progress)
	type_char()
	var next_input := minf(Model.INTERRUPT_RESERVE, g.pace.handoff_seconds(g.keys_for_enemy(lead).size(), 0.0))
	var expected := maxf((1.0 - before_hit) * g.approach_seconds + Model.KNOCKBACK_SECONDS, next_input)
	check(is_equal_approx((1.0 - lead.progress) * g.approach_seconds, expected), "Word did not interrupt the lunge " + place.id)
	check((1.0 - g.nearest_enemy().progress) * g.approach_seconds >= Model.ATTACK_HANDOFF_SECONDS - 0.001, "Next attacker had no warning")
	# 此處不經影格直接打完整波。停手加壓讓 1-1 首次撲擊早於最後一隻亮牌，
	# 只等尚在走入的增援到位；已到位卻無可打的牌仍須報錯。
	for i in 100:
		if g.state != "combat": break
		if g.suggested_target().is_empty():
			if not check(not g.enemies.is_empty(), "Missing reinforcement " + place.id):
				break
			var wait := float(g.enemies[0].entry_time) + Model.WALK_IN_TIME - g.combat_time
			if not check(wait > 0.0 and wait <= Model.WALK_IN_TIME, "No eligible target " + place.id):
				break
			tick(wait + 0.00001)
		type_char()
	check(g.stage_kills == 10 and g.boss_phase == "intro", "Wave did not lead to boss")
	check(Save.read(scratch).get("encounter") == "boss", "Missing boss checkpoint")


func duel(form: int, story: bool = true) -> void:
	var style: Dictionary = Campaign.BOSSES[g.boss_id]
	var portrait: TextureRect = main.boss_duel.get_node("%Portrait")
	var view := root.get_visible_rect().size
	check(main.boss_duel.size.is_equal_approx(view), "Boss layer must fill the viewport")
	if g.boss_id in ["blood_duke", "lamp_keeper"]:
		# 這兩場把完整原畫按比例放在場景上，讀題時另查眼睛、寶石和塔燈的實際位置。
		var surround: TextureRect = main.boss_duel.get_node("Surround")
		check(surround.texture != null and surround.visible and surround.size.is_equal_approx(view),
				"Missing stage behind portrait " + g.boss_id)
		var room := view.y
		if g.boss_id == "blood_duke":
			var prompt: Control = main.boss_duel.get_node("%Challenge")
			room = (view.y + prompt.offset_top - 87.0) * 600.0 / 341.0
		var fit := Vector2(1.6, 1.0) * minf(view.x / 1.6, room)
		check(portrait.size.distance_to(fit) <= 1.0, "Wrong fitted size " + g.boss_id)
	else:
		check(portrait.size.x >= minf(view.x, view.y * 1.9) - 1.0 and portrait.size.y >= minf(view.y, view.x / 1.45) - 1.0, "Boss portrait has no visible frame")
	if not check(g.boss_phase == "intro" and g.boss_form == form, "Boss intro missing"):
		return
	check(portrait.texture == style.stance and g.boss_time_left == 0.0, "Boss intro must begin in close-up with timer stopped")
	if not g.final_encounter:
		check(main.boss_duel.is_visible_in_tree() and main.boss_duel.modulate.a == 1.0, "Boss must be visible on its first frame")
	if story:
		check(Save.read(scratch).get("form") == form, "Wrong saved final form")
	tick(g.intro_duration() + 0.02)
	if g.boss_id in ["blood_duke", "lamp_keeper"]:
		var box := portrait.get_global_rect()
		var prompt: Control = main.boss_duel.get_node("%Challenge")
		var sight := Rect2(405, 106, 144, 24) if g.boss_id == "blood_duke" else Rect2(896, 32, 49, 32)
		var badge := Rect2(470, 390, 48, 66) if g.boss_id == "blood_duke" else Rect2(123, 270, 124, 70)
		var scale := box.size / portrait.texture.get_size()
		var upper := Rect2(box.position + sight.position * scale, sight.size * scale)
		var lower := Rect2(box.position + badge.position * scale, badge.size * scale)
		check(Rect2(Vector2.ZERO, view).encloses(upper.merge(lower)), "Detail outside viewport")
		check(upper.position.y > 62 and lower.end.y <= prompt.position.y, "HUD hides " + g.boss_id)
	var header: Label = main.boss_duel.get_node("%OtherCards")
	var context: Label = main.boss_duel.get_node("%Context")
	var recap: Label = main.boss_duel.get_node("%Recap")
	var completed := PackedStringArray()
	for hp in range(Model.BOSS_MAX_HP, 0, -1):
		if not check(g.boss_phase == "word" and g.boss_hp == hp, "Boss word / HP"):
			return
		var counter := "第 %d／4 句" % (completed.size() + 1)
		check(header.text.begins_with(counter) and "下句" not in header.text, "Wrong story header")
		check(context.is_visible_in_tree() == (not completed.is_empty()), "Story context visibility")
		if not completed.is_empty():
			check(context.text == "上句　" + completed[-1], "Wrong previous sentence")
		completed.append(g.passage[g.passage_line][0])
		var first := g.boss_target
		var duration := g.boss_time_left
		tap(KEY_ESCAPE)
		tick(3.0)
		check(g.state == "paused" and g.boss_time_left == duration, "Pause changed deadline")
		tap(KEY_ESCAPE)
		tick(1.0)
		check(g.state == "boss" and is_equal_approx(g.boss_time_left, duration), "Boss deadline advanced during resume preview")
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
				for card in g.boss_cards:
					check(("[%s]" % g.initial_hint(card)) in header.text, "Missing type arm key hint")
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
		check(recap.is_visible_in_tree() == (hp == 1), "Wrong recap timing")
		if hp == 1:
			check(recap.text == "\n".join(completed), "Story recap order")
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


func legacy_checkpoints() -> void:
	# v0.6.0 checkpoints use stage IDs. A printshop save must never resume at the new tenth map.
	var stages := ["platform", "last-train", "ticket-hall", "gate", "banquet", "belfry", "wharf", "theater", "beacon", "printshop"]
	var model := Model.new()
	for i in stages.size():
		var is_final: bool = stages[i] == "printshop"
		var stage: int = Campaign.FINAL_STAGE if is_final else i
		for form in (3 if is_final else 1):
			var point := {"stage": stages[i], "version": 1, "encounter": "boss", "form": form, "kills": i * 11, "score": 1500}
			check(Save.write(point, scratch) == OK, "Legacy checkpoint write")
			var loaded := Save.read(scratch)
			if not check(loaded.get("stage") == stages[i] and loaded.get("form") == form, "Legacy checkpoint rejected " + stages[i]):
				return
			model.restore(loaded)
			check(model.stage_index == stage and model.boss_form == form and model.final_encounter == is_final, "Legacy checkpoint moved " + stages[i])
			check(model.score == 1500 and model.kills == i * 11, "Legacy score changed")
	check(Save.write({}, scratch) == OK, "Legacy checkpoint cleanup")


func run() -> void:
	seed(50217)
	legacy_checkpoints()
	boot()
	await process_frame
	await process_frame
	await books()
	await resize_window()
	main.title_menu.get_node("%StartGame").grab_focus()
	tap(KEY_ENTER)
	if not check(g.state == "travel", "Title did not launch campaign"):
		finish()
		return
	var last_score := 0
	for stage in Campaign.FINAL_STAGE:
		waves(stage)
		if failures > 0: break
		duel(0)
		check(g.kills == (stage + 1) * 11 and g.score > last_score, "Story totals or transition")
		last_score = g.score
		print("Stage ", Campaign.STAGES[stage].code, " cleared, ", g.kills, " defeated")
	if failures == 0:
		tick(g.travel_duration + 0.2)
		check(g.final_encounter and g.enemies.is_empty(), "Printshop must go directly to boss")
		duel(0)
		# A fresh main scene reads the on-disk checkpoint as if the game had closed.
		var seen_picker: Array = g.story_word_history.type_picker.duplicate()
		var point := Save.read(scratch)
		main.queue_free()
		await process_frame
		boot()
		check(g.story_word_history.type_picker == seen_picker and not seen_picker.is_empty(), "Lost story passage on relaunch")
		check(g.story_completed.type_picker == seen_picker and g.boss_word_history.type_picker.is_empty(), "Story leaked into practice")
		check(main.title_menu.has_checkpoint, "Saved game not offered on relaunch")
		tap(KEY_ENTER)
		check(g.state == "boss" and g.stage_index == Campaign.FINAL_STAGE and g.boss_form == 1 and g.hp == 3, "Continue at transformation")
		check(g.score == point.score and g.kills == point.kills, "Continue restored wrong score")
		check(g.passage_id == point.passage_id and g.story_route == point.story_route, "Continue changed story")
		for miss in 3:
			tick(3.0)
			tick(100.0)
			check(g.boss_phase == "bite" and main.boss_duel.get_node("%Portrait").texture == Campaign.BOSSES.four_arm.attack, "Timeout missing attack portrait")
			tick(1.0)
		check(g.state == "defeat", "No defeat after three misses")
		tap(KEY_ENTER)
		check(g.hp == 3 and g.boss_form == 1 and g.score == point.score, "Defeat did not restore checkpoint")
		check(g.passage_id == point.passage_id and g.passage_line == -1, "Retry changed story")
		duel(1)
		duel(2)
		check(g.state == "victory" and g.kills == Campaign.FINAL_STAGE * (Model.WAVE_SIZE + 1) + 1, "Final victory or final count")
		check(Save.read(scratch).is_empty(), "Completed save still offered")
		var history := Save.read_story_history(scratch)
		check(history.routes == [point.story_route] and history.completed == g.story_completed, "Victory cleared story history")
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
		for stage in Campaign.STAGES.size():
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
