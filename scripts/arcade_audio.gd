extends Node

const MUSIC_PATH := "res://assets/music/"
const RETRO := "Juhani Junkala [Retro Game Music Pack] "
const STAGE_TRACKS := [RETRO + "Level 1.ogg", RETRO + "Level 2.ogg", RETRO + "Level 3.ogg",
	"adventure/Juhani Junkala [Chiptune Adventures] 1. Stage 1.ogg"]
const TITLE := RETRO + "Title Screen.ogg"
const ENDING := RETRO + "Ending.ogg"
const MUSIC := &"Music"
const SFX := &"SFX"
# The nonzero steps are evenly spaced within each range, with anchors at 1, 3, and 8.
const VOLUME_DB := [-30.0, -22.0, -14.0, -12.0, -10.0, -8.0, -6.0, -4.0]
const QUIET_CUE_GAIN_DB := {"land": 16.0, "shrink": 4.0, "hurt": 4.0, "cursor": 6.0, "tick": 4.0}
const GENERAL := "General Sounds/"
const JUMPS := "Movement/Jumping and Landing/sfx_movement_jump"
const SOUNDS := {
	"jump": JUMPS + "1.wav",
	"double_jump": JUMPS + "3.wav",
	"wall_jump": JUMPS + "4.wav",
	"land": JUMPS + "9_landing.wav",
	"land_big": GENERAL + "Impacts/sfx_sounds_impact4.wav",
	"grow": GENERAL + "Positive Sounds/sfx_sounds_powerup2.wav",
	"shrink": GENERAL + "Positive Sounds/sfx_sounds_powerup4.wav",
	"locked": GENERAL + "Negative Sounds/sfx_sounds_error1.wav",
	"slam": "Explosions/Short/sfx_exp_short_hard3.wav",
	"defeat": GENERAL + "Impacts/sfx_sounds_impact2.wav",
	"fruit": GENERAL + "Coins/sfx_coin_single1.wav",
	"perk": GENERAL + "Positive Sounds/sfx_sounds_powerup1.wav",
	"heart": GENERAL + "Positive Sounds/sfx_sounds_powerup5.wav",
	"life": GENERAL + "Fanfares/sfx_sounds_fanfare1.wav",
	"hurt": GENERAL + "Negative Sounds/sfx_sounds_damage1.wav",
	"death": "Movement/Falling Sounds/sfx_sounds_falling2.wav",
	"checkpoint": GENERAL + "Interactions/sfx_sounds_interaction6.wav",
	"box": GENERAL + "Impacts/sfx_sounds_impact5.wav",
	"block": GENERAL + "Impacts/sfx_sounds_impact9.wav",
	"trampoline": JUMPS + "5.wav",
	"arrow": JUMPS + "2.wav",
	"crash": GENERAL + "Impacts/sfx_sounds_impact12.wav",
	"seed": "Weapons/Single Shot Sounds/sfx_weapon_singleshot1.wav",
	"cursor": GENERAL + "Menu Sounds/sfx_menu_move1.wav",
	"select": GENERAL + "Menu Sounds/sfx_menu_select1.wav",
	"tick": GENERAL + "Menu Sounds/sfx_menu_move2.wav",
	"rank": GENERAL + "Fanfares/sfx_sounds_fanfare2.wav",
	"growth": GENERAL + "Fanfares/sfx_sounds_fanfare3.wav",
	"clear": GENERAL + "Positive Sounds/sfx_sounds_powerup9.wav",
	"pause": GENERAL + "Pause Sounds/sfx_sounds_pause1_in.wav",
}
const LOOPS := {
	"fan": "Movement/Vehicles/sfx_vehicle_plainloop.wav",
	"saw": "Movement/Vehicles/sfx_vehicle_engineloop.wav",
	"fire": "General Sounds/Weird Sounds/sfx_sound_noise.wav",
	"grind": "Movement/Vehicles/sfx_vehicle_carloop2.wav",
}

var _music: AudioStreamPlayer
var _track := ""
var _last_cue: Dictionary[String, int]


func _ready() -> void:
	_ensure_bus(MUSIC)
	_ensure_bus(SFX)
	_music = AudioStreamPlayer.new()
	_music.bus = MUSIC
	_music.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(_music)


func _ensure_bus(bus: StringName) -> void:
	if AudioServer.get_bus_index(bus) < 0:
		AudioServer.add_bus()
		AudioServer.set_bus_name(AudioServer.bus_count - 1, bus)


func set_volumes(music: int, sound: int) -> void:
	_volume(MUSIC, music)
	_volume(SFX, sound)


func _volume(bus: StringName, value: int) -> void:
	var index := AudioServer.get_bus_index(bus)
	var step := clampi(value, 0, VOLUME_DB.size())
	AudioServer.set_bus_mute(index, step == 0)
	AudioServer.set_bus_volume_db(index, VOLUME_DB[maxi(0, step - 1)])


func play_music(path: String) -> void:
	if path == _track:
		return
	_track = path
	var stream := load(MUSIC_PATH + path) as AudioStreamOggVorbis
	stream.loop = true
	_music.stream = stream
	_music.pitch_scale = 1.0
	if DisplayServer.get_name() != "headless":
		_music.play()


func set_perk_pitch(shield: bool, mega: bool) -> void:
	_music.pitch_scale = 1.15 if mega else (1.1 if shield else 1.0)


func cue(name: String, pitch := 1.0) -> void:
	var now := Time.get_ticks_msec()
	if now - _last_cue.get(name, -100) < 30:
		return
	_last_cue[name] = now
	var player := AudioStreamPlayer.new()
	player.bus = SFX
	player.volume_db = float(QUIET_CUE_GAIN_DB.get(name, 0.0))
	player.pitch_scale = pitch
	player.stream = load("res://assets/sfx/" + str(SOUNDS[name]))
	add_child(player)
	player.finished.connect(player.queue_free, CONNECT_ONE_SHOT)
	if DisplayServer.get_name() == "headless":
		player.queue_free()
	else:
		player.play()


static func ambient(host: Node2D, name: String) -> AudioStreamPlayer2D:
	var source := load("res://assets/sfx/" + str(LOOPS[name])) as AudioStreamWAV
	var stream := source.duplicate() as AudioStreamWAV
	stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
	stream.loop_begin = 0
	stream.loop_end = roundi(stream.get_length() * stream.mix_rate)
	var player := AudioStreamPlayer2D.new()
	player.stream = stream
	player.bus = SFX
	player.volume_db = -24.0
	player.max_distance = 248.0
	player.attenuation = 1.6
	host.add_child(player)
	return player


static func set_ambient(player: AudioStreamPlayer2D, active: bool) -> void:
	if player == null or DisplayServer.get_name() == "headless":
		return
	if active and not player.playing:
		player.play()
	elif not active and player.playing:
		player.stop()


func _exit_tree() -> void:
	if is_instance_valid(_music):
		_music.stop()
		_music.stream = null
