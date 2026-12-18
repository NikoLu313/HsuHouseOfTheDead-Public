extends SceneTree

const Game := preload("res://scripts/level_game.gd")
const PAPER_STAGES := {
	"paper-ferry": ["木屐沾水", 6],
	"paper-alley": ["雨停傘開", 6],
	"paper-shrine": ["紅鬚落灰", 7],
}
var failed := false


func _initialize() -> void:
	call_deferred("run")


func verify(ok: bool, message: String) -> void:
	if not ok:
		push_error(message)
		failed = true


func check_bank(bank: Dictionary) -> void:
	for word: String in bank:
		var readings: PackedStringArray = bank[word].split(" ")
		verify(readings.size() == word.length(), "Syllable count: " + word)
		for syllable in readings:
			for option in syllable.split("/"):
				verify(not option.is_empty(), "Empty reading: " + word)
				for symbol in option:
					verify(Game.HSU.has(symbol), "Unknown key: " + word + " " + symbol)


func play_wave(game: Game, stage: int, seen: Dictionary) -> void:
	var place: Dictionary = Game.STAGES[stage]
	game.start(stage)
	game.advance(game.travel_duration + Game.WALK_IN_TIME + 0.01)
	game.advance(place.group_interval - game.combat_time - 0.02)
	verify(game.enemies.size() == place.group_size, "Wrong opening group: " + place.id)
	game.advance(0.04)
	verify(game.enemies.size() == place.group_size + 1, "Wrong reinforcement time: " + place.id)
	var dealt := {}
	var long_count := 0
	for step in 1000:
		if game.state == "boss":
			break
		var enemy := game.suggested_target()
		if enemy.is_empty():
			game.advance(0.25)
			continue
		if enemy.char_index == 0:
			verify(not dealt.has(enemy.word), "Repeat within wave: " + enemy.word)
			dealt[enemy.word] = true
			seen[enemy.word] = seen.get(enemy.word, 0) + 1
			if enemy.word.length() > 2:
				long_count += 1
		for key in game.keys():
			verify(game.press(key), "Cannot type: " + enemy.word)
	verify(game.state == "boss" and dealt.size() == Game.WAVE_SIZE, "Incomplete wave: " + place.id)
	verify(long_count == place.long_words, "Wrong long-card count: " + place.id)


func check_horde_rotation() -> void:
	seed(751)
	var game := Game.new()
	var recent := []
	for stage in [0, 3, 6, 9, 12, 0]:
		game.start_horde(stage)
		var shown := {}
		for step in 800:
			game.advance(0.18)
			for enemy in game.enemies:
				if enemy.slot < 0 or shown.has(enemy.id):
					continue
				shown[enemy.id] = true
				verify(not recent.has(enemy.word), "Recent horde repeat: " + enemy.word)
				recent.append(enemy.word)
				if recent.size() > 120:
					recent.pop_front()
			if shown.size() >= 32:
				break
			if not game.suggested_target().is_empty():
				game.press(game.keys()[game.typed.size()])
		verify(shown.size() >= 32, "Too few horde cards on stage " + str(stage))


func run() -> void:
	check_horde_rotation()
	seed(4137)
	var game := Game.new()
	var paper_words := {}
	for stage in Game.Campaign.FINAL_STAGE:
		var place: Dictionary = Game.STAGES[stage]
		game.start(stage)
		var bank := game._wave_bank()
		check_bank(bank)
		verify(bank.size() >= 100, "Small wave bank: " + place.id)
		var words: Dictionary = Game.EndlessHorde.WorldLexicon.WORDS[place.world]
		for word in words:
			verify(bank.has(word), "Missing themed word: " + word)
		var horde := Game.EndlessHorde.new(place.world)
		check_bank(horde.bank)
		verify(Game.EndlessHorde.common_bank().size() >= 1500 and horde.bank.has_all(Game.EndlessHorde.common_bank().keys()), "Missing shared characters")
		verify(Game.EndlessHorde._character_bank(place.world).size() >= 180, "Small single-character bank: " + place.id)
		if place.id in PAPER_STAGES:
			var stage_words: Dictionary = Game.CampaignLexicon.WAVES[place.id]
			var expected: Array = PAPER_STAGES[place.id]
			verify(words.size() >= 44 and stage_words.size() >= 32, "Incomplete themed words: " + place.id)
			verify(stage_words.has(expected[0]) and place.long_words == expected[1], "Wrong theme or pace: " + place.id)
			verify(bank.size() == words.size() + stage_words.size(), "Shared and local words overlap: " + place.id)
			paper_words.merge(bank)
			var approved: Dictionary = Game.EndlessHorde.CHARACTERS[place.world].duplicate()
			verify(approved.size() >= 96, "Small paper theme bank")
			approved.merge(Game.EndlessHorde.common_bank())
			verify(horde.bank.size() == approved.size()
				and horde.bank.has_all(approved.keys()), "Unreviewed paper horde characters")
			for glyph in ["空", "著", "長", "誰", "地"]:
				verify(not horde.bank.has(glyph), "Context needed for single glyph: " + glyph)
		print(place.code, " | horde characters ", horde.bank.size())
		var seen := {}
		var new_counts := PackedStringArray()
		for trial in 6:
			var before := seen.size()
			play_wave(game, stage, seen)
			new_counts.append(str(seen.size() - before))
		verify(seen.size() >= 32, "Too few distinct words across retries: " + place.id)
		var local_count := 0
		var most_common := ""
		for word: String in seen:
			if not words.has(word):
				local_count += seen[word]
			if seen[word] > seen.get(most_common, 0):
				most_common = word
		print(place.code, " | wave bank ", bank.size(), " | distinct in six plays ", seen.size(), " | long/10 ", place.long_words)
		print("  new each play ", ", ".join(new_counts), " | local ", local_count, "/", 6 * Game.WAVE_SIZE,
			" | most frequent ", most_common, " x", seen.get(most_common, 0))
	verify(paper_words.size() >= 140, "Paper city vocabulary incomplete")
	var pools := Game.CampaignLexicon.DUELS.values()
	pools.append_array([Game.Lexicon.BOSS_WORDS, Game.Lexicon.SIGNAL_ORDERS, Game.Lexicon.MIDNIGHT_WORDS])
	var total := 0
	for bank: Dictionary in pools:
		verify(bank.size() >= 12, "Boss bank below 12 words")
		check_bank(bank)
		total += bank.size()
	print("Archived short-word entries (active passages tested by boss_words): ", total)
	quit(1 if failed else 0)
