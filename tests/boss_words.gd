extends SceneTree

const Game := preload("res://scripts/level_game.gd")
var failures := 0


func _initialize() -> void:
	call_deferred("run")


func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)


func play_article(game: Game, keys_seen: Dictionary) -> void:
	# 3-3 起固定每鍵 0.80 秒。延長主線不能連帶放寬舊九關的倒數。
	var seconds_per_key := lerpf(1.25, 0.8, float(mini(game.stage_index, 8)) / 8.0)
	for line_index in Game.BOSS_MAX_HP:
		var line: Array = game.passage[line_index]
		var text := ""
		var key_count := 0
		for syllable in Game.ReadingRules.resolve(line[0], line[1]).split(" "):
			var longest := 0
			for option in syllable.split("/"):
				longest = maxi(longest, game._keys_for_reading(option).size())
			key_count += longest
		check(is_equal_approx(game.boss_time_limit, 4.0 + seconds_per_key * key_count), "Wrong deadline: " + line[0])
		if game.boss_id == "four_arm":
			check(game.boss_cards.size() == 2, "Four-arm split")
			check(game.keys_for_enemy(game.boss_cards[0])[0] != game.keys_for_enemy(game.boss_cards[1])[0], "Dual opening collision")
		game.advance(3.0)
		for card in game.boss_cards:
			text += str(card.word)
			check(card.word.length() == card.readings.size(), "Invalid reading count")
			for i in card.word.length():
				for key in game.keys_for_enemy(card):
					keys_seen[key] = true
					game.advance(seconds_per_key)
					check(game.press(key), "Cannot type " + str(card.word))
		check(text == line[0] and text.length() >= 5, "Missing passage line: " + text)
		if game.boss_id == "final_press" and line_index == Game.BOSS_MAX_HP - 1:
			check(text.ends_with("回程"), "Missing return ticket")
		check(game.boss_phase == "hurt" and game.hp == 3, "Damage or deadline: " + text)
		game.advance(2.0)


func run() -> void:
	seed(502)
	var total := 0
	var keys_by_world: Array[Dictionary] = []
	for world in Game.Campaign.WORLDS.size():
		keys_by_world.append({})
	for stage in Game.STAGES.size():
		for form in Game.Campaign.forms(stage).size():
			var game := Game.new()
			game.start_boss_challenge(stage, form, true)
			var id := game.boss_id
			var articles: Array = Game.CampaignLexicon.PASSAGES[id]
			check(articles.size() >= 6, "Small passage bank " + id)
			total += articles.size()
			var legacy := [articles[0][0][0], articles[0][1][0], "v0.4 legacy word"]
			game.boss_word_history[id] = legacy
			game.advance(game.intro_duration())
			check(game.passage != articles[0], "Forgot last article from v0.5.1")
			game.boss_word_history.clear()
			game.start_boss_challenge(stage, form, true)
			check(game.boss_word_history.is_empty(), "Intro consumed an unseen passage")
			var previous := ""
			for cycle in 3:
				var seen := []
				for round_index in articles.size():
					game.advance(game.intro_duration())
					var opening: String = game.passage[0][0]
					check(game.boss_id == id and game.passage.size() == 4, "Wrong boss or passage")
					check(opening not in seen and opening != previous, "Repeated article: " + id)
					seen.append(opening)
					previous = opening
					play_article(game, keys_by_world[Game.STAGES[stage].world])
					check(game.state == "boss" and game.boss_phase == "intro", "Loop stopped")
					# Simulate reloading exactly the history stored on disk, mid-cycle.
					if round_index == 2:
						var saved := game.boss_word_history.duplicate(true)
						game = Game.new()
						game.boss_word_history = saved
						game.start_boss_challenge(stage, form, true)
			print("%s: %d articles, three full cycles" % [id, articles.size()])
	for keys in keys_by_world:
		for key in Game.HSU.values():
			check(keys.has(key), "Missing physical key: " + str(key))
	print("Boss passages: %d articles, %d failures" % [total, failures])
	quit(1 if failures else 0)
