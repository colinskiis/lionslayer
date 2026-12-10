extends Node

signal state_changed
signal relic_added(relic_id: String)
signal relic_triggered(relic_id: String)
signal potion_changed

var active: bool = false
var hero_id: String = "tiger"
var hp: int = 80
var max_hp: int = 80
var gold: int = 99
var base_energy: int = 3
var max_potions: int = 3
var cub_hp: int = 0
var cub_max_hp: int = 0

var deck: Array = []       # Array of card Dictionaries
var relics: Array = []     # Array of relic_id Strings
var potions: Array = []    # Array of potion_id Strings (length <= max_potions)

var act_index: int = 0     # 0, 1, 2
var floor_num: int = 0
var card_remove_cost: int = 75
var relic_counters: Dictionary = {} # relic_id -> int

# Run stats for End-of-Run Summary
var stats_enemies_slain: int = 0
var stats_bosses_slain: int = 0
var stats_damage_dealt: int = 0
var stats_cards_played: int = 0
var stats_turns_taken: int = 0

# Branching map for current act:
# map_rows: Array[Array[Dictionary]] -> each node: {id, row, col, type, next: Array[String], visited: bool, x_norm: float}
var map_rows: Array = []
var current_node_id: String = ""
var visited_node_ids: Array = []
var rng := RandomNumberGenerator.new()

func start_new_run(selected_hero: String) -> void:
	rng.randomize()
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
	cub_max_hp = 0
	relic_counters.clear()
	stats_enemies_slain = 0
	stats_bosses_slain = 0
	stats_damage_dealt = 0
	stats_cards_played = 0
	stats_turns_taken = 0
	deck.clear()
	relics.clear()
	potions.clear()
	visited_node_ids.clear()
	current_node_id = ""

	for cid in h["starter_deck"]:
		deck.append(GameData.make_card_instance(cid, false))
		Compendium.mark_card(cid)
	add_relic(h["starter_relic"])
	# Give 1 starter potion so player can immediately enjoy potions!
	var starter_pot := "fire_potion" if hero_id == "tiger" else ("poison_potion" if hero_id == "chimp" else ("bleed_potion" if hero_id == "shark" else ("strength_potion" if hero_id == "wolf" else "swift_potion")))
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
	Compendium.mark_relic(relic_id)
	if relics.has(relic_id):
		return
	relics.append(relic_id)
	if relic_id == "herbal_pouch":
		max_hp += 12
		hp = mini(max_hp, hp + 12)
	elif relic_id == "sacred_bark_idol":
		max_hp += 18
		hp = mini(max_hp, hp + 18)
	elif relic_id in ["bloodmoon_idol", "obsidian_crown", "cursed_fang", "shackled_mane"]:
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

func revive_cub() -> bool:
	if cub_max_hp <= 0 or cub_hp > 0:
		return false
	cub_hp = cub_max_hp
	state_changed.emit()
	return true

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

func add_card_to_deck(card: Dictionary) -> void:
	Compendium.mark_card(str(card.get("id", "")))
	deck.append(card.duplicate(true))
	state_changed.emit()

func remove_card_from_deck(index: int) -> void:
	if index >= 0 and index < deck.size():
		deck.remove_at(index)
		state_changed.emit()

func upgrade_card_in_deck(index: int) -> bool:
	if index < 0 or index >= deck.size():
		return false
	var c: Dictionary = deck[index]
	if c.get("upgraded", false) or not c.has("upgrade"):
		return false
	GameData.upgrade_card_instance(c)
	state_changed.emit()
	return true

func get_random_unowned_relic(rarity_pool: Array = ["common", "uncommon", "rare"]) -> String:
	var candidates: Array = []
	for rid in GameData.RELICS.keys():
		if relics.has(rid):
			continue
		var r: Dictionary = GameData.RELICS[rid]
		if r["rarity"] in rarity_pool:
			candidates.append(rid)
	if candidates.is_empty():
		return "hunters_compass"
	return candidates[rng.randi() % candidates.size()]

func get_random_boss_relics(count: int = 3) -> Array:
	var candidates: Array = []
	for rid in GameData.RELICS.keys():
		if relics.has(rid):
			continue
		if GameData.RELICS[rid]["rarity"] == "boss":
			candidates.append(rid)
	candidates.shuffle()
	var result: Array = []
	for i in range(mini(count, candidates.size())):
		result.append(candidates[i])
	while result.size() < count:
		var fallback := get_random_unowned_relic(["rare", "uncommon"])
		if not result.has(fallback):
			result.append(fallback)
		else:
			break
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
		return result
	pool.shuffle()
	var out: Array = []
	for i in range(mini(count, pool.size())):
		out.append(GameData.make_card_instance(pool[i], false))
	return out

func get_current_act() -> Dictionary:
	return GameData.ACTS[clampi(act_index, 0, GameData.ACTS.size() - 1)]

func advance_to_next_act() -> bool:
	if act_index >= GameData.ACTS.size() - 1:
		return false # Victory!
	act_index += 1
	hp = max_hp # Full HP restore at the start of every act!
	current_node_id = ""
	visited_node_ids.clear()
	generate_act_map()
	state_changed.emit()
	return true

# ==================== PROCEDURAL BRANCHING MAP ====================
func generate_act_map() -> void:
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
	if row >= 3 and roll < 0.16:
		return "elite"
	elif roll < 0.34:
		return "event"
	elif roll < 0.46:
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

func get_available_next_node_ids() -> Array:
	if current_node_id == "":
		var first_ids: Array = []
		if not map_rows.is_empty():
			for n in map_rows[0]:
				first_ids.append(n["id"])
		return first_ids
	var cur := get_node_by_id(current_node_id)
	return cur.get("next", [])

func visit_node(nid: String) -> Dictionary:
	var node := get_node_by_id(nid)
	if node.is_empty():
		return {}
	node["visited"] = true
	current_node_id = nid
	visited_node_ids.append(nid)
	floor_num += 1
	state_changed.emit()
	return node

func _run_save_path(profile_idx: int = -1) -> String:
	var idx := Compendium.active_profile_idx if profile_idx < 0 else profile_idx
	return "user://run_profile_%d.json" % clampi(idx, 0, Compendium.PROFILE_COUNT - 1)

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
		"hero_id": str(parsed.get("hero_id", "tiger")),
		"act_index": int(parsed.get("act_index", 0)),
		"floor_num": int(parsed.get("floor_num", 1)),
		"hp": int(parsed.get("hp", 80)),
		"max_hp": int(parsed.get("max_hp", 80)),
	}

func save_run(resume_info: Dictionary, profile_idx: int = -1) -> void:
	if not active:
		return
	var saved_deck: Array = []
	for c in deck:
		saved_deck.append({"id": str(c.get("id", "")), "upgraded": bool(c.get("upgraded", false))})
	var payload := {
		"hero_id": hero_id,
		"hp": hp,
		"max_hp": max_hp,
		"gold": gold,
		"base_energy": base_energy,
		"max_potions": max_potions,
		"cub_hp": cub_hp,
		"cub_max_hp": cub_max_hp,
		"act_index": act_index,
		"floor_num": floor_num,
		"card_remove_cost": card_remove_cost,
		"relic_counters": relic_counters,
		"stats_enemies_slain": stats_enemies_slain,
		"stats_bosses_slain": stats_bosses_slain,
		"stats_damage_dealt": stats_damage_dealt,
		"stats_cards_played": stats_cards_played,
		"stats_turns_taken": stats_turns_taken,
		"deck": saved_deck,
		"relics": relics,
		"potions": potions,
		"map_rows": map_rows,
		"current_node_id": current_node_id,
		"visited_node_ids": visited_node_ids,
		"resume": resume_info,
	}
	var f := FileAccess.open(_run_save_path(profile_idx), FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(payload, "\t"))
		f.close()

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
	active = true
	hero_id = hid
	hp = int(parsed.get("hp", 80))
	max_hp = int(parsed.get("max_hp", 80))
	gold = int(parsed.get("gold", 99))
	base_energy = int(parsed.get("base_energy", 3))
	max_potions = int(parsed.get("max_potions", 3))
	cub_hp = int(parsed.get("cub_hp", 0))
	cub_max_hp = int(parsed.get("cub_max_hp", 0))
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
				deck.append(GameData.make_card_instance(cid, bool(entry.get("upgraded", false))))

	relics.clear()
	for rid in parsed.get("relics", []):
		if GameData.RELICS.has(str(rid)):
			relics.append(str(rid))

	potions.clear()
	for pid in parsed.get("potions", []):
		if GameData.POTIONS.has(str(pid)):
			potions.append(str(pid))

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
