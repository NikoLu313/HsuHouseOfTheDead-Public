extends SceneTree

const Game := preload("res://scripts/level_game.gd")
const Lexicon := Game.CampaignLexicon
const ORIGINAL_ARTICLES := 6
# 只固定這一批校稿的摘要。每王仍可擴充其他篇章。
# 主音總鍵數、短、輕、中、重。分界取同王舊 24 句的第 1、6、18、24 筆。
const STORIES := {
	"surname": [1765, 1, 25, 25, 9],
	"shadow": [1797, 1, 17, 32, 10],
	"bell": [1819, 2, 11, 37, 10],
}
const LOG_WORDS := ["潛水日誌", "航海日誌", "潛航日誌"]

var game := Game.new()
var failures := 0
var summary := {}
var story_sequences := 0


func _initialize() -> void:
	call_deferred("run")


func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		if failures <= 12:
			push_error(message)


# 保留逐字界線才可驗換牌。兩音同鍵只打一次，不同字位的候選取所有組合。
func sequences(word: String, reading: String) -> Array:
	var syllables := reading.split(" ")
	if word.is_empty() or word.length() != syllables.size():
		check(false, "Syllable count mismatch: " + word)
		return []
	var paths := [[]]
	for syllable in syllables:
		var options: Array[String] = []
		for option in syllable.split("/"):
			var tones := 0
			for symbol in option:
				if not Game.HSU.has(symbol):
					check(false, "Unknown symbol in " + word + ": " + symbol)
					return []
				if symbol in "ˊˇˋ˙":
					tones += 1
			var keys := "".join(game._keys_for_reading(option))
			if keys.length() < 2 or tones > 1:
				check(false, "Invalid reading in " + word + ": " + option)
				return []
			if keys in options:
				continue
			for other in options:
				check(not keys.begins_with(other) and not other.begins_with(keys),
					"Strict prefix in %s: %s / %s" % [word, other, keys])
			options.append(keys)
		var extended := []
		for path: Array in paths:
			for keys in options:
				extended.append(path + [keys])
		paths = extended
	return paths


func check_repeats(word: String, keys: String) -> void:
	# 只豁免既有「日誌」結尾 RJ JJ。保留「誌」的屍潮單字練習。
	if word in LOG_WORDS and keys.ends_with("rjjj"):
		keys = keys.left(-1)
	for i in range(2, keys.length()):
		if keys[i] == keys[i - 1] and keys[i] == keys[i - 2]:
			check(false, "Triple key in %s: %s" % [word, keys])
			return


func type_keys(word: String, keys: String) -> void:
	for key in keys:
		if not game.press(key):
			check(false, "Rejected input in %s: %s" % [word, keys])
			return


func check_bank(stage: int, bank: Dictionary, endless: bool) -> void:
	for word: String in bank:
		if endless:
			check(word.length() == 1, "Horde word: " + word)
		var paths := sequences(word, bank[word])
		for path: Array in paths:
			var keys := "".join(path)
			check_repeats(word, keys)
			# reading_rules.gd 已逐詞驗主讀及單處異讀。另驗多處混用的排列。
			if paths.size() <= 2:
				continue
			if endless:
				game.start_horde(stage, word)
			else:
				game.start(stage, word)
			game.advance(Game.WALK_IN_TIME + 0.01 + (0.0 if endless else game.travel_duration))
			check(game.nearest_enemy().get("word") == word, "Missing opening: " + word)
			type_keys(word, keys)
			check(game.kills == 1, "Incomplete word: " + word)


func play_line(stage: int, form: int, article: Array, index: int, path: Array) -> void:
	var line: Array = article[index]
	var text: String = line[0]
	var split := game.boss_id == "four_arm"
	var keys := "".join(path)
	for order in (2 if split else 1):
		game.start_boss_challenge(stage, form)
		game.passage = article
		game.boss_hp = Game.BOSS_MAX_HP - index
		game.advance(game.intro_duration())
		if split:
			var cut: int = line[2]
			check(path[0][0] != path[cut][0], "Shared opening key: " + text)
			check(is_equal_approx(game.second_card_delay, 0.7), "Wrong right-card delay: " + text)
			game.advance(0.7)
			check(game.second_card_delay == 0.0, "Right card unavailable: " + text)
			if order == 1:
				keys = "".join(path.slice(cut) + path.slice(0, cut))
				check_repeats(text, keys)
		type_keys(text, keys)
		check(game.boss_phase == "hurt", "Incomplete sentence: " + text)


func load_grade(longest: int, baseline: Array[int]) -> int:
	if longest < baseline[0]:
		return 1
	if longest <= baseline[5]:
		return 2
	return 3 if longest <= baseline[17] else 4


func check_boss(stage: int, form: int) -> void:
	game.start_boss_challenge(stage, form)
	var id := game.boss_id
	var articles: Array = Lexicon.PASSAGES[id]
	if articles.size() < ORIGINAL_ARTICLES + STORIES.size():
		check(false, "Missing story: " + id)
		return
	var baseline: Array[int] = []
	var openings := {}
	for a in articles.size():
		var article: Array = articles[a]
		if article.size() != 4:
			check(false, "Expected four lines: " + id)
			return
		var opening: String = article[0][0]
		check(not openings.has(opening), "Duplicate opening: " + opening)
		openings[opening] = true
		var previous_heavy := false
		for i in article.size():
			var line: Array = article[i]
			var text: String = line[0]
			var paths := sequences(text, Game.ReadingRules.resolve(text, line[1]))
			if paths.is_empty():
				return
			if id == "four_arm" and (line.size() < 3 or line[2] <= 0 or line[2] >= text.length()):
				check(false, "Invalid split: " + text)
				return
			var longest := 0
			for path: Array in paths:
				var keys := "".join(path)
				longest = maxi(longest, keys.length())
				if a >= ORIGINAL_ARTICLES:
					check_repeats(text, keys)
				if a >= ORIGINAL_ARTICLES or paths.size() > 2:
					play_line(stage, form, article, i, path)
			if a < ORIGINAL_ARTICLES:
				baseline.append(longest)
				continue
			if a >= ORIGINAL_ARTICLES + STORIES.size():
				continue
			var route: String = Lexicon.STORY_ROUTES[a - ORIGINAL_ARTICLES]
			var grade := load_grade(longest, baseline)
			check(longest <= baseline[23], "Over %d keys: %s" % [baseline[23], text])
			check(not (grade == 4 and previous_heavy), "Adjacent heavy lines: " + text)
			previous_heavy = grade == 4
			summary[route][0] += "".join(paths[0]).length()
			summary[route][grade] += 1
			story_sequences += paths.size()
		if a == ORIGINAL_ARTICLES - 1:
			baseline.sort()


func run() -> void:
	seed(606)
	if Lexicon.STORY_ROUTES.slice(0, STORIES.size()) != STORIES.keys():
		push_error("Expected A/B/C after the six original articles")
		quit(1)
		return
	for route in STORIES:
		summary[route] = [0, 0, 0, 0, 0]
	var horde_worlds := {}
	for stage in Game.STAGES.size():
		if stage < Game.Campaign.FINAL_STAGE:
			game.start(stage)
			check_bank(stage, game._wave_bank(), false)
			var world: int = Game.STAGES[stage].world
			if not horde_worlds.has(world):
				check_bank(stage, Game.EndlessHorde.new(world).bank, true)
				horde_worlds[world] = true
		for form in Game.Campaign.forms(stage).size():
			check_boss(stage, form)
	for route in STORIES:
		check(summary[route] == STORIES[route], "Changed story totals: " + route)
	# v0.8.20 補入「一」變調及「個」「耳朵」輕聲，原有 200 組外增加 73 組。
	check(story_sequences == 273, "Changed story reading combinations")
	print("Lexicon balance [keys, short, light, medium, heavy]: ", summary,
		", story sequences = ", story_sequences, ", failures = ", failures)
	quit(1 if failures else 0)
