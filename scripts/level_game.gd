extends RefCounted

signal changed()
signal struck(id: int, eliminated: bool)
signal hurt()
signal wrong()
signal reinforcement_arrived(side: int)
signal checkpoint_reached(point: Dictionary)
signal boss_words_shown(id: String, words: Array)

# 許氏鍵位同《許氏鍵感》。一聲用空白，其他聲調鍵列在拼音鍵之後。
const HSU := {
	"ㄅ": "b", "ㄆ": "p", "ㄇ": "m", "ㄈ": "f", "ㄉ": "d", "ㄊ": "t", "ㄋ": "n", "ㄌ": "l",
	"ㄍ": "g", "ㄎ": "k", "ㄏ": "h", "ㄐ": "j", "ㄑ": "v", "ㄒ": "c", "ㄓ": "j", "ㄔ": "v",
	"ㄕ": "c", "ㄖ": "r", "ㄗ": "z", "ㄘ": "a", "ㄙ": "s", "ㄧ": "e", "ㄨ": "x", "ㄩ": "u",
	"ㄚ": "y", "ㄛ": "h", "ㄜ": "g", "ㄝ": "e", "ㄞ": "i", "ㄟ": "a", "ㄠ": "w", "ㄡ": "o",
	"ㄢ": "m", "ㄣ": "n", "ㄤ": "k", "ㄥ": "l", "ㄦ": "l",
	"ˊ": "d", "ˇ": "f", "ˋ": "j", "˙": "s", "一聲": " "
}

const Lexicon := preload("res://scripts/station_lexicon.gd")
const Campaign := preload("res://scripts/campaign.gd")
const CampaignLexicon := preload("res://scripts/campaign_lexicon.gd")
const EndlessHorde := preload("res://scripts/endless_horde.gd")
const HordeRecorder := preload("res://scripts/horde_recorder.gd")
const ReadingRules := preload("res://scripts/reading_rules.gd")
const STAGES := Campaign.STAGES
const PLATFORM_STAGE := 0
const SIGNAL_STAGE := 1
const MIDNIGHT_STAGE := 2
const CLOCK_BONUS := 1.5
const ARRIVAL_TIME := 1.05
const WALK_IN_TIME := 0.62
const KNOCKBACK_SECONDS := 0.10 / 0.046 # 1-1 打完一字所爭取的時間。
const ATTACK_HANDOFF_SECONDS := 1.6
const FRONT_SLOTS := EndlessHorde.FRONT_SLOTS
const WAVE_SIZE := 10
const GROUP_STEP := 0.36

const BOSS_MAX_HP := 4
const BOSS_INTRO_TIME := 1.55
const BOSS_HURT_TIME := 0.72
const BOSS_BITE_TIME := 0.90

var state := "ready"
var stage_index := PLATFORM_STAGE
var approach_seconds: float:
	get: return STAGES[stage_index].get("approach_seconds", 0.0)
var entrance: String:
	get: return STAGES[stage_index].get("entrance", "")
var stop_index: int:
	get: return STAGES[stage_index].stop
var stage_kills := 0
var travel_progress := 0.0
var hp := 3
var kills := 0
var score := 0
var enemies: Array = []
var target_id := -1
var typed: Array = []
var paused_from := ""
var next_id := 1

var boss_challenge_only := false
var loop_boss := false
var passage: Array = []
var signal_chief: bool:
	get: return stage_index == SIGNAL_STAGE
var midnight_master: bool:
	get: return stage_index == MIDNIGHT_STAGE
var boss_phase := ""
var boss_hp := BOSS_MAX_HP
var boss_target: Dictionary = {}
var boss_form := 0
var boss_cards: Array[Dictionary] = []
var second_card_delay := 0.0

var final_encounter: bool:
	get: return stage_index == Campaign.FINAL_STAGE
var boss_id: String:
	get: return Campaign.FINAL_FORMS[boss_form] if final_encounter else STAGES[stage_index].boss_id
var split_order: bool:
	get: return boss_id in ["signal_chief", "countess", "tide_diva"]
var boss_time_left := 0.0
var boss_time_limit := 0.0
var boss_phase_left := 0.0

var remembered_horde_rate := 0.0
var horde: EndlessHorde
var record_horde := false
var recorder: HordeRecorder
var combat_time := 0.0
var spawn_times: Array[float] = []
var _word_deck: Array = []
var _recent_words := {}
var _wave_banks := {}
var _start_keys := {}
var _practice_pools := {}
var _practice: Dictionary
static var _reading_key_sets := {}
var _horde_decks := {}
var _opening_word := ""
var _kinds: Array = []

var boss_word_history := {}
var passage_line := -1


func encounter_name() -> String:
	return STAGES[stage_index].name


func boss_name() -> String:
	return Campaign.BOSSES[boss_id].name


func start(first_stage: int = PLATFORM_STAGE, opening_word: String = "") -> void:
	_reset_round("travel", first_stage)
	if _word_deck.has(opening_word):
		_opening_word = opening_word


func start_horde(stage: int, opening_word: String = "") -> void:
	if stage < 0 or stage >= Campaign.FINAL_STAGE:
		push_error("Invalid horde stage: %d" % stage)
		return
	_reset_round("horde", stage)
	if horde.bank.has(opening_word):
		_opening_word = opening_word


func start_boss_challenge(stage: int = PLATFORM_STAGE, form: int = 0, repeat: bool = false) -> void:
	_reset_round("boss", stage, {}, form, repeat)


func return_to_title() -> void:
	_reset_round("ready", PLATFORM_STAGE)


func restore(point: Dictionary) -> void:
	_reset_round(point.encounter, Campaign.stage_for_id(point.stage), point)


func _reset_round(next_state: String, stage: int, point: Dictionary = {}, challenge_form: int = 0, repeat: bool = false) -> void:
	loop_boss = repeat
	passage = []
	hp = 3
	kills = point.get("kills", 0)
	score = point.get("score", 0)
	paused_from = ""
	boss_challenge_only = next_state == "boss" and point.is_empty()
	_enter_stage(stage, next_state, point.get("form", challenge_form))
	changed.emit()


func _enter_stage(stage: int, next_state: String, form: int = 0) -> void:
	state = next_state
	stage_index = stage
	horde = EndlessHorde.new(STAGES[stage].world, remembered_horde_rate) if next_state == "horde" else null
	recorder = null
	if horde:
		if record_horde:
			recorder = HordeRecorder.new(horde.rate, horde.measured_rate)
			horde.recorder = recorder
		var world: int = STAGES[stage].world
		if _horde_decks.has(world):
			horde.deck = _horde_decks[world]
		else:
			_horde_decks[world] = horde.deck
	stage_kills = WAVE_SIZE if state == "boss" and not boss_challenge_only and not final_encounter else 0
	boss_form = form
	boss_cards.clear()
	second_card_delay = 0.0
	travel_progress = 0.0
	combat_time = 0.0
	next_id = 1
	enemies.clear()
	target_id = -1
	typed.clear()
	boss_target = {}
	boss_hp = BOSS_MAX_HP
	boss_phase = ""
	boss_phase_left = 0.0
	boss_time_left = 0.0
	boss_time_limit = 0.0
	_opening_word = ""
	spawn_times.clear()
	if state in ["horde", "travel"] and not final_encounter:
		var pool_id: int = -1 - int(STAGES[stage].world) if horde else int(STAGES[stage].world)
		if not _practice_pools.has(pool_id):
			_practice_pools[pool_id] = {"count": 0, "last_shown": {}, "last_pressed": {}, "last_word": {}}
		_practice = _practice_pools[pool_id]
	if state == "travel" and not final_encounter:
		var place: Dictionary = STAGES[stage]
		var group_size: int = place.group_size
		for i in WAVE_SIZE:
			var group := floori(float(i) / group_size)
			spawn_times.append(group * place.group_interval + (i % group_size) * GROUP_STEP)
		_word_deck = _wave_bank().keys()
		_word_deck.shuffle()
		if not _recent_words.has(stage):
			_recent_words[stage] = []
		for word in _recent_words[stage]:
			_word_deck.erase(word)
			_word_deck.append(word)
		_kinds = STAGES[stage].kinds.duplicate()
		_kinds.shuffle()
	elif state == "horde":
		state = "combat"
		travel_progress = 1.0
		_spawn_enemy()
	elif state == "boss":
		travel_progress = 1.0
		_start_boss()
	if state == "travel":
		_checkpoint()


func _wave_bank() -> Dictionary:
	if not _wave_banks.has(stage_index):
		var place: Dictionary = STAGES[stage_index]
		var base: Dictionary = Lexicon.STATION_WORDS[stop_index] if stage_index < 3 else CampaignLexicon.WAVES[place.id]
		var bank := base.duplicate()
		bank.merge(EndlessHorde.WorldLexicon.WORDS[place.world])
		for word: String in bank:
			bank[word] = ReadingRules.resolve(word, bank[word])
		_wave_banks[stage_index] = bank
	return _wave_banks[stage_index]


func _checkpoint() -> void:
	if not boss_challenge_only:
		checkpoint_reached.emit({"version": 1, "stage": STAGES[stage_index].id, "encounter": state,
			"form": boss_form, "score": score, "kills": kills})


func _spawn_enemy() -> void:
	var index := next_id - 1
	var kind: String = horde.kind(next_id) if horde else _kinds[index % _kinds.size()]
	var enemy := {"id": next_id, "kind": kind,
		"side": -1 if index % 2 == 0 else 1, "entry_time": combat_time,
		"slot": -1, "progress": 0.0, "char_index": 0}
	if horde:
		enemy.berth = horde.rear_berth(enemies, enemy.side, next_id)
		var first_reinforcement := horde.burst_left == EndlessHorde.BURST_SIZE
		horde.spawned(next_id, combat_time, enemies.size() + 1)
		if first_reinforcement:
			reinforcement_arrived.emit(enemy.side)
	if STAGES[stage_index].has("plaza_marks"):
		var marks: Array = STAGES[stage_index].plaza_marks
		var berth: int = enemy.berth if horde else floori(index / 2.0)
		var row := floori(float(berth) / marks.size())
		var mark: Vector2 = marks[berth % marks.size()]
		# 補位與爆潮共用這個落腳點。相鄰排橫向交錯，始終留在岸燈前。
		var tier := floori(row / 2.0)
		mark.x += 0.036 * (row % 2) + 0.014 * tier
		if (row % 2 == 1) != (enemy.side > 0):
			mark.y = 0.092 - mark.y
		mark.y += 0.009 * tier
		if enemy.side > 0:
			mark.x = 1.0 - mark.x
		enemy.plaza_mark = mark
	enemies.append(enemy)
	next_id += 1


func _fill_front() -> bool:
	var free := range(FRONT_SLOTS)
	var used_keys := {}
	for enemy in enemies:
		if enemy.slot >= 0:
			free.erase(enemy.slot)
			for key in enemy.first_keys:
				used_keys[key] = true
			for key in _initials(enemy.readings[enemy.char_index]):
				used_keys[key] = true
	var promoted := false
	for enemy in enemies:
		if free.is_empty():
			break
		if enemy.slot >= 0 or combat_time + 0.00001 < enemy.entry_time + WALK_IN_TIME:
			continue
		var landing := -1.0
		if horde:
			landing = horde.choose_landing(enemy, STAGES[stage_index].landings, enemies, combat_time)
			if landing < 0.0:
				continue
		var word := _next_wave_word(used_keys, enemy.id)
		if word.is_empty():
			continue
		var bank := horde.bank if horde else _wave_bank()
		var readings := Array(String(bank[word]).split(" "))
		var starts := _initials(readings[0])
		enemy.slot = free.pop_front() if enemy.side < 0 else free.pop_back()
		if horde:
			enemy.revealed_at = combat_time
			enemy.route_from = horde.waiting_x(enemy, combat_time)
			enemy.route_to = landing
		enemy.word = word
		enemy.readings = readings
		enemy.first_keys = starts
		enemy.first_key = starts[0]
		for key in starts:
			used_keys[key] = true
		_practice.count += 1
		_practice.last_word[word] = _practice.count
		for key in _practice_keys(bank[word]):
			_practice.last_shown[key] = _practice.count
		if horde:
			horde.deck.erase(word)
			horde.deck.append(word)
			enemy.key_count = keys_for_enemy(enemy).size()
			enemy.seconds_left = horde.arrival_budget(enemy, enemies)
		else:
			_word_deck.erase(word)
			_recent_words[stage_index].erase(word)
			_recent_words[stage_index].append(word)
		promoted = true
	if promoted and horde:
		horde.reserve_time(enemies, target_id, typed.size())
	return promoted


func _practice_keys(reading: String) -> Array:
	if not _reading_key_sets.has(reading):
		var distinct := {}
		for syllable in reading.split(" "):
			# 預設讀法是畫面實際提示的鍵序；保留原有異讀輸入。
			for key in _keys_for_reading(syllable.get_slice("/", 0)):
				distinct[key] = true
		_reading_key_sets[reading] = distinct.keys()
	return _reading_key_sets[reading]


func _coverage_score(reading: String) -> float:
	var age_sum := 0
	var oldest := 0
	var keys_used := _practice_keys(reading)
	for key in keys_used:
		# 有亮過卻沒打到的鍵也要補；剛出的牌先讓玩家有機會打完。
		var age := int(_practice.count) - int(_practice.last_pressed.get(key, -40))
		if int(_practice.count) - int(_practice.last_shown.get(key, -10)) < FRONT_SLOTS:
			age = mini(age, 2)
		oldest = maxi(oldest, age)
		age_sum += age
	return oldest + 0.25 * age_sum / keys_used.size()


func _initials(reading: String) -> Array[String]:
	# 許氏的不同注音可能共鍵。先轉實體鍵再去重，也能處理輕聲在前的注音。
	if not _start_keys.has(reading):
		var starts: Array[String] = []
		for option in reading.get_slice(" ", 0).split("/"):
			var key: String = _keys_for_reading(option)[0]
			if key not in starts:
				starts.append(key)
		_start_keys[reading] = starts
	return _start_keys[reading]


func _next_wave_word(used_keys: Dictionary, id: int) -> String:
	if id == 1 and not _opening_word.is_empty():
		return _opening_word
	var bank := horde.bank if horde else _wave_bank()
	var deck := horde.deck if horde else _word_deck
	var long_count: int = STAGES[stage_index].long_words
	var want_long := (id * long_count) % WAVE_SIZE < long_count
	var practice_turn := int(_practice.count) >= 2 and int(_practice.count) % 2 == 0
	var best := ""
	var best_score := -INF
	var repeat_window := bank.size() - 1 if horde else floori(bank.size() * 0.65)
	var fallback := ""
	for word: String in deck:
		var reserved := false
		for key in _initials(bank[word]):
			if used_keys.has(key):
				reserved = true
				break
		if reserved:
			continue
		if not horde and (word.length() > 2) != want_long:
			if fallback.is_empty():
				fallback = word
			continue
		if not practice_turn:
			return word
		var score_for_word := _coverage_score(bank[word])
		# 優先用新題補鍵，避免一直靠同一個罕見字湊覆蓋。
		if int(_practice.count) - int(_practice.last_word.get(word, -100000)) < repeat_window:
			score_for_word = -1.0
		if score_for_word > best_score:
			best = word
			best_score = score_for_word
	return fallback if best.is_empty() else best


func _next_spawn_time() -> float:
	if horde:
		var limit := horde.QUEUE_LIMIT if horde.burst_left > 0 else horde.NORMAL_LIMIT
		return horde.next_spawn if enemies.size() < limit else INF
	return spawn_times[next_id - 1] if next_id <= WAVE_SIZE else INF


func seconds_left(enemy: Dictionary) -> float:
	return float(enemy.seconds_left) if horde else (1.0 - float(enemy.progress)) * approach_seconds


func advance(delta: float) -> void:
	if delta <= 0.0:
		return
	if state == "boss":
		_advance_boss(delta)
		return
	if state == "travel":
		var duration := ARRIVAL_TIME if stage_index == PLATFORM_STAGE else 1.8
		var remaining := (1.0 - travel_progress) * duration
		if delta < remaining:
			travel_progress += delta / duration
			return
		delta -= remaining
		travel_progress = 1.0
		if final_encounter:
			_start_boss()
			changed.emit()
			return
		state = "combat"
		_spawn_enemy()
		changed.emit()

	while state == "combat" and delta > 0.0:
		var step := delta
		var spawn_at := _next_spawn_time()
		step = minf(step, maxf(0, spawn_at - combat_time))
		for enemy in enemies:
			var until_ready: float = enemy.entry_time + WALK_IN_TIME - combat_time
			if enemy.slot < 0 and until_ready > 0.00001:
				step = minf(step, until_ready)
		var front := nearest_enemy()
		if not front.is_empty():
			step = minf(step, maxf(0, seconds_left(front)))
			if horde:
				horde.active_seconds += step
		combat_time += step
		if horde:
			horde.clock = combat_time
		if recorder:
			recorder.advance(combat_time, step, not front.is_empty())
		delta -= step
		for enemy in enemies:
			if enemy.slot >= 0:
				# 同時到達前排的怪物依次出手。接替者必須留出看清撲擊的時間。
				if horde:
					var remaining: float = enemy.seconds_left
					enemy.seconds_left = maxf(0.0, remaining - step)
					enemy.progress = lerpf(enemy.progress, 1.0, minf(1.0, step / maxf(remaining, 0.000001)))
				else:
					var limit := 1.0 if is_same(enemy, front) else 1.0 - ATTACK_HANDOFF_SECONDS / approach_seconds
					enemy.progress = minf(limit, enemy.progress + step / approach_seconds)
		var spawned := combat_time + 0.00001 >= spawn_at
		if spawned:
			_spawn_enemy()
		if _fill_front() or spawned:
			changed.emit()
		if front.is_empty() or (float(front.seconds_left) > 0.00001 if horde else front.progress < 0.99999):
			continue

		hp -= 1
		var rate_before_hit := horde.rate if horde else 0.0
		if horde:
			horde.break_streak("hit")
		if hp == 0:
			state = "defeat"
			target_id = -1
			typed.clear()
		else:
			for other in enemies:
				if other.slot < 0:
					continue
				var pushed := 0.24 if other.id == front.id else maxf(0.0, other.progress - 0.12)
				if horde:
					# Recoil in depth. Keep the current horizontal position and the
					# reserved destination when starting the next approach segment.
					other.route_from = (horde.route_x(other) - pushed * other.route_to) / (1.0 - pushed)
				other.progress = pushed
			if horde:
				horde.take_hit(combat_time)
				for enemy in enemies:
					if enemy.slot >= 0:
						enemy.seconds_left = (1.0 - float(enemy.progress)) * horde.travel_seconds(Campaign.WALKING_BOSSES.has(enemy.kind))
				horde.reserve_time(enemies, target_id, typed.size(), "hit")
		if recorder:
			recorder.hit(rate_before_hit, horde.rate)
		hurt.emit()
		changed.emit()


func intro_duration() -> float:
	return 2.65 if final_encounter else BOSS_INTRO_TIME


func _start_boss() -> void:
	state = "boss"
	boss_phase = "intro"
	boss_phase_left = intro_duration()
	boss_time_left = 0.0
	boss_hp = BOSS_MAX_HP
	boss_target = {}
	boss_cards.clear()
	passage = []
	passage_line = -1
	typed.clear()
	target_id = -1
	_checkpoint()


func _card(word: String, reading_text: String) -> Dictionary:
	return {"id": 0, "word": word, "readings": Array(reading_text.split(" ")), "char_index": 0}


func _draw_passage() -> Array:
	var articles: Array = CampaignLexicon.PASSAGES[boss_id]
	var openings := articles.map(func(article: Array): return article[0][0])
	var seen: Array = []
	# v0.5.1 stored all lines shown in one fight. Its opening also identifies that article.
	for entry in boss_word_history.get(boss_id, []):
		if entry in openings and entry not in seen:
			seen.append(entry)
	var choices := articles.filter(func(article: Array): return article[0][0] not in seen)
	if choices.is_empty():
		var last: String = seen.back()
		choices = articles.filter(func(article: Array): return article[0][0] != last)
		seen.clear()
	var article: Array = choices.pick_random()
	seen.append(article[0][0])
	boss_word_history[boss_id] = seen
	boss_words_shown.emit(boss_id, seen)
	return article


func _next_boss_word() -> void:
	if passage.is_empty():
		passage = _draw_passage()
	var line_index := BOSS_MAX_HP - boss_hp
	if passage_line != line_index:
		passage_line = line_index
		var line: Array = passage[line_index]
		var sentence: String = line[0]
		# 先解析整句的詞義，四臂雙卡的分界不應改變讀音。
		var syllables := ReadingRules.resolve(sentence, line[1]).split(" ")
		var split: int = line[2] if boss_id == "four_arm" else sentence.length()
		boss_target = _card(sentence.left(split), " ".join(syllables.slice(0, split)))
		boss_cards.assign([boss_target])
		second_card_delay = 0.0
		if split < sentence.length():
			boss_cards.append(_card(sentence.substr(split), " ".join(syllables.slice(split))))
			second_card_delay = 0.7
	var key_count := 0
	for card in boss_cards:
		for syllable in card.readings.slice(card.char_index):
			var longest := 0
			for option in syllable.split("/"):
				longest = maxi(longest, _keys_for_reading(option).size())
			key_count += longest
	# Keep the final forms at the last chapter's pace. Both arms share one reading allowance.
	var difficulty := float(mini(stage_index, Campaign.FINAL_STAGE - 1)) / (Campaign.FINAL_STAGE - 1)
	boss_time_limit = 4.0 + lerpf(1.25, 0.80, difficulty) * key_count
	boss_time_left = boss_time_limit
	boss_phase_left = 0.0
	boss_phase = "word"
	target_id = boss_target.id if boss_target.char_index > 0 else -1
	typed.clear()


func _advance_boss(delta: float) -> void:
	if boss_phase == "word":
		boss_time_left = maxf(0.0, boss_time_left - delta)
		if boss_time_left > 0.0:
			if second_card_delay > 0.0:
				second_card_delay = maxf(0.0, second_card_delay - delta)
				if second_card_delay == 0.0:
					changed.emit()
			return
		hp -= 1
		target_id = -1
		typed.clear()
		boss_phase = "bite"
		boss_phase_left = BOSS_BITE_TIME
		hurt.emit()
	else:
		boss_phase_left = maxf(0.0, boss_phase_left - delta)
		if boss_phase_left > 0.0:
			return
		if boss_hp == 0:
			if final_encounter and not loop_boss and boss_form < Campaign.FINAL_FORMS.size() - 1:
				boss_form += 1
				_start_boss()
				changed.emit()
				return
			kills += 1
			score += 100
			if loop_boss:
				_start_boss()
			elif boss_challenge_only or stage_index == STAGES.size() - 1:
				state = "victory"
				boss_phase = ""
			else:
				_enter_stage(stage_index + 1, "travel")
		elif hp == 0:
			state = "defeat"
			boss_phase = ""
		else:
			_next_boss_word()
	changed.emit()


func nearest_enemy(first_key: String = "") -> Dictionary:
	var nearest: Dictionary = {}
	for enemy in enemies:
		if enemy.slot < 0 or (not first_key.is_empty() and first_key not in enemy.first_keys):
			continue
		if nearest.is_empty() or seconds_left(enemy) < seconds_left(nearest):
			nearest = enemy
	return nearest


func target() -> Dictionary:
	if target_id == 0 and boss_phase == "word":
		return boss_target
	for enemy in enemies:
		if enemy.id == target_id:
			return enemy
	return {}


func suggested_target() -> Dictionary:
	var current := paused_from if state == "paused" else state
	if current == "boss" and boss_phase == "word":
		return boss_target
	if current == "combat":
		return target() if target_id != -1 else nearest_enemy()
	return {}


func reading() -> String:
	return "／".join(_matching_readings(suggested_target(), typed))


func keys() -> Array:
	var options := _matching_readings(suggested_target(), typed)
	return [] if options.is_empty() else _keys_for_reading(options[0])


func keys_for_enemy(enemy: Dictionary) -> Array:
	var char_index := int(enemy.get("char_index", 0))
	if enemy.is_empty() or char_index >= enemy.readings.size():
		return []
	return _keys_for_reading(enemy.readings[char_index].get_slice("/", 0))


func initial_hint(enemy: Dictionary) -> String:
	if enemy.is_empty() or enemy.char_index >= enemy.readings.size():
		return ""
	return "/".join(_initials(enemy.readings[enemy.char_index])).to_upper()


func _matching_readings(enemy: Dictionary, prefix: Array) -> PackedStringArray:
	if enemy.is_empty() or enemy.char_index >= enemy.readings.size():
		return []
	var options: PackedStringArray = enemy.readings[enemy.char_index].split("/")
	if prefix.is_empty():
		return options
	var matches := PackedStringArray()
	for option in options:
		if _keys_for_reading(option).slice(0, prefix.size()) == prefix:
			matches.append(option)
	return matches


func _keys_for_reading(syllable: String) -> Array:
	var result := []
	var tone: String = HSU["一聲"]
	for symbol in syllable:
		if symbol in ["ˊ", "ˇ", "ˋ", "˙"]:
			tone = HSU[symbol]
		else:
			result.append(HSU[symbol])
	result.append(tone)
	return result


func press(key: String) -> bool:
	if key.length() != 1 or not (state == "combat" or (state == "boss" and boss_phase == "word")):
		return false
	key = key.to_lower()
	var enemy := target()
	if state == "boss":
		if boss_cards.size() == 2 and second_card_delay == 0.0 and target_id == -1:
			for card in boss_cards:
				if card.char_index < card.readings.size() and key in _initials(card.readings[card.char_index]):
					boss_target = card
					break
		enemy = boss_target
	elif enemy.is_empty():
		enemy = nearest_enemy(key)
	var options := _matching_readings(enemy, typed + [key])
	if horde:
		horde.note_key(not options.is_empty())
	if options.is_empty():
		if recorder:
			recorder.wrong_key(target_id == -1, nearest_enemy().is_empty())
		if horde:
			horde.break_streak()
		wrong.emit()
		return false
	var newly_locked := target_id == -1
	target_id = enemy.id
	typed.append(key)
	if state == "combat":
		_practice.last_pressed[key] = _practice.count
	var syllable_done := typed.size() == _keys_for_reading(options[0]).size()
	# 取最後一鍵生效前的最短倒數，戰報開關不影響調速。
	var urgent := nearest_enemy() if horde else {}
	var slack: float = urgent.seconds_left if horde else 0.0
	if recorder:
		recorder.correct_key(newly_locked, enemy.id == urgent.id, horde.active_seconds)
	if horde and not syllable_done:
		var slowed := horde.slowed_during_word(typed.size())
		if slowed or newly_locked:
			horde.reserve_time(enemies, target_id, typed.size(), "slow" if slowed else "lock")
	if syllable_done:
		if horde:
			horde.finished(typed.size(), combat_time, slack)
			remembered_horde_rate = horde.measured_rate
		typed.clear()
		enemy.char_index += 1
		score += 100
		var completed: bool = enemy.char_index == enemy.word.length()
		if state == "boss":
			if midnight_master and enemy.char_index == 1:
				boss_time_left = minf(boss_time_limit, boss_time_left + CLOCK_BONUS)
			elif boss_id == "anchor_captain" and enemy.char_index == 1:
				boss_time_left = minf(boss_time_limit + 2.0, boss_time_left + 2.0)
			if completed:
				_complete_boss_card()
		else:
			_strike_regular(enemy, completed)
	changed.emit()
	return true


func _complete_boss_card() -> void:
	target_id = -1
	for card in boss_cards:
		if card.char_index < card.word.length():
			boss_target = card
			second_card_delay = 0.0
			return
	boss_hp -= 1
	boss_phase = "hurt"
	boss_phase_left = BOSS_HURT_TIME
	if boss_id == "final_press" and boss_hp == 0:
		boss_phase_left = 1.8


func _strike_regular(enemy: Dictionary, eliminated: bool) -> void:
	if not eliminated:
		enemy.progress = maxf(0.0, enemy.progress - KNOCKBACK_SECONDS / approach_seconds)
		struck.emit(enemy.id, false)
		return
	enemies.erase(enemy)
	stage_kills += 1
	target_id = -1
	kills += 1
	score += 100
	# 場地仍在交戰時通知最後一名敵人的退場，接著才切頭目畫面。
	struck.emit(enemy.id, true)
	if horde:
		if enemies.size() < horde.OPENING_CROWD:
			horde.next_spawn = minf(horde.next_spawn, combat_time + 0.35)
		if not _fill_front():
			horde.reserve_time(enemies, target_id, 0)
	elif next_id > WAVE_SIZE and enemies.is_empty():
		_start_boss()
	else:
		_fill_front()

func backspace() -> bool:
	if typed.is_empty() or not (state == "combat" or (state == "boss" and boss_phase == "word")):
		return false
	if recorder:
		recorder.backspace()
	if horde:
		horde.break_streak("backspace")
	typed.pop_back()
	changed.emit()
	return true


func pause() -> void:
	if state in ["travel", "combat", "boss"]:
		paused_from = state
		state = "paused"
		changed.emit()


func resume() -> void:
	if state == "paused":
		state = paused_from
		paused_from = ""
		changed.emit()
