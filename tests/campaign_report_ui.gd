extends SceneTree

const Report := preload("res://scripts/horde_report.gd")
const History := preload("res://scripts/horde_history.gd")
const Recorder := preload("res://scripts/campaign_recorder.gd")
const Campaign := preload("res://scripts/campaign.gd")
const Horde := preload("res://scripts/horde_recorder.gd")
var failures := 0


func _initialize() -> void:
	run.call_deferred()


func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)


func row(start: int, boss: bool, form: int, count: int) -> Dictionary:
	var recorder := Recorder.new(start, form, boss)
	recorder.elapse(1.0, false)
	recorder.wrong_key(true, true)
	recorder.elapse(9.0, true)
	recorder.wrong_key(true, false)
	recorder.wrong_key(false, false)
	for i in count:
		recorder.character(3, boss)
		for j in 3:
			recorder.accepted_key()
	recorder.elapse(4.5, true)
	recorder.hit()
	recorder.character(2, true)
	recorder.accepted_key()
	recorder.accepted_key()
	recorder.boss_line(false)
	var entry := recorder.snapshot()
	entry.merge({"stage": start, "reason": "retry", "time": "2026-12-13 19:00:00", "version": "0.7.10"})
	return entry


func check_layout(report: Report, dimensions: Vector2) -> void:
	report.size = dimensions
	await process_frame
	await process_frame
	check(report._details.get_rect().size.y > 0 and report._details.get_global_rect().end.y <= dimensions.y,
		"Report taller than %s" % dimensions)
	for label: Label in report.find_children("*", "Label", true, false):
		if not label.is_visible_in_tree():
			continue
		var font := label.get_theme_font("font")
		var size := label.get_theme_font_size("font_size")
		for line in label.text.split("\n"):
			var width := font.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
			check(width <= label.size.x and label.get_global_rect().end.x <= dimensions.x, "Clipped %s" % line)


func run() -> void:
	var report := Report.new()
	root.add_child(report)
	var records := History.new(true)
	report.present(records, {})
	check(report._title.text == "正篇戰報" and report._empty.visible and "正篇" in report._empty.text, "Empty campaign")
	report.handle_key(KEY_ESCAPE)
	var final := Campaign.FINAL_STAGE
	records.entries.append(row(0, true, 0, 11))
	records.entries.append(row(1, false, 0, 9))
	records.entries.append(row(0, false, 0, 6))
	records.entries.append(row(final, true, 1, 7))
	records.entries.append(row(final, true, 0, 8))
	var live := row(0, false, 0, 8)
	live.reason = "live"
	live.stage = final
	live.form = 1
	report.present(records, live)
	check(report._entries.size() == 6 and records.entries.size() == 5, "Live view changed saved history")
	check("終戰" in report._heading.text and "進行中" in report._heading.text and "完成 9 字" in report._summary.text,
		"Campaign summary")
	check("字數 7 → 9" in report._comparison.text, "Same origin across different ending stages")
	check(report._metrics[0].text == "1-1 開場" and "四臂排字偶" in report._metrics[1].text, "Start and reached form")
	check(report._metrics[10].text == "3 次" and report._metrics[11].text == "1 次"
		and report._metrics[12].text == "1 次" and report._metrics[13].text == "1 次", "Wrong-key breakdown overlaps")
	check(report._chart_title.text == "每 10 秒完成字數" and "10–14.5 秒" in report._details.text
		and "完成 1 字" in report._details.text and "完成長句 1 句" in report._details.text, "Last partial interval")
	report.handle_key(KEY_LEFT)
	check("完成 8 字" in report._details.text and "首領 0" in report._details.text, "Earlier interval")
	report.handle_key(KEY_DOWN)
	check("與同起點" not in report._comparison.text and report._metrics[0].text == "1-1 首領", "Boss vs normal start")
	report._select(4)
	check("與同起點" not in report._comparison.text, "Different final forms")
	# Stress long labels without adding records to the user's history.
	live.merge({"characters": 1234, "boss_kills": 14, "hits": 10, "seconds": 3614.5, "timeline_start": 3600}, true)
	report._select(0)
	for dimensions in [Vector2(900, 550), Vector2(1160, 720)]:
		await check_layout(report, dimensions)
	report.handle_key(KEY_ESCAPE)
	var horde := Horde.new(1.0, 0.0).snapshot()
	horde.merge({"stage": final, "reason": "live", "time": live.time, "version": live.version})
	report.present(History.new(), horde)
	check(report._title.text == "屍潮戰報" and not report._route.visible and report._line.visible
		and "困難" in report._heading.text and "擊退數" in report._chart_title.text, "Campaign labels leaked into horde")
	report.handle_key(KEY_F2)
	check(not report.visible, "Close report")
	report.free()
	print("Campaign report UI: origin, progress, intervals, layouts and mode switch; failures = ", failures)
	quit(1 if failures else 0)
