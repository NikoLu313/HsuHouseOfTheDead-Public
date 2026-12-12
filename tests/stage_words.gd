extends SceneTree

const Game := preload("res://scripts/level_game.gd")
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
	game.advance(2.5)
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
			seen[enemy.word] = true
			if enemy.word.length() > 2:
				long_count += 1
		for key in game.keys():
			verify(game.press(key), "Cannot type: " + enemy.word)
	verify(game.state == "boss" and dealt.size() == Game.WAVE_SIZE, "Incomplete wave: " + place.id)
	verify(long_count == place.long_words, "Wrong long-card count: " + place.id)


func run() -> void:
	seed(4137)
	var game := Game.new()
	for stage in Game.Campaign.FINAL_STAGE:
		var place: Dictionary = Game.STAGES[stage]
		game.start(stage)
		var bank := game._wave_bank()
		check_bank(bank)
		verify(bank.size() >= 70, "Small wave bank: " + place.id)
		var words: Dictionary = Game.EndlessHorde.WorldLexicon.WORDS[place.world]
		for word in words:
			verify(bank.has(word), "Missing themed word: " + word)
		var horde := Game.EndlessHorde.new(place.world)
		check_bank(horde.bank)
		verify(horde.bank.size() >= 70, "Small single-character bank: " + place.id)
		print(place.code, " | horde characters ", horde.bank.size())
		var seen := {}
		for trial in 6:
			play_wave(game, stage, seen)
		verify(seen.size() >= 32, "Too few distinct words across retries: " + place.id)
		print(place.code, " | wave bank ", bank.size(), " | distinct in six plays ", seen.size(), " | long/10 ", place.long_words)
	var pools := Game.CampaignLexicon.DUELS.values()
	pools.append_array([Game.Lexicon.BOSS_WORDS, Game.Lexicon.SIGNAL_ORDERS, Game.Lexicon.MIDNIGHT_WORDS])
	var total := 0
	for bank: Dictionary in pools:
		verify(bank.size() >= 12, "Boss bank below 12 words")
		check_bank(bank)
		total += bank.size()
	print("Archived short-word entries (active passages tested by boss_words): ", total)
	quit(1 if failed else 0)
