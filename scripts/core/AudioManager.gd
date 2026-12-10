extends Node

# High-craft procedural 44.1kHz layered SFX synthesizer for Lion Slayer.
# Also automatically loads any custom .ogg/.wav files placed in res://assets/sfx/<name>.ogg|.wav!

const SAMPLE_RATE := 44100
const SETTINGS_PATH := "user://settings.json"
var _streams: Dictionary = {}
var _pools: Dictionary = {} # sfx_name -> Array[AudioStream] (multi-sample CC0 Foley pools)
var _last_pool_idx: Dictionary = {}
var _players: Array[AudioStreamPlayer] = []
var _next_player: int = 0
var _music_player: AudioStreamPlayer
var _ambience_player: AudioStreamPlayer
var _music_tracks: Dictionary = {}
var _ambience_stream: AudioStreamWAV
var _current_music_act: int = -1 # -1 = none, 0..2 = Acts 1..3, 99 = Title Screen jungle drums

var master_vol: float = 0.85
var sfx_vol: float = 0.85
var music_vol: float = 0.75
var ambience_vol: float = 0.70
var muted: bool = false
var music_muted: bool = false

func _ready() -> void:
	load_settings()
	for i in range(12):
		var p := AudioStreamPlayer.new()
		add_child(p)
		_players.append(p)
	_music_player = AudioStreamPlayer.new()
	add_child(_music_player)
	_ambience_player = AudioStreamPlayer.new()
	add_child(_ambience_player)
	_build_sounds()
	_build_ambient_music()
	_ambience_stream = _make_savanna_ambience()
	_apply_volumes()

func set_master_vol(v: float) -> void:
	master_vol = clampf(v, 0.0, 1.0)
	_apply_volumes()

func set_sfx_vol(v: float) -> void:
	sfx_vol = clampf(v, 0.0, 1.0)
	_apply_volumes()

func set_music_vol(v: float) -> void:
	music_vol = clampf(v, 0.0, 1.0)
	_apply_volumes()

func set_ambience_vol(v: float) -> void:
	ambience_vol = clampf(v, 0.0, 1.0)
	_apply_volumes()

func _apply_volumes() -> void:
	var m := 0.0 if muted else master_vol
	var sfx_lin := m * sfx_vol
	var mus_lin := 0.0 if music_muted else (m * music_vol)
	var amb_lin := m * ambience_vol

	var sfx_db := -80.0 if sfx_lin <= 0.001 else (linear_to_db(sfx_lin) - 11.0)
	var mus_db := -80.0 if mus_lin <= 0.001 else (linear_to_db(mus_lin) - 5.0)
	var amb_db := -80.0 if amb_lin <= 0.001 else (linear_to_db(amb_lin) - 13.0)

	for p in _players:
		p.volume_db = sfx_db
	if _music_player:
		_music_player.volume_db = mus_db
		if mus_lin <= 0.001:
			_music_player.stop()
		elif _current_music_act >= 0 and not _music_player.playing and _music_tracks.has(_current_music_act):
			_music_player.stream = _music_tracks[_current_music_act]
			_music_player.play()
	if _ambience_player:
		_ambience_player.volume_db = amb_db
		if amb_lin <= 0.001:
			_ambience_player.stop()
		elif _current_music_act >= 0 and not _ambience_player.playing and _ambience_stream != null:
			_ambience_player.stream = _ambience_stream
			_ambience_player.play()

func save_settings() -> void:
	var f := FileAccess.open(SETTINGS_PATH, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify({
			"master_vol": master_vol,
			"sfx_vol": sfx_vol,
			"music_vol": music_vol,
			"ambience_vol": ambience_vol,
		}))
		f.close()

func load_settings() -> void:
	if not FileAccess.file_exists(SETTINGS_PATH):
		return
	var f := FileAccess.open(SETTINGS_PATH, FileAccess.READ)
	if not f:
		return
	var parsed = JSON.parse_string(f.get_as_text())
	f.close()
	if typeof(parsed) == TYPE_DICTIONARY:
		master_vol = clampf(float(parsed.get("master_vol", 0.85)), 0.0, 1.0)
		sfx_vol = clampf(float(parsed.get("sfx_vol", 0.85)), 0.0, 1.0)
		music_vol = clampf(float(parsed.get("music_vol", 0.75)), 0.0, 1.0)
		ambience_vol = clampf(float(parsed.get("ambience_vol", 0.70)), 0.0, 1.0)

func set_title_music() -> void:
	_current_music_act = 99
	if _music_player and not muted and not music_muted and master_vol * music_vol > 0.001:
		if _music_tracks.has(99):
			if _music_player.stream != _music_tracks[99] or not _music_player.playing:
				_music_player.stream = _music_tracks[99]
				_music_player.play()
	if _ambience_player and not muted and master_vol * ambience_vol > 0.001:
		if _ambience_stream != null and not _ambience_player.playing:
			_ambience_player.stream = _ambience_stream
			_ambience_player.play()
	_apply_volumes()

func set_act_music(act_idx: int) -> void:
	_current_music_act = clampi(act_idx, 0, 2)
	if _music_player and not muted and not music_muted and master_vol * music_vol > 0.001:
		if _music_tracks.has(_current_music_act):
			_music_player.stream = _music_tracks[_current_music_act]
			_music_player.play()
	if _ambience_player and not muted and master_vol * ambience_vol > 0.001:
		if _ambience_stream != null and not _ambience_player.playing:
			_ambience_player.stream = _ambience_stream
			_ambience_player.play()
	_apply_volumes()

func toggle_music() -> bool:
	music_muted = not music_muted
	_apply_volumes()
	return not music_muted

func _make_savanna_ambience() -> AudioStreamWAV:
	# Soft looping savanna wind breeze + subtle distant night crickets/embers
	var dur := 4.0
	var n := int(SAMPLE_RATE * dur)
	var data := PackedByteArray(); data.resize(n * 2)
	var lp1 := 0.0
	var lp2 := 0.0
	var ph_c := 0.0
	for i in range(n):
		var t := float(i) / float(n)
		var sec := t * dur
		var raw := randf_range(-1.0, 1.0)
		var swell := 0.55 + 0.45 * sin(t * TAU)
		lp1 = lerpf(lp1, raw, 0.018)
		lp2 = lerpf(lp2, lp1, 0.04)
		var wind := lp2 * 1.45 * swell
		# Gentle distant cricket pulse
		var chirp_gate := maxf(0.0, sin(sec * 3.14159 * 2.0) - 0.65) * 2.8
		ph_c += TAU * 3850.0 / float(SAMPLE_RATE)
		var cricket := sin(ph_c) * (0.5 + 0.5 * sin(sec * 72.0)) * chirp_gate * 0.04
		_write_sample(data, i, clampf((wind + cricket) * 0.45, -1.0, 1.0))
	var wav := _pack_wav(data)
	wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
	wav.loop_begin = 0
	wav.loop_end = n
	return wav

func _build_ambient_music() -> void:
	# Opening Title Screen: evocative looping jungle drums (djembe bass + syncopated congas + shaker + kalimba motif)
	_music_tracks[99] = _make_jungle_drums_loop()
	# 3 looping procedural dark-fantasy savanna ambient loops (4s each, seamless)
	_music_tracks[0] = _make_ambient_loop(110.0, [110.0, 146.83, 164.81, 130.81], 4.0, 1.0) # Act 1: warm savanna pentatonic pulse
	_music_tracks[1] = _make_ambient_loop(92.5, [92.5, 110.0, 123.47, 87.31], 4.0, 1.25)   # Act 2: tense twilight canyon
	_music_tracks[2] = _make_ambient_loop(73.42, [73.42, 87.31, 77.78, 65.41], 4.0, 1.6)   # Act 3: bloodmoon citadel heartbeat

func _make_jungle_drums_loop() -> AudioStreamWAV:
	# 4-second seamless 120 BPM (8-beat, 16-sixteenth-note) African jungle djembe & conga groove
	var dur := 4.0
	var n := int(SAMPLE_RATE * dur)
	var data := PackedByteArray(); data.resize(n * 2)
	# 16 sixteenth-note steps (each 0.25s)
	var bass_pat  := [1.0, 0.0, 0.0, 0.55, 0.0, 0.0, 0.85, 0.0, 1.0, 0.0, 0.45, 0.0, 0.0, 0.70, 0.0, 0.0]
	var mid_pat   := [0.0, 0.0, 0.75, 0.0, 0.90, 0.0, 0.0, 0.65, 0.0, 0.60, 0.0, 0.85, 0.80, 0.0, 0.65, 0.0]
	var slap_pat  := [0.0, 0.35, 0.0, 0.0, 0.0, 0.40, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.45, 0.55]
	var kalimba_f := [220.0, 0.0, 261.63, 0.0, 293.66, 0.0, 329.63, 0.0, 293.66, 0.0, 261.63, 0.0, 220.0, 0.0, 196.0, 0.0]

	var ph_drone := 0.0
	var lp_shaker := 0.0
	for i in range(n):
		var sec := float(i) / float(SAMPLE_RATE)
		var step_f := sec / 0.25
		var step := int(step_f) % 16
		var dt := fmod(sec, 0.25)

		# Deep djembe bass
		var s := 0.0
		var b_amp := float(bass_pat[step])
		if b_amp > 0.0:
			var f_b := lerpf(118.0, 56.0, minf(1.0, dt * 11.0))
			s += tanh(sin(TAU * f_b * dt) * 1.5) * exp(-dt * 12.0) * 0.62 * b_amp

		# Mid conga / djembe tone
		var m_amp := float(mid_pat[step])
		if m_amp > 0.0:
			var f_m := lerpf(245.0, 168.0, minf(1.0, dt * 15.0))
			s += (sin(TAU * f_m * dt) * 0.7 + sin(TAU * f_m * 1.52 * dt) * 0.22) * exp(-dt * 18.0) * 0.46 * m_amp

		# High djembe slap
		var sl_amp := float(slap_pat[step])
		if sl_amp > 0.0:
			var f_s := lerpf(480.0, 310.0, minf(1.0, dt * 22.0))
			s += (sin(TAU * f_s * dt) * 0.45 + randf_range(-0.5, 0.5) * exp(-dt * 42.0)) * exp(-dt * 24.0) * 0.36 * sl_amp

		# Subtle rhythmic savanna shaker on every 16th note
		var raw := randf_range(-1.0, 1.0)
		lp_shaker = lerpf(lp_shaker, raw, 0.35)
		var sh_env := exp(-dt * 28.0) * (0.16 if (step % 2 == 0) else 0.09)
		s += (raw - lp_shaker) * sh_env

		# Warm wooden kalimba / marimba pentatonic motif
		var kf := float(kalimba_f[step])
		if kf > 0.0:
			s += (sin(TAU * kf * dt) * 0.75 + sin(TAU * kf * 2.0 * dt) * 0.18) * exp(-dt * 7.5) * 0.22

		# Subtle deep savanna drone bed
		ph_drone += TAU * 110.0 / float(SAMPLE_RATE)
		s += sin(ph_drone) * 0.12

		_write_sample(data, i, clampf(s * 0.68, -1.0, 1.0))
	var wav := _pack_wav(data)
	wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
	wav.loop_begin = 0
	wav.loop_end = n
	return wav

func _make_ambient_loop(drone_f: float, notes: Array, dur: float, pulse_rate: float) -> AudioStreamWAV:
	var n := int(SAMPLE_RATE * dur)
	var data := PackedByteArray(); data.resize(n * 2)
	var ph_d := 0.0
	var ph_m := 0.0
	var ph_p := 0.0
	var lp := 0.0
	for i in range(n):
		var t := float(i) / float(n)
		var sec := t * dur
		# Warm low drone
		ph_d += TAU * drone_f / float(SAMPLE_RATE)
		var drone := (sin(ph_d) * 0.55 + sin(ph_d * 1.5) * 0.22) * (0.65 + 0.35 * sin(t * TAU))
		# Slow evolving melody note per second
		var note_idx := int(sec) % notes.size()
		var local_t := fmod(sec, 1.0)
		var mf := float(notes[note_idx]) * 2.0
		ph_m += TAU * mf / float(SAMPLE_RATE)
		var m_env := sin(local_t * PI) * exp(-local_t * 1.6)
		var mel := sin(ph_m) * m_env * 0.24
		# Soft tribal drum / heartbeat pulse
		var beat := fmod(sec * pulse_rate, 1.0)
		ph_p += TAU * lerpf(92.0, 46.0, minf(1.0, beat * 5.0)) / float(SAMPLE_RATE)
		var drum := sin(ph_p) * exp(-beat * 14.0) * 0.32
		# Subtle wind hush
		lp = lerpf(lp, randf_range(-1.0, 1.0), 0.025)
		var wind := lp * 0.14
		var sample := (drone * 0.42 + mel * 1.15 + drum * 1.10 + wind) * 0.58
		_write_sample(data, i, sample)
	var wav := _pack_wav(data)
	wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
	wav.loop_begin = 0
	wav.loop_end = n
	return wav

func play(sfx_name: String, pitch_jitter: float = 0.05) -> void:
	if muted:
		return
	var stream: AudioStream = null
	if _pools.has(sfx_name):
		var pool: Array = _pools[sfx_name]
		if not pool.is_empty():
			var idx: int = randi() % pool.size()
			if pool.size() > 1 and idx == int(_last_pool_idx.get(sfx_name, -1)):
				idx = (idx + 1) % pool.size()
			_last_pool_idx[sfx_name] = idx
			stream = pool[idx]
	elif _streams.has(sfx_name):
		stream = _streams[sfx_name]
	if stream == null:
		return
	var p: AudioStreamPlayer = _players[_next_player]
	_next_player = (_next_player + 1) % _players.size()
	p.stream = stream
	p.pitch_scale = randf_range(1.0 - pitch_jitter, 1.0 + pitch_jitter)
	p.play()

func _build_sounds() -> void:
	_streams["click"] = _make_wood_click()
	_streams["card_draw"] = _make_card_slide(0.11, true)
	_streams["card_discard"] = _make_card_slide(0.13, false)
	_streams["card_play"] = _make_card_play()
	_streams["card_exhaust"] = _make_exhaust_burn()
	_streams["slash"] = _make_claw_slash()
	_streams["heavy_hit"] = _make_heavy_impact()
	_streams["block"] = _make_shield_clang()
	_streams["buff"] = _make_chord_shimmer([392.0, 493.88, 587.33, 783.99], 0.34)
	_streams["debuff"] = _make_roar_debuff()
	_streams["poison"] = _make_poison_bubble()
	_streams["heal"] = _make_chord_shimmer([523.25, 659.25, 783.99, 1046.5], 0.42)
	_streams["gold"] = _make_coin_clink()
	_streams["potion"] = _make_potion_glug()
	_streams["victory"] = _make_victory_drum_roll()
	_streams["defeat"] = _make_fanfare([293.66, 261.63, 233.08, 174.61], 0.20, 0.42)
	_streams["smith"] = _make_shield_clang()

	# Load real recorded CC0 Foley multi-sample pools from res://assets/sfx/ (e.g. slash_1.ogg..slash_3.ogg or slash.ogg)
	for key in _streams.keys():
		var pool: Array = []
		for i in range(1, 6):
			for ext in [".ogg", ".wav"]:
				var p_idx := "res://assets/sfx/%s_%d%s" % [key, i, ext]
				if ResourceLoader.exists(p_idx):
					var st := load(p_idx) as AudioStream
					if st:
						pool.append(st)
						break
		if pool.is_empty():
			for ext in [".ogg", ".wav"]:
				var p_single := "res://assets/sfx/%s%s" % [key, ext]
				if ResourceLoader.exists(p_single):
					var st2 := load(p_single) as AudioStream
					if st2:
						pool.append(st2)
						break
		if not pool.is_empty():
			_pools[key] = pool

func _make_wood_click() -> AudioStreamWAV:
	var n := int(SAMPLE_RATE * 0.055)
	var data := PackedByteArray(); data.resize(n * 2)
	var ph := 0.0
	for i in range(n):
		var t := float(i) / float(n)
		var env := exp(-t * 14.0)
		ph += TAU * lerpf(920.0, 420.0, t) / float(SAMPLE_RATE)
		var s := (sin(ph) * 0.7 + randf_range(-0.3, 0.3) * exp(-t * 28.0)) * env * 0.42
		_write_sample(data, i, s)
	return _pack_wav(data)

func _make_card_slide(dur: float, rising: bool) -> AudioStreamWAV:
	var n := int(SAMPLE_RATE * dur)
	var data := PackedByteArray(); data.resize(n * 2)
	var lp := 0.0
	var hp := 0.0
	var prev_raw := 0.0
	for i in range(n):
		var t := float(i) / float(n)
		var env := sin(t * PI) * (1.0 - t * 0.35)
		var raw := randf_range(-1.0, 1.0)
		var cutoff := lerpf(0.18, 0.62, t) if rising else lerpf(0.55, 0.14, t)
		lp = lerpf(lp, raw, cutoff)
		hp = raw - prev_raw
		prev_raw = raw
		var snap := hp * exp(-pow((t - (0.72 if rising else 0.25)) * 16.0, 2.0)) * 0.35
		_write_sample(data, i, (lp * 0.48 + snap) * env * 0.55)
	return _pack_wav(data)

func _make_card_play() -> AudioStreamWAV:
	var n := int(SAMPLE_RATE * 0.14)
	var data := PackedByteArray(); data.resize(n * 2)
	var ph := 0.0
	var lp := 0.0
	for i in range(n):
		var t := float(i) / float(n)
		var env := (1.0 - t) * minf(1.0, t * 24.0)
		ph += TAU * lerpf(320.0, 680.0, pow(t, 0.7)) / float(SAMPLE_RATE)
		lp = lerpf(lp, randf_range(-1.0, 1.0), 0.35)
		var s := (sin(ph) * 0.45 + sin(ph * 2.0) * 0.15 + lp * 0.30 * (1.0 - t)) * env * 0.52
		_write_sample(data, i, s)
	return _pack_wav(data)

func _make_exhaust_burn() -> AudioStreamWAV:
	# Fiery whoosh + crackle pop + fading embers
	var n := int(SAMPLE_RATE * 0.36)
	var data := PackedByteArray(); data.resize(n * 2)
	var lp := 0.0
	var ph := 0.0
	for i in range(n):
		var t := float(i) / float(n)
		var env := sin(minf(1.0, t * 2.2) * PI * 0.5) * pow(1.0 - t, 1.3)
		var raw := randf_range(-1.0, 1.0)
		lp = lerpf(lp, raw, lerpf(0.45, 0.08, t))
		var crackle := (randf_range(-1.0, 1.0) if randf() < 0.015 else 0.0) * 0.9
		ph += TAU * lerpf(240.0, 85.0, t) / float(SAMPLE_RATE)
		var s := (lp * 0.55 + sin(ph) * 0.25 + crackle * 0.35) * env * 0.65
		_write_sample(data, i, s)
	return _pack_wav(data)

func _make_claw_slash() -> AudioStreamWAV:
	var n := int(SAMPLE_RATE * 0.19)
	var data := PackedByteArray(); data.resize(n * 2)
	var lp := 0.0
	var ph := 0.0
	for i in range(n):
		var t := float(i) / float(n)
		var env := exp(-t * 9.5) * minf(1.0, t * 55.0)
		var raw := randf_range(-1.0, 1.0)
		lp = lerpf(lp, raw, lerpf(0.75, 0.12, t))
		ph += TAU * lerpf(540.0, 120.0, pow(t, 0.5)) / float(SAMPLE_RATE)
		var bite := sin(ph) * 0.45 + sin(ph * 2.7) * 0.20
		_write_sample(data, i, (lp * 0.55 + bite * 0.50) * env * 0.72)
	return _pack_wav(data)

func _make_heavy_impact() -> AudioStreamWAV:
	var n := int(SAMPLE_RATE * 0.30)
	var data := PackedByteArray(); data.resize(n * 2)
	var ph := 0.0
	var lp := 0.0
	for i in range(n):
		var t := float(i) / float(n)
		var env := exp(-t * 7.5) * minf(1.0, t * 70.0)
		ph += TAU * lerpf(155.0, 38.0, pow(t, 0.45)) / float(SAMPLE_RATE)
		lp = lerpf(lp, randf_range(-1.0, 1.0), lerpf(0.65, 0.06, t))
		var sub := tanh(sin(ph) * 1.8) * 0.65
		var crunch := lp * exp(-t * 16.0) * 0.55
		_write_sample(data, i, (sub + crunch) * env * 0.80)
	return _pack_wav(data)

func _make_shield_clang() -> AudioStreamWAV:
	# Metallic bronze buckler ring using inharmonic bell partials
	var n := int(SAMPLE_RATE * 0.28)
	var data := PackedByteArray(); data.resize(n * 2)
	var freqs := [340.0, 518.0, 812.0, 1290.0]
	var phs := [0.0, 0.0, 0.0, 0.0]
	for i in range(n):
		var t := float(i) / float(n)
		var env := exp(-t * 10.5) * minf(1.0, t * 90.0)
		var s := 0.0
		for k in range(freqs.size()):
			phs[k] += TAU * freqs[k] / float(SAMPLE_RATE)
			s += sin(phs[k]) * (0.42 / float(k + 1)) * exp(-t * float(k + 1) * 2.5)
		var hit := randf_range(-1.0, 1.0) * exp(-t * 45.0) * 0.35
		_write_sample(data, i, (s + hit) * env * 0.72)
	return _pack_wav(data)

func _make_roar_debuff() -> AudioStreamWAV:
	var n := int(SAMPLE_RATE * 0.34)
	var data := PackedByteArray(); data.resize(n * 2)
	var ph1 := 0.0
	var ph2 := 0.0
	var lp := 0.0
	for i in range(n):
		var t := float(i) / float(n)
		var env := sin(minf(1.0, t * 3.0) * PI * 0.5) * pow(1.0 - t, 1.1)
		var f := lerpf(190.0, 92.0, t) + sin(t * 52.0) * 14.0
		ph1 += TAU * f / float(SAMPLE_RATE)
		ph2 += TAU * (f * 1.41) / float(SAMPLE_RATE)
		lp = lerpf(lp, randf_range(-1.0, 1.0), 0.22)
		var s := (tanh((sin(ph1) + sin(ph2) * 0.6) * 1.6) * 0.5 + lp * 0.35) * env * 0.55
		_write_sample(data, i, s)
	return _pack_wav(data)

func _make_poison_bubble() -> AudioStreamWAV:
	var n := int(SAMPLE_RATE * 0.28)
	var data := PackedByteArray(); data.resize(n * 2)
	var ph := 0.0
	var lp := 0.0
	for i in range(n):
		var t := float(i) / float(n)
		var env := (1.0 - t) * minf(1.0, t * 25.0)
		var bubble := fmod(t * 7.5, 1.0)
		var freq := lerpf(320.0, 960.0, bubble * bubble)
		ph += TAU * freq / float(SAMPLE_RATE)
		lp = lerpf(lp, randf_range(-1.0, 1.0), 0.50)
		var s := (sin(ph) * 0.45 * sin(bubble * PI) + lp * 0.22) * env * 0.55
		_write_sample(data, i, s)
	return _pack_wav(data)

func _make_coin_clink() -> AudioStreamWAV:
	var n := int(SAMPLE_RATE * 0.26)
	var data := PackedByteArray(); data.resize(n * 2)
	var ph1 := 0.0
	var ph2 := 0.0
	for i in range(n):
		var t := float(i) / float(n)
		var f1 := 1480.0 if t < 0.32 else 1975.0
		var env := exp(-fmod(t, 0.32) * 18.0) if t < 0.32 else exp(-(t - 0.32) * 11.0)
		ph1 += TAU * f1 / float(SAMPLE_RATE)
		ph2 += TAU * (f1 * 2.48) / float(SAMPLE_RATE)
		var s := (sin(ph1) * 0.65 + sin(ph2) * 0.30) * env * 0.42
		_write_sample(data, i, s)
	return _pack_wav(data)

func _make_potion_glug() -> AudioStreamWAV:
	var n := int(SAMPLE_RATE * 0.25)
	var data := PackedByteArray(); data.resize(n * 2)
	var ph := 0.0
	for i in range(n):
		var t := float(i) / float(n)
		var env := (1.0 - t) * minf(1.0, t * 22.0)
		var freq := lerpf(280.0, 880.0, t) + sin(t * 48.0) * 65.0
		ph += TAU * freq / float(SAMPLE_RATE)
		var s := (sin(ph) * 0.6 + sin(ph * 2.0) * 0.2) * env * 0.46
		_write_sample(data, i, s)
	return _pack_wav(data)

func _make_chord_shimmer(freqs: Array, dur: float) -> AudioStreamWAV:
	var n := int(SAMPLE_RATE * dur)
	var data := PackedByteArray(); data.resize(n * 2)
	var phs: Array[float] = []
	for _f in freqs:
		phs.append(0.0)
	for i in range(n):
		var t := float(i) / float(n)
		var s := 0.0
		for k in range(freqs.size()):
			var delay := float(k) * 0.09
			if t < delay:
				continue
			var lt := (t - delay) / maxf(0.01, 1.0 - delay)
			var env := exp(-lt * 4.5) * minf(1.0, lt * 35.0)
			phs[k] += TAU * float(freqs[k]) / float(SAMPLE_RATE)
			s += (sin(phs[k]) * 0.7 + sin(phs[k] * 2.0) * 0.22) * env
		_write_sample(data, i, s * 0.26)
	return _pack_wav(data)

func _make_victory_drum_roll() -> AudioStreamWAV:
	# Authentic Slay-the-Spire style battle victory drum roll -> deep timpani boom + subtle bronze cymbal wash
	var dur := 1.05
	var n := int(SAMPLE_RATE * dur)
	var data := PackedByteArray(); data.resize(n * 2)
	# 10 accelerating snare/tom roll hits from 0.00s..0.56s, then big timpani slam at 0.60s
	var hit_times := [0.00, 0.08, 0.15, 0.21, 0.27, 0.32, 0.37, 0.42, 0.47, 0.52, 0.60]
	var hit_amps  := [0.28, 0.34, 0.40, 0.46, 0.52, 0.58, 0.64, 0.72, 0.80, 0.88, 1.00]
	var lp := 0.0
	for i in range(n):
		var sec := float(i) / float(SAMPLE_RATE)
		var s := 0.0
		for h in range(hit_times.size()):
			var dt := sec - float(hit_times[h])
			if dt < 0.0 or dt > 0.45:
				continue
			var is_final := (h == hit_times.size() - 1)
			var amp := float(hit_amps[h])
			if is_final:
				# Deep resonant war-drum boom + metallic bronze shimmer
				var f_boom := lerpf(118.0, 52.0, minf(1.0, dt * 4.5))
				var boom := tanh(sin(TAU * f_boom * dt) * 1.6) * exp(-dt * 5.2) * 0.82
				var snap := randf_range(-1.0, 1.0) * exp(-dt * 32.0) * 0.35
				var shimmer := (sin(TAU * 620.0 * dt) * 0.12 + sin(TAU * 945.0 * dt) * 0.09 + randf_range(-0.18, 0.18)) * exp(-dt * 4.2) * 0.35
				s += (boom + snap + shimmer) * amp
			else:
				# Crisp tight snare/tom roll hit
				var f_tom := lerpf(185.0, 115.0, minf(1.0, dt * 14.0))
				var body := sin(TAU * f_tom * dt) * exp(-dt * 24.0) * 0.55
				var snare := randf_range(-1.0, 1.0) * exp(-dt * 36.0) * 0.42
				s += (body + snare) * amp
		lp = lerpf(lp, s, 0.65)
		_write_sample(data, i, clampf(lp * 0.72, -1.0, 1.0))
	return _pack_wav(data)

func _make_fanfare(freqs: Array, note_dur: float, amp: float) -> AudioStreamWAV:
	var note_n := int(SAMPLE_RATE * note_dur)
	var total_n := note_n * freqs.size() + int(SAMPLE_RATE * 0.18)
	var data := PackedByteArray(); data.resize(total_n * 2)
	var ph := 0.0
	for i in range(total_n):
		var ni := mini(freqs.size() - 1, i / note_n)
		var local_t := float(i - ni * note_n) / float(note_n if ni < freqs.size() - 1 else (total_n - ni * note_n))
		var freq := float(freqs[ni])
		ph += TAU * freq / float(SAMPLE_RATE)
		var env := exp(-local_t * 2.8) * minf(1.0, local_t * 28.0)
		var s := (sin(ph) * 0.65 + sin(ph * 2.0) * 0.25 + sin(ph * 3.0) * 0.10) * env * amp
		_write_sample(data, i, s)
	return _pack_wav(data)

func _write_sample(data: PackedByteArray, idx: int, val: float) -> void:
	var sample_i := clampi(int(clampf(val, -1.0, 1.0) * 32767.0), -32768, 32767)
	data[idx * 2] = sample_i & 0xFF
	data[idx * 2 + 1] = (sample_i >> 8) & 0xFF

func _pack_wav(data: PackedByteArray) -> AudioStreamWAV:
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = SAMPLE_RATE
	wav.stereo = false
	wav.data = data
	return wav
