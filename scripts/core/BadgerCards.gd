extends RefCounted

static func register(cards: Dictionary) -> void:
	for entry in CARDS:
		var card: Dictionary = entry.duplicate(true)
		card.hero = "badger"
		card.type = "attack" if card.has("damage") else ("power" if card.get("power", false) else "skill")
		card.target = card.get("target", "enemy" if card.type == "attack" else "self")
		card.art = "res://assets/art/cards/badger/%s.tres" % card.id
		assert(not cards.has(card.id))
		cards[card.id] = card

const CARDS := [
	{"id":"badger_rake", "name":"Rake", "rarity":"starter", "cost":1, "damage":6, "upgrade":{"damage":9}},
	{"id":"badger_brace", "name":"Brace", "rarity":"starter", "cost":1, "block":5, "upgrade":{"block":8}},
	{"id":"badger_swarm", "name":"Stir the Hive", "rarity":"uncommon", "cost":1, "damage":7, "target":"all_enemies", "upgrade":{"damage":10}},
	{"id":"badger_dig", "name":"Dig In", "rarity":"common", "cost":1, "block":6, "draw":1, "upgrade":{"block":9}},
	{"id":"badger_comb", "name":"Honey Cache", "rarity":"uncommon", "cost":0, "draw":2, "exhaust":true, "upgrade":{"draw":3}},
	{"id":"badger_sap", "name":"Sweet Sap", "rarity":"rare", "cost":1, "heal":7, "cleanse":true, "exhaust":true, "upgrade":{"heal":11}},

	# Store a counter until a single incoming hit is completely blocked.
	{"id":"badger_twist", "name":"Twist Free", "build":"Biteback", "rarity":"common", "cost":1, "block":7, "buffs":{"biteback":5}, "upgrade":{"block":10}},
	{"id":"badger_snap", "name":"Bare Teeth", "build":"Biteback", "rarity":"common", "cost":0, "block":5, "buffs":{"biteback":6}, "upgrade":{"buffs":{"biteback":9}}},
	{"id":"badger_lunge", "name":"Turn the Tables", "build":"Biteback", "rarity":"common", "cost":1, "damage":9, "buffs":{"biteback":5}, "upgrade":{"damage":13}},
	{"id":"badger_coil", "name":"Coiled Spring", "build":"Biteback", "rarity":"uncommon", "cost":2, "block":16, "buffs":{"biteback":10}, "upgrade":{"buffs":{"biteback":16}}},
	{"id":"badger_hook", "name":"Rising Hook", "build":"Biteback", "rarity":"common", "cost":1, "damage":8, "bonus_if":"biteback", "bonus_damage":7, "upgrade":{"bonus_damage":12}},
	{"id":"badger_leap", "name":"Flying Claws", "build":"Biteback", "rarity":"uncommon", "cost":1, "damage":7, "target":"all_enemies", "buffs":{"biteback":6}, "upgrade":{"damage":11}},
	{"id":"badger_cross", "name":"Crosscut", "build":"Biteback", "rarity":"uncommon", "cost":1, "damage":4, "hits":2, "buffs":{"biteback":3}, "upgrade":{"damage":6}},
	{"id":"badger_box", "name":"Stand and Fight", "build":"Biteback", "rarity":"common", "cost":1, "damage":8, "block":7, "upgrade":{"block":10}},
	{"id":"badger_brawl", "name":"Dust Brawl", "build":"Biteback", "rarity":"rare", "cost":2, "damage":15, "block":9, "buffs":{"biteback":10}, "upgrade":{"cost":1}},
	{"id":"badger_glare", "name":"Never Back Down", "build":"Biteback", "rarity":"rare", "cost":1, "power":true, "block":6, "buffs":{"tenacity":5}, "upgrade":{"buffs":{"tenacity":8}}},

	# Musk weakens attackers and opens them up to strikes.
	{"id":"badger_musk", "name":"Musk Spray", "build":"Musk", "rarity":"common", "cost":1, "damage":7, "debuffs":{"weak":1}, "upgrade":{"damage":10,"debuffs":{"weak":2}}},
	{"id":"badger_cloud", "name":"Choking Cloud", "build":"Musk", "rarity":"uncommon", "cost":1, "target":"all_enemies", "block":5, "debuffs":{"weak":2}, "draw":1, "upgrade":{"cost":0}},
	{"id":"badger_snarl", "name":"Face Down", "build":"Musk", "rarity":"common", "cost":1, "target":"enemy", "block":9, "debuffs":{"weak":1}, "upgrade":{"block":12}},
	{"id":"badger_swipe", "name":"Blind Swipe", "build":"Musk", "rarity":"common", "cost":1, "damage":8, "bonus_if":"weak", "bonus_damage":7, "upgrade":{"damage":12}},
	{"id":"badger_wind", "name":"Downwind", "build":"Musk", "rarity":"common", "cost":0, "target":"enemy", "block":5, "debuffs":{"weak":1}, "upgrade":{"draw":1}},
	{"id":"badger_flee", "name":"Scatter", "build":"Musk", "rarity":"uncommon", "cost":2, "damage":13, "target":"all_enemies", "debuffs":{"weak":2}, "upgrade":{"damage":18}},
	{"id":"badger_spit", "name":"In Your Eyes", "build":"Musk", "rarity":"uncommon", "cost":1, "target":"enemy", "block":6, "debuffs":{"vulnerable":2,"weak":1}, "upgrade":{"cost":0}},
	{"id":"badger_charge", "name":"Run Them Down", "build":"Musk", "rarity":"rare", "cost":2, "damage":17, "bonus_if":"weak", "bonus_damage":18, "upgrade":{"damage":25}},
	{"id":"badger_moon", "name":"Night Air", "build":"Musk", "rarity":"rare", "cost":1, "target":"all_enemies", "debuffs":{"weak":3,"vulnerable":2}, "exhaust":true, "upgrade":{"cost":0}},
	{"id":"badger_fang", "name":"Fang Breaker", "build":"Musk", "rarity":"uncommon", "cost":1, "damage":9, "debuffs":{"weak":1}, "buffs":{"biteback":5}, "upgrade":{"buffs":{"biteback":10}}},

	# Thick Hide builds up Artifact to stop hostile status effects.
	{"id":"badger_scrap", "name":"Slip the Snare", "build":"Thick Hide", "rarity":"common", "cost":0, "cleanse":true, "block":3, "exhaust":true, "upgrade":{"block":6}},
	{"id":"badger_roar", "name":"Fearless", "build":"Thick Hide", "rarity":"rare", "cost":1, "power":true, "buffs":{"strength":1,"artifact":1}, "upgrade":{"buffs":{"strength":2}}},
	{"id":"badger_hide", "name":"Loose Skin", "build":"Thick Hide", "rarity":"common", "cost":1, "block":8, "buffs":{"artifact":1}, "upgrade":{"block":11}},
	{"id":"badger_thorn", "name":"Thorn Breaker", "build":"Thick Hide", "rarity":"common", "cost":1, "damage":8, "buffs":{"artifact":1}, "upgrade":{"damage":12}},
	{"id":"badger_roll", "name":"Sting Reversal", "build":"Thick Hide", "rarity":"common", "cost":1, "damage":8, "bonus_if":"artifact", "bonus_damage":6, "upgrade":{"bonus_damage":10}},
	{"id":"badger_den", "name":"Deep Burrow", "build":"Thick Hide", "rarity":"uncommon", "cost":2, "block":14, "cleanse":true, "upgrade":{"block":19}},
	{"id":"badger_dash", "name":"Bolt Through", "build":"Thick Hide", "rarity":"uncommon", "cost":0, "damage":4, "bonus_if":"artifact", "bonus_damage":5, "upgrade":{"damage":7}},
	{"id":"badger_crush", "name":"Shake It Off", "build":"Thick Hide", "rarity":"uncommon", "cost":1, "damage":9, "cleanse":true, "exhaust":true, "upgrade":{"damage":14}},
	{"id":"badger_dawn", "name":"Still Standing", "build":"Thick Hide", "rarity":"uncommon", "cost":0, "draw":1, "buffs":{"artifact":1}, "exhaust":true, "upgrade":{"draw":2}},
	{"id":"badger_ward", "name":"Honey Ward", "build":"Thick Hide", "rarity":"rare", "cost":2, "power":true, "buffs":{"metallicize":3,"artifact":2}, "upgrade":{"cost":1}},
]
