extends RefCounted

# Deterministic, perfect-information search. The horizon counts enemy replies.
# The memo table is local to one search. Keys use the complete serialized
# position (including ordered piles), never a short hash or a board estimate.
var state
var fight
var options: Dictionary
var visited := 0
var hits := 0
var leaves := 0
var truncated := false
var memo := {}
var roots := []
var initial_hp := 0
var initial_enemy := 0
var initial_turn := 0
var deepest := 0
var peak_energy := 0
var peak_block := 0
var peak_chain := 0
var memo_enabled := true

func _init(snapshotter, settings: Dictionary):
	state = snapshotter
	fight = state.fight
	options = settings

func enemy_hp() -> int:
	var total := 0
	for e in fight.enemies:
		total += e.hp + e.get_reserve_hp()
	return total

func heroes_hp() -> int:
	var total := 0
	for m in state.party(): total += m.player_view.hp + m.run_state.cub_hp
	return total

func guard() -> int:
	var total := 0
	for m in state.party(): total += m.player_view.block
	return total

func actions() -> Array:
	# End is always explored first, so a tight budget still has a legal baseline.
	var moves := [{"kind":"end"}]
	var members: Array = state.party()
	for i in members.size():
		var m = members[i]
		var kind = m.Flow.pick(m)
		if kind != "":
			var choices := []
			for j in m.Flow.options(m,kind):
				choices.append({"kind":"pick","player":i,"index":j,"target":-2,"card":kind})
			return choices
	for i in members.size():
		var m = members[i]
		for slots in m.Flow.pairs(m):
			moves.append({"kind":"fuse","player":i,"index":slots[0],"target":-3,"card":m.hand[slots[0]].id})
		for j in m.hand.size():
			var card: Dictionary = m.hand[j]
			if not m._can_play_card(card): continue
			var targets := [-1]
			if card.target == "enemy":
				targets.clear()
				for t in fight.enemies.size():
					if not fight.enemies[t].dead: targets.append(t)
			for t in targets:
				moves.append({"kind":"card","player":i,"index":j,"card":card.id,"target":t})
	return moves

func apply(move: Dictionary) -> void:
	if move.kind == "fuse":
		state.party()[move.player]._fuse_pair(move.index)
	elif move.kind == "pick":
		state.party()[move.player]._choose_card(move.index)
	elif move.kind == "end":
		# A joint commit is equivalent to all seats ending, with no intervening actions.
		for member in state.party():
			if not member.turn_ready: member._on_end_turn_pressed()
		assert(fight.combat_over or fight.is_player_turn, "Enemy reply must finish synchronously")
	else:
		var member = state.party()[move.player]
		var card: Dictionary = member.hand[move.index]
		assert(card.id == move.card and member._can_play_card(card))
		var target = fight.enemies[move.target] if move.target >= 0 else null
		assert((card.target == "enemy") == (target != null) and (target == null or not target.dead))
		member._play_card(card,target)

func _evaluate(block: int, rounds: int, energy: int, chain: int) -> Dictionary:
	leaves += 1
	var hp := heroes_hp()
	var dmg := initial_enemy - enemy_hp()
	var loss: bool = state.party().any(func(m):return m.player_view.hp <= 0)
	var win: bool = fight.combat_over and not loss
	var score := 0.0
	match options.goal:
		"damage": score = dmg
		"block": score = block
		"survival": score = hp - (1000000 if loss else 0)
		"energy": score = energy
		"chain": score = chain
		_:
			score = dmg + 1.5 * (hp - initial_hp)
			if win: score += 1000000 - rounds * 1000
			if loss: score -= 1000000
	return {"score":score,"outcome":"loss" if loss else ("win" if win else "horizon"),
		"damage":dmg,"party_hp":hp,"block":block,"turns":rounds,"energy":energy,"chain":chain,"line":[]}

func current_chain() -> int:
	var n := 0
	for m in state.party(): n += m.cards_played_this_turn
	return n

func peak_current_energy() -> int:
	var n := 0
	for m in state.party(): n += m.energy
	return n

func _step(action: Dictionary) -> Dictionary:
	var end: bool = action.kind == "end"
	var block := guard()
	var energy := peak_current_energy()
	var chain := current_chain()
	var round_number: int = fight.turn_number - initial_turn + 1
	apply(action)
	visited += 1
	deepest = maxi(deepest,round_number)
	if not end:
		block = guard()
		energy = peak_current_energy()
		chain = current_chain()
	peak_block = maxi(peak_block,block)
	peak_energy = maxi(peak_energy,energy)
	peak_chain = maxi(peak_chain,chain)
	return {"block":block,"energy":energy,"chain":chain,"round":round_number}

func _walk(turns: int, depth: int, top := false) -> Dictionary:
	var key: PackedByteArray
	if memo_enabled:
		key = var_to_bytes([turns,depth,state.position()]).compress(FileAccess.COMPRESSION_FASTLZ)
		if memo.has(key):
			hits += 1
			return memo[key]
	var before: Dictionary = state.capture()
	var best := {}
	for action in actions():
		if visited >= options.nodes:
			truncated = true
			break
		if depth == 0 and action.kind == "card":
			truncated = true
			continue
		var end: bool = action.kind == "end"
		var observed := _step(action)
		var next := {}
		if fight.combat_over or (end and turns == 1):
			next = _evaluate(observed.block,observed.round,observed.energy,observed.chain)
		else:
			next = _walk(turns-int(end),depth-int(action.kind=="card"))
		state.restore(before)
		if next.is_empty(): continue
		var candidate := next.duplicate()
		candidate.line = [action] + next.line
		if top: roots.append(candidate)
		if best.is_empty() or candidate.score > best.score or (candidate.score == best.score and candidate.line.size() < best.line.size()):
			best = candidate
	if memo_enabled and not truncated:
		memo[key] = best
	return best

func solve() -> Dictionary:
	assert(not fight.combat_over and fight.is_player_turn)
	var start: Dictionary = state.capture(true)
	initial_hp = heroes_hp()
	initial_enemy = enemy_hp()
	initial_turn = fight.turn_number
	# Speculative lethal hits must never dispatch the campaign result signal.
	var was_searching: bool = fight.get_tree().get_meta("searching",false)
	fight.get_tree().set_meta("searching", true)
	var start_time := Time.get_ticks_msec()
	var best := _sample() if options.get("search") == "uct" else _walk(options.turns,options.depth,true)
	var restored: bool = state.capture(true) == start
	state.restore(start)
	fight.get_tree().set_meta("searching", was_searching)
	assert(restored and not best.is_empty(), "Search changed the starting state or returned no line")
	return {"best":best,"roots":roots,"complete":not truncated,"nodes":visited,"leaf_count":leaves,
		"cache_hits":hits,"unique_cached":memo.size(),"turns_reached":deepest,"goal":options.goal,
		"peak_energy":peak_energy,"peak_block":peak_block,"peak_chain":peak_chain,
		"ms":Time.get_ticks_msec()-start_time,"restored":restored}

# UCT explores unvisited children, then trades off normalized reward and
# uncertainty. Rollout randomness never touches a gameplay random stream.
func _sample() -> Dictionary:
	truncated = true
	var rng := RandomNumberGenerator.new()
	rng.seed = int(options.seed)
	var tree := {"n":0,"reward":0.0,"children":[]}
	var start: Dictionary = state.capture()
	var best := {}
	while visited + int(options.turns) <= options.nodes:
		var node := tree
		var path := [tree]
		var line := []
		var rollout := false
		var plays := int(options.depth)
		var turns := int(options.turns)
		while visited < options.nodes:
			var moves := actions()
			if plays == 0 or options.nodes-visited <= turns: moves.resize(1)
			var action: Dictionary
			if rollout:
				action = moves[rng.randi_range(0,moves.size()-1)]
			else:
				if node.children.is_empty():
					for move in moves:
						node.children.append({"action":move,"n":0,"reward":0.0,"children":[]})
				var selected := {}
				var high := -INF
				for child in node.children:
					var ucb: float = INF if child.n == 0 else float(child.reward)/child.n + sqrt(2.0*log(node.n)/child.n)
					if ucb > high:
						high = ucb
						selected = child
				node = selected
				rollout = node.n == 0
				path.append(node)
				action = node.action
			line.append(action)
			var observed := _step(action)
			if action.kind == "end": turns -= 1
			elif action.kind == "card": plays -= 1
			if turns == 0 or fight.combat_over:
				var leaf := _evaluate(observed.block,observed.round,observed.energy,observed.chain)
				leaf.line = line
				var scale := 5.0 if options.goal in ["chain","energy"] else 50.0
				for n in path:
					n.n += 1
					n.reward += tanh(leaf.score / scale)
				if best.is_empty() or leaf.score > best.score: best = leaf
				var opening = path[1]
				if not opening.has("best") or opening.best.score < leaf.score: opening.best = leaf
				break
		state.restore(start)
	for child in tree.children:
		if child.has("best"):
			child.best.visits = child.n
			roots.append(child.best)
	return best
