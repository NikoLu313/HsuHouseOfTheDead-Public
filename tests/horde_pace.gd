extends SceneTree

const Game := preload("res://scripts/level_game.gd")
const TRIALS := 96
const KEY_RATES := [1.1, 1.35, 1.6, 1.9, 2.25, 2.7]
const PAPER_INTERVALS := {"paper-ferry": 3.2, "paper-alley": 2.8, "paper-shrine": 2.5}


func _initialize() -> void:
	call_deferred("run")


func check_paper_waves(stage: int) -> String:
	var place: Dictionary = Game.STAGES[stage]
	var interval: float = PAPER_INTERVALS[place.id]
	var game := Game.new()
	var previous_pair := []
	seed(317 + stage)
	for trial in 6:
		# 同一局遊戲連玩，等最後一隻抵達再清場，核對每隻的出場時間與方向。
		var label := "%s replay %d: " % [place.code, trial + 1]
		game.start(stage)
		game.advance(game.travel_duration + 0.70)
		game.advance(2 * interval + 0.36 + Game.WALK_IN_TIME - game.combat_time + 0.01)
		if game.enemies.size() != 10 or place.kinds.size() != 4:
			return label + "Expected ten enemies of four kinds"
		var opening := {}
		for i in game.enemies.size():
			var enemy: Dictionary = game.enemies[i]
			var expected_time: float = floori(i / 4.0) * interval + (i % 4) * 0.36
			if not is_equal_approx(enemy.entry_time, expected_time) or enemy.side != (-1 if i % 2 == 0 else 1):
				return label + "Wrong arrival time or side at #%d" % enemy.id
			if enemy.kind not in place.kinds or (i > 0 and enemy.kind == game.enemies[i - 1].kind):
				return label + "Wrong or consecutive kind at #%d" % enemy.id
			if i < 4:
				opening[enemy.kind] = enemy.side
			elif i < 8:
				if enemy.kind != game.enemies[(i + 1) % 4].kind or opening[enemy.kind] == enemy.side:
					return label + "Second group did not switch sides at #%d" % enemy.id
			elif enemy.kind in previous_pair:
				return label + "Repeated previous closing pair member " + enemy.kind
		if opening.size() != 4:
			return label + "Incomplete opening roster"
		previous_pair = [game.enemies[8].kind, game.enemies[9].kind]
		for remaining in range(10, 0, -1):
			var keys := {}
			var visible := 0
			for enemy in game.enemies:
				if enemy.slot < 0:
					continue
				visible += 1
				for key in enemy.first_keys:
					if keys.has(key) or game.nearest_enemy(key).get("id") != enemy.id:
						return label + "Conflicting first key " + key
					keys[key] = true
			var target := game.suggested_target()
			if target.is_empty() or visible != mini(4, remaining):
				return label + "Wrong front row with %d remaining" % remaining
			for character in target.word.length():
				for key in game.keys():
					if not game.press(key):
						return label + "Input rejected for " + target.word
		if game.state != "boss" or game.stage_kills != 10 or game.hp != 3:
			return label + "Did not reach the boss at full health"
	print(place.code, " | six replays: 4+4+2, swapped flanks, alternating pairs and unique opening keys")
	return ""


func run() -> void:
	print("Horde simulation, 96 decks per speed. Each pair is clears/96 and mean HP lost.")
	print("Stage | ", KEY_RATES, " physical keys/s, plus reading time")
	for stage in Game.Campaign.FINAL_STAGE:
		if Game.STAGES[stage].id in PAPER_INTERVALS:
			var error := check_paper_waves(stage)
			if not error.is_empty():
				push_error(error)
				quit(1)
				return
		var results := PackedStringArray()
		for rate: float in KEY_RATES:
			var clears := 0
			var damage := 0
			for trial in TRIALS:
				var hp := play_wave(stage, rate, trial)
				if hp < 0:
					push_error("Wave or key input stalled at %s, seed %d" % [Game.STAGES[stage].code, 2400 + trial])
					quit(1)
					return
				if hp > 0:
					clears += 1
				damage += 3 - hp
			results.append("%d/%d %.2f" % [clears, TRIALS, float(damage) / TRIALS])
		print(Game.STAGES[stage].code, " | ", " | ".join(results))
	quit(0)


func play_wave(stage: int, rate: float, trial: int) -> int:
	seed(2400 + trial)
	# 詞牌與打字節奏各用一組亂數，同一題序可比較不同鍵速。
	var timing := RandomNumberGenerator.new()
	timing.seed = 7800 + trial
	var game := Game.new()
	game.start(stage)
	# 保留 v0.7.3 首次取牌的戰鬥秒數，換景長短不能改變模擬起點。
	game.advance(game.travel_duration + (1.45 if stage == Game.PLATFORM_STAGE else 0.70))
	for step in 360:
		if game.state == "boss" or game.state == "defeat":
			return game.hp
		if game.suggested_target().is_empty():
			game.advance(0.10)
			continue
		var delay := timing.randf_range(0.88, 1.12) / rate
		if game.target_id == -1:
			delay += timing.randf_range(0.23, 0.41)
		elif game.typed.is_empty():
			delay += timing.randf_range(0.08, 0.16)
		game.advance(delay)
		if game.state == "combat":
			var keys := game.keys()
			if not keys.is_empty() and not game.press(keys[game.typed.size()]):
				return -1
	return -1
