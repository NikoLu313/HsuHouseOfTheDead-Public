extends "res://scripts/round_recorder.gd"

const PROGRESS := {"characters": 0, "mob_chars": 0, "boss_chars": 0, "mob_kills": 0, "boss_kills": 0, "boss_lines": 0}


func _init(stage: int, form: int, boss: bool) -> void:
	_totals.merge(PROGRESS)
	_totals.start_stage = stage
	_totals.start_form = form
	_totals.start_boss = boss
	_totals.form = form
	_next_window()


func _next_window() -> void:
	super()
	_timeline[-1].merge(PROGRESS)
	_timeline[-1].active_seconds = 0.0


func elapse(step: float, playable: bool) -> void:
	advance(_totals.seconds + step, step, playable)


func start_boss(form: int) -> void:
	_totals.form = form


func character(keys: int, boss: bool) -> void:
	_count("effective_keys", keys)
	_count("characters")
	_count("boss_chars" if boss else "mob_chars")


func mob_defeated() -> void:
	_count("kills")
	_count("mob_kills")


func boss_line(defeated: bool) -> void:
	_count("boss_lines")
	if defeated:
		_count("kills")
		_count("boss_kills")


func hit() -> void:
	_count("hits")


func snapshot() -> Dictionary:
	var result := super()
	# 正篇平均涵蓋本輪全部有題時間，含選題、錯鍵、修正與未完成的尾字。
	for row: Dictionary in [result] + result.timeline:
		if row.active_seconds > 0.0:
			row.measured_rate = row.effective_keys / row.active_seconds
	return result
