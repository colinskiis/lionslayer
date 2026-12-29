extends Node

# Persistent profile & discovery tracker for Lion Slayer (5 Profiles, Compendium & Hero Unlocks).
# Profiles metadata saved to user://profiles.json; each profile's progress saved to user://profile_<idx>.json.

signal updated
signal profile_changed(profile_idx: int)

const LEGACY_SAVE_PATH := "user://compendium.json"
const PROFILES_META_PATH := "user://profiles.json"
const PROFILE_COUNT := 5
const SHARK_UNLOCK_HEROES := ["tiger", "chimp", "eagle"]
const WOLF_UNLOCK_HEROES := ["tiger", "chimp", "eagle", "shark"]
const ANTEATER_UNLOCK_HEROES := ["tiger", "chimp", "eagle", "shark", "wolf"]
const DUO_UNLOCK_HEROES := ["tiger", "chimp", "eagle", "shark", "wolf", "anteater"]
const ARMADILLO_UNLOCK_HEROES := DUO_UNLOCK_HEROES + ["duo"]

const PROFILE_ICON_OPTIONS := [
	{"key": "hero:tiger", "label": "Tiger"},
	{"key": "hero:chimp", "label": "Chimp"},
	{"key": "hero:eagle", "label": "Eagle"},
	{"key": "hero:shark", "label": "Shark"},
	{"key": "hero:anteater", "label": "Anteater"},
	{"key": "hero:armadillo", "label": "Armadillo"},
	{"key": "hero:badger", "label": "Badger"},
	{"key": "hero:python", "label": "Python"},
	{"key": "hero:duo", "label": "Dog & Cat"},
	{"key": "relics:savage_fang", "label": "Fang"},
	{"key": "relics:jungle_charm", "label": "Charm"},
	{"key": "relics:storm_plume", "label": "Plume"},
	{"key": "relics:serrated_tooth", "label": "Tooth"},
	{"key": "relics:golden_mane", "label": "Crown"},
	{"key": "relics:sunstone_amulet", "label": "Sun"},
	{"key": "relics:war_drum", "label": "Drum"},
	{"key": "relics:obsidian_crown", "label": "Gem"},
]

const DEFAULT_ICONS := ["hero:tiger", "hero:chimp", "hero:eagle", "relics:savage_fang", "relics:golden_mane"]

var history: Array = []
var legend_victory := false
var slayer_victory := false
var active_profile_idx: int = 0
var has_selected_profile := false
var profiles: Array = []

var seen_cards: Dictionary = {}
var seen_enemies: Dictionary = {}
var seen_relics: Dictionary = {}
var seen_potions: Dictionary = {}
var act1_boss_beaten_heroes: Dictionary = {}
var act2_boss_beaten_heroes: Dictionary = {}
var act3_boss_beaten_heroes: Dictionary = {}

func _ready() -> void:
	_load_profiles_meta()
	_migrate_legacy_if_needed()
	load_data()

func _default_profile(idx: int) -> Dictionary:
	return {
		"id": idx,
		"name": "Hunter %d" % (idx + 1),
		"icon": DEFAULT_ICONS[idx % DEFAULT_ICONS.size()],
	}

func _profile_save_path(idx: int) -> String:
	return "user://profile_%d.json" % clampi(idx, 0, PROFILE_COUNT - 1)

func _migrate_legacy_if_needed() -> void:
	var p0 := _profile_save_path(0)
	if not FileAccess.file_exists(p0) and FileAccess.file_exists(LEGACY_SAVE_PATH):
		var src := FileAccess.open(LEGACY_SAVE_PATH, FileAccess.READ)
		if src:
			var txt := src.get_as_text()
			src.close()
			var dst := FileAccess.open(p0, FileAccess.WRITE)
			if dst:
				dst.store_string(txt)
				dst.close()

func _load_profiles_meta() -> void:
	active_profile_idx = 0
	has_selected_profile = false
	profiles.clear()
	for i in range(PROFILE_COUNT):
		profiles.append(_default_profile(i))
	if not FileAccess.file_exists(PROFILES_META_PATH):
		return
	var f := FileAccess.open(PROFILES_META_PATH, FileAccess.READ)
	if not f:
		return
	var parsed = JSON.parse_string(f.get_as_text())
	f.close()
	if not parsed is Dictionary or not parsed.get("profiles") is Array:
		return
	var selected = parsed.get("active_profile")
	var saved_list: Array = parsed.profiles
	for i in range(mini(saved_list.size(), PROFILE_COUNT)):
		if typeof(saved_list[i]) == TYPE_DICTIONARY:
			if (selected is int or selected is float) and selected == i:
				active_profile_idx = i
				has_selected_profile = true
			var d: Dictionary = saved_list[i]
			var pname := str(d.get("name", "Hunter %d" % (i + 1))).strip_edges()
			if pname == "":
				pname = "Hunter %d" % (i + 1)
			var picon := str(d.get("icon", DEFAULT_ICONS[i % DEFAULT_ICONS.size()]))
			profiles[i] = {"id": i, "name": pname, "icon": picon}

func save_profiles_meta() -> void:
	var payload := {"profiles": profiles}
	# Editing a name or icon before first play doesn't select a profile.
	if has_selected_profile:
		payload.active_profile = active_profile_idx
	var f := FileAccess.open(PROFILES_META_PATH, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(payload, "\t"))
		f.close()

func get_profile(idx: int) -> Dictionary:
	var i := clampi(idx, 0, PROFILE_COUNT - 1)
	if i < profiles.size():
		return profiles[i]
	return _default_profile(i)

func get_active_profile() -> Dictionary:
	return get_profile(active_profile_idx)

func select_profile(idx: int) -> void:
	active_profile_idx = clampi(idx, 0, PROFILE_COUNT - 1)
	has_selected_profile = true
	save_profiles_meta()
	load_data()
	profile_changed.emit(active_profile_idx)
	updated.emit()

func update_profile(idx: int, new_name: String, new_icon: String) -> void:
	var i := clampi(idx, 0, PROFILE_COUNT - 1)
	var clean_name := new_name.strip_edges()
	if clean_name == "":
		clean_name = "Hunter %d" % (i + 1)
	if clean_name.length() > 20:
		clean_name = clean_name.substr(0, 20)
	profiles[i] = {
		"id": i,
		"name": clean_name,
		"icon": new_icon if new_icon != "" else DEFAULT_ICONS[i % DEFAULT_ICONS.size()],
	}
	save_profiles_meta()
	updated.emit()

func get_profile_icon_texture(icon_key: String) -> Texture2D:
	var parts := icon_key.split(":")
	if parts.size() == 2:
		if parts[0] == "hero" and GameData.HEROES.has(parts[1]):
			return UITheme.load_tex(GameData.HEROES[parts[1]]["sprite"])
		return UITheme.icon(parts[0], parts[1])
	return UITheme.load_tex(GameData.HEROES["tiger"]["sprite"])

func get_profile_summary(idx: int) -> Dictionary:
	var i := clampi(idx, 0, PROFILE_COUNT - 1)
	if i == active_profile_idx:
		return {
			"cards": seen_cards.size(),
			"bosses": get_shark_unlock_count(),
			"shark_unlocked": is_shark_unlocked(),
			"wolf_unlocked": is_wolf_unlocked(),
			"has_data": not (
				seen_cards.is_empty() and act1_boss_beaten_heroes.is_empty()
				and act2_boss_beaten_heroes.is_empty() and act3_boss_beaten_heroes.is_empty()
			),
		}
	var path := _profile_save_path(i)
	if not FileAccess.file_exists(path):
		return {"cards": 0, "bosses": 0, "shark_unlocked": false, "has_data": false}
	var f := FileAccess.open(path, FileAccess.READ)
	if not f:
		return {"cards": 0, "bosses": 0, "shark_unlocked": false, "has_data": false}
	var parsed = JSON.parse_string(f.get_as_text())
	f.close()
	if typeof(parsed) != TYPE_DICTIONARY:
		return {"cards": 0, "bosses": 0, "shark_unlocked": false, "has_data": false}
	var c_arr: Array = parsed.get("cards", [])
	var b_arr: Array = parsed.get("act1_boss_beaten", [])
	var b2_arr: Array = parsed.get("act2_boss_beaten", [])
	var b3_arr: Array = parsed.get("act3_boss_beaten", [])
	var b_count := 0
	for hid in SHARK_UNLOCK_HEROES:
		if b_arr.has(hid):
			b_count += 1
	var b2_count := 0
	for hid in WOLF_UNLOCK_HEROES:
		if b2_arr.has(hid):
			b2_count += 1
	return {
		"cards": c_arr.size(),
		"bosses": b_count,
		"shark_unlocked": b_count >= SHARK_UNLOCK_HEROES.size(),
		"wolf_unlocked": b2_count >= WOLF_UNLOCK_HEROES.size(),
		"has_data": not (c_arr.is_empty() and b_arr.is_empty() and b2_arr.is_empty() and b3_arr.is_empty()),
	}

func mark_card(card_id: String) -> void:
	if card_id == "" or not GameData.CARDS.has(card_id):
		return
	if not seen_cards.has(card_id):
		seen_cards[card_id] = true
		save_data()
		updated.emit()

func mark_enemy(enemy_id: String) -> void:
	if enemy_id == "" or not GameData.ENEMIES.has(enemy_id):
		return
	if not seen_enemies.has(enemy_id):
		seen_enemies[enemy_id] = true
		save_data()
		updated.emit()

func mark_relic(relic_id: String) -> void:
	mark_relics([relic_id])

# A chest can reveal several new relics in the same frame. Save them together.
func mark_relics(ids: Array) -> void:
	var changed := false
	for id in ids:
		if GameData.RELICS.has(id) and not seen_relics.has(id):
			seen_relics[id] = true
			changed = true
	if changed:
		save_data()
		updated.emit()

func mark_potion(potion_id: String) -> void:
	if potion_id == "" or not GameData.POTIONS.has(potion_id):
		return
	if not seen_potions.has(potion_id):
		seen_potions[potion_id] = true
		save_data()
		updated.emit()

func is_card_seen(card_id: String) -> bool:
	return seen_cards.has(card_id)

func is_enemy_seen(enemy_id: String) -> bool:
	return seen_enemies.has(enemy_id)

func is_relic_seen(relic_id: String) -> bool:
	return seen_relics.has(relic_id)

func is_potion_seen(potion_id: String) -> bool:
	return seen_potions.has(potion_id)

func has_beaten_act1_boss(hero_id: String) -> bool:
	return act1_boss_beaten_heroes.has(hero_id)

func get_shark_unlock_count() -> int:
	var n := 0
	for hid in SHARK_UNLOCK_HEROES:
		if act1_boss_beaten_heroes.has(hid):
			n += 1
	return n

func is_shark_unlocked() -> bool:
	return get_shark_unlock_count() >= SHARK_UNLOCK_HEROES.size()

func has_beaten_act2_boss(hero_id: String) -> bool:
	return act2_boss_beaten_heroes.has(hero_id)

func get_wolf_unlock_count() -> int:
	var n := 0
	for hid in WOLF_UNLOCK_HEROES:
		if act2_boss_beaten_heroes.has(hid):
			n += 1
	return n

func is_wolf_unlocked() -> bool:
	return get_wolf_unlock_count() >= WOLF_UNLOCK_HEROES.size()

func is_anteater_unlocked() -> bool:
	for hero in ANTEATER_UNLOCK_HEROES:
		if not has_beaten_act2_boss(hero):
			return false
	return true

func record_act5_boss_clear(difficulty: int) -> bool:
	if legend_victory or difficulty != RunState.LEVELS.find("Legend"):
		return false
	legend_victory = true
	save_data()
	updated.emit()
	return true

func record_victory(difficulty: int) -> bool:
	if slayer_victory or difficulty != RunState.LEVELS.find("Slayer"):
		return false
	slayer_victory = true
	return true

func is_hero_unlocked(hero_id: String) -> bool:
	if hero_id == "badger":
		return legend_victory
	if hero_id == "python":
		return slayer_victory
	if hero_id == "shark":
		return is_shark_unlocked()
	if hero_id == "wolf":
		return is_wolf_unlocked()
	if hero_id == "anteater":
		return is_anteater_unlocked()
	if hero_id == "duo":
		return is_duo_unlocked()
	if hero_id == "armadillo":
		return is_armadillo_unlocked()
	return true

func has_beaten_act3_boss(hero_id: String) -> bool:
	return act3_boss_beaten_heroes.has(hero_id)

func is_duo_unlocked() -> bool:
	for hero in DUO_UNLOCK_HEROES:
		if not has_beaten_act3_boss(hero):
			return false
	return true

func is_armadillo_unlocked() -> bool:
	return is_duo_unlocked() and has_beaten_act3_boss("duo")

func record_act1_boss_clear(hero_id: String) -> bool:
	var was_unlocked := is_shark_unlocked()
	if hero_id != "" and not act1_boss_beaten_heroes.has(hero_id):
		act1_boss_beaten_heroes[hero_id] = true
		save_data()
		updated.emit()
	return (not was_unlocked) and is_shark_unlocked()

func record_act2_boss_clear(hero_id: String) -> bool:
	var was_unlocked := is_wolf_unlocked()
	if hero_id != "" and not act2_boss_beaten_heroes.has(hero_id):
		act2_boss_beaten_heroes[hero_id] = true
		save_data()
		updated.emit()
	return (not was_unlocked) and is_wolf_unlocked()

# Return the newly unlocked hero for the reward screen.
func record_act3_boss_clear(hero_id: String) -> String:
	if not GameData.HEROES.has(hero_id) or has_beaten_act3_boss(hero_id):
		return ""
	var had_duo := is_duo_unlocked()
	var had_armadillo := is_armadillo_unlocked()
	act3_boss_beaten_heroes[hero_id] = true
	save_data()
	updated.emit()
	if not had_armadillo and is_armadillo_unlocked():
		return "armadillo"
	if not had_duo and is_duo_unlocked():
		return "duo"
	return ""

func save_data() -> void:
	var payload := {
		"cards": seen_cards.keys(),
		"enemies": seen_enemies.keys(),
		"relics": seen_relics.keys(),
		"potions": seen_potions.keys(),
		"act1_boss_beaten": act1_boss_beaten_heroes.keys(),
		"act2_boss_beaten": act2_boss_beaten_heroes.keys(),
		"act3_boss_beaten": act3_boss_beaten_heroes.keys(),
		"history": history,
		"legend_victory": legend_victory,
		"slayer_victory": slayer_victory,
	}
	var f := FileAccess.open(_profile_save_path(active_profile_idx), FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(payload, "\t"))
		f.close()

func load_data() -> void:
	seen_cards.clear()
	seen_enemies.clear()
	seen_relics.clear()
	seen_potions.clear()
	act1_boss_beaten_heroes.clear()
	act2_boss_beaten_heroes.clear()
	act3_boss_beaten_heroes.clear()
	history = []
	legend_victory = false
	slayer_victory = false
	var path := _profile_save_path(active_profile_idx)
	if not FileAccess.file_exists(path):
		return
	var f := FileAccess.open(path, FileAccess.READ)
	if not f:
		return
	var parsed = JSON.parse_string(f.get_as_text())
	f.close()
	if typeof(parsed) != TYPE_DICTIONARY:
		return
	for id in parsed.get("cards", []):
		seen_cards[str(id)] = true
	for id in parsed.get("enemies", []):
		seen_enemies[str(id)] = true
	for id in parsed.get("relics", []):
		seen_relics[str(id)] = true
	for id in parsed.get("potions", []):
		seen_potions[str(id)] = true
	for id in parsed.get("act1_boss_beaten", []):
		act1_boss_beaten_heroes[str(id)] = true
	for id in parsed.get("act2_boss_beaten", []):
		act2_boss_beaten_heroes[str(id)] = true
	history = parsed.get("history", [])
	slayer_victory = parsed.get("slayer_victory", false)
	# Older profiles only recorded difficulty and victory in the run summary.
	if not parsed.has("slayer_victory"):
		for entry in history:
			if entry is String and "·   Victory   ·   Act 5 /" in entry and "\nDifficulty  ·  Slayer " in entry:
				slayer_victory = true
				break
	legend_victory = parsed.get("legend_victory", false)
	if not parsed.has("legend_victory"):
		for entry in history:
			if entry is String and "·   Victory   ·   Act 5 /" in entry and "\nDifficulty  ·  Legend " in entry:
				legend_victory = true
				break
	for id in parsed.get("act3_boss_beaten", []):
		act3_boss_beaten_heroes[str(id)] = true
