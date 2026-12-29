extends SceneTree

# Run with godot --headless --script res://tools/verify_music.gd
var issues := PackedStringArray()
var audio

func _initialize() -> void:
	call_deferred("_check")

func expect(ok: bool, label: String) -> void:
	if not ok:
		issues.append(label)
		push_error(label)

func wait_seconds(seconds: float) -> void:
	await create_timer(seconds, true, false, true).timeout

func _check() -> void:
	audio = root.get_node("AudioManager")
	if not FileAccess.file_exists(audio.SETTINGS_PATH):
		expect(audio.music_vol == 0.0 and AudioServer.is_bus_mute(AudioServer.get_bus_index(audio.MUSIC)), "Fresh install should start silent")
		expect(audio.toggle_music() and audio.music_vol > 0, "Enable from HUD")
		audio.set_music_vol(0.38)
		expect(not audio.toggle_music() and audio.toggle_music() and is_equal_approx(audio.music_vol, 0.38), "Restore previous volume")
	audio.set_master_vol(1.0)
	audio.set_music_vol(1.0)
	audio.set_ambience_vol(1.0)
	var bus := AudioServer.get_bus_index(audio.MUSIC)
	audio.set_title_music()
	await wait_seconds(1.85)
	expect(audio._voices.title.player.playing, "Title playback")
	expect(AudioServer.get_bus_peak_volume_left_db(bus,0) > -75, "No music in mixer")
	for i in range(audio.ACTS.size()):
		expect(audio.ACTS.count(audio.ACTS[i]) == 1, "Repeated act music")
		expect(audio.BOSSES.count(audio.BOSSES[i]) == 1, "Repeated boss music")
		audio.set_act_music(i)
		var player = audio._voices[audio.ACTS[i]].player
		var mix = player.stream
		expect(mix.get_sync_stream(0).loop and mix.get_sync_stream(1).loop, "Loop flag")
		expect(absf(mix.get_sync_stream(0).get_length()-mix.get_sync_stream(1).get_length()) < 0.0001, "Stem length")
		await wait_seconds(0.25)
		# Isolate the combat layer in the mixer, then restore the backing track.
		mix.set_sync_stream_volume(0, -80)
		await wait_seconds(1.65)
		expect(AudioServer.get_bus_peak_volume_left_db(bus,0) < -65, "Stem separation")
		var before: float = player.get_playback_position()
		audio.start_encounter(i,false)
		await wait_seconds(1.55)
		expect(AudioServer.get_bus_peak_volume_left_db(bus,0) > -74, "Combat layer missing from mixer")
		mix.set_sync_stream_volume(0, 0)
		expect(mix.get_sync_stream_volume(1) > -1, "Stem did not fade up")
		expect(player.get_playback_position() > before and player == audio._voices[audio.ACTS[i]].player, "Combat restarted score")
		audio.toggle_music()
		expect(AudioServer.is_bus_mute(bus) and not AudioServer.is_bus_mute(AudioServer.get_bus_index(audio.AIR)), "Independent music mute")
		audio.toggle_music()
		audio.set_act_music(i)
		await wait_seconds(1.45)
		expect(mix.get_sync_stream_volume(1) < -70, "Stem did not fade down")
		audio.start_encounter(i,true)
		await wait_seconds(1)
		expect(audio._voices.size()==2 and audio._voices[audio.BOSSES[i]].player.playing, "Boss transition %d" % i)
		print(audio._cue, "  ", AudioServer.get_bus_peak_volume_left_db(bus,0), " dB")
	audio.bloodmoon()
	await wait_seconds(.55)
	expect(audio._voices.bloodmoon.player.playing and audio._voices.size()==2, "Bloodmoon")
	audio.set_act_music(4)
	audio.celebrate_unlock()
	await wait_seconds(.2)
	expect(audio._stinger.playing and not audio._stinger.stream.loop, "Unlock")
	audio.finish_run(true)
	await wait_seconds(.55)
	expect(audio._voices.size()==1 and audio._stinger.playing, "Victory")
	audio.set_title_music()
	audio.start_encounter(1,true)
	audio.finish_run(false)
	audio.set_title_music()
	await wait_seconds(2.2)
	expect(audio._voices.size()==2 and audio._voices.has("title") and not audio._stinger.playing, "Rapid screen changes")
	for p in audio.get_children():
		if p is AudioStreamPlayer:
			p.stop()
	await wait_seconds(.35)
	if issues.is_empty():
		print("Music checks passed")
	quit(0 if issues.is_empty() else 1)
