extends RefCounted

const Gifts = preload("res://scripts/core/GuardianGifts.gd")
const Cards = preload("res://scripts/core/BlessingCards.gd")

# All combat work happens on the host, against the acting hero's own run.
# Temporary cards stay in that hand, never in the permanent deck.
static func enemy_data(fight, id: String, data: Dictionary) -> Dictionary:
	if id != "boss_lion_emperor": return data
	var choices := []
	for member in [fight] + fight.teammates:
		var choice := int(member.run_state.relic_counters.get("kings_weakness",0))
		if choice > 0 and choice not in choices: choices.append(choice)
	if choices.is_empty(): return data
	var enemy := data.duplicate(true)
	for phase in [enemy,enemy.second_phase]:
		if 1 in choices:
			for key in ["hp_min","hp_max","hp"]:
				if phase.has(key): phase[key] = roundi(phase[key] * 0.85)
		if 2 in choices:
			for move in phase.moves:
				if move.has("damage"): move.damage = maxi(0,move.damage-4)
	if 3 in choices: fight._guardian_state.exposed = true
	return enemy

static func opening(fight) -> void:
	var run = fight.run_state
	if run.has_relic("reed_trial") and int(run.relic_counters.get("reed_trial",0)) >= 2:
		fight._buff_player("strength",1)
	if run.has_relic("scale_trial") and int(run.relic_counters.get("scale_trial",0)) >= 2:
		fight._buff_player("thorns",2)
	if fight._guardian_state.has("exposed"):
		fight.enemies[0].add_status("vulnerable",4)

static func new_turn(fight) -> int:
	var run = fight.run_state
	var extra := 0
	if fight.turn_number == 1:
		if int(run.relic_counters.get("quill_trial",0)) >= 3: extra += 2
		if int(run.relic_counters.get("sky_trial",0)) >= 2: fight.energy += 2
	if run.has_relic("river_life") and fight.turn_number <= 5:
		fight._heal_player(2)
		run.hp = fight.player_view.hp
		run.state_changed.emit()
	for card in fight.draw_pile + fight.discard_pile:
		if card.id == "meteor_shower" and not card.has("normal_cost"):
			card.cost = maxi(0,4 + int(card.get("etch",{}).get("cost",0)) - fight.turn_number + 1)
	var state: Dictionary = fight._guardian_state
	for i in int(state.get("gardens",0)):
		var flowers: Array = Cards.FLOWERS.slice(1) if int(state.get("lotuses",0)) >= 2 else Cards.FLOWERS
		var id: String = flowers[run.rng.randi_range(0,flowers.size()-1)]
		if id == "garden_lotus": state.lotuses = int(state.get("lotuses",0))+1
		_generate(fight,[id],0)
	return extra

static func _generate(fight, ids: Array, picks: int) -> void:
	var state: Dictionary = fight._guardian_state
	state.batch = int(state.get("batch",0))+1
	for id in ids:
		var token := GameData.make_card_instance(id)
		if picks > 0:
			token.batch = state.batch
			token.remaining = picks
		if not fight.secondary: Compendium.mark_card(id)
		if not state.has("reserve"): state.reserve = []
		state.reserve.append(token)
	refill(fight)

# Never delete a generated card because a hand was full. Show new options
# first and return any displaced cards as soon as slots open up.
static func refill(fight) -> void:
	var state: Dictionary = fight._guardian_state
	if not state.has("reserve"): return
	while not state.reserve.is_empty():
		if fight.hand.size() >= 10:
			if not state.reserve[0].has("token_icon"): break
			var index: int = fight.hand.find_custom(func(c): return not c.has("token_icon"))
			if index < 0: break
			state.reserve.append(fight.hand.pop_at(index))
		var next: Dictionary = state.reserve.pop_front()
		fight.hand.append(next)
		fight._newly_drawn_cards.append(next)
	if state.reserve.is_empty(): state.erase("reserve")

static func before_play(fight, card: Dictionary, target) -> int:
	var state: Dictionary = fight._guardian_state
	var turn: Dictionary = fight._starter_triggers
	if card.erase("starlit"):
		for pile in [fight.hand,state.get("reserve",[])]:
			var i: int = pile.find_custom(func(other): return other.has("starlit"))
			if i < 0: continue
			var other: Dictionary = pile.pop_at(i)
			other.erase("starlit")
			fight.draw_pile.append(other)
			break
	if card.has("batch"):
		for other in fight.hand.duplicate() + state.get("reserve",[]).duplicate():
			if other.get("batch") != card.batch: continue
			other.remaining -= 1
			if other.remaining == 0:
				fight.hand.erase(other)
				if state.has("reserve"): state.reserve.erase(other)
	if card.has("normal_cost"):
		card.cost = card.normal_cost
		card.erase("normal_cost")
	if card.type == "power" and state.erase("free_power"):
		fight.player_view.add_status("free_power",-1)
	if card.id == "crown_sunder" and target != null:
		target.block = 0
	if card.id == "reed_strike": state.first_reed = fight.cards_played_this_turn == 1
	if card.type == "skill": state.used_skill = true
	if fight.cards_played_this_turn >= 5: state.five_cards = true
	if card.type == "attack" and fight.attacks_played_this_turn >= 2: state.three_attacks = true
	if fight.hand.is_empty() and fight.run_state.has_relic("sun_star") and not turn.has("sun"):
		turn.sun = true
		state.draw_stars = true
	var repeats := 0
	if card.type == "attack" and state.has("destiny"):
		state.erase("destiny")
		fight.player_view.add_status("destiny",-1)
		repeats += 2
	if state.has("aurora") and not turn.has("aurora") and card.type == ("skill" if fight.turn_number%2 else "attack"):
		turn.aurora = true
		repeats += 1
	return repeats

static func free_once(card: Dictionary) -> void:
	if not card.has("normal_cost"): card.normal_cost = card.cost
	card.cost = 0

static func resolve(fight, card: Dictionary, target, drawn_at: int, struck: int) -> void:
	var state: Dictionary = fight._guardian_state
	var hero = fight.player_view
	const POWERS := {"eternal_garden":"gardens","lantern_fox":"foxes","coal_cuirass":"cuirass","aurora":"aurora","destiny_thread":"destiny","second_sight":"free_power"}
	if POWERS.has(card.id):
		var key: String = POWERS[card.id]
		if key in ["gardens","foxes","cuirass"] or not state.has(key):
			hero.add_status(key,1)
			state[key] = hero.get_status(key)
	match card.id:
		"constellation","great_forge","rewrite_fate":
			_generate(fight,card.summon,card.get("picks",0))
		"still_waters": fight._starter_triggers.still = true
		"firefly_path":
			if fight.hand.size() > drawn_at and not fight.hand[drawn_at].get("unplayable",false):
				free_once(fight.hand[drawn_at])
		"owls_reflection":
			for i in range(fight.discard_pile.size()-1,-1,-1):
				if fight.discard_pile[i].type == "attack" and fight.hand.size() < 10:
					var attack: Dictionary = fight.discard_pile.pop_at(i)
					free_once(attack)
					fight.hand.append(attack)
					break
		"daybreak_dive":
			if target != null and target.dead: fight.energy += 2
		"tidal_rush","rebirth_thread":
			fight._heal_player(2 * struck if card.id == "tidal_rush" else ceili((hero.max_hp-hero.hp)*0.25))
			fight.run_state.hp = hero.hp
			fight.run_state.state_changed.emit()
		"fortune_thread": hero.gain_block(hero.block)

static func exhaust(fight) -> void:
	var value := 4 * int(fight._guardian_state.get("cuirass",0))
	if value <= 0: return
	fight.player_view.gain_block(value)
	for enemy in fight._living_enemies(): enemy.receive_damage(value)

static func end_turn(fight) -> void:
	var state: Dictionary = fight._guardian_state
	if fight._starter_triggers.has("still") and fight.attacks_played_this_turn == 0:
		fight._buff_player("dexterity",2)
	if fight.run_state.has_relic("ancient_footprints") and not state.has("footprint") and fight.player_view.block == 0:
		fight.player_view.gain_block(8)
		fight.run_state.trigger_relic("ancient_footprints")
		state.footprint = true
	for i in int(state.get("foxes",0)):
		var living: Array = fight._living_enemies()
		if living.is_empty(): break
		var weakest = living.reduce(func(a,b): return a if a.hp <= b.hp else b)
		weakest.receive_damage(6)
		fight._entries.append("Lantern Fox → " + weakest.display_name + " · 6")

static func victory_relics(fight) -> Array[String]:
	var run = fight.run_state
	var state: Dictionary = fight._guardian_state
	var ids: Array[String] = []
	if run.has_relic("golden_seed"): ids.append("golden_seed")
	if run.has_relic("moonlit_reed") and not state.has("hurt_first"): ids.append("moonlit_reed")
	var goals := {"quill_trial":state.has("used_skill"),"reed_trial":not state.has("hurt_first"),
		"lily_trial":fight.player_view.block >= 5,"scale_trial":state.has("three_attacks"),"sky_trial":state.has("five_cards")}
	for id in Gifts.TRIALS:
		if run.has_relic(id) and goals[id] and int(run.relic_counters.get(id,0)) < Gifts.TRIALS[id]:
			ids.append(id)
	return ids

static func apply_victory_relic(fight, id: String) -> void:
	var run = fight.run_state
	if id == "golden_seed":
		var gold := mini(20,int(run.relic_counters.get(id,0))+5)
		run.set_relic_counter(id,gold)
		run.add_gold(gold)
	elif id == "moonlit_reed":
		fight.player_view.heal_hp(5)
	elif Gifts.TRIALS.has(id):
		var progress := int(run.relic_counters.get(id,0)) + 1
		run.set_relic_counter(id,progress)
		if progress != Gifts.TRIALS[id]: return
		if id != "sky_trial": run.add_relic(Gifts.BOONS[id][2])
		if id == "lily_trial":
			fight._award_max_hp(15, GameData.RELICS[id].name)
		else:
			fight._show_reward("Trial complete!")
