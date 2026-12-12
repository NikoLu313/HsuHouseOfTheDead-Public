extends ColorRect

const Campaign := preload("res://scripts/campaign.gd")
const History := preload("res://scripts/horde_history.gd")
const GOLD := Color("#ffca80")
const PALE := Color("#f0f4ed")
const MINT := Color("#82dac6")
const MUTED := Color("#afc3c5")
const RED := Color("#ff947f")
const REASONS := {"live": "進行中", "defeat": "體力耗盡", "title": "回首頁", "retry": "重新開始", "exit": "離開遊戲"}
const GROUPS := [
	["打字習慣", "選敵均時", "鎖定後均時", "鎖定前錯鍵", "鎖定後錯鍵", "有效退格"],
	["出手壓力", "先打最急", "倒數中位數", "剩 1 秒內擊退", "字中保護", "各牌補秒合計"],
	["增援來襲", "最長達標", "觸發", "實際到場", "取消", "尚未到場"]
]

var _entries: Array[Dictionary] = []
var _index := 0
var _interval := 0
var _focus: Control
var _back: Button
var _list: VBoxContainer
var _scroll: ScrollContainer
var _body: HBoxContainer
var _info: Label
var _empty: Label
var _art: TextureRect
var _heading: Label
var _summary: Label
var _metrics: Array[Label] = []
var _comparison: Label
var _line: Label
var _bars: Control
var _axis: Label
var _details: Label


func _box(parent: Node, vertical: bool, gap: int) -> BoxContainer:
	var box: BoxContainer = VBoxContainer.new() if vertical else HBoxContainer.new()
	box.add_theme_constant_override("separation", gap)
	parent.add_child(box)
	return box


func _label(parent: Node, text: String, font_size: int, ink: Color = PALE, expand: bool = false) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", ink)
	if expand:
		label.size_flags_horizontal = SIZE_EXPAND_FILL
		label.clip_text = true
	parent.add_child(label)
	return label


func _fill(color: Color, pad: int) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.set_content_margin_all(pad)
	style.set_corner_radius_all(4)
	return style


func _panel(parent: Node, color: Color, pad: int) -> PanelContainer:
	var panel := PanelContainer.new()
	panel.size_flags_horizontal = SIZE_EXPAND_FILL
	panel.add_theme_stylebox_override("panel", _fill(color, pad))
	parent.add_child(panel)
	return panel


func _ready() -> void:
	var page := _panel(self, Color("#0a191e"), 16)
	page.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	page.offset_left = 16
	page.offset_right = -16
	page.offset_top = 12
	page.offset_bottom = -12
	var col := _box(page, true, 10)
	var header := _box(col, false, 18)
	_label(header, "屍潮戰報", 28, GOLD)
	_info = _label(header, "", 15, MUTED, true)
	_back = Button.new()
	_back.text = "返回　Esc"
	_back.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	_back.pressed.connect(_close)
	header.add_child(_back)
	_empty = _label(col, "還沒有屍潮紀錄\n\n按 Esc 回到選關。遊玩後，在暫停或結算按 F2 看本場分析。", 19)
	_empty.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_empty.size_flags_vertical = SIZE_EXPAND_FILL
	_body = _box(col, false, 16)
	_body.size_flags_vertical = SIZE_EXPAND_FILL
	var side := _box(_body, true, 8)
	side.custom_minimum_size.x = 190
	_label(side, "最近場次　↑ ↓ 切換", 16, GOLD)
	_scroll = ScrollContainer.new()
	_scroll.size_flags_vertical = SIZE_EXPAND_FILL
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	side.add_child(_scroll)
	_list = _box(_scroll, true, 5)
	_list.size_flags_horizontal = SIZE_EXPAND_FILL
	var right := _box(_body, true, 9)
	right.size_flags_horizontal = SIZE_EXPAND_FILL
	var banner := _box(right, false, 12)
	_art = TextureRect.new()
	_art.custom_minimum_size = Vector2(105, 60)
	_art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	banner.add_child(_art)
	var metadata := _box(banner, true, 2)
	metadata.size_flags_horizontal = SIZE_EXPAND_FILL
	_heading = _label(metadata, "", 17, MUTED, true)
	_summary = _label(metadata, "", 20, PALE, true)
	_comparison = _label(right, "", 15, MINT, true)
	var columns := _box(right, false, 8)
	for group in GROUPS:
		var rows := _box(_panel(columns, Color("#122a31"), 10), true, 3)
		_label(rows, group[0], 17, GOLD)
		for caption in group.slice(1):
			var row := _box(rows, false, 3)
			_label(row, caption, 15, MUTED, true)
			_metrics.append(_label(row, "", 15))
	_line = _label(right, "", 15, MUTED, true)
	var heading := _box(right, false, 6)
	_label(heading, "每 10 秒擊退數", 16, GOLD)
	_axis = _label(heading, "", 14, MUTED, true)
	_axis.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_bars = Control.new()
	_bars.custom_minimum_size.y = 42
	_bars.size_flags_vertical = SIZE_EXPAND_FILL
	_bars.mouse_default_cursor_shape = CURSOR_CROSS
	_bars.draw.connect(_draw_bars)
	_bars.gui_input.connect(_chart_input)
	right.add_child(_bars)
	_details = _label(right, "", 14, PALE, true)


func present(history: History, live: Dictionary) -> void:
	_focus = get_viewport().gui_get_focus_owner()
	_entries = history.entries.duplicate()
	if not live.is_empty():
		_entries.push_front(live)
	_info.text = "僅存本機最近 %d 場　·　不記錄按鍵內容" % History.LIMIT
	if not history.error_message.is_empty():
		_info.text = history.error_message
	_info.add_theme_color_override("font_color", MUTED if history.error_message.is_empty() else RED)
	for b in _list.get_children():
		_list.remove_child(b)
		b.queue_free()
	for i in _entries.size():
		var row: Dictionary = _entries[i]
		var place: Dictionary = Campaign.STAGES[int(row.stage)]
		var button := Button.new()
		var stamp := "本場" if row.reason == "live" else String(row.time).substr(5, 11)
		button.text = "%s　%s\n%s　%d 隻" % [place.code, place.name, stamp, row.kills]
		button.mouse_default_cursor_shape = CURSOR_POINTING_HAND
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.focus_mode = FOCUS_NONE
		button.add_theme_font_size_override("font_size", 14)
		button.add_theme_stylebox_override("hover", _fill(Color("#2b4850"), 9))
		button.add_theme_stylebox_override("pressed", _fill(Color("#914137"), 9))
		button.add_theme_color_override("font_hover_color", PALE)
		button.add_theme_color_override("font_pressed_color", PALE)
		button.pressed.connect(_select.bind(i))
		_list.add_child(button)
	_empty.visible = _entries.is_empty()
	_body.visible = not _empty.visible
	show()
	_back.grab_focus()
	if _body.visible:
		_select(0)
		_scroll.scroll_vertical = 0


func _close() -> void:
	hide()
	if is_instance_valid(_focus) and _focus.is_visible_in_tree():
		_focus.grab_focus()


func handle_key(key: int) -> bool:
	match key:
		KEY_ESCAPE, KEY_F2, KEY_ENTER, KEY_KP_ENTER:
			_close()
		KEY_UP, KEY_DOWN:
			if not _entries.is_empty():
				_select(clampi(_index + (-1 if key == KEY_UP else 1), 0, _entries.size() - 1))
		KEY_LEFT, KEY_RIGHT:
			if not _entries.is_empty():
				_set_interval(_interval + (-1 if key == KEY_LEFT else 1))
		_:
			return false
	return true


func _accuracy(row: Dictionary) -> float:
	var attempts: int = row.correct + row.wrong
	return 100.0 * row.correct / attempts if attempts else -1.0


func accuracy_text(row: Dictionary) -> String:
	var value := _accuracy(row)
	return "%.1f%%" % value if value >= 0 else "—"


func _compare(row: Dictionary) -> String:
	if row.kills == 0:
		return "完成第一個字後，就能比較選敵和輸入時間。"
	for i in range(_index + 1, _entries.size()):
		var prior: Dictionary = _entries[i]
		if prior.stage == row.stage and prior.kills > 0:
			return "與同關上次相比　準確率 %+.1f 百分點　選敵 %+.2f 秒　倒數 %+.2f 秒" % [
				_accuracy(row) - _accuracy(prior), row.select_seconds / row.kills - prior.select_seconds / prior.kills,
				row.slack_median - prior.slack_median]
	return "這是該關最早有擊退的紀錄。再玩同一關可比較準確率、選敵時間和倒數。"


func _select(i: int) -> void:
	_index = i
	for j in _list.get_child_count():
		var b: Button = _list.get_child(j)
		b.add_theme_stylebox_override("normal", _fill(Color("#83352f") if j == i else Color("#11252b"), 9))
		b.add_theme_color_override("font_color", GOLD if j == i else MUTED)
	_scroll.ensure_control_visible(_list.get_child(i))
	var r: Dictionary = _entries[i]
	var stage: Dictionary = Campaign.STAGES[int(r.stage)]
	_art.texture = stage.picture
	_heading.text = "%s  %s　·　%s　·　%s　·　v%s" % [stage.code, stage.name, REASONS[r.reason], r.time, r.version]
	_summary.text = "擊退 %d　準確 %s　均速 %s　受傷 %d　%02d:%02d" % [
		r.kills, accuracy_text(r), "%.2f 鍵/秒" % (r.effective_keys / r.active_seconds) if r.active_seconds > 0 else "— 鍵/秒",
		r.hits, floori(r.seconds / 60.0), int(r.seconds) % 60]
	_comparison.text = _compare(r)
	var values := [
		"%.2f 秒" % (r.select_seconds / r.kills) if r.kills else "—",
		"%.2f 秒" % (r.input_seconds / r.kills) if r.kills else "—",
		"%d 次" % r.wrong_before, "%d 次" % (r.wrong - r.wrong_before), "%d 次" % r.backspaces,
		"%.0f%%" % (100.0 * r.urgent_first / r.kills) if r.kills else "—",
		"%.2f 秒" % r.slack_median if r.kills else "—", "%d 字" % r.close_calls,
		"%d 次" % r.slowdowns, "%.1f 秒" % r.added_seconds,
		"%d 字" % r.best_streak, "%d 波" % r.bursts, "%d 隻" % r.arrivals,
		"%d 隻" % r.cancelled, "%d 隻" % r.pending]
	for j in values.size():
		_metrics[j].text = values[j]
	_line.text = "無牌 %.1f 秒　·　有效 %d 鍵　·　錯 %d 鍵　·　倒數取每次擊退前最先出手的敵人" % [
		r.wait_seconds, r.effective_keys, r.wrong]
	_axis.text = "紅點代表受傷　·　移動滑鼠或按 ← → 看各時段"
	_set_interval(r.timeline.size() - 1)


func _set_interval(index: int) -> void:
	var r: Dictionary = _entries[_index]
	if r.timeline.is_empty():
		_details.text = "尚無時段資料"
	else:
		_interval = clampi(index, 0, r.timeline.size() - 1)
		var bucket: Dictionary = r.timeline[_interval]
		var start: int = r.timeline_start + 10 * _interval
		var speed := "%.2f" % bucket.measured_rate if bucket.measured_rate > 0 else "—"
		var details := "%d–%.1f 秒  擊退 %d  錯 %d  傷 %d  增援 %d 波／到場 %d  手速 %s  段末難度 %.2f" % [
			start, minf(start + 10.0, r.seconds), bucket.kills, bucket.wrong, bucket.hits,
			bucket.bursts, bucket.arrivals, speed, bucket.rate]
		if bucket.has("rate_min"):
			details += "  範圍 %.2f–%.2f" % [bucket.rate_min, bucket.rate_max]
			details += "\n各牌補秒 %.1f 秒  連慢急降 %d 次" % [bucket.added_seconds, bucket.fast_drops]
			details += "  升速受阻字數（可重疊）  樣本不足 %d  準確率 %d  餘裕 %d  受傷 %d" % [
				bucket.blocked_window, bucket.blocked_accuracy, bucket.blocked_slack, bucket.blocked_hit]
		else:
			details += " 鍵/秒"
		_details.text = details
	_bars.queue_redraw()


func _chart_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion or event is InputEventMouseButton:
		var count: int = _entries[_index].timeline.size()
		_set_interval(floori(event.position.x / _bars.size.x * count))


func _draw_bars() -> void:
	if _entries.is_empty():
		return
	var slices: Array = _entries[_index].timeline
	var area := _bars.size
	var peak := 1
	for segment in slices:
		peak = maxi(peak, segment.kills)
	var step := area.x / maxi(1, slices.size())
	var width := minf(78, maxf(1, step * 0.75))
	var labels := step >= 32 and area.y >= 56
	var font := get_theme_default_font()
	_bars.draw_rect(Rect2(Vector2.ZERO, area), Color("#0f2329"))
	for i in slices.size():
		var item: Dictionary = slices[i]
		var x := (i + 0.5) * step
		var h := maxf(2.0, (area.y - (31.0 if labels else 14.0)) * item.kills / peak)
		var color := GOLD if i == _interval else MINT
		_bars.draw_rect(Rect2(x - width * 0.5, area.y - h, width, h), color)
		if labels:
			_bars.draw_string(font, Vector2(x - step * 0.5, area.y - h - 5),
				str(item.kills), HORIZONTAL_ALIGNMENT_CENTER, step, 14, color)
		if item.hits > 0:
			_bars.draw_circle(Vector2(x, 6), 3.5, RED)
