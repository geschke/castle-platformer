extends SceneTree
## Writes ugly but distinguishable placeholder sounds for the priority-1 effects into
## assets/audio/sfx/<id>.wav (mono, 44.1 kHz, 16 bit). Never overwrites: an id that already
## has any file (plain or numbered variant) is skipped. Real recordings named <id>_1.wav ...
## win over the placeholder anyway (see audio_manager.gd), or simply overwrite <id>.wav.
##
##   godot --headless --path . -s tools/make_placeholder_sounds.gd
##   godot --headless --path . --import

const OUT := "res://assets/audio/sfx/"
const RATE := 44100

## id -> [shape, start Hz, end Hz, seconds]. Shapes: tone (sweep), noise, beeps (two short
## tones), steps (four clicks).
const SOUNDS := {
	"arnold_land_heavy": ["tone", 180, 120, 0.4],
	"arnold_fall_hurt": ["tone", 260, 90, 1.2],
	"arnold_get_up": ["tone", 140, 220, 0.5],
	"arnold_hit": ["tone", 520, 380, 0.25],
	"arnold_bump": ["tone", 330, 300, 0.15],
	"land_soft": ["noise", 0, 0, 0.12],
	"land_heavy": ["noise", 0, 0, 0.35],
	"ladder_step": ["steps", 900, 900, 0.12],
	"coin": ["beeps", 1320, 1760, 0.3],
	"key_pickup": ["beeps", 880, 1320, 0.6],
	"item_pickup": ["beeps", 660, 990, 0.4],
	"posthorn": ["beeps", 523, 784, 1.0],
	"door_open": ["tone", 300, 600, 0.8],
	"door_locked": ["steps", 200, 200, 0.4],
	"door_unlock": ["beeps", 400, 800, 0.5],
	"secret_wall": ["noise", 0, 0, 1.5],
	"lever_pull": ["steps", 500, 300, 0.5],
	"water_splash": ["noise", 0, 0, 0.7],
	"pit_fall": ["tone", 1200, 200, 1.2],
	"enemy_stomp": ["tone", 700, 200, 0.2],
	"life_lost": ["tone", 600, 150, 1.2],
	"ui_move": ["tone", 1500, 1500, 0.05],
	"ui_select": ["tone", 1000, 1200, 0.12],
	"ui_back": ["tone", 700, 500, 0.12],
	"lighter_click": ["steps", 2500, 2500, 0.5],
	"fire_burst": ["noise", 0, 0, 0.7],
	"treasure_get": ["beeps", 523, 1046, 3.0],
	"chair_unfold": ["steps", 700, 400, 0.4],
	"seesaw_tip": ["steps", 300, 120, 0.7],
	"tape_cut": ["noise", 0, 0, 0.4],
	"water_trickle": ["noise", 0, 0, 2.0],
}


func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(OUT)
	var made := 0
	for id in SOUNDS:
		if _has_file(id):
			print("%-20s skipped (exists)" % id)
			continue
		var spec: Array = SOUNDS[id]
		var wav := AudioStreamWAV.new()
		wav.format = AudioStreamWAV.FORMAT_16_BITS
		wav.mix_rate = RATE
		wav.stereo = false
		wav.data = _render(spec[0], float(spec[1]), float(spec[2]), float(spec[3]))
		wav.save_to_wav(ProjectSettings.globalize_path(OUT + id + ".wav"))
		print("%-20s written" % id)
		made += 1
	print("%d placeholder sounds written. Now run: godot --headless --path . --import" % made)
	quit()


func _has_file(id: String) -> bool:
	for name in [id, id + "_1"]:
		for ext in ["wav", "ogg"]:
			if FileAccess.file_exists("%s%s.%s" % [OUT, name, ext]):
				return true
	return false


## 16-bit little-endian samples at -3 dB peak with short fades at both ends.
func _render(shape: String, f0: float, f1: float, seconds: float) -> PackedByteArray:
	var n := int(seconds * RATE)
	var bytes := PackedByteArray()
	bytes.resize(n * 2)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(shape + str(f0) + str(seconds))
	var phase := 0.0
	for i in n:
		var t := float(i) / RATE
		var k := float(i) / n
		var v := 0.0
		match shape:
			"tone":
				phase += TAU * lerpf(f0, f1, k) / RATE
				v = signf(sin(phase)) * 0.5 + sin(phase) * 0.5  # a bit buzzy on purpose
			"noise":
				v = rng.randf_range(-1.0, 1.0) * (1.0 - k)
			"beeps":
				var second := k >= 0.5
				phase += TAU * (f1 if second else f0) / RATE
				v = sin(phase) * (0.0 if fmod(k, 0.5) > 0.42 else 1.0)
			"steps":
				var local := fmod(t, seconds / 4.0)
				phase += TAU * lerpf(f0, f1, k) / RATE
				v = sin(phase) * maxf(0.0, 1.0 - local * 60.0)
		var fade := minf(1.0, minf(i, n - i) / (RATE * 0.005))
		var s := int(clampf(v * fade * 0.7, -1.0, 1.0) * 32767.0)
		bytes.encode_s16(i * 2, s)
	return bytes
