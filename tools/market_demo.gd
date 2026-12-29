extends SceneTree

const HEROES := ["wolf","tiger","chimp","eagle","shark","armadillo","anteater","python","duo"]
var main
var shop
var run
var hero := 0
var count := 1
var resting := false
var output := OS.get_environment("LION_MARKET_VERIFY")

func _initialize() -> void:
	call_deferred("_start")

func _start() -> void:
	if ProjectSettings.get_setting("application/config/name") != "Lion Slayer Market Preview":
		quit(1)
		return
	main = load("res://scenes/Main.tscn").instantiate()
	root.add_child(main)
	main._on_profile_selected(0)
	run = root.get_node("RunState")
	shop = main._shop_screen
	for site in [shop, main._rest_screen]:
		site.finished.disconnect(main._open_map)
		site.finished.connect(quit)
	run.start_new_run(HEROES[0], 0)
	if output.is_empty():
		root.title = "Market preview     •     1–5   Act     H   Hero     P   Party size     C   Camp / shop"
	_show(0)
	if not output.is_empty():
		create_timer(25.0).timeout.connect(func(): quit(1))
		await _verify()

func _show(act: int) -> void:
	run.act_index = act
	run.hero_id = HEROES[hero]
	main._top_hud._last_gold = -1
	run.gold = 1200
	main._top_hud.show()
	main._top_hud.refresh()
	var party := []
	for i in count:
		party.append(HEROES[(hero+i) % HEROES.size()])
	var roster := {"active":true, "party_ids":party, "my_slot":0}
	if resting:
		main._show_screen(main._rest_screen)
		main._rest_screen.open_rest_site()
		main._rest_screen._camp.gather(run.hero_id, roster)
	else:
		main._show_screen(shop)
		shop.open_shop()
		shop._scene.gather(run.hero_id, roster, act)

func _process(_delta: float) -> bool:
	if not main or not output.is_empty() or shop._busy or main._rest_screen._confirm_modal.visible or shop._confirm_modal.visible:
		return false
	for key in [KEY_1,KEY_2,KEY_3,KEY_4,KEY_5,KEY_C,KEY_H,KEY_P]:
		if Input.is_physical_key_pressed(key):
			if not _held.has(key):
				_held.append(key)
				match key:
					KEY_H: hero = (hero + 1) % HEROES.size()
					KEY_C: resting = not resting
					KEY_P: count = count % 4 + 1
				_show(key - KEY_1 if key <= KEY_5 else run.act_index)
		else:
			_held.erase(key)
	return false

var _held := []

func _snap(label: String) -> void:
	await process_frame
	await process_frame
	await RenderingServer.frame_post_draw
	var err := root.get_texture().get_image().save_png(output.path_join(label + ".png"))
	assert(err == OK)

func _click(node: Control, fraction := Vector2(.5,.5)) -> void:
	var bounds := node.get_global_rect()
	var pos := bounds.position + bounds.size * fraction
	var move := InputEventMouseMotion.new()
	move.position = pos
	root.push_input(move, true)
	for down in [true, false]:
		var event := InputEventMouseButton.new()
		event.position = pos
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = down
		root.push_input(event, true)

func _verify() -> void:
	for act in 5:
		hero = act * 2
		count = mini(act+1,4)
		resting = false
		_show(act)
		assert(shop._scene.heroes.size() == count)
		await _snap("shop%d" % (act+1))
		resting = true
		_show(act)
		assert(main._rest_screen._camp._heroes.size() == count)
		await _snap("camp%d" % (act+1))
	hero = 0
	count = 1
	resting = false
	_show(0)
	var initial = shop.resume_info()
	await process_frame
	_click(shop._scene.cat)
	assert(shop._scene.speech.text.contains("Marmalade"))
	_click(shop._scene.keeper)
	await create_timer(.25).timeout
	await _snap("stock")
	assert(shop._machine.visible)
	_click(shop._back_btn)
	assert(not shop._machine.visible)
	assert(shop.resume_info() == initial)
	_click(shop._scene.cabinet)
	await create_timer(.85).timeout
	await _snap("claw")
	await create_timer(1.65).timeout
	assert(not shop._busy and run.gold == 1000 and shop._collected.size() == 1)
	await _snap("prize")
	print("MARKET PASS")
	root.get_node("AudioManager").stop_all()
	await create_timer(.35).timeout
	main.queue_free()
	await process_frame
	quit()
