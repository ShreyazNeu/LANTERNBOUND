class_name GameSFX
extends Node
## Original synthesized environmental and feedback sound effects; no music.

const RATE: int = 24000
const MAX_VOICES: int = 7
const FOOTSTEP_COOLDOWN_MS: int = 140
const FOOTSTEP_VOICE_BUDGET: int = 4
const FOOTSTEP_PITCHES := [0.94, 1.02, 0.97, 1.06, 1.00, 0.96, 1.04]
const NAMES := ["attack", "dash", "beacon", "pickup", "damage", "enemy_down", "boss_defeated", "phase", "gate_open", "clear", "death", "telegraph", "enemy_attack", "click", "step", "water_step"]

var _volume: float = 0.7
var _voices: Array[AudioStreamPlayer] = []
var _sounds: Dictionary = {}
var _last_play: Dictionary = {}
var _rng := RandomNumberGenerator.new()
var _step_serial: int = 0


func _ready() -> void:
	_rng.seed = 725182
	for kind in NAMES:
		_sounds[kind] = _make_sound(kind)
	for i in range(MAX_VOICES):
		var voice := AudioStreamPlayer.new()
		voice.volume_db = linear_to_db(maxf(0.0001, _volume * 0.7))
		add_child(voice)
		_voices.append(voice)


func _exit_tree() -> void:
	for voice in _voices:
		if is_instance_valid(voice):
			voice.stop()
			voice.stream = null
	_sounds.clear()
	_voices.clear()
	_last_play.clear()
	_step_serial = 0


func set_volume(value: float) -> void:
	_volume = clampf(value, 0.0, 1.0)
	for voice in _voices:
		voice.volume_db = linear_to_db(maxf(0.0001, _volume * 0.70))


func _is_footstep(label: String) -> bool:
	return label == "step" or label == "water_step"


func _cooldown_key(label: String) -> String:
	return "footstep" if _is_footstep(label) else label


func _cooldown_allows(label: String, now: int) -> bool:
	var cooldown: int = FOOTSTEP_COOLDOWN_MS if _is_footstep(label) else (92 if label == "telegraph" else 45)
	return now - int(_last_play.get(_cooldown_key(label), -10000)) >= cooldown


func _next_step_pitch() -> float:
	var pitch: float = float(FOOTSTEP_PITCHES[_step_serial])
	_step_serial = (_step_serial + 1) % FOOTSTEP_PITCHES.size()
	return pitch


func play(kind: String) -> void:
	if DisplayServer.get_name() == "headless" or _volume <= 0.001 or _voices.is_empty():
		return
	var label: String = kind.to_lower()
	match label:
		"hurt": label = "damage"
		"hit": label = "attack"
		"death_player": label = "death"
		"enemy_attack_start": label = "telegraph"
		"pause", "resume", "menu": label = "click"
		"shard", "heart", "spark": label = "pickup"
		"ward_blocked": label = "telegraph"
		"ward_guard_down": label = "enemy_down"
		"ward_broken": label = "beacon"
	if not _sounds.has(label):
		return
	var now: int = Time.get_ticks_msec()
	if not _cooldown_allows(label, now):
		return
	_last_play[_cooldown_key(label)] = now
	var footstep: bool = _is_footstep(label)
	if footstep:
		var occupied: int = 0
		for voice in _voices:
			if voice.playing:
				occupied += 1
		if occupied >= FOOTSTEP_VOICE_BUDGET:
			return
	var selected: AudioStreamPlayer = null
	for voice in _voices:
		if not voice.playing:
			selected = voice
			break
	if selected == null:
		# Preserve important state-change cues if combat fills the voice pool.
		if not label in ["death", "boss_defeated", "beacon", "gate_open", "clear", "damage"]:
			return
		selected = _voices[0]
		selected.stop()
	selected.stream = _sounds[label]
	selected.pitch_scale = _next_step_pitch() if footstep else 1.0
	selected.play()


func _make_sound(kind: String) -> AudioStreamWAV:
	var duration: float = 0.2
	match kind:
		"attack": duration = 0.24
		"dash": duration = 0.23
		"beacon": duration = 0.62
		"pickup": duration = 0.18
		"damage": duration = 0.25
		"enemy_down": duration = 0.30
		"boss_defeated": duration = 1.15
		"phase": duration = 0.46
		"gate_open": duration = 0.88
		"clear": duration = 0.75
		"death": duration = 0.95
		"telegraph": duration = 0.18
		"enemy_attack": duration = 0.19
		"click": duration = 0.055
		"step": duration = 0.070
		"water_step": duration = 0.115
	var n: int = roundi(duration * RATE)
	var pcm := PackedByteArray()
	pcm.resize(n * 2)
	var phase: float = 0.0
	var phase2: float = 0.0
	var low_noise: float = 0.0
	var low_noise2: float = 0.0
	for i in range(n):
		var t: float = float(i) / float(RATE)
		var u: float = t / duration
		var noise: float = _rng.randf_range(-1.0, 1.0)
		low_noise = lerpf(low_noise, noise, 0.16)
		low_noise2 = lerpf(low_noise2, noise, 0.025)
		var airy: float = noise - low_noise
		var f: float = 220.0
		var f2: float = 700.0
		var tone: float = 0.0
		var a: float = 0.0
		var click_env: float = exp(-t * 40.0)
		var decay: float = pow(maxf(0.0, 1.0 - u), 2.3)
		var swell: float = sin(PI * u)
		match kind:
			"attack":
				f = lerpf(880.0, 140.0, u)
				f2 = lerpf(1600.0, 500.0, u)
				tone = 0.27 * sin(phase) + 0.10 * sin(phase2) + 0.23 * low_noise + 0.06 * airy
				a = decay * minf(1.0, t * 92.0)
			"dash":
				f = lerpf(180.0, 78.0, u)
				f2 = lerpf(850.0, 300.0, u)
				tone = 0.14 * sin(phase) + 0.48 * low_noise + 0.07 * airy
				a = swell * (1.0 - u) + click_env * 0.2
			"beacon":
				f = lerpf(500.0, 1450.0, u)
				f2 = lerpf(1400.0, 2000.0, u)
				tone = 0.22 * sin(phase) + 0.05 * sin(phase2 + 2.0 * low_noise) + 0.09 * airy + 0.08 * low_noise
				a = swell * (0.75 + 0.25 * sin(t * 47.0))
			"pickup":
				f = lerpf(920.0, 1660.0, u)
				f2 = lerpf(1600.0, 3400.0, u)
				tone = 0.27 * sin(phase) + 0.11 * sin(phase2) + 0.05 * airy
				a = decay * minf(1.0, t * 200.0)
			"damage":
				f = lerpf(145.0, 55.0, u)
				f2 = lerpf(240.0, 100.0, u)
				tone = 0.42 * sin(phase) + 0.12 * sin(phase2) + 0.34 * low_noise
				a = decay * minf(1.0, t * 100.0)
			"enemy_down":
				f = lerpf(270.0, 85.0, u)
				f2 = lerpf(690.0, 120.0, u)
				tone = 0.19 * sin(phase) + 0.1 * sin(phase2 + low_noise) + 0.31 * low_noise + 0.08 * airy
				a = decay * minf(1.0, t * 60.0)
			"boss_defeated":
				f = lerpf(150.0, 28.0, u)
				f2 = lerpf(340.0, 95.0, u)
				tone = 0.32 * sin(phase) + 0.13 * sin(phase2) + 0.54 * low_noise2 + 0.05 * airy
				a = decay * minf(1.0, t * 20.0) * (0.7 + 0.3 * sin(t * 53.0))
			"phase":
				f = lerpf(91.0, 170.0, u)
				f2 = 61.0 + u * 15.0
				tone = 0.21 * sin(phase) + 0.28 * sin(phase2) + 0.31 * low_noise
				a = swell * (0.7 + 0.3 * sin(t * 60.0))
			"gate_open":
				f = lerpf(110.0, 260.0, u)
				f2 = lerpf(320.0, 550.0, u)
				tone = 0.26 * sin(phase) + 0.16 * sin(phase2 + u * u * 20.0) + 0.35 * low_noise2
				a = swell * (0.85 + 0.15 * sin(t * 81.0))
			"clear":
				f = lerpf(500.0, 1380.0, u)
				f2 = lerpf(715.0, 2200.0, u)
				tone = 0.10 * sin(phase) + 0.08 * sin(phase2) + 0.27 * low_noise + 0.06 * airy
				a = swell
			"death":
				f = lerpf(190.0, 40.0, u)
				f2 = lerpf(320.0, 65.0, u)
				tone = 0.21 * sin(phase) + 0.13 * sin(phase2) + 0.21 * low_noise
				a = decay * minf(1.0, t * 14.0)
			"telegraph":
				f = lerpf(380.0, 650.0, u)
				tone = 0.14 * sin(phase) + 0.05 * low_noise
				a = swell
			"enemy_attack":
				f = lerpf(460.0, 150.0, u)
				f2 = lerpf(650.0, 230.0, u)
				tone = 0.15 * sin(phase) + 0.09 * sin(phase2) + 0.28 * low_noise
				a = decay * minf(1.0, t * 105.0)
			"click":
				f = lerpf(370.0, 220.0, u)
				tone = 0.22 * sin(phase) + 0.16 * airy
				a = decay * minf(1.0, t * 400.0)
			"step":
				# Tiny dry impact: dull transient with fine filtered grit, no melody.
				f = lerpf(116.0, 64.0, u)
				tone = 0.036 * sin(phase) + 0.125 * low_noise2 + 0.032 * low_noise
				a = decay * minf(1.0, t * 230.0)
			"water_step":
				# Muffled splash: a soft low-noise ripple with a short falling chirp.
				f = lerpf(190.0, 76.0, u)
				f2 = lerpf(480.0, 126.0, u)
				tone = 0.018 * sin(phase) + 0.012 * sin(phase2 + low_noise * 4.0) + 0.062 * low_noise + 0.018 * airy
				a = swell * (1.0 - u) * minf(1.0, t * 105.0)
		phase += TAU * f / float(RATE)
		phase2 += TAU * f2 / float(RATE)
		var edge: float = minf(1.0, minf(t * 300.0, (duration - t) * 160.0))
		var val: int = roundi(clampf(tone * a * edge, -1.0, 1.0) * 32000.0)
		pcm.encode_s16(i * 2, val)
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = RATE
	stream.stereo = false
	stream.data = pcm
	return stream
