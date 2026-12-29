extends Node

# High-craft procedural 44.1kHz layered SFX synthesizer for Lion Slayer.
# Also automatically loads any custom .ogg/.wav files placed in res://assets/sfx/<name>.ogg|.wav!

const SAMPLE_RATE := 44100
const SETTINGS_PATH := "user://settings.json"
var _streams: Dictionary = {}
var _pools: Dictionary = {} # sfx_name -> Array[AudioStream] (multi-sample CC0 Foley pools)
var _last_pool_idx: Dictionary = {}
var _players: Array[AudioStreamPlayer] = []
var _fusion_player: AudioStreamPlayer
var _next_player: int = 0
const ACTS := ["savanna", "canyon", "mangroves", "ash", "citadel"]
const BOSSES := ["warden", "jaguar", "queen", "marshal", "emperor"]
const MUSIC := "Lion Music"
const AIR := "Lion Ambience"

# Crossfading voices share a bus so user volume changes never fight a fade.
var _voices: Dictionary = {}
var _cue := ""
var _air := ""
var _combat := false
var _stinger: AudioStreamPlayer
var _stem_fade: Tween
var _duck: Tween

var reading_size := 14
var fullscreen := false
var master_vol: float = 0.85
var sfx_vol: float = 0.85
signal music_changed
var music_vol: float = 0.0
var _last_music_vol := 0.75
var ambience_vol: float = 0.70
var muted: bool = false

func _ready() -> void:
	load_settings()
	for i in range(12):
		var p := AudioStreamPlayer.new()
		add_child(p)
		_players.append(p)
	_fusion_player = AudioStreamPlayer.new()
	add_child(_fusion_player)
	for bus in [MUSIC, AIR]:
		if AudioServer.get_bus_index(bus) < 0:
			AudioServer.add_bus()
			AudioServer.set_bus_name(AudioServer.bus_count - 1, bus)
	_stinger = AudioStreamPlayer.new()
	_stinger.bus = MUSIC
	add_child(_stinger)
	_build_sounds()
	_apply_volumes()

func set_master_vol(v: float) -> void:
	master_vol = clampf(v, 0.0, 1.0)
	_apply_volumes()

func set_sfx_vol(v: float) -> void:
	sfx_vol = clampf(v, 0.0, 1.0)
	_apply_volumes()

func set_music_vol(v: float) -> void:
	music_vol = clampf(v, 0.0, 1.0)
	if music_vol > 0.001: _last_music_vol = music_vol
	_apply_volumes()
	music_changed.emit()

func set_ambience_vol(v: float) -> void:
	ambience_vol = clampf(v, 0.0, 1.0)
	_apply_volumes()

func _apply_volumes() -> void:
	var m := 0.0 if muted else master_vol
	var sfx_lin := m * sfx_vol
	var mus_lin := m * music_vol
	var amb_lin := m * ambience_vol

	var sfx_db := -80.0 if sfx_lin <= 0.001 else (linear_to_db(sfx_lin) - 11.0)
	var mus_db := -80.0 if mus_lin <= 0.001 else (linear_to_db(mus_lin) - 5.0)
	var amb_db := -80.0 if amb_lin <= 0.001 else (linear_to_db(amb_lin) - 13.0)

	_fusion_player.volume_db = sfx_db - 9.0
	for p in _players:
		p.volume_db = sfx_db
	if _stinger:
		AudioServer.set_bus_volume_db(AudioServer.get_bus_index(MUSIC), mus_db)
		AudioServer.set_bus_volume_db(AudioServer.get_bus_index(AIR), amb_db)
		AudioServer.set_bus_mute(AudioServer.get_bus_index(MUSIC), mus_lin <= 0.001)
		AudioServer.set_bus_mute(AudioServer.get_bus_index(AIR), amb_lin <= 0.001)

func save_settings() -> void:
	var f := FileAccess.open(SETTINGS_PATH, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify({
			"reading_size": reading_size,
			"speed": Engine.time_scale,
			"fullscreen": fullscreen,
			"master_vol": master_vol,
			"sfx_vol": sfx_vol,
			"music_vol": music_vol,
			"last_music_vol": _last_music_vol,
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
		reading_size = clampi(int(parsed.get("reading_size", 14)), 14, 18)
		Engine.time_scale = clampf(float(parsed.get("speed", 1.0)), 0.75, 2.0)
		if parsed.get("fullscreen", false):
			set_fullscreen(true)
		master_vol = clampf(float(parsed.get("master_vol", 0.85)), 0.0, 1.0)
		sfx_vol = clampf(float(parsed.get("sfx_vol", 0.85)), 0.0, 1.0)
		music_vol = clampf(float(parsed.get("music_vol", 0.0)), 0.0, 1.0)
		_last_music_vol = music_vol if music_vol > 0.001 else clampf(float(parsed.get("last_music_vol", 0.75)), 0.01, 1.0)
		ambience_vol = clampf(float(parsed.get("ambience_vol", 0.70)), 0.0, 1.0)

func set_fullscreen(enabled: bool) -> void:
	fullscreen = enabled
	if DisplayServer.get_name() != "headless":
		get_window().mode = Window.MODE_FULLSCREEN if enabled else Window.MODE_WINDOWED

func set_fusion_hover(active: bool) -> void:
	if not active:
		_fusion_player.stop()
		return
	if not _fusion_player.stream:
		var shimmer := _make_chord_shimmer([660.0, 990.0], 1.2)
		shimmer.loop_mode = AudioStreamWAV.LOOP_FORWARD
		shimmer.loop_end = int(shimmer.data.size() / 2)
		_fusion_player.stream = shimmer
	_fusion_player.play()

func stop_all() -> void:
	_fusion_player.stop()
	stop_score()
	for player in _players:
		player.stop()

func stop_score() -> void:
	if _duck:
		_duck.kill()
	if _stem_fade:
		_stem_fade.kill()
	for voice in _voices.values():
		voice.player.stop()
		voice.player.queue_free()
	_voices.clear()
	_cue = ""
	_air = ""
	_combat = false
	if _stinger:
		_stinger.stop()

func _track(key: String, looping: bool = true) -> AudioStreamOggVorbis:
	var track := load("res://assets/music/%s.ogg" % key) as AudioStreamOggVorbis
	track.loop = looping
	return track

func _start_voice(key: String, bus: String) -> AudioStreamPlayer:
	if _voices.has(key):
		return _voices[key].player
	var player := AudioStreamPlayer.new()
	player.bus = bus
	player.volume_db = -80
	if key in ACTS:
		# One playback clock keeps the combat guitars in sync with the backing track.
		var layers := AudioStreamSynchronized.new()
		layers.stream_count = 2
		layers.set_sync_stream(0, _track(key))
		layers.set_sync_stream(1, _track(key + "_combat"))
		layers.set_sync_stream_volume(1, -80)
		player.stream = layers
	else:
		player.stream = _track(key)
	add_child(player)
	_voices[key] = {"player": player, "fade": null}
	player.play()
	return player

func _fade(key: String, gain: float, seconds: float) -> void:
	if not _voices.has(key):
		return
	var voice: Dictionary = _voices[key]
	var player: AudioStreamPlayer = voice.player
	if voice.fade:
		voice.fade.kill()
	var fade := player.create_tween().set_ignore_time_scale(true)
	voice.fade = fade
	var initial := db_to_linear(player.volume_db)
	# Interpolate squared amplitudes for a constant-power transition.
	fade.tween_method(func(power: float):
		player.volume_db = linear_to_db(maxf(0.0001, sqrt(power)))
	, initial * initial, gain * gain, seconds)
	if gain == 0.0:
		fade.tween_callback(func():
			_voices.erase(key)
			player.stop()
			player.queue_free()
		)

func _switch(key: String, air: String, seconds := 1.65) -> void:
	if not _stinger:
		return # Accelerated campaign tests omit audio initialization.
	if _air != air:
		_fade(_air, 0, 2.0)
		_air = air
		_start_voice(air, AIR)
		_fade(air, 1, 2.0)
	if _cue == key:
		return
	if _stem_fade:
		_stem_fade.kill()
	if _duck:
		_duck.kill()
	_stinger.stop()
	# A victory or a new scene can interrupt an earlier crossfade.
	for old in _voices.keys():
		if old != key and _voices[old].player.bus == MUSIC:
			_fade(old, 0.0, seconds if old == _cue else minf(0.24, seconds))
	_cue = key
	_combat = false
	if key != "":
		var player := _start_voice(key, MUSIC)
		if player.stream is AudioStreamSynchronized:
			(player.stream as AudioStreamSynchronized).set_sync_stream_volume(1, -80)
		_fade(key, 1, seconds)

func set_title_music() -> void:
	_switch("title", "savanna_air")

func set_act_music(act_idx: int) -> void:
	_switch(ACTS[act_idx], ACTS[act_idx] + "_air")
	_set_combat(false)

func start_encounter(act_idx: int, boss: bool) -> void:
	if boss:
		_switch(BOSSES[act_idx], ACTS[act_idx] + "_air", 0.8)
	else:
		_switch(ACTS[act_idx], ACTS[act_idx] + "_air")
		_set_combat(true)

func _set_combat(enabled: bool) -> void:
	if _combat == enabled or _cue not in ACTS:
		return
	_combat = enabled
	var layers := _voices[_cue].player.stream as AudioStreamSynchronized
	if _stem_fade:
		_stem_fade.kill()
	_stem_fade = create_tween().set_ignore_time_scale(true)
	_stem_fade.tween_method(func(gain: float):
		layers.set_sync_stream_volume(1, linear_to_db(gain))
	, db_to_linear(layers.get_sync_stream_volume(1)), 1.0 if enabled else 0.0001, 1.25)

func bloodmoon() -> void:
	_switch("bloodmoon", "citadel_air", 0.38)

func finish_run(victory: bool) -> void:
	if not _stinger:
		return
	_switch("", _air, 0.45)
	_play_stinger("victory" if victory else "defeat")

func celebrate_unlock() -> void:
	if not _stinger:
		return
	_play_stinger("unlock")
	_fade(_cue, 0.18, 0.3)
	if _duck:
		_duck.kill()
	_duck = create_tween().set_ignore_time_scale(true)
	_duck.tween_interval(5.5)
	_duck.tween_callback(_fade.bind(_cue, 1.0, 1.8))

func _play_stinger(key: String) -> void:
	_stinger.stream = _track(key, false)
	_stinger.play()

func toggle_music() -> bool:
	set_music_vol(0.0 if music_vol > 0.001 else _last_music_vol)
	return music_vol > 0.001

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
	# Single accents trimmed from slash_1 and slash_2 for alternating tiger strikes.
	_streams["tiger_down"] = preload("res://assets/sfx/tiger_down.wav")
	_streams["tiger_up"] = preload("res://assets/sfx/tiger_up.wav")
	_streams["heavy_hit"] = _make_heavy_impact()
	_streams["block"] = _make_shield_clang()
	_streams["buff"] = _make_chord_shimmer([392.0, 493.88, 587.33, 783.99], 0.34)
	_streams["debuff"] = _make_roar_debuff()
	_streams["poison"] = _make_poison_bubble()
	_streams["heal"] = _make_chord_shimmer([523.25, 659.25, 783.99, 1046.5], 0.42)
	_streams["gold"] = _make_coin_clink()
	_streams["relic"] = _make_chord_shimmer([988.0, 1480.0], 0.16)
	_streams["potion"] = _make_potion_glug()
	_streams["upgrade"] = _make_chord_shimmer([523.25, 659.25, 783.99, 1046.50, 1318.51, 1567.98], 1.16)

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
	# Filtered air fading into a quiet shimmer.
	var n := int(SAMPLE_RATE * 0.56)
	var data := PackedByteArray()
	data.resize(n * 2)
	var lp := 0.0
	var phase := 0.0
	for i in range(n):
		var t := float(i) / n
		var env := sin(PI * pow(t, 0.68)) * (1.0 - t)
		lp = lerpf(lp, randf_range(-1.0, 1.0), lerpf(0.32, 0.04, t))
		phase += TAU * lerpf(840.0, 1240.0, t) / SAMPLE_RATE
		_write_sample(data, i, (lp * 0.52 + sin(phase) * 0.038) * env)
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
