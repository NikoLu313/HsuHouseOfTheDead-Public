extends Control

const LevelGame := preload("res://scripts/level_game.gd")
const Campaign := preload("res://scripts/campaign.gd")
const BossMotion := preload("res://scripts/boss_motion.gd")
const Fragments := preload("res://scripts/boss_fragments.gd")
const Scenery := preload("res://scripts/scenery_motion.gd")
var printshop := Scenery.preview()
var scenery_time := 0.0
var motion := 2
var performance := BossMotion.new()
var fragments := Fragments.new()
const MECH_BOARDING := preload("res://assets/boss/press_boarding.jpg")
const MECH_REVEAL := preload("res://assets/boss/press_reveal.jpg")

var stamped := 0
var drop_time := 0.0
var _portrait_id := ""

@onready var clock: Label = $HealthPanel/Box/DepartureClock


func _ready() -> void:
	%Frame.add_child(fragments)
	Scenery.select(printshop, Campaign.FINAL_STAGE)
	get_parent_control().resized.connect(_size_frame)
	visibility_changed.connect(_size_frame)
	_size_frame()


func _size_frame() -> void:
	size = get_parent_control().size
	# 輸入列上方保留 4 px。矮窗減少題框內的空白，長句仍可按內容向上長。
	var room := clampf((size.y - 550.0) / 130.0, 0.0, 1.0)
	%Challenge/Box.add_theme_constant_override("separation", roundi(lerpf(2, 6, room)))
	%Challenge.offset_top = -100.0 - roundf(lerpf(80, 108, room))
	# 超寬或直式視窗保留完整臉部構圖。
	var frame_size := Vector2(minf(size.x, size.y * 1.9), minf(size.y, size.x / 1.45))
	var origin := (size - frame_size) * 0.5
	# 大公的眼睛與寶石要同時落在血條和詞牌之間。塔燈則要避開暫停鍵。
	if _portrait_id == "blood_duke":
		var bottom: float = size.y + %Challenge.offset_top - 6.0
		var scale_px := minf(size.x / 960.0, (bottom - 81.0) / (456.0 - 115.0))
		frame_size = Vector2(960, 600) * scale_px
		origin = Vector2((size.x - frame_size.x) * 0.5, minf((size.y - frame_size.y) * 0.5, bottom - 456.0 * scale_px))
	elif _portrait_id == "lamp_keeper":
		frame_size = Vector2(960, 600) * minf(size.x / 960.0, size.y / 600.0)
		origin = Vector2((size.x - frame_size.x) * 0.5, maxf(37.0, (size.y - frame_size.y) * 0.5))
	$Surround.visible = not size.is_equal_approx(frame_size) or not origin.is_zero_approx()
	%Frame.size = frame_size
	%Frame.position = origin.round()
	%Portrait.pivot_offset = frame_size * 0.5
	fragments.size = frame_size


func present(game: LevelGame) -> void:
	var duel: Dictionary = Campaign.BOSSES[game.boss_id]
	if _portrait_id != game.boss_id:
		_portrait_id = game.boss_id
		_size_frame()
	$Surround.texture = Campaign.STAGES[game.stage_index].picture
	%Health.max_value = game.BOSS_MAX_HP
	%Health.value = game.boss_hp
	%HealthCount.text = "%d / %d" % [game.boss_hp, game.BOSS_MAX_HP]
	var taking_input := game.boss_phase == "word"
	clock.visible = game.midnight_master
	_sync_type_case(game)
	%IntroArt.visible = false
	%Ticket.visible = game.boss_id == "final_press" and game.boss_hp == 0
	$HealthPanel/Box/Row/Class.text = "終戰 %d/%d" % [game.boss_form + 1, Campaign.FINAL_FORMS.size()] if game.final_encounter else "BOSS"
	$HealthPanel/Box/Row/Name.text = game.boss_name()
	$HealthPanel.visible = game.boss_phase != "intro" or game.midnight_master
	%Challenge.visible = taking_input
	%Result.visible = not taking_input
	%Recap.visible = game.boss_phase == "hurt" and game.boss_hp == 0
	match game.boss_phase:
		"intro":
			%Portrait.texture = duel.stance
			%EffectText.text = duel.intro
			%EffectText.modulate = Color("ffda90")
		"word":
			%Portrait.texture = duel.stance
			%OtherCards.text = "第 %d／%d 句" % [game.passage_line + 1, game.passage.size()]
			if game.boss_cards.size() == 2:
				%OtherCards.text += "　　" + _cards_text(game)
			# 正篇只回看前一句，練習可預讀下一句。
			var preview := game.story_route.is_empty()
			var adjacent := game.passage_line + (1 if preview else -1)
			%Context.visible = adjacent >= 0 and adjacent < game.passage.size()
			if %Context.visible:
				%Context.text = ("下句　" if preview else "上句　") + game.passage[adjacent][0]
			var word: String = game.boss_target.word
			var index: int = game.boss_target.char_index
			%Done.text = word.left(index)
			%Current.text = word.substr(index, 1)
			%Remaining.text = word.substr(index + 1)
		"hurt":
			%Portrait.texture = duel.hit
			if %Recap.visible:
				# 依原文合句，四臂先打右牌也不改變閱讀順序。
				var lines := PackedStringArray()
				for line in game.passage:
					lines.append(line[0])
				%Recap.text = "\n".join(lines)
			%EffectText.text = duel.finish if game.boss_hp == 0 else duel.recoil
			%EffectText.modulate = Color("ffda90")
		"bite":
			%Portrait.texture = duel.attack
			%EffectText.text = duel.attack_name + "　體力 −1"
			%EffectText.modulate = Color("ff9c83")
	animate(game)


func _sync_type_case(game: LevelGame) -> void:
	%TypeCase.visible = game.boss_id == "type_picker" and game.boss_phase in ["word", "hurt"]
	if not %TypeCase.visible:
		stamped = 0
		return
	var count: int = game.boss_target.char_index
	if count > stamped:
		drop_time = 0.18
	stamped = count
	var tiles: int = %TypeCase.get_child_count()
	var first := maxi(0, count - tiles)
	for i in %TypeCase.get_child_count():
		var stamp: Label = %TypeCase.get_child(i).get_child(0)
		stamp.text = game.boss_target.word.substr(first + i, 1) if first + i < count else "·"
		stamp.position.y = 0.0


func _cards_text(game: LevelGame) -> String:
	var labels := PackedStringArray()
	for i in game.boss_cards.size():
		var card: Dictionary = game.boss_cards[i]
		if i == 1 and game.second_card_delay > 0.0:
			labels.append("另一臂遞牌中…")
		elif card.char_index == card.word.length():
			labels.append("✓ " + card.word)
		else:
			var heading := "▶ 鎖定" if game.target_id == 0 and is_same(card, game.boss_target) else "[%s]" % game.initial_hint(card)
			labels.append(heading + " " + card.word.substr(card.char_index))
	return "　　 ".join(labels)


func _printshop_intro(game: LevelGame, progress: float) -> void:
	%IntroArt.show()
	%IntroArt.material = printshop if game.boss_form == 0 else null
	var start: Texture2D
	var caption: String
	var fade_at := 0.58
	match game.boss_form:
		0:
			start = Campaign.STAGES[Campaign.FINAL_STAGE].picture
			Scenery.advance(printshop, motion, scenery_time)
			caption = "校樣室　／　最後一枚鉛字"
		1:
			start = Campaign.BOSSES.type_picker.hit
			caption = "老人背後的字盤彈開，兩條排字尺展成手臂"
		2:
			if progress < 0.45:
				start = MECH_BOARDING
				caption = "老人鑽進印床胸口，拉下雙桿"
			else:
				start = MECH_REVEAL
				caption = "終印機甲　／　飛輪啟動"
			fade_at = 0.88
	%IntroArt.texture = start
	%IntroArt.modulate.a = 1.0 - smoothstep(fade_at - 0.15, fade_at, progress)
	%EffectText.text = caption if progress < fade_at else Campaign.BOSSES[game.boss_id].intro


func animate(game: LevelGame, delta: float = 0.0) -> void:
	if %TypeCase.visible and stamped > 0:
		drop_time = maxf(0.0, drop_time - delta)
		var stamp: Label = %TypeCase.get_child(mini(stamped, %TypeCase.get_child_count()) - 1).get_child(0)
		stamp.position.y = -20.0 * pow(drop_time / 0.18, 2)
	var zoom := 1.0
	var shift := Vector2.ZERO
	modulate.a = 1.0
	match game.boss_phase:
		"intro":
			var progress := 1.0 - game.boss_phase_left / game.intro_duration()
			zoom = lerpf(1.10, 1.016, smoothstep(0.15, 1.0, progress))
			if game.final_encounter:
				_printshop_intro(game, progress)
				modulate.a = smoothstep(0.0, 0.12, progress)
		"word":
			var seconds := game.boss_time_left
			var fraction := clampf(seconds / game.boss_time_limit, 0.0, 1.0)
			# 貼臉後穩住鏡頭，讓臉和道具自己動。最後三秒才加速推近。
			# 船長首字補兩秒，鏡頭若跟著剩餘比例走，打字瞬間整幅畫會退一小步。
			var approach := 0.0 if game.boss_id == "anchor_captain" else 0.018 * (1.0 - fraction)
			zoom = 1.016 + motion * 0.5 * (approach + 0.046 * (1.0 - smoothstep(0.0, 3.0, seconds)))
			%Countdown.value = fraction * 100.0
			var clock_color := Color("ff947f") if seconds <= 3.0 else Color.WHITE
			%Time.modulate = clock_color
			%Countdown.modulate = clock_color
			%Time.text = "本句　%.1f 秒" % (ceilf(seconds * 10.0) / 10.0)
		"hurt":
			var recoil := minf(1.0, game.boss_phase_left / game.BOSS_HURT_TIME)
			if %Ticket.visible:
				var printed := smoothstep(0.15, 0.75, 1.0 - game.boss_phase_left / 1.8)
				# 矮視窗縮短出票距離，車票與四句回顧之間留 12 像素。
				var room: float = size.y * 0.5 + %Result.offset_bottom - %Result.get_combined_minimum_size().y
				var stop := minf(70.0, room - 72.0 - 12.0)
				%Ticket.modulate.a = printed
				%Ticket.offset_top = lerpf(24.0, stop, printed)
				%Ticket.offset_bottom = %Ticket.offset_top + 72.0
			zoom = 1.018 + 0.105 * recoil
			shift = Vector2(13 * sin((1.0 - recoil) * 15.0), 8.0) * recoil
			if game.boss_id == "countess":
				# 伯爵夫人以銀器飛散與橫向退讓表現受擊，不讓鏡頭再上下彈。
				zoom = 1.018 + 0.024 * recoil
				shift.y = 0.0
		"bite":
			var elapsed := 1.0 - game.boss_phase_left / game.BOSS_BITE_TIME
			var lunge := smoothstep(0.0, 0.34, elapsed)
			zoom = 1.02 + 0.19 * lunge - 0.05 * smoothstep(0.65, 1.0, elapsed)
			shift = Vector2(sin(elapsed * 30.0) * 9.0, -10.0) * lunge * (1.0 - elapsed)
	performance.present(game, motion, delta)
	if %Portrait.material != performance.material:
		%Portrait.material = performance.material
		if game.boss_id in ["blood_duke", "lamp_keeper"]:
			performance.material.set_shader_parameter("framed", true)
	if game.boss_id in ["blood_duke", "lamp_keeper"]:
		# 讀題固定鏡頭，避免倒數一到就把塔燈或胸針推出可見區。
		if game.boss_phase == "word":
			zoom = 1.0
		elif game.boss_phase == "intro":
			zoom = 1.0 + (zoom - 1.016)
	if motion < 2:
		shift = Vector2.ZERO
		if game.boss_phase in ["hurt", "bite"]:
			zoom = lerpf(1.016, zoom, motion * 0.35)
	%Portrait.scale = Vector2.ONE * zoom
	%Portrait.position = shift.round()
	fragments.present(game, motion, %Portrait)

	if game.midnight_master:
		var seconds := ceili(game.boss_time_left)
		if game.boss_phase == "intro":
			var progress := 1.0 - game.boss_phase_left / game.intro_duration()
			clock.text = "00 : 00" if progress >= 0.76 else "23 : %02d" % (56 + mini(3, int(progress * 6.0)))
		elif seconds > 0 and game.boss_phase == "word":
			clock.text = "23 : 59 : %02d" % (60 - seconds)
		else:
			clock.text = "00 : 00"
