extends RefCounted

const Campaign := preload("res://scripts/campaign.gd")
const CampaignLexicon := preload("res://scripts/campaign_lexicon.gd")
const PATH := "user://campaign-v1.json"


static func _read_dictionary(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var value: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	return value if value is Dictionary else {}


static func read(path: String = PATH) -> Dictionary:
	var value := _read_dictionary(path)
	if value.get("version") != 1:
		return {}
	value.version = 1
	if not value.get("stage") is String or value.get("encounter") not in ["travel", "boss"]:
		return {}
	var stage := Campaign.stage_for_id(value.stage)
	if stage < 0:
		return {}
	for key in ["score", "kills", "form"]:
		var number: Variant = value.get(key)
		if typeof(number) not in [TYPE_INT, TYPE_FLOAT] or number < 0 or number > 2147483647 or number != floorf(number):
			return {}
		value[key] = int(number)
	if value.form >= Campaign.forms(stage).size() or (value.encounter == "travel" and value.form != 0):
		return {}
	value.erase("story_history")
	return value


static func boss_words_path(path: String, id: String) -> String:
	return "%s-words-%s.json" % [path.get_basename(), id]


static func read_boss_history(path: String) -> Dictionary:
	var data := _read_dictionary(path)
	return {"words": data.words if data.get("words") is Array else [],
		"completed": data.completed if data.get("completed") is Array else []}


static func read_story_history(path: String = PATH) -> Dictionary:
	# 通關後同檔只保留閱讀紀錄，不再提供接關。舊版沒有此欄仍能接續。
	var data: Variant = _read_dictionary(path).get("story_history")
	var history := {"routes": [], "shown": {}, "completed": {}, "ending_route": ""}
	if data is Dictionary:
		if data.get("routes") is Array:
			for route in data.routes:
				if route in CampaignLexicon.STORY_ROUTES and route not in history.routes:
					history.routes.append(route)
		for key in ["shown", "completed"]:
			if data.get(key) is Dictionary:
				for id in Campaign.BOSSES:
					if data[key].get(id) is Array:
						history[key][id] = data[key][id]
		# v0.7 已分開保存正篇完成篇目與直接挑戰紀錄。只認正篇終印的有效路線。
		# 舊檔的完成清單按首次完成順序排列，新檔另記最近通關的路線。
		var final_id: String = Campaign.FINAL_FORMS[-1]
		for passage in history.completed.get(final_id, []):
			if not passage is String:
				continue
			for route in CampaignLexicon.STORY_ROUTES:
				if passage == final_id + "/" + route:
					history.ending_route = route
					if data.get("ending_route") is String and data.ending_route == route:
						return history
	return history


static func write(point: Dictionary, path: String = PATH) -> Error:
	var pending := "%s.%d.new" % [path, OS.get_process_id()]
	var file := FileAccess.open(pending, FileAccess.WRITE)
	if file == null:
		return FileAccess.get_open_error()
	file.store_string(JSON.stringify(point))
	file.flush()
	var result := file.get_error()
	file.close()
	if result != OK:
		return result
	return DirAccess.rename_absolute(ProjectSettings.globalize_path(pending), ProjectSettings.globalize_path(path))
