extends SceneTree

const Game := preload("res://scripts/level_game.gd")
const TRIALS := 8
const PRACTICE_KEYS := "abcdefghijklmnoprstuvwxyz "
var failures := 0


func _initialize() -> void:
	call_deferred("run")


func run() -> void:
	var expected := {}
	for key in PRACTICE_KEYS:
		expected[key] = true
		if key not in Game.HSU.values():
			push_error("Missing Hsu mapping for key: " + key)
			failures += 1
	var bank_totals := {}
	# 印刷所一般模式直接進終戰，屍潮則由單景完成其他大關三景合計的 72 字。
	for world in Game.Campaign.WORLDS.size():
		for mode in ["campaign", "horde"]:
			if mode == "campaign" and world == Game.STAGES[Game.Campaign.FINAL_STAGE].world:
				continue
			var worst := expected.size()
			for trial in TRIALS:
				seed(4600 + trial)
				var seen := {}
				var game := Game.new()
				for stage in Game.STAGES.size():
					if Game.STAGES[stage].world != world:
						continue
					if mode == "horde":
						game.start_horde(stage)
					else:
						game.start(stage)
					var goal := 10 if mode == "campaign" else (72 if stage == Game.Campaign.FINAL_STAGE else 24)
					var defeated := 0
					for tick in 1500:
						if defeated == goal:
							break
						game.advance(0.15)
						var card := game.suggested_target()
						if card.is_empty():
							continue
						var before := game.kills
						for key in game.keys():
							if not game.press(key):
								failures += 1
								break
							seen[key] = seen.get(key, 0) + 1
						defeated += game.kills - before
					if defeated != goal:
						failures += 1
				worst = mini(worst, seen.size())
				var missing := expected.keys().filter(func(k): return not seen.has(k))
				if not missing.is_empty():
					push_error("Act %d %s seed %d missing %s" % [world + 1, mode, trial, missing])
					failures += 1
				for key in seen:
					bank_totals[key] = bank_totals.get(key, 0) + seen[key]
			print("Act %d %s: minimum %d/%d physical keys across %d runs" % [world + 1, mode, worst, expected.size(), TRIALS])
	var counts := PackedStringArray()
	for key in PRACTICE_KEYS:
		counts.append("%s=%d" % ["Space" if key == " " else key.to_upper(), bank_totals.get(key, 0)])
	print("Completed input: ", " ".join(counts))
	quit(1 if failures else 0)
