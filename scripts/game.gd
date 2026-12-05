extends Node2D

const ArcadeScreen := preload("res://scripts/ui/arcade_screen.gd")
const ArcadeAudio := preload("res://scripts/arcade_audio.gd")
const ArcadeSave := preload("res://scripts/arcade_save.gd")
const CRT := preload("res://scripts/ui/crt.gdshader")
const Screen := ArcadeScreen.Screen
const PAR := [100, 130, 150, 150]
const LevelLoader := preload("res://scripts/level/level_loader.gd")
const PlaytestHUD := preload("res://scripts/ui/playtest_hud.gd")
const PlaytestLog := preload("res://scripts/playtest_log.gd")
const Pip := preload("res://scripts/player/pip.gd")
const BACKGROUNDS := ["Green", "Yellow", "Gray", "Purple"]
const HALF_VIEW := Vector2(240, 135)
const TITLE_IDLE_SECONDS := 15.0

var _title_idle: float
var _stage_number: int
var _arcade: ArcadeScreen
var _save := ArcadeSave.new()
var _crt: ColorRect
var _return_from_settings := Screen.MENU
var _practice: bool
var _debug_run: bool
var _stage_points: int
var _stage_damaged: bool
var _stage_start: Dictionary
var _tally_step: int
var _audio: ArcadeAudio
var _hit_stop: float
var _rank_played: bool
var _menu_axis := Vector2i.ZERO
var _hud: PlaytestHUD
var _log: PlaytestLog
var _finishing: bool
var _cleared: bool
var _freeze: float
var _popup_time: float
var _stage: LevelLoader
var _fruit: int
var _combo: int
var _combo_idle: float
var _next_extra_life := 20000
var _lives := 3
var _best_combo: int
var _defeats: int
var _continues: int
var _continue_left: float
var _game_over: bool
var _run_ended: bool
var _past_seconds: float
var _past_deaths: int
var _past_fruit: int
var _past_fruit_total: int
var _biggest_size: int
var _perks_seen: Array[String]
var _all_sizes: bool
var _collision_debug: bool
var _stats_debug: bool
var _look_ahead: float
var _lead_from: float
var _lead_target: float
var _lead_elapsed: float
var _camera_height: float
var _standing_height: float
var _was_grounded: bool
var _reset_camera: bool
var _shake_time: float
var _drift: float

@onready var _camera: Camera2D = $Camera2D
@onready var _pattern: Sprite2D = $Backdrop/Pattern
@onready var _stats: Label = $HUD/Stats


func _ready() -> void:
	_hud = PlaytestHUD.new()
	$HUD.add_child(_hud)
	_save.load_all()
	_audio = ArcadeAudio.new()
	add_child(_audio)
	_arcade = ArcadeScreen.new()
	_arcade.settings = _save.settings
	_arcade.scores = _save.scores
	$HUD.add_child(_arcade)
	_crt = ColorRect.new()
	_crt.size = Vector2(480, 270)
	_crt.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var crt_material := ShaderMaterial.new()
	crt_material.shader = CRT
	_crt.material = crt_material
	$HUD.add_child(_crt)
	_apply_settings()
	_show_screen(Screen.TITLE)


func _load_stage(number: int, advancing := false) -> void:
	var next := LevelLoader.new()
	next.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(next)
	if not next.load_stage(number, ArcadeScreen.HEROES[_arcade.hero]):
		next.queue_free()
		return
	if is_instance_valid(_stage):
		if advancing:
			next.pip.max_hearts = _stage.pip.max_hearts
			next.pip.hearts = _stage.pip.hearts
			_past_seconds += _log.seconds
			_past_deaths += _log.deaths
			_past_fruit += _fruit
			_past_fruit_total += _stage.fruit_total
		_log.finish()
		remove_child(_stage)
		_stage.queue_free()
	get_tree().paused = false
	_stage = next
	_hud.hero_idle = _arcade.hero_idle_texture()
	_stage_number = number
	_fruit = 0
	_stage_points = 0
	_stage_damaged = false
	_look_ahead = 0.0
	_lead_target = 0.0
	_lead_elapsed = 0.6
	_reset_camera = true
	_stage.pip.died.connect(_on_respawn_camera)
	_shake_time = 0.0
	_stage.show_collision = _collision_debug
	if _all_sizes:
		_stage.pip.largest_size = 2
	_combo = 0
	_combo_idle = 0.0
	_hud.score_popups.clear()
	if not advancing:
		_hud.score = 0
		_next_extra_life = 20000
		_lives = 3
		_best_combo = 0
		_defeats = 0
		_continues = 0
		_past_seconds = 0.0
		_past_deaths = 0
		_past_fruit = 0
		_past_fruit_total = 0
		_biggest_size = 0
		_perks_seen.clear()
	_biggest_size = maxi(_biggest_size, _stage.pip.size_index)
	_game_over = false
	_run_ended = false
	_hud.prompt = ""
	_hud.popup = ""
	_freeze = 0.0
	_hit_stop = 0.0
	_popup_time = 0.0
	_finishing = false
	_cleared = false
	_log = PlaytestLog.new()
	_log.start(_stage.beat_ids)
	_stage.sound_requested.connect(_audio.cue)
	_stage.pip.sound_requested.connect(_audio.cue)
	_stage.points_earned.connect(_add_score)
	_stage.enemy_defeated.connect(_on_enemy_defeated)
	_stage.popup_requested.connect(_show_popup)
	_stage.growth_collected.connect(_on_growth)
	_stage.perk_collected.connect(_on_perk_collected)
	_stage.stage_finishing.connect(_on_stage_finishing)
	_stage.stage_cleared.connect(_on_stage_clear)
	_stage.pip.hit.connect(_on_hit)
	_stage.pip.died.connect(_on_death)
	_stage.pip.life_lost.connect(_on_life_lost)
	_stage.pip.size_changed.connect(_on_size_changed)
	_stage.pip.moved.connect(_on_move)
	_stage.pip.playtest_feedback = true
	_stage.pip.no_room.connect(_show_popup.bind("NO ROOM"))
	_record("", "")
	_stage.fruit_collected.connect(_count_fruit)
	_stage.pip.slam_landed.connect(_on_slam)
	_pattern.texture = load("res://assets/pixel_adventure_1/Background/%s.png" % BACKGROUNDS[number - 1])
	_show_screen(Screen.PLAY)
	_update_view(0.0)
	_camera.force_update_scroll()
	_update_hud()


func _physics_process(delta: float) -> void:
	if _log != null and not get_tree().paused and not _finishing:
		_log.advance(delta)
		_combo_idle += delta
		if _stage.pip.is_on_floor() and _combo_idle >= 1.0:
			_combo = 0


func _on_move(_previous_feet: Vector2, _approach_y: float) -> void:
	_record("", "")


func _record(detail: String, event: String) -> void:
	var location := _stage.pip.position
	_log.record(_stage.beat_at(location.x), location, event, detail)


func _on_size_changed(size_index: int) -> void:
	var mega := _stage.pip.mega_time > 0.0
	_biggest_size = maxi(_biggest_size, 3 if mega else size_index)
	_record("Mega" if mega else Pip.SIZE_NAMES[size_index], "size_change")


func _score_value(points: int) -> int:
	return points * (2 if _stage.pip.mega_time > 0.0 else 1)


func _add_score(points: int, location: Vector2, combo := 0) -> void:
	var earned := _score_value(points)
	_stage_points += earned
	_award_points(earned)
	if location.is_finite():
		_hud.show_points(location, earned, combo)


func _award_points(points: int) -> void:
	_hud.score += points
	while _hud.score >= _next_extra_life:
		_next_extra_life += 40000
		_award_life("score")


func _on_enemy_defeated(kind: String, method: String, points: int, location: Vector2) -> void:
	var previous := _combo
	_combo = mini(8, _combo + 1)
	_combo_idle = 0.0
	_defeats += 1
	_audio.cue("defeat", 1.0 + 0.09 * (_combo - 1))
	if method == "stomp" and _arcade.screen == Screen.PLAY:
		_hit_stop = 0.06
		get_tree().paused = true
	_best_combo = maxi(_best_combo, _combo)
	_add_score(points * _combo, location, _combo)
	_record("%s x%d" % [kind, _combo], "stomp" if method == "stomp" else method)
	if _combo == 8 and previous < 8:
		_award_life("combo")


func _award_life(reason: String) -> void:
	_lives += 1
	_audio.cue("life")
	_record(reason, "1up")
	_show_popup("1UP!")


func _on_death(cause: String) -> void:
	if cause == "pit":
		_stage_damaged = true
	_record(cause, "death")


func _on_hit(cause: String) -> void:
	_stage_damaged = true
	_audio.cue("hurt")
	_combo = 0
	_record(cause, "hit")


func _on_life_lost(cause: String) -> void:
	_lives -= 1
	_audio.cue("death")
	_record("%s, %d remaining" % [cause, _lives], "life_lost")
	if _lives > 0:
		return
	_game_over = true
	_stage.pip.game_over = true
	_continue_left = 9.0
	_arcade.countdown = 9
	_show_screen(Screen.GAME_OVER)
	_record("", "game_over")
	_update_hud()


func _continue_run() -> void:
	_record("", "continue")
	_continues += 1
	_game_over = false
	_hud.popup = ""
	_hud.score = maxi(0, _hud.score - 5000)
	_lives = 3
	_stage.pip.continue_from_checkpoint()
	_show_screen(Screen.PLAY)
	_update_hud()


func _finish_run() -> void:
	_run_ended = true
	_game_over = false
	_rank_played = false
	_arcade.rank = _rank(_hud.score)
	var elapsed := int(_past_seconds + _log.seconds)
	_arcade.stat_values = PackedStringArray([
		"%02d:%02d" % [floori(elapsed / 60.0), elapsed % 60],
		str(_past_deaths + _log.deaths),
		str(_continues),
		"%d OF %d" % [_past_fruit + _fruit, _past_fruit_total + _stage.fruit_total],
		str(_defeats),
		"X%d" % _best_combo,
		"MEGA" if _biggest_size == 3 else Pip.SIZE_NAMES[_biggest_size].to_upper(),
	])
	_log.finish()
	_show_screen(Screen.SCORECARD)


func _rank(points: int) -> String:
	if points >= 110000:
		return "S"
	if points >= 85000:
		return "A"
	return "B" if points >= 60000 else "C"


func _show_popup(message: String) -> void:
	_hud.popup = message
	_popup_time = 2.5
	_hud.queue_redraw()
	_record(message, "popup_shown")


func _on_perk_collected(kind: String, message: String) -> void:
	_record(kind, "perk_collected")
	if kind == "Pineapple":
		_audio.cue("heart")
	elif kind in ["Kiwi", "Bananas"]:
		_audio.cue("perk")
	if kind not in _perks_seen or kind in ["Melon", "Mega", "Pineapple"]:
		if kind not in _perks_seen:
			_perks_seen.append(kind)
		_show_popup(message)


func _on_growth() -> void:
	_freeze = 2.0
	_audio.cue("growth")
	_arcade.growth_text = "MEGA!" if _stage.pip.mega_time > 0.0 else (
		"NORMAL SIZE UNLOCKED" if _stage_number == 1 else "BIG SIZE UNLOCKED")
	_show_screen(Screen.GROWTH)


func _on_stage_finishing() -> void:
	_finishing = true
	_stage.pip.set_physics_process(false)
	_record("", "stage_clear")


func _on_stage_clear() -> void:
	_cleared = true
	_audio.cue("clear")
	var time_bonus := mini(3000, maxi(0, floori(PAR[_stage_number - 1] - _log.seconds)) * 100)
	var no_hit := 0 if _stage_damaged else 5000
	var fruit_percent := floori(100.0 * _fruit / maxi(1, _stage.fruit_total))
	var fruit_bonus := 50 * fruit_percent + (2000 if fruit_percent == 100 else 0)
	var hearts_bonus := 500 * _stage.pip.hearts
	var bonus := time_bonus + no_hit + fruit_bonus + hearts_bonus
	_arcade.tally_labels = PackedStringArray(["STAGE SCORE", "TIME BONUS", "NO HIT BONUS",
		"FRUIT %d OF %d" % [_fruit, _stage.fruit_total],
		"HEARTS LEFT %d" % _stage.pip.hearts, "TOTAL"])
	_arcade.tally_values = [_stage_points, time_bonus, no_hit, fruit_bonus, hearts_bonus,
		_stage_points + bonus]
	_award_points(bonus)
	_log.finish()
	_hud.popup = ""
	_hud.prompt = ""
	_tally_step = 0
	_show_screen(Screen.TALLY)


func _count_fruit() -> void:
	_fruit += 1


func _on_slam(_landing_rectangle: Rect2) -> void:
	_audio.cue("slam")
	_shake_time = 0.25


func _process(delta: float) -> void:
	match _arcade.screen:
		Screen.TITLE:
			_title_idle += delta
			if _title_idle >= TITLE_IDLE_SECONDS:
				_arcade.attract = true
				_show_screen(Screen.SCORES)
		Screen.SCORES:
			if _arcade.attract and _arcade.age >= 5.0:
				_show_screen(Screen.TITLE)
		Screen.INTRO:
			if _arcade.age >= 2.3:
				_show_screen(Screen.PLAY, true)
		Screen.GAME_OVER:
			_continue_left = maxf(0.0, _continue_left - delta)
			_arcade.countdown = ceili(_continue_left)
			if _continue_left == 0.0:
				_finish_run()
		Screen.GROWTH:
			_freeze = maxf(0.0, _freeze - delta)
			if _freeze == 0.0:
				_show_screen(Screen.PLAY)
		Screen.TALLY:
			var stepped := 0
			for index in _arcade.tally_values.size():
				stepped += _arcade.tally_shown(index)
			if stepped / 100 > _tally_step / 100:
				_audio.cue("tick")
				_tally_step = stepped
		Screen.SCORECARD:
			if not _rank_played and _arcade.age >= 1.5:
				_audio.cue("rank")
				_rank_played = true
		Screen.PLAY:
			if _hit_stop > 0.0:
				_hit_stop = maxf(0.0, _hit_stop - delta)
				if _hit_stop == 0.0:
					get_tree().paused = false
			_audio.set_perk_pitch(_stage.pip.shield_time > 0.0, _stage.pip.mega_time > 0.0)
			_update_view(delta)
			_hud.update_score_popups(delta, _stage.get_global_transform_with_canvas())
			_hud.update_prompt(delta)
			_popup_time = maxf(0.0, _popup_time - delta)
			if _popup_time == 0.0:
				_hud.popup = ""
			_update_hud()


func _on_respawn_camera(_cause: String) -> void:
	_reset_camera = true
	_combo = 0


func _update_view(delta: float) -> void:
	var pip := _stage.pip
	var direction := signf(pip.velocity.x)
	if direction != 0.0 and direction != signf(_lead_target):
		_lead_from = _look_ahead
		_lead_target = direction * absf(pip.velocity.x) * 0.18
		_lead_elapsed = 0.0
	if direction != 0.0:
		_lead_elapsed = minf(_lead_elapsed + delta, 0.6)
	_look_ahead = lerpf(_lead_from, _lead_target, smoothstep(0.0, 0.6, _lead_elapsed))

	var feet := pip.position.y
	var grounded := pip.is_on_floor() and pip.velocity.y >= 0.0
	if _reset_camera:
		_camera_height = feet - 60.0
		_standing_height = _camera_height
		_reset_camera = false
	if grounded and not _was_grounded:
		_standing_height = feet - 60.0
	_was_grounded = grounded
	# Keep the landing target while airborne. Edge clearance and fast falls
	# may move the camera until Pip lands again.
	var head := feet - pip.body_dimensions().y
	var margin := HALF_VIEW.y - 48.0
	var target := _standing_height if grounded else _camera_height
	target = clampf(target, feet - margin, head + margin)
	if pip.velocity.y > 200.0:
		# Aim ahead so the easing can keep up with the falling player.
		target = maxf(target, feet + 128.0 - HALF_VIEW.y + pip.velocity.y * 0.1)
	_camera_height = lerpf(_camera_height, target, 1.0 - exp(-10.0 * delta))
	var center := Vector2(pip.position.x + _look_ahead, _camera_height)
	_shake_time = maxf(_shake_time - delta, 0.0)
	if _shake_time > 0.0:
		center += Vector2.from_angle(_shake_time * 140.0) * 3.0
	_camera.position = center.clamp(Vector2(_stage.bounds.position) + HALF_VIEW,
		Vector2(_stage.bounds.end) - HALF_VIEW).round()
	_drift += delta * 3.0
	var scroll := _camera.position * 0.3 + Vector2(_drift, 0)
	_pattern.position = -Vector2(fposmod(scroll.x, 64), fposmod(scroll.y, 64)).floor()
	if not _finishing:
		var prompt := _stage.nearby_prompt()
		if not prompt.is_empty() and prompt != _hud.prompt:
			_record(prompt, "prompt_shown")
		_hud.prompt = prompt
	if _stats_debug:
		_stats.text = "%s   Velocity %.0f, %.0f px/s\nLast jump %.2f high · %.2f across (tiles)" % [
			Pip.SIZE_NAMES[pip.size_index], pip.velocity.x, pip.velocity.y,
			pip.last_jump.x, pip.last_jump.y]
	if _collision_debug:
		_stage.queue_redraw()


func _update_hud() -> void:
	var pip := _stage.pip
	_hud.lives = _lives
	_hud.high_score = _save.high_score()
	_hud.stage_number = _stage_number
	_hud.kiwi = pip.speed_time / 10.0
	_hud.bananas = pip.shield_time / 8.0
	_hud.mega = pip.mega_time / 12.0
	_hud.hearts = pip.hearts
	_hud.max_hearts = pip.max_hearts
	_hud.size_index = pip.size_index
	_hud.largest_size = pip.largest_size
	_hud.queue_redraw()


func _show_screen(screen: ArcadeScreen.Screen, wipe := false) -> void:
	if screen == Screen.TITLE:
		_title_idle = 0.0
		_arcade.attract = false
	_arcade.practice = _practice
	_arcade.stage_number = maxi(1, _stage_number)
	_arcade.lives = _lives
	_arcade.score = _hud.score
	_arcade.high_score = _save.high_score()
	_arcade.show_screen(screen)
	_arcade.opening_wipe = wipe
	get_tree().paused = screen != Screen.PLAY or _hit_stop > 0.0
	if screen in [Screen.INTRO, Screen.PLAY, Screen.TALLY, Screen.GAME_OVER, Screen.GROWTH]:
		_audio.play_music(ArcadeAudio.STAGE_TRACKS[_stage_number - 1])
	elif screen in [Screen.SCORECARD, Screen.CREDITS, Screen.INITIALS]:
		_audio.play_music(ArcadeAudio.ENDING)
	elif screen != Screen.PAUSE and not (screen in [Screen.SETTINGS, Screen.CONTROLS]
			and _return_from_settings == Screen.PAUSE):
		_audio.play_music(ArcadeAudio.TITLE)
	_hud.visible = screen in [Screen.PLAY, Screen.PAUSE]
	_stats.visible = _stats_debug and screen == Screen.PLAY


func _apply_settings() -> void:
	_audio.set_volumes(_save.settings["music"], _save.settings["sound"])
	_crt.visible = _save.settings["crt"]
	if DisplayServer.get_name() != "headless":
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN
			if _save.settings["fullscreen"] else DisplayServer.WINDOW_MODE_WINDOWED)


func _begin_stage(number: int, advancing := false) -> void:
	_load_stage(number, advancing)
	_stage_start = {"score": _hud.score, "lives": _lives, "next": _next_extra_life,
		"best": _best_combo, "defeats": _defeats, "continues": _continues, "size": _biggest_size,
		"perks": _perks_seen.duplicate(), "hearts": _stage.pip.hearts, "max": _stage.pip.max_hearts,
		"past_seconds": _past_seconds, "past_deaths": _past_deaths,
		"past_fruit": _past_fruit, "past_fruit_total": _past_fruit_total}
	_show_screen(Screen.INTRO, true)


func _restart_stage() -> void:
	if _stage_start.is_empty():
		_begin_stage(_stage_number)
		return
	var snapshot := _stage_start
	_load_stage(_stage_number)
	_hud.score = snapshot["score"]
	_lives = snapshot["lives"]
	_next_extra_life = snapshot["next"]
	_best_combo = snapshot["best"]
	_defeats = snapshot["defeats"]
	_continues = snapshot["continues"]
	_biggest_size = snapshot["size"]
	_perks_seen = snapshot["perks"].duplicate()
	_stage.pip.max_hearts = snapshot["max"]
	_stage.pip.hearts = snapshot["hearts"]
	_past_seconds = snapshot["past_seconds"]
	_past_deaths = snapshot["past_deaths"]
	_past_fruit = snapshot["past_fruit"]
	_past_fruit_total = snapshot["past_fruit_total"]
	_show_screen(Screen.INTRO, true)


func _return_to_title() -> void:
	if is_instance_valid(_stage):
		_log.finish()
		remove_child(_stage)
		_stage.queue_free()
		_stage = null
		_log = null
	_practice = false
	_all_sizes = false
	_debug_run = false
	_show_screen(Screen.TITLE, true)


func _open_settings(return_screen: ArcadeScreen.Screen) -> void:
	_return_from_settings = return_screen
	_show_screen(Screen.SETTINGS, true)


func _change_setting(direction: int) -> void:
	var row := _arcade.choice
	if row < 2 and direction != 0:
		var key := "music" if row == 0 else "sound"
		_save.settings[key] = clampi(int(_save.settings[key]) + direction, 0, 8)
	elif row in [2, 3]:
		var key := "fullscreen" if row == 2 else "crt"
		_save.settings[key] = not _save.settings[key]
	else:
		return
	_apply_settings()
	_save.save_settings()


func _unhandled_input(event: InputEvent) -> void:
	if _arcade.screen == Screen.TITLE and (event.is_pressed() or event is InputEventMouseMotion
			or (event is InputEventJoypadMotion and absf(event.axis_value) >= 0.55)):
		_title_idle = 0.0
	if _arcade.screen == Screen.SCORES and _arcade.attract and event.is_pressed() \
			and (event is InputEventKey or event is InputEventJoypadButton):
		_return_to_title()
		get_viewport().set_input_as_handled()
		return
	if event is InputEventKey and event.echo:
		return
	if OS.is_debug_build() and event is InputEventKey and event.pressed and _debug_key(event.physical_keycode):
		get_viewport().set_input_as_handled()
		return
	var accept := event.is_action_pressed(&"jump")
	var start := event.is_action_pressed(&"pause")
	var back := event.is_action_pressed(&"grow")
	if _arcade.screen == Screen.PLAY:
		if start and not _finishing:
			_audio.cue("pause")
			_show_screen(Screen.PAUSE)
			get_viewport().set_input_as_handled()
		return
	var axis := _navigation(event)
	if axis != Vector2i.ZERO and _arcade.screen in [Screen.MENU, Screen.HERO, Screen.PRACTICE,
			Screen.PAUSE, Screen.SETTINGS, Screen.INITIALS]:
		_audio.cue("cursor")
	elif accept or start or back:
		_audio.cue("select")
	match _arcade.screen:
		Screen.TITLE:
			if accept or start:
				_show_screen(Screen.MENU, true)
		Screen.MENU:
			_arcade.choice = posmod(_arcade.choice + axis.y, ArcadeScreen.MENU.size())
			if accept:
				_select_menu()
			elif start or back:
				_return_to_title()
		Screen.HERO:
			_arcade.choice = posmod(_arcade.choice + axis.x, ArcadeScreen.HEROES.size())
			if accept:
				_arcade.hero = _arcade.choice
				_begin_stage(1)
			elif back or start:
				_show_screen(Screen.MENU, true)
		Screen.PRACTICE:
			_arcade.choice = posmod(_arcade.choice + axis.x + axis.y * 2, 4)
			if accept:
				_practice = true
				_begin_stage(_arcade.choice + 1)
			elif back or start:
				_show_screen(Screen.MENU, true)
		Screen.PAUSE:
			_arcade.choice = posmod(_arcade.choice + axis.y, ArcadeScreen.PAUSE.size())
			if start or back:
				_show_screen(Screen.PLAY)
			elif accept:
				_select_pause()
		Screen.SETTINGS:
			_arcade.choice = posmod(_arcade.choice + axis.y, ArcadeScreen.SETTINGS.size())
			if axis.x != 0:
				_change_setting(axis.x)
			if start or back or (accept and _arcade.choice == 5):
				_show_screen(_return_from_settings, true)
			elif accept and _arcade.choice == 4:
				_show_screen(Screen.CONTROLS, true)
			elif accept:
				_change_setting(0)
		Screen.CONTROLS:
			if accept or start or back:
				_show_screen(Screen.SETTINGS, true)
				_arcade.choice = 4
		Screen.TALLY:
			if accept:
				if _practice:
					_show_screen(Screen.MENU, true)
				elif _stage_number == 4:
					_finish_run()
				else:
					_begin_stage(_stage_number + 1, true)
		Screen.GAME_OVER:
			if accept:
				_continue_run()
		Screen.SCORECARD:
			if accept:
				if _practice:
					_show_screen(Screen.MENU, true)
				elif not _debug_run and _save.qualifies(_hud.score):
					_arcade.initials = [0, 0, 0]
					_show_screen(Screen.INITIALS, true)
				else:
					_show_screen(Screen.SCORES, true)
		Screen.INITIALS:
			var slot := _arcade.choice
			_arcade.initials[slot] = posmod(_arcade.initials[slot] - axis.y, 26)
			if accept:
				if slot < 2:
					_arcade.choice += 1
				else:
					var name := ""
					for letter: int in _arcade.initials:
						name += String.chr(65 + letter)
					_save.add_score(name, _hud.score, _stage_number)
					_show_screen(Screen.SCORES, true)
		Screen.SCORES:
			if accept or start or back:
				_return_to_title()
		Screen.CREDITS:
			if accept or start or back:
				_return_to_title()
	get_viewport().set_input_as_handled()


func _navigation(event: InputEvent) -> Vector2i:
	if event is InputEventJoypadMotion:
		var motion := event as InputEventJoypadMotion
		if motion.axis not in [JOY_AXIS_LEFT_X, JOY_AXIS_LEFT_Y]:
			return Vector2i.ZERO
		var discrete := signi(roundi(motion.axis_value)) if absf(motion.axis_value) >= 0.55 else 0
		if motion.axis == JOY_AXIS_LEFT_X and _menu_axis.x != discrete:
			_menu_axis.x = discrete
			return Vector2i(discrete, 0)
		if motion.axis == JOY_AXIS_LEFT_Y and _menu_axis.y != discrete:
			_menu_axis.y = discrete
			return Vector2i(0, discrete)
		return Vector2i.ZERO
	return Vector2i(int(event.is_action_pressed(&"move_right")) - int(event.is_action_pressed(&"move_left")),
		int(event.is_action_pressed(&"move_down")) - int(event.is_action_pressed(&"menu_up")))


func _select_menu() -> void:
	match _arcade.choice:
		0:
			_practice = false
			_debug_run = false
			_all_sizes = false
			_show_screen(Screen.HERO, true)
		1:
			_all_sizes = false
			_debug_run = false
			_show_screen(Screen.PRACTICE, true)
		2:
			_arcade.attract = false
			_show_screen(Screen.SCORES, true)
		3: _open_settings(Screen.MENU)
		4: _show_screen(Screen.CREDITS, true)
		5:
			if _log != null:
				_log.finish()
			get_tree().quit()


func _select_pause() -> void:
	match _arcade.choice:
		0: _show_screen(Screen.PLAY)
		1: _restart_stage()
		2: _open_settings(Screen.PAUSE)
		3: _return_to_title()


func _debug_key(key: Key) -> bool:
	match key:
		KEY_1, KEY_2, KEY_3, KEY_4:
			_practice = false
			_debug_run = true
			_begin_stage(key - KEY_1 + 1)
		KEY_F1:
			if not is_instance_valid(_stage):
				return false
			_all_sizes = true
			_debug_run = true
			_stage.pip.largest_size = 2
		KEY_F2:
			if not is_instance_valid(_stage):
				return false
			_collision_debug = not _collision_debug
			_stage.show_collision = _collision_debug
			_stage.queue_redraw()
		KEY_F3:
			_stats_debug = not _stats_debug
			_stats.visible = _stats_debug and _arcade.screen == Screen.PLAY
		_:
			return false
	return true
