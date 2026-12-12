extends Control

const LevelGame := preload("res://scripts/level_game.gd")
const Campaign := preload("res://scripts/campaign.gd")
const MECH_BOARDING := preload("res://assets/boss/press_boarding.jpg")
const MECH_REVEAL := preload("res://assets/boss/press_reveal.jpg")

var stamped := 0
var drop_time := 0.0

@onready var clock: Label = $HealthPanel/Box/DepartureClock


func _ready() -> void:
	get_parent_control().resized.connect(_size_frame)
	visibility_changed.connect(_size_frame)
	_size_frame()


func _size_frame() -> void:
	size = get_parent_control().size
	# 超寬或直式視窗保留完整臉部構圖。
	var frame_size := Vector2(minf(size.x, size.y * 1.9), minf(size.y, size.x / 1.45))
	%Frame.size = frame_size
	%Frame.position = ((size - frame_size) * 0.5).round()
	%Portrait.pivot_offset = frame_size * 0.5


func present(game: LevelGame) -> void:
	var duel: Dictionary = Campaign.BOSSES[game.boss_id]
	%Health.max_value = game.BOSS_MAX_HP
	%Health.value = game.boss_hp
	%HealthCount.text = "%d / %d" % [game.boss_hp, game.BOSS_MAX_HP]
	var taking_input := game.boss_phase == "word"
	clock.visible = game.midnight_master
	%Challenge.offset_left = -380.0
	%Challenge.offset_right = 380.0
	%OtherCards.visible = taking_input
	%Challenge.offset_top = -208.0 if taking_input else -174.0
	_sync_type_case(game)
	%IntroArt.visible = false
	%Ticket.visible = game.boss_id == "final_press" and game.boss_hp == 0
	if %OtherCards.visible:
		if game.boss_cards.size() == 2:
			%OtherCards.text = "第 %d／4 句　　%s" % [game.passage_line + 1, _cards_text(game)]
		else:
			var line := game.BOSS_MAX_HP - game.boss_hp + 1
			%OtherCards.text = "第 %d／%d 句" % [line, game.passage.size()]
			if line < game.passage.size():
				%OtherCards.text += "　　下句　" + str(game.passage[line][0])
	$HealthPanel/Box/Row/Name.text = ("終戰 %d/3　" % (game.boss_form + 1) if game.final_encounter else "") + game.boss_name()
	$HealthPanel.visible = game.boss_phase != "intro" or game.midnight_master
	%Challenge.visible = taking_input
	%Result.visible = not taking_input
	match game.boss_phase:
		"intro":
			%Portrait.texture = duel.stance
			%EffectText.text = duel.intro
			%EffectText.modulate = Color("ffda90")
		"word":
			%Portrait.texture = duel.stance
			var word: String = game.boss_target.word
			var index: int = game.boss_target.char_index
			%Done.text = word.left(index)
			%Current.text = word.substr(index, 1)
			%Remaining.text = word.substr(index + 1)
		"hurt":
			%Portrait.texture = duel.hit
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
			var key: String = game.keys_for_enemy(card)[0].to_upper()
			var heading := "▶ 鎖定" if game.target_id == 0 and is_same(card, game.boss_target) else "[%s]" % key
			labels.append(heading + " " + card.word.substr(card.char_index))
	return "　　 ".join(labels)


func _printshop_intro(game: LevelGame, progress: float) -> void:
	%IntroArt.show()
	var start: Texture2D
	var caption: String
	var fade_at := 0.58
	match game.boss_form:
		0:
			start = Campaign.STAGES[Campaign.FINAL_STAGE].picture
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
			var elapsed := game.boss_time_limit - seconds
			var fraction := clampf(seconds / game.boss_time_limit, 0.0, 1.0)
			zoom = 1.016 + 0.046 * (1.0 - fraction) + 0.004 * sin(elapsed * 2.8)
			shift.y = 1.8 * sin(elapsed * 2.8)
			%Countdown.value = fraction * 100.0
			var clock_color := Color("ff947f") if seconds <= 3.0 else Color.WHITE
			%Time.modulate = clock_color
			%Countdown.modulate = clock_color
			%Time.text = "本句　%.1f 秒" % (ceilf(seconds * 10.0) / 10.0)
		"hurt":
			var recoil := minf(1.0, game.boss_phase_left / game.BOSS_HURT_TIME)
			if %Ticket.visible:
				var printed := smoothstep(0.15, 0.75, 1.0 - game.boss_phase_left / 1.8)
				%Ticket.modulate.a = printed
				%Ticket.offset_top = lerpf(24.0, 70.0, printed)
				%Ticket.offset_bottom = %Ticket.offset_top + 72.0
			zoom = 1.018 + 0.105 * recoil
			shift = Vector2(13 * sin((1.0 - recoil) * 15.0), 8.0) * recoil
		"bite":
			var elapsed := 1.0 - game.boss_phase_left / game.BOSS_BITE_TIME
			var lunge := smoothstep(0.0, 0.34, elapsed)
			zoom = 1.02 + 0.19 * lunge - 0.05 * smoothstep(0.65, 1.0, elapsed)
			shift = Vector2(sin(elapsed * 30.0) * 9.0, -10.0) * lunge * (1.0 - elapsed)
	%Portrait.scale = Vector2.ONE * zoom
	%Portrait.position = shift.round()

	if game.midnight_master:
		var seconds := ceili(game.boss_time_left)
		if game.boss_phase == "intro":
			var progress := 1.0 - game.boss_phase_left / game.intro_duration()
			clock.text = "00 : 00" if progress >= 0.76 else "23 : %02d" % (56 + mini(3, int(progress * 6.0)))
		elif seconds > 0 and game.boss_phase == "word":
			clock.text = "23 : 59 : %02d" % (60 - seconds)
		else:
			clock.text = "00 : 00"
