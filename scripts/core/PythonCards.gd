extends RefCounted

# Card IDs also identify saved cards and artwork. Build membership is explicit.
const SPEND := 3
const BONUS := 12
const CLEANSE := ["weak", "vulnerable", "frail", "bleed", "poison"]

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
	# Starter cards
	{"id":"python_snap", "name":"Snap", "rarity":"starter", "cost":1, "damage":7, "upgrade":{"damage":10}},
	{"id":"python_curl", "name":"Curl Up", "rarity":"starter", "cost":1, "block":7, "buffs":{"slither":1}, "upgrade":{"block":10}},
	{"id":"python_glide", "name":"Slither", "rarity":"starter", "cost":0, "buffs":{"slither":2}, "upgrade":{"buffs":{"slither":3}}},
	{"id":"python_shed", "name":"Shed Skin", "rarity":"starter", "cost":0, "cleanse":true, "buffs":{"slither":1}, "upgrade":{"buffs":{"slither":2}}},
	{"id":"python_constrict", "name":"Constrict", "rarity":"starter", "cost":1, "damage":7, "constrict":true, "upgrade":{"damage":11}},
	{"id":"python_poised", "name":"Poised Fang", "rarity":"starter", "cost":1, "damage":8, "debuffs":{"poison":4}, "upgrade":{"debuffs":{"poison":7}}},

	# Constrict
	{"id":"python_slap", "name":"Tail Slap", "build":"Constrict", "rarity":"common", "cost":1, "damage":9, "debuffs":{"weak":2}, "upgrade":{"damage":14}},
	{"id":"python_drop", "name":"Drop Strike", "build":"Constrict", "rarity":"common", "cost":1, "damage":9, "constrict":true, "upgrade":{"damage":13}},
	{"id":"python_sand", "name":"Sand Lash", "build":"Constrict", "rarity":"common", "cost":0, "damage":3, "constrict":true, "upgrade":{"damage":6}},
	{"id":"python_thrash", "name":"Grass Thrasher", "build":"Constrict", "rarity":"common", "cost":1, "damage":5, "target":"all_enemies", "buffs":{"slither":1}, "upgrade":{"damage":8}},
	{"id":"python_bolt", "name":"Storm Strike", "build":"Constrict", "rarity":"uncommon", "cost":2, "damage":18, "buffs":{"strength":2}, "upgrade":{"damage":25}},
	{"id":"python_escape", "name":"Slip Free", "build":"Constrict", "rarity":"uncommon", "cost":0, "gain_energy":1, "buffs":{"slither":3}, "exhaust":true, "upgrade":{"gain_energy":2}},
	{"id":"python_crush", "name":"Stone Crusher", "build":"Constrict", "rarity":"rare", "cost":2, "damage":29, "constrict":true, "upgrade":{"damage":37}},
	{"id":"python_sweep", "name":"Wide Sweep", "build":"Constrict", "rarity":"uncommon", "cost":2, "damage":10, "target":"all_enemies", "constrict":true, "upgrade":{"damage":15}},
	{"id":"python_gate", "name":"Gate Breaker", "build":"Constrict", "rarity":"rare", "cost":3, "damage":32, "target":"all_enemies", "constrict":true, "upgrade":{"cost":2}},
	{"id":"python_vortex", "name":"Golden Spiral", "build":"Constrict", "rarity":"uncommon", "cost":1, "damage":9, "block":4, "block_per_constrict":2, "upgrade":{"block":9}},

	# Shed
	{"id":"python_bend", "name":"River Bend", "build":"Shed", "rarity":"common", "cost":1, "block":7, "buffs":{"slither":2}, "upgrade":{"block":10}},
	{"id":"python_veil", "name":"Silver Veil", "build":"Shed", "rarity":"common", "cost":0, "block":3, "shed":true, "upgrade":{"block":6}},
	{"id":"python_gilt", "name":"Gilded Hide", "build":"Shed", "rarity":"common", "cost":1, "block":9, "shed":true, "upgrade":{"block":13}},
	{"id":"python_briar", "name":"Briar Coat", "build":"Shed", "rarity":"uncommon", "cost":1, "block":6, "buffs":{"thorns":3}, "upgrade":{"buffs":{"thorns":5}}},
	{"id":"python_spring", "name":"Fresh Start", "build":"Shed", "rarity":"rare", "cost":1, "cleanse":true, "heal":9, "exhaust":true, "upgrade":{"heal":13}},
	{"id":"python_decoy", "name":"Decoy", "build":"Shed", "rarity":"common", "cost":1, "block":5, "target":"all_enemies", "debuffs":{"weak":1}, "upgrade":{"block":9}},
	{"id":"python_fire", "name":"Fire Molt", "build":"Shed", "rarity":"uncommon", "cost":1, "damage":9, "block":3, "shed":true, "upgrade":{"damage":13}},
	{"id":"python_echo", "name":"Ghost Skin", "build":"Shed", "rarity":"uncommon", "cost":1, "block":6, "draw":2, "upgrade":{"cost":0}},
	{"id":"python_shrine", "name":"River Shrine", "build":"Shed", "rarity":"rare", "power":true, "cost":1, "buffs":{"metallicize":5,"dexterity":1}, "upgrade":{"buffs":{"metallicize":7}}},
	{"id":"python_aurora", "name":"New Dawn", "build":"Shed", "rarity":"rare", "cost":2, "block":15, "shed":true, "upgrade":{"cost":1}},

	# Venom
	{"id":"python_twins", "name":"Double Snap", "build":"Venom", "rarity":"uncommon", "cost":1, "hits":2, "damage":5, "debuffs":{"poison":5}, "upgrade":{"damage":7}},
	{"id":"python_reflect", "name":"Distill", "build":"Venom", "rarity":"uncommon", "cost":1, "target":"enemy", "special":"multiply_poison", "special_val":2, "exhaust":true, "upgrade":{"cost":0}},
	{"id":"python_bronze", "name":"Toxic Scales", "build":"Venom", "rarity":"uncommon", "cost":1, "block":10, "target":"all_enemies", "debuffs":{"poison":4}, "upgrade":{"block":14}},
	{"id":"python_ambush", "name":"Mist Ambush", "build":"Venom", "rarity":"common", "cost":1, "damage":7, "bonus_if":"poison", "bonus_damage":9, "upgrade":{"bonus_damage":14}},
	{"id":"python_dew", "name":"Venom Drop", "build":"Venom", "rarity":"common", "cost":0, "target":"enemy", "debuffs":{"poison":3,"weak":1}, "upgrade":{"debuffs":{"poison":5}}},
	{"id":"python_vines", "name":"Vine Runner", "build":"Venom", "rarity":"common", "cost":1, "damage":4, "hits":3, "block":6, "upgrade":{"damage":6}},
	{"id":"python_descent", "name":"Rockslide", "build":"Venom", "rarity":"uncommon", "cost":2, "damage":6, "hits":2, "target":"all_enemies", "upgrade":{"damage":9}},
	{"id":"python_whirlpool", "name":"Toxic Whirlpool", "build":"Venom", "rarity":"rare", "cost":1, "damage":8, "target":"all_enemies", "debuffs":{"poison":6}, "exhaust":true, "upgrade":{"cost":0}},
	{"id":"python_moon", "name":"Emerald Moon", "build":"Venom", "rarity":"rare", "power":true, "cost":1, "buffs":{"venom":2}, "upgrade":{"cost":0}},
	{"id":"python_stream", "name":"Venom Flow", "build":"Venom", "rarity":"common", "cost":1, "target":"enemy", "debuffs":{"poison":6}, "draw":1, "upgrade":{"draw":2}},
]
