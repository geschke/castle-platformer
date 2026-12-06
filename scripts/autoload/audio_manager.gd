extends Node
## Sound effects, loops and music. Every file is optional: a missing sound plays nothing and
## logs one line per id ("[audio] missing: coin"). Files dropped into the folders later are
## picked up without code changes.
##
## Effects: assets/audio/sfx/<id>.wav, or variants <id>_1.wav, <id>_2.wav ... (numbered
## variants win over the plain file, so a placeholder <id>.wav steps aside on its own).
## Ids starting with "arnold_" play on the Voice bus, all others on SFX.
## Music: assets/audio/music/<group>_*.ogg for the groups castle, menu and gameover.

const SFX_DIR := "res://assets/audio/sfx/"
const MUSIC_DIR := "res://assets/audio/music/"
const SFX_EXTENSIONS := ["wav", "ogg"]
const POOL_SIZE := 8                  # effects playing at the same time
const PITCH_VARIATION := 0.04         # +-4 % pitch per effect
const VOICE_PITCH_VARIATION := 0.03   # Arnold's voice: +-3 %
const MIN_REPEAT_TIME := 0.05         # the same id at most this often (seconds)
const MAX_VARIANTS := 20

const MUSIC_GROUPS := ["castle", "menu", "gameover"]
const MUSIC_CROSSFADE := 2.0          # seconds from one track to the next
const MUSIC_FADE_OUT := 0.5           # stopping the music (game over, leaving it)
const PAUSE_MUSIC_DUCK_DB := -8.0     # music is this much quieter while the game is paused
const SILENT_DB := -60.0

var rng := RandomNumberGenerator.new()

var _variants: Dictionary = {}        # id -> Array[AudioStream] (empty = missing)
var _last_variant: Dictionary = {}    # id -> index played last
var _last_time: Dictionary = {}       # id -> msec of the last start
var _reported: Dictionary = {}        # ids already logged as missing
var _pool: Array[AudioStreamPlayer] = []
var _next_voice: int = 0
var _loops: Dictionary = {}           # id -> AudioStreamPlayer

# Music: two players, the new track fades in on one while the old one fades out on the other.
var _music: Array[AudioStreamPlayer] = []
var _music_active: int = 0
var _music_tween: Tween
var _group: String = ""               # group playing now ("" = none)
var _track: String = ""               # file playing now
var _bag: Array = []                  # castle: tracks left in this round
var _last_track: String = ""          # castle: the track played last (no direct repeat)
var _ducked: bool = false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS  # menu sounds and music go on in the pause
	rng.randomize()
	for i in POOL_SIZE:
		var p := AudioStreamPlayer.new()
		add_child(p)
		_pool.append(p)
	for i in 2:
		var m := AudioStreamPlayer.new()
		m.bus = "Music"
		m.volume_db = SILENT_DB
		m.finished.connect(_on_music_finished.bind(m))
		add_child(m)
		_music.append(m)
	var settings := get_node_or_null("/root/Settings")
	if settings != null:
		settings.changed.connect(apply_volumes)
	apply_volumes()


# --- Effects -------------------------------------------------------------------------------

## Plays one variant of the effect. false when there is no file (no error) or it was just played.
func play_sfx(id: String) -> bool:
	var streams := _streams(id)
	if streams.is_empty():
		return false
	var now := Time.get_ticks_msec()
	if _last_time.has(id) and now - int(_last_time[id]) < int(MIN_REPEAT_TIME * 1000.0):
		return false
	_last_time[id] = now
	var index := pick_variant(streams.size(), int(_last_variant.get(id, -1)), rng)
	_last_variant[id] = index
	var p := _free_player()
	p.stream = streams[index]
	p.bus = bus_for(id)
	var spread := VOICE_PITCH_VARIATION if is_voice(id) else PITCH_VARIATION
	p.pitch_scale = 1.0 + rng.randf_range(-spread, spread)
	p.play()
	return true


## true when the effect has at least one file.
func has_sfx(id: String) -> bool:
	return not _streams(id).is_empty()


## A sound that repeats until stop_loop() (the burning fireplace). One player per id.
func play_loop(id: String) -> bool:
	if _loops.has(id):
		return true
	var streams := _streams(id)
	if streams.is_empty():
		return false
	var p := AudioStreamPlayer.new()
	p.stream = streams[0]
	p.bus = bus_for(id)
	p.finished.connect(p.play)  # start again from the beginning
	add_child(p)
	p.play()
	_loops[id] = p
	return true


func stop_loop(id: String) -> void:
	if _loops.has(id):
		_loops[id].queue_free()
		_loops.erase(id)


## Volume of a running loop, 0 to 1 (the water spout gets louder as Arnold comes closer).
func set_loop_volume(id: String, volume: float) -> void:
	if _loops.has(id):
		_loops[id].volume_db = volume_to_db(volume)


func stop_all_loops() -> void:
	for id in _loops.keys():
		stop_loop(id)


func is_looping(id: String) -> bool:
	return _loops.has(id)


static func is_voice(id: String) -> bool:
	return id.begins_with("arnold_")


static func bus_for(id: String) -> String:
	return "Voice" if is_voice(id) else "SFX"


## Pure: index of the variant to play, never the same twice in a row (when there are two or more).
static func pick_variant(count: int, last: int, random: RandomNumberGenerator) -> int:
	if count <= 1:
		return 0
	if last < 0 or last >= count:
		return random.randi_range(0, count - 1)
	var pick := random.randi_range(0, count - 2)  # one of the others
	return pick + 1 if pick >= last else pick


## File paths of an effect: the numbered variants, otherwise the plain file.
static func variant_paths(id: String) -> Array:
	var out := []
	for i in range(1, MAX_VARIANTS + 1):
		var found := _existing("%s%s_%d" % [SFX_DIR, id, i])
		if found == "":
			break
		out.append(found)
	if out.is_empty():
		var plain := _existing(SFX_DIR + id)
		if plain != "":
			out.append(plain)
	return out


static func _existing(base: String) -> String:
	for ext in SFX_EXTENSIONS:
		if ResourceLoader.exists("%s.%s" % [base, ext]):
			return "%s.%s" % [base, ext]
	return ""


func _streams(id: String) -> Array:
	if not _variants.has(id):
		var list := []
		for path in variant_paths(id):
			var s := load(path) as AudioStream
			if s != null:
				list.append(s)
		_variants[id] = list
		if list.is_empty():
			_report_missing(id)
	return _variants[id]


func _report_missing(name: String) -> void:
	if not _reported.has(name):
		_reported[name] = true
		print("[audio] missing: %s" % name)


func _free_player() -> AudioStreamPlayer:
	for i in POOL_SIZE:
		var p := _pool[(_next_voice + i) % POOL_SIZE]
		if not p.playing:
			_next_voice = (_next_voice + i + 1) % POOL_SIZE
			return p
	var oldest := _pool[_next_voice]  # all busy: cut the oldest
	_next_voice = (_next_voice + 1) % POOL_SIZE
	return oldest


# --- Music ---------------------------------------------------------------------------------

## Switches to a music group (castle, menu, gameover). Nothing happens when it plays already,
## so a room change never touches the music. castle plays its tracks as a shuffle bag, menu and
## gameover loop their first track.
func play_music(group: String) -> void:
	if group == _group:
		return
	_group = group
	var track := _pick_track(group)
	if track == "":
		_report_missing("music " + group)
		_fade_out_active(MUSIC_FADE_OUT)
		_track = ""
		return
	_start_track(track, MUSIC_CROSSFADE)


## Fades the music out (game over, leaving it). play_music() starts it again.
func stop_music(fade: float = MUSIC_FADE_OUT) -> void:
	_group = ""
	_track = ""
	_fade_out_active(fade)


func music_group() -> String:
	return _group


func current_track() -> String:
	return _track


## All files of a music group, sorted ("" groups and a missing folder give none).
static func tracks(group: String) -> Array:
	var out := []
	if not DirAccess.dir_exists_absolute(MUSIC_DIR):
		return out
	for file in ResourceLoader.list_directory(MUSIC_DIR):
		if file.begins_with(group + "_") and file.get_extension() == "ogg":
			out.append(MUSIC_DIR + file)
	out.sort()
	return out


## Pure shuffle bag: takes the next track from `bag`. An empty bag is refilled with all tracks
## in a new random order (Fisher-Yates), and the first of the new round is never `last`.
## Returns {"track": path ("" without tracks), "bag": the rest}.
static func next_track(bag: Array, all: Array, last: String, random: RandomNumberGenerator) -> Dictionary:
	if all.is_empty():
		return {"track": "", "bag": []}
	var b := bag.duplicate()
	if b.is_empty():
		b = all.duplicate()
		for i in range(b.size() - 1, 0, -1):
			var j := random.randi_range(0, i)
			var tmp = b[i]
			b[i] = b[j]
			b[j] = tmp
		if b.size() > 1 and b[0] == last:
			var k := random.randi_range(1, b.size() - 1)
			b[0] = b[k]
			b[k] = last
	var track: String = b.pop_front()
	return {"track": track, "bag": b}


func _pick_track(group: String) -> String:
	var all := tracks(group)
	if group != "castle":
		return all[0] if not all.is_empty() else ""
	_bag = _bag.filter(func(t: String) -> bool: return all.has(t))
	var result := next_track(_bag, all, _last_track, rng)
	_bag = result["bag"]
	_last_track = result["track"]
	return result["track"]


func _start_track(path: String, fade: float) -> void:
	var stream := load(path) as AudioStream
	if stream == null:
		_report_missing(path)
		return
	if stream is AudioStreamOggVorbis:
		(stream as AudioStreamOggVorbis).loop = _group != "castle"  # castle: once through, then the next
	var old := _music[_music_active]
	_music_active = 1 - _music_active
	var new := _music[_music_active]
	_track = path
	new.stream = stream
	new.volume_db = SILENT_DB
	new.play()
	if _music_tween:
		_music_tween.kill()
	_music_tween = create_tween().set_parallel()
	_music_tween.tween_property(new, "volume_db", 0.0, fade)
	if old.playing:
		_music_tween.tween_property(old, "volume_db", SILENT_DB, fade)
		_music_tween.chain().tween_callback(old.stop)


func _fade_out_active(fade: float) -> void:
	if _music_tween:
		_music_tween.kill()
	_music_tween = create_tween().set_parallel()
	for m in _music:
		if m.playing:
			_music_tween.tween_property(m, "volume_db", SILENT_DB, fade)
	_music_tween.chain().tween_callback(func() -> void:
		for m in _music:
			m.stop())


func _process(_delta: float) -> void:
	# castle: fade into the next track shortly before this one ends.
	var active := _music[_music_active]
	if _group == "castle" and active.playing and active.stream != null:
		var length := active.stream.get_length()
		if length > MUSIC_CROSSFADE * 2.0 and length - active.get_playback_position() <= MUSIC_CROSSFADE:
			_next_castle_track()
	# Quieter music while the running game is paused (pause menu, map, inventory).
	var duck: bool = get_tree().paused and _group == "castle"
	if duck != _ducked:
		_ducked = duck
		apply_volumes()


func _next_castle_track() -> void:
	var track := _pick_track("castle")
	if track != "":
		_start_track(track, MUSIC_CROSSFADE)


func _on_music_finished(player: AudioStreamPlayer) -> void:
	if player != _music[_music_active]:
		return  # the old track of a crossfade
	if _group == "castle":
		_next_castle_track()  # a track shorter than two crossfades
	elif _group != "":
		player.play()  # loops without loop flag (wav, mp3)


# --- Volume --------------------------------------------------------------------------------

## M: all sound on/off (stored in the settings). A name field takes the key first.
func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("mute"):
		var settings := get_node_or_null("/root/Settings")
		if settings != null:
			var muted := not bool(settings.get_value("muted"))
			settings.set_value("muted", muted)
			GameState.toast.emit(tr("Sound off") if muted else tr("Sound on"))
		get_viewport().set_input_as_handled()


## Pure: volume 0..1 to decibels, 0 = silent.
static func volume_to_db(volume: float) -> float:
	if volume <= 0.001:
		return SILENT_DB
	return linear_to_db(clampf(volume, 0.0, 1.0))


## Bus volumes from the settings (music, sfx, voice, muted), plus the pause duck.
func apply_volumes() -> void:
	var settings := get_node_or_null("/root/Settings")
	if settings == null:
		return
	for pair in [["Music", "music"], ["SFX", "sfx"], ["Voice", "voice"]]:
		var bus := AudioServer.get_bus_index(pair[0])
		if bus < 0:
			continue
		var volume := float(settings.get_value(pair[1]))
		var db := volume_to_db(volume)
		if pair[0] == "Music" and _ducked:
			db += PAUSE_MUSIC_DUCK_DB
		AudioServer.set_bus_volume_db(bus, db)
		AudioServer.set_bus_mute(bus, volume <= 0.001)
	AudioServer.set_bus_mute(0, bool(settings.get_value("muted")))
