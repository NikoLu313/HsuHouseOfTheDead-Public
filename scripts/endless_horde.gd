extends RefCounted

const Campaign := preload("res://scripts/campaign.gd")
const HordeRecorder := preload("res://scripts/horde_recorder.gd")
const ReadingRules := preload("res://scripts/reading_rules.gd")
# 單獨出牌也能確定讀音。牌面的首鍵和手上的輸入都由 LevelGame 的許氏表產生。
const CHARACTERS := [
	{"晨": "ㄔㄣˊ", "暮": "ㄇㄨˋ", "夏": "ㄒㄧㄚˋ", "冬": "ㄉㄨㄥ", "秋": "ㄑㄧㄡ",
		"春": "ㄔㄨㄣ", "暗": "ㄢˋ", "晴": "ㄑㄧㄥˊ", "雲": "ㄩㄣˊ", "雷": "ㄌㄟˊ",
		"閃": "ㄕㄢˇ", "速": "ㄙㄨˋ", "快": "ㄎㄨㄞˋ", "慢": "ㄇㄢˋ", "遲": "ㄔˊ",
		"趕": "ㄍㄢˇ", "等": "ㄉㄥˇ", "追": "ㄓㄨㄟ", "跑": "ㄆㄠˇ", "踏": "ㄊㄚˋ",
		"逃": "ㄊㄠˊ", "躲": "ㄉㄨㄛˇ", "尋": "ㄒㄩㄣˊ", "查": "ㄔㄚˊ", "換": "ㄏㄨㄢˋ",
		"送": "ㄙㄨㄥˋ", "搭": "ㄉㄚ", "紅": "ㄏㄨㄥˊ", "藍": "ㄌㄢˊ", "綠": "ㄌㄩˋ",
		"黃": "ㄏㄨㄤˊ", "直": "ㄓˊ", "南": "ㄋㄢˊ", "北": "ㄅㄟˇ", "東": "ㄉㄨㄥ",
		"西": "ㄒㄧ",
		"車":"ㄔㄜ", "票":"ㄆㄧㄠˋ", "道":"ㄉㄠˋ", "燈":"ㄉㄥ", "門":"ㄇㄣˊ", "站":"ㄓㄢˋ", "剪":"ㄐㄧㄢˇ",
	 "軌":"ㄍㄨㄟˇ", "煤":"ㄇㄟˊ", "鈴":"ㄌㄧㄥˊ", "鎖":"ㄙㄨㄛˇ", "鈕":"ㄋㄧㄡˇ", "臺":"ㄊㄞˊ", "箱":"ㄒㄧㄤ",
	 "鐘":"ㄓㄨㄥ", "鉗":"ㄑㄧㄢˊ", "霧":"ㄨˋ", "頁":"ㄧㄝˋ", "盒":"ㄏㄜˊ", "刻":"ㄎㄜˋ", "班":"ㄅㄢ", "風":"ㄈㄥ",
	 "閘":"ㄓㄚˊ", "柱":"ㄓㄨˋ", "椅":"ㄧˇ", "橋":"ㄑㄧㄠˊ", "傘":"ㄙㄢˇ", "牆":"ㄑㄧㄤˊ", "煙":"ㄧㄢ", "夜":"ㄧㄝˋ",
	 "亭": "ㄊㄧㄥˊ", "板": "ㄅㄢˇ", "封": "ㄈㄥ"},
	{"妖": "ㄧㄠ", "怪": "ㄍㄨㄞˋ", "龍": "ㄌㄨㄥˊ", "蛇": "ㄕㄜˊ", "鷹": "ㄧㄥ",
		"虎": "ㄏㄨˇ", "熊": "ㄒㄩㄥˊ", "豹": "ㄅㄠˋ", "鹿": "ㄌㄨˋ", "獸": "ㄕㄡˋ",
		"尾": "ㄨㄟˇ", "皮": "ㄆㄧˊ", "肉": "ㄖㄡˋ", "心": "ㄒㄧㄣ", "肺": "ㄈㄟˋ",
		"眼": "ㄧㄢˇ", "嘴": "ㄗㄨㄟˇ", "耳": "ㄦˇ", "鼻": "ㄅㄧˊ", "唇": "ㄔㄨㄣˊ",
		"臉": "ㄌㄧㄢˇ", "拳": "ㄑㄩㄢˊ", "刀": "ㄉㄠ", "斧": "ㄈㄨˇ", "砲": "ㄆㄠˋ",
		"箭": "ㄐㄧㄢˋ", "革": "ㄍㄜˊ", "羽": "ㄩˇ",
		"寶":"ㄅㄠˇ", "狼":"ㄌㄤˊ", "月":"ㄩㄝˋ", "獵":"ㄌㄧㄝˋ", "弩":"ㄋㄨˇ", "銀":"ㄧㄣˊ", "盔":"ㄎㄨㄟ",
	 "盾":"ㄉㄨㄣˋ", "塔":"ㄊㄚˇ", "鐘":"ㄓㄨㄥ", "劍":"ㄐㄧㄢˋ", "袍":"ㄆㄠˊ", "燭":"ㄓㄨˊ", "火":"ㄏㄨㄛˇ",
	 "棺":"ㄍㄨㄢ", "宴":"ㄧㄢˋ", "蝠":"ㄈㄨˊ", "霜":"ㄕㄨㄤ", "牙":"ㄧㄚˊ", "墓":"ㄇㄨˋ", "弓":"ㄍㄨㄥ",
	 "旗":"ㄑㄧˊ", "刺":"ㄘˋ", "絲":"ㄙ", "鏈":"ㄌㄧㄢˋ", "舞":"ㄨˇ", "刃":"ㄖㄣˋ", "甲":"ㄐㄧㄚˇ", "骨":"ㄍㄨˇ", "影":"ㄧㄥˇ",
	 "吠": "ㄈㄟˋ", "瓷": "ㄘˊ", "孔": "ㄎㄨㄥˇ"},
	{"天": "ㄊㄧㄢ", "雲": "ㄩㄣˊ", "霞": "ㄒㄧㄚˊ", "夕": "ㄒㄧ", "陽": "ㄧㄤˊ",
		"雨": "ㄩˇ", "雪": "ㄒㄩㄝˇ", "雷": "ㄌㄟˊ", "電": "ㄉㄧㄢˋ", "虹": "ㄏㄨㄥˊ",
		"暗": "ㄢˋ", "亮": "ㄌㄧㄤˋ", "濃": "ㄋㄨㄥˊ", "淡": "ㄉㄢˋ", "清": "ㄑㄧㄥ",
		"濁": "ㄓㄨㄛˊ", "淺": "ㄑㄧㄢˇ", "淹": "ㄧㄢ", "濕": "ㄕ", "沉": "ㄔㄣˊ",
		"游": "ㄧㄡˊ", "泳": "ㄩㄥˇ", "蛙": "ㄨㄚ", "鯉": "ㄌㄧˇ", "鯛": "ㄉㄧㄠ",
		"鰻": "ㄇㄢˊ", "魷": "ㄧㄡˊ", "蛋": "ㄉㄢˋ", "蟲": "ㄔㄨㄥˊ", "鳥": "ㄋㄧㄠˇ",
		"鴨": "ㄧㄚ", "鷗": "ㄡ",
		"海":"ㄏㄞˇ", "潮":"ㄔㄠˊ", "港":"ㄍㄤˇ", "錨":"ㄇㄠˊ", "船":"ㄔㄨㄢˊ", "燈":"ㄉㄥ", "魚":"ㄩˊ",
	 "網":"ㄨㄤˇ", "瓶":"ㄆㄧㄥˊ", "塔":"ㄊㄚˇ", "浮":"ㄈㄨˊ", "螺":"ㄌㄨㄛˊ", "囊":"ㄋㄤˊ", "礁":"ㄐㄧㄠ",
	 "沙":"ㄕㄚ", "貝":"ㄅㄟˋ", "客":"ㄎㄜˋ", "鹽":"ㄧㄢˊ", "刺":"ㄘˋ", "索":"ㄙㄨㄛˇ", "霧":"ㄨˋ",
	 "蟹":"ㄒㄧㄝˋ", "琴":"ㄑㄧㄣˊ", "笛":"ㄉㄧˊ", "浪":"ㄌㄤˋ", "岸":"ㄢˋ", "鉤":"ㄍㄡ", "槳":"ㄐㄧㄤˇ", "珠":"ㄓㄨ", "鰭":"ㄑㄧˊ",
	 "纜": "ㄌㄢˇ", "幕": "ㄇㄨˋ", "瞳": "ㄊㄨㄥˊ"},
	{
		"春": "ㄔㄨㄣ", "聯": "ㄌㄧㄢˊ", "廟": "ㄇㄧㄠˋ", "宇": "ㄩˇ", "神": "ㄕㄣˊ",
		"像": "ㄒㄧㄤˋ", "祭": "ㄐㄧˋ", "品": "ㄆㄧㄣˇ", "石": "ㄕˊ", "獅": "ㄕ",
		"祖": "ㄗㄨˇ", "先": "ㄒㄧㄢ", "家": "ㄐㄧㄚ", "譜": "ㄆㄨˇ", "紅": "ㄏㄨㄥˊ",
		"包": "ㄅㄠ", "喜": "ㄒㄧˇ", "宴": "ㄧㄢˋ", "新": "ㄒㄧㄣ", "娘": "ㄋㄧㄤˊ",
		"嫁": "ㄐㄧㄚˋ", "衣": "ㄧ", "胭": "ㄧㄢ", "脂": "ㄓ", "絹": "ㄐㄩㄢˋ",
		"扇": "ㄕㄢˋ", "彩": "ㄘㄞˇ", "帶": "ㄉㄞˋ", "筆": "ㄅㄧˇ", "尖": "ㄐㄧㄢ",
		"巾": "ㄐㄧㄣ", "街": "ㄐㄧㄝ", "稻": "ㄉㄠˋ", "草": "ㄘㄠˇ", "堆": "ㄉㄨㄟ",
		"平": "ㄆㄧㄥˊ", "安": "ㄢ", "符": "ㄈㄨˊ", "迎": "ㄧㄥˊ", "親": "ㄑㄧㄣ",
		"隊": "ㄉㄨㄟˋ", "戲": "ㄒㄧˋ", "袋": "ㄉㄞˋ", "回": "ㄏㄨㄟˊ", "眸": "ㄇㄡˊ",
		"打": "ㄉㄚˇ", "臺": "ㄊㄞˊ", "斷": "ㄉㄨㄢˋ", "裂": "ㄌㄧㄝˋ", "失": "ㄕ",
		"蹤": "ㄗㄨㄥ", "爐": "ㄌㄨˊ", "冒": "ㄇㄠˋ", "小": "ㄒㄧㄠˇ", "深": "ㄕㄣ",
		"河": "ㄏㄜˊ", "面": "ㄇㄧㄢˋ", "倒": "ㄉㄠˋ", "鑼": "ㄌㄨㄛˊ", "齊": "ㄑㄧˊ",
		"鳴": "ㄇㄧㄥˊ", "刀": "ㄉㄠ", "針": "ㄓㄣ", "棉": "ㄇㄧㄢˊ", "紗": "ㄕㄚ",
		"絨": "ㄖㄨㄥˊ", "旗": "ㄑㄧˊ", "裙": "ㄑㄩㄣˊ", "褲": "ㄎㄨˋ", "帽": "ㄇㄠˋ",
		"釦": "ㄎㄡˋ", "襪": "ㄨㄚˋ", "頭": "ㄊㄡˊ", "臉": "ㄌㄧㄢˇ", "眉": "ㄇㄟˊ",
		"眼": "ㄧㄢˇ", "鼻": "ㄅㄧˊ", "嘴": "ㄗㄨㄟˇ", "髮": "ㄈㄚˇ", "手": "ㄕㄡˇ",
		"腳": "ㄐㄧㄠˇ", "指": "ㄓˇ", "心": "ㄒㄧㄣ", "淚": "ㄌㄟˋ", "笑": "ㄒㄧㄠˋ",
		"怕": "ㄆㄚˋ", "驚": "ㄐㄧㄥ", "夢": "ㄇㄥˋ", "醒": "ㄒㄧㄥˇ", "魂": "ㄏㄨㄣˊ",
		"鬼": "ㄍㄨㄟˇ",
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
const OPENING_CROWD := 20
const REFILL_THRESHOLD := 24
const WorldLexicon := preload("res://scripts/world_lexicon.gd")
const NORMAL_LIMIT := 26
const BURST_SIZE := 6
const BURST_INTERVAL := 0.32
const BURST_SECONDS := 6.0
const SAMPLE_WINDOW := 10
const OPENING_FACTOR := 0.85
const SAVE_AFTER := 8
const QUEUE_LIMIT := NORMAL_LIMIT + BURST_SIZE
const MAX_HP := 5
const STRIKE_SECONDS := 0.5
const HEAL_KILLS := 50
var heal_progress := 0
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
var clock := 0.0
var next_burst_after := 12.0
var completed_words := 0
var rate := 0.85 # 有牌可打時，每秒完成的實體鍵數，含讀牌與修正的時間。
var measured_rate := 0.0
var has_history := false
var active_seconds := 0.0
var mean_keys := 3.5
var _kill_interval := 1.6
var _last_kill := -1.0


static var _common_bank := {}


static func common_bank() -> Dictionary:
	if _common_bank.is_empty():
		for sound: String in WorldLexicon.COMMON_GLYPHS:
			for glyph in WorldLexicon.COMMON_GLYPHS[sound]:
				assert(not _common_bank.has(glyph))
				_common_bank[glyph] = ReadingRules.resolve(glyph, sound, true)
		_common_bank.make_read_only()
	return _common_bank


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
		rate = OPENING_FACTOR * remembered_rate
	bosses_only = world == Campaign.STAGES[Campaign.FINAL_STAGE].world
	if bosses_only:
		# 依既有屍潮讀音合併四區單字；不拆終戰長文，也不重複加權同一個字。
		for district in CHARACTERS.size():
			bank.merge(_character_bank(district))
	else:
		bank = _character_bank(world)
	# 主題字與通用字去重。首輪每三題預排一個主題字，首鍵衝突時由選牌器順延。
	var themed := bank.keys()
	var general := []
	for glyph: String in common_bank():
		if not bank.has(glyph):
			general.append(glyph)
	bank.merge(common_bank())
	themed.shuffle()
	general.shuffle()
	while not themed.is_empty() or not general.is_empty():
		if not themed.is_empty():
			deck.append(themed.pop_back())
		for i in 2:
			if not general.is_empty():
				deck.append(general.pop_back())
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
	for enemy in enemies:
		if enemy.slot < 0 and enemy.side == side:
			# 跟進怪走過半程後，起點已可容納下一隻。
			if id > 10 and enemy.get("follow_progress", 0.0) >= 0.5:
				continue
			occupied[enemy.berth] = true
	# 先補每側的六個遠景位置，再向中景加排。不同排錯開橫向起點。
	var start := floori((id - 1) / 2.0) % REAR_X.size()
	for i in QUEUE_LIMIT:
		var berth := i - i % REAR_X.size() + (start + i) % REAR_X.size()
		if not occupied.has(berth):
			return berth
	return QUEUE_LIMIT


static func waiting_x(enemy: Dictionary, now: float) -> float:
	if enemy.has("plaza_mark"):
		return enemy.plaza_mark.x
	var age := now - float(enemy.entry_time)
	var berth := int(enemy.berth)
	var wing := float(REAR_X[berth % REAR_X.size()]) + 0.034 * (floori(berth / float(REAR_X.size())) % 2)
	var side := int(enemy.side)
	var arrival := (0.038 if enemy.id <= 10 else 0.012) * (1.0 - smoothstep(0.0, 4.0, age))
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
	if enemy.has("follow_slot"):
		start = lerpf(start, enemy.follow_lane, smoothstep(0.0, 1.0, enemy.follow_progress))
	var duration := arrival_budget(enemy, enemies)
	var best := -1.0
	var lowest_cost := INF
	var front := enemies.filter(func(e: Dictionary) -> bool: return e.slot >= 0)
	for end: float in candidates:
		var span := absf(end - start)
		if span > 0.26 or (enemy.has("follow_slot") and absf(end - enemy.follow_lane) > 0.15):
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
	next_spawn = now + (clampf(0.24 / rate, 0.10, 0.24) if id <= 10 else _refill_delay(live_count))


func _refill_delay(live_count: int) -> float:
	if live_count < OPENING_CROWD:
		return 0.16
	if live_count < REFILL_THRESHOLD:
		return clampf(_kill_interval * 0.24, 0.12, 0.40)
	if live_count < NORMAL_LIMIT:
		return clampf(_kill_interval * 0.72, 0.24, 1.4)
	return INF


func refill_after_kill(now: float, live_count: int) -> void:
	# 密度只跟隨實際擊殺節奏。爆發期間保留原本的六隻增援時序。
	if _last_kill >= 0.0:
		_kill_interval = lerpf(_kill_interval, clampf(now - _last_kill, 0.1, 4.0), 0.30)
	_last_kill = now
	if burst_left == 0:
		next_spawn = minf(next_spawn, now + _refill_delay(live_count))


func note_key(accepted: bool) -> void:
	if accepted:
		_correct += 1
	else:
		_wrong += 1


func load_factor(now: float) -> float:
	if now < _recovery_until:
		return 0.8
	if now < burst_until:
		return 1.05
	if now < 20:
		return OPENING_FACTOR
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
	elif _slow_words == 1 and sample < rate * 0.4:
		# 速度落差很大時，打完整字才放慢下一張，避免首鍵就改變本次撲擊。
		action = "ease"
		rate = maxf(0.18, sample * 0.95)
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
			rate = maxf(rate, minf(rate + 0.12, pace * OPENING_FACTOR))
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


func earn_heal(hp: int) -> bool:
	if hp >= MAX_HP:
		heal_progress = 0
		return false
	heal_progress += 1
	if heal_progress < HEAL_KILLS:
		return false
	heal_progress = 0
	return true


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
	# 開場四張牌維持景深，首殺後縮短後續補位的空檔。
	var margin := 2.90 if completed_words == 0 else 0.75
	if clock < burst_until:
		margin = 0.35
	var seconds := margin + workload / rate * (0.70 if clock < burst_until else 1.0)
	return maxf(travel_seconds(elite), seconds / ELITE_SPEED if elite else seconds)


func _attack_order(enemies: Array) -> Array:
	var visible := enemies.filter(func(e: Dictionary) -> bool: return e.slot >= 0)
	visible.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return a.seconds_left < b.seconds_left)
	return visible


func _front_rate() -> float:
	return maxf(rate, minf(measured_rate, rate * 1.18)) if clock < burst_until else rate


# 一條亮牌路線只留一名跟進者。尚未接手前無字牌、無攻擊倒數。
func assign_followers(enemies: Array, ready_before: float) -> void:
	var lanes := {}
	var occupied := []
	var pool := []
	for enemy in enemies:
		if enemy.slot >= 0:
			lanes[enemy.slot] = enemy.route_to
		elif enemy.has("follow_slot"):
			occupied.append(enemy.follow_slot)
		elif enemy.entry_time <= ready_before:
			pool.append(enemy)
	if lanes.size() < FRONT_SLOTS or occupied.size() == FRONT_SLOTS:
		return
	for slot in occupied:
		lanes.erase(slot)
	for slot in lanes:
		var best := -1
		var cost := INF
		for i in pool.size():
			var distance := absf(waiting_x(pool[i], clock) - lanes[slot])
			# 等待順序也計入成本，避免兩翼或大型怪一直排不到。
			var score := distance + 0.055 * i
			if score < cost:
				cost = score
				best = i
		if best < 0:
			break
		var next: Dictionary = pool.pop_at(best)
		next.follow_slot = slot
		next.follow_lane = lanes[slot]
		next.follow_progress = 0.0


func advance_follower(enemy: Dictionary, delta: float) -> void:
	var rush := clampf(burst_until - (clock - delta), 0.0, delta)
	var duration := clampf(8.0 / rate, 3.4, 7.0)
	enemy.follow_progress = minf(1.0, enemy.follow_progress + (delta + rush) / duration)


func follow_up(enemies: Array) -> void:
	reserve_time(enemies, "follow")


func press_front(enemies: Array) -> void:
	# 首隻增援到場就壓縮前排空檔。只改剩餘時間，不移動腳底或重置攻擊預告。
	reserve_time(enemies, "surge")


func reserve_time(enemies: Array, reason: String = "refill") -> void:
	var surge := clock < burst_until
	var budget := 0.50 if surge else 0.80
	var first := true
	# 只在換牌、增援或受傷時排定攻擊，不依輸入進度更動倒數。
	var speed := _front_rate()
	for enemy in _attack_order(enemies):
		var remaining := int(enemy.key_count)
		# 增援時後三隻縮短跟進間隔，輪到出手時仍保留完整首鍵反應時間。
		var spacing := 0.48 if surge else 0.78
		budget += remaining / speed * (1.0 if first or reason == "hit" else spacing)
		budget = maxf(budget, 3.6 if reason == "hit" else 2.35)
		first = false
		if reason == "surge":
			enemy.seconds_left = minf(enemy.seconds_left, budget)
			budget = enemy.seconds_left
			continue
		# 必須完成整字才換手。依下一張的完整鍵數一次安排出手時間。
		if reason == "follow" and clock - _last_hit > 3.0:
			enemy.seconds_left = minf(enemy.seconds_left, budget + (0.35 if surge else 0.60))
		# 一旦出現正式攻擊預告，補位不能讓紅牌突然消失。
		if reason == "refill" and enemy.seconds_left <= 1.25:
			continue
		if recorder and budget > enemy.seconds_left:
			recorder.extended(budget - enemy.seconds_left, "refill" if reason == "follow" else reason)
		enemy.seconds_left = maxf(enemy.seconds_left, budget)
