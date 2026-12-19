extends RefCounted

# Six signature relics per act live in GameData alongside all other relics.
# Each guardian also has three trades, three deck gifts and three provisions.
const POOLS := [
	[
		{"name":"Family Heirloom", "rarity":"common"},
		{"name":"Tusker's Bargain", "rarity":"uncommon", "hurt":8},
		{"name":"Ivory Oath", "rarity":"rare", "curse":true},
		{"name":"First Lesson", "upgrade":1, "gold":40},
		{"name":"Shed the Past", "remove":1},
		{"name":"Ancient Technique", "draft":"rare"},
		{"name":"Deep Roots", "life":10},
		{"name":"Savanna Tribute", "gold":100},
		{"name":"Trail Rations", "potions":2, "life":4},
	], [
		{"name":"Echo of Dawn", "rarity":"common", "upgrade":1},
		{"name":"Veiled Fortune", "rarity":"rare", "price":75},
		{"name":"Oracle's Debt", "rarity":"boss", "curse":true},
		{"name":"Rewrite Fate", "transform":1, "gold":60},
		{"name":"Twin Visions", "upgrade":2},
		{"name":"Secret Scroll", "draft":"uncommon", "plus":true},
		{"name":"Canyon Cache", "gold":145},
		{"name":"Second Sight", "potions":1, "gold":75},
		{"name":"Long Life", "life":14, "price":40},
	], [
		{"name":"River Treasure", "rarity":"uncommon"},
		{"name":"Sunken Toll", "rarity":"rare", "hurt":14},
		{"name":"Medicinal Moss", "rarity":"common", "life":6},
		{"name":"Clean Water", "cleanse":true, "life":5},
		{"name":"Reed School", "draft":"rare", "life":4},
		{"name":"Molt", "remove":1, "potions":1},
		{"name":"Spring of Renewal", "life":12},
		{"name":"Moonlit Harvest", "potions":2, "gold":80},
		{"name":"Pearl Diver", "gold":200, "hurt":10},
	], [
		{"name":"Smoke Offering", "rarity":"rare", "price":60},
		{"name":"Burning Pact", "rarity":"boss", "hurt":20},
		{"name":"Bronze Tribute", "rarity":"uncommon", "gold":45},
		{"name":"Tempered Steel", "upgrade":3, "hurt":10},
		{"name":"Charge", "draft":"rare", "plus":true, "hurt":6},
		{"name":"Ash and Ember", "remove":1, "upgrade":1},
		{"name":"Stampede", "life":8, "gold":80},
		{"name":"War Chest", "gold":250, "hurt":12},
		{"name":"Firewater", "potions":2, "life":8},
	], [
		{"name":"Final Tribute", "rarity":"rare"},
		{"name":"Crown of Thorns", "rarity":"boss", "curse":true, "life":6},
		{"name":"Citadel Armoury", "rarity":"uncommon", "upgrade":2},
		{"name":"Mastery", "draft":"rare", "plus":true},
		{"name":"Final Polish", "upgrade":3},
		{"name":"Travel Light", "remove":2},
		{"name":"Royal Guard", "life":16},
		{"name":"Siege Stores", "potions":2, "gold":120},
		{"name":"Emperor's Treasury", "gold":225},
	],
]

static func eligible(g: Dictionary) -> bool:
	if g.get("gold", 0) and RunState.has_relic("shackled_mane"):
		return false
	if g.get("price", 0) > RunState.gold or g.get("hurt", 0) >= RunState.hp:
		return false
	if g.get("potions", 0) + RunState.potions.size() > RunState.max_potions:
		return false
	if g.has("cleanse") and not RunState.deck.any(func(c): return c.type == "curse"):
		return false
	var starters := int(g.get("remove", g.get("transform", 0)))
	if starters and RunState.deck.filter(func(c): return c.rarity == "starter").size() < starters:
		return false
	if g.has("upgrade"):
		var available := RunState.deck.filter(func(c): return c.has("upgrade") and not c.get("upgraded", false))
		if available.size() < int(g.upgrade) + starters:
			return false
	return true

static func relic_ids(rarity: String) -> Array:
	var ids := []
	for rid in GameData.RELICS:
		var relic: Dictionary = GameData.RELICS[rid]
		if relic.rarity != rarity or not RunState.can_offer_relic(rid):
			continue
		if rarity == "guardian" and relic.guardian != RunState.act_index:
			continue
		if RunState.energy_capped() and rid in RunState.ENERGY_RELICS:
			continue
		if rid == "golden_seed" and RunState.has_relic("shackled_mane"):
			continue
		ids.append(rid)
	return ids

static func _take(pool: Array) -> Variant:
	return pool.pop_at(RunState.rng.randi_range(0, pool.size() - 1))

static func roll() -> Array:
	var roll_pct := RunState.rng.randi_range(0, 99)
	var target := 1 if roll_pct < 20 else (2 if roll_pct < 90 else 3)
	var signature := relic_ids("guardian")
	var extras := []
	var ordinary := []
	for spec in POOLS[RunState.act_index]:
		if not eligible(spec):
			continue
		var gift: Dictionary = spec.duplicate()
		if gift.has("rarity"):
			var possible := relic_ids(gift.rarity)
			if possible.is_empty():
				continue
			gift.relic = _take(possible)
			extras.append(gift)
		else:
			ordinary.append(gift)
	var offers := []
	while offers.size() < target:
		if not signature.is_empty() and (offers.is_empty() or extras.is_empty() or RunState.rng.randf() < 0.5):
			offers.append({"relic":_take(signature)})
		elif not extras.is_empty():
			offers.append(_take(extras))
		else:
			break
	while offers.size() < 3 and not ordinary.is_empty():
		offers.append(_take(ordinary))
	while offers.size() < 3 and not signature.is_empty():
		offers.append({"relic":_take(signature)})
	for offer in offers:
		describe(offer)
	return offers

static func describe(g: Dictionary) -> void:
	var text := PackedStringArray()
	g.icon_cat = "ui"
	g.icon_id = "deck"
	if g.has("relic"):
		var relic: Dictionary = GameData.RELICS[g.relic]
		g.icon_cat = "relics"
		g.icon_id = g.relic
		g.name = g.get("name", relic.name)
		text.append(relic.desc if g.name == relic.name else relic.name + " · " + relic.desc)
	if g.has("curse"): text.append("Gain Injury")
	if g.has("hurt"): text.append("Lose %d HP" % g.hurt)
	if g.has("price"): text.append("Pay %d Gold" % g.price)
	if g.has("remove"): text.append("Remove %d starter %s" % [g.remove, "card" if g.remove == 1 else "cards"])
	if g.has("transform"): text.append("Transform a starter card")
	if g.has("cleanse"): text.append("Remove a Curse")
	if g.has("upgrade"): text.append("Upgrade %d random %s" % [g.upgrade, "card" if g.upgrade == 1 else "cards"])
	if g.has("draft"):
		text.append("Choose 1 of 3 %s%s cards" % ["upgraded " if g.has("plus") else "", g.draft])
	if g.has("life"): text.append("+%d Max HP" % g.life)
	if g.has("gold"): text.append("+%d Gold" % g.gold)
	if g.has("potions"): text.append("Gain %d random %s" % [g.potions, "potion" if g.potions == 1 else "potions"])
	if not g.has("relic"):
		if g.has("potions"):
			g.icon_cat = "potions"
			g.icon_id = "healing_brew"
		elif g.has("upgrade"): g.icon_id = "smith"
		elif g.has("life"): g.icon_id = "heart"
		elif g.has("gold"): g.icon_id = "gold"
	if RunState.has_relic("living_deck"):
		var gain: int = (int(g.has("draft")) + int(g.has("curse"))) * GameData.RELICS.living_deck.card_hp
		if gain > 0:
			text.append("+%d HP and Max HP from Living Deck" % gain)
	g.id = str(g.name).to_snake_case().replace("’", "").replace("'", "")
	g.label = g.name + "  ·  " + "  ·  ".join(text)
	g.tip = g.label
