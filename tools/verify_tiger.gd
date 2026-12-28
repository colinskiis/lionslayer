extends "res://tools/tiger_demo.gd"

var failed := false

func check(ok: bool, detail: String) -> void:
	if not ok:
		failed = true
		push_error(detail)

func _frames(n: int) -> void:
	for frame in n:
		await process_frame

func _start() -> void:
	super()
	if not combat:
		return
	# Exercise sound dispatch, with no audible output.
	var audio = root.get_node("AudioManager")
	AudioServer.set_bus_mute(0, true)
	audio.muted = false
	await _frames(100)
	# Exercise real button hit-testing, not just the connected method.
	for speed in [0.3, 1.0]:
		for down in [true, false]:
			var click := InputEventMouseButton.new()
			click.position = slow.get_global_rect().get_center()
			click.button_index = MOUSE_BUTTON_LEFT
			click.pressed = down
			root.push_input(click, true)
		await _frames(2)
		check(is_equal_approx(Engine.time_scale, speed), "Slow motion button inaccessible")
	var enemy = combat.enemies[0]
	var before: int = enemy.hp
	var rig = combat.player_view._rig
	check(rig.motion != null, "Tiger rig missing")
	combat._play_card(combat.hand[2], enemy)
	check(enemy.hp == before - 15, "Crimson Frenzy did not resolve immediately")
	check(enemy._hp_bar.value == before, "HP bar changed before the first rake")
	var sound_index: int = audio._next_player
	var strikes := 0
	for frame in range(1, 52):
		await process_frame
		while sound_index != audio._next_player:
			var stream = audio._players[sound_index].stream
			sound_index = (sound_index + 1) % audio._players.size()
			if not stream.resource_path.contains("/tiger_"):
				continue
			var cue := "tiger_up.wav" if strikes == 1 else "tiger_down.wav"
			check(stream.resource_path.ends_with(cue), "Incorrect slash direction")
			check(stream.get_length() < 0.25, "Slash tail overlaps next contact")
			check(abs(frame - (12 + strikes * 18)) <= 1, "Unexpected sound at frame %d" % frame)
			strikes += 1
		check(enemy._hp_bar.value == before - 5 * strikes, "Sound and damage out of sync")
	check(strikes == 3, "Expected three distinct contacts")
	await _frames(25)
	check(rig._contacts.is_empty() and rig._anim_state == "idle", "Unfinished combo")
	combat._play_card(combat.hand[1], enemy)
	await _frames(18)
	check(enemy.hp == before - 24, "Pounce damage")
	await _frames(24)
	combat._play_card(combat.hand[1], null)
	check(rig._anim_state == "defend", "Iron Guard animation")
	await _frames(28)
	combat._play_card(combat.hand[1], null)
	check(rig._anim_state == "roar", "Primal Roar animation")
	await _frames(32)
	combat._on_end_turn_pressed()
	check(combat.hand.is_empty() and not combat.turn_ready and not combat.is_player_turn, "Solo turn did not end immediately")
	await _frames(43) # Wait for the enemy strike.
	check(rig.motion.guarding, "Missing parry")
	await _frames(60)
	check(combat.player_view.hp == 80, "Guard did not protect hero")
	var bite = combat.hand.filter(func(card): return card.id == "savage_bite")
	check(not bite.is_empty(), "Missing second-hand bite")
	if not bite.is_empty():
		# Keep the target alive to verify both damage and Weak.
		enemy.hp = enemy.max_hp
		combat._play_card(bite[0], enemy)
		await _frames(17)
		check(enemy.hp == enemy.max_hp - 19 and enemy.get_status("weak") == 2, "Crushing Jaws damage")

	_swap()
	await _frames(100)
	enemy = combat.enemies[0]
	combat._play_card(combat.hand[2], enemy)
	await _frames(3)
	combat._play_card(combat.hand[0], enemy)
	await _frames(30)
	check(enemy._pending_hits == 1 and combat._after_combo.is_valid(), "Fast input interrupted combo")
	await _frames(55)
	check(not combat._after_combo.is_valid() and enemy.hp == enemy.max_hp - 21, "Follow-up did not play")
	check(enemy._pending_hits == 0 and enemy._hp_bar.value == enemy.hp, "Rapid play left stale cues")
	enemy.block = 10
	var hp: int = enemy.hp
	combat._play_card(combat.hand[0], enemy)
	await _frames(19)
	check(enemy.hp == hp and enemy.block == 1 and not enemy._pending_hits, "Blocked pounce")
	enemy.hp = 2
	combat._play_card(combat.hand.back(), enemy)
	await _frames(18)
	check(enemy.dead and enemy._rig._anim_state == "death", "Missing boss death")
	# Bosses kneel for 1.12s after contact. Allow the completion tween
	# two frames to hide the sprite after its last pose.
	check(enemy.visible and enemy._rig.defeat != null, "Boss disappeared before the final pose")
	var remaining: float = enemy._rig._anim_duration - enemy._rig._anim_time
	await _frames(ceili(remaining * 60.0) + 2)
	check(not enemy.visible, "Boss stayed visible")
	_restart()
	await _frames(15)
	enemy = combat.enemies[0]
	enemy.hp = 9
	combat._play_card(combat.hand[2], enemy)
	await _frames(20)
	check(enemy._hp_bar.value == 4 and enemy._rig._anim_state != "death", "Second hit came too early")
	await _frames(13)
	check(enemy._rig._anim_state == "death" and combat.player_view._rig._contacts.is_empty(), "Two-hit finish")
	_restart()
	await _frames(15)
	combat._play_card(combat.hand[2], combat.enemies[0])
	combat._on_end_turn_pressed()
	check(combat._end_after_combo, "End turn interrupted combo")
	await _frames(70)
	check(not combat.turn_ready and not combat._end_after_combo and combat.hand.is_empty(), "Combo did not end the turn")
	check(combat._end_turn_btn.disabled, "Enemy turn can be cancelled")
	await _frames(90)
	check(combat.is_player_turn and combat.turn_number == 2, "Enemy did not complete its turn")
	_restart()
	combat._play_card(combat.hand[2], combat.enemies[0])
	combat._play_card(combat.hand[0], combat.enemies[0])
	_restart()
	await _frames(40)
	check(combat.enemies[0].hp == combat.enemies[0].max_hp, "Hit escaped previous fight")
	combat.player_view.receive_damage(3)
	var force = combat.player_view._rig.motion.force
	combat.player_view.receive_damage(15)
	check(combat.player_view._rig.motion.force > force, "Heavy attack should recoil further")
	combat.player_view.receive_damage(99)
	await _frames(48)
	check(not combat.player_view.visible, "Tiger defeat did not finish")
	picker.select(HANDS.size())
	picker.item_selected.emit(picker.selected)
	await _frames(40)
	check(combat.energy == 3, "Prowl practice must use normal Energy")
	for i in 3:
		combat._play_card(combat.hand[0], null)
		await _frames(30)
	enemy = combat.enemies[0]
	before = enemy.hp
	check(combat.energy == 0 and combat._hand_widgets[0]._cost_label.text == "0", "Prowl practice discount")
	combat._play_card(combat.hand[0], enemy)
	check(enemy._pending_hits == 2 and enemy._hp_bar.value == before, "Twin Fangs early impact")
	await _frames(22)
	check(enemy._pending_hits == 1 and enemy._hp_bar.value == before - 13, "Twin Fangs first impact")
	await _frames(38)
	check(enemy.hp == before - 26 and enemy._hp_bar.value == enemy.hp, "Twin Fangs practice damage")
	await _check_roster()
	print("HERO TEST FAILED" if failed else "HERO TEST PASSED")
	# Fixed FPS can finish a simulated fade before the mixer thread
	# processes its stop requests. Give it real time to release voices.
	combat.stop_combat()
	audio.stop_all()
	var stopped_at := Time.get_ticks_msec()
	while Time.get_ticks_msec() - stopped_at < 250:
		await process_frame
	await _quit_practice(1 if failed else 0)

func _check_roster() -> void:
	for index in range(1, HANDS.size()):
		var hero: String = HANDS.keys()[index]
		picker.select(index)
		picker.item_selected.emit(index)
		await _frames(50)
		var rig = combat.player_view._rig
		var enemy = combat.enemies[0]
		check(rig.motion != null and rig.motion._pieces.size() >= 5, hero + " missing joints")
		for key in rig.motion._pieces:
			var mesh = rig.motion._pieces[key]
			check(mesh[2].size() == (mesh[0].size()-2)*3, hero + " invalid piece " + key)
		var before: int = enemy.hp
		combat._play_card(combat.hand[2], enemy)
		check(enemy.hp < before and enemy._hp_bar.value == before, hero + " premature damage display")
		check(enemy._pending_hits == 2 and rig.playing_combo(), hero + " missing combo")
		for frame in 75:
			await process_frame
			if rig._anim_state == "attack":
				var pending := 0
				for beat in 2:
					if rig.motion.impact_time(beat) > rig._anim_time + 0.000001:
						pending += 1
				check(enemy._pending_hits == pending, hero + " contact mismatch")
		check(enemy._hp_bar.value == enemy.hp and rig._contacts.is_empty(), hero + " stale damage")
		check(rig._anim_state == "idle", hero + " combo did not recover")
		combat._play_card(combat.hand[2], null)
		check(rig._anim_state == "defend", hero + " missing guard")
		await _frames(32)
		var attack = combat.hand[1]
		combat._play_card(attack, enemy)
		check(rig._anim_state == "attack" and rig.motion.move_id == attack.id, hero + " attack interrupted")
		if hero == "duo":
			check(rig.motion.bite and rig.motion.partner == "dog", "Dog attack assigned to wrong partner")
		# Tumble now has two impacts. Include the return swing and recovery.
		await _frames(ceili(rig.motion.duration() * 60) + 2)
		check(enemy._pending_hits == 0 and rig._anim_state == "idle", hero + " did not settle")
		if hero == "python":
			var molt = root.get_node("GameData").make_card_instance("python_fire", false)
			combat.hand.append(molt)
			combat._play_card(molt, enemy)
			check(rig._anim_state == "attack" and enemy._pending_hits == 1, "Fire Molt interrupted by shedding")
			await _frames(46)
			check(enemy._pending_hits == 0, "Fire Molt hit never landed")
		print("Checked ", hero)
