extends RefCounted

# Check direction and wire shapes before indexing remote data. Co-op still
# checks the phase, turn, hand, inventory and targets at the point of use.
const SHARED := {
	"_pointer":[TYPE_INT, TYPE_INT, TYPE_VECTOR2],
	"_aim":[TYPE_STRING, TYPE_INT, TYPE_INT, TYPE_VECTOR2, TYPE_BOOL],
	"_hand":[TYPE_STRING, TYPE_INT, TYPE_VECTOR2],
	"mark":[TYPE_INT, TYPE_STRING, TYPE_VECTOR2, TYPE_VECTOR2]
}
const TO_HOST := {
	"hello":[TYPE_STRING, TYPE_STRING, TYPE_ARRAY],
	"select":[TYPE_STRING, TYPE_BOOL], "accept":[], "quit_request":[],
	"ready":[TYPE_STRING, TYPE_ARRAY, TYPE_ARRAY, TYPE_DICTIONARY],
	"loaded":[TYPE_STRING, TYPE_ARRAY, TYPE_ARRAY, TYPE_DICTIONARY],
	"saved":[TYPE_STRING], "quit_saved":[TYPE_STRING], "skip_victory":[],
	"vote":[TYPE_STRING, TYPE_STRING], "pick":[TYPE_STRING, TYPE_STRING],
	"click":[TYPE_INT, TYPE_VECTOR2],
	"action":[TYPE_INT, TYPE_INT, TYPE_STRING, TYPE_INT, TYPE_INT]
}
const TO_GUEST := {
	"lobby":[TYPE_ARRAY, TYPE_INT, TYPE_INT, TYPE_BOOL], "confirm":[],
	"begin":[TYPE_STRING, TYPE_INT, TYPE_INT, TYPE_ARRAY, TYPE_INT],
	"save_quit":[TYPE_STRING], "restore":[TYPE_ARRAY, TYPE_ARRAY],
	"map":[TYPE_ARRAY, TYPE_STRING, TYPE_ARRAY, TYPE_ARRAY, TYPE_BOOL, TYPE_ARRAY, TYPE_ARRAY],
	"room":[TYPE_STRING, TYPE_STRING, TYPE_ARRAY, TYPE_STRING, TYPE_ARRAY, TYPE_ARRAY],
	"picks":[TYPE_STRING, TYPE_DICTIONARY, TYPE_DICTIONARY, TYPE_ARRAY],
	"voting":[TYPE_STRING], "votes":[TYPE_STRING, TYPE_DICTIONARY, TYPE_STRING],
	"click":[TYPE_INT, TYPE_INT, TYPE_VECTOR2],
	"played":[TYPE_INT, TYPE_STRING, TYPE_INT], "reward_text":[TYPE_STRING],
	"relic":[TYPE_STRING], "victory":[], "result":[TYPE_BOOL],
	"state":[TYPE_INT, TYPE_DICTIONARY, TYPE_DICTIONARY, TYPE_DICTIONARY, TYPE_ARRAY,
		TYPE_ARRAY, TYPE_INT, TYPE_DICTIONARY, TYPE_ARRAY]
}

static func _shape(data: Array, schema: Array) -> bool:
	if data.size() != schema.size(): return false
	for i in schema.size():
		if typeof(data[i]) != schema[i]: return false
		if data[i] is Vector2 and not data[i].is_finite(): return false
	return true

static func fields_match(target: Object, fields: Array, data: Dictionary) -> bool:
	for field in fields:
		if not data.has(field) or typeof(data[field]) != typeof(target.get(field)): return false
	return true

static func _map(rows: Array) -> bool:
	if rows.is_empty() or rows.size() > 64: return false
	for row in rows:
		if not row is Array or row.is_empty() or row.size() > 16: return false
		for node in row:
			if not node is Dictionary or not node.get("id") is String or not node.get("row") is int or not node.get("col") is int: return false
			if not node.get("visited") is bool or not node.get("next") is Array or not node.get("x_norm") is float: return false
			if node.get("type") not in ["rest", "combat", "elite", "event", "treasure", "shop", "boss"]: return false
	return true

static func _key(key: Variant) -> bool:
	return key is String and key.length() == 24 and key.is_valid_hex_number()

static func _party(ids: Array, size: int) -> bool:
	return ids.size() == size and ids.all(func(id): return GameData.HEROES.has(id))

static func _fighter(value: Variant) -> bool:
	return value is Dictionary and value.has_all(["hp", "max_hp", "block", "statuses",
		"dead", "absorbed_total", "current_intent", "climb_dodge_pct", "_phase_name", "_second_phase"]) \
		and value.hp is int and value.max_hp is int and value.block is int and value.dead is bool \
		and value.statuses is Dictionary and value.absorbed_total is int and value.climb_dodge_pct is int \
		and value.current_intent is Dictionary and value._phase_name is String and value._second_phase is Dictionary

static func valid(host: bool, sender: int, kind: String, d: Array, size: int) -> bool:
	if (sender < 2 if host else sender != 1): return false
	var schema = SHARED.get(kind, (TO_HOST if host else TO_GUEST).get(kind))
	if schema == null or not _shape(d, schema): return false
	match kind:
		"hello":
			return d[1].length() <= 20 and d[2].size() <= 2 and d[2].all(_key)
		"ready", "loaded":
			return d[1].size() <= 512 and d[2].size() <= 512 and d[3].get("potions") is Array \
				and d[3].potions.size() <= 64 and d[3].get("max_hp") is int and d[3].max_hp > 0 and d[3].max_hp < 100000
		"action":
			return d[2] in ["card", "end", "cancel_end", "pick", "fuse_cards", "potion"] \
				and d[3] >= -1 and d[3] < 1024 and d[4] >= -1 and d[4] < 1024
		"mark":
			return d[1] in ["pen", "eraser", "clear"]
		"click":
			return host or (d[1] >= 0 and d[1] < size)
		"lobby":
			if d[0].size() < 2 or d[0].size() > 4 or d[2] < 1 or d[2] >= d[0].size(): return false
			for p in d[0]:
				if not p is Array or not _shape(p, [TYPE_STRING, TYPE_STRING, TYPE_BOOL]): return false
				if p[0].length() > 20 or (p[1] and not GameData.HEROES.has(p[1])): return false
			return d[1] >= 0 and d[1] < RunState.LEVELS.size()
		"begin":
			# Until restore, the lobby may have empty hero selections.
			return (d[0] == "" or _key(d[0])) and d[1] >= 0 and d[1] < RunState.LEVELS.size() \
				and d[2] == size and d[4] > 0 and d[4] < size and d[3].size() == size \
				and (d[0] != "" or _party(d[3], size))
		"restore": return _party(d[0], size)
		"save_quit": return _key(d[0])
		"map":
			return _key(d[1]) and _party(d[3], size) and _map(d[0]) \
				and d[2].all(func(mark): return mark is PackedVector2Array) and d[5].all(func(chest): return chest is bool)
		"room":
			return d[1] in ["rest", "combat", "elite", "event", "treasure", "shop", "boss"] \
				and d[2].all(func(id): return GameData.ENEMIES.has(id)) and d[4].all(func(id): return GameData.RELICS.has(id))
		"played": return d[0] >= 0 and d[0] < size
		"state":
			if d[5].size() != size or d[6] < 1 or d[6] >= size or not _fighter(d[3]) or not d[4].all(_fighter): return false
			for player in d[5]:
				if not player is Dictionary or not GameData.HEROES.has(player.get("id")) or not _fighter(player.get("fighter")): return false
				if not player.get("action") is String or not player.get("ended") is bool or not player.get("slot") is int: return false
			for key in d[7]:
				if not key is int or key < 0 or not d[7][key] is Dictionary or not GameData.CARDS.has(d[7][key].get("id")): return false
			for pile in ["hand", "discard_pile", "draw_pile", "exhaust_pile"]:
				if not d[2].get(pile) is Array: return false
				for card in d[2][pile]:
					if not card is Dictionary or not card.get("id") is String: return false
			return d[8].all(func(id): return GameData.RELICS.has(id))
	return true
