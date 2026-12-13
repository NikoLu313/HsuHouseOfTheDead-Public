extends RefCounted

const Campaign := preload("res://scripts/campaign.gd")
const HordeRecorder := preload("res://scripts/horde_recorder.gd")
const ReadingRules := preload("res://scripts/reading_rules.gd")
# 單獨出牌也能確定讀音。牌面的首鍵和手上的輸入都由 LevelGame 的許氏表產生。
const CHARACTERS := [
	{"車":"ㄔㄜ", "票":"ㄆㄧㄠˋ", "道":"ㄉㄠˋ", "燈":"ㄉㄥ", "門":"ㄇㄣˊ", "站":"ㄓㄢˋ", "剪":"ㄐㄧㄢˇ",
	 "軌":"ㄍㄨㄟˇ", "煤":"ㄇㄟˊ", "鈴":"ㄌㄧㄥˊ", "鎖":"ㄙㄨㄛˇ", "鈕":"ㄋㄧㄡˇ", "臺":"ㄊㄞˊ", "箱":"ㄒㄧㄤ",
	 "鐘":"ㄓㄨㄥ", "鉗":"ㄑㄧㄢˊ", "霧":"ㄨˋ", "頁":"ㄧㄝˋ", "盒":"ㄏㄜˊ", "刻":"ㄎㄜˋ", "班":"ㄅㄢ", "風":"ㄈㄥ",
	 "閘":"ㄓㄚˊ", "柱":"ㄓㄨˋ", "椅":"ㄧˇ", "橋":"ㄑㄧㄠˊ", "傘":"ㄙㄢˇ", "牆":"ㄑㄧㄤˊ", "煙":"ㄧㄢ", "夜":"ㄧㄝˋ",
	 "亭": "ㄊㄧㄥˊ", "板": "ㄅㄢˇ", "封": "ㄈㄥ"},
	{"寶":"ㄅㄠˇ", "狼":"ㄌㄤˊ", "月":"ㄩㄝˋ", "獵":"ㄌㄧㄝˋ", "弩":"ㄋㄨˇ", "銀":"ㄧㄣˊ", "盔":"ㄎㄨㄟ",
	 "盾":"ㄉㄨㄣˋ", "塔":"ㄊㄚˇ", "鐘":"ㄓㄨㄥ", "劍":"ㄐㄧㄢˋ", "袍":"ㄆㄠˊ", "燭":"ㄓㄨˊ", "火":"ㄏㄨㄛˇ",
	 "棺":"ㄍㄨㄢ", "宴":"ㄧㄢˋ", "蝠":"ㄈㄨˊ", "霜":"ㄕㄨㄤ", "牙":"ㄧㄚˊ", "墓":"ㄇㄨˋ", "弓":"ㄍㄨㄥ",
	 "旗":"ㄑㄧˊ", "刺":"ㄘˋ", "絲":"ㄙ", "鏈":"ㄌㄧㄢˋ", "舞":"ㄨˇ", "刃":"ㄖㄣˋ", "甲":"ㄐㄧㄚˇ", "骨":"ㄍㄨˇ", "影":"ㄧㄥˇ",
	 "吠": "ㄈㄟˋ", "瓷": "ㄘˊ", "孔": "ㄎㄨㄥˇ"},
	{"海":"ㄏㄞˇ", "潮":"ㄔㄠˊ", "港":"ㄍㄤˇ", "錨":"ㄇㄠˊ", "船":"ㄔㄨㄢˊ", "燈":"ㄉㄥ", "魚":"ㄩˊ",
	 "網":"ㄨㄤˇ", "瓶":"ㄆㄧㄥˊ", "塔":"ㄊㄚˇ", "浮":"ㄈㄨˊ", "螺":"ㄌㄨㄛˊ", "囊":"ㄋㄤˊ", "礁":"ㄐㄧㄠ",
	 "沙":"ㄕㄚ", "貝":"ㄅㄟˋ", "客":"ㄎㄜˋ", "鹽":"ㄧㄢˊ", "刺":"ㄘˋ", "索":"ㄙㄨㄛˇ", "霧":"ㄨˋ",
	 "蟹":"ㄒㄧㄝˋ", "琴":"ㄑㄧㄣˊ", "笛":"ㄉㄧˊ", "浪":"ㄌㄤˋ", "岸":"ㄢˋ", "鉤":"ㄍㄡ", "槳":"ㄐㄧㄤˇ", "珠":"ㄓㄨ", "鰭":"ㄑㄧˊ",
	 "纜": "ㄌㄢˇ", "幕": "ㄇㄨˋ", "瞳": "ㄊㄨㄥˊ"},
	{
		"渡": "ㄉㄨˋ", "船": "ㄔㄨㄢˊ", "魚": "ㄩˊ", "岸": "ㄢˋ", "港": "ㄍㄤˇ", "橋": "ㄑㄧㄠˊ",
		"槳": "ㄐㄧㄤˇ", "網": "ㄨㄤˇ", "繩": "ㄕㄥˊ", "銅": "ㄊㄨㄥˊ", "剪": "ㄐㄧㄢˇ", "線": "ㄒㄧㄢˋ",
		"犬": "ㄑㄩㄢˇ", "店": "ㄉㄧㄢˋ", "偶": "ㄡˇ", "竹": "ㄓㄨˊ", "骨": "ㄍㄨˇ", "布": "ㄅㄨˋ",
		"棚": "ㄆㄥˊ", "鞋": "ㄒㄧㄝˊ", "轎": "ㄐㄧㄠˋ", "祠": "ㄘˊ", "香": "ㄒㄧㄤ", "灰": "ㄏㄨㄟ",
		"鼓": "ㄍㄨˇ", "燭": "ㄓㄨˊ", "花": "ㄏㄨㄚ", "簾": "ㄌㄧㄢˊ", "鎖": "ㄙㄨㄛˇ", "紙": "ㄓˇ",
		"堂": "ㄊㄤˊ", "人": "ㄖㄣˊ", "影": "ㄧㄥˇ", "日": "ㄖˋ", "入": "ㄖㄨˋ", "夜": "ㄧㄝˋ",
		"瓦": "ㄨㄚˇ", "鴉": "ㄧㄚ", "聲": "ㄕㄥ", "燈": "ㄉㄥ", "細": "ㄒㄧˋ", "雨": "ㄩˇ",
		"牆": "ㄑㄧㄤˊ", "墨": "ㄇㄛˋ", "痕": "ㄏㄣˊ", "霧": "ㄨˋ", "木": "ㄇㄨˋ", "窗": "ㄔㄨㄤ",
		"巷": "ㄒㄧㄤˋ", "白": "ㄅㄞˊ", "蠟": "ㄌㄚˋ", "風": "ㄈㄥ", "鈴": "ㄌㄧㄥˊ", "門": "ㄇㄣˊ",
		"環": "ㄏㄨㄢˊ", "老": "ㄌㄠˇ", "樹": "ㄕㄨˋ", "足": "ㄗㄨˊ", "印": "ㄧㄣˋ", "紫": "ㄗˇ",
		"煙": "ㄧㄢ", "黑": "ㄏㄟ", "貓": "ㄇㄠ", "樓": "ㄌㄡˊ", "月": "ㄩㄝˋ", "牙": "ㄧㄚˊ",
		"彎": "ㄨㄢ", "聽": "ㄊㄧㄥ", "拍": "ㄆㄞ", "濕": "ㄕ", "傘": "ㄙㄢˇ", "屋": "ㄨ",
		"簷": "ㄧㄢˊ", "板": "ㄅㄢˇ", "路": "ㄌㄨˋ", "油": "ㄧㄡˊ", "口": "ㄎㄡˇ", "遠": "ㄩㄢˇ",
		"染": "ㄖㄢˇ", "袖": "ㄒㄧㄡˋ", "火": "ㄏㄨㄛˇ", "搖": "ㄧㄠˊ", "外": "ㄨㄞˋ", "水": "ㄕㄨㄟˇ",
		"飄": "ㄆㄧㄠ", "音": "ㄧㄣ", "近": "ㄐㄧㄣˋ", "抬": "ㄊㄞˊ", "半": "ㄅㄢˋ", "無": "ㄨˊ",
		"響": "ㄒㄧㄤˇ", "烏": "ㄨ", "飛": "ㄈㄟ", "走": "ㄗㄡˇ", "碎": "ㄙㄨㄟˋ", "滿": "ㄇㄢˇ",
		"笠": "ㄌㄧˋ", "絲": "ㄙ", "哭": "ㄎㄨ"
	}
]
const OPENING_CROWD := 16
const WorldLexicon := preload("res://scripts/world_lexicon.gd")
const NORMAL_LIMIT := 24
const BURST_SIZE := 6
const BURST_INTERVAL := 0.32
const BURST_SECONDS := 6.0
const SAMPLE_WINDOW := 10
const QUEUE_LIMIT := NORMAL_LIMIT + BURST_SIZE
const FRONT_SLOTS := 4
const ELITE_SPEED := 1.18
# Anchor coordinates are fractions of the projected floor width. Berths only
# describe the background crowd. A front destination is chosen on promotion.
const REAR_X := [0.080, 0.344, 0.205, 0.468, 0.147, 0.290]
const PASSING_GAP := 0.10
const LANDING_GAP := 0.175

var recorder: HordeRecorder
var bank: Dictionary
var deck: Array
var mob_pool: Array = []
var mob_bag: Array = []
var elite_pool: Array = []
var elite_bag: Array = []
var bosses_only := false
var _last_boss := ""
var next_spawn := 0.0
var arrivals: Array[float] = []
var clean_words := 0
var clean_input := true
var burst_left := 0
var burst_until := -1.0
var _recovery_until := -1.0
var _last_hit := -100.0
var _window: Array[Dictionary] = []
var _correct := 0
var _wrong := 0
var _slow_words := 0
var _word_rate := 0.0
var clock := 0.0
var next_burst_after := 12.0
var completed_words := 0
var rate := 0.85 # 有牌可打時，每秒完成的實體鍵數，含讀牌與修正的時間。
var measured_rate := 0.0
var has_history := false
var active_seconds := 0.0
var mean_keys := 3.5


static func _character_bank(world: int) -> Dictionary:
	var words: Dictionary = CHARACTERS[world].duplicate()
	# 紙城只出逐字選定的題目，避免把「誰、地」等依語境讀音的字拆出來。
	if world != WorldLexicon.PAPER_CITY:
		for word: String in WorldLexicon.WORDS[world]:
			var readings: PackedStringArray = WorldLexicon.WORDS[world][word].split(" ")
			for index in word.length():
				var glyph := word[index]
				if not words.has(glyph) and not WorldLexicon.CONTEXT_ONLY.contains(glyph):
					words[glyph] = readings[index]
	for glyph: String in words:
		words[glyph] = ReadingRules.resolve(glyph, words[glyph], true)
	return words


func _init(world: int, remembered_rate: float = 0.0) -> void:
	has_history = remembered_rate > 0.0
	if has_history:
		measured_rate = remembered_rate
		rate = 0.80 * remembered_rate
	bosses_only = world == Campaign.STAGES[Campaign.FINAL_STAGE].world
	if bosses_only:
		# 依既有屍潮讀音合併四區單字；不拆終戰長文，也不重複加權同一個字。
		for district in CHARACTERS.size():
			bank.merge(_character_bank(district))
	else:
		bank = _character_bank(world)
	deck = bank.keys()
	deck.shuffle()
	if bosses_only:
		elite_pool = Campaign.WALKING_BOSSES.keys()
		return
	for place in Campaign.STAGES:
		if place.world == world:
			mob_pool.append_array(place.kinds)
	# 其他大關仍由三景共用小怪與快攻名單。
	for walker: String in Campaign.WALKING_BOSSES:
		var info: Dictionary = Campaign.WALKING_BOSSES[walker]
		if info.world == world and info.boss_id not in Campaign.FINAL_FORMS:
			elite_pool.append(walker)


func kind(id: int) -> String:
	if bosses_only or id % 10 == 0:
		if elite_bag.is_empty():
			elite_bag = elite_pool.duplicate()
			elite_bag.shuffle()
			if bosses_only and elite_bag.back() == _last_boss:
				elite_bag.push_front(elite_bag.pop_back())
		_last_boss = elite_bag.pop_back()
		return _last_boss
	if mob_bag.is_empty():
		mob_bag = mob_pool.duplicate()
		mob_bag.shuffle()
	return mob_bag.pop_back()


func rear_berth(enemies: Array, side: int, id: int) -> int:
	var occupied := {}
	var columns := {}
	for enemy in enemies:
		if enemy.slot < 0 and enemy.side == side:
			occupied[enemy.berth] = true
			columns[int(enemy.berth) % REAR_X.size()] = true
	var berth := floori((id - 1) / 2.0) % (REAR_X.size() * 2)
	# 先補同側後排缺的橫向位置，避免後援全擠在前排身後，空位長時間沒路可走。
	if columns.size() < REAR_X.size():
		while columns.has(berth % REAR_X.size()):
			berth = (berth + 1) % (REAR_X.size() * 2)
	while occupied.has(berth):
		berth = (berth + 1) % QUEUE_LIMIT
	return berth


static func waiting_x(enemy: Dictionary, now: float) -> float:
	if enemy.has("plaza_mark"):
		return enemy.plaza_mark.x
	var age := now - float(enemy.entry_time)
	var berth := int(enemy.berth)
	var wing := float(REAR_X[berth % REAR_X.size()]) + 0.024 * (floori(berth / float(REAR_X.size())) % 2)
	var side := int(enemy.side)
	var arrival := 0.038 * (1.0 - smoothstep(0.0, 4.0, age))
	# Keep heads inside the viewport when a wing reinforcement immediately lights up.
	return clampf(0.5 + side * (0.5 - wing + arrival + 0.007 * sin(age * 0.66 + enemy.id)), 0.09, 0.91)


static func route_x(enemy: Dictionary) -> float:
	return lerpf(enemy.route_from, enemy.route_to, enemy.progress)


static func interval_gap(a: float, b: float, c: float, d: float) -> float:
	return maxf(minf(a, b) - maxf(c, d), minf(c, d) - maxf(a, b))


static func clear_route(start: float, end: float, duration: float, other: Dictionary) -> bool:
	var destination := float(other.route_to)
	var current := route_x(other)
	if absf(end - destination) < LANDING_GAP:
		return false
	if interval_gap(start, end, current, destination) >= PASSING_GAP:
		return true
	# Linear walkers can share a strip at different times. Their closest
	# separation occurs now, when the first arrives, or at the endpoints.
	var side := signf(end - destination)
	if (start - current) * side < PASSING_GAP:
		return false
	var remaining := maxf(0.001, float(other.seconds_left))
	var first := minf(duration, remaining)
	return (lerpf(start, end, first / duration) - lerpf(current, destination, first / remaining)) * side >= PASSING_GAP


func choose_landing(enemy: Dictionary, candidates: Array, enemies: Array, now: float) -> float:
	var start := waiting_x(enemy, now)
	var duration := arrival_budget(enemy, enemies)
	var best := -1.0
	var lowest_cost := INF
	var front := enemies.filter(func(e: Dictionary) -> bool: return e.slot >= 0)
	for end: float in candidates:
		var span := absf(end - start)
		if span > 0.26:
			continue
		# Prefer a short visible diagonal. A shorter clear route can still fill a gap.
		var cost := absf(span - 0.115) + (0.015 if (end - start) * enemy.side > 0.0 else 0.0)
		if cost >= lowest_cost:
			continue
		var clear := true
		for other in front:
			if not clear_route(start, end, duration, other):
				clear = false
				break
		if clear and room_for_front(candidates, front, end):
			best = end
			lowest_cost = cost
	return best


static func room_for_front(candidates: Array, front: Array, end: float) -> bool:
	# Check that the new endpoint leaves enough space for later arrivals.
	# Candidates are ordered left-to-right, so the leftmost fit leaves the most room.
	var count := front.size() + 1
	var previous := -1.0
	for x: float in candidates:
		if count == FRONT_SLOTS:
			return true
		if absf(x - end) < LANDING_GAP or x - previous < LANDING_GAP:
			continue
		var free := true
		for other in front:
			if absf(x - other.route_to) < LANDING_GAP:
				free = false
				break
		if free:
			previous = x
			count += 1
	return count == FRONT_SLOTS


func spawned(id: int, now: float, live_count: int) -> void:
	clock = now
	arrivals.append(now)
	recent_arrivals(now)
	if burst_left > 0:
		if burst_left == BURST_SIZE:
			burst_until = now + BURST_SECONDS
		burst_left -= 1
		if recorder:
			recorder.arrival(burst_left)
		if burst_left > 0:
			next_spawn = now + BURST_INTERVAL
			return
	var target := OPENING_CROWD + mini(6, floori(rate * minf(now / 30.0, 1.0)))
	if live_count < target:
		next_spawn = now + clampf(0.24 / rate, 0.10, 0.24)
		return
	# rate 已經包含適應期，避免遊戲拖長後再把補怪頻率降到八四折。
	var pair_time := 2.0 * mean_keys / rate
	next_spawn = now + (0.62 if id % 2 == 1 else maxf(0.75, pair_time - 0.62))


func note_key(accepted: bool) -> void:
	if accepted:
		_correct += 1
	else:
		_wrong += 1


func slowed_during_word(entered: int) -> bool:
	# 讀牌快慢不改全場手速。明顯慢下來只為這個字留時間，完成就清除。
	if active_seconds < 1.0 or entered <= 0:
		return false
	var observed := maxf(0.18, entered / active_seconds)
	if observed >= rate * 0.52 or (_word_rate > 0 and observed >= _word_rate):
		return false
	if recorder and _word_rate == 0:
		recorder.slowdown(rate, measured_rate)
	_word_rate = observed
	return true


func load_factor(now: float) -> float:
	if now < _recovery_until:
		return 0.8
	if now < burst_until:
		return 1.05
	if now < 20:
		return 0.80
	if now < 60:
		return lerpf(0.85, 0.90, (now - 20.0) / 40.0)
	return lerpf(0.90, 1.0, clampf((now - 60.0) / 120.0, 0.0, 1.0))


func _adjust_rate(keys: int, now: float, slack: float, sample: float, decision: Dictionary) -> void:
	_window.append({"seconds": active_seconds, "keys": keys, "correct": maxi(_correct, keys),
		"wrong": _wrong, "slack": slack})
	if _window.size() > SAMPLE_WINDOW:
		_window.pop_front()
	var good := 0
	var wrong := 0
	var valid := 0
	var duration := 0.0
	var ample := 0
	for word in _window:
		good += int(word.correct)
		wrong += int(word.wrong)
		valid += int(word.keys)
		duration += float(word.seconds)
		if word.slack >= 2.0:
			ample += 1
	var accuracy := float(good) / (good + wrong)
	# 用整個視窗的總鍵數 / 總有牌時間，避免短字和瞬間快打扭曲基準。
	var pace := clampf(valid / duration, 0.18, 6.5)
	var factor := load_factor(now)
	var desired := pace * factor
	var window_size := _window.size()
	var action := "hold"
	_slow_words = _slow_words + 1 if sample < rate * 0.75 else 0
	if not has_history and completed_words == 1:
		# 首次開局不沿用預設值壓迫慢速玩家。只在完整打完一字後校準。
		action = "calibrate"
		rate = minf(rate, maxf(0.18, desired))
	elif _slow_words >= 2:
		# 已換成較慢的打法，避免前段快打樣本讓下一字立刻回升。
		action = "slow_pair"
		_window = _window.slice(-2)
		rate = minf(rate, maxf(0.18, sample * 0.95))
	elif desired > rate:
		var warmup := not has_history and completed_words < SAMPLE_WINDOW
		var full := window_size == SAMPLE_WINDOW
		var accurate := accuracy >= 0.9
		var spare := ample >= 6
		var recovered := now - _last_hit >= 10.0
		if full and accurate and spare and recovered:
			action = "raise"
			rate = minf(rate + 0.12, desired)
		elif warmup and accurate and recovered:
			action = "warmup"
			rate = maxf(rate, minf(rate + 0.12, pace * 0.8))
		elif recorder:
			action = "blocked"
			if not warmup and not full:
				decision.blocked.append("window")
			if not accurate:
				decision.blocked.append("accuracy")
			if not warmup and not spare:
				decision.blocked.append("slack")
			if not recovered:
				decision.blocked.append("hit")
	elif _window.size() >= 3 and desired < rate:
		action = "ease"
		rate = maxf(0.18, lerpf(rate, desired, 0.22))
	if recorder:
		decision.merge({"action": action, "window": window_size, "retained": _window.size(),
			"correct_in_window": good, "wrong_in_window": wrong, "ample": ample,
			"slow_words": _slow_words, "pace": pace, "factor": factor, "desired": desired,
			"hit_cooldown": maxf(0.0, 10.0 - (now - _last_hit))})


func take_hit(now: float) -> void:
	if now - _last_hit < 20.0:
		_recovery_until = now + 12.0
		rate = maxf(0.18, rate * 0.80)
	_last_hit = now
	clock = now
	burst_until = -1.0
	if recorder:
		recorder.record_rate(rate, measured_rate)


func finished(keys: int, now: float, slack: float = 0.0, effective_rate: float = 0.0) -> void:
	clock = now
	completed_words += 1
	var sample := clampf(keys / maxf(active_seconds, 0.1), 0.18, 6.5)
	var threshold := maxf(rate, measured_rate) * 0.88
	if clean_input and active_seconds >= 0.10 and sample >= threshold:
		clean_words += 1
		if recorder:
			recorder.streak(clean_words)
	else:
		clean_words = 0
	var decision: Dictionary
	if recorder:
		# 觸發後會重設連擊與冷卻。門檻也必須採用本字更新手速之前的值。
		decision = {"seconds": now, "before": rate, "sample": sample, "blocked": [],
			"burst_threshold": threshold, "streak": clean_words, "cooldown": maxf(0.0, next_burst_after - now)}
	clean_input = true
	if clean_words >= 6 and now >= next_burst_after:
		begin_burst(now)
	if active_seconds >= 0.10:
		measured_rate = clampf(effective_rate, 0.18, 6.5) if effective_rate > 0.0 else sample
		_adjust_rate(keys, now, slack, sample, decision)
	elif recorder:
		decision.action = "skipped"
	_correct = 0
	_wrong = 0
	_word_rate = 0.0
	if recorder:
		decision.after = rate
		decision.measured_rate = measured_rate
		recorder.completed(keys, active_seconds, slack, decision)
		recorder.record_rate(rate, measured_rate)
	mean_keys = lerpf(mean_keys, keys, 0.18)
	active_seconds = 0.0


func begin_burst(now: float) -> void:
	clean_words = 0
	burst_left = BURST_SIZE
	if recorder:
		recorder.burst(burst_left, now)
	next_spawn = minf(next_spawn, now + 0.24)
	next_burst_after = now + 24.0


func break_streak(reason: String = "wrong") -> void:
	clean_words = 0
	clean_input = false
	if recorder and burst_left > 0:
		recorder.cancelled(burst_left, reason)
	burst_left = 0


func recent_arrivals(now: float) -> int:
	while not arrivals.is_empty() and arrivals[0] <= now - 10.0:
		arrivals.pop_front()
	return arrivals.size()


func travel_seconds(elite: bool) -> float:
	var normal := maxf(4.5, 1.7 + 7.4 / rate)
	return normal / ELITE_SPEED if elite else normal


func arrival_budget(enemy: Dictionary, enemies: Array) -> float:
	var elite := Campaign.WALKING_BOSSES.has(enemy.kind)
	# 只看前排實際工作量。新怪不繼承最慢一隻曾獲得的額外倒數。
	var workload := float(enemy.get("key_count", mean_keys))
	for other in enemies:
		if other.slot >= 0 and other.id != enemy.id:
			workload += float(other.get("key_count", mean_keys))
	var margin := 1.6 if clock < burst_until else 2.90
	var seconds := margin + workload / rate
	return maxf(travel_seconds(elite), seconds / ELITE_SPEED if elite else seconds)


func reserve_time(enemies: Array, locked: int, entered: int, reason: String = "refill") -> void:
	# 先留出打完鎖定字的時間，再依出手順序累加每張牌的讀牌、按鍵與收音。
	# 僅在換牌、鎖定或受傷時執行。兩次事件間，敵人照常往前走。
	var visible := enemies.filter(func(e: Dictionary) -> bool: return e.slot >= 0)
	visible.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if a.id == locked or b.id == locked:
			return a.id == locked and b.id != locked
		return a.seconds_left < b.seconds_left)
	var budget := 0.45
	for enemy in visible:
		var remaining := int(enemy.key_count) - (entered if enemy.id == locked else 0)
		# 手速已含看牌，不為每張重複加讀牌時間。急遽放慢的保護限當前字。
		var speed := _word_rate if enemy.id == locked and _word_rate > 0 else rate
		budget += remaining / speed
		if locked < 0:
			budget = maxf(budget, 2.1)
		# 一旦出現正式攻擊預告，補位不能讓紅牌突然消失。
		if reason == "refill" and enemy.seconds_left <= 1.25:
			continue
		if recorder and budget > enemy.seconds_left:
			recorder.extended(budget - enemy.seconds_left, reason)
		enemy.seconds_left = maxf(enemy.seconds_left, budget)
