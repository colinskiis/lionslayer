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

# Title, rules, target count, relic granted when the edit is confirmed.
const EDITS := {
	"light":["Travel Light","Remove 2 starter cards of your choice.",2,"travel_light"],
	"carve":["Ivory Carving","Upgrade a card. Gain Ivory Heart (+1 Max HP and heal 1 per win).",1,"ivory_heart"],
	"pack":["Pack at Dusk","Remove a starter. Gain Last Watch (draw 2 more every fourth turn).",1,"sands_of_time"],
	"scout":["Scout Ahead","Choose a card to always draw in your opening hand.",1,"scout_ahead"],
	"stone":["Stonecarving","Permanently add 5 Block to a playable card.",1,"stonecarving"],
	"echo":["Canyon Echo","Duplicate a Skill. Upgrade the copy if possible.",1,"canyon_echo"],
	"rewrite":["Read the Stars","Replace a card with your choice of 3 rare cards.",1,"read_the_stars"],
	"prophecy":["Written in Stars","Choose an Attack to also draw a card.",1,"written_in_stars"],
	"wash":["Wash Away","Remove a card. Gain 6 Max HP and heal 6.",1,"wash_away"],
	"tide":["High Tide","Give a Skill +4 Block. Also receive Torrent Stone, which grants 10 Block and 1 Energy on turn 3.",1,"torrent_stone"],
	"purify":["Still Waters","Remove any 2 cards, including Curses.",2,"still_waters"],
	"poise":["Silent Wing","Reduce a Skill’s Energy cost by 1 permanently.",1,"silent_wing"],
	"prune":["Prune and Grow","Remove one card, then upgrade a different card.",2,"prune_and_grow"],
	"graft":["Grafting","Give a Skill 2 healing and Exhaust.",1,"grafting"],
	"feed":["Feed the Fire","Destroy one card. Give a different Attack +6 damage per hit.",2,"feed_the_fire"],
	"temper":["White Heat","An Attack costs 1 less and gains 4 damage per hit, but Exhausts.",1,"white_heat"],
	"rebirth":["Rise Again","Replace a card with one of 3 upgraded rare cards.",1,"rise_again"],
	"flight":["First Flight","Upgrade a card. Gain Sunbird Nectar (+1 Dexterity and 1 opening Energy).",1,"sun_nectar"],
	"master":["Masterwork","Improve an upgraded card again. Enhance its damage, Block, cost or draw.",1,"masterwork"],
	"hone":["Twin Hammers","Upgrade 2 cards of your choice.",2,"twin_hammers"],
	"orbit":["Twin Moons","Duplicate any non-companion card. Both copies cost 1 less, down to 0.",1,"twin_moons"],
	"eclipse":["Darkest Hour","Remove a card. Gain Eclipse Seal (+3 Strength and +2 Dexterity against bosses).",1,"eclipse_seal"],
	"destiny":["Change Your Destiny","Transform 3 chosen cards into different random upgraded cards.",3,"change_your_destiny"],
	"unwind":["Unravel","Remove up to 3 Curses or starter cards. Choose at least 1.",3,"unravel"],
	"prepare":["Battle Plan","Choose 2 cards to always draw in your opening hand.",2,"battle_plan"],
	"guard":["Tower Guard","Upgrade a card. Also receive Watchtower Aegis, which grants 12 Block and 1 Artifact every fight.",1,"rhino_aegis"]
}

# Boons are persistent HUD badges. Trials award their relic only after
# their goal is met. The countdown is saved with the player's other counters.
const BOONS := {
	"hidden_path":["Hidden Path","Reveal whether the next mystery is a chest. The party may cross to any next-row room once per act.","trail_star"],
	"river_life":["River of Life","Give up 10 Max HP. Heal 2 HP at the start of each of your first 5 turns.","spring_gourd"],
	"phoenix":["Phoenix Rising","Once per run, survive lethal combat damage with 30% Max HP.","burning_hooves"],
	"kings_weakness":["The King’s Weakness","Choose a weakness for both phases of the Emperor. Different party choices stack.","emperors_bane"],
	"quill_trial":["Three Readings","Play a Skill and win the fight. Do this 3 times.\nDraw 2 extra cards on turn 1. Gain Amethyst Quill (draw 1 on your first Power each turn).","amethyst_quill"],
	"reed_trial":["Patient Hunter","Win 2 fights without losing HP on turn 1.\nGain 1 starting Strength and Reed Flute (2 Dexterity on your first Skill each fight).","reed_flute"],
	"lily_trial":["Deep Roots","Win 3 fights with at least 5 Block remaining.\nGain 15 Max HP and Moon Lily (3 Regen at the start of each fight).","moon_lily"],
	"scale_trial":["Trial by Fire","Play 3 Attacks in one turn and win the fight. Do this twice.\nGain 2 starting Thorns and Coal Scale (8 Block on your first Power each turn).","coal_scale"],
	"sky_trial":["Count the Stars","Play 5 cards in one turn and win the fight. Do this twice.\nStart each fight with 2 extra Energy.","comet_pendant"]
}
const TRIALS := {"quill_trial":3,"reed_trial":2,"lily_trial":3,"scale_trial":2,"sky_trial":2}
const WEAKNESSES := ["Reduce Max HP by 15%","Reduce each hit by 4 damage","Start with 4 Vulnerable"]

# Each item in a pair grants the corresponding legendary in Cards.PAIRS.
const LEGENDARY_RELICS := {
	"Kazi":["Plains Drum","Ivory Shield"],
	"Safi":["Foxfire Charm","Firefly Jar"],
	"Baro":["Split Geode","Basalt Keystone"],
	"Nuru":["Star Map","Moonlit Mirror"],
	"Moyo":["Tide Pearl","Wellspring Flask"],
	"Luma":["Reed Spear","Stillwater Bell"],
	"Tamu":["Evergreen Wreath","Ancient Seedpod"],
	"Kito":["Cinder Plate","Ember Brazier"],
	"Asha":["Dawn Prism","Sunbird Pinion"],
	"Roko":["Forge Bellows","Smith’s Anvil"],
	"Eli":["Meteor Shard","Aurora Crown"],
	"Zuri":["Fate Loom","Silken Veil"],
	"Nala":["Lookout Lens","Broken Crown"]
}

static func register(relics: Dictionary, cards: Dictionary) -> void:
	for giver in POOLS:
		var template: Dictionary = relics[POOLS[giver][0][0]]
		for edit in POOLS[giver][1]:
			var effect: Array = EDITS[edit]
			var rid: String = effect[3]
			# Six gifts already grant an ongoing relic alongside the deck change.
			if relics.has(rid): continue
			relics[rid] = {"id":rid, "name":effect[0], "desc":"On pickup, " + effect[1].left(1).to_lower() + effect[1].substr(1),
				"giver":giver, "guardian":template.guardian, "color":template.color, "rarity":"guardian", "edit":edit}
		for i in Cards.PAIRS[giver].size():
			var card_id: String = Cards.PAIRS[giver][i]
			var rid := "gift_" + card_id
			UITheme.gift_cards[rid] = cards[card_id]
			relics[rid] = {"id":rid, "name":LEGENDARY_RELICS[giver][i], "desc":"On pickup, add %s to your deck." % cards[card_id].name,
				"giver":giver, "guardian":template.guardian, "color":template.color, "rarity":"guardian", "grants_card":card_id}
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
			item.rules += " Also receive Dawn Dial, which grants 1 extra Energy on turn 1."
		if id == "ancient_footprints":
			item.bonus = "trail_satchel"
			item.rules += " Also receive Trail Satchel, which draws 2 extra cards on turn 1."
		result.append(item)
	for id in spec[1]:
		var row: Array = EDITS[id]
		result.append({"edit":id,"id":id,"kind":"Deck","name":row[0],"rules":row[1],
			"bonus":row[3],"icon_cat":"relics","icon_id":row[3]})
	for id in Cards.PAIRS[giver]:
		var rid := "gift_" + str(id)
		var relic: Dictionary = GameData.RELICS[rid]
		result.append({"card":id,"id":id,"relic":rid,"kind":"Legendary","name":relic.name,
			"rules":relic.desc,"icon_cat":"relics","icon_id":rid})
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

# Upgrade pre-relic blessing saves in place, keeping the original replacement draw.
static func restore_offers(saved: Array, giver: String) -> Array:
	if saved.is_empty(): return []
	var result := saved.duplicate(true)
	for item in catalog(giver):
		for opt in result:
			if opt.get("id") != item.id or not opt.has("kind"): continue
			var old_edit: bool = item.has("edit") and opt.get("edit") == item.id and not opt.has("bonus")
			var old_card: bool = item.has("card") and opt.get("card") == item.id and not opt.has("relic")
			if old_edit or old_card:
				opt.merge(item, true)
			elif item.id in TRIALS or item.id in ["tide", "guard", "ancient_footprints", "tusk_charm"]:
				# Keep the saved choices and targets, but update their reward explanations.
				for field in ["rules", "label", "tip"]: opt[field] = item[field]
	return result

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
		if opt.has("bonus") and not RunState.can_offer_relic(opt.bonus, "blessing", giver): return false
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
	var gain := (int(g.has("draft")) + int(g.has("curse"))) * RunState.living_deck_gain()
	if gain > 0:
		text.append("+%d HP and Max HP from Living Deck" % gain)
	g.id = str(g.name).to_snake_case().replace("’", "").replace("'", "")
	g.label = g.name + "  ·  " + "  ·  ".join(text)
	g.tip = g.label
