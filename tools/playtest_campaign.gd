extends SceneTree

# Launched by tools/run_playtest.py, which isolates saves and skips presentation delays.
const PythonDeck = preload("res://scripts/core/PythonCards.gd")
const BUILDS := {
	"tiger": {
		"Combo": ["bleed_slash", "hemorrhage", "king_slayer", "primal_wrath"],
		"Prowl": ["predator_stance", "apex_fury", "apex_predator", "savage_bite", "primal_roar", "battle_trance"],
		"Vulnerable": ["blood_scent", "maul", "hunters_mark", "intimidate"],
	},
	"chimp": {
		"Climb": ["canopy_leap", "treetop_ambush", "high_branch", "vine_swing", "branch_kick", "canopy_rain", "bramble_perch", "apex_canopy", "acrobatics"],
		"Discard": ["toxic_spit", "venom_flask", "catalyst_brew", "noxious_canopy", "deadly_toxin"],
		"Shivs": ["high_branch", "apex_canopy", "ambush_flurry", "blade_dance", "thousand_cuts"],
	},
	"eagle": {
		"Soar": ["updraft", "wind_wall", "cyclone_sweep", "aerie_focus", "dive_bomb", "stoop_strike", "apex_stoop", "wind_god_blessing"],
		"Cycling": ["feather_barrage", "razor_plumes", "sky_sovereign", "thermal_glide"],
		"Foresight": ["keen_sight", "gale_gust", "hurricane_fury"],
	},
	"shark": {
		"Submerge": ["undertow", "reef_surge", "breach_strike", "silent_depths", "predator_surge", "maelstrom", "leviathan_form"],
		"Bites": ["blood_trail", "thrash", "feeding_frenzy", "crimson_tide", "megalodon_jaws", "shark_dredge"],
		"Armor & Thorns": ["kelp_armor", "abyssal_hide", "silent_depths", "leviathan_form", "ancient_totem", "stone_skin", "fortify"],
	},
	"wolf": {
		"Pack Swarm": ["lone_howl", "night_sprint", "feral_howl", "pack_frenzy", "bloodmoon_howl", "pack_overrun", "shadow_ambush", "moon_scent", "pack_rush", "alpha_pounce", "alpha_command"],
		"Stalk": ["stalk_prey", "winter_coat"],
		"Rapid Attacks": ["frost_bite", "hamstring", "pack_frenzy"],
	},
	"anteater": {
		"Forage": ["grub_hunt", "hollow_log", "bramble_clay", "split_the_mound", "twin_talons", "deep_forage", "dig_in", "feast_below", "deep_roots"],
		"Blood Price": ["bloodied_hooks", "pay_in_blood", "last_reserves", "earthen_armor", "bloodlust", "blood_pact"],
		"Colony": ["overrun", "living_fortress", "tongue_snap", "clay_wall", "split_patrol", "colony_quake", "red_rally", "black_watch", "fire_line", "royal_nursery", "scout_column", "tunnel_rush", "homeward_hook", "soldier_swarm", "living_bridge", "queen_march"],
	},
	"duo": {
		"Tag Team": ["shielding_dash", "rooftop_step", "strike_from_cover", "ember_ambush"],
		"Scent Hunt": ["rake_and_run", "bay_and_bite", "tandem_charge", "scent_of_trouble"],
		"Fetch": ["heel_guard", "two_against_the_pride"],
	},
	"badger": {"Biteback": [], "Musk": [], "Thick Hide": []},
	"python": {"Constrict": [], "Shed": [], "Venom": []},
	"armadillo": {
		"Rolling Thunder": [], "Bulwark": [], "Delve": [],
	},
}
# Opening preferences, separate from shop prices and later acts.
const KAZI_SCORE := {
	"carve": 32, "cursed_fang": 30, "tusk_charm": 28, "ancient_footprints": 26,
	"light": 24, "ivory_wall": 22, "golden_seed": 20, "plains_charge": 18,
}
# Defensive fights can keep making HP progress well past turn 80. Keep a
# finite watchdog independent of the action limit within a single turn.
const MAX_COMBAT_TURNS := 300
const RELIC_VALUE := {
	"cursed_fang": 31, "shackled_mane": 23, "obsidian_crown": 21, "bloodmoon_idol": 22,
	"sunstone_amulet": 29, "sacred_bark_idol": 28, "war_drum": 20, "iron_bracer": 18,
	"lion_tooth": 18, "crimson_vial": 17, "acacia_bark": 2, "bone_talisman": 17,
}

var game
var run
var data
var combat
var theme_cards: Array
var result: Dictionary
var failure := ""
# Retain the original policy only for reproducing historical studies.
var include_potions := OS.get_environment("LION_PLAYTEST_POTIONS") == "yes"

func _initialize() -> void:
	call_deferred("_play_series")

func _play_series() -> void:
	run = root.get_node("RunState")
	data = root.get_node("GameData")
	game = load("res://scenes/Main.tscn").instantiate()
	root.add_child(game)
	combat = game._combat_screen
	var output := FileAccess.open(OS.get_environment("LION_PLAYTEST_OUTPUT"), FileAccess.WRITE)
	if output == null:
		push_error("Cannot open playtest output")
		quit(1)
		return
	var count := OS.get_environment("LION_PLAYTEST_COUNT").to_int()
	var start_index := OS.get_environment("LION_PLAYTEST_START").to_int()
	var policy := OS.get_environment("LION_PLAYTEST_POLICY")
	var only_hero := OS.get_environment("LION_PLAYTEST_HERO")
	for hero in BUILDS:
		if not only_hero.is_empty() and hero != only_hero:
			continue
		for offset in range(count):
			var index := start_index + offset
			var build: String = BUILDS[hero].keys()[index % BUILDS[hero].size()]
			if policy == "open":
				build = "Open"
			elif policy.is_valid_int() and policy.to_int() >= 1 and policy.to_int() <= BUILDS[hero].size():
				build = BUILDS[hero].keys()[policy.to_int() - 1]
			var run_seed := 824701 + index * 7919
			await _play_run(hero, build, run_seed)
			output.store_line(JSON.stringify(result))
			output.flush()
			print("%s %02d/%02d | %s | %s | floor %d" % [
				hero, offset + 1, count, build, result.outcome, result.floor])
			if not failure.is_empty():
				push_error(failure)
				quit(1)
				return
	quit()

func _play_run(hero: String, build: String, run_seed: int) -> void:
	game._return_to_title()
	theme_cards = BUILDS[hero].get(build, []).duplicate()
	for cid in data.CARDS:
		var card: Dictionary = data.CARDS[cid]
		if card.hero == hero and card.get("build") == build:
			theme_cards.append(cid)
	result = {
		"hero": hero, "build": build, "seed": run_seed, "fights": [], "route": [],
		"drafts": [], "plays": {}, "potions_used": [], "blessings": [], "rest_actions": [],
	}
	OS.set_environment("LION_PLAYTEST_SEED", str(run_seed))
	seed(run_seed)
	var level: int = run.LEVELS.find(OS.get_environment("LION_PLAYTEST_DIFFICULTY"))
	game._on_hero_chosen(hero, maxi(0, level))
	game._event_screen._last_event_id = ""
	result.difficulty = run.LEVELS[run.difficulty]
	for _step in range(250):
		await process_frame
		if game._end_modal.visible:
			break
		match game._current_screen:
			game._blessing_screen:
				_choose_blessing()
			game._map_screen:
				_choose_room()
			game._combat_screen:
				await _fight()
			game._reward_screen:
				_claim_rewards()
			game._rest_screen:
				_use_rest_site()
			game._shop_screen:
				_shop()
			game._event_screen:
				_choose_event()
			_:
				failure = "Unexpected campaign screen"
		if not failure.is_empty():
			break

	if not game._end_modal.visible and failure.is_empty():
		failure = "Campaign step limit reached"
	if game._end_modal.visible and run.hp > 0 and (run.stats_bosses_slain != 5 or run.floor_num != 66):
		failure = "Victory screen reached without clearing all 65 rooms and five bosses"
	result.merge({
		"outcome": "invalid" if not failure.is_empty() else ("victory" if run.hp > 0 else "defeat"),
		"act": run.act_index + 1, "floor": run.floor_num, "hp": run.hp, "max_hp": run.max_hp,
		"gold": run.gold, "bosses_slain": run.stats_bosses_slain,
		"enemies_slain": run.stats_enemies_slain, "turns": run.stats_turns_taken,
		"cards_played": run.stats_cards_played, "recorded_damage": run.stats_damage_dealt,
		"relics": run.relics.duplicate(), "deck": [], "theme_ids": theme_cards,
	})
	for card in run.deck:
		result.deck.append({"id": card.id, "upgraded": card.get("upgraded", false)})

func _blessing_score(option: Dictionary) -> float:
	if run.act_index == 0 and KAZI_SCORE.has(option.id):
		if option.id == "cursed_fang":
			# Anteater starts with little HP. Wolf and Chimp prefer Kazi's
			# opening Block and Energy over paying HP every fight.
			match run.hero_id:
				"anteater": return KAZI_SCORE.plains_charge - 1
				"wolf", "chimp": return KAZI_SCORE.tusk_charm - 1
		return KAZI_SCORE[option.id]

	var score := 0.0
	if option.has("relic"):
		var rarity: String = data.RELICS[option.relic].rarity
		score = float(RELIC_VALUE.get(option.relic, 20 if rarity == "guardian" else 16))
	if option.has("card"): score = 22.0
	if option.has("edit"): score = 18.0
	if option.has("draft"): score += 24 if option.draft == "rare" else 18
	if option.has("plus"): score += 3
	if option.has("cleanse"): score += 12
	score += 9 * int(option.get("remove", 0)) + 14 * int(option.get("transform", 0))
	score += 8 * int(option.get("upgrade", 0))
	if include_potions: score += 6 * int(option.get("potions", 0))
	score += 1.2 * int(option.get("life", 0))
	score += minf(30, int(option.get("gold", 0)) * (0.09 if run.act_index == 4 else 0.17))
	score -= 0.1 * int(option.get("price", 0)) + 0.65 * int(option.get("hurt", 0))
	if option.has("curse"): score -= 8
	return score

func _choose_blessing() -> void:
	var screen = game._blessing_screen
	var best: Button
	var best_score := -INF
	for node in screen._choices_box.get_children():
		if node.is_queued_for_deletion():
			continue
		var option: Dictionary = node.get_meta("playtest_option")
		var score := _blessing_score(option)
		if score > best_score:
			best = node
			best_score = score
	result.blessings.append({"picked":best.get_meta("playtest_option").id,
		"offers":screen.offers.map(func(g): return g.id), "relics":screen.offers.filter(func(g): return g.has("relic")).size(),
		"relic":best.get_meta("playtest_option").get("relic", "")})
	best.pressed.emit()
	if screen.preview.visible:
		screen.preview.accept.pressed.emit()
	if screen.picker.visible:
		var picker = screen.picker
		var targets := range(run.deck.size()).filter(func(i): return picker.eligible(run.deck[i]))
		var last = targets.filter(func(i): return picker.Edits.valid_last(picker.verb,run.deck[i])).back()
		targets.erase(last)
		for i in mini(picker.required-1,targets.size()):
			picker._toggle(targets[i])
		picker._toggle(last)
		picker._confirm.pressed.emit()
	if screen._card_pick_box.visible:
		if screen._card_pick_row.get_child(0) is Button:
			screen._card_pick_row.get_child(0).pressed.emit()
		else:
			_pick_card(screen._card_pick_row, "blessing", -INF)
	if not screen.completed or game._current_screen != game._map_screen:
		failure = "Blessing choice unfinished"

func _choose_room() -> void:
	var best := {}
	var best_score := -INF
	var missing := int(run.max_hp - run.hp)
	var hp_ratio: float = float(run.hp) / run.max_hp
	for id in run.get_available_next_node_ids():
		var node: Dictionary = run.get_node_by_id(id)
		var score := 0.0
		match node.type:
			"combat": score = 10.0 if hp_ratio >= 0.58 else 3.0
			"elite": score = 15.0 if hp_ratio > 0.78 and (run.deck.size() >= 13 or run.hero_id == "wolf") else -8.0
			"rest": score = (16.0 if missing >= 18 else 7.0) if not run.has_relic("bloodmoon_idol") else 6.0
			"shop": score = 14.0 if run.gold >= 145 else (8.0 if run.gold >= 48 else 1.0)
			"event": score = 11.0 if hp_ratio < 0.70 else 8.0
			_: score = 20.0
		for next_id in node.next:
			var next_type: String = run.get_node_by_id(next_id).type
			if next_type == "rest" and missing >= 18:
				score += 1.4
			elif next_type == "shop" and run.gold >= 120:
				score += 0.8
		if score > best_score:
			best = node
			best_score = score
	if best.is_empty():
		failure = "Map has no available next room"
		return
	result.route.append({"act": run.act_index + 1, "id": best.id, "type": best.type})
	game._map_screen.node_selected.emit(run.visit_node(best.id))
	if include_potions and run.hp <= run.max_hp - 23 and game._current_screen != combat:
		var idx: int = run.potions.find("healing_brew")
		if idx >= 0:
			result.potions_used.append("healing_brew")
			game._on_hud_potion_clicked(idx, Vector2.ZERO)

func _card_value(card: Dictionary) -> float:
	var buffs: Dictionary = card.get("buffs", {})
	var debuffs: Dictionary = card.get("debuffs", {})
	var area: bool = card.get("target") == "all_enemies"
	var damage := float(card.get("damage", 0)) * int(card.get("hits", 1))
	var block := int(card.get("block", 0)) + PythonDeck.spiral_block(card, run.deck)
	# Estimate the opening stock plus a few recruitment plays when drafting.
	# In combat the normal damage and Block previews use the exact balance.
	if card.has("all_ants"):
		var recruits: int = run.deck.filter(func(c): return c.get("buffs", {}).has("ants")).size()
		var stock := 3 + mini(recruits, 4)
		damage *= stock
		block *= stock
	var value := damage * (1.25 if area else 0.73) + block * 0.85
	# Value secondary effects when drafting and upgrading, including the
	# whole payoff on cards like Hunt Signal that have no immediate hit.
	value += int(card.get("delayed_damage", 0)) * (0.53 if area else 0.4)
	value += 0.6 * (int(card.get("grow_damage", 0)) + int(card.get("retain_gain", 0)))
	value += 4.0 * int(card.get("next_energy", 0))
	value += 1.1 * int(buffs.get("fortified", 0))
	if card.has("play_top"): value += 6.0
	# Credit one empty-hand refill. Discard payoffs require an actual source.
	value += 2.8 * int(buffs.get("empty_draw", 0))
	var discard_reward := 0.0
	if card.has("damage_per_discard") or card.has("on_discard_draw") or card.has("on_discard_energy") or buffs.has("discard_energy"):
		var sources := 0
		for owned in run.deck:
			if owned.has("discard_hand"): sources += 1
		if sources > 0:
			value += (1.25 if area else 0.73) * int(card.get("damage_per_discard", 0))
			value += 5.0 * mini(sources, 3) * int(buffs.get("discard_energy", 0))
			# A discarded card forgoes its printed play. Credit only the better option.
			discard_reward = 2.8 * int(card.get("on_discard_draw", 0)) + 5.0 * int(card.get("on_discard_energy", 0))
	# Credit half of a conditional Combo payoff at draft time. During
	# combat, the current target and previous plays determine eligibility.
	if card.has("combo"):
		var bonus: Dictionary = card.combo
		var payoff := 2.8 * int(bonus.get("draw", 0)) + 5.0 * int(bonus.get("energy", 0))
		payoff += 1.2 * int(bonus.get("heal", 0)) + 0.85 * int(bonus.get("block", 0))
		if card.type == "attack":
			var extra := damage if bonus.get("double", false) else float(bonus.get("damage", 0))
			payoff += 0.73 * (extra + data.COMBO_HIT_BONUS)
		value += 0.5 * payoff
	if card.has("transform_hand"): value += 6.0
	value += 2.5 * int(card.get("discard_bites", 0))
	if card.has("dredge"): value += 14.0
	if card.has("return_bites"):
		value += 6.0 * mini(4,run.deck.filter(combat.Flow.creates_bites).size())
	if card.has("damage_per_bite"):
		var sources: int = run.deck.filter(combat.Flow.creates_bites).size()
		value += int(card.damage_per_bite) * minf(2.0, sources * 0.7) * int(card.get("hits",1))
	value += float(card.get("draw", 0)) * 2.8 + float(card.get("gain_energy", 0)) * 5.0
	value += float(card.get("heal", 0)) * 1.2 + float(card.get("add_cards", []).size()) * 3.1
	value += float(card.get("climb", 0)) * 4.8
	# Reuse the combat policy's existing estimates for these Exhaust
	# effects. Replay needs a way to get an Attack into Exhaust.
	if card.has("compress"): value += 9.0
	if card.has("play_exhaust") or buffs.has("exhaust_replay"):
		for source in run.deck:
			if source.has("exhaust_top") or source.has("exhaust_hand") or source.has("compress") or (source.has("exhaust") and combat.Flow.can_replay(source)):
				value += 9.0
				break
	value += 0.5 * float(card.get("relay_damage", 0)) * int(card.get("hits", 1))
	value += 0.6 * float(card.get("relay_block", 0)) + 1.9 * float(card.get("relay_draw", 0))
	value += 1.35 * int(debuffs.get("poison", 0))
	value += (2.5 * int(debuffs.get("weak", 0)) + 1.7 * int(debuffs.get("vulnerable", 0))) * (1.4 if area else 1.0)
	value += int(debuffs.get("scent", 0)) * (2.333333 if area else 1.6)
	if card.get("fetch", false):
		value += 5.5
	if card.get("special") in ["replay", "pursuit"]:
		value += 3.0
	var buff_values := {
		"unstoppable": 16.0 / 3.0, "colony_instinct": 16.0, "prowl": 19.0, "prowl_discount": 4.0, "boulder_discount": 4.0, "twin_fangs": 12.0, "prowl_guard": 2.3, "prowl_draw": 13.0,
		"bite_heal": 7.0, "circling_teeth": 17.0, "hunt_guard": 16.0, "hunt_draw": 11.0, "ants": 2.0, "deep_roots": 8.0, "bloodlust": 6.0, "blood_pact": 3.5,
		"forage": 5.0, "blood_guard": 1.8, "exhaust_block": 1.8, "crystal_guard": 1.2,
		"shed_guard": 2.5, "contagion": 9.0, "emerald_moon": 13.0, "plating": 2.7, "momentum": 2.4, "crystal": 4.4,
		"strength": 4.0, "ritual": 7.0, "dexterity": 4.0, "thorns": 2.0, "biteback": 0.85, "tenacity": 2.9,
		"aerie": 8.0, "soar": 3.1, "pack": 5.9, "submerge": 4.9, "metallicize": 2.8,
		"thousand_cuts": 5.2, "noxious": 6.0, "regen": 2.5, "artifact": 1.0,
	}
	for status in buffs:
		value += float(buff_values.get(status, 0.0)) * int(buffs[status])
	if buffs.has("feather_guard"):
		var generators := 0
		for owned in run.deck:
			if "wind_feather" in owned.get("add_cards", []):
				generators += 1
		value += mini(generators, 4) * int(buffs.feather_guard)
	var special: String = card.get("special", "")
	match special:
		"double_if_vulnerable", "multiply_poison":
			value += 8.0 if card.id in theme_cards else 4.0
		"soar_burst", "double_if_submerged":
			value += 7.0
		"energy_if_pack", "energy_after_attack", "energy_if_soar", "energy_if_submerged":
			value += 4.0
		"pack_burst", "alpha_pack_burst", "trigger_pack":
			value += 10.0
		"heal_from_exhaust":
			value += 4.0
		"climb_counter":
			value += 2.5
	value += 0.8 * int(card.get("constrict", 0)) * (1.4 if area else 1.0)
	if card.has("shed"): value += 3.5
	if card.has("advance"): value += 4.0 * mini(4, run.deck.filter(func(c):return c.has("shed")).size())
	if card.has("antivenom"): value += 10.0
	if special == "squeeze": value += 4.0
	if card.get("cleanse", false): value += 3.0
	if card.has("bonus_if"): value += 0.5 * int(card.bonus_damage)
	value -= int(card.get("ant_cost", 0)) * 2.0
	value -= float(card.get("cost", 0)) * 4.4
	value -= float(card.get("health_cost", 0)) * 0.95
	value -= float(card.get("self_debuffs", {}).size()) * 3.8
	return maxf(value, discard_reward) if discard_reward > 0 else value

func _draft_value(card: Dictionary) -> float:
	var value := _card_value(card)
	if card.id in theme_cards:
		value += 6.0
	if run.hero_id == "tiger":
		var sources := 0
		for owned in run.deck:
			if owned.get("buffs",{}).has("prowl"): sources += 1
		if card.get("buffs",{}).has("prowl"): value -= 6.0 * sources
		if sources > 0:
			if card.type == "attack": value += 2.0 * mini(3, card.cost)
			if card.type == "skill" and card.cost <= 1: value += 2.0
		elif card.cost > run.base_energy and card.type == "attack":
			value -= 7.0
	if run.hero_id == "python":
		var effects: Dictionary = card.get("buffs", {})
		if effects.has("contagion") or effects.has("emerald_moon"):
			if run.deck.any(func(c): return c.id == card.id): value -= 12.0
		if card.has("antivenom") or effects.has("emerald_moon") or effects.has("contagion"):
			value += mini(4, run.deck.filter(func(c):return c.get("debuffs",{}).has("poison")).size())
	var copies := 0
	for owned in run.deck:
		if owned.id == card.id:
			copies += 1
	value -= 2.7 * copies
	return value

func _draft_threshold() -> float:
	# Permanent pickups give Living Deck both max HP and healing. Keep the
	# usual deck-size penalty so even the Anteater can skip weak offers.
	var growth := 1.5 * int(run.living_deck_gain())
	return 5.0 - growth + 0.55 * maxi(0, run.deck.size() - 13)

func _pick_card(container: Control, source: String, threshold: float) -> bool:
	var choices := []
	var best
	var best_score := threshold
	for node in container.get_children():
		if node.is_queued_for_deletion() or not node.has_signal("card_clicked"):
			continue
		choices.append(node.card_data.id)
		var score := _draft_value(node.card_data)
		if score > best_score:
			best = node
			best_score = score
	var picked: String = best.card_data.id if best != null else ""
	result.drafts.append({"floor": run.floor_num, "source": source, "offered": choices, "picked": picked})
	if best == null:
		return false
	best.card_clicked.emit(best)
	return true

func _claim_rewards() -> void:
	var screen = game._reward_screen
	if screen._chest_section.visible:
		screen._chest_button.pressed.emit()
	for child in screen._rewards_vbox.get_children():
		if not include_potions and child not in screen._entries.values(): continue
		if not child.is_queued_for_deletion() and not child.disabled and child.visible:
			child.pressed.emit()
	if screen._card_section.visible:
		if not _pick_card(screen._cards_row, "boss" if screen._was_boss else "combat", _draft_threshold()):
			screen._skip_card_btn.pressed.emit()
	if screen.offer.has("choices"):
		var best: Button
		var best_score := -INF
		for button in screen._choice_row.get_children():
			if button.is_queued_for_deletion():
				continue
			var relic_id := str(button.get_meta("relic_id"))
			var score := float(RELIC_VALUE.get(relic_id, 10))
			if relic_id == "shackled_mane" and run.act_index == 1 and run.gold >= 125:
				score += 5.0
			if score > best_score:
				best = button
				best_score = score
		if best != null:
			best.pressed.emit()
		else:
			screen._skip_relic_btn.pressed.emit()
	if game._current_screen != screen or game._end_modal.visible:
		return
	if not screen._continue_btn.visible:
		failure = "Reward screen cannot continue"
		return
	screen._continue_btn.pressed.emit()

func _use_rest_site() -> void:
	var screen = game._rest_screen
	var missing: int = run.max_hp - run.hp
	if not run.has_relic("bloodmoon_idol") and (missing >= 18 or (run.hp <= 36 and missing > 0)):
		screen._on_rest()
		result.rest_actions.append("heal")
	elif run.cub_max_hp > 0 and run.cub_hp == 0:
		screen._on_revive()
		result.rest_actions.append("revive")
	else:
		var best := -1
		var best_score := -INF
		for index in range(run.deck.size()):
			var card: Dictionary = run.deck[index]
			if card.get("upgraded", false) or not card.has("upgrade"):
				continue
			var upgraded: Dictionary = data.make_card_instance(card.id, true)
			var score := _card_value(upgraded) - _card_value(card) + 0.22 * _card_value(card)
			if card.id in theme_cards:
				score += 2.0
			if score > best_score:
				best = index
				best_score = score
		if best >= 0:
			result.rest_actions.append("upgrade:" + str(run.deck[best].id))
			screen._pending_upgrade_idx = best
			screen._on_confirm_upgrade()
	screen._leave_btn.pressed.emit()

func _shop() -> void:
	var screen = game._shop_screen
	screen._browse_btn.pressed.emit()
	for _buy in range(6):
		var best: Button
		var best_card: Dictionary
		var best_score := 0.0
		var offers := []
		var slots: Array = screen._cards_row.get_children().filter(
			func(slot): return not slot.is_queued_for_deletion())
		for index in range(slots.size()):
			var entry: Dictionary = screen._price_entries[index]
			if entry.sold or entry.btn.disabled or entry.price > run.gold:
				continue
			var card: Dictionary = slots[index].get_child(0).card_data
			offers.append(card.id)
			var score := _draft_value(card) - _draft_threshold() - 0.042 * float(entry.price)
			if score > best_score:
				best = entry.btn
				best_score = score
				best_card = card
		for entry in screen._price_entries.slice(slots.size()):
			if entry.sold or entry.btn.disabled or entry.price > run.gold:
				continue
			var score := 0.0
			if entry.category == "relics":
				score = float(RELIC_VALUE.get(entry.id, 12)) - 0.058 * float(entry.price)
			elif include_potions and data.POTIONS[entry.id].name == "Baobab Balm" and run.potions.size() < run.max_potions and run.hp <= run.max_hp - 18:
				score = 5.0
			if score > best_score:
				best = entry.btn
				best_score = score
				best_card = {}
		if best == null:
			result.drafts.append({"floor": run.floor_num, "source": "shop", "offered": offers, "picked": ""})
			break
		if not best_card.is_empty():
			result.drafts.append({"floor": run.floor_num, "source": "shop", "offered": offers, "picked": best_card.id})
		best.pressed.emit()
		screen._pull_btn.pressed.emit()
		if screen._busy:
			screen._drop.custom_step(1.0)
	if run.gold >= run.card_remove_cost:
		for index in range(run.deck.size()):
			var card: Dictionary = run.deck[index]
			if card.id == "injury" or (card.id == data.HEROES[run.hero_id].starter_deck[0] and run.deck.size() >= 13):
				screen._pending_remove_idx = index
				screen._on_confirm_remove()
				break
	screen.back_from_stock()
	screen._leave_btn.pressed.emit()

func _choose_event() -> void:
	var screen = game._event_screen
	var best: Button
	var best_score := -INF
	var missing: int = run.max_hp - run.hp
	for button in screen._choices_box.get_children():
		if button.is_queued_for_deletion() or button.disabled:
			continue
		var choice: Dictionary = button.get_meta("playtest_option", {"action": "leave"})
		if not include_potions and "potion" in choice.action: continue
		var score := 0.0
		match choice.action:
			"heal", "heal_oasis": score = float(mini(25, missing))
			"hp_for_relic": score = 18.0 if run.hp >= 40 else -10.0
			"gold": score = 11.0
			"gold_and_hurt": score = 14.0 if run.hp >= 45 else -10.0
			"potion": score = 7.0
			"specific_potion": score = 13.0
			"upgrade_card": score = 8.0
			"upgrade_two_hurt": score = 9.0 if run.hp >= 45 else -10.0
			"max_hp": score = 11.0
			"remove_card": score = 7.0
			"transform_card": score = 12.0
			"relic_and_gold": score = 22.0
			"honor_heal": score = 8.0 + float(mini(missing, 16))
			"three_card_rewards": score = 19.0
			"fight_cub_30_relic": score = 24.0 if run.hp >= 55 and run.act_index >= 1 else -10.0
		if score > best_score:
			best = button
			best_score = score
	if best == null:
		failure = "Event has no enabled choice"
		return
	_resolve_event_button(best)

func _resolve_event_button(best: Button) -> void:
	var screen = game._event_screen
	best.pressed.emit()
	if screen._picker.visible:
		var picker = screen._picker
		var ranked := []
		for widget in picker._grid.get_children():
			var card: Dictionary = widget.card_data
			var value := _card_value(card)
			var score := -value
			if picker.verb == "Duplicate":
				score = value
			elif picker.verb == "Upgrade":
				score = _card_value(data.make_card_instance(card.id, true)) - 0.78 * value
			ranked.append({"score": score, "index": widget.get_meta("deck_index")})
		ranked.sort_custom(func(a, b): return a.score > b.score)
		if ranked.size() < picker.required:
			failure = "Not enough eligible cards for event"
			return
		for i in picker.required:
			picker._toggle(ranked[i].index)
		picker._confirm.pressed.emit()
	while screen._card_reward_box.visible:
		if not _pick_card(screen._card_reward_row, "event", _draft_threshold()):
			screen._skip_card_btn.pressed.emit()
	if game._current_screen == screen and screen._leave_btn.visible and not game._end_modal.visible:
		screen._leave_btn.pressed.emit()

func _fight() -> void:
	# Landmark before the first fight of Act III, independent of the final result.
	if run.act_index == 2 and not result.has("mid_deck"):
		result.mid_deck = run.deck.map(func(c): return c.id)
		result.mid_plays = result.plays.duplicate()
	var entry := {
		"act": run.act_index + 1, "floor": run.floor_num, "kind": combat.encounter_kind,
		"enemies": combat.current_enemy_ids.duplicate(), "enemy_hp": [],
		"hp_start": run.hp, "max_hp": run.max_hp, "cub_start": run.cub_hp,
		"deck_size": run.deck.size(), "energy": combat.max_energy,
		"theme_cards": 0, "theme_plays": 0, "hp_lost": 0, "end_turn_statuses": {},
		"first_turn_block": combat.player_view.block, "feather_guard_block": 0,
		"reserve_hp_start": 0,
		"acacia_bark": run.has_relic("acacia_bark"),
	}
	if run.hero_id == "tiger":
		entry.prowl = {"discounted": 0, "saved": 0, "free": 0, "repeated": 0, "power": false}
	for card in run.deck:
		if card.id in theme_cards:
			entry.theme_cards += 1
	for enemy in combat.enemies:
		entry.enemy_hp.append(enemy.max_hp)
		entry.reserve_hp_start += enemy.get_reserve_hp()
	var play_start: int = run.stats_cards_played
	var trace: bool = combat.encounter_kind == "boss" and OS.get_environment("LION_PLAYTEST_TRACE") == str(result.seed)
	if trace:
		entry["trace"] = []
	while not combat.combat_over:
		if not combat.is_player_turn:
			await process_frame
			continue
		if combat.turn_number > MAX_COMBAT_TURNS:
			failure = "Combat turn limit reached"
			break
		var actions := 0
		while not combat.combat_over and actions < 80:
			actions += 1
			var before: int = run.hp
			var snapshot := _combat_snapshot() if trace else {}
			if combat.Flow.pick(combat) != "":
				combat._choose_card(_best_pick())
				continue
			if not include_potions or not _use_potion():
				var move := _best_card_move()
				if move.is_empty():
					break
				var card: Dictionary = move.card
				result.plays[card.id] = int(result.plays.get(card.id, 0)) + 1
				if card.id in theme_cards:
					entry.theme_plays += 1
				if card.id == "wind_feather":
					entry.feather_guard_block += combat.player_view.get_status("feather_guard")
				if entry.has("prowl"):
					if card.get("buffs", {}).has("prowl"): entry.prowl.power = true
					if card.type == "attack":
						if combat.player_view.get_status("twin_fangs") > 0: entry.prowl.repeated += 1
						if not combat.Flow.is_x(card) and combat._play_cost(card) < card.cost:
							entry.prowl.discounted += 1
							entry.prowl.saved += card.cost - combat._play_cost(card)
							if combat._play_cost(card) == 0: entry.prowl.free += 1
				combat._play_card(card, move.target)
				if trace:
					entry.trace.append({"action": card.id, "before": snapshot, "after": _combat_snapshot()})
			elif trace:
				entry.trace.append({"action": result.potions_used.back(), "before": snapshot, "after": _combat_snapshot()})
			entry.hp_lost += maxi(0, before - run.hp)
		if actions >= 80:
			failure = "Combat action limit reached"
			break
		if not combat.combat_over:
			_record_statuses(entry.end_turn_statuses)
			var before: int = run.hp
			var snapshot := _combat_snapshot() if trace else {}
			combat._on_end_turn_pressed()
			while not combat.combat_over and not combat.is_player_turn:
				await process_frame
			if trace:
				entry.trace.append({"action": "end_turn", "before": snapshot, "after": _combat_snapshot()})
			entry.hp_lost += maxi(0, before - run.hp)
	entry.merge({
		"turns": combat.turn_number, "hp_end": run.hp, "cub_end": run.cub_hp,
		"cards_played": run.stats_cards_played - play_start, "won": combat.combat_over and run.hp > 0,
		"enemy_hp_remaining": _enemy_hp(),
		"second_phase_reached": entry.reserve_hp_start > 0 and combat.enemies[0].get_reserve_hp() == 0,
	})
	result.fights.append(entry)
	while combat.combat_over and game._current_screen == combat and not game._end_modal.visible:
		await process_frame

func _combat_snapshot() -> Dictionary:
	var enemy = combat.enemies[0]
	return {
		"turn": combat.turn_number, "hp": run.hp, "block": combat.player_view.block,
		"player_statuses": combat.player_view.statuses.duplicate(),
		"enemy_hp": enemy.hp, "enemy_block": enemy.block, "reserve_hp": enemy.get_reserve_hp(),
		"enemy_statuses": enemy.statuses.duplicate(), "intent": enemy.current_intent.get("label", ""),
		"hand": combat.hand.map(func(card): return card.id),
	}

func _record_statuses(counts: Dictionary) -> void:
	for status in ["climb", "submerge", "soar", "pack", "metallicize", "thorns", "strength"]:
		if combat.player_view.get_status(status) > 0:
			counts[status] = int(counts.get(status, 0)) + 1
	for status in ["poison", "vulnerable", "weak"]:
		for enemy in combat._living_enemies():
			if enemy.get_status(status) > 0:
				counts[status] = int(counts.get(status, 0)) + 1
				break

func _enemy_hp() -> int:
	var remaining := 0
	for enemy in combat._living_enemies():
		remaining += enemy.hp + enemy.get_reserve_hp()
	return remaining

func _enemy_attack(enemy) -> float:
	var hit: int = enemy.announced_total(combat.player_view.get_status("vulnerable") > 0 and run.cub_hp == 0,
		combat.player_view.get_status("submerge") > 0 and run.cub_hp == 0,
		combat.player_view.get_status("hunt_guard") > 0 and run.cub_hp == 0)
	return hit

func _unblocked_threat() -> float:
	var incoming := 0.0
	for enemy in combat._living_enemies():
		incoming += _enemy_attack(enemy)
	var player = combat.player_view
	var exposed := maxf(0.0, incoming - run.cub_hp - player.block)
	exposed = maxf(0.0, exposed - player.get_status("plating") - mini(5, player.get_status("soar")))
	return exposed * (1.0 - 0.01 * player.climb_dodge_pct) if run.cub_hp == 0 else exposed

func _use_potion() -> bool:
	var alive: Array = combat._living_enemies()
	# Crystal bursts can clear the room before the victory callback.
	if alive.is_empty():
		return false
	var enemy = alive[0]
	var target
	var threat := _unblocked_threat()
	var boss: bool = combat.encounter_kind == "boss"
	var total_hp := _enemy_hp()
	for index in range(run.potions.size()):
		var id: String = run.potions[index]
		var use := false
		target = null
		match id:
			"healing_brew":
				use = run.hp <= run.max_hp - 16
			"fire_potion":
				for candidate in alive:
					if candidate.hp + candidate.block <= 20 and (candidate.hp >= 10 or threat >= 8):
						target = candidate
						break
				use = target != null or (boss and (total_hp < 38 or threat >= 17))
				if target == null:
					target = enemy
			"block_potion":
				use = threat >= 10 and (combat.energy <= 1 or threat >= run.hp)
			"strength_potion", "dexterity_potion":
				use = total_hp >= 67 and (boss or combat.encounter_kind == "elite" or run.potions.size() == run.max_potions)
			"poison_potion", "bleed_potion":
				for candidate in alive:
					if candidate.get_status("artifact") == 0 and (target == null or candidate.hp > target.hp):
						target = candidate
				use = target != null and target.hp >= (40 if boss else 46) and combat.turn_number <= 2
			"energy_potion":
				var costs := 0
				for card in combat.hand:
					if not card.get("unplayable", false):
						costs += int(card.cost)
				use = costs >= combat.energy + 2 and combat.energy <= 1 and (threat >= 8 or boss or run.potions.size() >= 3)
			"swift_potion":
				use = combat.energy >= 2 and combat.hand.size() <= 2 and (total_hp >= 30 or threat >= 8)
			"fear_potion":
				for candidate in alive:
					if candidate.get_status("artifact") == 0 and (target == null or _enemy_attack(candidate) > _enemy_attack(target)):
						target = candidate
				use = target != null and target.hp >= 35 and combat.energy >= 2 and (boss or threat >= 13)
		if use:
			result.potions_used.append(id)
			combat._execute_potion(index, target if data.POTIONS[id].target == "enemy" else null)
			return true
	return false

func _best_pick() -> int:
	var kind: String = combat.Flow.pick(combat)
	var pile: Array = combat.exhaust_pile if kind == "play_exhaust" else combat.hand
	var best := -1
	var highest := -INF
	for i in combat.Flow.options(combat,kind):
		var c: Dictionary = pile[i]
		var points := float(c.get("damage",0))*int(c.get("hits",1)) + int(c.get("block",0)) + 4*int(c.get("draw",0))
		if kind == "transform_hand":
			points = 100.0 if c.get("unplayable",false) else -_card_value(c) - (10 if c.has("transform_hand") else 0)
		if kind in ["discard_hand","exhaust_hand"]:
			points = -points + (30 if c.get("unplayable",false) else 0)
			if kind == "discard_hand":
				if c.get("refund_turn", -1) != combat.turn_number: points += 25 * int(c.get("on_discard_energy", 0))
				points += 15 * int(c.get("on_discard_draw", 0))
		if kind == "put_on_top" and combat.hand.any(func(other): return other.has("play_top") and combat._play_cost(other) <= combat.energy):
			if not combat.Flow.eligible(c): points = -1.0
		if points > highest:
			highest = points
			best = i
	return best

func _best_card_move() -> Dictionary:
	# Fusion is free, including at zero Energy and in a full hand.
	while not combat.Flow.pair(combat).is_empty():
		var before: int = combat.hand.size()
		combat._fuse_pair()
		if combat.hand.size() >= before: break
	var alive: Array = combat._living_enemies()
	var total_hp := _enemy_hp()
	var threat := _unblocked_threat()
	var best := {}
	var best_score := 0.65
	for card in combat.hand:
		if not combat._can_play_card(card):
			continue
		if card.id == "owls_reflection" and _discarded_attack().is_empty():
			continue
		var targets: Array = alive if card.target == "enemy" else [null]
		for target in targets:
			var score := _combat_value(card, target, alive, total_hp, threat)
			if score > best_score:
				best_score = score
				best = {"card": card, "target": target}
	return best

func _discarded_attack() -> Dictionary:
	for i in range(combat.discard_pile.size() - 1, -1, -1):
		if combat.discard_pile[i].type == "attack":
			return combat.discard_pile[i]
	return {}

# Evaluate the free options without playing them or consuming random draws.
# All generated tokens are terminal. The real hand is rescored after each play.
func _blessing_value(card: Dictionary, alive: Array, total_hp: int, threat: float, turns: float) -> float:
	var state: Dictionary = combat._guardian_state
	var future := maxf(0.0, turns - 1.0)
	match card.id:
		"great_forge", "constellation", "rewrite_fate":
			var scores: Array[float] = []
			for id in card.summon:
				var token: Dictionary = data.make_card_instance(id)
				var best := 0.0
				var targets: Array = alive if token.target == "enemy" else [null]
				for enemy in targets:
					best = maxf(best, _combat_value(token, enemy, alive, total_hp, threat))
				scores.append(best)
			scores.sort()
			var value := 0.0
			for i in int(card.get("picks", scores.size())):
				value += scores.pop_back()
			return value
		"fortune_thread":
			return minf(threat, combat.player_view.block) * (2.0 if threat >= run.hp else 1.2)
		"rebirth_thread":
			return 1.2 * ceilf((run.max_hp - run.hp) * 0.25)
		"destiny_thread":
			if state.has("destiny"): return 0.0
			var bonus := minf(future * 5.0, 16.0)
			for attack in combat.hand:
				if attack.type == "attack" and combat._can_play_card(attack):
					bonus = maxf(bonus, 2.0 * attack.get("damage", 0) * attack.get("hits", 1))
			return minf(total_hp, bonus)
		"owls_reflection":
			var attack := _discarded_attack()
			if not attack.is_empty() and int(attack.get("health_cost", 0)) < run.hp:
				return maxf(0.0, _card_value(attack) + 4.4 * attack.cost)
		"lantern_fox":
			return 6.0 * turns
		"eternal_garden":
			return 6.0 * future
		"aurora":
			if not state.has("aurora"): return 7.0 * future
		"coal_cuirass":
			var triggers := 0.0
			for other in combat.hand + combat.draw_pile:
				if other.get("exhaust", false) or other.has("token_icon"):
					triggers += 1.0
			return minf(triggers, turns) * (4.0 * alive.size() + 3.0)
		"tidal_rush":
			return minf(run.max_hp - run.hp, 2 * alive.size())
		"firefly_path":
			if not combat.draw_pile.is_empty() or not combat.discard_pile.is_empty(): return 5.0
		"second_sight":
			if not state.has("free_power"):
				for other in combat.hand + combat.draw_pile:
					if other.type == "power" and other.cost > 0: return 4.0 * other.cost
	return 0.0

func _combat_value(card: Dictionary, target, alive: Array, total_hp: int, threat: float) -> float:
	var player = combat.player_view
	var buffs: Dictionary = card.get("buffs", {})
	var debuffs: Dictionary = card.get("debuffs", {})
	var special: String = card.get("special", "")
	var turns_left := clampf(float(total_hp) / (21.0 + 3.5 * player.get_status("pack") + 1.5 * player.get_status("soar")), 0.5, 5.5)
	var defense_weight := 1.16 + (0.22 if run.hp <= 40 else 0.0)
	if threat >= run.hp:
		defense_weight += 0.8
	var possible_block := maxf(0.0, combat._calc_card_block(card, target))
	# Targeted Combo can grant non-damage effects. Area Combo still
	# activates Unstoppable and Raking Claw at most once per play.
	var combo: Dictionary = {}
	if card.has("combo"):
		combo = combat._predator_bonus(card, target)
		if card.target == "all_enemies":
			for foe in alive:
				combo = combat._predator_bonus(card, foe)
				if not combo.is_empty(): break
		if not combo.is_empty():
			possible_block += player.get_status("unstoppable")
	var switched: bool = combat._is_partner_switch(card)
	var discounted: bool = combat._discounted_attack(card)
	if discounted and not combat._starter_triggers.has("prowl_guard"):
		possible_block += player.get_status("prowl_guard")
	if switched and combat._trail_bond_ready():
		possible_block += 5.0
	if card.target == "all_enemies" and card.type == "attack" and run.has_relic("storm_plume") and not combat._starter_triggers.has("gale"):
		possible_block += 4.0
	var climbs := int(combat._starter_triggers.get("climbs",0))
	if card.has("climb") and run.has_relic("vine_knot") and climbs == 0:
		possible_block += 5.0
	if int(card.get("health_cost", 0)) > 0:
		possible_block += player.get_status("blood_guard")
	if card.id == "wind_feather":
		possible_block += player.get_status("feather_guard")
	if card.get("exhaust", false):
		possible_block += player.get_status("exhaust_block")
	var mitigation := 0.0
	if card.has("climb") and run.cub_hp == 0:
		var dodge_gain: int = player.climb_chance(climbs + 1) - player.climb_dodge_pct
		mitigation += threat * float(dodge_gain) * 0.01
		mitigation += float(dodge_gain) * 0.08 * minf(turns_left, float(card.climb))
	if int(buffs.get("submerge", 0)) > 0:
		if player.get_status("submerge") == 0 and run.cub_hp == 0:
			mitigation += threat * 0.25
		mitigation += 1.8 * minf(turns_left, float(buffs.submerge))
	var damage_value := 0.0
	var killed := 0
	var target_list: Array = alive if card.target == "all_enemies" else ([target] if target != null else [])
	for enemy in target_list:
		var direct := 0
		if card.has("damage"):
			var hit: int = combat._calc_hit_damage(card, enemy)
			var armor: int = 0 if card.id == "crown_sunder" else enemy.block
			var hits := int(combat.energy) if card.has("x_damage") else int(card.get("hits", 1))
			if card.type == "attack": hits *= 1 + player.get_status("twin_fangs")
			var first := 5 if combat._first_bite(card, enemy) else 0
			direct = maxi(0, (hit - first) * hits + first - armor)
			if enemy.get_status("thorns") > 0 and direct < enemy.hp:
				damage_value -= 0.9 * enemy.get_status("thorns") * int(card.get("hits", 1))
			damage_value += 0.88 * mini(direct, enemy.hp) + 0.2 * mini(hit, enemy.block)
			damage_value += 2.0 * float(direct) / maxf(1.0, enemy.hp)
		if card.has("delayed_damage"):
			damage_value += mini(enemy.hp,card.delayed_damage) * clampf((turns_left-1.0)/3.0,0.08,0.82)
		var poison: int = enemy.get_status("poison")
		# Contagion still reaches other enemies if the original target dies
		# or blocks Poison. Each recipient checks its own Artifact.
		if debuffs.has("poison") and player.get_status("contagion") > 0 and card.target == "enemy":
			for other in alive:
				if other != enemy and other.get_status("artifact") == 0:
					damage_value += 1.25 * int(debuffs.poison)
		if direct >= enemy.hp:
			if enemy.get_reserve_hp() == 0:
				killed += 1
				damage_value += 8.0 + minf(threat, _enemy_attack(enemy)) * 0.90
			continue
		if enemy.get_status("artifact") > 0:
			damage_value += 1.6 if not debuffs.is_empty() else 0.0
			continue
		if card.has("constrict"):
			mitigation += minf(_enemy_attack(enemy), card.constrict)
			if not enemy.current_intent.has("damage"): damage_value += 0.6 * card.constrict
		var added_poison := int(debuffs.get("poison", 0))
		if special == "multiply_poison":
			added_poison += poison * (int(card.get("special_val", 2)) - 1)
		var dot_value := minf(maxf(0, enemy.hp - direct - poison),
			float(added_poison) * clampf(turns_left, 1.0, 2.9))
		damage_value += dot_value * 0.73
		if poison < enemy.hp and direct + poison + added_poison >= enemy.hp:
			damage_value += 6.0 + minf(threat, _enemy_attack(enemy)) * 0.90
		if debuffs.has("weak") and enemy.get_status("weak") == 0:
			mitigation += minf(threat, _enemy_attack(enemy)) * 0.26
		if debuffs.has("weak"):
			damage_value += minf(turns_left, float(debuffs.weak)) * 1.1
		if debuffs.has("vulnerable") and enemy.get_status("vulnerable") == 0:
			damage_value += mini(3, int(debuffs.vulnerable)) * (1.6 + 0.4 * combat.energy)

	if killed > 0 and killed == alive.size():
		return 200.0 - float(card.cost)
	var value := damage_value + minf(threat, possible_block + mitigation) * defense_weight
	if card.has("dredge"):
		var pool: int = combat.draw_pile.size() + combat.exhaust_pile.size()
		var slots := mini(11 - combat.hand.size(), pool)
		var expected_bites: float = slots * combat.Flow.exhausted_bites(combat) / float(maxi(pool, 1))
		value += slots * 1.5 + expected_bites * combat.Flow.next_bite_damage(combat)
	if card.has("return_bites"):
		var bites := mini(11 - combat.hand.size(),combat.Flow.exhausted_bites(combat))
		value += bites * (combat.Flow.next_bite_damage(combat) + 0.5 * bites + 1.0)
	if card.has("transform_hand"):
		var picks: Array = combat.Flow.options(combat, "transform_hand")
		var draws: bool = card.has("draw") and not (combat.draw_pile.is_empty() and combat.discard_pile.is_empty())
		if draws or picks.any(func(i):return not is_same(combat.hand[i], card)):
			value += 3.0 + minf(3.0, turns_left)
	value += 0.32 * maxf(0.0, mitigation - threat)
	var heal_amount := int(card.get("heal", 0)) + int(combo.get("heal", 0))
	if card.id == "shark_bite":
		heal_amount += player.get_status("bite_heal")
	if special == "heal_from_exhaust":
		heal_amount += mini(combat.exhaust_pile.size() * 2, int(card.special_val))
	value += 1.12 * minf(float(run.max_hp - run.hp), heal_amount)
	var requested_draw := int(card.get("draw", 0)) + int(combo.get("draw", 0))
	if not combo.is_empty() and run.has_relic("ember_talon") and not combat._starter_triggers.has("claw"):
		requested_draw += 1
	if combat._hunts_vulnerable(card,target): requested_draw += player.get_status("hunt_draw")
	if discounted: requested_draw += player.get_status("prowl_draw")
	if card.get("exhaust", false) and not combat._starter_triggers.has("exhausted"):
		requested_draw += player.get_status("deep_roots")
	if switched:
		requested_draw += int(card.get("relay_draw", 0))
		if combat._trail_bond_ready():
			requested_draw += 1
	var draw := mini(requested_draw, mini(11 - combat.hand.size(), combat.draw_pile.size() + combat.discard_pile.size()))
	# Two United Shields can redraw each other forever. If there is
	# nothing else to draw, score the Block and other triggers alone.
	if draw > 0 and card.id == "anteater_shale_coat" and card.has("draw"):
		var available: Array = combat.draw_pile + combat.discard_pile
		if available.all(func(c): return c.id == "anteater_shale_coat" and c.has("draw")):
			draw = 0
	var cost: int = combat._play_cost(card)
	# Predator Surge can refund its cost, but drawing only more copies
	# of itself never improves the hand or pays for another play.
	if card.id == "predator_surge" and cost >= 1:
		if (combat.draw_pile + combat.discard_pile).all(func(c): return c.id == "predator_surge"):
			return 0.0
	var gain := int(card.get("gain_energy", 0)) + int(combo.get("energy", 0))
	var energy_after: int = combat.energy - cost + gain
	value += int(debuffs.get("scent", 0)) * minf(energy_after, 2.5) * (alive.size() if card.target == "all_enemies" else 1)
	if card.get("fetch", false) and combat._fetch_index() >= 0:
		if not combat._fetched_this_turn():
			energy_after += 1
			value += 6.0
		if energy_after > 0:
			value += 3.0
	var refunded: bool = (
		(special == "energy_if_soar" and player.get_status("soar") > 0)
		or (special == "energy_if_submerged" and player.get_status("submerge") > 0)
		or combat._wolf_refund(card)
	)
	if refunded:
		energy_after += 1
	value += float(draw) * (2.2 if energy_after > 0 else 0.0)
	value += 3.5 * gain + (3.6 if refunded else 0.0)
	value += float(card.get("add_cards", []).size()) * 4.2
	if card.has("discard_bites"):
		# These Bites cannot contribute until a reshuffle.
		var wait_turns: float = 1.0 + combat.draw_pile.size() / 5.0
		value += card.discard_bites * (1.0 + combat.Flow.next_bite_damage(combat)) * clampf(turns_left / wait_turns, 0.0, 1.0)
	if player.get_status("thousand_cuts") > 0:
		value += float(alive.size() * player.get_status("thousand_cuts"))
	if special == "trigger_pack":
		value += 2.3 * player.get_status("pack") * int(card.get("special_val", 1))
	value -= 0.7 * combat._soar_cost(card) * maxf(0.0, turns_left - 1.0)
	if special == "climb_counter" and player.get_status("climb_counter") == 0:
		value += minf(turns_left, 3.0)

	value += mini(int(buffs.get("plating", 0)), 10 - player.get_status("plating")) * minf(2.0, turns_left) * defense_weight
	value += float(buffs.get("momentum", 0)) * (1.5 + energy_after)
	if buffs.has("crystal"):
		var bursts := floori((int(buffs.crystal) + player.get_status("crystal")) / 3.0)
		value += 2.0 * int(buffs.crystal) + bursts * ((player.crystal_damage() + bursts - 1) * alive.size() + player.get_status("crystal_guard") * defense_weight)
	value += int(buffs.get("ants", 0)) * 1.5
	value += 4.0 * int(card.get("next_energy",0))
	if card.has("compress") or card.has("play_exhaust"): value += 9.0
	if card.has("play_top"):
		# Only inspect the actual card when the player can see it.
		if not combat.draw_pile.is_empty() and (run.has_relic("watchful_eye") or combat._guardian_state.has("reveal_top")):
			var top: Dictionary = combat.draw_pile.back()
			if combat.Flow.eligible(top) and combat.Flow.can_pay_ants(combat, top):
				value += maxf(0.0, _card_value(top) + 4.4 * top.cost)
		elif not combat.draw_pile.is_empty() or not combat.discard_pile.is_empty():
			value += 6.0
	if buffs.has("emerald_moon") and not player.get_status("emerald_moon"):
		value += 1.8 * maxf(0, turns_left - 1)
	if buffs.has("contagion") and not player.get_status("contagion"):
		value += 2.0 * turns_left * (alive.size() - 1)
	if buffs.has("shed_guard"): value += 0.45 * buffs.shed_guard * turns_left
	if card.has("shed") or card.has("advance"):
		var count := 1
		if card.has("advance"):
			var pool: Array = combat.hand
			if card.advance == "all": pool = pool + combat.draw_pile + combat.discard_pile + combat._guardian_state.get("reserve", [])
			count = pool.filter(func(c):return c.has("shed")).size()
		var guard: int = player.get_status("shed_guard") + (3 if run.has_relic("opal_husk") else 0)
		value += count * minf(3, turns_left) + minf(threat, guard * count)
	if buffs.has("hunt_guard") and not player.get_status("hunt_guard"):
		value += 3.0 * turns_left
		for enemy in alive:
			if enemy.get_status("vulnerable") > 0: value += 0.5 * _enemy_attack(enemy)
	var scaling := {
		"unstoppable": 3.5 / 3.0, "colony_instinct": 3.5, "prowl": 4.0, "prowl_guard": 0.7, "prowl_draw": 2.5,
		"bite_heal": 1.1, "circling_teeth": 5.0, "hunt_draw": 2.0,
		"fortified": 0.42, "empty_draw": 1.2, "discard_energy": 1.6, "exhaust_block": 0.9, "exhaust_replay": 4.0,
		"deep_roots": 1.6, "bloodlust": 1.6, "blood_pact": 0.8,
		"forage": 1.2, "blood_guard": 0.6, "crystal_guard": 0.45,
		"pack": 2.45, "strength": 1.2, "dexterity": 0.75, "ritual": 1.9,
		"thorns": 1.15, "biteback": 0.75, "tenacity": 1.1, "aerie": 1.8, "soar": 1.25, "metallicize": 1.0,
		"thousand_cuts": 1.75, "noxious": 2.0, "regen": 0.65, "artifact": 0.70,
	}
	for status in buffs:
		value += float(scaling.get(status, 0.0)) * int(buffs[status]) * turns_left
	if buffs.has("feather_guard"):
		var generators := 0
		for remaining_card in combat.hand + combat.draw_pile + combat.discard_pile:
			if remaining_card.id == "wind_feather" or "wind_feather" in remaining_card.get("add_cards", []):
				generators += 1
		value += float(mini(generators, 4) * int(buffs.feather_guard)) * minf(turns_left, 3.0) * 0.6
	if buffs.has("soar") and energy_after > 0:
		value += 1.4 * int(buffs.soar)
	if card.id in theme_cards:
		value += 0.25
	if card.hero == "blessing":
		value += _blessing_value(card, alive, total_hp, threat, turns_left)
	if card.get("exhaust", false):
		var burst := 4.0 * int(combat._guardian_state.get("cuirass", 0))
		value += burst * alive.size() + minf(threat, burst)
	value -= float(card.get("self_debuffs", {}).size()) * (2.7 + 0.15 * threat)
	value += _sequence_bonus(card, target, threat, energy_after, turns_left)
	var health_cost := int(card.get("health_cost", 0))
	if health_cost > 0:
		# Blood Pact heals before enemy attacks, only on the first payment.
		var healing := 0
		if not combat._starter_triggers.has("paid_hp"):
			healing = mini(player.get_status("blood_pact"), run.max_hp - run.hp + health_cost)
		value -= (health_cost - healing) * (2.0 if run.hp - health_cost + healing <= threat else 0.95)
	if run.has_relic("lunar_fang") and card.type == "attack" and combat.attacks_played_this_turn % 2 == 1:
		value += minf(2.0, threat) * defense_weight
	if run.has_relic("storm_plume") and combat.cards_played_this_turn % 3 == 2:
		value += 1.6 * alive.size()
	# Zero-cost plays remain attractive. Expensive plays must beat cheaper combinations.
	return (value - 1.8 * cost) / (1.0 + 0.64 * cost)

# Look one play ahead using only the visible hand. A setup is worth its best
# affordable follow-up, not the sum of mutually exclusive plays.
func _sequence_bonus(card: Dictionary, target, threat: float, remaining: int, turns: float) -> float:
	var player = combat.player_view
	var buffs: Dictionary = card.get("buffs", {})
	var debuffs: Dictionary = card.get("debuffs", {})
	var value := 0.0
	if run.hero_id == "python":
		if card.get("cleanse", false):
			value += 2.0 * player.get_status("poison")
			for effect in ["weak", "frail", "vulnerable"]:
				if player.get_status(effect) > 0:
					value += 4.0
	if run.hero_id == "duo" and combat._is_partner_switch(card):
		if run.has_relic("tandem_bell") and not combat._starter_triggers.has("bell"):
			remaining += 1
			value += 4
	var best := 0.0
	var reduction := int(buffs.get("prowl_discount", 0)) + int(buffs.get("boulder_discount", 0))
	if card.type == "skill": reduction += player.get_status("prowl")
	for follow in combat.hand:
		if is_same(follow, card) or follow.get("unplayable", false): continue
		var price := int(follow.cost)
		var saved := 0
		if follow.type == "attack" and card.type != "attack" and not combat.Flow.is_x(follow):
			price = combat._play_cost(follow)
			saved = mini(reduction, price)
		if price - saved > remaining: continue
		var hits := int(follow.get("hits", 1)) if follow.type == "attack" else 0
		var special: String = follow.get("special", "")
		var extra := hits * int(buffs.get("strength", 0))
		if debuffs.has("vulnerable") and target != null and target.get_status("vulnerable") == 0:
			extra += int(follow.get("damage", 0)) * hits / 2
		match run.hero_id:
			"tiger":
				extra += 7 * saved
				if buffs.has("twin_fangs") and hits > 0:
					extra += int(follow.get("damage", 0)) * (remaining if follow.has("x_damage") else hits)
				if card.type == "attack" and follow.has("combo") and follow.type == "attack":
					# An already primed target gains nothing from another setup.
					var newly_primed := 0
					var candidates: Array = [target] if target != null else combat._living_enemies()
					for foe in candidates:
						if combat._predator_bonus(follow, foe).is_empty():
							newly_primed += 1
							if follow.target != "all_enemies": break
					var boost := int(follow.damage) if follow.combo.get("double", false) else int(follow.combo.get("damage", 0))
					extra += hits * newly_primed * (boost + data.COMBO_HIT_BONUS)
				if special == "double_if_vulnerable" and debuffs.has("vulnerable"):
					extra += 8
			"chimp":
				if card.has("climb") and follow.get("bonus_if") == "climb" and player.get_status("climb") == 0:
					extra += int(follow.bonus_damage)
				if card.has("discard_hand") and follow.has("damage_per_discard"):
					var spare: int = combat.hand.size() - 2 + mini(int(card.get("draw", 0)), mini(11 - combat.hand.size(), combat.draw_pile.size() + combat.discard_pile.size()))
					extra += mini(spare, card.discard_hand) * int(follow.damage_per_discard) * (combat._living_enemies().size() if follow.target == "all_enemies" else 1)
				if buffs.has("thousand_cuts"):
					extra += 2 * follow.get("add_cards", []).size()
			"eagle":
				extra += int(buffs.get("soar", 0)) * (hits * 2 + (4 if special == "soar_burst" else 0))
			"shark":
				if buffs.has("submerge") and player.get_status("submerge") == 0:
					extra += 8 if special == "double_if_submerged" else 0
			"wolf":
				if special == "trigger_pack" or data.PACK_DAMAGE.has(special):
					extra += int(data.PACK_DAMAGE.get(special, 3)) * int(buffs.get("pack", 0)) * int(follow.get("special_val", 1))
				if card.type == "attack" and combat.attacks_played_this_turn == 0:
					if follow.get("bonus_if") == "rapid": extra += int(follow.bonus_damage)
					if special == "energy_after_attack": extra += 4
			"anteater":
				if not combat.Flow.can_pay_ants(combat, follow) and player.get_status("ants") + int(buffs.get("ants", 0)) >= follow.ant_cost:
					extra += int(follow.get("damage", 0)) + mini(int(threat), int(follow.get("block", 0)))
			"duo":
				if follow.has("partner") and card.has("partner") and follow.partner != card.partner:
					extra += hits * int(follow.get("relay_damage", 0)) + mini(int(threat), int(follow.get("relay_block", 0)))
				extra += int(debuffs.get("scent", 0)) * hits * (4 if special == "pursuit" else 2)
			"armadillo":
				extra += int(buffs.get("momentum", 0)) * hits
			"python":
				if special == "squeeze": extra += int(card.get("constrict", 0))
				if debuffs.has("poison"):
					if special == "multiply_poison": extra += int(debuffs.poison)
					if follow.get("bonus_if") == "poison": extra += int(follow.bonus_damage)
		best = maxf(best, extra)
	return value + .72 * best
