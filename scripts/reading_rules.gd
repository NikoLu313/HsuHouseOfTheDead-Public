extends RefCounted

# 第一個音供提示，其他音兼容既有輸入。只收可跨語境共用的字音。
# 「長」「行」等須看詞義的字保留原句標音，不能把各種讀法合併。
const COMMON := {
	"潛": "ㄑㄧㄢˊ/ㄑㄧㄢˇ",
	"波": "ㄅㄛ/ㄆㄛ",
	"爪": "ㄓㄨㄚˇ/ㄓㄠˇ",
	"血": "ㄒㄧㄝˇ/ㄒㄩㄝˋ",
	"熄": "ㄒㄧˊ/ㄒㄧ",
	"夾": "ㄐㄧㄚˊ/ㄐㄧㄚ",
	"穴": "ㄒㄩㄝˋ/ㄒㄩㄝˊ",
}

# 詞內位置從 0 起算。整句先套用詞，再切成雙牌，避免跨牌的詞失去語境。
const IN_WORD := {
	"耳朵": [1, "ㄉㄨㄛˇ/˙ㄉㄨㄛ"],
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
		# 整句切牌前辨認量詞。保留「個人」「個性」及屍潮單字的本音。
		if not standalone and text[i] == "個" and i > 0 and text[i - 1] in "一二兩三四五六七八九十百千萬幾每這那哪整半多了":
			_expand(syllables, i, "ㄍㄜˋ/˙ㄍㄜ")
		if COMMON.has(text[i]):
			_expand(syllables, i, COMMON[text[i]])
	if not standalone:
		# 先讀整句下一字的主音，再切雙牌。保留一聲提示及「第一」的序數讀法。
		for i in range(text.length() - 1):
			if text[i] != "一" or syllables[i] != "ㄧ" or (i > 0 and text[i-1] == "第"):
				continue
			var following := syllables[i+1].get_slice("/", 0)
			if following.begins_with("˙") or following.ends_with("˙"):
				continue
			syllables[i] = "ㄧ/ㄧˊ" if following.ends_with("ˋ") else "ㄧ/ㄧˋ"
	return " ".join(syllables)


static func _expand(syllables: PackedStringArray, index: int, options: String) -> void:
	# 句中明列的 / 組合優先。原標音不在這組讀法裡，也不強行覆蓋。
	if syllables[index] in options.split("/"):
		syllables[index] = options
