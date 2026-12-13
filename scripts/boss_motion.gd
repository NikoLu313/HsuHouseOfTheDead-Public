extends RefCounted

const Model := preload("res://scripts/level_game.gd")
const Paper := preload("res://scripts/paper_duel.gd")
const TEMPLATE := preload("res://assets/boss/duel.gdshader")
const JOINT_MAPS := {
	"ticket_maw": preload("res://assets/boss/ticket_parts.svg"),
	"signal_chief": preload("res://assets/boss/signal_parts.svg"),
	"countess": preload("res://assets/boss/countess_fingers.svg"),
	"blood_duke": preload("res://assets/boss/duke_spurs.svg"),
	"type_picker": preload("res://assets/boss/picker_flags.svg"),
	"four_arm": preload("res://assets/boss/arm_flags.svg"),
	"final_press": preload("res://assets/boss/press_wheel.svg"),
}
const DEFAULT_ROLE := "#define TICKET_MAW"
const PULSE_TIME := 0.32
const PREVIEW_IDLE := 4.0
const PREVIEW_WORD := PREVIEW_IDLE + 3.0

# 只共用編譯後的 shader。對戰與設定集各有自己的材質和時間。
static var _shaders := {}
var material := ShaderMaterial.new()
var _id := ""
var _clock := 0.0
var _count := 0
var _pulse_left := 0.0
var _left := 0.0
var _right := 0.0


static func shader_for(id: String) -> Shader:
	if id in Paper.ROLES:
		return Paper.ART
	if id == "ticket_maw":
		return TEMPLATE
	if not _shaders.has(id):
		var shader := Shader.new()
		shader.code = TEMPLATE.code.replace(DEFAULT_ROLE, "#define " + id.to_upper())
		_shaders[id] = shader
	return _shaders[id]


func _select(id: String) -> void:
	if id == _id:
		return
	_id = id
	material = ShaderMaterial.new()
	material.shader = shader_for(id)
	if id == "shadow_cutter":
		material.set_shader_parameter("screen_fibres", preload("res://assets/boss/screen_fibres.png"))
	elif id == "midnight_master":
		material.set_shader_parameter("dial_fractures", preload("res://assets/boss/dial_fractures.png"))
	if id in JOINT_MAPS:
		material.set_shader_parameter("joint_map", JOINT_MAPS[id])
		material.set_shader_parameter("art", Model.Campaign.BOSSES[id].stance)
	if id in Paper.ROLES:
		material.set_shader_parameter("inscription", Paper.NAME_SLIP)
		material.set_shader_parameter("role", Paper.ROLES.find(id))
		if id in Paper.PIECES:
			material.set_shader_parameter("paper_piece", Paper.PIECES[id])


func present(game: Model, mode: int, delta: float) -> void:
	_select(game.boss_id)
	var phase := game.boss_phase
	var elapsed := 0.0
	match phase:
		"intro":
			elapsed = game.intro_duration() - game.boss_phase_left
			_clock = elapsed
		"word":
			# 午夜站長與沉錨船長會加秒，避免倒帶待機動作。
			_clock += delta
			elapsed = game.boss_time_limit - game.boss_time_left
		"hurt":
			var duration := 1.8 if _id == "final_press" and game.boss_hp == 0 else Model.BOSS_HURT_TIME
			elapsed = duration - game.boss_phase_left
		"bite":
			elapsed = Model.BOSS_BITE_TIME - game.boss_phase_left

	var count := 0
	var total := 0
	for card in game.boss_cards:
		count += int(card.char_index)
		total += card.word.length()
	if phase == "word" and count > _count:
		_pulse_left = PULSE_TIME
	elif phase != "word":
		_pulse_left = 0.0
	_count = count
	_pulse_left = maxf(_pulse_left - delta, 0.0)
	# 同句逾時保留已完成的那一側，下一句與重試都歸零。
	if game.boss_cards.size() == 2 and phase in ["word", "bite"]:
		var a: Dictionary = game.boss_cards[0]
		var b: Dictionary = game.boss_cards[1]
		_left = minf(_left + delta * 5.0, 1.0) if a.char_index == a.word.length() else 0.0
		_right = minf(_right + delta * 5.0, 1.0) if b.char_index == b.word.length() else 0.0
	else:
		_left = 0.0
		_right = 0.0
	var pulse := smoothstep(0.0, PULSE_TIME, _pulse_left)
	# 最後一字的票長隨滾輪收進去。這裡只內插立繪，不更動已打字數。
	var feed := maxf(0.0, float(count) - pulse) if _id == "ticket_maw" else float(count)
	_pose(phase, elapsed, game.boss_time_left, Model.BOSS_MAX_HP - game.boss_hp, mode,
			_clock, pulse, feed / maxi(total, 1))


func preview(id: String, phase: String, elapsed: float, mode: int, cycle: int = 0) -> void:
	_select(id)
	# 設定集示範先打左牌，展示時不碰戰鬥狀態與抽題亂數。
	_left = smoothstep(2.1, 2.3, elapsed) if phase == "word" and id == "four_arm" else 0.0
	var flash := 0.0
	if phase == "word":
		flash = 1.0 - smoothstep(0.0, PULSE_TIME, absf(elapsed - 2.1))
	var remaining := PREVIEW_WORD - elapsed
	var progress := 0.5 if elapsed >= 2.1 else 0.0
	if id == "ticket_maw":
		progress *= 1.0 - flash
	# 這兩位首領的傷痕留到下一輪待機，第四次受擊後回到完整立繪。
	var hits := cycle % Model.BOSS_MAX_HP if id in ["midnight_master", "shadow_cutter"] else 0
	if phase == "hurt":
		hits += 1
	_pose(phase, elapsed, remaining, hits, mode, elapsed, flash, progress)
	if id == "midnight_master" and mode == 0:
		material.set_shader_parameter("remaining", ceilf(remaining) if remaining < 3.0 else PREVIEW_WORD)


func _pose(phase: String, elapsed: float, remaining: float, hits: int, mode: int,
		clock: float, pulse: float, progress: float) -> void:
	var stance := phase in ["word", "intro"]
	var warning := 1.0 - smoothstep(0.6, 3.0, remaining) if phase == "word" else 0.0
	var recoil := 0.0
	var lunge := 0.0
	if phase == "bite":
		lunge = smoothstep(0.0, 0.24, elapsed) * (1.0 - smoothstep(0.52, 0.90, elapsed))
		warning = 1.0 - smoothstep(0.0, 0.32, elapsed)
	elif phase == "hurt":
		recoil = 1.0 - smoothstep(0.06, Model.BOSS_HURT_TIME, elapsed)
	material.set_shader_parameter("clock_s", clock if mode > 0 else 0.0)
	material.set_shader_parameter("movement", mode * 0.5 if stance else 0.0)
	material.set_shader_parameter("pulse", pulse)
	material.set_shader_parameter("warning", warning)
	material.set_shader_parameter("recoil", recoil)
	material.set_shader_parameter("lunge", lunge)
	material.set_shader_parameter("damage", float(hits) - recoil)
	if _id in Paper.ROLES:
		Paper.pose(material, phase, elapsed, mode)
	else:
		material.set_shader_parameter("posing", stance)
		material.set_shader_parameter("remaining", remaining if phase == "word" else 0.0)
		material.set_shader_parameter("progress", progress)
		material.set_shader_parameter("left_done", smoothstep(0.0, 1.0, _left))
		material.set_shader_parameter("right_done", smoothstep(0.0, 1.0, _right))
