extends SceneTree

# 實際 GPU 繪圖。可傳入 -- --shots=<目錄> 保留各首領的進場、讀題、預警、命中與撲擊。
const Main := preload("res://scenes/main.tscn")
const Campaign := preload("res://scripts/campaign.gd")
const Model := preload("res://scripts/level_game.gd")
const Save := preload("res://scripts/campaign_save.gd")
# 原畫座標。吞票獸 1586×992，號誌官 748×470，剪影匠、朱轎娘 1672×941，其餘 960×600。
# 指縫只取兩指移動後仍露出的窗面，耳尖與髮際分開檢查。
const FIXED_DETAILS := {
	"ticket_maw": {
		"upper teeth": Rect2(515, 538, 550, 24), "top rail": Rect2(452, 494, 678, 36),
		"lower rail": Rect2(642, 629, 304, 25), "hat badge": Rect2(728, 16, 124, 100),
		"left bolts": Rect2(433, 502, 38, 138), "right bolts": Rect2(1103, 507, 34, 135),
		"chin": Rect2(641, 660, 297, 60), "right clock rim": Rect2(1304, 249, 10, 59),
	},
	"signal_chief": {
		"bench": Rect2(609, 162, 60, 48), "platform": Rect2(556, 212, 41, 64),
		# 球柄到最外側時會遮住門框內緣，保留上半門框和整條外緣。
		"post": Rect2(673, 78, 16, 134), "right door": Rect2(725, 61, 20, 182),
		"door edge": Rect2(733, 243, 12, 45),
		"coat": Rect2(526, 302, 32, 111), "collar": Rect2(496, 369, 29, 69),
		"left door": Rect2(11, 31, 37, 237), "hub": Rect2(168, 184, 17, 19),
		"mouth": Rect2(349, 310, 82, 49), "hat": Rect2(268, 58, 244, 51),
	},
	"countess": {
		"brooch": Rect2(364, 255, 232, 82),
		"left cuff": Rect2(63, 194, 18, 23), "right cuff": Rect2(876, 192, 22, 29),
		"left outer lace": Rect2(123, 239, 42, 25), "right outer lace": Rect2(797, 236, 36, 32),
		"left inner lace": Rect2(215, 236, 33, 28), "right inner lace": Rect2(713, 236, 32, 29),
		"left bow": Rect2(250, 221, 42, 30), "right bow": Rect2(665, 224, 41, 29),
		"left window": Rect2(113, 192, 33, 37), "right window": Rect2(808, 192, 28, 33),
		"left finger gap": Rect2(213, 196, 4, 16), "right finger gap": Rect2(744, 199, 3, 14),
	},
	"blood_duke": {
		"left ear tip": Rect2(310, 197, 44, 29), "right ear tip": Rect2(601, 197, 40, 29),
		"left ear base": Rect2(354, 197, 42, 50), "right ear base": Rect2(564, 197, 37, 50),
		"left hairline": Rect2(344, 141, 46, 53), "right hairline": Rect2(574, 141, 44, 53),
		"left hair root": Rect2(356, 249, 38, 41), "right hair root": Rect2(566, 249, 36, 41),
		"jaw": Rect2(396, 194, 168, 68),
		"ruby setting": Rect2(520, 389, 48, 50),
		"left cloud": Rect2(10, 16, 85, 84), "right cloud": Rect2(840, 5, 108, 27),
		"forehead": Rect2(403, 51, 155, 38),
	},
	"anchor_captain": {
		"beard": Rect2(385, 189, 161, 150), "epaulette": Rect2(597, 107, 132, 76),
		"chains": Rect2(734, 298, 75, 82), "anchor": Rect2(822, 310, 80, 68),
		"coat": Rect2(158, 218, 119, 76),
		"hat": Rect2(304, 9, 301, 62),
	},
	"lamp_keeper": {
		"handle": Rect2(82, 73, 191, 83), "brass": Rect2(91, 207, 170, 48),
		"lamp base": Rect2(85, 357, 163, 53), "lamp post": Rect2(86, 268, 26, 74),
		"brow hand": Rect2(475, 120, 214, 89), "face": Rect2(405, 210, 167, 101),
		"small right eyes": Rect2(630, 281, 76, 42), "small left eye": Rect2(293, 353, 30, 25),
		"tower": Rect2(906, 67, 26, 82),
	},
	"shadow_cutter": {
		# 握柄左側在預警時會被屏上的手影蓋住，取右側指節和剪環。
		"grip": Rect2(1154, 332, 47, 83), "paper right": Rect2(1179, 451, 35, 130),
		"paper left": Rect2(1049, 454, 7, 119), "frame": Rect2(1239, 371, 17, 165),
	},
	"type_picker": {
		"left pillar": Rect2(39, 30, 26, 124), "right pillar": Rect2(932, 19, 22, 101),
		"ribbon": Rect2(588, 82, 186, 142), "screw": Rect2(696, 65, 90, 147),
		"furnace": Rect2(797, 126, 93, 151), "lever": Rect2(912, 154, 34, 170),
		"hand": Rect2(173, 241, 163, 131), "knuckles": Rect2(784, 337, 129, 59),
		"index finger": Rect2(353, 231, 43, 17), "thumb": Rect2(336, 311, 61, 18),
		"left of slug": Rect2(358, 260, 12, 42),
	},
	"four_arm": {
		"left window": Rect2(65, 63, 23, 41), "right window": Rect2(838, 5, 18, 47),
		"left rack": Rect2(101, 112, 202, 63), "right rack": Rect2(646, 116, 212, 62),
		"arms": Rect2(273, 282, 396, 89), "left joint": Rect2(48, 270, 141, 100),
		"right joint": Rect2(756, 270, 141, 100),
		"left guide": Rect2(4, 445, 68, 15), "right guide": Rect2(888, 445, 68, 15),
	},
	"final_press": {
		"window": Rect2(698, 10, 38, 47), "wheel hub": Rect2(917, 103, 32, 58),
		"crank pin": Rect2(811, 211, 25, 25),
		"plate": Rect2(40, 179, 224, 65), "pilot": Rect2(450, 195, 102, 89),
		# 紅色輪緣在 x=753..759、y=181..196 經過，另外檢查下方支架。
		"drive": Rect2(675, 181, 75, 140), "lower drive": Rect2(750, 201, 9, 120),
		"lower dies": Rect2(32, 428, 123, 29), "bracket": Rect2(277, 335, 65, 58),
	},
}
# 避開會發光的戒指和翼扣，兩側指節或翼骨本身都要動。
const MOVING_DETAILS := {
	"countess": [Rect2(150, 164, 97, 62), Rect2(705, 170, 96, 57)],
	"blood_duke": [Rect2(107, 115, 88, 50), Rect2(756, 115, 86, 50), Rect2(473, 397, 41, 55)],
	"anchor_captain": [Rect2(727, 201, 124, 46)],
	"lamp_keeper": [Rect2(151, 277, 69, 58)],
	"shadow_cutter": [Rect2(1057, 480, 101, 102)],
	"type_picker": [Rect2(419, 279, 137, 44)],
	"final_press": [Rect2(401, 179, 203, 53)],
}
# 兩張待機畫格之間的零件平移量，以原畫像素標示。用字紋追蹤方向，避免只有反光也過關。
const PRINT_TRAVEL := {
	"type_picker": [[Rect2(377, 262, 34, 39), Vector2(0, -3.75)]],
	"four_arm": [[Rect2(12, 395, 51, 26), Vector2(-5.5, 1.18)],
			[Rect2(898, 395, 49, 26), Vector2(-5.5, -1.18)]],
	"final_press": [[Rect2(39, 353, 99, 21), Vector2(0, 4.8)]],
}
# 只跟時間走的光源與露影另外核對，避免把「打字就整塊移動」當成必要條件。
const IDLE_DETAILS := {
	"ticket_maw": [Rect2(535, 323, 137, 89), Rect2(647, 565, 290, 58),
			Rect2(484, 648, 115, 122), Rect2(928, 330, 115, 55), Rect2(267, 355, 30, 34),
			Rect2(158, 26, 110, 167), Rect2(1150, 2, 152, 158)],
	"signal_chief": [Rect2(138, 22, 69, 100), Rect2(600, 212, 115, 84),
			Rect2(572, 307, 133, 93), Rect2(83, 112, 26, 32), Rect2(59, 25, 49, 76),
			Rect2(289, 300, 54, 28), Rect2(438, 300, 55, 28)],
	"lamp_keeper": [Rect2(732, 20, 145, 84), Rect2(336, 334, 29, 25), Rect2(368, 386, 27, 25),
			Rect2(657, 360, 29, 25), Rect2(616, 402, 28, 24)],
	"anchor_captain": [Rect2(2, 248, 78, 72), Rect2(68, 2, 145, 99), Rect2(696, 2, 156, 61)],
	"shadow_cutter": [Rect2(68, 138, 106, 137), Rect2(1540, 138, 99, 137),
			Rect2(1260, 138, 146, 76), Rect2(777, 291, 142, 106)],
	"type_picker": [Rect2(79, 108, 45, 38), Rect2(827, 55, 61, 42)],
	"four_arm": [Rect2(149, 184, 111, 57), Rect2(708, 184, 127, 57),
			Rect2(4, 88, 42, 46), Rect2(874, 42, 39, 35)],
	"final_press": [Rect2(367, 374, 196, 108), Rect2(783, 60, 69, 53), Rect2(844, 30, 32, 61)],
	"vermilion_palanquin": [Rect2(714, 340, 48, 96), Rect2(907, 340, 48, 96)],
}
var main
var game: Model
var shots := ""
var failures := 0


func _initialize() -> void:
	run.call_deferred()


func check(ok: bool, msg: String) -> void:
	if not ok:
		push_error(msg)
		failures += 1


func frame(label: String = "") -> Image:
	await process_frame
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	if not shots.is_empty() and not label.is_empty():
		check(img.save_png(shots.path_join(label + ".png")) == OK, "Cannot save " + label)
	return img


func changes(a: Image, b: Image, area := Rect2i(), stride := 3, threshold := 0.045,
		candlelight := false) -> int:
	var count := 0
	# 不計入下方文字和上方提示。
	if not area.has_area():
		area = Rect2i(0, 105, a.get_width(), a.get_height() - 215)
	# 實戰鏡頭可能裁去上方帽沿或畫面邊緣。
	area = area.intersection(Rect2i(Vector2i.ZERO, a.get_size()))
	for y in range(area.position.y, area.end.y, stride):
		for x in range(area.position.x, area.end.x, stride):
			var diff := a.get_pixel(x, y) - b.get_pixel(x, y)
			# 紙屏受燈芯照射。僅扣除與燭光同色的差值，紙紋和剪柄仍逐像素檢查。
			if candlelight:
				diff -= Color(1.0, 0.46, 0.13) * diff.r
			if maxf(absf(diff.r), maxf(absf(diff.g), absf(diff.b))) > threshold:
				count += 1
	return count


func art_to_frame(view: TextureRect, image: Image) -> Transform2D:
	# 設定集完整置中，實戰則填滿裁切，另有鏡頭推近。從實際畫框換算到截圖像素。
	var box := view.get_global_rect()
	var art := view.texture.get_size()
	var ratio := box.size / art
	var cover := view.stretch_mode == TextureRect.STRETCH_KEEP_ASPECT_COVERED
	var zoom := maxf(ratio.x, ratio.y) if cover else minf(ratio.x, ratio.y)
	var origin := box.get_center() - art * zoom * 0.5
	var pixels := Vector2(image.get_size()) / root.get_visible_rect().size
	return Transform2D(0.0, Vector2.ONE * zoom, 0.0, origin).scaled(pixels)


func check_print_travel(id: String, project: Transform2D, a: Image, b: Image) -> void:
	for part: Array in PRINT_TRAVEL[id]:
		var patch := Rect2i(project * Rect2(part[0]))
		var shift := Vector2i(project.basis_xform(part[1]).round())
		var fixed_error := 0.0
		var moved_error := 0.0
		for y in range(patch.position.y, patch.end.y):
			for x in range(patch.position.x, patch.end.x):
				var point := Vector2i(x, y)
				var start := a.get_pixelv(point).r
				fixed_error += absf(start - b.get_pixelv(point).r)
				moved_error += absf(start - b.get_pixelv(point + shift).r)
		check(moved_error < fixed_error * 0.7, "%s missing travel %s at %s" % [id, shift, patch])


func check_details(id: String, a: Image, b: Image, view: TextureRect, phase: String) -> void:
	var project := art_to_frame(view, a)
	# 暗窗與狹小指縫也逐像素查。任一色頻相差超過 3/255 就視為有移動。
	for part: String in FIXED_DETAILS[id]:
		var area: Rect2 = FIXED_DETAILS[id][part]
		var moved := changes(a, b, Rect2i(project * area), 1, 0.012, id == "shadow_cutter")
		check(moved == 0, "%s %s moved during %s (%d pixels)" % [id, part, phase, moved])
	for area: Rect2 in MOVING_DETAILS.get(id, []):
		check(changes(a, b, Rect2i(project * area)) > 10,
				"%s frozen at x=%d during %s" % [id, area.position.x, phase])


func sweep_details(book, id: String) -> void:
	# --sweep 對照整段七秒的 GPU 畫格，抓兩個關鍵幀之間的拉扯。
	book.elapsed = 0.0
	book._draw_frame()
	var first := await frame()
	var project := art_to_frame(book.get_node("%ZoomImage"), first)
	var worst := {}
	for part: String in FIXED_DETAILS[id]:
		worst[part] = 0
	var count := roundi(book.WORD_END * 30.0)
	for index in range(1, count):
		book.elapsed = index / 30.0
		book._draw_frame()
		var image := await frame()
		for part: String in FIXED_DETAILS[id]:
			var area: Rect2 = FIXED_DETAILS[id][part]
			var box := Rect2i(project * area)
			if first.get_region(box).get_data() == image.get_region(box).get_data():
				continue
			var moved := changes(first, image, box, 1, 0.012, id == "shadow_cutter")
			worst[part] = maxi(worst[part], moved)
	for part: String in worst:
		check(worst[part] == 0, "%s %s shifted by up to %d pixels" % [id, part, worst[part]])
	print(id, " sweep: ", count, " frames, peak changed pixels per region ", worst)


func gallery_walker(book, id: String) -> void:
	var walker := Campaign.walker_for_boss(id)
	check(book.entries[book.entry].mob_id == walker and book.get_node("%ZoomImage").texture == book.studio.get_texture(),
		"Wrong enlarged walker " + id)
	# 關掉額外碎片，讓透明邊界只反映角色。檢查伸手、倒地時整格都能入鏡。
	book.set_motion(1)
	var poses := {"idle": 0.18, "stride": 1.85, "windup": 3.8, "attack": 4.42, "hit": 4.62, "fall": 5.5}
	var idle: Image
	for pose: String in poses:
		book.elapsed = poses[pose]
		book._draw_frame()
		await frame(id + "-walker-" + pose)
		var img: Image = book.studio.get_texture().get_image()
		var box := img.get_used_rect()
		var margin := Rect2i(Vector2i.ZERO, img.get_size()).grow(-1)
		check(margin.encloses(box) and maxi(box.size.x, box.size.y) > 100, "%s walker %s empty or cropped" % [id, pose])
		if pose == "idle":
			idle = img
		else:
			check(changes(idle, img, margin) > 50, "%s walker %s frozen" % [id, pose])
	book.set_motion(2)


func gallery(stage: int, form: int, id: String) -> void:
	var book = main.gallery
	book._select_stage(stage)
	var index: int = 1 + Campaign.STAGES[stage].kinds.size() + form
	book._select_entry(index)
	book._set_zoomed(true)
	book._skip_frame = false
	await gallery_walker(book, id)
	book._select_entry(index + Campaign.forms(stage).size())
	check(book.entries[book.entry].boss_id == id, "Wrong enlarged boss " + id)
	book._process(0.18)
	var first := await frame(id + "-idle")
	book._process(1.05)
	var second := await frame(id + "-moving")
	var pixels := changes(first, second)
	check(pixels > 50, "Idle picture frozen " + id)
	check(book.get_node("%ZoomImage").material == book.get_node("%Backdrop").material, id + " lost zoom sync")
	book.set_motion(0)
	var still := await frame()
	book._process(0.3)
	check(changes(still, await frame()) == 0, id + " animated during static preview")
	book.set_motion(2)
	if id in PRINT_TRAVEL:
		check_print_travel(id, art_to_frame(book.get_node("%ZoomImage"), first), first, second)
	if id == "blood_duke":
		var fit := art_to_frame(book.get_node("%ZoomImage"), first)
		for x in [122, 655]:
			var moon := Rect2i(fit * Rect2(x, 2, 183, 99))
			check(changes(first, second, moon, 1, 0.09) > 350, "Moon highlights too faint at x=%d" % x)
			check(changes(still, second, moon, 1, 0.27) == 0, "Moon highlights too bright at x=%d" % x)
	if id in IDLE_DETAILS:
		var fit := art_to_frame(book.get_node("%ZoomImage"), first)
		for area: Rect2 in IDLE_DETAILS[id]:
			check(changes(first, second, Rect2i(fit * area)) > 10,
					"%s missing idle effect at x=%d" % [id, area.position.x])
		if id == "vermilion_palanquin":
			# 在背光升起、最亮、淡出三個時刻，面紗應持續位於轎門中線。
			for moment in [0.97, 1.23, 1.51]:
				book.elapsed = moment
				book._draw_frame()
				var bride := await frame()
				var row := Vector2i(fit * Vector2(836, 372))
				var width := roundi(fit.x.x * 94.0)
				var left := 0
				var right := 0
				for dx in range(1, width):
					if bride.get_pixel(row.x - dx, row.y).r > 0.15 and left == 0:
						left = dx
					if bride.get_pixel(row.x + dx, row.y).r > 0.15 and right == 0:
						right = dx
				check(left > 0 and right > 0 and absi(left - right) <= 4,
						"Bride shifted at %.2fs (%d / %d)" % [moment, left, right])
			book._process(2.75 - book.elapsed)
			var quiet := await frame(id + "-empty")
			var veil := fit * Vector2(837, 351)
			var rim := fit * Vector2(739, 354)
			check(second.get_pixelv(Vector2i(rim)).r > second.get_pixelv(Vector2i(veil)).r + 0.16,
					"Bride is missing her dark silhouette")
			check(quiet.get_pixelv(Vector2i(rim)).r < 0.14, "Bride did not disappear")
	if id in FIXED_DETAILS:
		var view: TextureRect = book.get_node("%ZoomImage")
		check_details(id, first, second, view, "idle")
		book._process(2.1 - book.elapsed)
		var tapped := await frame(id + "-preview-pulse")
		check_details(id, first, tapped, view, "preview pulse")
		var fit := art_to_frame(view, first)
		var stopped: Image
		if id == "ticket_maw":
			book._process(2.42 - book.elapsed)
			var fed := await frame(id + "-fed")
			for edge in [Rect2(485, 720, 87, 53), Rect2(999, 697, 72, 49)]:
				var tail := Rect2i(fit * edge)
				check(changes(tapped, fed, tail, 1, 0.25) > 150, "Ticket was not drawn into gate")
			book._process(4.75 - book.elapsed)
			stopped = await frame(id + "-stopped")
		book._process(book.WORD_END - 0.5 - book.elapsed)
		var warning := await frame(id + "-preview-warning")
		check_details(id, first, warning, view, "preview warning")
		if id == "ticket_maw":
			check(changes(stopped, warning, Rect2i(fit * Rect2(471, 534, 632, 245)), 1, 0.012) == 0,
					"Gate kept running in the final countdown")
			check(changes(stopped, warning, Rect2i(fit * Rect2(544, 309, 107, 103))) > 35,
					"Red eye did not light up while the gate was stopped")
		if id == "signal_chief":
			for part in [Rect2(146, 31, 56, 87), Rect2(608, 223, 98, 58)]:
				check(changes(second, warning, Rect2i(fit * part)) > 70,
						"Signal lever did not travel to its final stop")
		if "--sweep" in OS.get_cmdline_user_args():
			await sweep_details(book, id)
	if id in ["shadow_cutter", "midnight_master"]:
		await damage_frames(book, id)
	print(id, " idle samples changed: ", pixels)


func damage_frames(book, id: String) -> void:
	# 固定在同一格，不讓燈光、剪刀、秒針和提示文字的移動算進傷痕。
	book.elapsed = 1.0
	book._draw_frame()
	var intact := await frame()
	var previous := intact
	var fit := art_to_frame(book.get_node("%ZoomImage"), intact)
	var to_art := fit.affine_inverse()
	var paper := id == "shadow_cutter"
	var area := Rect2(453, 140, 552, 480) if paper else Rect2(190, 8, 376, 357)
	var box := Rect2i(fit * area).intersection(Rect2i(Vector2i.ZERO, intact.get_size()))
	for hit in range(1, Model.BOSS_MAX_HP + 1):
		# 最後一擊實戰接倒下。這裡單獨驗證第四段遮罩。
		book.boss_motion.material.set_shader_parameter("damage", float(hit))
		var current := await frame(id + "-damage-" + str(hit))
		var changed := 0
		var escaped := 0
		var lost := 0
		for y in range(box.position.y, box.end.y):
			for x in range(box.position.x, box.end.x):
				var base := intact.get_pixel(x, y)
				var last := previous.get_pixel(x, y)
				var now := current.get_pixel(x, y)
				if absf(now.r - last.r) < 0.06 and absf(now.g - last.g) < 0.06:
					continue
				var p := to_art * Vector2(x + 0.5, y + 0.5)
				if paper:
					if p.x < 490 or (p.x > 796 and p.x < 817) or p.x > 958 or p.y < 206 or p.y > 550:
						escaped += 1
					if now.r > last.r + 0.18 and now.g > last.g + 0.12:
						changed += 1
				else:
					var r := p.distance_to(Vector2(378, 188))
					if r > 152 or r < 23:
						escaped += 1
					if now.r < last.r - 0.12:
						changed += 1
				if absf(base.r - last.r) > 0.16 and absf(base.r - now.r) < 0.03:
					lost += 1
		check(changed > 20, "%s missing damage %d (%d pixels)" % [id, hit, changed])
		check(escaped == 0 and lost == 0, "%s hit %d leaked %d, erased %d" % [id, hit, escaped, lost])
		previous = current


func portrait_frame() -> Image:
	# 矮窗的題字覆在燈座上，分數框也會蓋到揀字人右上方的螺桿。
	# 另外擷取同一格的底圖，避免分數和下一個字變化被算成立繪位移。
	var layers := [main.get_node("%TopRight"), main.get_node("%Bottom"),
			main.boss_duel.get_node("%Challenge"), main.boss_duel.get_node("HealthPanel")]
	var colors: Array[Color] = []
	for layer: CanvasItem in layers:
		colors.append(layer.modulate)
		layer.modulate.a = 0.0
	var image := await frame()
	for i in layers.size():
		layers[i].modulate = colors[i]
	return image


func check_impact(id: String, hit: int) -> void:
	# 受擊時鏡頭會推近和偏移。將飛散起點反推回原畫，確認在當次破口。
	var pieces = main.boss_duel.fragments
	var portrait: TextureRect = main.boss_duel.get_node("%Portrait")
	var local: Vector2 = portrait.get_transform().affine_inverse() * pieces._origin
	var art := portrait.texture.get_size()
	var fit := portrait.size / art
	var p := art * 0.5 + (local - portrait.size * 0.5) / maxf(fit.x, fit.y)
	check(pieces.visible, id + " missing fragments")
	if id == "shadow_cutter":
		var gaps := [Rect2(564, 402, 20, 30), Rect2(677, 432, 27, 26),
				Rect2(899, 333, 25, 31), Rect2(710, 311, 25, 27)]
		check(pieces._impact[0] == pieces.PAPER and gaps[hit - 1].has_point(p),
				"Expected torn paper at gap %d, got %s" % [hit, p])
	else:
		check(pieces._impact[0] == pieces.SHARD and p.distance_to(Vector2(463, 198)) < 4.0,
				"Glass missed impact at " + str(p))


func battle(stage: int, form: int, id: String) -> void:
	main._start_boss_challenge(stage, form)
	await frame(id + "-intro")
	main._process(game.intro_duration())
	await frame(id + "-word")
	var prompt: Rect2 = main.boss_duel.get_node("%Challenge").get_global_rect()
	var tray: Rect2 = main.get_node("%Bottom").get_global_rect()
	if id in ["blood_duke", "lamp_keeper"]:
		var portrait: TextureRect = main.boss_duel.get_node("%Portrait")
		var fit := art_to_frame(portrait, root.get_texture().get_image())
		var card := Rect2(474, 394, 40, 61) if id == "blood_duke" else Rect2(901, 37, 39, 24)
		var detail: Rect2 = fit * card
		var scale := Vector2(root.get_texture().get_size()) / root.get_visible_rect().size
		check(not detail.intersects(Rect2(prompt.position * scale, prompt.size * scale)), id + " masked by prompt")
		var top: Rect2 = main.get_node("%TopRight").get_global_rect()
		check(not detail.intersects(Rect2(top.position * scale, top.size * scale)), id + " masked by score/pause")
	check(root.get_visible_rect().encloses(prompt) and root.get_visible_rect().encloses(tray), id + " prompt or keys cropped")
	check(prompt.end.y <= tray.position.y, id + " keys covering prompt")
	for node in ["%Current", "%Remaining", "%Time", "%Countdown"]:
		check(prompt.encloses(main.boss_duel.get_node(node).get_global_rect()), id + " prompt overflow " + node)
	main._process(game.boss_time_left - 0.5)
	await frame(id + "-warning")
	main._process(0.6)
	main._process(0.25)
	await frame(id + "-bite")
	main._process(Model.BOSS_BITE_TIME)
	main._process(0.81)
	var before: Image
	if id in FIXED_DETAILS:
		await frame(id + "-before-pulse")
		before = await portrait_frame()
	for i in 60:
		if game.boss_phase != "word":
			break
		for key in game.keys():
			check(game.press(key), "Failed input " + id)
		if i == 0:
			await frame(id + "-pulse")
			if id in FIXED_DETAILS:
				var pulse := await portrait_frame()
				check_details(id, before, pulse, main.boss_duel.get_node("%Portrait"), "first character")
	check(game.boss_phase == "hurt" and game.boss_hp == 3, "Failed hit " + id)
	main._process(0.23)
	await frame(id + "-hit")
	if id in ["shadow_cutter", "midnight_master"]:
		main._process(0.24)
		await frame(id + "-pieces-1")
		check_impact(id, 1)
		for hit in range(1, Model.BOSS_MAX_HP):
			main._process(game.boss_phase_left + 0.01)
			main._process(0.15)
			var damage: float = main.boss_duel.performance.material.get_shader_parameter("damage")
			check(game.boss_phase == "word" and is_equal_approx(damage, float(hit)), id + " lost damage on next card")
			await frame(id + "-next-" + str(hit))
			for i in 60:
				if game.boss_phase != "word":
					break
				for key in game.keys():
					check(game.press(key), "Failed input " + id)
			check(game.boss_phase == "hurt" and game.boss_hp == Model.BOSS_MAX_HP - hit - 1, id + " missing hit")
			main._process(0.47)
			await frame(id + "-pieces-" + str(hit + 1))
			check_impact(id, hit + 1)
			main._process(0.15)
			await frame(id + "-hit-" + str(hit + 1))
	main._return_to_title()


func run() -> void:
	if DisplayServer.get_name() == "headless":
		push_error("Use a rendering display for boss_frames.gd")
		quit(1)
		return
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--shots="):
			shots = arg.trim_prefix("--shots=")
			DirAccess.make_dir_recursive_absolute(shots)
	main = Main.instantiate()
	main.save_path = "user://verify-frames-%d.json" % OS.get_process_id()
	root.add_child(main)
	# 背景自動擷取時不讓其他視窗搶到焦點而觸發暫停選單。
	root.focus_exited.disconnect(main._focus_exited)
	main.set_process(false)
	main.loading.enabled = false
	game = main.game
	seed(68015)
	await frame("title")
	main.title_menu.open_gallery()
	main.gallery.set_process(false)
	for stage in Campaign.STAGES.size():
		for form in Campaign.forms(stage).size():
			await gallery(stage, form, Campaign.forms(stage)[form])
	main.gallery._set_zoomed(false)
	main.gallery.closed.emit()
	for stage in Campaign.STAGES.size():
		for form in Campaign.forms(stage).size():
			var id: String = Campaign.forms(stage)[form]
			await battle(stage, form, id)
			var path := Save.boss_words_path(main.save_path, id)
			if FileAccess.file_exists(path):
				DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	# 留足最後兩段音效（最長 0.96 秒）的播放時間，避免程序退出時仍持有 WAV。
	await create_timer(1.1).timeout
	main.queue_free()
	await process_frame
	print("Boss frames ", ProjectSettings.get_setting("application/config/version"), " failures: ", failures)
	quit(1 if failures else 0)
