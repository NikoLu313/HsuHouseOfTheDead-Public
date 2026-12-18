extends RefCounted

signal changed()
signal struck(id: int, eliminated: bool)
signal hurt()
signal horde_healed()
signal wrong()
signal reinforcement_arrived(side: int)
signal checkpoint_reached(point: Dictionary)
signal passage_history_changed(id: String)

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
const TypingPace := preload("res://scripts/typing_pace.gd")
const HordeRecorder := preload("res://scripts/horde_recorder.gd")
const CampaignRecorder := preload("res://scripts/campaign_recorder.gd")
const ReadingRules := preload("res://scripts/reading_rules.gd")
const STAGES := Campaign.STAGES
const PLATFORM_STAGE := 0
const SIGNAL_STAGE := 1
const MIDNIGHT_STAGE := 2
const CLOCK_BONUS := 1.5
const ARRIVAL_TIME := 1.05
const ACT_ENTRANCE_TIME := 1.8
const STAGE_FADE_TIME := 0.5
const WALK_IN_TIME := 0.62
const KNOCKBACK_SECONDS := 0.10 / 0.046 # 1-1 打完一字所爭取的時間。
const INTERRUPT_RESERVE := 3.4 # 已鎖定同一隻，不把每個字當成重新選敵。
const ATTACK_HANDOFF_SECONDS := 1.6
const KILL_HANDOFF_SECONDS := 2.5
const LOCK_IDLE_SECONDS := 2.8
const LOCK_RAMP_SECONDS := 8.0
const LOCK_MAX_SPEED := 1.5
const LOCK_ACCELERATION := (LOCK_MAX_SPEED - 1.0) / LOCK_RAMP_SECONDS
const MAX_FOUR_PLUS := 2
const FRONT_SLOTS := EndlessHorde.FRONT_SLOTS
const WAVE_SIZE := 10
const GROUP_STEP := 0.36

const BOSS_MAX_HP := 4
# PASSAGES 前六篇沿用固定編號，後三篇依故事線命名。存檔另加首領 ID，改首句仍能辨認。
const PASSAGE_IDS := ["classic1", "classic2", "classic3", "classic4", "classic5", "classic6"] + CampaignLexicon.STORY_ROUTES
const BOSS_INTRO_TIME := 1.55
const BOSS_HURT_TIME := 0.72
const BOSS_BITE_TIME := 0.90
# 既有 1-1 到 3-3 的倒數曲線在海底燈塔到達下限，不隨後續章節延長。
const BOSS_PACE_CAP := 8
const BOSS_PRESSURE := [0.65, 0.68, 0.71, 0.72, 0.74, 0.77, 0.77, 0.80, 0.83, 0.83, 0.86, 0.89]
const FINAL_PRESSURE := [0.85, 0.90, 0.95]

var state := "ready"
var stage_index := PLATFORM_STAGE
var _walk_factor := 1.0
var approach_seconds: float:
	get: return float(STAGES[stage_index].get("approach_seconds", 0.0)) * _walk_factor
var entrance: String:
	get: return STAGES[stage_index].get("entrance", "")
var travel_duration: float:
	get:
		if entrance.is_empty():
			return STAGE_FADE_TIME
		return ARRIVAL_TIME if stage_index == PLATFORM_STAGE else ACT_ENTRANCE_TIME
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
	get: return stage_index == Campaign.FINAL_STAGE and horde == null
var boss_id: String:
	get: return Campaign.FINAL_FORMS[boss_form] if final_encounter else STAGES[stage_index].boss_id
var split_order: bool:
	get: return boss_id in ["signal_chief", "countess", "tide_diva"]
var boss_time_left := 0.0
var boss_time_limit := 0.0
var boss_phase_left := 0.0

var remembered_horde_rate := 0.0
var horde_sample_time := ""
var horde: EndlessHorde
var record_horde := false
var recorder: HordeRecorder
var record_campaign := false
var campaign_recorder: CampaignRecorder
var combat_time := 0.0
var pace := TypingPace.new()
var boss_pace := TypingPace.new()
var remembered_mob_rate := 0.0
var remembered_boss_rate := 0.0
var recovered_hp := false
var group_interval := 0.0
var _last_progress_at := 0.0
var _longest_prefix := 0
var spawn_times: Array[float] = []
var _word_deck: Array = []
var _recent_words := {}
var _wave_banks := {}
var _start_keys := {}
var _practice_pools := {}
var _practice: Dictionary
static var _reading_key_sets := {}
var _horde_decks := {}
# 跨大關共用，與各區自己的牌堆分開。只保留這次執行最近亮過的 120 字。
var _recent_horde := {}
var _opening_word := ""
var _kinds: Array = []
var _last_pair := {}

var story_route := ""
var route_history := []
var story_word_history := {}
var story_completed := {}
var boss_word_history := {}
var boss_completed := {}
var passage_id := ""
var passage_line := -1


func remember_campaign(entries: Array) -> void:
	remembered_mob_rate = TypingPace.recent_rate(entries, false)
	remembered_boss_rate = TypingPace.recent_rate(entries, true)
	# 正篇只提供一般怪樣本，較新的有效屍潮紀錄優先。
	var recent := TypingPace.recent_rate(entries, false, horde_sample_time, EndlessHorde.SAVE_AFTER)
	if recent > 0.0:
		remembered_horde_rate = recent


func encounter_name() -> String:
	return STAGES[stage_index].name


func boss_name() -> String:
	return Campaign.BOSSES[boss_id].name


func start(first_stage: int = PLATFORM_STAGE, opening_word: String = "", practice: bool = false) -> void:
	_reset_round("travel", first_stage, {}, practice)
	if _word_deck.has(opening_word):
		_opening_word = opening_word


func start_horde(stage: int, opening_word: String = "") -> void:
	if stage < 0 or stage >= STAGES.size():
		push_error("Invalid horde stage: %d" % stage)
		return
	_reset_round("horde", stage)
	if horde.bank.has(opening_word):
		_opening_word = opening_word


func start_boss_challenge(stage: int = PLATFORM_STAGE, form: int = 0, repeat: bool = false) -> void:
	_reset_round("challenge", stage, {"form": form}, true, repeat)


func retry_boss_challenge() -> void:
	_reset_round("challenge", stage_index, {"form": boss_form, "passage_id": passage_id}, true, loop_boss)


func return_to_title() -> void:
	_reset_round("ready", PLATFORM_STAGE)


func restore(point: Dictionary, practice: bool = false) -> void:
	_reset_round(point.encounter, Campaign.stage_for_id(point.stage), point, practice)


func _reset_round(next_state: String, stage: int, point: Dictionary = {}, practice: bool = false, repeat: bool = false) -> void:
	pace = TypingPace.new()
	boss_pace = TypingPace.new()
	if next_state in ["travel", "boss"]:
		pace.begin_campaign(remembered_mob_rate)
		boss_pace.begin_campaign(remembered_boss_rate)
	campaign_recorder = null
	loop_boss = repeat
	story_route = ""
	if not practice and next_state in ["travel", "boss"]:
		story_route = _select_route(point, stage)
		if record_campaign:
			# 接關只帶入起點，不把存檔中的累積擊退或分數算進本輪。
			campaign_recorder = CampaignRecorder.new(stage, point.get("form", 0), next_state == "boss")
	hp = EndlessHorde.MAX_HP if next_state == "horde" else 3
	recovered_hp = false
	kills = point.get("kills", 0)
	score = point.get("score", 0)
	paused_from = ""
	boss_challenge_only = next_state == "challenge"
	_enter_stage(stage, "boss" if boss_challenge_only else next_state, point.get("form", 0), point.get("passage_id"))
	changed.emit()


func _enter_stage(stage: int, next_state: String, form: int = 0, saved_passage: Variant = null) -> void:
	state = next_state
	stage_index = stage
	# 只在進場決定步速，逐字調整未出現的組，避免畫面中途跳位。
	_walk_factor = 1.0
	if next_state == "travel" and not final_encounter and pace.ability() > 0.0:
		var base: float = STAGES[stage].approach_seconds
		# 熟手在月臺也會遇到近身壓力，慢速玩家仍保有原本的接手時間。
		var budget := minf(28.0 + 2.5 * stage, minf(33.0, base * 1.65))
		_walk_factor = clampf(budget / pace.ability(), 8.0, base * 1.10) / base
	passage_id = ""
	passage = []
	passage_line = -1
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
	_last_progress_at = 0.0
	_longest_prefix = 0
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
	group_interval = 0.0
	if state in ["horde", "travel"] and not final_encounter:
		var pool_id: int = -1 - int(STAGES[stage].world) if horde else int(STAGES[stage].world)
		if not _practice_pools.has(pool_id):
			_practice_pools[pool_id] = {"count": 0, "last_shown": {}, "last_pressed": {}, "last_word": {}}
		_practice = _practice_pools[pool_id]
	if state == "travel" and not final_encounter:
		var place: Dictionary = STAGES[stage]
		var group_size: int = place.group_size
		group_interval = place.group_interval * pace.spawn_factor()
		for i in WAVE_SIZE:
			var group := floori(float(i) / group_size)
			spawn_times.append(group * group_interval + (i % group_size) * GROUP_STEP)
		_word_deck = _wave_bank().keys()
		_word_deck.shuffle()
		if not _recent_words.has(stage):
			_recent_words[stage] = []
		for word in _recent_words[stage]:
			_word_deck.erase(word)
			_word_deck.append(word)
		_kinds = _wave_cast(place)
	elif state == "horde":
		state = "combat"
		travel_progress = 1.0
		_spawn_enemy()
	elif state == "boss":
		travel_progress = 1.0
		_start_boss(saved_passage)
	if state == "travel":
		_checkpoint()


func _wave_cast(place: Dictionary) -> Array:
	var cast: Array = place.kinds.duplicate()
	cast.shuffle()
	if cast.size() != 4:
		return cast
	# 第二批輪轉一格，讓每一種都走過兩側。尾批優先補上局只出現兩次的怪。
	var pair: Array = []
	for kind in cast:
		if kind not in _last_pair.get(place.id, []):
			pair.append(kind)
	pair.shuffle()
	if pair[0] == cast[0]:
		pair.reverse()
	pair.resize(2)
	_last_pair[place.id] = pair
	return cast + cast.slice(1) + [cast[0]] + pair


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
		var point := {"version": 1, "stage": STAGES[stage_index].id, "encounter": state,
			"form": boss_form, "score": score, "kills": kills, "story_route": story_route}
		if state == "boss":
			point.boss_id = boss_id
			point.passage_id = passage_id
		checkpoint_reached.emit(point)


func _spawn_enemy() -> void:
	var index := next_id - 1
	var kind: String = horde.kind(next_id) if horde else _kinds[index % _kinds.size()]
	var enemy := {"id": next_id, "kind": kind,
		"side": -1 if index % 2 == 0 else 1, "entry_time": combat_time,
		"slot": -1, "progress": 0.0, "char_index": 0}
	if horde:
		enemy.berth = horde.rear_berth(enemies, enemy.side, next_id)
		if enemy.berth >= horde.REAR_X.size():
			var opposite := horde.rear_berth(enemies, -enemy.side, next_id)
			if opposite < horde.REAR_X.size():
				enemy.side = -enemy.side
				enemy.berth = opposite
		var first_reinforcement := horde.burst_left == EndlessHorde.BURST_SIZE
		horde.spawned(next_id, combat_time, enemies.size() + 1)
		if first_reinforcement:
			horde.press_front(enemies)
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


func _fill_front(vacated := -1) -> bool:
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
	var candidates := enemies
	var successor := -1
	if horde and vacated >= 0:
		for waiting in enemies:
			if waiting.slot < 0 and waiting.get("follow_slot", -1) == vacated:
				successor = waiting.id
				candidates = [waiting]
				break
	for enemy in candidates:
		if free.is_empty():
			break
		if enemy.slot >= 0 or combat_time + 0.00001 < enemy.entry_time + WALK_IN_TIME:
			continue
		var landing := -1.0
		if horde:
			if enemy.has("follow_slot") and enemy.id != successor:
				continue
			landing = horde.choose_landing(enemy, STAGES[stage_index].landings, enemies, combat_time)
			if landing < 0.0:
				if enemy.id != successor:
					continue
				landing = enemy.follow_lane
		var word := _next_wave_word(used_keys, enemy.id)
		if word.is_empty():
			continue
		var bank := horde.bank if horde else _wave_bank()
		var readings := Array(String(bank[word]).split(" "))
		var starts := _initials(readings[0])
		if enemy.id == successor:
			enemy.slot = vacated
			free.erase(vacated)
			enemy.erase("follow_slot")
		else:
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
			_recent_horde.erase(word)
			_recent_horde[word] = true
			if _recent_horde.size() > 120:
				_recent_horde.erase(_recent_horde.keys()[0])
			horde.deck.erase(word)
			horde.deck.append(word)
			enemy.key_count = keys_for_enemy(enemy).size()
			enemy.seconds_left = horde.arrival_budget(enemy, enemies)
			if enemy.id == successor:
				enemy.seconds_left *= 1.0 - 0.30 * enemy.follow_progress
		else:
			_word_deck.erase(word)
			_recent_words[stage_index].erase(word)
			_recent_words[stage_index].append(word)
		promoted = true
	if horde:
		horde.assign_followers(enemies, combat_time - WALK_IN_TIME + 0.00001)
		if promoted and successor < 0:
			horde.reserve_time(enemies)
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
	var long_count: int = 0 if horde else STAGES[stage_index].long_words
	var want_long := (id * long_count) % WAVE_SIZE < long_count
	# 三字仍算長詞。限制的是場上整張牌，打剩一字也要等退場才空出名額。
	var four_plus := 0
	if not horde and want_long:
		for enemy in enemies:
			if enemy.slot >= 0 and enemy.word.length() >= 4:
				four_plus += 1
	var practice_turn := int(_practice.count) >= 2 and int(_practice.count) % 2 == 0
	var best := ""
	var best_score := -INF
	var repeat_window := bank.size() - 1 if horde else floori(bank.size() * 0.65)
	var fallback := ""
	var candidates := 0
	for word: String in deck:
		if horde and _recent_horde.has(word):
			continue
		if not horde and word.length() >= 4 and (not want_long or four_plus >= MAX_FOUR_PLUS):
			continue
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
		# 大字庫只評分前段可用牌，避免每次換牌掃完整個通用庫。
		if horde and _practice.count >= 32 and candidates >= 96 and best_score >= 0:
			break
		candidates += 1
		var score_for_word := _coverage_score(bank[word])
		# 優先用新題補鍵，避免一直靠同一個罕見字湊覆蓋。
		if int(_practice.count) - int(_practice.last_word.get(word, -100000)) < repeat_window:
			score_for_word = -1.0
		if score_for_word > best_score:
			best = word
			best_score = score_for_word
	return fallback if best.is_empty() else best


func _retime_groups() -> void:
	if horde or spawn_times.is_empty():
		return
	var place: Dictionary = STAGES[stage_index]
	var interval: float = place.group_interval * pace.spawn_factor()
	if is_equal_approx(interval, group_interval):
		return
	# 只調整未開始的組。當前組內的左右錯步固定，已經等過的時間不重算。
	var size: int = place.group_size
	var first := ceili((next_id - 1) / float(size)) * size
	if first < WAVE_SIZE:
		var left := maxf(0.0, spawn_times[first] - combat_time)
		var next := combat_time + left * interval / group_interval
		for i in range(first, WAVE_SIZE):
			spawn_times[i] = next + floori((i - first) / float(size)) * interval + (i % size) * GROUP_STEP
	group_interval = interval


func _next_spawn_time() -> float:
	if horde:
		var limit := horde.QUEUE_LIMIT if horde.burst_left > 0 else horde.NORMAL_LIMIT
		return horde.next_spawn if enemies.size() < limit else INF
	return spawn_times[next_id - 1] if next_id <= WAVE_SIZE else INF


# 以原速走一秒為距離單位。停手後速度線性增加再封頂，積分求多走的距離，
# 讓一個長影格跨過起步或封頂時，與逐幀前進走到同一處。
static func _idle_extra_walk(age: float) -> float:
	var elapsed := maxf(0.0, age - LOCK_IDLE_SECONDS)
	var ramp := minf(elapsed, LOCK_RAMP_SECONDS)
	return LOCK_ACCELERATION * ramp * (elapsed - 0.5 * ramp)


func seconds_left(enemy: Dictionary) -> float:
	var distance := _remaining(enemy)
	if horde or target_id <= 0 or enemy.id != target_id or distance <= KILL_HANDOFF_SECONDS:
		return distance
	# 預估繼續停手時的抵達時間。反解上面的路程，最後 2.5 秒保留原速及撲擊預告。
	var age := combat_time - _last_progress_at
	var remaining := distance - KILL_HANDOFF_SECONDS
	var after_grace := age + _idle_extra_walk(age) + remaining - LOCK_IDLE_SECONDS
	if after_grace <= 0.0:
		return distance
	var ramp_distance := 0.5 * (1.0 + LOCK_MAX_SPEED) * LOCK_RAMP_SECONDS
	var elapsed: float
	if after_grace >= ramp_distance:
		elapsed = LOCK_RAMP_SECONDS + (after_grace - ramp_distance) / LOCK_MAX_SPEED
	else:
		elapsed = (sqrt(1.0 + 2.0 * LOCK_ACCELERATION * after_grace) - 1.0) / LOCK_ACCELERATION
	return LOCK_IDLE_SECONDS + elapsed - age + KILL_HANDOFF_SECONDS


# 判傷、撲擊動作與危險提示共用同一隻怪。按鍵選敵仍按各牌的首鍵找。
func attacking_enemy() -> Dictionary:
	# 屍潮的首鍵只選輸入對象，最先抵達的怪仍然會撲擊。
	if not horde and target_id > 0:
		return target()
	return nearest_enemy()


func _remaining(enemy: Dictionary) -> float:
	return float(enemy.seconds_left) if horde else (1.0 - float(enemy.progress)) * approach_seconds


func _handoff(exclude: int = -1) -> void:
	# 下一張牌首次可選時才開始計時。一次算好，不把緩衝加在原有的長倒數上。
	for enemy in enemies:
		if enemy.slot < 0 or enemy.id == exclude:
			continue
		var keys_left := keys_for_enemy(enemy).size()
		var delay := pace.handoff_seconds(keys_left, KILL_HANDOFF_SECONDS)
		if horde and exclude < 0 and pace.samples >= 3:
			# 接力時沿用已有倒數，僅保留慢速玩家看牌、按首鍵的時間。
			delay = maxf(2.0, 0.35 + 1.0 / maxf(0.18, pace.measured_rate))
		if _remaining(enemy) >= delay:
			continue
		if horde:
			enemy.seconds_left = delay
		else:
			# 距離換算的倒數可增加，但站在眼前的怪不會被送回後排。
			enemy.close_pressure = true
			enemy.progress = 1.0 - delay / approach_seconds


func _approach(enemy: Dictionary, leading: bool, step: float, extra_walk: float) -> void:
	var left := _remaining(enemy)
	var move := step + extra_walk if leading else minf(step, maxf(0.0, left - ATTACK_HANDOFF_SECONDS))
	if horde:
		enemy.seconds_left = maxf(0.0, left - move)
		enemy.progress = lerpf(enemy.progress, 1.0, minf(1.0, move / maxf(left, 0.000001)))
		# 讓候攻者守住已走過的地面，補秒不令角色倒走。
		enemy.closest_time = minf(enemy.get("closest_time", INF), enemy.seconds_left)
	else:
		enemy.progress = minf(1.0, enemy.progress + move / approach_seconds)


func advance(delta: float) -> void:
	if delta <= 0.0:
		return
	if state == "boss":
		_advance_boss(delta)
		return
	if state == "travel":
		var duration := travel_duration
		var remaining := (1.0 - travel_progress) * duration
		if campaign_recorder:
			campaign_recorder.elapse(minf(delta, remaining), false)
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
		var front := attacking_enemy()
		var extra_walk := 0.0
		if not front.is_empty():
			var contact := seconds_left(front)
			step = minf(step, maxf(0, contact))
			if horde:
				horde.active_seconds += step
			pace.advance(step)
			if not horde and target_id > 0 and contact > KILL_HANDOFF_SECONDS:
				var age := combat_time - _last_progress_at
				var accelerating := minf(step, contact - KILL_HANDOFF_SECONDS)
				extra_walk = _idle_extra_walk(age + accelerating) - _idle_extra_walk(age)
		combat_time += step
		if horde:
			horde.clock = combat_time
		if recorder:
			recorder.advance_front(combat_time, step, front, EndlessHorde.STRIKE_SECONDS)
		elif campaign_recorder:
			campaign_recorder.elapse(step, not front.is_empty())
		delta -= step
		for enemy in enemies:
			if enemy.slot >= 0:
				_approach(enemy, is_same(enemy, front), step, extra_walk)
			elif horde and enemy.has("follow_slot"):
				horde.advance_follower(enemy, step)
		var spawned := combat_time + 0.00001 >= spawn_at
		if spawned:
			_spawn_enemy()
		if _fill_front() or spawned:
			changed.emit()
		if front.is_empty() or _remaining(front) > 0.000001:
			continue

		# 同一個事件驅動扣血和撲擊末格。退場位置只改出手者。
		front.contact_at = combat_time
		hp -= 1
		pace.hit()
		_retime_groups()
		var rate_before_hit := horde.rate if horde else 0.0
		if horde:
			horde.heal_progress = 0
			horde.break_streak("hit")
		if hp == 0:
			state = "defeat"
			target_id = -1
			typed.clear()
		else:
			front.progress = 0.24
			front.erase("close_pressure")
			front.erase("closest_time")
			if horde:
				horde.take_hit(combat_time)
				front.seconds_left = (1.0 - float(front.progress)) * horde.travel_seconds(Campaign.WALKING_BOSSES.has(front.kind))
				horde.reserve_time(enemies, "hit")
			if target_id == -1:
				_handoff(front.id)
		if recorder:
			recorder.hit(rate_before_hit, horde.rate)
		elif campaign_recorder:
			campaign_recorder.hit()
		hurt.emit()
		changed.emit()


func intro_duration() -> float:
	return 2.65 if final_encounter else BOSS_INTRO_TIME


func _start_boss(saved_passage: Variant = null) -> void:
	state = "boss"
	if campaign_recorder:
		campaign_recorder.start_boss(boss_form)
	boss_phase = "intro"
	boss_phase_left = intro_duration()
	boss_time_left = 0.0
	boss_hp = BOSS_MAX_HP
	boss_target = {}
	boss_cards.clear()
	passage = []
	# 接關先固定篇目，看到第一句才算讀過。直接挑戰在登場動畫中離開不消耗篇目。
	passage_id = ""
	if not story_route.is_empty():
		passage_id = boss_id + "/" + story_route
	elif saved_passage is String and saved_passage in _passage_ids():
		passage_id = saved_passage
	elif not boss_challenge_only:
		passage_id = _pick_challenge_passage()
	passage_line = -1
	typed.clear()
	target_id = -1
	_checkpoint()


func _card(word: String, reading_text: String) -> Dictionary:
	return {"id": 0, "word": word, "readings": Array(reading_text.split(" ")), "char_index": 0}


func _select_route(point: Dictionary, stage: int) -> String:
	var saved: Variant = point.get("story_route")
	# 路線欄損壞時，只信任屬於當前首領與型態的有效篇目。
	if saved not in CampaignLexicon.STORY_ROUTES and point.get("encounter") == "boss" and point.get("passage_id") is String:
		var id: String = Campaign.forms(stage)[point.get("form", 0)]
		for route in CampaignLexicon.STORY_ROUTES:
			if point.get("passage_id") == id + "/" + route:
				saved = route
				break
	if saved is String and saved in CampaignLexicon.STORY_ROUTES:
		if saved not in route_history:
			route_history.append(saved)
		return saved
	var choices := CampaignLexicon.STORY_ROUTES.filter(func(route): return route not in route_history)
	if choices.is_empty():
		choices = CampaignLexicon.STORY_ROUTES.duplicate()
		choices.erase(route_history.back())
		route_history.clear()
	# 避免開局選篇改變一般波的洗牌序列。
	var index := RandomNumberGenerator.new().randi_range(0, choices.size() - 1)
	route_history.append(choices[index])
	return choices[index]


func _passage_ids() -> Array:
	return PASSAGE_IDS.map(func(key): return boss_id + "/" + key)


func _challenge_seen() -> Array:
	var ids := _passage_ids()
	var openings: Array = CampaignLexicon.PASSAGES[boss_id].map(func(article: Array): return article[0][0])
	var seen: Array = []
	# v0.5.1 記下所有亮過的句子，後續版本僅記首句。兩者都可由首句換回篇目 ID。
	for entry in boss_word_history.get(boss_id, []):
		if entry is String:
			var id: String = ids[openings.find(entry)] if entry in openings else entry
			if id in ids and id not in seen:
				seen.append(id)
	return seen


func _pick_challenge_passage() -> String:
	var seen := _challenge_seen()
	var choices := _passage_ids().filter(func(id): return id not in seen)
	if choices.is_empty():
		choices = _passage_ids()
		choices.erase(seen.back())
	return choices.pick_random()


func _draw_passage() -> Array:
	if passage_id.is_empty():
		passage_id = _pick_challenge_passage()
	var practice := story_route.is_empty()
	var history := boss_word_history if practice else story_word_history
	var seen: Array = _challenge_seen() if practice else history.get(boss_id, [])
	if practice and seen.size() == PASSAGE_IDS.size() and seen.back() != passage_id:
		seen.clear()
	if passage_id not in seen:
		seen.append(passage_id)
		history[boss_id] = seen
		passage_history_changed.emit(boss_id)
	return CampaignLexicon.PASSAGES[boss_id][_passage_ids().find(passage_id)]


func _finish_passage() -> void:
	var completed := boss_completed if story_route.is_empty() else story_completed
	var read: Array = completed.get(boss_id, [])
	if not passage_id.is_empty() and passage_id not in read:
		read.append(passage_id)
		completed[boss_id] = read
		passage_history_changed.emit(boss_id)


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
	var difficulty := float(mini(stage_index, BOSS_PACE_CAP)) / BOSS_PACE_CAP
	boss_time_limit = 4.0 + lerpf(1.25, 0.80, difficulty) * key_count
	if not boss_challenge_only:
		var pressure: float = FINAL_PRESSURE[boss_form] if final_encounter else BOSS_PRESSURE[stage_index]
		boss_time_limit = boss_pace.boss_limit(key_count, pressure, pace.ability(), boss_time_limit)
	boss_time_left = boss_time_limit
	boss_phase_left = 0.0
	boss_phase = "word"
	target_id = boss_target.id if boss_target.char_index > 0 else -1
	typed.clear()


func _advance_boss(delta: float) -> void:
	if campaign_recorder:
		var playable := boss_phase == "word"
		campaign_recorder.elapse(minf(delta, boss_time_left if playable else boss_phase_left), playable)
	if boss_phase == "word":
		boss_pace.advance(minf(delta, boss_time_left))
		boss_time_left = maxf(0.0, boss_time_left - delta)
		if boss_time_left > 0.0:
			if second_card_delay > 0.0:
				second_card_delay = maxf(0.0, second_card_delay - delta)
				if second_card_delay == 0.0:
					changed.emit()
			return
		hp -= 1
		boss_pace.hit()
		if campaign_recorder:
			campaign_recorder.hit()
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
				recovered_hp = hp < 3 and STAGES[stage_index].world != STAGES[stage_index + 1].world
				if recovered_hp:
					hp += 1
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
	if state == "combat" and (not enemy.is_empty() or not nearest_enemy().is_empty()):
		pace.key(not options.is_empty())
	elif state == "boss":
		boss_pace.key(not options.is_empty())
	if horde:
		horde.note_key(not options.is_empty())
	if options.is_empty():
		if recorder:
			recorder.wrong_key(target_id == -1, nearest_enemy().is_empty())
		elif campaign_recorder:
			campaign_recorder.wrong_key(target_id == -1, state == "combat" and nearest_enemy().is_empty())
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
	# 只認本字新達到的鍵數或完成一字。退格再打同一段、錯鍵和暫停都不刷新。
	var advanced := newly_locked or syllable_done or typed.size() > _longest_prefix
	if state == "combat" and advanced:
		_last_progress_at = combat_time
		_longest_prefix = 0 if syllable_done else typed.size()
	# 取最後一鍵生效前的最短倒數，戰報開關不影響調速。
	var urgent := nearest_enemy() if horde else {}
	var slack: float = urgent.seconds_left if horde else 0.0
	if recorder:
		recorder.correct_key(newly_locked, enemy.id == urgent.id, horde.active_seconds)
	elif campaign_recorder:
		campaign_recorder.accepted_key()
	if syllable_done:
		if campaign_recorder:
			campaign_recorder.character(typed.size(), state == "boss")
		if state == "combat":
			pace.finish(typed.size())
			_retime_groups()
		else:
			boss_pace.finish(typed.size())
		if horde:
			horde.finished(typed.size(), combat_time, slack, pace.measured_rate)
			if horde.completed_words >= EndlessHorde.SAVE_AFTER:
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
	# 四臂雙牌共用一句，兩張都完成才算。終戰每一型態各有一篇。
	if campaign_recorder:
		campaign_recorder.boss_line(boss_hp == 0)
	if boss_hp == 0:
		_finish_passage()
	boss_phase = "hurt"
	boss_phase_left = BOSS_HURT_TIME
	if boss_id == "final_press" and boss_hp == 0:
		boss_phase_left = 1.8


func _strike_regular(enemy: Dictionary, eliminated: bool) -> void:
	if not eliminated:
		# 近身命中仍爭取原本的秒數，畫面只做受擊動作，不把整隻怪送回遠處。
		var left := _remaining(enemy)
		var budget := left + KNOCKBACK_SECONDS
		if left <= KILL_HANDOFF_SECONDS:
			enemy.close_pressure = true
			# 打斷這一擊後，下一字可能從二鍵換成四鍵。僅補足差額，不重複加秒。
			budget = maxf(budget, minf(INTERRUPT_RESERVE, pace.handoff_seconds(keys_for_enemy(enemy).size(), 0.0)))
		enemy.progress = maxf(0.0, 1.0 - budget / approach_seconds)
		struck.emit(enemy.id, false)
		return
	enemies.erase(enemy)
	stage_kills += 1
	if horde and horde.earn_heal(hp):
		hp += 1
		if recorder:
			recorder.healed()
		horde_healed.emit()
	if campaign_recorder:
		campaign_recorder.mob_defeated()
	target_id = -1
	kills += 1
	score += 100
	_handoff()
	# 場地仍在交戰時通知最後一名敵人的退場，接著才切頭目畫面。
	struck.emit(enemy.id, true)
	if horde:
		horde.refill_after_kill(combat_time, enemies.size())
		_fill_front(enemy.slot)
		horde.follow_up(enemies)
	elif next_id > WAVE_SIZE and enemies.is_empty():
		_start_boss()
	else:
		_fill_front()

func backspace() -> bool:
	if typed.is_empty() or not (state == "combat" or (state == "boss" and boss_phase == "word")):
		return false
	if state == "combat":
		pace.backspace()
	else:
		boss_pace.backspace()
	if recorder:
		recorder.backspace()
	elif campaign_recorder:
		campaign_recorder.backspace()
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
