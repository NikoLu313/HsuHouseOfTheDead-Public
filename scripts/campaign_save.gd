extends RefCounted

const Campaign := preload("res://scripts/campaign.gd")
const PATH := "user://campaign-v1.json"


static func read(path: String = PATH) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var value: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not value is Dictionary or value.get("version") != 1:
		return {}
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
	return value


static func boss_words_path(path: String, id: String) -> String:
	return "%s-words-%s.json" % [path.get_basename(), id]


static func read_boss_words(path: String) -> Array:
	if FileAccess.file_exists(path):
		var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
		if data is Dictionary and data.get("words") is Array:
			return data.words
	return []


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
