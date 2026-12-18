## Music streams and transitions. The seven melodies live in
## ASSETS/SOUND/MELODY/:
##   Main_menu.ogg, Intermission.ogg, Observe.ogg, Lost_life.ogg,
##   All_Gold_get.ogg, Game_over.ogg, Level_clear.ogg
## Missing files are skipped silently so the game keeps working before the
## audio lands. OBSERVE is the only looping track; jingles play once.
class_name Music_class
extends Node

enum Track { MENU, INTERMISSION, OBSERVE, LOST_LIFE, ALL_GOLD_GET, GAME_OVER, LEVEL_CLEAR }

const DIR:String = "res://ASSETS/SOUND/MELODY"
const SFX_DIR:String = "res://ASSETS/SOUND/SFX"
const EXTENSIONS:Array[String] = [".ogg", ".wav", ".mp3"]
const SFX_NAMES:Array[String] = [
	"step_A", "step_B", "ladder_A", "ladder_B",
	"tube_walk_A", "tube_walk_B",
	"get_gold", "floor_shoot", "falling_down",
]
# The menu theme is not looped by the stream: it plays, rests, restarts.
const MENU_GAP_SECONDS:float = 1.0
# Silence between LOST_LIFE and the level intro melody.
const GAP_SECONDS:float = 0.6
const FADE_SECONDS:float = 0.6
const WAIT_POLL_SECONDS:float = 0.05
const WAIT_CAP_SECONDS:float = 12.0

signal jingle_finished(track:int)

var jingle_player:AudioStreamPlayer
var bg_player:AudioStreamPlayer
var streams:Dictionary = {}
var sfx_streams:Dictionary = {}
# Small pool so alternating step sounds never cut each other off.
var sfx_players:Array[AudioStreamPlayer] = []
# User volume controls: percentage of full volume (options overlay).
var music_volume:int = 70
var sfx_volume:int = 80
var sfx_cursor:int = 0
var current_jingle:int = -1
var menu_repeat:bool = false
var bg_fade:Tween = null

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	jingle_player = AudioStreamPlayer.new()
	jingle_player.name = "Jingle"
	add_child(jingle_player)
	jingle_player.finished.connect(_on_jingle_finished)
	bg_player = AudioStreamPlayer.new()
	bg_player.name = "Background"
	add_child(bg_player)
	for track:int in Track.values():
		var stream:AudioStream = _load_stream(track)
		if stream != null:
			streams[track] = stream
	for sound_name:String in SFX_NAMES:
		var sfx:AudioStream = _load_sfx(sound_name)
		if sfx != null:
			sfx_streams[sound_name] = sfx
	for index:int in 3:
		var player:AudioStreamPlayer = AudioStreamPlayer.new()
		player.name = "Sfx%d" % index
		add_child(player)
		sfx_players.append(player)
	set_music_volume(music_volume)
	set_sfx_volume(sfx_volume)
	_ensure_master_limiter()

# A ceiling on the master bus: when music and effects overlap the mix
# must not clip - over-the-ceiling peaks are heard as crackle.
func _ensure_master_limiter() -> void:
	var bus:int = AudioServer.get_bus_index("Master")
	if bus < 0:
		return
	for index:int in AudioServer.get_bus_effect_count(bus):
		if AudioServer.get_bus_effect(bus, index) is AudioEffectLimiter:
			return
	var limiter:AudioEffectLimiter = AudioEffectLimiter.new()
	limiter.ceiling_db = -1.0
	AudioServer.add_bus_effect(bus, limiter)

# Volume is a percentage (0..100); 0 is silence.
func set_music_volume(percent:int) -> void:
	music_volume = clampi(percent, 0, 100)
	jingle_player.volume_db = _volume_db(music_volume)
	bg_player.volume_db = _volume_db(music_volume)

func set_sfx_volume(percent:int) -> void:
	sfx_volume = clampi(percent, 0, 100)
	for player:AudioStreamPlayer in sfx_players:
		player.volume_db = _volume_db(sfx_volume)

func _volume_db(percent:int) -> float:
	if percent <= 0:
		return -80.0
	return 20.0 * log(percent / 100.0) / log(10.0)

func _track_name(track:int) -> String:
	match track:
		Track.MENU:
			return "Main_menu"
		Track.INTERMISSION:
			return "Intermission"
		Track.OBSERVE:
			return "Observe"
		Track.LOST_LIFE:
			return "Lost_life"
		Track.ALL_GOLD_GET:
			return "All_Gold_get"
		Track.GAME_OVER:
			return "Game_over"
		Track.LEVEL_CLEAR:
			return "Level_clear"
	return ""

func _load_stream(track:int) -> AudioStream:
	for extension:String in EXTENSIONS:
		var path:String = DIR + "/" + _track_name(track) + extension
		if not ResourceLoader.exists(path):
			continue
		var stream:AudioStream = load(path)
		if stream == null:
			continue
		if track == Track.OBSERVE:
			_set_loop(stream)
		return stream
	return null

func _set_loop(stream:AudioStream) -> void:
	if stream is AudioStreamWAV:
		(stream as AudioStreamWAV).loop_mode = AudioStreamWAV.LOOP_FORWARD
	elif "loop" in stream:
		stream.set("loop", true)

func has_track(track:int) -> bool:
	return streams.has(track)

func _load_sfx(sound_name:String) -> AudioStream:
	for extension:String in EXTENSIONS:
		var path:String = SFX_DIR + "/" + sound_name + extension
		if not ResourceLoader.exists(path):
			continue
		var stream:AudioStream = load(path)
		if stream != null:
			return stream
	return null

# A hard stop in the middle of a sample clicks; a very short fade lands
# the sound softly instead (the fall whoosh stops as the feet touch down).
const STOP_FADE_SECONDS:float = 0.05

func stop_sfx(sound_name:String) -> void:
	if not sfx_streams.has(sound_name):
		return
	for player:AudioStreamPlayer in sfx_players:
		if player.playing and player.stream == sfx_streams[sound_name]:
			_fade_out_player(player)

func _fade_out_player(player:AudioStreamPlayer) -> void:
	_kill_fade(player)
	var fade:Tween = create_tween()
	fade.tween_property(player, "volume_db", -40.0, STOP_FADE_SECONDS)
	fade.tween_callback(func() -> void:
		player.stop()
		player.volume_db = _volume_db(sfx_volume)
		if player.has_meta("sfx_fade"):
			player.remove_meta("sfx_fade"))
	player.set_meta("sfx_fade", fade)

# The voice may be taken for another effect while its fade is running.
# get_meta() only honors a non-null default, so the key is checked first:
# asking for a missing key with a null default is an engine error.
func _kill_fade(player:AudioStreamPlayer) -> void:
	if not player.has_meta("sfx_fade"):
		return
	var running:Variant = player.get_meta("sfx_fade")
	player.remove_meta("sfx_fade")
	if running is Tween and (running as Tween).is_valid():
		(running as Tween).kill()

# One-shot sound effect by file name. Priority settles clashes: the floor
# shot (2) outranks a gold pickup (1) and drops it while sounding; equal
# sounds share the pool and the oldest voice yields when the pool is full.
# A forced effect is never dropped - only the voice it lands on is chosen
# by the rules above.
func play_sfx(sound_name:String, priority:int = 1, force:bool = false) -> void:
	if not sfx_streams.has(sound_name) or sfx_players.is_empty():
		return
	if not force:
		for candidate:AudioStreamPlayer in sfx_players:
			if candidate.playing and int(candidate.get_meta("sfx_priority", 0)) > priority:
				return
	var player:AudioStreamPlayer = null
	for candidate:AudioStreamPlayer in sfx_players:
		if not candidate.playing:
			player = candidate
			break
	if player == null:
		player = sfx_players[sfx_cursor]
	sfx_cursor = (sfx_cursor + 1) % sfx_players.size()
	_kill_fade(player)
	player.set_meta("sfx_priority", priority)
	player.volume_db = _volume_db(sfx_volume)
	player.stream = sfx_streams[sound_name]
	player.play()

# Pausing the game freezes the gameplay effects where they are: a falling
# or shot sound must not keep ringing over the pause window, and it must
# carry on from the very same sample when the game resumes. The music is
# untouched - it keeps playing over the pause window.
func pause_all_sfx() -> void:
	for player:AudioStreamPlayer in sfx_players:
		if player.playing:
			player.stream_paused = true

func resume_all_sfx() -> void:
	for player:AudioStreamPlayer in sfx_players:
		player.stream_paused = false

# Menu theme: one-shot with a rest, then again from the beginning.
func play_menu() -> void:
	menu_repeat = true
	_play_jingle(Track.MENU)

func stop_menu() -> void:
	menu_repeat = false
	if current_jingle == Track.MENU:
		jingle_player.stop()
		current_jingle = -1

func play_jingle(track:int) -> void:
	menu_repeat = false
	_play_jingle(track)

func _play_jingle(track:int) -> void:
	if not streams.has(track):
		return
	if bg_fade != null:
		bg_fade.kill()
		bg_fade = null
	jingle_player.stream = streams[track]
	jingle_player.play()
	current_jingle = track

func _on_jingle_finished() -> void:
	var track:int = current_jingle
	current_jingle = -1
	if track == Track.MENU and menu_repeat:
		await get_tree().create_timer(MENU_GAP_SECONDS, false).timeout
		if menu_repeat and current_jingle == -1:
			_play_jingle(Track.MENU)
		return
	jingle_finished.emit(track)

func is_jingle_playing() -> bool:
	return jingle_player.playing

# Skippable intro: START fades the sounding jingle out and stops it, so a
# pending wait_jingle_end loop returns at once.
var jingle_fade:Tween = null

func skip_jingle() -> void:
	if not jingle_player.playing:
		return
	if jingle_fade != null:
		jingle_fade.kill()
	jingle_fade = create_tween()
	jingle_fade.tween_property(jingle_player, "volume_db", -40.0, FADE_SECONDS)
	jingle_fade.tween_callback(func() -> void:
		jingle_player.stop()
		current_jingle = -1
		jingle_player.volume_db = _volume_db(music_volume)
		jingle_fade = null)

# Menu melody down to zero over the fade - never a mid-note cut. The
# exit into the editor winds the tune out before the screen darkens.
func fade_out_menu() -> void:
	menu_repeat = false
	if not jingle_player.playing:
		return
	if jingle_fade != null:
		jingle_fade.kill()
		jingle_fade = null
	jingle_fade = create_tween()
	jingle_fade.tween_property(jingle_player, "volume_db", -40.0, FADE_SECONDS)
	await jingle_fade.finished
	jingle_player.stop()
	current_jingle = -1
	jingle_player.volume_db = _volume_db(music_volume)
	jingle_fade = null

# Waits until the current jingle ends. With no audio playing (missing
# files) falls back to `fallback` seconds so flows never hang.
func wait_jingle_end(fallback:float) -> void:
	if not jingle_player.playing:
		if fallback > 0.0:
			await get_tree().create_timer(fallback, false).timeout
		return
	var cap:SceneTreeTimer = get_tree().create_timer(WAIT_CAP_SECONDS, false)
	while jingle_player.playing and cap.time_left > 0.0:
		await get_tree().create_timer(WAIT_POLL_SECONDS, false).timeout

func silence_gap() -> void:
	await get_tree().create_timer(GAP_SECONDS, false).timeout

# Room background: always starts from the beginning.
func play_observe() -> void:
	if bg_fade != null:
		bg_fade.kill()
		bg_fade = null
	if not streams.has(Track.OBSERVE):
		return
	bg_player.volume_db = _volume_db(music_volume)
	bg_player.stream = streams[Track.OBSERVE]
	bg_player.play()

func stop_observe() -> void:
	if bg_fade != null:
		bg_fade.kill()
		bg_fade = null
	bg_player.stop()
	bg_player.volume_db = _volume_db(music_volume)

# Used at LEVEL_CLEAR: the background sinks under the exit jingle.
func fade_out_observe() -> void:
	if not bg_player.playing or bg_fade != null:
		return
	bg_fade = create_tween()
	bg_fade.tween_property(bg_player, "volume_db", -40.0, FADE_SECONDS)
	bg_fade.tween_callback(bg_player.stop)
	bg_fade.tween_callback(func() -> void: bg_player.volume_db = _volume_db(music_volume))
