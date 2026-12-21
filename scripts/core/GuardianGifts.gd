extends RefCounted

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
	var pool := relic_ids("guardian")
	var offers := []
	for i in mini(3, pool.size()):
		offers.append({"relic":_take(pool)})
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
