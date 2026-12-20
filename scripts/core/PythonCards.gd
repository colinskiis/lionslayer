extends RefCounted

# Entries follow the six rows of the Rivercoil card sheet. Keep IDs stable in saves.
static func register(cards: Dictionary) -> void:
	for index in CARDS.size():
		var card: Dictionary = CARDS[index].duplicate(true)
		card.hero = "python"
		card.type = "attack" if card.has("damage") else ("power" if card.get("power", false) else "skill")
		card.target = card.get("target", "enemy" if card.type == "attack" else "self")
		card.art = "res://assets/art/cards/python/%s.tres" % card.id
		if index >= 6:
			card.build = ["Constrict", "Slither", "Shed"][floori((index - 6) / 10.0)]
		assert(not cards.has(card.id))
		cards[card.id] = card

const CARDS := [
	{"id":"python_snap", "name":"Snap", "rarity":"starter", "cost":1, "damage":6, "upgrade":{"damage":9}},
	{"id":"python_curl", "name":"Curl Up", "rarity":"starter", "cost":1, "block":6, "buffs":{"slither":1}, "upgrade":{"block":9}},
	{"id":"python_glide", "name":"Slither", "rarity":"starter", "cost":0, "buffs":{"slither":2}, "block":3, "draw":1, "upgrade":{"buffs":{"slither":3}}},
	{"id":"python_shed", "name":"Shed Skin", "rarity":"starter", "cost":1, "block":5, "shed":3, "upgrade":{"block":8}},
	{"id":"python_constrict", "name":"Constrict", "rarity":"starter", "cost":1, "damage":6, "block":4, "constrict":3, "upgrade":{"constrict":4}},
	{"id":"python_poised", "name":"Poised", "rarity":"starter", "cost":1, "damage":7, "buffs":{"slither":2}, "upgrade":{"damage":10}},

	{"id":"python_slap", "name":"Tail Slap", "rarity":"common", "cost":1, "damage":8, "debuffs":{"weak":1}, "upgrade":{"damage":11}},
	{"id":"python_drop", "name":"Drop Strike", "rarity":"common", "cost":1, "damage":9, "constrict":2, "upgrade":{"damage":13}},
	{"id":"python_sand", "name":"Sand Lash", "rarity":"common", "cost":0, "damage":3, "constrict":2, "upgrade":{"damage":6}},
	{"id":"python_thrash", "name":"Grass Thrasher", "rarity":"common", "cost":1, "damage":5, "target":"all_enemies", "buffs":{"slither":1}, "upgrade":{"damage":8}},
	{"id":"python_bolt", "name":"Storm Strike", "rarity":"uncommon", "cost":2, "damage":14, "block":6, "constrict":4, "debuffs":{"vulnerable":2}, "upgrade":{"damage":20}},
	{"id":"python_twins", "name":"Double Snap", "rarity":"uncommon", "cost":1, "hits":2, "damage":4, "buffs":{"slither":2}, "upgrade":{"damage":6}},
	{"id":"python_crush", "name":"Stone Crusher", "rarity":"rare", "cost":2, "damage":18, "block":7, "constrict":6, "upgrade":{"damage":25}},
	{"id":"python_sweep", "name":"Wide Sweep", "rarity":"uncommon", "cost":2, "damage":10, "target":"all_enemies", "constrict":3, "upgrade":{"damage":15}},
	{"id":"python_gate", "name":"Gate Breaker", "rarity":"rare", "cost":3, "damage":25, "constrict":5, "target":"all_enemies", "upgrade":{"cost":2}},
	{"id":"python_vortex", "name":"Golden Spiral", "rarity":"uncommon", "cost":1, "damage":7, "block":3, "constrict":3, "draw":1, "upgrade":{"draw":2}},

	{"id":"python_bend", "name":"River Bend", "rarity":"common", "cost":1, "block":7, "buffs":{"slither":2}, "upgrade":{"block":10}},
	{"id":"python_reflect", "name":"Still Pool", "rarity":"common", "cost":1, "draw":2, "buffs":{"slither":2}, "upgrade":{"draw":3}},
	{"id":"python_bronze", "name":"Bronze Scales", "rarity":"uncommon", "cost":2, "block":14, "buffs":{"slither":3}, "upgrade":{"block":20}},
	{"id":"python_ambush", "name":"Mist Ambush", "rarity":"common", "cost":1, "damage":7, "buffs":{"slither":2}, "upgrade":{"damage":10}},
	{"id":"python_dew", "name":"Dewdrop", "rarity":"common", "cost":0, "block":3, "buffs":{"slither":1}, "upgrade":{"buffs":{"slither":2}}},
	{"id":"python_escape", "name":"Slip Free", "rarity":"uncommon", "cost":0, "gain_energy":1, "buffs":{"slither":3}, "exhaust":true, "upgrade":{"gain_energy":2}},
	{"id":"python_vines", "name":"Vine Runner", "rarity":"uncommon", "cost":1, "damage":6, "buffs":{"slither":2}, "draw":1, "upgrade":{"damage":10}},
	{"id":"python_descent", "name":"Rockslide", "rarity":"uncommon", "cost":2, "damage":13, "target":"all_enemies", "buffs":{"slither":2}, "upgrade":{"damage":17}},
	{"id":"python_whirlpool", "name":"Whirlpool", "rarity":"rare", "cost":1, "damage":8, "target":"all_enemies", "buffs":{"slither":6}, "exhaust":true, "upgrade":{"cost":0}},
	{"id":"python_moon", "name":"Emerald Moon", "rarity":"rare", "power":true, "cost":2, "buffs":{"ritual":2,"slither":3}, "upgrade":{"cost":1}},

	{"id":"python_veil", "name":"Silver Veil", "rarity":"common", "cost":0, "block":3, "shed":2, "upgrade":{"block":6}},
	{"id":"python_gilt", "name":"Gilded Hide", "rarity":"common", "cost":1, "block":8, "shed":2, "upgrade":{"shed":3}},
	{"id":"python_briar", "name":"Briar Coat", "rarity":"uncommon", "cost":1, "block":5, "shed":2, "buffs":{"thorns":3}, "upgrade":{"buffs":{"thorns":5}}},
	{"id":"python_spring", "name":"Fresh Start", "rarity":"rare", "cost":1, "block":6, "shed":3, "heal":6, "exhaust":true, "upgrade":{"heal":10}},
	{"id":"python_decoy", "name":"Decoy", "rarity":"common", "cost":1, "block":5, "shed":2, "target":"all_enemies", "debuffs":{"weak":1}, "upgrade":{"block":9}},
	{"id":"python_stream", "name":"Blue Current", "rarity":"common", "cost":1, "block":6, "shed":2, "draw":1, "upgrade":{"draw":2}},
	{"id":"python_fire", "name":"Fire Molt", "rarity":"uncommon", "cost":1, "damage":8, "block":3, "shed":2, "upgrade":{"damage":12}},
	{"id":"python_echo", "name":"Ghost Skin", "rarity":"uncommon", "cost":1, "block":5, "shed":3, "buffs":{"artifact":1}, "upgrade":{"cost":0}},
	{"id":"python_shrine", "name":"River Shrine", "rarity":"rare", "power":true, "cost":2, "buffs":{"metallicize":4,"dexterity":1}, "upgrade":{"buffs":{"metallicize":6}}},
	{"id":"python_aurora", "name":"New Dawn", "rarity":"rare", "cost":2, "block":12, "shed":5, "buffs":{"strength":2}, "upgrade":{"cost":1}},
]
