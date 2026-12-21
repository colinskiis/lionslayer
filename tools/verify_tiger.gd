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
	root.get_node("AudioManager").muted = true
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
	check(rig.tiger != null, "Tiger rig missing")
	combat._play_card(combat.hand[2], enemy)
	check(enemy.hp == before - 15, "Crimson Frenzy did not resolve immediately")
	check(enemy._hp_bar.value == before, "HP bar changed before the first rake")
	for n in 3:
		await _frames(12 if n == 0 else 9)
		check(enemy._hp_bar.value == before - 5 * (n + 1), "Missing rake %d" % (n + 1))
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
	await _frames(43)
	check(rig.tiger.guarding, "Missing parry")
	await _frames(60)
	check(combat.player_view.hp == 80, "Guard did not protect hero")
	var bite = combat.hand.filter(func(card): return card.id == "savage_bite")
	check(not bite.is_empty(), "Missing second-hand bite")
	if not bite.is_empty():
		combat._play_card(bite[0], enemy)
		await _frames(17)
		check(enemy.hp == before - 38, "Crushing Jaws damage")

	_swap()
	await _frames(100)
	enemy = combat.enemies[0]
	combat._play_card(combat.hand[2], enemy)
	await _frames(3)
	combat._play_card(combat.hand[0], enemy)
	await _frames(30)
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
	await _frames(55)
	check(not enemy.visible, "Boss stayed visible")
	_restart()
	await _frames(15)
	combat._play_card(combat.hand[2], combat.enemies[0])
	_restart()
	await _frames(40)
	check(combat.enemies[0].hp == combat.enemies[0].max_hp, "Hit escaped previous fight")
	combat.player_view.receive_damage(3)
	var force = combat.player_view._rig.tiger.force
	combat.player_view.receive_damage(15)
	check(combat.player_view._rig.tiger.force > force, "Heavy attack should recoil further")
	combat.player_view.receive_damage(99)
	await _frames(48)
	check(not combat.player_view.visible, "Tiger defeat did not finish")
	print("TIGER TEST FAILED" if failed else "TIGER TEST PASSED")
	await _quit_practice(1 if failed else 0)
