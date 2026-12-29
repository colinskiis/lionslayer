extends Node

const BlessingCards = preload("res://scripts/core/BlessingCards.gd")

signal state_changed
signal relic_added(relic_id: String)
signal relic_triggered(relic_id: String)
signal potion_changed
signal card_upgraded(before: Dictionary, after: Dictionary)

# Keep the original save IDs. Retired Hunter saves continue on Explorer.
const LEVEL_SAVE_IDS := [0, 2, 3]
const LEVELS := ["Explorer", "Slayer", "Legend"]
const ENERGY_RELICS := ["bloodmoon_idol", "obsidian_crown", "cursed_fang", "shackled_mane"]
const PARTY_RELICS := ["second_sunrise", "hushbell"]
# Co-op refreshes this list at each map checkpoint and before private offers.
var blocked_party_relics: Array = []
const SAVE_VERSION := 3
var difficulty := 0

# Percent increases by act. Apply to private copies so enemies never accumulate bonuses.
const BOSS_HP := [[0,5,25,32,24], [5,10,30,42,48], [10,20,50,70,80]]
const BOSS_ATTACK := [[0,5,22,26,20], [5,10,30,36,40], [10,20,45,57,60]]
const FIELD_BONUS := [[0,2,17,23,14], [0,5,17,23,28], [5,10,24,30,36]]

# Rotate formations independently for each act and room type, including ambushes.
func next_encounter(kind: String) -> Array:
	var key := "act%d_%s" % [act_index + 1, "normal" if kind == "combat" else kind]
	var pool: Array = GameData.ENCOUNTERS[key]
	if kind == "boss":
		return pool
	var recent: Array = encounter_history.get(key, [])
	var choices := pool.filter(func(group): return not recent.has(group))
	if choices.is_empty():
		var last = recent.back()
		recent = []
		choices = pool.filter(func(group): return group != last or pool.size() == 1)
	var chosen: Array = choices[rng.randi() % choices.size()]
	recent.append(chosen.duplicate())
	encounter_history[key] = recent
	return chosen

func encounter_data(id: String) -> Dictionary:
	var original: Dictionary = GameData.ENEMIES[id]
	var boss := bool(original.get("is_boss", false))
	var field: int = FIELD_BONUS[difficulty][act_index]
	var health: int = BOSS_HP[difficulty][act_index] if boss else field
	var attack: int = BOSS_ATTACK[difficulty][act_index] if boss else field
	if health == 0 and attack == 0:
		return original
	var enemy := original.duplicate(true)
	for key in ["hp_min", "hp_max"]:
		enemy[key] = roundi(enemy[key] * (1.0 + health / 100.0))
	if enemy.has("second_phase"):
		enemy.second_phase.hp = roundi(enemy.second_phase.hp * (1.0 + health / 100.0))
	for move in enemy.moves + enemy.get("second_phase", {}).get("moves", []):
		if move.has("damage"):
			move.damage = roundi(move.damage * (1.0 + attack / 100.0))
	return enemy

var active: bool = false
var hero_id: String = "tiger"
var hp: int = 80
var max_hp: int = 80
var gold: int = 99
var base_energy: int = 3
var max_potions: int = 3
var cub_hp: int = 0
var cub_max_hp: int = 0
var cub_den_seen := false
var encounter_history := {}
var slash_training: Array[String] = []
var event_history: Array[String] = []
var mystery_chests: Array[bool] = []

var deck: Array = []       # Array of card Dictionaries
var relics: Array = []     # Array of relic_id Strings
var potions: Array = []    # Array of potion_id Strings (length <= max_potions)

var act_index: int = 0     # zero-based act
var floor_num: int = 0
var card_remove_cost: int = 75
var relic_counters: Dictionary = {} # relic_id -> int

# Run stats for End-of-Run Summary
var stats_enemies_slain: int = 0
var stats_bosses_slain: int = 0
var stats_damage_dealt: int = 0
var stats_cards_played: int = 0
var report := {}
var started_ms := 0

var stats_turns_taken: int = 0

# Branching map for current act:
# map_rows: Array[Array[Dictionary]] -> each node: {id, row, col, type, next: Array[String], visited: bool, x_norm: float}
var map_rows: Array = []
var map_marks: Array[PackedVector2Array] = []
var current_node_id: String = ""
var visited_node_ids: Array = []
var rng := RandomNumberGenerator.new()

func reset_report() -> void:
	report = {"seed": str(rng.seed), "elapsed": 0, "blocked": 0, "best": 0, "plays": {}, "bosses": [], "cause": ""}
	started_ms = Time.get_ticks_msec()

func elapsed_ms() -> int:
	return int(report.elapsed) + Time.get_ticks_msec() - started_ms

func start_new_run(selected_hero: String, level: int = 0) -> void:
	difficulty = clampi(level, 0, LEVELS.size() - 1)
	rng.randomize()
	reset_report()
	active = true
	hero_id = selected_hero
	var h: Dictionary = GameData.HEROES[hero_id]
	max_hp = int(h["max_hp"])
	hp = max_hp
	gold = int(h["gold"])
	base_energy = int(h["energy"])
	act_index = 0
	floor_num = 1
	card_remove_cost = 75
	cub_hp = 0
	slash_training.clear()
	cub_max_hp = 0
	cub_den_seen = false
	encounter_history.clear()
	event_history.clear()
	mystery_chests.clear()
	relic_counters.clear()
	stats_enemies_slain = 0
	stats_bosses_slain = 0
	stats_damage_dealt = 0
	stats_cards_played = 0
	stats_turns_taken = 0
	deck.clear()
	relics.clear()
	blocked_party_relics.clear()
	potions.clear()
	visited_node_ids.clear()
	current_node_id = ""

	for cid in h["starter_deck"]:
		deck.append(GameData.make_card_instance(cid, false))
		Compendium.mark_card(cid)
	add_relic(h["starter_relic"])
	# Give 1 starter potion so player can immediately enjoy potions!
	var starter_pot: String = {
		"tiger": "fire_potion", "chimp": "poison_potion", "shark": "bleed_potion",
		"wolf": "strength_potion", "anteater": "healing_brew", "duo": "block_potion",
	}.get(hero_id, "swift_potion")
	add_potion(starter_pot)
	generate_act_map()
	state_changed.emit()

func trigger_relic(relic_id: String) -> void:
	if has_relic(relic_id):
		relic_triggered.emit(relic_id)

func set_relic_counter(relic_id: String, val: int) -> void:
	relic_counters[relic_id] = val
	state_changed.emit()

func has_relic(relic_id: String) -> bool:
	return relics.has(relic_id)

func add_relic(relic_id: String) -> void:
	if relic_id in blocked_party_relics: return
	if self == RunState: Compendium.mark_relic(relic_id)
	if relics.has(relic_id):
		return
	relics.append(relic_id)
	var relic: Dictionary = GameData.RELICS[relic_id]
	if relic.has("grants_card"):
		add_card_to_deck(GameData.make_card_instance(relic.grants_card))
	if relic_id == "herbal_pouch":
		gain_max_hp(12)
	elif relic_id == "sacred_bark_idol":
		gain_max_hp(18)
	elif relic_id in ENERGY_RELICS and not energy_capped():
		base_energy += 1
	relic_added.emit(relic_id)
	state_changed.emit()

func add_potion(potion_id: String) -> bool:
	Compendium.mark_potion(potion_id)
	if potions.size() >= max_potions:
		return false
	potions.append(potion_id)
	potion_changed.emit()
	state_changed.emit()
	return true

func remove_potion_at(idx: int) -> void:
	if idx >= 0 and idx < potions.size():
		potions.remove_at(idx)
		potion_changed.emit()
		state_changed.emit()

func recruit_cub(health: int) -> bool:
	if cub_max_hp > 0 or health <= 0:
		return false
	cub_max_hp = health
	cub_hp = health
	state_changed.emit()
	return true

func slash_active() -> bool:
	return cub_hp > 0

func slash_recovery() -> int:
	return 1 + int("slash_spring" in slash_training) + int(has_relic("slash_paw"))

func train_slash(lesson: String) -> bool:
	if not slash_active() or lesson not in GameData.SLASH_LESSONS or lesson in slash_training:
		return false
	slash_training.append(lesson)
	if lesson == "slash_roar_lesson":
		cub_max_hp += 12
		cub_hp += 12
	state_changed.emit()
	return true

func cub_revival_hp() -> int:
	return ceili(cub_max_hp * 0.5)

func revive_cub() -> bool:
	if cub_max_hp <= 0 or cub_hp > 0:
		return false
	cub_hp = cub_revival_hp()
	state_changed.emit()
	return true

func gain_max_hp(amount: int) -> int:
	if amount <= 0:
		return 0
	max_hp += amount
	if hp <= 0:
		state_changed.emit()
		return 0
	return heal(amount)

func heal(amount: int) -> int:
	var before := hp
	hp = mini(max_hp, hp + maxi(0, amount))
	state_changed.emit()
	return hp - before

func take_damage(amount: int) -> void:
	hp = maxi(0, hp - maxi(0, amount))
	state_changed.emit()

func add_gold(amount: int) -> int:
	if amount > 0 and has_relic("shackled_mane"):
		return 0
	var before := gold
	gold = maxi(0, gold + amount)
	state_changed.emit()
	return gold - before

func spend_gold(amount: int) -> bool:
	if gold < amount:
		return false
	gold -= amount
	state_changed.emit()
	return true

func living_deck_gain() -> int:
	return GameData.RELICS.living_deck.card_hp if has_relic("living_deck") else 0

func add_card_to_deck(card: Dictionary) -> void:
	Compendium.mark_card(str(card.get("id", "")))
	deck.append(card.duplicate(true))
	var gain := living_deck_gain()
	if gain > 0:
		gain_max_hp(gain)
		trigger_relic("living_deck")
	else:
		state_changed.emit()

func remove_card_from_deck(index: int) -> void:
	if index >= 0 and index < deck.size():
		deck.remove_at(index)
		state_changed.emit()

func replace_card_in_deck(index: int, card: Dictionary) -> void:
	if index < 0 or index >= deck.size():
		return
	deck[index] = card.duplicate(true)
	Compendium.mark_card(str(card.get("id", "")))
	state_changed.emit()

func upgrade_card_in_deck(index: int) -> bool:
	if index < 0 or index >= deck.size():
		return false
	var c: Dictionary = deck[index]
	if c.get("upgraded", false) or not c.has("upgrade"):
		return false
	var before := c.duplicate(true)
	GameData.upgrade_card_instance(c)
	card_upgraded.emit(before, c.duplicate(true))
	state_changed.emit()
	return true

func slash_relic_offer(source: String) -> String:
	var pool := GameData.SLASH_RELICS.filter(func(id): return can_offer_relic(id, source))
	return "" if pool.is_empty() else pool[rng.randi_range(0, pool.size() - 1)]

# One hidden chest per five mystery visits. Only the host draws in co-op.
func peek_mystery_is_chest() -> bool:
	if mystery_chests.is_empty():
		mystery_chests.assign([false, false, false, false, false])
		mystery_chests[rng.randi_range(0, 4)] = true
	return mystery_chests.back()

# Only new visits roll. Keep the chest bag intact for Hidden Path and old saves.
func next_mystery_kind(allies: Array = []) -> String:
	peek_mystery_is_chest()
	if mystery_chests.pop_back(): return "treasure"
	# Keep three of four former fight rolls on seeded maps. 3/16 of non-chests is 15% overall.
	if rng.randi_range(1, 16) not in [1, 5, 9]: return "event"
	if has_relic("hushbell"):
		trigger_relic("hushbell")
		return "event"
	for ally in allies:
		if ally.run_state.has_relic("hushbell"):
			ally.run_state.trigger_relic("hushbell")
			return "event"
	return "combat"

func can_offer_relic(id: String, source: String = "", giver: String = "") -> bool:
	if id in blocked_party_relics: return false
	var relic: Dictionary = GameData.RELICS[id]
	if relic.rarity == "guardian":
		return source == "blessing" and relic.guardian == act_index and relic.giver == giver and not has_relic(id)
	if id in GameData.SLASH_RELICS:
		return source in ["shop", "treasure"] and slash_active() and not has_relic(id)
	return not has_relic(id) and relic.get("hero", hero_id) == hero_id

func get_random_unowned_relic(rarity_pool: Array = ["common", "uncommon", "rare"]) -> String:
	var candidates: Array = []
	for rid in GameData.RELICS.keys():
		if not can_offer_relic(rid):
			continue
		var r: Dictionary = GameData.RELICS[rid]
		if r["rarity"] in rarity_pool:
			candidates.append(rid)
	if candidates.is_empty():
		return "hunters_compass"
	return candidates[rng.randi() % candidates.size()]

func energy_capped() -> bool:
	return difficulty > 0 and base_energy >= 4

func loot_relics(treasure: bool) -> Array:
	var pool := GameData.RELICS.keys().filter(func(id):
		return can_offer_relic(id) and GameData.RELICS[id].rarity in ["common", "uncommon", "rare"]
	)
	var result := []
	if treasure and slash_active() and rng.randi_range(1, 3) == 1:
		var special := slash_relic_offer("treasure")
		if special != "":
			result.append(special)
	var count := 3 if treasure else 1
	while result.size() < count and not pool.is_empty():
		result.append(pool.pop_at(rng.randi_range(0, pool.size() - 1)))
	return result

func get_random_potion() -> String:
	var keys := GameData.POTIONS.keys()
	return keys[rng.randi() % keys.size()]

func get_reward_cards(count: int = 3, boss_rare: bool = false) -> Array:
	var pool: Array = []
	if boss_rare:
		pool = GameData.get_reward_card_pool(hero_id, "rare")
	else:
		var common_pool := GameData.get_reward_card_pool(hero_id, "common")
		var uncommon_pool := GameData.get_reward_card_pool(hero_id, "uncommon")
		var rare_pool := GameData.get_reward_card_pool(hero_id, "rare")
		var result: Array = []
		var picked_ids: Array = []
		for _i in range(count):
			var roll := rng.randf()
			var src_pool := common_pool
			if roll > 0.85 and not rare_pool.is_empty():
				src_pool = rare_pool
			elif roll > 0.50 and not uncommon_pool.is_empty():
				src_pool = uncommon_pool
			var tries := 0
			while tries < 20:
				tries += 1
				var cid: String = src_pool[rng.randi() % src_pool.size()]
				if not picked_ids.has(cid):
					picked_ids.append(cid)
					var upg: bool = (act_index >= 1 and rng.randf() < (0.15 * act_index))
					result.append(GameData.make_card_instance(cid, upg))
					break
		_ensure_attack_choice(result)
		return result
	pool.shuffle()
	var out: Array = []
	for i in range(mini(count, pool.size())):
		out.append(GameData.make_card_instance(pool[i], false))
	_ensure_attack_choice(out)
	return out

func _is_direct_attack(card: Dictionary) -> bool:
	return card.type == "attack" and card.get("damage", 0) > 0 and not card.has("heal")

func _ensure_attack_choice(offer: Array) -> void:
	if hero_id != "anteater" or offer.size() < 2 or offer.any(_is_direct_attack):
		return
	# Preserve the rolled rarity and upgrade. No qualifying ID is already in the offer.
	var slot := rng.randi_range(0, offer.size() - 1)
	var old: Dictionary = offer[slot]
	var attacks := GameData.get_reward_card_pool(hero_id, old.rarity).filter(
		func(id): return _is_direct_attack(GameData.CARDS[id]))
	if not attacks.is_empty():
		offer[slot] = GameData.make_card_instance(attacks[rng.randi_range(0, attacks.size() - 1)], old.upgraded)

func get_current_act() -> Dictionary:
	return GameData.ACTS[clampi(act_index, 0, GameData.ACTS.size() - 1)]

# Zero HP persists through co-op rewards and blessings, including saved games.
func awaiting_revival() -> bool:
	return hp == 0 and not coop_slot.is_empty()

func revive_fallen_hero() -> void:
	if awaiting_revival():
		hp = 1
		report.cause = ""
		state_changed.emit()

func advance_to_next_act() -> bool:
	if act_index >= GameData.ACTS.size() - 1:
		return false # Victory!
	act_index += 1
	relic_counters.erase("golden_seed")
	relic_counters.erase("path_used")
	if not awaiting_revival():
		hp = max_hp
	current_node_id = ""
	visited_node_ids.clear()
	generate_act_map()
	state_changed.emit()
	return true

# ==================== PROCEDURAL BRANCHING MAP ====================
func generate_act_map() -> void:
	map_marks.clear()
	map_rows.clear()
	var num_rows := 13 # 0..11 regular rows, 12 = Boss
	for r in range(num_rows):
		var row_nodes: Array = []
		var cols: int = 1 if r == num_rows - 1 else rng.randi_range(3, 4)
		if r == 0:
			cols = 3
		for c in range(cols):
			var ntype := _pick_node_type(r, num_rows)
			var x_norm := 0.5 if cols == 1 else (0.16 + 0.68 * float(c) / float(cols - 1)) + rng.randf_range(-0.03, 0.03)
			row_nodes.append({
				"id": "r%d_c%d" % [r, c],
				"row": r,
				"col": c,
				"type": ntype,
				"x_norm": clampf(x_norm, 0.12, 0.88),
				"next": [],
				"visited": false,
			})
		map_rows.append(row_nodes)

	# Connect rows cleanly so every node has >=1 outgoing and >=1 incoming path
	for r in range(num_rows - 1):
		var cur_row: Array = map_rows[r]
		var nxt_row: Array = map_rows[r + 1]
		var incoming_count: Array = []
		incoming_count.resize(nxt_row.size())
		incoming_count.fill(0)

		for i in range(cur_row.size()):
			var mapped: int = clampi(int(round(float(i) * float(nxt_row.size() - 1) / float(maxi(1, cur_row.size() - 1)))), 0, nxt_row.size() - 1)
			cur_row[i]["next"].append(nxt_row[mapped]["id"])
			incoming_count[mapped] += 1
			# Optional branch to neighbor
			if nxt_row.size() > 1 and rng.randf() < 0.48:
				var alt: int = clampi(mapped + (1 if rng.randf() < 0.5 else -1), 0, nxt_row.size() - 1)
				var alt_id: String = nxt_row[alt]["id"]
				if not cur_row[i]["next"].has(alt_id):
					cur_row[i]["next"].append(alt_id)
					incoming_count[alt] += 1

		# Ensure no orphan nodes in next row
		for j in range(nxt_row.size()):
			if incoming_count[j] == 0:
				var src_i: int = clampi(int(round(float(j) * float(cur_row.size() - 1) / float(maxi(1, nxt_row.size() - 1)))), 0, cur_row.size() - 1)
				cur_row[src_i]["next"].append(nxt_row[j]["id"])

	_enforce_route_limits()

func _enforce_route_limits() -> void:
	# A merged path must be legal for every incoming route. Track the longest
	# campfire streak ending at each parent, including the guaranteed final rest.
	var rests := {}
	for r in range(1, map_rows.size()):
		for node in map_rows[r]:
			var previous := 0
			var repeated := false
			for parent in map_rows[r - 1]:
				if node.id not in parent.next:
					continue
				previous = maxi(previous, rests.get(parent.id, 0))
				if node.type == parent.type and node.type in ["elite", "shop"]:
					repeated = true
			var limit := 1 if r == map_rows.size() - 3 else 2
			if not node.visited and (repeated or (node.type == "rest" and previous >= limit)):
				node.type = "event"
			rests[node.id] = previous + 1 if node.type == "rest" else 0

func _pick_node_type(row: int, num_rows: int) -> String:
	if row == 0:
		return "combat"
	if row == num_rows - 1:
		return "boss"
	if row == num_rows - 2:
		return "rest"
	if row == 6:
		return "treasure"
	var roll := rng.randf()
	if row >= 3 and roll < 0.09:
		return "elite"
	# Convert fourteen percentage points of ordinary fights without moving shops or camps.
	elif roll < 0.41 or roll >= 0.86:
		return "event"
	elif roll < 0.53:
		return "shop"
	elif row >= 2 and roll < 0.60:
		return "rest"
	return "combat"

func get_node_by_id(nid: String) -> Dictionary:
	for row in map_rows:
		for n in row:
			if n["id"] == nid:
				return n
	return {}

func knows_path() -> bool:
	return has_relic("hidden_path") or relic_counters.has("party_path")

func can_cross() -> bool:
	return knows_path() and not relic_counters.has("path_used")

func get_available_next_node_ids() -> Array:
	if current_node_id == "":
		var first_ids: Array = []
		if not map_rows.is_empty():
			for n in map_rows[0]:
				first_ids.append(n["id"])
		return first_ids
	var cur := get_node_by_id(current_node_id)
	if can_cross() and not cur.is_empty() and cur.row+1 < map_rows.size():
		return map_rows[cur.row+1].map(func(room): return room.id)
	return cur.get("next", [])

func visit_node(nid: String) -> Dictionary:
	var node := get_node_by_id(nid)
	if node.is_empty():
		return {}
	if can_cross() and current_node_id != "" and nid not in get_node_by_id(current_node_id).get("next",[]):
		relic_counters.path_used = 1
	node["visited"] = true
	current_node_id = nid
	visited_node_ids.append(nid)
	floor_num += 1
	state_changed.emit()
	return node

var coop_slot := ""

func _run_save_path(profile_idx: int = -1) -> String:
	var idx := Compendium.active_profile_idx if profile_idx < 0 else profile_idx
	return "user://" + coop_slot + "run_profile_%d.json" % clampi(idx, 0, Compendium.PROFILE_COUNT - 1)

func has_saved_run(profile_idx: int = -1) -> bool:
	return FileAccess.file_exists(_run_save_path(profile_idx))

func get_saved_run_info(profile_idx: int = -1) -> Dictionary:
	var path := _run_save_path(profile_idx)
	if not FileAccess.file_exists(path):
		return {}
	var f := FileAccess.open(path, FileAccess.READ)
	if not f:
		return {}
	var parsed = JSON.parse_string(f.get_as_text())
	f.close()
	if typeof(parsed) != TYPE_DICTIONARY:
		return {}
	return {
		"party_size": int(parsed.resume.get("party_size", 2)) if parsed.get("resume") is Dictionary else 2,
		"checkpoint": parsed.resume.get("checkpoint", "") if parsed.get("resume") is Dictionary else "",
		"hero_id": str(parsed.get("hero_id", "tiger")),
		"difficulty": maxi(0, LEVEL_SAVE_IDS.find(int(parsed.get("difficulty", 0)))),
		"act_index": int(parsed.get("act_index", 0)),
		"floor_num": int(parsed.get("floor_num", 1)),
		"hp": int(parsed.get("hp", 80)),
		"max_hp": int(parsed.get("max_hp", 80)),
	}

func save_run(resume_info: Dictionary, profile_idx: int = -1) -> bool:
	return active and write_snapshot(snapshot(resume_info), profile_idx)

func snapshot(resume_info: Dictionary) -> Dictionary:
	var marks := []
	for stroke in map_marks:
		var coords := []
		for point in stroke:
			coords.append(point.x)
			coords.append(point.y)
		marks.append(coords)
	var saved_deck: Array = []
	for c in deck:
		saved_deck.append(BlessingCards.pack(c))
	var payload := {
		"save_version": SAVE_VERSION,
		"hero_id": hero_id,
		"difficulty": LEVEL_SAVE_IDS[difficulty],
		"hp": hp,
		"max_hp": max_hp,
		"gold": gold,
		"base_energy": base_energy,
		"max_potions": max_potions,
		"cub_hp": cub_hp,
		"cub_max_hp": cub_max_hp,
		"cub_den_seen": cub_den_seen,
		"encounter_history": encounter_history,
		"slash_training": slash_training,
		"event_history": event_history,
		"mystery_chests": mystery_chests.duplicate(),
		"act_index": act_index,
		"floor_num": floor_num,
		"card_remove_cost": card_remove_cost,
		"relic_counters": relic_counters,
		"stats_enemies_slain": stats_enemies_slain,
		"stats_bosses_slain": stats_bosses_slain,
		"stats_damage_dealt": stats_damage_dealt,
		"stats_cards_played": stats_cards_played,
		"stats_turns_taken": stats_turns_taken,
		"report": report.merged({"elapsed": elapsed_ms()}, true),
		"deck": saved_deck,
		"relics": relics,
		"potions": potions,
		"map_rows": map_rows,
		"map_marks": marks,
		"current_node_id": current_node_id,
		"visited_node_ids": visited_node_ids,
		"resume": resume_info,
	}
	return payload.duplicate(true)

func write_snapshot(payload: Dictionary, profile_idx := -1) -> bool:
	# Preserve the previous checkpoint if the new save cannot be written.
	var path := _run_save_path(profile_idx)
	var pending := path + ".tmp"
	var f := FileAccess.open(pending, FileAccess.WRITE)
	if not f: return false
	var written := f.store_string(JSON.stringify(payload, "\t"))
	f.flush()
	var ok := written and f.get_error() == OK
	f.close()
	if ok and DirAccess.rename_absolute(pending, path) == OK:
		return true
	DirAccess.remove_absolute(pending)
	return false

func load_saved_run(profile_idx: int = -1) -> Dictionary:
	var path := _run_save_path(profile_idx)
	if not FileAccess.file_exists(path):
		return {}
	var f := FileAccess.open(path, FileAccess.READ)
	if not f:
		return {}
	var parsed = JSON.parse_string(f.get_as_text())
	f.close()
	if typeof(parsed) != TYPE_DICTIONARY:
		return {}
	var hid := str(parsed.get("hero_id", "tiger"))
	if not GameData.HEROES.has(hid):
		return {}
	rng.randomize()
	reset_report()
	report.seed = "Unknown"
	report.merge(parsed.get("report", {}), true)
	active = true
	hero_id = hid
	difficulty = maxi(0, LEVEL_SAVE_IDS.find(int(parsed.get("difficulty", 0))))
	hp = int(parsed.get("hp", 80))
	max_hp = int(parsed.get("max_hp", 80))
	gold = int(parsed.get("gold", 99))
	base_energy = int(parsed.get("base_energy", 3))
	# Only the three-turn Tusk build excluded its bonus from saved base Energy.
	if int(parsed.get("save_version", 1)) == 2 and "cursed_fang" in parsed.get("relics", []):
		base_energy += 1
	if energy_capped():
		base_energy = 4
	max_potions = int(parsed.get("max_potions", 3))
	cub_hp = int(parsed.get("cub_hp", 0))
	slash_training.assign(parsed.get("slash_training", []))
	cub_max_hp = int(parsed.get("cub_max_hp", 0))
	cub_den_seen = bool(parsed.get("cub_den_seen", cub_max_hp > 0))
	event_history.clear()
	mystery_chests.assign(parsed.get("mystery_chests", []))
	encounter_history = parsed.get("encounter_history", {})
	for id in parsed.get("event_history", []):
		event_history.append(str(id))
	act_index = clampi(int(parsed.get("act_index", 0)), 0, GameData.ACTS.size() - 1)
	floor_num = int(parsed.get("floor_num", 1))
	card_remove_cost = int(parsed.get("card_remove_cost", 75))
	relic_counters = {}
	var rc = parsed.get("relic_counters", {})
	if typeof(rc) == TYPE_DICTIONARY:
		for k in rc.keys():
			relic_counters[str(k)] = int(rc[k])
	stats_enemies_slain = int(parsed.get("stats_enemies_slain", 0))
	stats_bosses_slain = int(parsed.get("stats_bosses_slain", 0))
	stats_damage_dealt = int(parsed.get("stats_damage_dealt", 0))
	stats_cards_played = int(parsed.get("stats_cards_played", 0))
	stats_turns_taken = int(parsed.get("stats_turns_taken", 0))

	deck.clear()
	for entry in parsed.get("deck", []):
		if typeof(entry) == TYPE_DICTIONARY:
			var cid := str(entry.get("id", ""))
			if GameData.CARDS.has(cid):
				deck.append(BlessingCards.restore(entry))

	relics.clear()
	for rid in parsed.get("relics", []):
		if GameData.RELICS.has(str(rid)):
			relics.append(str(rid))

	potions.clear()
	for pid in parsed.get("potions", []):
		if GameData.POTIONS.has(str(pid)):
			potions.append(str(pid))

	map_marks.clear()
	for coords in parsed.get("map_marks", []):
		if coords is Array and coords.size() % 2 == 0:
			var stroke := PackedVector2Array()
			for i in range(0, coords.size(), 2):
				stroke.append(Vector2(coords[i], coords[i+1]))
			map_marks.append(stroke)
	map_rows = []
	for row in parsed.get("map_rows", []):
		var clean_row: Array = []
		if typeof(row) == TYPE_ARRAY:
			for n in row:
				if typeof(n) == TYPE_DICTIONARY:
					var next_arr: Array[String] = []
					for nx in n.get("next", []):
						next_arr.append(str(nx))
					clean_row.append({
						"id": str(n.get("id", "")),
						"row": int(n.get("row", 0)),
						"col": int(n.get("col", 0)),
						"type": str(n.get("type", "combat")),
						"next": next_arr,
						"visited": bool(n.get("visited", false)),
						"x_norm": float(n.get("x_norm", 0.5)),
					})
		map_rows.append(clean_row)
	if map_rows.is_empty():
		generate_act_map()
	else:
		_enforce_route_limits()

	current_node_id = str(parsed.get("current_node_id", ""))
	visited_node_ids.clear()
	for vid in parsed.get("visited_node_ids", []):
		visited_node_ids.append(str(vid))

	state_changed.emit()
	potion_changed.emit()
	var res = parsed.get("resume", {"screen": "map"})
	return res if typeof(res) == TYPE_DICTIONARY else {"screen": "map"}

func delete_saved_run(profile_idx: int = -1) -> void:
	var path := _run_save_path(profile_idx)
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))

func deck_hp_preview(_card: Dictionary, direction: int) -> String:
	var gain := living_deck_gain()
	if gain == 0 or direction <= 0:
		return ""
	return "Living Deck   +%d Max HP" % gain
