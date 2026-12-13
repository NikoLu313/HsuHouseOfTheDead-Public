extends RefCounted

# 第一個音供提示，其他音兼容既有輸入。只收可跨語境共用的字音。
# 「長」「行」等須看詞義的字保留原句標音，不能把各種讀法合併。
const COMMON := {
	"波": "ㄅㄛ/ㄆㄛ",
	"爪": "ㄓㄨㄚˇ/ㄓㄠˇ",
	"血": "ㄒㄧㄝˇ/ㄒㄩㄝˋ",
	"熄": "ㄒㄧˊ/ㄒㄧ",
	"夾": "ㄐㄧㄚˊ/ㄐㄧㄚ",
	"穴": "ㄒㄩㄝˋ/ㄒㄩㄝˊ",
}

# 詞內位置從 0 起算。整句先套用詞，再切成雙牌，避免跨牌的詞失去語境。
const IN_WORD := {
	"廣播": [1, "ㄅㄛˋ/ㄅㄛ"],
	"玻璃": [1, "ㄌㄧˊ/˙ㄌㄧ"],
	"空白": [0, "ㄎㄨㄥˋ/ㄎㄨㄥ"],
	"空位": [0, "ㄎㄨㄥˋ/ㄎㄨㄥ"],
	"露出": [0, "ㄌㄡˋ/ㄌㄨˋ"],
	"轉動": [0, "ㄓㄨㄢˇ/ㄓㄨㄢˋ"],
	"帆布": [0, "ㄈㄢˊ/ㄈㄢ"],
	"燈芯": [1, "ㄒㄧㄣ/ㄒㄧㄣˋ"],
	"碼頭": [1, "˙ㄊㄡ/ㄊㄡˊ"],
	"霧氣": [1, "ㄑㄧˋ/˙ㄑㄧ"],
	"扶手": [1, "ㄕㄡˇ/˙ㄕㄡ"],
	"名字": [1, "˙ㄗ/ㄗˋ"],
	"搖晃": [1, "ㄏㄨㄤˋ/˙ㄏㄨㄤ"],
}


static func resolve(text: String, written: String, standalone: bool = false) -> String:
	var syllables := written.split(" ")
	if syllables.size() != text.length():
		# 保留異常資料供詞庫驗證指出原始字詞，不自行補字或截斷。
		return written
	if not standalone:
		for word: String in IN_WORD:
			var at := text.find(word)
			while at >= 0:
				var rule: Array = IN_WORD[word]
				_expand(syllables, at + int(rule[0]), rule[1])
				at = text.find(word, at + 1)
	for i in text.length():
		if COMMON.has(text[i]):
			_expand(syllables, i, COMMON[text[i]])
	return " ".join(syllables)


static func _expand(syllables: PackedStringArray, index: int, options: String) -> void:
	# 句中明列的 / 組合優先。原標音不在這組讀法裡，也不強行覆蓋。
	if syllables[index] in options.split("/"):
		syllables[index] = options
