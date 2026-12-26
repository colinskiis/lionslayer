extends "res://tools/playtest_campaign.gd"

const Checkpoint = preload("res://tools/balance/state.gd")
const Solver = preload("res://tools/balance/solver.gd")
var config: Dictionary
var state
var output := {}

# Same host-side party model as LAN play, with no sockets or partner UI.
class LocalParty:
	var hosting := true
	var party_size: int
	func played(_source,_kind,_target): pass

func _play_series() -> void:
	config = JSON.parse_string(OS.get_environment("LS_CONFIG"))
	assert(DisplayServer.get_name() == "headless" and not OS.get_environment("LS_SCHEMA").is_empty())
	run = root.get_node("RunState")
	assert(run._run_save_path().begins_with("res://isolated_saves/"))
	data = root.get_node("GameData")
	game = load("res://scenes/Main.tscn").instantiate()
	root.add_child(game)
	combat = game._combat_screen
	state = Checkpoint.new(game)
	set_meta("searching",false)
	match config.mode:
		"solve": await _solve()
		"lab","hunt": output = preload("res://tools/balance/lab.gd").new().run(self)
		"check": await _checks()
		"campaign": output = await preload("res://tools/balance/campaign.gd").new().simulate(self)
		_: assert(false, "Unknown mode")
	output.difficulty = run.LEVELS[run.difficulty]
	var file := FileAccess.open(OS.get_environment("LS_RESULT"),FileAccess.WRITE)
	file.store_string(JSON.stringify(output))
	file.close()
	quit()

func _party(ids: Array) -> void:
	if ids.size() == 1: return
	var local := LocalParty.new()
	local.party_size = ids.size()
	combat.network = local
	for i in range(1,ids.size()):
		var m = combat.get_script().new()
		m.run_state = run.get_script().new()
		m.add_child(m.run_state)
		m.secondary = true
		m.leader = combat
		m.network = local
		game.add_child(m)
		m.hide()
		combat.teammates.append(m)

func _cards(ids: Array) -> Array:
	var cards := []
	for item in ids:
		var key: String = item.trim_suffix("+")
		assert(data.CARDS.has(key), "Unknown card " + key)
		cards.append(data.make_card_instance(key,item.ends_with("+")))
	return cards

func _scenario(hero: String, enemies: Array, hand: Array, relics: Array) -> void:
	var ids: Array = [hero] + config.allies
	var members: Array = state.party()
	assert(members.size() == ids.size())
	for i in ids.size():
		OS.set_environment("LION_PLAYTEST_SEED",str(int(config.seed)+i*101))
		var r = members[i].run_state
		r.start_new_run(ids[i],r.LEVELS.find(config.difficulty))
		r.act_index = int(config.act)-1
		if i == 0:
			for relic in relics:
				assert(data.RELICS.has(relic),"Unknown relic " + relic)
				r.add_relic(relic)
	var group: Array = enemies if not enemies.is_empty() else run.next_encounter("combat")
	for id in group: assert(data.ENEMIES.has(id),"Unknown enemy " + id)
	var kind := "boss" if data.ENEMIES[group[0]].get("is_boss",false) else "combat"
	game._show_screen(combat)
	combat.start_combat(group,kind)
	if not hand.is_empty(): combat.hand = _cards(hand)

func _save() -> void:
	if config.save.is_empty(): return
	var f := FileAccess.open(config.save,FileAccess.WRITE)
	assert(f != null)
	var snapshot = state.checkpoint()
	snapshot.history = result.duplicate(true)
	f.store_var(snapshot)
	f.close()

func _load() -> void:
	var f := FileAccess.open(config.load,FileAccess.READ)
	var cp = f.get_var(false)
	assert(cp is Dictionary and cp.get("schema") == OS.get_environment("LS_SCHEMA"), "Incompatible checkpoint")
	result = cp.get("history",{})
	cp.erase("history")
	if cp.room.screen == "combat":
		_party(cp.state.players.map(func(p):return p.run.hero_id))
	state.resume(cp)
	config.seed = run.rng.seed
	assert(state.checkpoint() == cp, "Round-trip checkpoint mismatch")

func _solve() -> void:
	if config.at_fight:
		await preload("res://tools/balance/campaign.gd").new().simulate(self)
		assert(not game._end_modal.visible and game._current_screen == combat)
	elif config.load.is_empty():
		_party([config.hero] + config.allies)
		_scenario(config.hero,config.enemies,config.hand,config.relics)
	else:
		_load()
		assert(game._current_screen == combat)
	var prefix := []
	plan.clear()
	var engine = Solver.new(state,config)
	for token in config.play:
		var parts = token.split(".")
		var allowed = engine.actions().filter(func(a):
			if a.kind == "end": return token == "end"
			return parts.size() == 3 and a.player == parts[0].to_int() and a.index == parts[1].to_int() and a.target == parts[2].to_int())
		assert(allowed.size()==1, "Illegal play " + token)
		engine.apply(allowed[0])
		assert(not combat.combat_over,"Replay reached a terminal state")
		prefix.append(allowed[0])
	_save()
	output = Solver.new(state,config).solve()
	output.prefix = prefix
	output.turn = combat.turn_number
	output.seed = run.rng.seed
	output.floor = run.floor_num
	output.party = state.party().map(func(m):return m.run_state.hero_id)
	output.relics = run.relics.duplicate()
	output.hero = run.hero_id
	output.enemies = combat.current_enemy_ids
	output.hands = state.party().map(func(m):return m.hand.map(func(c):return c.id))

func _checks() -> void:
	output.tests = await preload("res://tools/balance/checks.gd").run_all(self)
	assert(output.tests != null)

var plan := []
func _best_pick() -> int:
	if config.policy == "solver" and not plan.is_empty() and plan.front().kind == "pick":
		return plan.pop_front().index
	return super()

func _best_card_move() -> Dictionary:
	if config.policy == "heuristic": return super()
	if config.policy == "simple":
		for c in combat.hand:
			if combat._can_play_card(c):
				return {"card":c,"target":combat._living_enemies()[0] if c.target == "enemy" else null}
		return {}
	if plan.is_empty():
		var solution = Solver.new(state,config).solve()
		plan = solution.best.line.duplicate()
	var action = plan.pop_front()
	if action.kind == "end": return {}
	if action.kind == "fuse":
		combat._fuse_pair(action.index)
		return _best_card_move()
	assert(combat.hand[action.index].id == action.card)
	return {"card":combat.hand[action.index],"target":combat.enemies[action.target] if action.target >= 0 else null}
