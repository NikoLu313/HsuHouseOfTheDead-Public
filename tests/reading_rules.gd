extends SceneTree

const Game := preload("res://scripts/level_game.gd")
const Rules := preload("res://scripts/reading_rules.gd")
# 驗收以詞在遊戲裡實際亮牌的讀音為準，避免共用表有收，某一套出題仍漏用。
const REQUIRED := {
	"一起": "ㄧ/ㄧˋ ㄑㄧˇ", "留一手": "ㄌㄧㄡˊ ㄧ/ㄧˋ ㄕㄡˇ", "第一": "ㄉㄧˋ ㄧ",
	"個": "ㄍㄜˋ/˙ㄍㄜ", "耳朵": "ㄦˇ ㄉㄨㄛˇ/˙ㄉㄨㄛ",
	"潛": "ㄑㄧㄢˊ/ㄑㄧㄢˇ",
	"波": "ㄅㄛ/ㄆㄛ", "爪": "ㄓㄨㄚˇ/ㄓㄠˇ", "血": "ㄒㄧㄝˇ/ㄒㄩㄝˋ",
	"熄": "ㄒㄧˊ/ㄒㄧ", "夾": "ㄐㄧㄚˊ/ㄐㄧㄚ", "穴": "ㄒㄩㄝˋ/ㄒㄩㄝˊ",
	"廣播": "ㄍㄨㄤˇ ㄅㄛˋ/ㄅㄛ", "玻璃": "ㄅㄛ ㄌㄧˊ/˙ㄌㄧ",
	"露出": "ㄌㄡˋ/ㄌㄨˋ ㄔㄨ", "空白": "ㄎㄨㄥˋ/ㄎㄨㄥ ㄅㄞˊ",
	"空位": "ㄎㄨㄥˋ/ㄎㄨㄥ ㄨㄟˋ", "轉動": "ㄓㄨㄢˇ/ㄓㄨㄢˋ ㄉㄨㄥˋ",
	"帆布": "ㄈㄢˊ/ㄈㄢ ㄅㄨˋ", "燈芯": "ㄉㄥ ㄒㄧㄣ/ㄒㄧㄣˋ",
	"碼頭": "ㄇㄚˇ ˙ㄊㄡ/ㄊㄡˊ", "霧氣": "ㄨˋ ㄑㄧˋ/˙ㄑㄧ", "扶手": "ㄈㄨˊ ㄕㄡˇ/˙ㄕㄡ",
	"空轎": "ㄎㄨㄥ ㄐㄧㄠˋ", "門口空著": "ㄇㄣˊ ㄎㄡˇ ㄎㄨㄥ/ㄎㄨㄥˋ ˙ㄓㄜ",
	"名字寫反": "ㄇㄧㄥˊ ˙ㄗ/ㄗˋ ㄒㄧㄝˇ ㄈㄢˇ", "還在學": "ㄏㄞˊ ㄗㄞˋ ㄒㄩㄝˊ",
	"量好": "ㄌㄧㄤˊ ㄏㄠˇ", "船帆長在牠背上": "ㄔㄨㄢˊ ㄈㄢˊ ㄓㄤˇ ㄗㄞˋ ㄊㄚ ㄅㄟˋ ㄕㄤˋ",
	"名字": "ㄇㄧㄥˊ ˙ㄗ/ㄗˋ", "搖晃": "ㄧㄠˊ ㄏㄨㄤˋ/˙ㄏㄨㄤ",
	"明天那欄空著": "ㄇㄧㄥˊ ㄊㄧㄢ ㄋㄚˋ ㄌㄢˊ ㄎㄨㄥ/ㄎㄨㄥˋ ˙ㄓㄜ",
	"空格": "ㄎㄨㄥˋ ㄍㄜˊ", "鉛字": "ㄑㄧㄢ ㄗˋ",
	"空碼頭傳來木輪轉動的聲音": "ㄎㄨㄥ ㄇㄚˇ ˙ㄊㄡ/ㄊㄡˊ ㄔㄨㄢˊ ㄌㄞˊ ㄇㄨˋ ㄌㄨㄣˊ ㄓㄨㄢˇ/ㄓㄨㄢˋ ㄉㄨㄥˋ ˙ㄉㄜ ㄕㄥ ㄧㄣ",
	"上頭只剩我來時的日期": "ㄕㄤˋ ˙ㄊㄡ/ㄊㄡˊ ㄓˇ ㄕㄥˋ ㄨㄛˇ ㄌㄞˊ ㄕˊ ˙ㄉㄜ ㄖˋ ㄑㄧˊ/ㄑㄧ"
}

var failures := 0
var tested := 0
var covered := {}


func _initialize() -> void:
	call_deferred("run")


func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		if failures <= 12:
			push_error(message)


func verify_text(text: String, reading: String) -> int:
	var syllables := reading.split(" ")
	check(text.length() == syllables.size(), "Length mismatch: " + text)
	if text.length() != syllables.size():
		return 0
	var variants := 1
	for syllable in syllables:
		var options := syllable.split("/")
		variants *= options.size()
		for option in options:
			if option.is_empty():
				check(false, "Empty reading: " + text)
				return 0
			for symbol in option:
				if not Game.HSU.has(symbol):
					check(false, "Unmapped symbol: " + text + " " + symbol)
					return 0
	for word: String in REQUIRED:
		var offset := text.find(word)
		while offset >= 0:
			covered[word] = true
			var actual := " ".join(syllables.slice(offset, offset + word.length()))
			check(actual == REQUIRED[word], "Wrong readings or primary in %s: %s" % [text, actual])
			offset = text.find(word, offset + 1)
	return variants


func first_keys(g: Game, card: Dictionary) -> Array:
	var result := []
	for option in card.readings[0].split("/"):
		var key: String = g._keys_for_reading(option)[0]
		if key not in result:
			result.append(key)
	return result


func check_front(g: Game) -> void:
	var used := {}
	for enemy in g.enemies:
		if enemy.slot < 0:
			continue
		var starts := first_keys(g, enemy)
		check(enemy.first_key == starts[0] and enemy.first_keys == starts, "Wrong keys: " + enemy.word)
		for key in starts:
			check(not used.has(key), "Two lit cards share " + key)
			used[key] = true
			check(g.nearest_enemy(key).get("id") == enemy.id, "Unreachable card: " + enemy.word)


# 每字取一個選項，再把剩下的編號交給下一字與下一張牌。兩處雙音會跑完四種排列。
func type_card(g: Game, card: Dictionary, variant: int) -> int:
	for i in card.readings.size():
		var options: PackedStringArray = card.readings[i].split("/")
		var reading := options[variant % options.size()]
		variant = floori(float(variant) / options.size())
		for key in g._keys_for_reading(reading):
			if not g.press(key):
				check(false, "Rejected " + reading + " in " + card.word)
				return 0
		check(card.char_index == i + 1, "Did not advance " + card.word)
		tested += 1
	return variant


func play_bank(stage: int, endless: bool) -> int:
	var g := Game.new()
	g.start(stage)
	var bank := Game.EndlessHorde.new(Game.STAGES[stage].world).bank if endless else g._wave_bank()
	for word: String in bank:
		for variant in verify_text(word, bank[word]):
			if endless:
				g.start_horde(stage, word)
				g.advance(Game.WALK_IN_TIME + 0.01)
			else:
				g.start(stage, word)
				g.advance(g.travel_duration + Game.WALK_IN_TIME + 0.01)
			var card := g.nearest_enemy()
			if card.get("word") != word:
				check(false, "Opening word missing: " + word)
				continue
			check(" ".join(card.readings) == bank[word], "Changed reading: " + word)
			check_front(g)
			type_card(g, card, variant)
			check(g.kills == 1, "Card incomplete: " + word)
	return bank.size()


func play_boss(stage: int, form: int) -> int:
	var g := Game.new()
	g.start_boss_challenge(stage, form)
	var articles: Array = Game.CampaignLexicon.PASSAGES[g.boss_id]
	for article: Array in articles:
		var variants := 1
		for line: Array in article:
			variants = maxi(variants, verify_text(line[0], Rules.resolve(line[0], line[1])))
		for variant in variants:
			g.start_boss_challenge(stage, form)
			g.passage = article.duplicate(true)
			g.advance(g.intro_duration())
			for line: Array in article:
				g.advance(0.8)
				var actual := PackedStringArray()
				var used := {}
				for card in g.boss_cards:
					actual.append_array(PackedStringArray(card.readings))
					for key in first_keys(g, card):
						check(not used.has(key), "Dual card collision: " + line[0])
						used[key] = true
				check(" ".join(actual) == Rules.resolve(line[0], line[1]), "Lost reading: " + line[0])
				# 四臂排字偶先打右牌，走過實際選牌流程。
				var remaining := variant
				for i in range(g.boss_cards.size() - 1, -1, -1):
					remaining = type_card(g, g.boss_cards[i], remaining)
				check(g.boss_phase == "hurt", "Boss line incomplete: " + line[0])
				g.advance(Game.BOSS_HURT_TIME + 0.01)
	return articles.size()


func check_wave_lock() -> void:
	for opening in ["波", "瓶", "貝"]:
		for key in ["b", "p"]:
			var g := Game.new()
			g.start_horde(Game.Campaign.stage_for_id("wharf"), opening)
			g.horde.deck = ["波", "瓶", "貝", "海", "潮", "船", "岸", "錨", "網"]
			g.advance(0.7)
			if opening != "波":
				g.advance(1.5)
				check_front(g)
				check(g.nearest_enemy(key).get("word") != "波", "波 collided with " + opening)
				break
			check(g.press(key) and g.target_id == 1, "波 not selected with " + key)
			g.advance(1.5)
			check_front(g)
			check(g.nearest_enemy("h").get("word") == "海", "Expected 海 beside 波")
			check(g.target_id == 1 and g.typed == [key], "Refill reset input")
			check(g.press("h") and g.target_id == 1 and g.press(" "), "波 switched to 海")
			check(g.kills == 1 and g.target_id == -1, "Wave reading did not finish")
			g.advance(0.5)
			check_front(g)


func check_paper_lock() -> void:
	# 紙與剪共用 J。紙人鎖定後，第二字的 R 不能轉去打剛進場的人影。
	var g := Game.new()
	g.start(Game.Campaign.stage_for_id("paper-alley"), "紙人")
	g._word_deck = ["紙人", "剪影", "布尺", "面具", "人影"]
	g.advance(g.travel_duration + 0.70)
	check(g.press("j") and g.target_id == 1, "Could not lock 紙人")
	g.advance(Game.STAGES[g.stage_index].group_interval + Game.WALK_IN_TIME)
	check_front(g)
	check(g.typed == ["j"] and g.target_id == 1, "Lost partial input on 紙人")
	check(g.nearest_enemy("r").get("word") == "人影", "Missing R target beside 紙人")
	check(g.press("f") and g.press("r") and g.target_id == 1, "R switched to 人影")
	check(g.press("n") and g.press("d") and g.kills == 1, "Could not finish 紙人")
	check(g.nearest_enemy("j").get("word") == "剪影", "J not reused after 紙人")


func check_context(text: String, written: String, rejected: Dictionary, expected := "") -> void:
	check(Rules.resolve(text, written) == (written if expected.is_empty() else expected), "Merged different meanings: " + text)
	for index: int in rejected:
		var g := Game.new()
		g.start_boss_challenge()
		g.passage = [[text, written]]
		g.advance(g.intro_duration())
		var card := g.boss_cards[0]
		for i in index:
			for key in g.keys_for_enemy(card):
				check(g.press(key), "Rejected prefix: " + text)
		# 同聲韻可能到聲調鍵才分岔。錯義讀法不得讓該字完成。
		var refused := false
		for key in g._keys_for_reading(rejected[index]):
			if not g.press(key):
				refused = true
				break
		check(refused and card.char_index == index, "Accepted %s in %s" % [rejected[index], text])


func check_classifier() -> void:
	# 固定實體鍵，不從待測詞庫反推合法答案。一般波目前沒有量詞「個」，用測試局補足。
	for boss in [false, true]:
		for tone in ["j", "s"]:
			var g := Game.new()
			if boss:
				g.start_boss_challenge()
				g.passage = [["一個", "ㄧ ㄍㄜˋ"]]
				g.advance(g.intro_duration())
			else:
				g.start(0)
				g._wave_bank()["一個"] = Rules.resolve("一個", "ㄧ ㄍㄜˋ")
				g._opening_word = "一個"
				g.advance(g.travel_duration + Game.WALK_IN_TIME + 0.01)
			var card: Dictionary = g.boss_cards[0] if boss else g.nearest_enemy()
			check(card.word == "一個", "Classifier fixture missing")
			for key in g.keys_for_enemy(card):
				check(g.press(key), "Failed to lock 一個")
			check(g.press("g") and g.press("g"), "Rejected GG")
			check(not g.press("d") and card.char_index == 1, "Accepted ㄍㄜˊ")
			check(g.press(tone) and card.char_index == 2, "Rejected GG%s, boss=%s" % [tone,boss])
	for tone in [" ", "j"]:
		var g := Game.new()
		g.start_boss_challenge()
		g.passage = [["一起", "ㄧ ㄑㄧˇ"]]
		g.advance(g.intro_duration())
		check(g.press("e") and g.press(tone) and g.boss_cards[0].char_index == 1, "Rejected 一 in 一起")
		check(g.press("v") and g.press("e") and g.press("f") and g.boss_phase == "hurt", "Rejected 起")
	check(Rules.resolve("個人", "ㄍㄜˋ ㄖㄣˊ") == "ㄍㄜˋ ㄖㄣˊ", "Leaked classifier into 個人")
	check(Rules.resolve("一朵", "ㄧ ㄉㄨㄛˇ") == "ㄧ/ㄧˋ ㄉㄨㄛˇ", "Leaked 耳朵 into 一朵")


func run() -> void:
	check_classifier()
	check(Rules.resolve("一個", "ㄧ ㄍㄜˋ") == "ㄧ/ㄧˊ ㄍㄜˋ/˙ㄍㄜ", "Missing 一個 combination")
	check(Rules.resolve("一", "ㄧ", true) == "ㄧ", "Changed standalone numeral")
	check(Rules.resolve("一起", "ㄧ ㄑㄧˇ") == REQUIRED["一起"], "Missing 一起 tone")
	check(Game.new()._keys_for_reading("ㄧˋ") == ["e", "j"], "Expected EJ for ㄧˋ")
	seed(508)
	check_context("站長把長針往回撥", "ㄓㄢˋ ㄓㄤˇ ㄅㄚˇ ㄔㄤˊ ㄓㄣ ㄨㄤˇ ㄏㄨㄟˊ ㄅㄛ", {1: "ㄔㄤˊ", 3: "ㄓㄤˇ"})
	check_context("一行行李", "ㄧ ㄏㄤˊ ㄒㄧㄥˊ ㄌㄧˇ", {1: "ㄒㄧㄥˊ", 2: "ㄏㄤˊ"}, "ㄧ/ㄧˋ ㄏㄤˊ ㄒㄧㄥˊ ㄌㄧˇ")
	check_context("空轎", REQUIRED["空轎"], {0: "ㄎㄨㄥˋ"})
	check_context("空格", REQUIRED["空格"], {0: "ㄎㄨㄥ"})
	check_context("鉛字", REQUIRED["鉛字"], {1: "˙ㄗ"})
	check_context("還在學", REQUIRED["還在學"], {0: "ㄏㄨㄢˊ"})
	check_context("量好", REQUIRED["量好"], {0: "ㄌㄧㄤˋ"})
	check(Rules.resolve("璃", "ㄌㄧˊ", true) == "ㄌㄧˊ", "Leaked a contextual neutral tone")
	check(Rules.resolve("字", "ㄗˋ", true) == "ㄗˋ", "Leaked 名字 into horde")
	check(Rules.resolve("晃", "ㄏㄨㄤˋ", true) == "ㄏㄨㄤˋ", "Leaked 搖晃 into horde")
	check_wave_lock()
	check_paper_lock()
	var words := 0
	var glyphs := 0
	var articles := 0
	for stage in Game.STAGES.size():
		if stage < Game.Campaign.FINAL_STAGE:
			words += play_bank(stage, false)
			if stage % 3 == 0:
				glyphs += play_bank(stage, true)
		for form in Game.Campaign.forms(stage).size():
			articles += play_boss(stage, form)
	for word in REQUIRED:
		check(covered.has(word), "Missing fixture in active banks: " + word)
	print("Readings: ", words, " stage entries, ", glyphs, " horde entries, ", articles,
		" boss articles, ", tested, " syllables typed; failures = ", failures)
	quit(1 if failures else 0)
