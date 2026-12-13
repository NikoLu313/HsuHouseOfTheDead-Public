extends SceneTree

const Game := preload("res://scripts/level_game.gd")
const Save := preload("res://scripts/campaign_save.gd")
const Routes := Game.CampaignLexicon.STORY_ROUTES
var checkpoint := {}
var failures := 0


func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)


func finish_article(game: Game) -> void:
	for line in Game.BOSS_MAX_HP:
		check(game.passage_line == line, "Unexpected line in " + game.passage_id)
		game.advance(0.8)
		for card in game.boss_cards:
			for i in card.word.length():
				for key in game.keys_for_enemy(card):
					check(game.press(key), "Rejected input in " + game.passage_id)
		check(game.boss_phase == "hurt", "Incomplete line in " + game.passage_id)
		game.advance(2.0)


func story_cycles() -> void:
	var game := Game.new()
	game.checkpoint_reached.connect(func(point): checkpoint = point)
	var played := []
	for run in Routes.size():
		game.start()
		var route := game.story_route
		check(route in Routes and route not in played, "Story route repeated")
		played.append(route)
		var index := 6 + Routes.find(route)
		for stage in Game.STAGES.size():
			check(checkpoint.story_route == route and not checkpoint.has("passage_id"), "Stale travel checkpoint")
			# 跳過小怪，保留真實的進王、四句輸入、轉場與終戰換型態。
			game._start_boss()
			for form in Game.Campaign.forms(stage).size():
				var boss: String = Game.Campaign.forms(stage)[form]
				var id: String = boss + "/" + route
				check(game.boss_id == boss and game.passage_id == id, "Unexpected passage for " + boss)
				check(checkpoint.boss_id == boss and checkpoint.form == form and checkpoint.passage_id == id, "Missing checkpoint " + id)
				check(id not in game.story_word_history.get(boss, []), "Intro consumed " + id)
				game.advance(game.intro_duration())
				check(game.passage == Game.CampaignLexicon.PASSAGES[boss][index], "Wrong article " + id)
				check(id in game.story_word_history[boss] and id not in game.story_completed.get(boss, []), "Premature completion " + id)
				finish_article(game)
				check(id in game.story_completed.get(boss, []), "Completion missing " + id)
				if failures:
					return
		check(game.state == "victory", "Story did not finish")
	check(game.boss_word_history.is_empty() and game.boss_completed.is_empty(), "Story changed practice")
	game.start()
	check(game.story_route != played.back(), "Same route across cycles")


func retry_and_practice() -> void:
	var game := Game.new()
	game.checkpoint_reached.connect(func(point): checkpoint = point)
	game.restore({"stage": "printshop", "form": 1, "encounter": "boss", "score": 2500, "kills": 99})
	var point := checkpoint.duplicate()
	var route := game.story_route
	check(route in Routes and game.boss_id == "four_arm", "Legacy save not upgraded")
	game.advance(game.intro_duration())
	var article := game.passage
	for key in game.keys():
		game.press(key)
	for miss in 3:
		game.advance(game.boss_time_left + 0.1)
		game.advance(Game.BOSS_BITE_TIME)
	check(game.state == "defeat" and game.story_completed.is_empty(), "Defeat recorded a completion")
	game.restore(point)
	game.advance(game.intro_duration())
	check(game.passage == article and game.passage_line == 0 and game.boss_form == 1, "Lost article on retry")
	check(game.hp == 3 and game.boss_hp == 4 and game.score == 2500 and game.kills == 99, "Lost checkpoint totals")
	check(game.route_history == [route] and game.story_word_history.four_arm == [point.passage_id], "Duplicate history")
	var saved_history := game.story_word_history.duplicate(true)
	game.start_boss_challenge(Game.Campaign.FINAL_STAGE, 1, true)
	for round_index in Game.PASSAGE_IDS.size():
		game.advance(game.intro_duration())
		var id := game.passage_id
		check(game.boss_word_history.four_arm.size() == round_index + 1, "Practice missed article")
		game.retry_boss_challenge()
		game.advance(game.intro_duration())
		check(game.passage_id == id and game.loop_boss and game.boss_form == 1, "Rerolled practice on retry")
		finish_article(game)
		if failures:
			return
	check(game.boss_completed.four_arm.size() == 9, "Practice omitted a passage")
	check(checkpoint == point and game.story_word_history == saved_history and game.story_completed.is_empty(), "Practice changed story")
	point.story_route = null
	game.restore(point)
	check(game.story_route == route, "Lost valid passage after route corruption")
	point.story_route = route
	point.passage_id = "type_picker/obsolete"
	game.restore(point)
	check(game.passage_id == "four_arm/" + route, "Invalid saved passage escaped its boss")


func save_roundtrip() -> void:
	var scratch := "user://verify-story-%d.json" % OS.get_process_id()
	var route: String = checkpoint.story_route
	var saved := checkpoint.duplicate()
	saved.story_history = {"routes": [null, route, route, "obsolete"], "shown": {"four_arm": [saved.passage_id]}, "completed": false}
	check(Save.write(saved, scratch) == OK, "Cannot write story checkpoint")
	var loaded := Save.read(scratch)
	var history := Save.read_story_history(scratch)
	check(loaded == checkpoint, "Save changed checkpoint")
	check(history.routes == [route] and history.shown.four_arm == [saved.passage_id] and history.completed.is_empty(), "Corrupt story history")
	check(Save.write({"story_history": history}, scratch) == OK, "Cannot write completed save")
	check(Save.read(scratch).is_empty() and Save.read_story_history(scratch) == history, "Completed save lost history")
	check(Save.write({"words": ["legacy opening"]}, scratch) == OK, "Cannot write old practice save")
	var practice := Save.read_boss_history(scratch)
	check(practice.words == ["legacy opening"] and practice.completed.is_empty(), "Legacy practice save lost")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(scratch))


func _initialize() -> void:
	story_cycles()
	if not failures:
		retry_and_practice()
	if not failures:
		save_roundtrip()
	print("Story routes: 3 campaigns, 45 passages, legacy, defeat, practice and retry, %d failures" % failures)
	quit(1 if failures else 0)
