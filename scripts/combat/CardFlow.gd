extends RefCounted

# All persistent combat data here belongs to the acting seat. Only serializable
# values and pile indices cross the wire or enter a solver checkpoint.
const LABELS := {
	"discard_hand":"Discard a card", "exhaust_hand":"Exhaust a card",
	"put_on_top":"Place a card from your hand on top of your deck.",
	"transform_hand":"Transform a card",
	"compress":"Choose a pair to combine", "play_exhaust":"Replay an exhausted Attack",
}

static func is_x(card: Dictionary) -> bool:
	return card.has("x_damage") or card.has("x_block")

static func can_pay_ants(f, card: Dictionary) -> bool:
	return not card.has("ant_cost") or f.player_view.get_status("ants") >= card.ant_cost

static func eligible(card: Dictionary) -> bool:
	return not (is_x(card) or card.has("all_ants") or card.get("unplayable", false) or card.has("health_cost") or card.has("batch") or card.has("play_top") or card.has("spectral"))

static func can_replay(card: Dictionary) -> bool:
	return card.type == "attack" and eligible(card) and not card.has("replayed")

static func pick(f) -> String:
	var queue: Array = f._guardian_state.get("choices", [])
	return "" if queue.is_empty() else queue[0]

static func creates_bites(card: Dictionary) -> bool:
	return card.has("transform_hand") or card.has("discard_bites") or card.get("buffs", {}).has("circling_teeth")

static func next_bite_damage(f) -> int:
	return int(GameData.CARDS.shark_bite.damage) + bites_played(f)

static func bites_played(f) -> int:
	return int(f._guardian_state.get("bites_played", 0))

static func make_bite(f) -> Dictionary:
	var bite := GameData.make_card_instance("shark_bite")
	bite.damage = next_bite_damage(f)
	if not f.secondary: Compendium.mark_card(bite.id)
	return bite

# New Bites enter the next normal reshuffle without disturbing the current draw pile.
static func add_bites_to_discard(f, count: int) -> void:
	for i in count:
		f.discard_pile.append(make_bite(f))

# Called once per play, after any echoes. Keep the actual cards up to date so
# pile viewers, replay effects and co-op snapshots all show the same damage.
static func grow_bites(f, played: Dictionary) -> void:
	f._guardian_state.bites_played = bites_played(f) + 1
	played.damage += 1
	for pile in [f.hand, f.draw_pile, f.discard_pile, f.exhaust_pile, f._guardian_state.get("reserve", [])]:
		for card in pile:
			if card.id == "shark_bite": card.damage += 1

static func exhausted_bites(f) -> int:
	return f.exhaust_pile.filter(func(c): return c.id == "shark_bite").size()

static func options(f, kind: String) -> Array:
	var pile: Array = f.exhaust_pile if kind == "play_exhaust" else f.hand
	var indices := []
	var pairs := {}
	for i in pile.size():
		var c: Dictionary = pile[i]
		if c.has("batch") or c.has("spectral"): continue # Generated choose-one offers must expire together.
		if kind == "transform_hand" and (c.id == "shark_bite" or c.has("starlit") or c.has("seed_index")): continue
		if kind == "play_exhaust" and (not can_replay(c) or not can_pay_ants(f,c)): continue
		if kind == "compress":
			if not c.has("upgrade") or c.has("unplayable") or is_x(c) or c.has("seed_index"): continue
			if not pairs.has(c.id):
				pairs[c.id] = i
			elif pairs[c.id] >= 0:
				indices.append(pairs[c.id])
				pairs[c.id] = -1
			continue
		indices.append(i)
	return indices

static func available(f, card: Dictionary) -> bool:
	if card.has("exhaust_hand") or card.has("put_on_top"):
		var drawing: bool = card.has("draw") and (not f.draw_pile.is_empty() or not f.discard_pile.is_empty())
		if not drawing and not f.hand.any(func(c): return not is_same(c,card) and not c.has("batch") and not c.has("spectral")): return false
	if card.has("compress") and not card.has("draw"):
		return not options(f,"compress").is_empty()
	if card.has("dredge"): return not f.draw_pile.is_empty() or not f.exhaust_pile.is_empty()
	if card.has("return_bites"): return exhausted_bites(f) > 0
	if card.has("play_exhaust"): return not options(f,"play_exhaust").is_empty()
	return not is_x(card) or f.energy > 0

static func trim(f) -> void:
	while pick(f) != "" and options(f,pick(f)).is_empty():
		f._guardian_state.choices.pop_front()
	if pick(f) == "": f._guardian_state.erase("choices")

static func exhaust(f, card: Dictionary) -> void:
	f.exhaust_pile.append(card)
	f.Blessings.exhaust(f)
	f.player_view.gain_block(f.player_view.get_status("exhaust_block"))
	if not f._starter_triggers.has("exhausted"):
		f._starter_triggers.exhausted = true
		var roots: int = f.player_view.get_status("deep_roots")
		if roots > 0:
			f._draw_cards(roots)

static func empty(f) -> void:
	var n: int = f.player_view.get_status("empty_draw")
	if n > 0 and f.hand.is_empty() and not f._starter_triggers.has("empty"):
		f._starter_triggers.empty = true
		f._draw_cards(n)

static func discard(f, card: Dictionary) -> void:
	f.discard_pile.append(card)
	var n := int(f._starter_triggers.get("discarded",0)) + 1
	f._starter_triggers.discarded = n
	var refund: int = f.player_view.get_status("discard_energy") if n == 1 else 0
	if card.has("on_discard_energy") and card.get("refund_turn",-1) != f.turn_number:
		card.refund_turn = f.turn_number
		refund += int(card.on_discard_energy)
	if refund > 0:
		f.energy += refund
		f._animate_energy_change(refund)
	if card.has("on_discard_draw"): f._draw_cards(card.on_discard_draw)

static func choose(f, index: int) -> void:
	var kind := pick(f)
	if kind.is_empty() or not options(f,kind).has(index): return
	f._guardian_state.choices.pop_front()
	var c: Dictionary
	if kind == "transform_hand":
		var result := make_bite(f)
		f._entries.append("%s → %s" % [f.hand[index].name, result.name])
		f.hand[index] = result
	elif kind == "play_exhaust":
		c = f.exhaust_pile.pop_at(index)
		c.replayed = true
		f._play_free(c)
	else:
		c = f.hand.pop_at(index)
		match kind:
			"discard_hand": discard(f,c)
			"exhaust_hand": exhaust(f,c)
			"put_on_top": f.draw_pile.append(c)
			"compress":
				var j: int = f.hand.find_custom(func(other): return other.id == c.id and not other.has("batch") and not other.has("spectral") and other.has("upgrade"))
				var other: Dictionary = f.hand.pop_at(j)
				var copy: Dictionary = (other if other.upgraded else c).duplicate(true)
				GameData.upgrade_card_instance(copy)
				copy.erase("normal_cost")
				copy.cost = 0
				f.hand.append(copy)
				f._newly_drawn_cards.append(copy)
				exhaust(f,c)
				exhaust(f,other)
	empty(f)
	trim(f)
	f._check_combat_end()
	if not f.combat_over: f._refresh_all_ui()

# Merge is optional and consumes the pair without playing either half.
# Compression remains separate and explicitly triggers Exhaust effects.
static func pairs(f) -> Array:
	# One option per species. Combine upgraded copies first.
	var by_id := {}
	for i in f.hand.size():
		var card: Dictionary = f.hand[i]
		if not card.has("fuse") or card.has("batch"): continue
		if not by_id.has(card.id): by_id[card.id] = []
		if card.get("upgraded",false): by_id[card.id].push_front(i)
		else: by_id[card.id].append(i)
	var choices := []
	for slots in by_id.values():
		if slots.size() >= 2:
			# Save a lone upgraded copy when two base cards can merge instead.
			if slots.size() >= 3 and f.hand[slots[0]].get("upgraded",false) and not f.hand[slots[1]].get("upgraded",false):
				slots.pop_front()
			choices.append([mini(slots[0],slots[1]),maxi(slots[0],slots[1])])
	return choices

static func pair(f, index := -1) -> Array:
	for slots in pairs(f):
		if index == -1 or slots[0] == index:
			return slots
	return []

# A drag chooses both actual copies, even if a third copy has an upgrade.
static func exact_pair(f, first: int, second: int) -> Array:
	if first == second or mini(first,second) < 0 or maxi(first,second) >= f.hand.size(): return []
	var a: Dictionary = f.hand[first]
	var b: Dictionary = f.hand[second]
	if a.has("batch") or b.has("batch") or a.id != b.id: return []
	if not a.has("fuse") or a.fuse != b.get("fuse"): return []
	return [mini(first,second),maxi(first,second)]

static func fused(a: Dictionary, b: Dictionary) -> Dictionary:
	# A mixed pair uses the base card, regardless of drag direction.
	var mixed: bool = a.get("upgraded", false) != b.get("upgraded", false)
	var result: Dictionary = (b if mixed and a.get("upgraded", false) else a).duplicate(true)
	# Remove just the single upgrade bonus. Permanent edits to either half
	# still contribute exactly once.
	var bonus := 0
	if mixed and a.fuse != "moss":
		var stat := "block" if a.fuse == "shield" else "damage"
		var base: Dictionary = GameData.CARDS[a.id]
		bonus = base.upgrade[stat] - base[stat]
	result.upgraded = a.get("upgraded", false) and b.get("upgraded", false)
	for key in ["fuse","replicate","retain","normal_cost","starlit","upgrade","exhaust"]:
		result.erase(key)
	result.cost = 0
	match a.fuse:
		"shield":
			result.name = "United Shield"
			result.block = a.block + b.block + 5 - bonus
			result.draw = 2
		"tunnel":
			result.name = "Tunnel Collapse"
			result.target = "all_enemies"
			result.damage = a.damage + b.damage + 8 - bonus
		"moss":
			result.name = "Moss Queen"
			result.buffs.ants = 9
			result.gain_energy = 2 if result.upgraded else 1
	return result

static func fuse(f, matches: Array) -> void:
	var b: Dictionary = f.hand.pop_at(matches[1])
	var a: Dictionary = f.hand.pop_at(matches[0])
	var result := fused(a,b)
	f.hand.insert(matches[0],result)
	f._entries.append("%s → %s" % [a.name,GameData.get_card_display_name(result)])
	f._refresh_all_ui()

static func spectral(f, card: Dictionary) -> void:
	# Discounts apply to the original only. A ghost can never pay for itself.
	if not card.has("spectral_copy") or f.hand.size() >= 10: return
	var ghost := card.duplicate(true)
	for key in ["normal_cost","starlit","opening","replayed","upgrade","draw","gain_energy"]:
		ghost.erase(key)
	ghost.cost = 1
	ghost.name = "Spectral Volley"
	ghost.spectral = true
	ghost.exhaust = true
	ghost.ethereal = true
	f.hand.append(ghost)
	f._newly_drawn_cards.append(ghost)

static func effects(f, card: Dictionary, target) -> void:
	var state: Dictionary = f._guardian_state
	if card.has("dredge"):
		# Only the current draw pile. Normal drawing would reshuffle discard.
		while not f.draw_pile.is_empty():
			exhaust(f, f.draw_pile.pop_back())
		while f.hand.size() < 10 and not f.exhaust_pile.is_empty():
			var index: int = f.run_state.rng.randi_range(0, f.exhaust_pile.size() - 1)
			var recovered: Dictionary = f.exhaust_pile.pop_at(index)
			f.hand.append(recovered)
			f._newly_drawn_cards.append(recovered)
	if card.has("discard_bites"):
		add_bites_to_discard(f, card.discard_bites)
	if card.has("return_bites"):
		for i in range(f.exhaust_pile.size() - 1, -1, -1):
			if f.hand.size() >= 10: break
			if f.exhaust_pile[i].id != "shark_bite": continue
			var bite: Dictionary = f.exhaust_pile.pop_at(i)
			f.hand.append(bite)
			f._newly_drawn_cards.append(bite)
	if card.has("reveal_top"): state.reveal_top = true
	if card.has("next_energy"):
		state.next_energy = int(state.get("next_energy",0)) + card.next_energy
	if card.has("delayed_damage"):
		if not state.has("due"): state.due = []
		state.due.append({"turn":f.turn_number+2,"amount":card.delayed_damage,
			"target":f.enemies.find(target),"area":card.target=="all_enemies"})
	for i in int(card.get("exhaust_top",0)):
		f._ensure_draw()
		if f.draw_pile.is_empty(): break
		exhaust(f,f.draw_pile.pop_back())
	if card.has("replicate"):
		if not state.has("copies"): state.copies = {}
		var count := int(state.copies.get(card.id,0))
		if count < 6:
			state.copies[card.id] = count + 1
			f.discard_pile.append(card.duplicate(true))
	for kind in LABELS:
		if card.has(kind):
			if not state.has("choices"): state.choices = []
			for i in int(card[kind]): state.choices.append(kind)
	if card.has("play_top"):
		f._ensure_draw()
		if not f.draw_pile.is_empty() and eligible(f.draw_pile.back()) and can_pay_ants(f, f.draw_pile.back()):
			if not state.has("free_plays"): state.free_plays = []
			state.free_plays.append(f.draw_pile.pop_back())

static func start(f) -> void:
	var state: Dictionary = f._guardian_state
	add_bites_to_discard(f, f.player_view.get_status("circling_teeth"))
	var later := []
	for effect in state.get("due",[]):
		if effect.turn > f.turn_number:
			later.append(effect)
			continue
		var targets: Array = f._living_enemies()
		if targets.is_empty(): break
		if not effect.area:
			var original = f.enemies[effect.target] if effect.target >= 0 else null
			targets = [original if original in targets else targets.front()]
		for enemy in targets:
			f.run_state.stats_damage_dealt += enemy.receive_damage(effect.amount)
			f._entries.append("Stalk · %d damage → %s" % [effect.amount,enemy.display_name])
	if state.has("due"):
		state.due = later
		f._check_combat_end()
	if f.combat_over: return
	for i in f.player_view.get_status("exhaust_replay"):
		var j: int = f.exhaust_pile.rfind_custom(func(c): return can_replay(c) and can_pay_ants(f,c))
		if j < 0 or f.combat_over: break
		var card: Dictionary = f.exhaust_pile.pop_at(j)
		card.replayed = true
		f._play_free(card)
