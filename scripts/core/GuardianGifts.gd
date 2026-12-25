extends RefCounted

static func relic_ids(rarity: String, giver := "") -> Array:
	var ids := []
	for rid in GameData.RELICS:
		var relic: Dictionary = GameData.RELICS[rid]
		if relic.rarity != rarity or not RunState.can_offer_relic(rid, "blessing", giver):
			continue
		if RunState.energy_capped() and rid in RunState.ENERGY_RELICS:
			continue
		if rid == "golden_seed" and RunState.has_relic("shackled_mane"):
			continue
		ids.append(rid)
	return ids

static func _take(pool: Array) -> Variant:
	return pool.pop_at(RunState.rng.randi_range(0, pool.size() - 1))

const Cards = preload("res://scripts/core/BlessingCards.gd")

# Three permanent choices, two changes to the deck and a signature gift.
# The two legendary cards come from Cards.PAIRS. Keep the old relic IDs
# (including ones earned alongside an edit) for existing runs.
const POOLS := {
	"Kazi":[["tusk_charm","ancient_footprints","golden_seed"],["light","carve"],"cursed_fang"],
	"Safi":[["moon_lantern","foxfire_wick","trail_star"],["pack","scout"],"hidden_path"],
	"Baro":[["granite_hoof","crag_hammer","echo_shell"],["stone","echo"],"obsidian_crown"],
	"Nuru":[["oracle_eye","oracles_mirror","falling_star"],["rewrite","prophecy"],"quill_trial"],
	"Moyo":[["river_shell","spring_gourd","sacred_bark_idol"],["wash","tide"],"river_life"],
	"Luma":[["heron_feather","marsh_light","moonlit_reed"],["purify","poise"],"reed_trial"],
	"Tamu":[["mangrove_roots","jade_shell","lotus_pearl"],["prune","graft"],"lily_trial"],
	"Kito":[["ember_heart","cinder_crown","live_coal"],["feed","temper"],"scale_trial"],
	"Asha":[["dawn_feather","burning_hooves","stampede_horn"],["rebirth","flight"],"phoenix"],
	"Roko":[["bronze_horns","molten_anvil","heart_of_the_herd"],["master","hone"],"shackled_mane"],
	"Eli":[["comet_pendant","sun_star","sunstone_amulet"],["orbit","eclipse"],"sky_trial"],
	"Zuri":[["royal_plume","silk_spindle","last_stand"],["destiny","unwind"],"bloodmoon_idol"],
	"Nala":[["horizon_lens","iron_gate","emperors_bane"],["prepare","guard"],"kings_weakness"]
}

# Title, rules, target count, optional relic granted when the edit is confirmed.
const EDITS := {
	"light":["Travel Light","Remove 2 starter cards of your choice.",2],
	"carve":["Ivory Carving","Upgrade a card. Gain Ivory Heart (+1 Max HP and heal 1 per win).",1,"ivory_heart"],
	"pack":["Pack at Dusk","Remove a starter. Gain Last Watch (draw 2 more every fourth turn).",1,"sands_of_time"],
	"scout":["Scout Ahead","Choose a card to always draw in your opening hand.",1],
	"stone":["Stonecarving","Permanently add 5 Block to a playable card.",1],
	"echo":["Canyon Echo","Duplicate a Skill. Upgrade the copy if possible.",1],
	"rewrite":["Read the Stars","Replace a card with your choice of 3 rare cards.",1],
	"prophecy":["Written in Stars","Choose an Attack to also draw a card.",1],
	"wash":["Wash Away","Remove a card. Gain 6 Max HP and heal 6.",1],
	"tide":["High Tide","Give a Skill +4 Block. Torrent Stone grants 10 Block and 1 Energy on turn 3.",1,"torrent_stone"],
	"purify":["Still Waters","Remove any 2 cards, including Curses.",2],
	"poise":["Silent Wing","Reduce a Skill’s Energy cost by 1 permanently.",1],
	"prune":["Prune and Grow","Remove one card, then upgrade a different card.",2],
	"graft":["Grafting","Give a Skill 2 healing and Exhaust.",1],
	"feed":["Feed the Fire","Destroy one card. Give a different Attack +6 damage per hit.",2],
	"temper":["White Heat","An Attack costs 1 less and gains 4 damage per hit, but Exhausts.",1],
	"rebirth":["Rise Again","Replace a card with one of 3 upgraded rare cards.",1],
	"flight":["First Flight","Upgrade a card. Gain Sunbird Nectar (+1 Dexterity and 1 opening Energy).",1,"sun_nectar"],
	"master":["Masterwork","Improve an upgraded card again. Enhance its damage, Block, cost or draw.",1],
	"hone":["Twin Hammers","Upgrade 2 cards of your choice.",2],
	"orbit":["Twin Moons","Duplicate any non-companion card. Both copies cost 1 less.",1],
	"eclipse":["Darkest Hour","Remove a card. Gain Eclipse Seal (+3 Strength and +2 Dexterity against bosses).",1,"eclipse_seal"],
	"destiny":["Change Your Destiny","Transform 3 chosen cards into different random upgraded cards.",3],
	"unwind":["Unravel","Remove up to 3 Curses or starter cards. Choose at least 1.",3],
	"prepare":["Battle Plan","Choose 2 cards to always draw in your opening hand.",2],
	"guard":["Tower Guard","Upgrade a card. Watchtower Aegis grants 12 Block and 1 Artifact every fight.",1,"rhino_aegis"]
}

# Boons are persistent HUD badges. Trials award their relic only after
# their goal is met. The countdown is saved with the player's other counters.
const BOONS := {
	"hidden_path":["Hidden Path","Reveal whether the next mystery is a chest. The party may cross to any next-row room once per act.","trail_star"],
	"river_life":["River of Life","Give up 10 Max HP. Heal 2 HP at the start of each of your first 5 turns.","spring_gourd"],
	"phoenix":["Phoenix Rising","Once per run, survive lethal combat damage with 30% Max HP.","burning_hooves"],
	"kings_weakness":["The King’s Weakness","Choose a weakness for both phases of the Emperor. Different party choices stack.","emperors_bane"],
	"quill_trial":["Three Readings","Win 3 fights after playing a Skill. Earn Amethyst Quill and 2 opening draws every fight.","amethyst_quill"],
	"reed_trial":["Patient Hunter","Win 2 fights without losing HP on turn 1. Earn Reed Flute and 1 permanent starting Strength.","reed_flute"],
	"lily_trial":["Deep Roots","End 3 fights with at least 5 Block. Earn Moon Lily and 15 Max HP.","moon_lily"],
	"scale_trial":["Trial by Fire","Win 2 fights after playing 3 Attacks in one turn. Earn Coal Scale and 2 starting Thorns.","coal_scale"],
	"sky_trial":["Count the Stars","Win 2 fights after playing 5 cards in one turn. Start every fight with 2 extra Energy.","comet_pendant"]
}
const TRIALS := {"quill_trial":3,"reed_trial":2,"lily_trial":3,"scale_trial":2,"sky_trial":2}
const WEAKNESSES := ["Reduce Max HP by 15%","Reduce each hit by 4 damage","Start with 4 Vulnerable"]

static func register(relics: Dictionary) -> void:
	for giver in POOLS:
		var id: String = POOLS[giver][2]
		if not BOONS.has(id): continue
		var row: Array = BOONS[id]
		var source: Dictionary = relics[row[2]]
		relics[id] = {"id":id,"name":row[0],"desc":row[1],"giver":giver,
			"guardian":source.guardian,"color":source.color,"rarity":"guardian"}

static func catalog(giver: String) -> Array:
	var spec: Array = POOLS[giver]
	var result := []
	for id in spec[0] + [spec[2]]:
		var relic: Dictionary = GameData.RELICS[id]
		var kind := "Relic"
		if id in RunState.ENERGY_RELICS or id == "river_life": kind = "Bargain"
		elif TRIALS.has(id): kind = "Trial"
		elif BOONS.has(id): kind = "Boon"
		var item := {"relic":id,"id":id,"kind":kind,"name":relic.name,"rules":relic.desc,"icon_cat":"relics","icon_id":id}
		if id == "tusk_charm":
			item.bonus = "dawn_dial"
			item.rules += " Also gain 1 opening Energy from Dawn Dial."
		if id == "ancient_footprints":
			item.bonus = "trail_satchel"
			item.rules += " Trail Satchel adds 2 opening cards."
		result.append(item)
	for id in spec[1]:
		var row: Array = EDITS[id]
		var item := {"edit":id,"id":id,"kind":"Deck","name":row[0],"rules":row[1],"icon_cat":"ui","icon_id":"smith" if id in ["master","hone","temper","carve"] else "deck"}
		if row.size() > 3:
			item.bonus = row[3]
			item.icon_cat = "relics"
			item.icon_id = row[3]
		result.append(item)
	for id in Cards.PAIRS[giver]:
		var card: Dictionary = GameData.CARDS[id]
		var rules := "%d Energy · %s" % [card.cost,GameData.get_card_description(card)]
		result.append({"card":id,"id":id,"kind":"Legendary","name":card.name,"rules":rules,"icon_cat":"ui","icon_id":"deck"})
	for opt in result:
		opt.label = opt.name + "  ·  " + opt.rules
		opt.tip = opt.label
	return result

static func eligible(opt: Dictionary, ids: Array) -> bool:
	if opt.has("relic") and opt.relic not in ids: return false
	if opt.has("bonus") and opt.bonus not in ids: return false
	if opt.get("id") == "river_life" and RunState.max_hp <= 10: return false
	if opt.has("edit"): return Edits.possible(opt.edit,EDITS[opt.edit][2])
	return true

const Edits = preload("res://scripts/core/BlessingEdits.gd")

# Preserve the saved roll (including rare card choices) only for its own giver.
static func matches_giver(offers: Array, giver: String) -> bool:
	var pool := {}
	for item in catalog(giver):
		pool[item.id] = item
	for opt in offers:
		if not opt.has("kind"):
			# Legacy relic offers used display names as IDs and may have a cost.
			var relic: String = opt.get("relic", "")
			if not GameData.RELICS.has(relic) or GameData.RELICS[relic].get("giver") != giver:
				return false
		else:
			var expected: Dictionary = pool.get(opt.get("id"), {})
			if expected.is_empty(): return false
			for field in ["card", "edit", "relic", "bonus"]:
				if opt.get(field) != expected.get(field): return false
		if opt.has("relic") and not RunState.can_offer_relic(opt.relic, "blessing", giver):
			return false
	return true

static func roll(giver: String) -> Array:
	var ids := relic_ids("guardian",giver)
	var pool := catalog(giver).filter(func(opt): return eligible(opt,ids))
	var offers := []
	while offers.size() < 3 and not pool.is_empty():
		if offers.size() == 2 and offers[0].kind == offers[1].kind:
			var alternatives := pool.filter(func(opt): return opt.kind != offers[0].kind)
			if not alternatives.is_empty(): pool = alternatives
		offers.append(_take(pool))
	for opt in offers:
		if opt.id in ["rewrite","rebirth"]:
			opt.rare_ids = Edits.choices(opt.id)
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
