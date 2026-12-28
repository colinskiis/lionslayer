extends RefCounted

# Card IDs also identify saved cards and artwork. Build membership is explicit.
const CLEANSE := ["weak", "vulnerable", "frail", "poison"]

# Only combat copies change. Flat additions preserve the card's upgrade and etch.
static func evolved(card: Dictionary) -> Dictionary:
	var result := card.duplicate(true)
	var form: Dictionary = result.shed
	result.name = form.name
	for key in ["damage", "block", "draw"]:
		if form.has(key): result[key] = int(result.get(key, 0)) + int(form[key])
	result.erase("shed")
	if form.has("next"): result.shed = form.next
	return result

static func spiral_block(card: Dictionary, deck: Array) -> int:
	if not card.has("block_per_constrict"):
		return 0
	var bonus := 0
	for owned in deck:
		if owned.has("constrict"):
			bonus += int(card.block_per_constrict)
	return bonus

static func register(cards: Dictionary) -> void:
	for entry in CARDS:
		var card: Dictionary = entry.duplicate(true)
		card.hero = "python"
		card.type = "attack" if card.has("damage") else ("power" if card.get("power", false) else "skill")
		card.target = card.get("target", "enemy" if card.type == "attack" else "self")
		card.art = "res://assets/art/cards/python/%s.tres" % card.id
		assert(not cards.has(card.id))
		cards[card.id] = card

const CARDS := [
	# Basic cards and general rewards
	{"id":"python_snap", "name":"Snap", "rarity":"starter", "cost":1, "damage":6, "upgrade":{"damage":9}},
	{"id":"python_curl", "name":"Curl Up", "rarity":"starter", "cost":1, "block":5, "upgrade":{"block":8}},
	{"id":"python_glide", "name":"Slipstream", "rarity":"common", "cost":1, "draw":2, "exhaust":true, "upgrade":{"cost":0}},
	{"id":"python_shed", "name":"Shake Off", "rarity":"common", "cost":0, "cleanse":true, "draw":1, "exhaust":true, "upgrade":{"draw":2}},
	{"id":"python_constrict", "name":"Constrict", "rarity":"common", "cost":1, "damage":5, "constrict":6, "upgrade":{"constrict":9}},
	{"id":"python_poised", "name":"Poised Fang", "rarity":"common", "cost":1, "damage":6, "debuffs":{"poison":3}, "upgrade":{"debuffs":{"poison":5}}},

	# Constrict
	{"id":"python_slap", "name":"Tail Slap", "build":"Constrict", "rarity":"common", "cost":1, "damage":7, "debuffs":{"weak":1}, "upgrade":{"debuffs":{"weak":2}, "damage":9}},
	{"id":"python_drop", "name":"Drop Strike", "build":"Constrict", "rarity":"common", "cost":1, "damage":9, "constrict":3, "upgrade":{"damage":12}},
	{"id":"python_sand", "name":"Sand Lash", "build":"Constrict", "rarity":"common", "cost":0, "damage":3, "constrict":3, "upgrade":{"constrict":5}},
	{"id":"python_thrash", "name":"Grass Thrasher", "build":"Constrict", "rarity":"common", "cost":1, "damage":5, "target":"all_enemies", "upgrade":{"damage":8}},
	{"id":"python_bolt", "name":"Final Squeeze", "build":"Constrict", "rarity":"uncommon", "cost":2, "damage":17, "special":"squeeze", "upgrade":{"damage":23}},
	{"id":"python_escape", "name":"Slip Free", "build":"Constrict", "rarity":"uncommon", "cost":0, "gain_energy":1, "exhaust":true, "upgrade":{"gain_energy":2}},
	{"id":"python_crush", "name":"Stone Crusher", "build":"Constrict", "rarity":"rare", "cost":2, "damage":18, "constrict":9, "upgrade":{"damage":24}},
	{"id":"python_sweep", "name":"Wide Sweep", "build":"Constrict", "rarity":"uncommon", "cost":2, "damage":9, "target":"all_enemies", "constrict":4, "upgrade":{"damage":13}},
	{"id":"python_gate", "name":"Gate Breaker", "build":"Constrict", "rarity":"rare", "cost":3, "damage":18, "target":"all_enemies", "constrict":5, "upgrade":{"cost":2}},
	{"id":"python_vortex", "name":"Golden Spiral", "build":"Constrict", "rarity":"uncommon", "cost":1, "damage":9, "block":4, "block_per_constrict":2, "upgrade":{"block":9}},

	# Shed
	{"id":"python_bend", "name":"Young Fang", "build":"Shed", "rarity":"common", "cost":1, "damage":10, "shed":{"name":"Mature Fang", "damage":5, "next":{"name":"Ancient Fang", "damage":7}}, "upgrade":{"damage":13}},
	{"id":"python_veil", "name":"Silver Veil", "build":"Shed", "rarity":"common", "cost":0, "block":5, "shed":{"name":"Silver Scales", "block":4}, "upgrade":{"block":7}},
	{"id":"python_gilt", "name":"Gilded Hide", "build":"Shed", "rarity":"common", "cost":1, "block":9, "shed":{"name":"Diamond Hide", "block":8}, "upgrade":{"block":12}},
	{"id":"python_briar", "name":"Quick Molt", "build":"Shed", "rarity":"common", "cost":0, "block":4, "advance":"all", "upgrade":{"block":7}},
	{"id":"python_spring", "name":"Fresh Start", "build":"Shed", "rarity":"rare", "cost":1, "cleanse":true, "heal":9, "exhaust":true, "upgrade":{"heal":13}},
	{"id":"python_decoy", "name":"Decoy", "build":"Shed", "rarity":"common", "cost":1, "block":5, "target":"all_enemies", "debuffs":{"weak":1}, "upgrade":{"block":9}},
	{"id":"python_fire", "name":"Fire Molt", "build":"Shed", "rarity":"uncommon", "cost":1, "damage":10, "target":"all_enemies", "shed":{"name":"Solar Flare", "damage":7}, "upgrade":{"damage":14}},
	{"id":"python_echo", "name":"Ghost Skin", "build":"Shed", "rarity":"uncommon", "cost":1, "draw":2, "shed":{"name":"Spirit Skin", "draw":1}, "upgrade":{"draw":3}},
	{"id":"python_shrine", "name":"River Shrine", "build":"Shed", "rarity":"rare", "power":true, "cost":1, "buffs":{"shed_guard":4}, "upgrade":{"buffs":{"shed_guard":6}}},
	{"id":"python_aurora", "name":"Rebirth", "build":"Shed", "rarity":"rare", "cost":1, "advance":"all", "draw":3, "exhaust":true, "upgrade":{"cost":0}},

	# Venom
	{"id":"python_twins", "name":"Double Snap", "build":"Venom", "rarity":"uncommon", "cost":1, "hits":2, "damage":4, "debuffs":{"poison":3}, "upgrade":{"damage":6}},
	{"id":"python_reflect", "name":"Distill", "build":"Venom", "rarity":"uncommon", "cost":1, "target":"enemy", "special":"multiply_poison", "special_val":2, "exhaust":true, "upgrade":{"cost":0}},
	{"id":"python_bronze", "name":"Antivenom", "build":"Venom", "rarity":"uncommon", "cost":1, "target":"enemy", "antivenom":true, "exhaust":true, "upgrade":{"cost":0}},
	{"id":"python_ambush", "name":"Mist Ambush", "build":"Venom", "rarity":"common", "cost":1, "damage":7, "bonus_if":"poison", "bonus_damage":9, "upgrade":{"bonus_damage":14}},
	{"id":"python_dew", "name":"Venom Drop", "build":"Venom", "rarity":"common", "cost":0, "target":"enemy", "debuffs":{"poison":2, "weak":1}, "upgrade":{"debuffs":{"poison":4}}},
	{"id":"python_vines", "name":"Vine Runner", "build":"Venom", "rarity":"common", "cost":1, "damage":3, "hits":3, "block":4, "upgrade":{"damage":5}},
	{"id":"python_descent", "name":"Contagion", "build":"Venom", "rarity":"uncommon", "cost":1, "target":"self", "power":true, "buffs":{"contagion":1}, "upgrade":{"cost":0}},
	{"id":"python_whirlpool", "name":"Toxic Whirlpool", "build":"Venom", "rarity":"rare", "cost":2, "damage":8, "target":"all_enemies", "debuffs":{"poison":2}, "exhaust":true, "upgrade":{"cost":1}},
	{"id":"python_moon", "name":"Emerald Moon", "build":"Venom", "rarity":"rare", "power":true, "cost":2, "buffs":{"emerald_moon":1}, "upgrade":{"cost":1}},
	{"id":"python_stream", "name":"Venom Flow", "build":"Venom", "rarity":"common", "cost":1, "target":"enemy", "debuffs":{"poison":4}, "draw":1, "upgrade":{"draw":2}},
]
