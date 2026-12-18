extends Node

const LevelGame := preload("res://scripts/level_game.gd")
const Campaign := preload("res://scripts/campaign.gd")
const Save := preload("res://scripts/campaign_save.gd")
const HordeHistory := preload("res://scripts/horde_history.gd")
const HISTORY_PATH := "user://horde-history-v1.json"
const CAMPAIGN_HISTORY_PATH := "user://campaign-history-v1.json"
const Scenery := preload("res://scripts/scenery_motion.gd")
const WordPlate := preload("res://scenes/word_plate.tscn")
const MIN_WINDOW := Vector2i(900, 550)
const DESIGN_SIZE := Vector2(1160, 720)
const ENTRANCE_ART := {
	"train": preload("res://assets/entrances/train.png"),
	"carriage": preload("res://assets/entrances/carriage.png"),
	"submarine": preload("res://assets/entrances/submarine.png"),
	"ferry": preload("res://assets/entrances/ferry.svg"),
}

var game := LevelGame.new()
var rush_box: StyleBoxFlat
var horde_fx := preload("res://scripts/horde_feedback.gd").new()
var healing_strike := false
var nearest_plate := -1
var save_path := Save.PATH
var horde_speed_path := "user://horde-speed-v1.json"
var history_path := HISTORY_PATH
var history := HordeHistory.new()
var campaign_history_path := CAMPAIGN_HISTORY_PATH
var campaign_history := HordeHistory.new(true)
var _round_stamp := ""
var _round_id := ""
var _round_saved := false
var _report_elapsed := 0.0
var _burst_demo := false
var _preview_pending := false
var saved_point := {}
var run_point := {}
var _ending_route := ""
var _replaying_gallery := false
var practice := false
var disk_error := false
@onready var world = $Station
@onready var audio = $Audio
@onready var title_menu = %TitleMenu
@onready var gallery = title_menu.get_node("%Gallery")
@onready var boss_duel = %BossDuel
@onready var loading = %StageLoading
@onready var ending := %ReturnTrip
var _loading_gallery := false
var _pending_cue := ""
var _lost_focus := false
var _preview_left := 0.0
var plates := {}
var stats_second := -1
var last_state := ""
var last_boss_phase := ""
var feedback_seconds := 0.0
var flash := 0.0
var challenge_start_form := 0
var starting_stage := LevelGame.PLATFORM_STAGE
var _window_mode := Window.MODE_WINDOWED


func _fit_window() -> void:
	# 小窗維持字級，由各頁收排版。大窗讓 HUD 與 3D 投影共用同一個邏輯座標系。
	var window := get_window()
	var ratio := Vector2(window.size) / DESIGN_SIZE
	var factor := maxf(1.0, minf(ratio.x, ratio.y))
	if not is_equal_approx(window.content_scale_factor, factor):
		window.content_scale_factor = factor


func _toggle_fullscreen() -> void:
	var window := get_window()
	if window.mode in [Window.MODE_FULLSCREEN, Window.MODE_EXCLUSIVE_FULLSCREEN]:
		window.mode = _window_mode
	else:
		_window_mode = window.mode
		window.mode = Window.MODE_FULLSCREEN


func _set_motion(mode: int) -> void:
	world.motion = mode
	boss_duel.motion = mode
	gallery.set_motion(mode)


func _ready() -> void:
	get_window().min_size = MIN_WINDOW
	get_window().size_changed.connect(_fit_window)
	_fit_window()
	get_window().title = "%s | %s  v%s" % [
		ProjectSettings.get_setting("application/config/name"),
		title_menu.english_title(),
		ProjectSettings.get_setting("application/config/version")
	]
	var args := OS.get_cmdline_user_args()
	if "--static-scenery" in args:
		world.motion = 0
	elif "--reduced-motion" in args:
		world.motion = 1
	gallery.motion_requested.connect(_set_motion)
	gallery.stage_selected.connect(_prepare_gallery)
	gallery.ending_requested.connect(_replay_gallery_ending)
	loading.finished.connect(_finish_loading)
	ending.skip_requested.connect(_finish_ending)
	_set_motion(world.motion)
	_burst_demo = OS.is_debug_build() and "--horde-burst" in args
	if _burst_demo:
		history_path = "user://practice-burst-history-v1.json"
		horde_speed_path = "user://practice-burst-speed-v1.json"
	elif "--wave-reading" in args:
		history_path = "user://practice-wave-history-v1.json"
		horde_speed_path = "user://practice-wave-speed-v1.json"
	if "--test-continue" in args:
		save_path = "user://practice-continue-v1.json"
	saved_point = Save.read(save_path)
	# 先準備首頁可直接進入的兩個場景，首次繪製期間暫停計時。
	Scenery.shader_for(LevelGame.PLATFORM_STAGE, true)
	if not saved_point.is_empty():
		Scenery.shader_for(Campaign.stage_for_id(saved_point.stage), true)
	var story := Save.read_story_history(save_path)
	game.route_history = story.routes
	game.story_word_history = story.shown
	game.story_completed = story.completed
	_ending_route = story.ending_route
	gallery.set_ending_unlocked(not _ending_route.is_empty())
	for id: String in Campaign.BOSSES:
		var boss_records := Save.read_boss_history(Save.boss_words_path(save_path, id))
		game.boss_word_history[id] = boss_records.words
		game.boss_completed[id] = boss_records.completed
	game.passage_history_changed.connect(_save_boss_words)
	if FileAccess.file_exists(horde_speed_path):
		var profile: Variant = JSON.parse_string(FileAccess.get_file_as_string(horde_speed_path))
		if profile is Dictionary:
			var speed: Variant = profile.get("keys_per_second")
			if typeof(speed) in [TYPE_FLOAT, TYPE_INT] and speed >= 0.18 and speed <= 6.5:
				game.remembered_horde_rate = speed
				game.horde_sample_time = str(profile.get("time", ""))
	world.game = game
	game.checkpoint_reached.connect(_save_point)
	game.changed.connect(_refresh)
	game.struck.connect(_on_strike)
	game.hurt.connect(_on_hurt)
	%Hud.add_child(horde_fx)
	%Hud.move_child(horde_fx, %Markers.get_index())
	game.horde_healed.connect(_on_horde_healed)
	rush_box = %Hud.get_theme_stylebox("panel", "WarningPlate").duplicate()
	rush_box.bg_color = Color("81390b")
	rush_box.border_color = Color("ffb641")
	rush_box.shadow_color = Color("ff920680")
	%HealBar.max_value = LevelGame.EndlessHorde.HEAL_KILLS
	for i in LevelGame.EndlessHorde.MAX_HP:
		var heart := Label.new()
		heart.text = "♥"
		heart.add_theme_font_size_override("font_size", 25)
		%Hearts.add_child(heart)
	%Bottom.item_rect_changed.connect(_place_health_hud)
	_place_health_hud()
	game.wrong.connect(_on_wrong_key)
	game.reinforcement_arrived.connect(_on_reinforcement)
	title_menu.start_requested.connect(_start_level)
	title_menu.continue_requested.connect(_continue_from_title)
	title_menu.boss_requested.connect(_start_boss_challenge.bind(true))
	title_menu.horde_requested.connect(_start_horde)
	# 測試腳本須指定獨立的檔案，避免將模擬場次寫進玩家的戰報。
	var interactive := DisplayServer.get_name() != "headless" and not OS.get_cmdline_args().has("--script")
	game.record_horde = history_path != HISTORY_PATH or interactive
	game.record_campaign = campaign_history_path != CAMPAIGN_HISTORY_PATH or interactive
	if game.record_campaign:
		campaign_history.load_history(campaign_history_path)
		game.remember_campaign(campaign_history.entries)
		var campaign_button: Button = title_menu.get_node("%CampaignHistory")
		campaign_button.show()
		campaign_button.pressed.connect(_open_report)
	if game.record_horde:
		history.load_history(history_path)
		var records: Button = title_menu.get_node("%HordeHistory")
		records.show()
		records.pressed.connect(_open_report)
	if game.record_campaign or game.record_horde:
		%Review.pressed.connect(_open_report)
	title_menu.exit_requested.connect(get_tree().quit)
	%Action.pressed.connect(_act)
	%WatchAgain.pressed.connect(_show_ending)
	%ToTitle.pressed.connect(_return_to_title)
	%Restart.pressed.connect(_retry_checkpoint)
	%Pause.pressed.connect(game.pause)
	get_window().focus_exited.connect(_focus_exited)
	world.sync(0.0)
	_refresh()
	for arg in args:
		match arg:
			"--ending":
				if OS.is_debug_build() and game.state == "ready":
					title_menu.hide()
					ending.play("第三聲鈴把我送上回程", world.motion)
					return
			"--paper-city":
				# 打包的 Debug 有獨立使用者目錄。編輯器直達則只啟用練習。
				if OS.is_debug_build():
					_start_level(Campaign.stage_for_id("paper-ferry"), not ProjectSettings.get_setting("application/config/use_custom_user_dir", false))
			"--platform": _start_level(LevelGame.PLATFORM_STAGE, true)
			"--claw-reading": _start_level(Campaign.stage_for_id("gate"), true, "爪痕")
			"--horde-burst":
				if _burst_demo:
					_start_horde(Campaign.stage_for_id("wharf"))
			"--wave-reading": _start_horde(Campaign.stage_for_id("wharf"))
			"--last-train": _start_level(LevelGame.SIGNAL_STAGE, true)
			"--ticket-hall": _start_level(LevelGame.MIDNIGHT_STAGE, true)
			"--ticket-maw": _start_boss_challenge()
			"--signal-chief": _start_boss_challenge(LevelGame.SIGNAL_STAGE)
			"--midnight-master": _start_boss_challenge(LevelGame.MIDNIGHT_STAGE)
			"--horde": title_menu.open_horde_picker()
			"--horde-report":
				title_menu.open_horde_picker()
				if game.record_horde:
					_open_report()
			"--horde-wharf": _start_horde(Campaign.stage_for_id("wharf"))
			"--horde-gate": _start_horde(Campaign.stage_for_id("gate"))
			"--horde-gate-fixed":
				seed(317)
				_start_horde(Campaign.stage_for_id("gate"))
			"--boss-picker": title_menu.open_boss_picker()
			"--gallery": title_menu.open_gallery()
			"--guide": title_menu.open_guide()
			_:
				if arg.begins_with("--horde="):
					var stage := Campaign.stage_for_id(arg.get_slice("=", 1))
					if stage >= 0:
						_start_horde(stage)
				elif arg.begins_with("--stage=") or arg.begins_with("--boss="):
					var stage := Campaign.stage_for_id(arg.get_slice("=", 1))
					if stage >= 0:
						if arg.begins_with("--boss="):
							_start_boss_challenge(stage)
						else:
							_start_level(stage, true)


func _save_boss_words(id: String) -> void:
	if not game.story_route.is_empty():
		# 只更新閱讀紀錄，重試仍從進王當刻的分數與型態開始。
		_save_point(run_point)
		return
	var records := {"words": game.boss_word_history.get(id, []), "completed": game.boss_completed.get(id, [])}
	if Save.write(records, Save.boss_words_path(save_path, id)) != OK:
		push_warning("首領出題紀錄僅保存在本次遊戲。")


func _write_campaign(point: Dictionary) -> void:
	var data := point.duplicate()
	data.story_history = {"routes": game.route_history, "shown": game.story_word_history, "completed": game.story_completed}
	if not _ending_route.is_empty():
		data.story_history.ending_route = _ending_route
	disk_error = Save.write(data, save_path) != OK
	if disk_error:
		push_warning("本次紀錄點僅保存在這次執行。")


func _save_point(point: Dictionary) -> void:
	run_point = point
	if not practice:
		saved_point = point
		_write_campaign(point)


func _point_name(point: Dictionary) -> String:
	if point.is_empty():
		return ""
	var stage := Campaign.stage_for_id(point.stage)
	var place: Dictionary = Campaign.STAGES[stage]
	var label: String = place.code + "　" + place.name
	if point.encounter == "boss":
		var id: String = Campaign.forms(stage)[point.form]
		label += "・" + Campaign.BOSSES[id].name
	return label


func _continue_from_title() -> void:
	if saved_point.is_empty():
		return
	_begin_round()
	practice = false
	starting_stage = Campaign.stage_for_id(saved_point.stage)
	_reset_effects()
	game.restore(saved_point)


func _retry_checkpoint() -> void:
	if game.horde and game.state in ["paused", "defeat"]:
		_return_to_title()
		title_menu.open_horde_picker()
	elif game.boss_challenge_only:
		_reset_effects()
		game.retry_boss_challenge()
	elif run_point.is_empty():
		_replay()
	else:
		_begin_round()
		_reset_effects()
		game.restore(run_point, practice)


func _resume_game() -> void:
	var preview := game.paused_from == "combat" or (game.paused_from == "boss" and game.boss_phase == "word")
	game.resume()
	if preview and %Bottom.visible:
		_preview_left = 1.0
		if game.state == "combat":
			_position_plates()
		_preview_hint()


func _preview_hint() -> void:
	%Hint.text = "準備 %.1f" % (ceilf(_preview_left * 10.0) / 10.0)
	%Hint.modulate = Color("ffce79")


func _act() -> void:
	match game.state:
		"victory": _replay()
		"defeat": _retry_checkpoint()
		"paused":
			_resume_game()


func _start_level(stage: int = LevelGame.PLATFORM_STAGE, test_run: bool = false, opening_word: String = "") -> void:
	_begin_round()
	practice = test_run
	run_point = {}
	starting_stage = stage
	_reset_effects()
	game.start(stage, opening_word, practice)


func _start_boss_challenge(stage: int = LevelGame.PLATFORM_STAGE, form: int = 0, repeat: bool = false) -> void:
	_begin_round()
	challenge_start_form = form
	practice = true
	run_point = {}
	_reset_effects()
	game.start_boss_challenge(stage, form, repeat)


func _start_horde(stage: int) -> void:
	_begin_round()
	practice = true
	title_menu.last_horde_stage = stage
	run_point = {}
	_reset_effects()
	var wave_test := "--wave-reading" in OS.get_cmdline_user_args() and stage == Campaign.stage_for_id("wharf")
	_preview_pending = _burst_demo
	game.start_horde(stage, "波" if wave_test else "")


func _begin_round() -> void:
	_finish_round("retry")
	_round_stamp = Time.get_datetime_string_from_system(false, true)
	_round_id = Crypto.new().generate_random_bytes(16).hex_encode()
	_round_saved = false
	_report_elapsed = 0.0


func _recording() -> bool:
	return game.recorder != null or game.campaign_recorder != null


func _round_record(reason: String) -> Dictionary:
	var row := game.recorder.snapshot() if game.recorder else game.campaign_recorder.snapshot()
	row.stage = game.stage_index
	row.version = ProjectSettings.get_setting("application/config/version")
	row.reason = reason
	row.time = _round_stamp
	row.round_id = _round_id
	return row


func _finish_round(reason: String) -> void:
	_write_report(reason, false)


func _write_report(reason: String, provisional: bool) -> void:
	if not _recording() or _round_saved:
		return
	_report_elapsed = 0.0
	_round_saved = not provisional
	var row := _round_record(reason)
	if row.correct + row.wrong + row.hits == 0:
		return
	var book := history if game.horde else campaign_history
	if not book.append(row, provisional):
		push_warning(book.error_message)
	if not provisional and game.campaign_recorder:
		game.remember_campaign(campaign_history.entries)


func _exit_tree() -> void:
	_finish_round("exit")


func _open_report() -> void:
	var in_horde: bool = game.horde != null or title_menu.get_node("%HordePicker").is_visible_in_tree()
	var live := _round_record("live") if game.state == "paused" and _recording() else {}
	var book := history if in_horde else campaign_history
	book.refresh(_round_id if not live.is_empty() else "")
	%HordeReport.present(book, live)


func _replay() -> void:
	if game.horde:
		_start_horde(game.stage_index)
	elif game.boss_challenge_only:
		_start_boss_challenge(game.stage_index, challenge_start_form, game.loop_boss)
	else:
		_start_level(starting_stage if practice else 0, practice)


func _return_to_title() -> void:
	_finish_round("title")
	_reset_effects()
	game.return_to_title()


func _reset_effects() -> void:
	_preview_left = 0.0
	horde_fx.reset()
	healing_strike = false
	nearest_plate = -1
	ending.reset()
	%HordeAlert.clear()
	world.reset()
	last_boss_phase = ""
	feedback_seconds = 0.0
	flash = 0.0
	%Impact.color.a = 0.0


func _focus_exited() -> void:
	if loading.busy:
		_lost_focus = true
	else:
		game.pause()


func _prepare_gallery(stage: int) -> void:
	if is_processing() and loading.begin(stage, true):
		_loading_gallery = true
		gallery.set_process(false)


func _prepare_world() -> void:
	if not is_processing() or not loading.begin(game.stage_index, false):
		return
	# 進場中的場景已在 _refresh 同步。屍潮、首領挑戰和接關也要從首幀畫出正確背景。
	if game.state != "travel":
		world.sync(0.0)
	if game.state == "boss":
		boss_duel.animate(game, 0.0)


func _finish_loading() -> void:
	if _loading_gallery:
		gallery.resume_preview()
		_loading_gallery = false
	if not _pending_cue.is_empty():
		audio.cue(_pending_cue)
		_pending_cue = ""
	if _lost_focus and not get_window().has_focus():
		game.pause()
	_lost_focus = false


func _replay_gallery_ending() -> void:
	if game.state != "ready" or ending.playing or loading.busy or not gallery.is_visible_in_tree():
		return
	if _ending_route not in LevelGame.CampaignLexicon.STORY_ROUTES:
		return
	var index := LevelGame.PASSAGE_IDS.find(_ending_route)
	var article: Array = LevelGame.CampaignLexicon.PASSAGES[Campaign.FINAL_FORMS[-1]][index]
	_replaying_gallery = true
	title_menu.hide()
	ending.play(article[-1][0], world.motion)


func _show_ending() -> void:
	%Overlay.hide()
	world.hide()
	ending.play(game.passage[-1][0], world.motion)


func _finish_ending() -> void:
	if not ending.playing:
		return
	if game.state == "ready":
		# 預覽不建立遊戲或戰報，也不更動既有接關點。
		ending.reset()
		if _replaying_gallery:
			_replaying_gallery = false
			title_menu.show()
			gallery.get_node("%EndingReplay").grab_focus()
		else:
			title_menu.open(_point_name(saved_point), disk_error)
	else:
		ending.finish()
		%Overlay.show()
		%Action.grab_focus()


func _process(delta: float) -> void:
	if ending.playing:
		ending.advance(delta)
		if ending.elapsed >= ending.DURATION:
			_finish_ending()
		return
	if ending.visible:
		return
	if loading.hold_clock():
		return
	if game.state == "ready":
		return
	if _preview_left > 0.0:
		var held := minf(delta, _preview_left)
		_preview_left -= held
		delta -= held
		if _preview_left > 0.000001:
			_preview_hint()
			if game.state == "combat":
				_position_plates()
			return
		_preview_left = 0.0
		_normal_hint()
		if delta <= 0.0:
			return
	if game.horde and game.state == "combat":
		if game.recorder:
			game.recorder.crowd = world.crowd_counts()
		horde_fx.motion = world.motion
		horde_fx.advance(delta)
		%HordeAlert.advance(delta)
		if _preview_pending and game.combat_time >= 4.0:
			_preview_pending = false
			game.horde.begin_burst(game.combat_time)
	game.advance(delta)
	if game.state in ["combat", "boss", "travel"] and _recording():
		_report_elapsed += delta
		if _report_elapsed >= 10.0:
			_write_report("autosave", true)
	if loading.busy:
		return
	_update_entrance()
	if world.visible:
		world.sync(delta)
	if game.state == "boss":
		boss_duel.scenery_time = world.scenery_time
		boss_duel.animate(game, delta)
	if game.state in ["combat", "travel", "boss"]:
		flash = move_toward(flash, 0.0, delta * 0.9)
		if feedback_seconds > 0.0:
			feedback_seconds -= delta
			if feedback_seconds <= 0.0:
				_normal_hint()
	%Impact.color.a = flash
	if game.state == "combat":
		if %HordeStats.visible and floori(game.combat_time) != stats_second:
			_update_horde_stats()
		_position_plates()


func _update_horde_stats() -> void:
	stats_second = floori(game.combat_time)
	if not game.horde:
		var measured := "量測中" if game.pace.samples < 3 else "%.1f 鍵/秒" % game.pace.measured_rate
		if game.pace.samples < 3 and game.pace.ability() > 0.0:
			measured = "近期 %.1f 鍵/秒" % game.pace.ability()
		var accuracy := "—" if game.pace.samples == 0 else "%.0f%%" % (100.0 * game.pace.accuracy)
		%Speed.text = "手速 %s　｜　準確率 %s　｜　每組間隔 %.2f 秒" % [measured, accuracy, game.group_interval]
		return
	var speed := "量測中" if game.horde.completed_words == 0 else "%.1f 鍵/秒" % game.horde.measured_rate
	%Speed.text = "手速 %s　｜　難度 %.1f 鍵/秒　｜　在場 %d　｜　近 10 秒進場 %d" % [
		speed, game.horde.rate, game.enemies.size(), game.horde.recent_arrivals(game.combat_time)]


func _on_reinforcement(side: int) -> void:
	%HordeAlert.show_wave(side)
	audio.cue("reinforcement")


func _update_entrance() -> void:
	var traveling := game.state == "travel" or (game.state == "paused" and game.paused_from == "travel")
	%ActEntrance.visible = traveling and not game.entrance.is_empty()
	if %ActEntrance.visible:
		var material: ShaderMaterial = %ActEntrance.material
		material.set_shader_parameter("panel_art", ENTRANCE_ART[game.entrance])
		material.set_shader_parameter("sliding", game.entrance == "train")
		material.set_shader_parameter("ferry", game.entrance == "ferry")
		material.set_shader_parameter("round_hatch", game.entrance == "submarine")
		material.set_shader_parameter("progress", game.travel_progress)


func _play_transition_cue(place: Dictionary) -> void:
	# 短轉場只播一次。保留各景旋律的尾音，印刷所則等首領露面再響。
	if game.final_encounter and game.state in ["travel", "boss"]:
		return
	if game.state == "combat" and last_state == "travel" and game.entrance.is_empty():
		return
	var cue: String = game.state
	if game.state == "victory" and game.final_encounter:
		cue = "travel"
	elif game.state == "travel" and game.stage_index >= 3:
		cue = place.id
	if loading.busy:
		_pending_cue = cue
	else:
		audio.cue(cue)


func _place_health_hud() -> void:
	var tray: Rect2 = %Bottom.get_rect()
	%HealBar.position = tray.position - Vector2(0, 8)
	%HealBar.size = Vector2(tray.size.x, 6)
	%HordeHealth.size = Vector2(158, tray.size.y)
	%HordeHealth.position = tray.position - Vector2(%HordeHealth.size.x + 8, 0)


func _refresh_horde_health() -> void:
	%HordeHealth.visible = game.horde != null and game.state == "combat"
	if not %HordeHealth.visible:
		return
	%HealthValue.text = "體力　%d / %d" % [game.hp, LevelGame.EndlessHorde.MAX_HP]
	%HealthValue.add_theme_color_override("font_color", Color("ff806d") if game.hp == 1 else Color("ffdc9b"))
	for i in LevelGame.EndlessHorde.MAX_HP:
		var heart: Label = %Hearts.get_child(i)
		heart.add_theme_color_override("font_color", Color("ff6359") if i < game.hp else Color("625452"))


func _refresh() -> void:
	if game.state == "paused":
		_preview_left = 0.0
		if last_state != "paused":
			_write_report("autosave", true)
		%HordeAlert.hide()
	elif game.state != "combat" or not game.horde:
		%HordeAlert.clear()
	var at_title := game.state == "ready"
	var active := game.state in ["travel", "combat", "boss"]
	var boss_in_view := game.state == "boss" or (game.state == "paused" and game.paused_from == "boss")
	var state_changed := last_state != game.state
	world.visible = not at_title and (not boss_in_view or game.boss_phase == "intro")
	boss_duel.visible = boss_in_view
	if boss_in_view:
		boss_duel.present(game)
	if at_title and state_changed:
		title_menu.open(_point_name(saved_point), disk_error)
	elif not at_title:
		title_menu.hide()
	%Top.visible = active
	%TopRight.visible = active
	%HordeStats.visible = active and (game.horde != null or (OS.is_debug_build() and game.state == "combat"))
	if %HordeStats.visible:
		_update_horde_stats()
	if game.state == "travel":
		world.sync(0.0)
	%Bottom.visible = (game.state == "combat" and not game.suggested_target().is_empty()) or (game.state == "boss" and game.boss_phase == "word")
	%Overlay.visible = not active and not at_title
	%Impact.visible = not at_title
	%Markers.visible = game.state == "combat"
	var place: Dictionary = Campaign.STAGES[game.stage_index]
	%Stop.text = "%s　%s" % [place.code, place.name]
	if game.horde:
		var mode := "困難屍潮" if game.horde.bosses_only else "屍潮"
		%Stop.text = "%s　%s　擊退 %d" % ["增援試玩" if _burst_demo else mode, place.name, game.kills]
	elif game.boss_challenge_only:
		%Stop.text = "首領挑戰　第 %d 輪" % (game.kills + 1) if game.loop_boss else "首領挑戰"
	elif not game.final_encounter:
		%Stop.text += "　%d/%d" % [game.stage_kills, game.WAVE_SIZE]
	_update_entrance()
	if state_changed and last_state != "paused" and world.visible and active:
		_prepare_world()
	%Shield.text = "%s%s" % ["◆".repeat(game.hp), "◇".repeat((LevelGame.EndlessHorde.MAX_HP if game.horde else 3) - game.hp)]
	_refresh_horde_health()
	%HealCount.visible = game.horde != null and game.hp > 0 and game.hp < LevelGame.EndlessHorde.MAX_HP
	%HealBar.visible = %HealCount.visible and %Bottom.visible
	if %HealCount.visible:
		%HealBar.value = game.horde.heal_progress
		%HealCount.text = "回血 %d/%d" % [game.horde.heal_progress, LevelGame.EndlessHorde.HEAL_KILLS]
	horde_fx.visible = game.horde != null and game.state == "combat"
	var needed := LevelGame.EndlessHorde.HEAL_KILLS - int(%HealBar.value)
	horde_fx.update_count(needed if %HealBar.visible and needed <= 10 else 0)
	%Top.reset_size()
	if game.state == "travel" and game.recovered_hp:
		%Shield.text += "　體力 +1"
	%Score.text = "得分　%d" % game.score
	if state_changed:
		if game.state in ["defeat", "victory"]:
			_finish_round(game.state)
		if last_state != "paused" and game.state in ["travel", "combat", "boss", "victory", "defeat"] and not (
				game.state == "victory" and not practice):
			_play_transition_cue(place)
			# 首領登場時只準備下一景的資源，不讓首次繪圖吃掉讀題時間。
			if game.state == "boss" and not game.boss_challenge_only and not game.final_encounter:
				Scenery.shader_for(game.stage_index + 1, true)
		if game.state == "victory" and not practice:
			saved_point = {}
			run_point = {}
			_ending_route = game.story_route
			gallery.set_ending_unlocked(true)
			_write_campaign({})
			# 先結算和清除接關點。動畫無論跳過或中途離開，都不重複記錄。
			_show_ending()
		if game.state != "combat":
			feedback_seconds = 0.0
		if game.state in ["victory", "defeat"]:
			flash = 0.0
		last_state = game.state
	if game.state == "boss" and last_boss_phase != game.boss_phase:
		last_boss_phase = game.boss_phase
		feedback_seconds = 0.0
		if game.boss_phase == "hurt":
			audio.cue("boss_hit")
		elif game.boss_phase == "bite":
			audio.cue("bite")
		elif game.boss_phase == "intro" and game.final_encounter:
			if loading.busy:
				_pending_cue = "printshop"
			else:
				audio.cue("printshop")
	if active:
		if %Bottom.visible:
			_refresh_target()
		if feedback_seconds <= 0.0:
			_normal_hint()
	elif not at_title:
		_show_card()
		if ending.visible:
			world.hide()
			%Overlay.visible = not ending.playing
		if state_changed and not ending.playing:
			%Action.grab_focus()
	_update_plates()


func _show_card() -> void:
	%WatchAgain.visible = game.state == "victory" and not practice
	%Review.visible = _recording() and game.state in ["paused", "defeat", "victory"]
	%Review.focus_mode = Control.FOCUS_NONE if game.state == "paused" else Control.FOCUS_ALL
	%Restart.visible = game.state == "paused"
	%Controls.visible = game.state == "paused"
	%Controls.text = "切至英文輸入　·　Space 一聲　·　Backspace 退一鍵"
	match game.state:
		"paused":
			%Kicker.text = %Stop.text
			%Title.text = "已暫停"
			%Intro.text = "Enter 繼續　·　← → 選擇下方操作　·　Space 確認"
			%Controls.text = "F3 切換動景　·　目前為%s" % Scenery.MODES[world.motion]
			%Action.text = "繼續行動　Enter"
		"victory":
			%Kicker.text = "無字印刷所　／　終戰完成"
			%Title.text = "拿到回程車票"
			%Intro.text = "「%s」\n總得分 %d　·　剩餘體力 %d" % [game.passage[-1][0], game.score, game.hp]
			%Action.text = "再玩一次　Enter"
		"defeat":
			%Kicker.text = Campaign.STAGES[game.stage_index].code + "　／　" + game.encounter_name()
			%Title.text = "體力耗盡"
			var tip := "下次試著先打最靠近的敵人。"
			if last_boss_phase == "bite":
				tip = "%s搶先出手。下次留意出題倒數。" % game.boss_name()
			%Intro.text = "%s\n擊退 %d 名　·　得分 %d" % [tip, game.kills, game.score]
			%Action.text = "從紀錄點接關　Enter"
			%Intro.text += "\n接關　" + _point_name(run_point) + "　／　體力全滿"
	if game.horde:
		%Restart.text = "重新選關"
		if game.state == "defeat":
			var seconds := int(game.combat_time)
			%Kicker.text = "屍潮　／　" + game.encounter_name()
			%Intro.text = "撐過 %d 分 %02d 秒　·　擊退 %d 隻　·　得分 %d" % [floori(seconds / 60.0), seconds % 60, game.kills, game.score]
			%Action.text = "重新選關　Enter"
		_update_horde_stats()
		%Intro.text += "\n" + %Speed.text.replace("　｜　在場", "\n在場")
		if %Review.visible:
			var row: Dictionary = game.recorder.snapshot()
			%Intro.text = %Intro.text.replace("手速 ", "近期手速 ")
			%Intro.text += "\n準確率 %s　增援 %d 波／到場 %d 隻" % [%HordeReport.accuracy_text(row), row.bursts, row.arrivals]
			if history.error_message:
				%Intro.text += "\n" + history.error_message
	elif game.boss_challenge_only:
		%Restart.text = "重新挑戰"
		if game.state != "paused":
			var boss_name := game.boss_name()
			%Kicker.text = "首領挑戰　／　" + boss_name
			%Title.text = "擊退" + boss_name if game.state == "victory" else "挑戰失敗"
			%Intro.text = "得分 %d　·　剩餘體力 %d" % [game.score, game.hp]
			if game.loop_boss:
				%Intro.text = "完成 %d 輪　·　得分 %d" % [game.kills, game.score]
			%Action.text = "再戰" + boss_name + "　Enter"
	else:
		%Restart.text = "重試紀錄點"
		if game.campaign_recorder:
			var row := game.campaign_recorder.snapshot()
			%Intro.text += "\n本場 %d 字　準確率 %s　受傷 %d 次" % [row.characters, %HordeReport.accuracy_text(row), row.hits]
			if campaign_history.error_message:
				%Intro.text += "\n" + campaign_history.error_message


func _refresh_target() -> void:
	var enemy := game.suggested_target()
	if enemy.is_empty():
		return
	%Word.text = enemy.word[enemy.char_index]
	%Reading.text = game.reading()
	var sequence := game.keys()
	var keycaps: HBoxContainer = %Keycaps
	while keycaps.get_child_count() < sequence.size():
		var cap := PanelContainer.new()
		cap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		cap.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var label := Label.new()
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.theme_type_variation = &"Heading"
		label.add_theme_font_size_override("font_size", 19)
		cap.add_child(label)
		keycaps.add_child(cap)

	for i in keycaps.get_child_count():
		var cap: PanelContainer = keycaps.get_child(i)
		cap.visible = i < sequence.size()
		if not cap.visible:
			continue
		var label: Label = cap.get_child(0)
		var key := _key_name(sequence[i])
		if i == 0 and game.typed.is_empty():
			key = game.initial_hint(enemy)
		cap.custom_minimum_size = Vector2(73 if key == "Space" else 47, 33)
		cap.size_flags_stretch_ratio = 1.4 if key == "Space" else 1.0
		label.text = key
		label.modulate = Color.WHITE
		if i < game.typed.size():
			cap.theme_type_variation = &"KeyDone"
			label.text = key + " ✓"
		elif i == game.typed.size():
			cap.theme_type_variation = &"KeyActive"
			label.modulate = Color("29231e")
		else:
			cap.theme_type_variation = &"KeyPending"


func _key_name(key: String) -> String:
	return "Space" if key == " " else key.to_upper()


func _normal_hint() -> void:
	%Hint.modulate = Color.WHITE
	if game.state == "boss":
		if game.boss_id == "four_arm":
			%Hint.text = "首鍵選牌" if game.target_id < 0 else "已鎖定"
		elif game.boss_id == "type_picker" and game.boss_phase == "word":
			%Hint.text = "鉛字入框 %d/%d" % [game.boss_target.char_index, game.boss_target.word.length()]
		else:
			%Hint.text = "完成本句"
	else:
		%Hint.text = "首鍵選敵" if game.target_id < 0 else "已鎖定"


func _on_strike(id: int, eliminated: bool) -> void:
	if game.horde and eliminated and game.horde.completed_words >= game.horde.SAVE_AFTER and game.remembered_horde_rate > 0.0:
		game.horde_sample_time = _round_stamp
		if Save.write({"keys_per_second": game.remembered_horde_rate, "time": _round_stamp}, horde_speed_path) != OK:
			push_warning("屍潮手速只保留在本次執行。")
	if eliminated and plates.has(id) and plates[id].visible and world.motion > 0:
		if game.horde:
			horde_fx.burst(plates[id], healing_strike, id == nearest_plate)
		else:
			_shatter_plate(plates[id])
	healing_strike = false
	world.struck(id, eliminated)
	audio.cue("clear" if eliminated else "hit")
	%Hint.text = "擊退！" if eliminated else "命中・下一字"
	%Hint.modulate = Color("#98e1ca")
	feedback_seconds = 0.9


func _on_wrong_key() -> void:
	audio.cue("wrong")
	%Hint.text = "按鍵不符"
	%Hint.modulate = Color("#ffca91")
	feedback_seconds = 1.1


func _on_horde_healed() -> void:
	healing_strike = true
	horde_fx.heal_age = 0.0
	horde_fx.queue_redraw()
	audio.recovery.play()
	var glow := Label.new()
	glow.text = "◆"
	glow.theme_type_variation = &"Amber"
	glow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	glow.add_theme_color_override("font_color", Color("a1ffca"))
	glow.add_theme_color_override("font_outline_color", Color("13b96d"))
	glow.add_theme_constant_override("outline_size", 4)
	%Shield.add_child(glow)
	var font: Font = %Shield.get_theme_font("font")
	glow.position.x = font.get_string_size("◆".repeat(game.hp - 1), HORIZONTAL_ALIGNMENT_LEFT,
		-1, %Shield.get_theme_font_size("font_size")).x
	var tween := glow.create_tween()
	tween.tween_property(glow, "modulate:a", 0.0, 0.6).set_delay(0.25)
	tween.tween_callback(glow.queue_free)


func _on_hurt() -> void:
	if game.state == "boss":
		return
	world.hurt()
	audio.cue("hurt")
	flash = 0.32
	%Hint.text = "受擊・體力 −1"
	%Hint.modulate = Color("#ffab93")
	feedback_seconds = 1.3


func _update_plates() -> void:
	var remaining := plates.keys()
	for enemy in game.enemies:
		if enemy.slot < 0:
			continue
		if not plates.has(enemy.id):
			var plate := WordPlate.instantiate()
			%Markers.add_child(plate)
			plates[enemy.id] = plate
		remaining.erase(enemy.id)
		var plate: PanelContainer = plates[enemy.id]
		var locked: bool = game.target_id == enemy.id
		plate.get_node("%Word").text = enemy.word.substr(enemy.char_index)
		var key_label := "鎖定" if locked else game.initial_hint(enemy)
		plate.get_node("%Key").text = "快攻 " + key_label if Campaign.WALKING_BOSSES.has(enemy.kind) else key_label
		_plate_style(plate, enemy.id)
		plate.reset_size()
	for id in remaining:
		var plate: Control = plates[id]
		plates.erase(id)
		plate.hide()
		plate.queue_free()


func _shatter_plate(plate: Control) -> void:
	var shards := Node2D.new()
	%Markers.get_parent().add_child(shards)
	%Markers.get_parent().move_child(shards, %Markers.get_index())
	shards.position = %Markers.position + plate.position
	var ink: Color = plate.get_node("Pointer").color
	var tween := shards.create_tween().set_parallel()
	var reduced: bool = world.motion == 1
	for edge in 4:
		var vertical := edge % 2 == 1
		var count := 2 if vertical else 4
		var length := (plate.size.y if vertical else plate.size.x) / count
		var normal := Vector2.UP.rotated(edge * PI / 2.0)
		var tangent := normal.orthogonal()
		for i in count:
			var bit := Polygon2D.new()
			shards.add_child(bit)
			var w := length * 0.46
			bit.polygon = PackedVector2Array([Vector2(-w, -1), Vector2(w, -1), Vector2(w * 0.55, 2), Vector2(-w * 0.8, 4)])
			bit.color = ink.lerp(Color.WHITE, 0.35 if i % 2 == 0 else 0.0)
			bit.rotation = edge * PI / 2.0
			var offset := (i - (count - 1) * 0.5) * length
			bit.position = plate.size * 0.5 + normal * plate.size * 0.5 + tangent * offset
			var spread := normal * (15 + (edge + i) % 3 * 6) + tangent * offset * 0.4
			var duration := 0.14 if reduced else 0.26
			tween.tween_property(bit, "position", bit.position + spread * (0.25 if reduced else 1.0), duration).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
			tween.tween_property(bit, "rotation", bit.rotation + (0.2 if reduced else 1.1) * (-1 if i % 2 else 1), duration)
			tween.tween_property(bit, "modulate:a", 0.0, duration * 0.8).set_delay(duration * 0.2)
	tween.chain().tween_callback(shards.queue_free)


func _plate_style(plate: Control, id: int, nearest := false) -> void:
	var warning: bool = world.attack_visible(id)
	var locked := game.target_id == id
	var style := &"WarningPlate" if warning else (&"LockedPlate" if locked else &"WordPlate")
	if nearest and not warning and not locked:
		style = &"NearestPlate"
	var rushing: bool = world.rush_visible(id)
	var changed_phase := rushing != plate.has_theme_stylebox_override("panel")
	if changed_phase:
		if rushing:
			plate.add_theme_stylebox_override("panel", rush_box)
		else:
			plate.remove_theme_stylebox_override("panel")
	if plate.theme_type_variation != style or changed_phase:
		plate.theme_type_variation = style
		var ink := Color("54f7ff") if nearest else Color("87b0a6")
		if warning:
			ink = Color("ffb641") if rushing else Color("ff7850")
		elif locked:
			ink = Color("ffb34a")
		plate.get_node("Pointer").color = ink
	plate.modulate = Color.WHITE if warning or locked or nearest or game.target_id == -1 else Color(0.78, 0.83, 0.84)


func _position_plates() -> void:
	var area: Vector2 = %Hud.size
	var occupied: Array[Rect2] = []
	if %HordeStats.visible:
		occupied.append(%HordeStats.get_rect().grow(4.0))
	var hud_blocks := occupied.size()
	# 紙城和屍潮的前排都保留讀圖空間，其餘場景優先避開能撲擊的那隻。
	if game.horde or Campaign.STAGES[game.stage_index].id in world.PAPER_STAGES:
		for enemy in game.enemies:
			if enemy.slot >= 0:
				var face: Rect2 = world.face_rect(enemy.id, 0.0)
				if face.has_area():
					occupied.append(face.grow(4.0))
	else:
		var face: Rect2 = world.face_rect(int(game.attacking_enemy().get("id", -1)))
		if face.has_area():
			occupied.append(face.grow(4.0))
	# 先替出手者安排字牌，其餘牌再避開它，避免增援時紅牌被推離頭頂。
	var visible_cards: Array[Dictionary] = []
	for enemy in game.enemies:
		if enemy.slot >= 0:
			if world.attack_visible(enemy.id):
				visible_cards.push_front(enemy)
			else:
				visible_cards.append(enemy)
	var nearest_id := -1
	var closest := INF
	for enemy in visible_cards:
		var depth: float = world.marker_depth(enemy.id)
		if depth < closest and world.marker_visible(enemy.id):
			nearest_id = enemy.id
			closest = depth
	nearest_plate = nearest_id
	for enemy in visible_cards:
		var plate: Control = plates[enemy.id]
		_plate_style(plate, enemy.id, enemy.id == nearest_id)
		var head: Vector3 = world.marker_position(enemy.id)
		plate.visible = world.marker_visible(enemy.id) and not world.camera.is_position_behind(head)
		if not plate.visible:
			continue
		# 只在紅牌下緣顯示剩餘反應時間，不改字牌尺寸或指向。
		var countdown: Polygon2D = plate.get_node("Countdown")
		countdown.visible = world.attack_visible(enemy.id)
		if countdown.visible:
			var fraction: float = game.seconds_left(enemy) / (world.Creature.HORDE_RUSH if game.horde else world.Creature.WINDUP_SECONDS)
			countdown.position = Vector2(4, plate.size.y - 4)
			countdown.scale.x = maxf(1.0, (plate.size.x - 8) * fraction)
		var pin: Vector2 = world.camera.unproject_position(head)
		plate.position = _free_plate_position(pin, plate.size, area, occupied)
		# 出手者在最前方。若後方的臉使紅牌偏離頭頂，優先保留紅牌指向與 HUD。
		if countdown.visible:
			var delta_y := pin.y - plate.position.y - plate.size.y - 16.0
			if absf(delta_y) > 2.0 or absf(pin.x - plate.get_rect().get_center().x) > plate.size.x * 0.5 - 5.0:
				plate.position = _free_plate_position(pin, plate.size, area, occupied.slice(0, hud_blocks))
		var tip := clampf(pin.x - plate.position.x, 7.0, plate.size.x - 7.0)
		plate.get_node("Pointer").position = Vector2(roundf(tip), plate.size.y)
		occupied.append(Rect2(plate.position, plate.size).grow(5.0))

	# Draw far to near inside Markers only. The locked word stays above all other
	# words during recoil, without raising it above the pause card or moving its pin.
	visible_cards.sort_custom(_plate_draws_before)
	for i in visible_cards.size():
		var card: Control = plates[visible_cards[i].id]
		if card.get_index() != i:
			%Markers.move_child(card, i)


func _plate_draws_before(a: Dictionary, b: Dictionary) -> bool:
	if a.id == game.target_id or b.id == game.target_id:
		return a.id != game.target_id
	var depth_a: float = world.marker_depth(a.id)
	var depth_b: float = world.marker_depth(b.id)
	return a.id < b.id if depth_a == depth_b else depth_a > depth_b


func _free_plate_position(pin: Vector2, extent: Vector2, area: Vector2, occupied: Array[Rect2]) -> Vector2:
	var lower := Vector2(12, 57)
	var upper := area - extent - Vector2(12, 101)
	# 箭頭本身高 6 px，尖端距頭頂 10 px，與角色遠近無關。
	var preferred := (pin - Vector2(extent.x * 0.5, extent.y + 16)).round().clamp(lower, upper)
	if not _plate_overlaps(Rect2(preferred, extent), occupied):
		return preferred
	# 最近的空位落在既有詞牌或怪物臉部的邊緣，同時避開左右與上下的遮擋。
	var xs := [preferred.x]
	var ys := [preferred.y]
	for block in occupied:
		xs.append(clampf(floorf(block.position.x - extent.x), lower.x, upper.x))
		xs.append(clampf(ceilf(block.end.x), lower.x, upper.x))
		ys.append(clampf(floorf(block.position.y - extent.y), lower.y, upper.y))
		ys.append(clampf(ceilf(block.end.y), lower.y, upper.y))
	var best := preferred
	var best_cost := INF
	for x: float in xs:
		for y: float in ys:
			var candidate := Vector2(x, y)
			# 優先橫移牌面，讓可滑動的箭頭仍然對準頭頂並維持間距。
			var offset := candidate - preferred
			var miss := maxf(0.0, absf(offset.x) - extent.x * 0.5 + 7.0)
			var cost := offset.y * offset.y + miss * miss + 0.08 * offset.x * offset.x
			if cost < best_cost and not _plate_overlaps(Rect2(candidate, extent), occupied):
				best = candidate
				best_cost = cost
	return best


func _plate_overlaps(rect: Rect2, occupied: Array[Rect2]) -> bool:
	for block in occupied:
		if rect.intersects(block):
			return true
	return false


func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and not event.get_modifiers_mask():
		if event.keycode == KEY_F11 or event.physical_keycode == KEY_F11:
			_toggle_fullscreen()
			get_viewport().set_input_as_handled()
			return
	if loading.busy:
		get_viewport().set_input_as_handled()
		return
	if not event is InputEventKey or not event.pressed or event.echo:
		return
	if event.ctrl_pressed or event.alt_pressed or event.meta_pressed:
		return
	var key: int = event.physical_keycode if event.physical_keycode else event.keycode
	if ending.playing:
		if key in [KEY_ESCAPE, KEY_ENTER, KEY_KP_ENTER, KEY_SPACE]:
			_finish_ending()
		elif key == KEY_F2 and game.campaign_recorder:
			_finish_ending()
			_open_report()
		get_viewport().set_input_as_handled()
		return
	if %HordeReport.visible:
		%HordeReport.handle_key(key)
		get_viewport().set_input_as_handled()
		return
	if key == KEY_F3 and game.state == "paused":
		_set_motion(posmod(world.motion - 1, Scenery.MODES.size()))
		_show_card()
		get_viewport().set_input_as_handled()
		return
	if key == KEY_F2:
		# 首頁顯示正篇歷史，屍潮選關顯示屍潮歷史。戰鬥中先暫停，避免查表時繼續倒數。
		if _recording() and game.state in ["travel", "combat", "boss"]:
			game.pause()
		if %Review.is_visible_in_tree() or title_menu.get_node("%HordeHistory").is_visible_in_tree() or (
				title_menu.get_node("%CampaignHistory").is_visible_in_tree() and not title_menu.get_node("%ConfirmNew").visible):
			_open_report()
			get_viewport().set_input_as_handled()
			return
	if game.state == "ready":
		if title_menu.handle_key(key):
			get_viewport().set_input_as_handled()
		return
	if game.state == "paused" and key in [KEY_LEFT, KEY_RIGHT, KEY_UP, KEY_DOWN,
			KEY_ENTER, KEY_KP_ENTER, KEY_SPACE]:
		# Keep the printed resume shortcut independent of the selected button.
		get_viewport().set_input_as_handled()
		var row := [%Action, %Restart, %ToTitle]
		var index := row.find(get_viewport().gui_get_focus_owner())
		if key in [KEY_LEFT, KEY_RIGHT]:
			var step := 1 if key == KEY_RIGHT else -1
			row[clampi(index + step, 0, row.size() - 1)].grab_focus()
		elif key in [KEY_ENTER, KEY_KP_ENTER]:
			_resume_game()
		elif key == KEY_SPACE and index >= 0:
			row[index].pressed.emit()
		return
	if key in [KEY_ENTER, KEY_KP_ENTER] and game.state in ["victory", "defeat"]:
		var focused := get_viewport().gui_get_focus_owner()
		if focused == %ToTitle:
			_return_to_title()
		elif focused == %Restart:
			_retry_checkpoint()
		elif focused == %Review:
			_open_report()
		elif focused == %WatchAgain:
			_show_ending()
		else:
			_act()
	elif key == KEY_ESCAPE and game.state in ["travel", "combat", "boss", "paused"]:
		if game.state == "paused":
			_resume_game()
		else:
			game.pause()
	elif _preview_left > 0.0:
		get_viewport().set_input_as_handled()
		return
	elif game.state in ["combat", "boss"] and key == KEY_BACKSPACE:
		game.backspace()
	elif game.state in ["combat", "boss"] and (key == KEY_SPACE or key >= KEY_A and key <= KEY_Z):
		# 一般波在第一張詞牌亮起前略過連按。屍潮仍照原規則記錄空場輸入。
		if game.state != "combat" or game.horde or %Bottom.visible:
			game.press(String.chr(key).to_lower())
	else:
		return
	get_viewport().set_input_as_handled()
