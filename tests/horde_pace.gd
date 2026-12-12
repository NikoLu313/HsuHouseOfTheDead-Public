extends SceneTree

const Game := preload("res://scripts/level_game.gd")
const TRIALS := 96
const KEY_RATES := [1.1, 1.35, 1.6, 1.9, 2.25, 2.7]


func _initialize() -> void:
	call_deferred("run")


func run() -> void:
	print("Horde simulation, 96 decks per speed. Each pair is clears/96 and mean HP lost.")
	print("Stage | ", KEY_RATES, " physical keys/s, plus reading time")
	for stage in Game.Campaign.FINAL_STAGE:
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
	game.advance(2.5)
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
