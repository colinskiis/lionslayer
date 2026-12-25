extends RefCounted

# Only the first two cards in each row can be given to a deck. Generated
# cards and the later tree stages never enter shops, drafts or transformations.
const PAIRS := {
	"Kazi":["plains_charge","ivory_wall"], "Safi":["lantern_fox","firefly_path"],
	"Baro":["fault_line","basalt_keep"], "Nuru":["constellation","owls_reflection"],
	"Moyo":["tidal_rush","living_spring"], "Luma":["reed_strike","still_waters"],
	"Tamu":["eternal_garden","ancient_seed"], "Kito":["coal_cuirass","cinder_rain"],
	"Asha":["first_light","daybreak_dive"], "Roko":["great_forge","smiths_blow"],
	"Eli":["meteor_shower","aurora"], "Zuri":["rewrite_fate","second_sight"],
	"Nala":["watchtower","crown_sunder"]
}
const TREE := ["ancient_seed","young_sapling","ancient_tree","tree_of_life"]
const FLOWERS := ["garden_lotus","thorn_blossom","moonflower","golden_orchid"]
const STARS := ["solar_flare","lunar_veil","shooting_star"]
const WEAPONS := ["molten_hammer","obsidian_shield","tempered_blade"]
const FUTURES := ["fortune_thread","destiny_thread","rebirth_thread"]
const ART := "res://assets/art/cards/blessings.png"

static func register(cards: Dictionary) -> void:
	# Name, Energy, kind, mechanics. Target defaults to self or single enemy.
	var designs := [
		["Plains Charge",2,"attack",{"damage":13,"target":"all_enemies","buffs":{"strength":1}}],
		["Ivory Rampart",2,"skill",{"block":16,"buffs":{"artifact":1},"exhaust":true}],
		["Lantern Fox",2,"power",{"blessing_text":"Summon a fox. At turn end it hits the weakest enemy for 6."}],
		["Firefly Path",1,"skill",{"draw":3,"blessing_text":"The first card drawn this way costs 0 until played."}],
		["Fault Line",2,"attack",{"damage":16,"debuffs":{"vulnerable":2},"target":"all_enemies"}],
		["Basalt Keep",2,"power",{"buffs":{"metallicize":5,"thorns":3}}],
		["Constellation",3,"skill",{"summon":STARS,"picks":2,"exhaust":true,"blessing_text":"Create 3 free stars. Play any 2 this turn."}],
		["Owl’s Reflection",1,"skill",{"blessing_text":"Return the last discarded Attack to hand. It costs 0 until played.","exhaust":true}],
		["Tidal Rush",2,"attack",{"damage":18,"target":"all_enemies","blessing_text":"Heal 2 HP per enemy struck.","exhaust":true}],
		["Living Spring",2,"skill",{"buffs":{"regen":5},"block":10,"exhaust":true}],
		["Reed Strike",1,"attack",{"damage":12,"blessing_text":"Double damage if this is your first card this turn."}],
		["Perfect Stillness",1,"skill",{"block":9,"blessing_text":"If you end this turn without attacking, gain 2 Dexterity."}],
		["Garden of Eternity",3,"power",{"summon":FLOWERS,"blessing_text":"Each turn, grow a free flower. At most 2 healing flowers per fight."}],
		["Ancient Seed",1,"skill",{"block":6}],
		["Coal Cuirass",1,"power",{"blessing_text":"Whenever you Exhaust a card, gain 4 Block and hit all enemies for 4."}],
		["Cinder Rain",2,"attack",{"target":"all_enemies","damage":5,"hits":3,"debuffs":{"vulnerable":2}}],
		["First Light",0,"skill",{"draw":2,"gain_energy":2,"exhaust":true}],
		["Daybreak Dive",2,"attack",{"damage":8,"hits":3,"blessing_text":"On a kill, recover 2 Energy."}],
		["The Great Forge",3,"skill",{"summon":WEAPONS,"exhaust":true,"blessing_text":"Create 3 free weapons to use this turn."}],
		["Smith’s Blow",2,"attack",{"damage":12,"blessing_text":"Add your current Block to the damage."}],
		["Meteor Shower",4,"attack",{"target":"all_enemies","damage":13,"hits":3,"blessing_text":"Costs 1 less each turn this fight."}],
		["Aurora",2,"power",{"blessing_text":"On odd turns, double the first Skill. On even turns, double the first Attack."}],
		["Rewrite Fate",2,"skill",{"summon":FUTURES,"picks":1,"exhaust":true,"blessing_text":"Create 3 free futures. Play 1 this turn."}],
		["Second Sight",1,"skill",{"draw":2,"blessing_text":"Your next Power this fight costs 0.","exhaust":true}],
		["High Watch",2,"skill",{"block":14,"target":"all_enemies","debuffs":{"weak":2},"draw":1}],
		["Crown Sunder",3,"attack",{"damage":35,"debuffs":{"vulnerable":3},"blessing_text":"Destroy the target’s Block first."}]
	]
	var index := 0
	for giver in PAIRS:
		for id in PAIRS[giver]:
			var row: Array = designs[index]
			_add(cards,id,giver,index,row[0],row[1],row[2],row[3])
			index += 1
	for stage in 3:
		_add(cards,TREE[stage+1],"Tamu",27+stage,["Young Sapling","Ancient Tree","Tree of Life"][stage],1,"skill",
			{"block":[9,14,18][stage],"heal":[1,2,3][stage]})
	cards.tree_of_life.draw = 1
	# Tokens use a close-up of their own emblem on the card.
	var tokens := [
		["solar_flare","Solar Flare","attack",{"damage":24}],
		["lunar_veil","Lunar Veil","skill",{"block":22,"buffs":{"artifact":1}}],
		["shooting_star","Shooting Star","skill",{"draw":2,"gain_energy":1}],
		["molten_hammer","Molten Hammer","attack",{"damage":20,"debuffs":{"vulnerable":2}}],
		["obsidian_shield","Obsidian Shield","skill",{"block":18,"buffs":{"thorns":3}}],
		["tempered_blade","Tempered Blade","attack",{"damage":7,"hits":3}],
		["garden_lotus","Lotus","skill",{"heal":3}],
		["thorn_blossom","Thorn Blossom","attack",{"damage":10,"buffs":{"thorns":2}}],
		["moonflower","Moonflower","skill",{"block":8,"draw":1}],
		["golden_orchid","Golden Orchid","skill",{"buffs":{"strength":1}}],
		["fortune_thread","Fortune","skill",{"blessing_text":"Double your Block."}],
		["destiny_thread","Destiny","skill",{"blessing_text":"Triple the effects of your next Attack this fight."}],
		["rebirth_thread","Rebirth","skill",{"blessing_text":"Heal 25% of missing HP."}]
	]
	for row in tokens:
		var giver := "Nuru" if row[0] in STARS else ("Roko" if row[0] in WEAPONS else ("Zuri" if row[0] in FUTURES else "Tamu"))
		_add(cards,row[0],giver,-1,row[1],0,row[2],row[3])
		cards[row[0]].merge({"token_icon":row[0],"ethereal":true,"exhaust":true})

static func _add(cards: Dictionary, id: String, giver: String, tile: int, title: String, cost: int, kind: String, effects: Dictionary) -> void:
	assert(not cards.has(id), id)
	var card := {"id":id,"name":title,"hero":"blessing","giver":giver,"type":kind,
		"rarity":"legendary" if tile >= 0 else "special","cost":cost,
		"target":"enemy" if kind == "attack" else "self","art":ART,"tile":tile}
	card.merge(effects,true)
	cards[id] = card

static func text(card: Dictionary) -> String:
	var prefix := "Opening hand. " if card.get("opening",false) else ""
	var stage := TREE.find(card.get("id",""))
	if stage >= 0 and stage < TREE.size()-1:
		return prefix + "Evolves after %d more plays." % (5 - int(card.get("growth",0)))
	return prefix + str(card.get("blessing_text",""))

# Rebuild from trusted definitions, then apply the same permanent changes for
# solo saves, LAN transfers, later upgrades and a seed changing form.
const MODS := ["damage","block","draw","cost","heal","hits"]
static func pack(card: Dictionary) -> Dictionary:
	var data := {"id":card.id,"upgraded":card.get("upgraded",false)}
	for key in ["growth","etch","masterwork","opening","burnout"]:
		if card.has(key):
			data[key] = card[key]
	return data

static func restore(data: Dictionary) -> Dictionary:
	var card := GameData.make_card_instance(data.id, bool(data.get("upgraded",false)))
	if data.has("growth"):
		card.growth = clampi(int(data.growth),0,4)
	if data.get("opening",false): card.opening = true
	if data.get("burnout",false):
		card.burnout = true
		card.exhaust = true
	if data.get("masterwork",false):
		card.masterwork = true
	if data.get("etch") is Dictionary:
		for key in MODS:
			if data.etch.has(key) and (data.etch[key] is float or data.etch[key] is int):
				etch(card,key,clampi(int(data.etch[key]),-4 if key == "cost" else 0,60))
	return card

static func etch(card: Dictionary, key: String, amount: int) -> void:
	if not card.has("etch"):
		card.etch = {}
	card.etch[key] = int(card.etch.get(key,0)) + amount
	card[key] = maxi(0,int(card.get(key,0))+amount)

static func grow(fight, card: Dictionary) -> void:
	var stage := TREE.find(card.id)
	if stage < 0 or stage >= TREE.size()-1 or not card.has("seed_index"):
		return
	var original: Dictionary = fight.run_state.deck[card.seed_index]
	original.growth = int(original.get("growth",0)) + 1
	card.growth = original.growth
	if original.growth < 5:
		return
	var data := pack(original)
	data.erase("growth")
	data.id = TREE[stage+1]
	var next := restore(data)
	fight.run_state.deck[card.seed_index] = next
	var pos: int = card.seed_index
	card.clear()
	card.merge(next.duplicate(true))
	card.seed_index = pos
	if not fight.secondary: Compendium.mark_card(card.id)
	fight.player_view.spawn_floating_text(card.name, UITheme.COL_GOLD)
