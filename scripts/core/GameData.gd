extends Node

# Central database for Lion Slayer: Heroes, Cards, Enemies, Encounters, Relics, Potions, Events, and Acts.

const ART_BG := "res://assets/art/backgrounds/"
const ART_HERO := "res://assets/art/heroes/"
const ART_ENEMY := "res://assets/art/enemies/"
const ART_CARD := "res://assets/art/cards/"
const COMBO_HIT_BONUS := 4
const PACK_DAMAGE := {"pack_burst": 3, "alpha_pack_burst": 5}
const TUSK_HP_LOSS := 9

var HEROES: Dictionary = {}
var CARDS: Dictionary = {}
var ENEMIES: Dictionary = {}
var ENCOUNTERS: Dictionary = {}
var RELICS: Dictionary = {}
var POTIONS: Dictionary = {}
var EVENTS: Array = []
var ACTS: Array = []

func _ready() -> void:
	_init_acts()
	_init_heroes()
	_init_cards()
	preload("res://scripts/core/PythonCards.gd").register(CARDS)
	preload("res://scripts/core/BadgerCards.gd").register(CARDS)
	preload("res://scripts/core/CardExpansion.gd").register(CARDS)
	_init_enemies()
	_init_encounters()
	_init_relics()
	_init_slash()
	preload("res://scripts/core/BlessingCards.gd").register(CARDS)
	preload("res://scripts/core/GuardianGifts.gd").register(RELICS, CARDS)
	_init_potions()
	_init_events()

func _init_acts() -> void:
	ACTS = [
		{
			"index": 0,
			"name": "Act I: Sunlit Savanna",
			"subtitle": "Acacia Plains of the Outer Pride",
			"bg": ART_BG + "act1_savanna.png",
			"accent": Color(0.92, 0.65, 0.25),
			"boss_encounter": "act1_boss",
		},
		{
			"index": 1,
			"name": "Act II: Twilight Canyon",
			"subtitle": "Red Gorge of the Shadow Cats",
			"bg": ART_BG + "act2_canyon.png",
			"accent": Color(0.78, 0.32, 0.48),
			"boss_encounter": "act2_boss",
		},
		{
			"index": 2,
			"name": "Act III: Moonlit Mangroves",
			"subtitle": "Drowned Trails of the Emerald Court",
			"bg": ART_BG + "mangroves.png",
			"accent": Color("59d8ae"),
			"boss_encounter": "act3_boss",
		},
		{
			"index": 3,
			"name": "Act IV: The Ashen Stair",
			"subtitle": "The Climb to the Ember Gate",
			"bg": ART_BG + "ashen_stair.png",
			"accent": Color("ff9870"),
			"boss_encounter": "act4_boss",
		},
		{
			"index": 4,
			"name": "Act V: Pride Citadel",
			"subtitle": "Bloodmoon Throne of the Lion Emperor",
			"bg": ART_BG + "act3_citadel.png",
			"accent": Color(0.88, 0.24, 0.22),
			"boss_encounter": "act5_boss",
		},
	]

func _starter_deck(strike: String, defend: String, first: String, second: String) -> Array:
	return [strike, strike, strike, strike, defend, defend, defend, defend, first, second]

func _init_heroes() -> void:
	HEROES = {
		"tiger": {
			"id": "tiger",
			"name": "Bengal Ravager",
			"species": "Tiger",
			"title": "Ferocious Striker",
			"max_hp": 80,
			"energy": 3,
			"gold": 99,
			"starter_relic": "savage_fang",
			"sprite": ART_HERO + "hero_tiger.png",
			"accent": Color(0.95, 0.52, 0.16),
			"description": "Strike the same enemy again this turn to activate Combo. Use Prowl to turn Skills into cheaper Attacks. Exploit Vulnerable for crushing blows.",
			"starter_deck": _starter_deck("tiger_strike", "tiger_defend", "rending_claw", "tiger_boulder_lift")
		},
		"chimp": {
			"id": "chimp",
			"name": "Canopy Trickster",
			"species": "Chimpanzee",
			"title": "Cunning Rogue",
			"max_hp": 70,
			"energy": 3,
			"gold": 99,
			"starter_relic": "jungle_charm",
			"sprite": ART_HERO + "hero_chimp.png",
			"accent": Color(0.28, 0.80, 0.46),
			"description": "Climb to dodge attacks, carve Bone Shivs, or discard cards for bonuses.",
			"starter_deck": _starter_deck("chimp_strike", "chimp_defend", "thorny_vines", "venom_dart")
		},
		"eagle": {
			"id": "eagle",
			"name": "Sky Talon",
			"species": "Eagle",
			"title": "Aerial Tactician",
			"max_hp": 74,
			"energy": 3,
			"gold": 99,
			"starter_relic": "storm_plume",
			"sprite": ART_HERO + "hero_eagle.png",
			"accent": Color(0.30, 0.74, 0.98),
			"description": "Build Soar for a diving strike, cycle through cheap cards, or set up the top of your draw pile.",
			"starter_deck": _starter_deck("eagle_strike", "eagle_defend", "sky_dive", "updraft")
		},
		"shark": {
			"id": "shark",
			"name": "Tidebreaker",
			"species": "Shark",
			"title": "Abyssal Predator",
			"max_hp": 84,
			"energy": 3,
			"gold": 99,
			"starter_relic": "serrated_tooth",
			"sprite": ART_HERO + "hero_shark.png",
			"accent": Color(0.22, 0.76, 0.90),
			"description": "Submerge to weather enemy attacks. Build up Bites in your discard pile. Each Bite you play strengthens them all.",
			"starter_deck": _starter_deck("shark_strike", "shark_defend", "deep_dive", "serrated_bite")
		},
		"wolf": {
			"id": "wolf",
			"name": "Frostfang",
			"species": "Wolf",
			"title": "Moonlit Alpha",
			"max_hp": 78,
			"energy": 3,
			"gold": 99,
			"starter_relic": "lunar_fang",
			"sprite": ART_HERO + "hero_wolf.png",
			"accent": Color(0.68, 0.56, 0.98),
			"description": "Summon a Pack, chain rapid attacks, or stalk your prey. Weaken enemies while you wait for an ambush to strike.",
			"starter_deck": _starter_deck("wolf_strike", "wolf_defend", "call_the_pack", "moonlit_lunge")
		},
		"anteater": {
			"id": "anteater",
			"name": "Moundwarden",
			"species": "Anteater",
			"title": "Living Deck",
			"max_hp": 50,
			"energy": 3,
			"gold": 99,
			"starter_relic": "living_deck",
			"sprite": ART_HERO + "hero_anteater.png",
			"accent": Color(0.84, 0.59, 0.33),
			"description": "Start each combat with 3 Ants. Grow your Colony, trade HP for power or Forage for Attacks in your Exhaust pile.",
			"starter_deck": _starter_deck("anteater_strike", "anteater_defend", "anteater_shale_coat", "tunnel_rush") + ["anteater_moss_mantle"],
		},
		"duo": {
			"id": "duo",
			"name": "Bramble & Ember",
			"species": "Dog & Cat",
			"title": "Trail Companions",
			"max_hp": 79,
			"energy": 3,
			"gold": 99,
			"starter_relic": "trail_bond",
			"sprite": ART_HERO + "hero_duo.png",
			"accent": Color(0.87, 0.67, 0.36),
			"description": "Bramble guards and Ember strikes. Switch partners for Tag Team bonuses, mark enemies with Scent for the turn, or Fetch your last discarded Attack.",
			"starter_deck": _starter_deck("ember_swipe", "bramble_guard", "warning_bark", "darting_pounce"),
		},
		"armadillo": {
			"id": "armadillo", "name": "Dustbreaker", "species": "Armadillo",
			"title": "Keeper of the Deep Roads", "max_hp": 78, "energy": 3, "gold": 99,
			"starter_relic": "sunscale", "sprite": ART_HERO + "hero_armadillo.png",
			"accent": Color("54dfce"),
			"description": "A canyon courier with a shell of living bronze. Build Momentum for rapid strikes, stack Plating for defense, or dig up Crystals to blast every enemy.",
			"starter_deck": _starter_deck("armadillo_strike", "armadillo_defend", "armadillo_tumble", "armadillo_dig"),
		},
		"python": {
			"id": "python", "name": "Rivercoil", "species": "Python", "title": "Keeper of the Crossing",
			"max_hp": 74, "energy": 3, "gold": 99,
			"starter_relic": "river_knot", "sprite": ART_HERO + "hero_python.png",
			"accent": Color("52e6a1"),
			"description": "Constrict weakens the enemy’s next Attack. Shed cards evolve during combat. Spread Poison with Venom cards.",
			"starter_deck": _starter_deck("python_snap", "python_curl", "python_drop", "python_dew"),
		},
		"badger": {
			"id": "badger", "name": "Bristle", "species": "Honey Badger", "title": "Keeper of the Nest Tree",
			"max_hp": 76, "energy": 3, "gold": 99,
			"starter_relic": "amber_comb", "sprite": ART_HERO + "hero_badger.png",
			"accent": Color("ffba52"),
			"description": "Fully block a hit to unleash all your Biteback on the attacker. Weaken foes with Musk or shrug off debuffs with Thick Hide.",
			"starter_deck": _starter_deck("badger_rake", "badger_brace", "badger_twist", "badger_musk"),
		},
	}

func _init_cards() -> void:
	var list := [
		# ==================== TIGER CARDS ====================
		{
			"id": "tiger_strike", "name": "Claw Strike", "hero": "tiger", "type": "attack", "rarity": "starter",
			"cost": 1, "target": "enemy", "art": ART_CARD + "card_claw_strike.png",
			"damage": 6, "hits": 1,
			"upgrade": {"damage": 9}
		},
		{
			"id": "tiger_defend", "name": "Iron Guard", "hero": "tiger", "type": "skill", "rarity": "starter",
			"cost": 1, "target": "self", "art": ART_CARD + "card_defend.png",
			"block": 5,
			"upgrade": {"block": 8}
		},
		{
			"id": "rending_claw", "name": "Rending Claw", "hero": "tiger", "type": "attack", "rarity": "starter",
			"cost": 2, "target": "enemy", "art": ART_CARD + "card_claw_strike.png",
			"damage": 14, "hits": 1, "debuffs": {"vulnerable": 2},
			"upgrade": {"damage": 18, "debuffs": {"vulnerable": 3}}
		},
		{
			"id": "ferocious_swipe", "name": "Ferocious Swipe", "hero": "tiger", "type": "attack", "rarity": "common",
			"cost": 1, "target": "all_enemies", "art": ART_CARD + "card_claw_strike.png",
			"damage": 7, "hits": 1,
			"upgrade": {"damage": 10}
		},
		{
			"id": "bleed_slash", "name": "Gouge", "hero": "tiger", "type": "attack", "rarity": "common",
			"cost": 1, "target": "enemy", "art": ART_CARD + "card_claw_strike.png",
			"damage": 7, "combo": {"damage": 7},
			"upgrade": {"damage": 10, "combo": {"damage": 10}}
		},
		{
			"id": "primal_roar", "name": "Primal Roar", "hero": "tiger", "type": "skill", "rarity": "common",
			"cost": 1, "target": "all_enemies", "art": ART_CARD + "card_roar.png",
			"block": 5, "debuffs": {"weak": 1},
			"upgrade": {"block": 8, "debuffs": {"weak": 2}}
		},
		{
			"id": "pounce", "name": "Savage Pounce", "hero": "tiger", "type": "attack", "rarity": "common",
			"cost": 1, "target": "enemy", "art": ART_CARD + "card_pounce.png",
			"damage": 9, "hits": 1, "draw": 1,
			"upgrade": {"damage": 13, "draw": 1}
		},
		{
			"id": "thick_hide", "name": "Bristled Hide", "hero": "tiger", "type": "skill", "rarity": "common",
			"cost": 1, "target": "self", "art": ART_CARD + "card_defend.png",
			"block": 8, "buffs": {"thorns": 1},
			"upgrade": {"block": 11, "buffs": {"thorns": 2}}
		},
		{
			"id": "blood_scent", "name": "Scent of Blood", "hero": "tiger", "type": "skill", "rarity": "common",
			"cost": 1, "target": "enemy", "art": ART_CARD + "card_claw_strike.png",
			"block": 6, "debuffs": {"vulnerable": 2},
			"upgrade": {"block": 9, "debuffs": {"vulnerable": 3}}
		},
		{
			"id": "savage_bite", "name": "Crushing Jaws", "hero": "tiger", "type": "attack", "rarity": "common",
			"cost": 3, "target": "enemy", "art": ART_CARD + "card_claw_strike.png",
			"damage": 19, "debuffs": {"weak": 2},
			"upgrade": {"damage": 25}
		},
		{
			"id": "predator_stance", "name": "Prowl", "hero": "tiger", "type": "power", "rarity": "common",
			"cost": 1, "target": "self", "art": ART_CARD + "card_berserk.png",
			"buffs": {"prowl": 1},
			"upgrade": {"cost": 0, "opening": true}
		},
		{
			"id": "crimson_frenzy", "name": "Crimson Frenzy", "hero": "tiger", "type": "attack", "rarity": "uncommon",
			"cost": 2, "target": "enemy", "art": ART_CARD + "card_claw_strike.png",
			"damage": 5, "hits": 3,
			"upgrade": {"damage": 7, "hits": 3}
		},
		{
			"id": "hemorrhage", "name": "Bloodthirst", "hero": "tiger", "type": "attack", "rarity": "uncommon",
			"cost": 1, "target": "enemy", "art": ART_CARD + "card_claw_strike.png",
			"damage": 8, "combo": {"heal": 3},
			"upgrade": {"damage": 12}
		},
		{
			"id": "battle_trance", "name": "Hunter's Trance", "hero": "tiger", "type": "skill", "rarity": "uncommon",
			"cost": 0, "target": "self", "art": ART_CARD + "card_berserk.png",
			"draw": 3, "exhaust": true,
			"upgrade": {"draw": 4}
		},
		{
			"id": "iron_pelt", "name": "Iron Pelt", "hero": "tiger", "type": "skill", "rarity": "uncommon",
			"cost": 2, "target": "all_enemies", "art": ART_CARD + "card_defend.png",
			"block": 13, "debuffs": {"weak": 1},
			"upgrade": {"block": 17, "debuffs": {"weak": 2}}
		},
		{
			"id": "apex_fury", "name": "Predator Stance", "hero": "tiger", "type": "power", "rarity": "uncommon",
			"cost": 1, "target": "self", "art": ART_CARD + "card_berserk.png",
			"buffs": {"prowl_guard": 5},
			"upgrade": {"buffs": {"prowl_guard": 8}}
		},
		{
			"id": "blood_frenzy", "name": "Bloodplate", "hero": "tiger", "type": "power", "rarity": "uncommon",
			"cost": 1, "target": "self", "art": ART_CARD + "card_power.png",
			"buffs": {"metallicize": 3},
			"upgrade": {"buffs": {"metallicize": 4}}
		},
		{
			"id": "reckless_charge", "name": "Reckless Lunge", "hero": "tiger", "type": "attack", "rarity": "uncommon",
			"cost": 1, "target": "enemy", "art": ART_CARD + "card_pounce.png",
			"damage": 15, "hits": 1, "self_debuffs": {"vulnerable": 1},
			"upgrade": {"damage": 20}
		},
		{
			"id": "maul", "name": "Execution Maul", "hero": "tiger", "type": "attack", "rarity": "uncommon",
			"cost": 1, "target": "enemy", "art": ART_CARD + "card_claw_strike.png",
			"damage": 9, "hits": 1, "special": "double_if_vulnerable",
			"upgrade": {"damage": 12}
		},
		{
			"id": "apex_predator", "name": "Perfect Ambush", "hero": "tiger", "type": "power", "rarity": "rare",
			"cost": 2, "target": "self", "art": ART_CARD + "card_power.png",
			"buffs": {"prowl_draw": 1},
			"upgrade": {"cost": 1}
		},
		{
			"id": "king_slayer", "name": "Killing Blow", "hero": "tiger", "type": "attack", "rarity": "rare",
			"cost": 2, "target": "enemy", "art": ART_CARD + "card_pounce.png",
			"damage": 18, "combo": {"double": true},
			"upgrade": {"damage": 24}
		},
		{
			"id": "primal_wrath", "name": "Primal Wrath", "hero": "tiger", "type": "attack", "rarity": "rare",
			"cost": 1, "target": "all_enemies", "art": ART_CARD + "card_roar.png",
			"damage": 13, "combo": {"damage": 7}, "exhaust": true,
			"upgrade": {"damage": 18}
		},

		# ==================== CHIMPANZEE CARDS ====================
		{
			"id": "chimp_strike", "name": "Quick Slash", "hero": "chimp", "type": "attack", "rarity": "starter",
			"cost": 1, "target": "enemy", "art": ART_CARD + "card_dagger_flurry.png",
			"damage": 6, "hits": 1,
			"upgrade": {"damage": 9}
		},
		{
			"id": "chimp_defend", "name": "Nimble Duck", "hero": "chimp", "type": "skill", "rarity": "starter",
			"cost": 1, "target": "self", "art": ART_CARD + "card_dodge.png",
			"block": 5,
			"upgrade": {"block": 8}
		},
		{
			"id": "venom_dart", "name": "Sling Dart", "hero": "chimp", "type": "attack", "rarity": "starter",
			"cost": 1, "target": "enemy", "art": ART_CARD + "card_venom.png",
			"damage": 12, "on_discard_draw": 1,
			"upgrade": {"damage": 16, "on_discard_draw": 2}
		},
		{
			"id": "agile_feint", "name": "Agile Feint", "hero": "chimp", "type": "skill", "rarity": "common",
			"cost": 1, "target": "enemy", "art": ART_CARD + "card_dodge.png",
			"block": 8, "debuffs": {"weak": 1},
			"upgrade": {"block": 11, "debuffs": {"weak": 2}}
		},
		{
			"id": "bone_shiv", "name": "Bone Shiv", "hero": "chimp", "type": "attack", "rarity": "special",
			"cost": 0, "target": "enemy", "art": ART_CARD + "card_dagger_flurry.png",
			"damage": 4, "hits": 1, "exhaust": true,
			"upgrade": {"damage": 6}
		},
		{
			"id": "dagger_toss", "name": "Dagger Toss", "hero": "chimp", "type": "attack", "rarity": "common",
			"cost": 1, "target": "enemy", "art": ART_CARD + "card_dagger_flurry.png",
			"damage": 7, "hits": 1, "draw": 1,
			"upgrade": {"damage": 10, "draw": 1}
		},
		{
			"id": "toxic_spit", "name": "Sleight of Hand", "hero": "chimp", "type": "skill", "rarity": "common",
			"cost": 1, "target": "self", "art": ART_CARD + "card_venom.png",
			"draw": 3, "discard_hand": 1,
			"upgrade": {"draw": 4}
		},
		{
			"id": "canopy_leap", "name": "Canopy Leap", "hero": "chimp", "type": "skill", "rarity": "common",
			"cost": 1, "target": "self", "art": ART_CARD + "card_dodge.png",
			"block": 8, "climb": 2,
			"upgrade": {"block": 11}
		},
		{
			"id": "treetop_ambush", "name": "Treetop Ambush", "hero": "chimp", "type": "attack", "rarity": "common",
			"cost": 1, "target": "enemy", "art": ART_CARD + "card_dagger_flurry.png",
			"damage": 9, "hits": 1, "climb": 2,
			"upgrade": {"damage": 12, "hits": 1, "climb": 2}
		},
		{
			"id": "high_branch", "name": "High Branch", "hero": "chimp", "type": "skill", "rarity": "uncommon",
			"cost": 1, "target": "self", "art": ART_CARD + "card_thorns.png",
			"climb": 2, "add_cards": ["bone_shiv"],
			"upgrade": {"add_cards": ["bone_shiv", "bone_shiv"]}
		},
		{
			"id": "vine_swing", "name": "Vine Swing", "hero": "chimp", "type": "skill", "rarity": "common",
			"cost": 0, "target": "self", "art": ART_CARD + "card_dodge.png",
			"block": 3, "climb": 2,
			"upgrade": {"block": 6, "climb": 2}
		},
		{
			"id": "branch_kick", "name": "Branch Kick", "hero": "chimp", "type": "attack", "rarity": "common",
			"cost": 1, "target": "enemy", "art": ART_CARD + "card_dodge.png",
			"damage": 5, "hits": 1, "debuffs": {"weak": 1}, "climb": 2,
			"upgrade": {"damage": 8, "hits": 1, "debuffs": {"weak": 2}, "climb": 2}
		},
		{
			"id": "canopy_rain", "name": "Canopy Rain", "hero": "chimp", "type": "attack", "rarity": "uncommon",
			"cost": 1, "target": "all_enemies", "art": ART_CARD + "card_venom.png",
			"damage": 10, "climb": 1,
			"upgrade": {"damage": 14}
		},
		{
			"id": "bramble_perch", "name": "Bramble Perch", "hero": "chimp", "type": "skill", "rarity": "uncommon",
			"cost": 1, "target": "self", "art": ART_CARD + "card_thorns.png",
			"block": 7, "climb": 2, "special": "climb_counter",
			"upgrade": {"block": 10}
		},
		{
			"id": "apex_canopy", "name": "Apex Canopy", "hero": "chimp", "type": "skill", "rarity": "rare",
			"cost": 2, "target": "self", "art": ART_CARD + "card_scheme.png",
			"climb": 2, "add_cards": ["bone_shiv", "bone_shiv", "bone_shiv", "bone_shiv"],
			"upgrade": {"add_cards": ["bone_shiv", "bone_shiv", "bone_shiv", "bone_shiv", "bone_shiv"]}
		},
		{
			"id": "twin_daggers", "name": "Twin Fang", "hero": "chimp", "type": "attack", "rarity": "common",
			"cost": 1, "target": "enemy", "art": ART_CARD + "card_dagger_flurry.png",
			"damage": 4, "hits": 2,
			"upgrade": {"damage": 6, "hits": 2}
		},
		{
			"id": "thorny_vines", "name": "Thorny Vines", "hero": "chimp", "type": "skill", "rarity": "common",
			"cost": 1, "target": "self", "art": ART_CARD + "card_thorns.png",
			"block": 7, "buffs": {"thorns": 2},
			"upgrade": {"block": 10, "buffs": {"thorns": 4}}
		},
		{
			"id": "ambush_flurry", "name": "Hidden Blades", "hero": "chimp", "type": "skill", "rarity": "common",
			"cost": 1, "target": "self", "art": ART_CARD + "card_dagger_flurry.png",
			"add_cards": ["bone_shiv", "bone_shiv"],
			"upgrade": {"add_cards": ["bone_shiv", "bone_shiv", "bone_shiv"]}
		},
		{
			"id": "clever_feint", "name": "Sand in Eyes", "hero": "chimp", "type": "skill", "rarity": "common",
			"cost": 1, "target": "all_enemies", "art": ART_CARD + "card_scheme.png",
			"debuffs": {"weak": 2}, "draw": 1,
			"upgrade": {"debuffs": {"weak": 3}, "draw": 2}
		},
		{
			"id": "venom_flask", "name": "Sap Bomb", "hero": "chimp", "type": "attack", "rarity": "uncommon",
			"cost": 1, "target": "all_enemies", "art": ART_CARD + "card_venom.png",
			"damage": 5, "damage_per_discard": 3,
			"upgrade": {"damage": 7, "damage_per_discard": 4}
		},
		{
			"id": "catalyst_brew", "name": "Catalyst Brew", "hero": "chimp", "type": "skill", "rarity": "uncommon",
			"cost": 1, "target": "self", "art": ART_CARD + "card_venom.png",
			"block": 7, "on_discard_energy": 1,
			"upgrade": {"block": 11}
		},
		{
			"id": "acrobatics", "name": "Acrobatics", "hero": "chimp", "type": "skill", "rarity": "uncommon",
			"cost": 1, "target": "self", "art": ART_CARD + "card_dodge.png",
			"draw": 2, "climb": 2,
			"upgrade": {"draw": 3}
		},
		{
			"id": "blur_step", "name": "Footwork", "hero": "chimp", "type": "power", "rarity": "uncommon",
			"cost": 1, "target": "self", "art": ART_CARD + "card_dodge.png",
			"buffs": {"dexterity": 2},
			"upgrade": {"buffs": {"dexterity": 3}}
		},
		{
			"id": "bramble_armor", "name": "Bramble Cloak", "hero": "chimp", "type": "power", "rarity": "uncommon",
			"cost": 1, "target": "self", "art": ART_CARD + "card_thorns.png",
			"buffs": {"thorns": 4},
			"upgrade": {"buffs": {"thorns": 6}}
		},
		{
			"id": "noxious_canopy", "name": "Quick Hands", "hero": "chimp", "type": "power", "rarity": "uncommon",
			"cost": 1, "target": "self", "art": ART_CARD + "card_venom.png",
			"buffs": {"discard_energy": 1},
			"upgrade": {"cost": 0}
		},
		{
			"id": "blade_dance", "name": "Shiv Storm", "hero": "chimp", "type": "skill", "rarity": "uncommon",
			"cost": 1, "target": "self", "art": ART_CARD + "card_dagger_flurry.png",
			"add_cards": ["bone_shiv", "bone_shiv", "bone_shiv"],
			"upgrade": {"add_cards": ["bone_shiv", "bone_shiv", "bone_shiv", "bone_shiv"]}
		},
		{
			"id": "skirmish", "name": "Skirmish", "hero": "chimp", "type": "attack", "rarity": "uncommon",
			"cost": 1, "target": "enemy", "art": ART_CARD + "card_dagger_flurry.png",
			"damage": 5, "hits": 2, "draw": 1,
			"upgrade": {"damage": 7, "hits": 2, "draw": 1}
		},
		{
			"id": "thousand_cuts", "name": "Thousand Cuts", "hero": "chimp", "type": "power", "rarity": "rare",
			"cost": 2, "target": "self", "art": ART_CARD + "card_power.png",
			"buffs": {"thousand_cuts": 2},
			"upgrade": {"buffs": {"thousand_cuts": 3}}
		},
		{
			"id": "deadly_toxin", "name": "Last Laugh", "hero": "chimp", "type": "attack", "rarity": "rare",
			"cost": 1, "target": "enemy", "art": ART_CARD + "card_venom.png",
			"damage": 15, "damage_per_discard": 7,
			"upgrade": {"damage": 20, "damage_per_discard": 9}
		},
		{
			"id": "canopy_mastery", "name": "Master Trickster", "hero": "chimp", "type": "skill", "rarity": "rare",
			"cost": 1, "target": "self", "art": ART_CARD + "card_scheme.png",
			"draw": 3, "gain_energy": 2, "exhaust": true,
			"upgrade": {"cost": 0}
		},

		# ==================== EAGLE (BIRD) CARDS ====================
		{
			"id": "eagle_strike", "name": "Talon Strike", "hero": "eagle", "type": "attack", "rarity": "starter",
			"cost": 1, "target": "enemy", "art": ART_CARD + "card_claw_strike.png",
			"damage": 6, "hits": 1,
			"upgrade": {"damage": 9}
		},
		{
			"id": "eagle_defend", "name": "Wing Guard", "hero": "eagle", "type": "skill", "rarity": "starter",
			"cost": 1, "target": "self", "art": ART_CARD + "card_defend.png",
			"block": 5,
			"upgrade": {"block": 8}
		},
		{
			"id": "sky_dive", "name": "Sky Dive", "hero": "eagle", "type": "attack", "rarity": "starter",
			"cost": 1, "target": "enemy", "art": ART_CARD + "card_pounce.png",
			"damage": 7, "hits": 1, "buffs": {"soar": 1},
			"upgrade": {"damage": 10, "buffs": {"soar": 2}}
		},
		{
			"id": "wind_feather", "name": "Wind Feather", "hero": "eagle", "type": "attack", "rarity": "special",
			"cost": 0, "target": "enemy", "art": ART_CARD + "card_dagger_flurry.png",
			"damage": 4, "hits": 1, "exhaust": true,
			"upgrade": {"damage": 6}
		},
		{
			"id": "gale_gust", "name": "Gale Gust", "hero": "eagle", "type": "attack", "rarity": "common",
			"cost": 1, "target": "all_enemies", "art": ART_CARD + "card_roar.png",
			"damage": 6, "put_on_top": true,
			"upgrade": {"damage": 9}
		},
		{
			"id": "updraft", "name": "Updraft", "hero": "eagle", "type": "skill", "rarity": "common",
			"cost": 1, "target": "self", "art": ART_CARD + "card_dodge.png",
			"buffs": {"soar": 2}, "draw": 1,
			"upgrade": {"buffs": {"soar": 3}, "draw": 2}
		},
		{
			"id": "feather_barrage", "name": "Feather Barrage", "hero": "eagle", "type": "attack", "rarity": "common",
			"cost": 1, "target": "enemy", "art": ART_CARD + "card_dagger_flurry.png",
			"damage": 3, "hits": 2, "draw": 1,
			"upgrade": {"damage": 4}
		},
		{
			"id": "wind_wall", "name": "Wind Wall", "hero": "eagle", "type": "skill", "rarity": "common",
			"cost": 1, "target": "self", "art": ART_CARD + "card_defend.png",
			"block": 8, "buffs": {"soar": 1},
			"upgrade": {"block": 11, "buffs": {"soar": 2}}
		},
		{
			"id": "keen_sight", "name": "Keen Sight", "hero": "eagle", "type": "power", "rarity": "common",
			"cost": 1, "target": "self", "art": ART_CARD + "card_scheme.png",
			"reveal_top": true, "draw": 1,
			"upgrade": {"cost": 0}
		},
		{
			"id": "talon_rake", "name": "Talon Rake", "hero": "eagle", "type": "attack", "rarity": "common",
			"cost": 1, "target": "enemy", "art": ART_CARD + "card_claw_strike.png",
			"damage": 7, "debuffs": {"weak": 1},
			"upgrade": {"damage": 10, "debuffs": {"weak": 2}}
		},
		{
			"id": "thermal_glide", "name": "Thermal Glide", "hero": "eagle", "type": "skill", "rarity": "common",
			"cost": 1, "target": "self", "art": ART_CARD + "card_dodge.png",
			"block": 7, "draw": 1,
			"upgrade": {"block": 10, "draw": 2}
		},
		{
			"id": "dive_bomb", "name": "Dive Bomb", "hero": "eagle", "type": "attack", "rarity": "uncommon",
			"cost": 2, "target": "enemy", "art": ART_CARD + "card_pounce.png",
			"damage": 12, "hits": 1, "special": "soar_burst",
			"upgrade": {"damage": 17}
		},
		{
			"id": "cyclone_sweep", "name": "Cyclone Sweep", "hero": "eagle", "type": "attack", "rarity": "uncommon",
			"cost": 1, "target": "all_enemies", "art": ART_CARD + "card_roar.png",
			"damage": 8, "hits": 1, "buffs": {"soar": 2},
			"upgrade": {"damage": 11, "buffs": {"soar": 3}}
		},
		{
			"id": "razor_plumes", "name": "Razor Plumes", "hero": "eagle", "type": "attack", "rarity": "uncommon",
			"cost": 0, "target": "all_enemies", "art": ART_CARD + "card_dagger_flurry.png",
			"damage": 5, "draw": 1, "exhaust": true,
			"upgrade": {"damage": 8}
		},
		{
			"id": "aerie_focus", "name": "Aerie Focus", "hero": "eagle", "type": "power", "rarity": "uncommon",
			"cost": 1, "target": "self", "art": ART_CARD + "card_power.png",
			"buffs": {"aerie": 1},
			"upgrade": {"buffs": {"aerie": 2}}
		},
		{
			"id": "tempest_veil", "name": "Tempest Veil", "hero": "eagle", "type": "skill", "rarity": "uncommon",
			"cost": 1, "target": "self", "art": ART_CARD + "card_defend.png",
			"block": 11, "buffs": {"artifact": 1}, "exhaust": true,
			"upgrade": {"block": 15, "buffs": {"artifact": 2}}
		},
		{
			"id": "stoop_strike", "name": "Stoop Strike", "hero": "eagle", "type": "attack", "rarity": "uncommon",
			"cost": 1, "target": "enemy", "art": ART_CARD + "card_claw_strike.png",
			"damage": 8, "hits": 1, "special": "energy_if_soar",
			"upgrade": {"damage": 12}
		},
		{
			"id": "sky_sovereign", "name": "Sky Sovereign", "hero": "eagle", "type": "power", "rarity": "uncommon",
			"cost": 1, "target": "self", "art": ART_CARD + "card_power.png",
			"buffs": {"empty_draw": 2},
			"upgrade": {"buffs": {"empty_draw": 3}}
		},
		{
			"id": "hurricane_fury", "name": "Hurricane Fury", "hero": "eagle", "type": "attack", "rarity": "rare",
			"cost": 2, "target": "all_enemies", "art": ART_CARD + "card_roar.png",
			"damage": 12, "play_top": true,
			"upgrade": {"damage": 17}
		},
		{
			"id": "apex_stoop", "name": "Apex Stoop", "hero": "eagle", "type": "attack", "rarity": "rare",
			"cost": 2, "target": "enemy", "art": ART_CARD + "card_pounce.png",
			"damage": 22, "hits": 1, "buffs": {"soar": 3},
			"upgrade": {"damage": 27, "buffs": {"soar": 4}}
		},
		{
			"id": "wind_god_blessing", "name": "Eye of the Storm", "hero": "eagle", "type": "skill", "rarity": "rare",
			"cost": 0, "target": "self", "art": ART_CARD + "card_power.png",
			"buffs": {"soar": 2}, "draw": 2, "exhaust": true,
			"upgrade": {"buffs": {"soar": 3}, "draw": 3}
		},

		# ==================== SHARK CARDS ====================
		{
			"id": "shark_strike", "name": "Jaw Snap", "hero": "shark", "type": "attack", "rarity": "starter",
			"cost": 1, "target": "enemy", "art": ART_CARD + "card_claw_strike.png",
			"damage": 6, "hits": 1,
			"upgrade": {"damage": 9}
		},
		{
			"id": "shark_defend", "name": "Pelagic Guard", "hero": "shark", "type": "skill", "rarity": "starter",
			"cost": 1, "target": "self", "art": ART_CARD + "card_defend.png",
			"block": 5,
			"upgrade": {"block": 8}
		},
		{
			"id": "deep_dive", "name": "Deep Dive", "hero": "shark", "type": "skill", "rarity": "starter",
			"cost": 1, "target": "self", "art": ART_CARD + "card_dodge.png",
			"block": 6, "buffs": {"submerge": 1},
			"upgrade": {"block": 9, "buffs": {"submerge": 2}}
		},
		# Preserve the old starter ID for existing decks, art and permanent upgrades.
		{
			"id": "serrated_bite", "name": "Rushing Jaws", "hero": "shark", "type": "attack", "rarity": "starter",
			"cost": 1, "target": "enemy", "art": ART_CARD + "card_claw_strike.png",
			"damage": 9, "debuffs": {"weak": 1},
			"upgrade": {"damage": 13}
		},
		{
			"id": "riptide_slash", "name": "Riptide Slash", "hero": "shark", "type": "attack", "rarity": "common",
			"cost": 1, "target": "enemy", "art": ART_CARD + "card_claw_strike.png",
			"damage": 7, "hits": 1, "draw": 1,
			"upgrade": {"damage": 10, "draw": 1}
		},
		{
			"id": "undertow", "name": "Undertow", "hero": "shark", "type": "skill", "rarity": "common",
			"cost": 1, "target": "all_enemies", "art": ART_CARD + "card_scheme.png",
			"debuffs": {"weak": 2}, "buffs": {"submerge": 1},
			"upgrade": {"debuffs": {"weak": 3}, "buffs": {"submerge": 1}}
		},
		{
			"id": "blood_trail", "name": "Blood Trail", "hero": "shark", "type": "skill", "rarity": "common",
			"cost": 1, "target": "self", "art": ART_CARD + "card_claw_strike.png",
			"discard_bites": 2, "exhaust": true,
			"upgrade": {"discard_bites": 3}
		},
		{
			"id": "kelp_armor", "name": "Kelp Armor", "hero": "shark", "type": "skill", "rarity": "common",
			"cost": 1, "target": "self", "art": ART_CARD + "card_thorns.png",
			"block": 7, "buffs": {"thorns": 1},
			"upgrade": {"block": 10}
		},
		{
			"id": "reef_surge", "name": "Reef Surge", "hero": "shark", "type": "skill", "rarity": "common",
			"cost": 0, "target": "self", "art": ART_CARD + "card_dodge.png",
			"block": 4, "buffs": {"submerge": 1}, "exhaust": true,
			"upgrade": {"block": 7, "buffs": {"submerge": 1}}
		},
		{
			"id": "thrash", "name": "Thrash", "hero": "shark", "type": "attack", "rarity": "common",
			"cost": 1, "target": "all_enemies", "art": ART_CARD + "card_roar.png",
			"damage": 6, "damage_per_bite": 2,
			"upgrade": {"damage": 9}
		},
		{
			"id": "breach_strike", "name": "Breach", "hero": "shark", "type": "attack", "rarity": "uncommon",
			"cost": 2, "target": "enemy", "art": ART_CARD + "card_pounce.png",
			"damage": 18, "special": "double_if_submerged",
			"upgrade": {"damage": 24}
		},
		{
			"id": "abyssal_hide", "name": "Abyssal Hide", "hero": "shark", "type": "power", "rarity": "uncommon",
			"cost": 1, "target": "self", "art": ART_CARD + "card_defend.png",
			"buffs": {"metallicize": 3},
			"upgrade": {"buffs": {"metallicize": 4}}
		},
		{
			"id": "feeding_frenzy", "name": "Triple Snap", "hero": "shark", "type": "attack", "rarity": "uncommon",
			"cost": 1, "target": "enemy", "art": ART_CARD + "card_claw_strike.png",
			"damage": 4, "hits": 3,
			"upgrade": {"damage": 6}
		},
		{
			"id": "crimson_tide", "name": "Crimson Tide", "hero": "shark", "type": "skill", "rarity": "uncommon",
			"cost": 1, "target": "all_enemies", "art": ART_CARD + "card_claw_strike.png",
			"debuffs": {"vulnerable": 2}, "draw": 1,
			"upgrade": {"draw": 2}
		},
		{
			"id": "silent_depths", "name": "Silent Depths", "hero": "shark", "type": "skill", "rarity": "uncommon",
			"cost": 2, "target": "self", "art": ART_CARD + "card_dodge.png",
			"block": 12, "buffs": {"submerge": 2},
			"upgrade": {"block": 16, "buffs": {"submerge": 3}}
		},
		{
			"id": "predator_surge", "name": "Predator Surge", "hero": "shark", "type": "skill", "rarity": "uncommon",
			"cost": 1, "target": "self", "art": ART_CARD + "card_scheme.png",
			"draw": 2, "special": "energy_if_submerged",
			"upgrade": {"draw": 3}
		},
		{
			"id": "megalodon_jaws", "name": "Devour", "hero": "shark", "type": "attack", "rarity": "rare",
			"cost": 2, "target": "enemy", "art": ART_CARD + "card_berserk.png",
			"damage": 20, "fatal_hp": 2,
			"upgrade": {"damage": 28}
		},
		{
			"id": "maelstrom", "name": "Maelstrom", "hero": "shark", "type": "attack", "rarity": "rare",
			"cost": 2, "target": "all_enemies", "art": ART_CARD + "card_roar.png",
			"damage": 12, "hits": 2, "buffs": {"submerge": 1},
			"upgrade": {"damage": 16, "hits": 2, "buffs": {"submerge": 2}}
		},
		{
			"id": "leviathan_form", "name": "Leviathan Form", "hero": "shark", "type": "power", "rarity": "rare",
			"cost": 3, "target": "self", "art": ART_CARD + "card_power.png",
			"buffs": {"strength": 3, "metallicize": 3, "submerge": 2},
			"upgrade": {"buffs": {"strength": 3, "metallicize": 4, "submerge": 3}}
		},

		# ==================== WOLF CARDS ====================
		{
			"id": "wolf_strike", "name": "Fang Snap", "hero": "wolf", "type": "attack", "rarity": "starter",
			"cost": 1, "target": "enemy", "art": ART_CARD + "card_claw_strike.png",
			"damage": 6, "hits": 1,
			"upgrade": {"damage": 9}
		},
		{
			"id": "wolf_defend", "name": "Silver Pelt", "hero": "wolf", "type": "skill", "rarity": "starter",
			"cost": 1, "target": "self", "art": ART_CARD + "card_defend.png",
			"block": 5,
			"upgrade": {"block": 8}
		},
		{
			"id": "call_the_pack", "name": "Call the Pack", "hero": "wolf", "type": "skill", "rarity": "starter",
			"cost": 1, "target": "self", "art": ART_CARD + "card_roar.png",
			"block": 4, "buffs": {"pack": 2},
			"upgrade": {"block": 6, "buffs": {"pack": 3}}
		},
		{
			"id": "moonlit_lunge", "name": "Moonlit Lunge", "hero": "wolf", "type": "attack", "rarity": "starter",
			"cost": 1, "target": "enemy", "art": ART_CARD + "card_pounce.png",
			"damage": 6, "hits": 1, "debuffs": {"vulnerable": 1},
			"upgrade": {"damage": 9, "debuffs": {"vulnerable": 2}}
		},
		{
			"id": "lone_howl", "name": "Lone Howl", "hero": "wolf", "type": "skill", "rarity": "common",
			"cost": 1, "target": "self", "art": ART_CARD + "card_roar.png",
			"block": 6, "buffs": {"pack": 1}, "draw": 1,
			"upgrade": {"block": 9, "buffs": {"pack": 2}, "draw": 1}
		},
		{
			"id": "frost_bite", "name": "Frost Bite", "hero": "wolf", "type": "attack", "rarity": "common",
			"cost": 1, "target": "enemy", "art": ART_CARD + "card_claw_strike.png",
			"damage": 6, "hits": 1, "debuffs": {"weak": 2},
			"upgrade": {"damage": 9, "debuffs": {"weak": 3}}
		},
		{
			"id": "pack_rush", "name": "Pack Rush", "hero": "wolf", "type": "attack", "rarity": "common",
			"cost": 1, "target": "enemy", "art": ART_CARD + "card_pounce.png",
			"damage": 7, "hits": 1, "special": "pack_burst",
			"upgrade": {"damage": 10}
		},
		{
			"id": "stalk_prey", "name": "Stalk Prey", "hero": "wolf", "type": "skill", "rarity": "common",
			"cost": 1, "target": "enemy", "art": ART_CARD + "card_dodge.png",
			"debuffs": {"weak": 2}, "delayed_damage": 14,
			"upgrade": {"delayed_damage": 19}
		},
		{
			"id": "hamstring", "name": "Hamstring", "hero": "wolf", "type": "attack", "rarity": "common",
			"cost": 1, "target": "enemy", "art": ART_CARD + "card_claw_strike.png",
			"damage": 7, "debuffs": {"weak": 1},
			"upgrade": {"damage": 10, "debuffs": {"weak": 2}}
		},
		{
			"id": "night_sprint", "name": "Night Sprint", "hero": "wolf", "type": "skill", "rarity": "common",
			"cost": 0, "target": "self", "art": ART_CARD + "card_scheme.png",
			"buffs": {"pack": 1}, "draw": 1, "exhaust": true,
			"upgrade": {"buffs": {"pack": 2}, "draw": 1}
		},
		{
			"id": "feral_howl", "name": "Feral Howl", "hero": "wolf", "type": "skill", "rarity": "uncommon",
			"cost": 1, "target": "all_enemies", "art": ART_CARD + "card_roar.png",
			"debuffs": {"vulnerable": 2}, "buffs": {"pack": 2},
			"upgrade": {"debuffs": {"vulnerable": 3}, "buffs": {"pack": 3}}
		},
		{
			"id": "pack_frenzy", "name": "Pack Frenzy", "hero": "wolf", "type": "attack", "rarity": "uncommon",
			"cost": 1, "target": "enemy", "art": ART_CARD + "card_claw_strike.png",
			"damage": 3, "hits": 2, "buffs": {"pack": 1},
			"upgrade": {"damage": 5, "hits": 2, "buffs": {"pack": 1}}
		},
		{
			"id": "alpha_command", "name": "Alpha Command", "hero": "wolf", "type": "skill", "rarity": "uncommon",
			"cost": 1, "target": "self", "art": ART_CARD + "card_power.png",
			"special": "trigger_pack", "special_val": 1,
			"upgrade": {"special_val": 2}
		},
		{
			"id": "winter_coat", "name": "Winter Coat", "hero": "wolf", "type": "power", "rarity": "uncommon",
			"cost": 1, "target": "self", "art": ART_CARD + "card_defend.png",
			"buffs": {"metallicize": 2, "dexterity": 1},
			"upgrade": {"buffs": {"metallicize": 4, "dexterity": 1}}
		},
		{
			"id": "moon_scent", "name": "Moon Scent", "hero": "wolf", "type": "skill", "rarity": "uncommon",
			"cost": 1, "target": "self", "art": ART_CARD + "card_scheme.png",
			"draw": 2, "special": "energy_after_attack",
			"upgrade": {"draw": 3}
		},
		{
			"id": "shadow_ambush", "name": "Shadow Ambush", "hero": "wolf", "type": "attack", "rarity": "uncommon",
			"cost": 2, "target": "all_enemies", "art": ART_CARD + "card_pounce.png",
			"damage": 10, "hits": 1, "buffs": {"pack": 1},
			"upgrade": {"damage": 14, "buffs": {"pack": 2}}
		},
		{
			"id": "alpha_pounce", "name": "Alpha Pounce", "hero": "wolf", "type": "attack", "rarity": "rare",
			"cost": 2, "target": "enemy", "art": ART_CARD + "card_berserk.png",
			"damage": 19, "hits": 1, "special": "alpha_pack_burst",
			"upgrade": {"damage": 24}
		},
		{
			"id": "bloodmoon_howl", "name": "Bloodmoon Howl", "hero": "wolf", "type": "power", "rarity": "rare",
			"cost": 2, "target": "self", "art": ART_CARD + "card_power.png",
			"buffs": {"pack": 3, "strength": 2},
			"upgrade": {"buffs": {"pack": 4, "strength": 2}}
		},
		{
			"id": "pack_overrun", "name": "Pack Overrun", "hero": "wolf", "type": "skill", "rarity": "rare",
			"cost": 2, "target": "self", "art": ART_CARD + "card_roar.png",
			"buffs": {"pack": 4}, "exhaust": true,
			"upgrade": {"cost": 1}
		},

		# ==================== ANTEATER CARDS ====================
		{
			"id": "anteater_strike", "name": "Hook Claw", "hero": "anteater", "type": "attack", "rarity": "starter",
			"cost": 1, "target": "enemy", "art": ART_CARD + "moundwarden_anteater_strike.png",
			"damage": 6, "upgrade": {"damage": 9},
		},
		{
			"id": "anteater_defend", "name": "Tuck In", "hero": "anteater", "type": "skill", "rarity": "starter",
			"cost": 1, "target": "self", "art": ART_CARD + "moundwarden_anteater_defend.png",
			"block": 5, "upgrade": {"block": 8},
		},
		{
			"id": "mound_rake", "name": "Mound Rake", "hero": "anteater", "type": "attack", "rarity": "common",
			"cost": 1, "target": "enemy", "art": ART_CARD + "anteater_rake.png",
			"health_cost": 3, "damage": 18, "upgrade": {"damage": 23},
		},
		{
			"id": "root_supper", "name": "Root Supper", "hero": "anteater", "type": "skill", "rarity": "common",
			"cost": 1, "target": "self", "art": ART_CARD + "moundwarden_root_supper.png",
			"heal": 4, "block": 8, "exhaust": true, "upgrade": {"heal": 6, "block": 11},
		},
		{
			"id": "clay_wall", "name": "Clay Wall", "hero": "anteater", "type": "skill", "rarity": "common",
			"cost": 1, "target": "self", "art": ART_CARD + "moundwarden_clay_wall.png",
			"block": 17, "ant_cost": 3, "upgrade": {"block": 20},
		},
		{
			"id": "tongue_snap", "name": "Tongue Snap", "hero": "anteater", "type": "attack", "rarity": "common",
			"cost": 0, "target": "enemy", "art": ART_CARD + "moundwarden_tongue_snap.png",
			"damage": 12, "ant_cost": 3, "upgrade": {"damage": 15},
		},
		{
			"id": "clay_crusher", "name": "Clay Crusher", "hero": "anteater", "type": "attack", "rarity": "common",
			"cost": 1, "target": "enemy", "art": ART_CARD + "moundwarden_clay_crusher.png",
			"damage": 7, "debuffs": {"vulnerable": 1}, "upgrade": {"damage": 10},
		},
		{
			"id": "dust_wake", "name": "Dust Wake", "hero": "anteater", "type": "attack", "rarity": "common",
			"cost": 1, "target": "all_enemies", "art": ART_CARD + "moundwarden_dust_wake.png",
			"damage": 5, "debuffs": {"weak": 1}, "upgrade": {"damage": 8},
		},
		{
			"id": "pincer_trap", "name": "Pincer Trap", "hero": "anteater", "type": "attack", "rarity": "uncommon",
			"cost": 1, "target": "enemy", "art": ART_CARD + "moundwarden_pincer_trap.png",
			"damage": 7, "debuffs": {"weak": 2}, "upgrade": {"damage": 10},
		},
		{
			"id": "twin_talons", "name": "Twin Talons", "hero": "anteater", "type": "attack", "rarity": "common",
			"cost": 1, "target": "enemy", "art": ART_CARD + "moundwarden_twin_talons.png",
			"damage": 4, "hits": 2, "damage_per_exhaust": 1, "upgrade": {"damage": 6},
		},
		{
			"id": "colony_quake", "name": "Colony Quake", "hero": "anteater", "type": "attack", "rarity": "rare",
			"cost": 2, "target": "all_enemies", "art": ART_CARD + "moundwarden_colony_quake.png",
			"damage": 26, "ant_cost": 3, "upgrade": {"damage": 31},
		},
		{
			"id": "red_rally", "name": "Rally the Nest", "hero": "anteater", "type": "skill", "rarity": "common",
			"cost": 0, "target": "self", "art": ART_CARD + "moundwarden_red_rally.png",
			"buffs": {"ants": 3}, "draw": 1, "exhaust": true, "upgrade": {"draw": 2},
		},
		{
			"id": "black_watch", "name": "Night Watch", "hero": "anteater", "type": "skill", "rarity": "common",
			"cost": 1, "target": "self", "art": ART_CARD + "moundwarden_black_watch.png",
			"block": 7, "buffs": {"ants": 2}, "upgrade": {"block": 10},
		},
		{
			"id": "split_patrol", "name": "Split Patrol", "hero": "anteater", "type": "attack", "rarity": "common",
			"cost": 1, "target": "enemy", "art": ART_CARD + "moundwarden_split_patrol.png",
			"damage": 7, "buffs": {"ants": 2}, "upgrade": {"damage": 10},
		},
		{
			"id": "fire_line", "name": "Fire Line", "hero": "anteater", "type": "attack", "rarity": "uncommon",
			"cost": 1, "target": "enemy", "art": ART_CARD + "moundwarden_fire_line.png",
			"damage": 9, "buffs": {"ants": 3}, "upgrade": {"damage": 12},
		},
		{
			"id": "jaw_guard", "name": "Jaw Guard", "hero": "anteater", "type": "attack", "rarity": "uncommon",
			"cost": 1, "target": "enemy", "art": ART_CARD + "moundwarden_jaw_guard.png",
			"damage": 8, "block": 5, "upgrade": {"damage": 11, "block": 7},
		},
		{
			"id": "royal_nursery", "name": "Royal Nursery", "hero": "anteater", "type": "skill", "rarity": "rare",
			"cost": 1, "target": "self", "art": ART_CARD + "moundwarden_royal_nursery.png",
			"buffs": {"ants": 6}, "exhaust": true, "upgrade": {"buffs": {"ants": 9}},
		},
		{
			"id": "scout_column", "name": "Scout Column", "hero": "anteater", "type": "attack", "rarity": "common",
			"cost": 1, "target": "enemy", "art": ART_CARD + "moundwarden_scout_column.png",
			"damage": 9, "buffs": {"ants": 1}, "upgrade": {"damage": 12},
		},
		{
			"id": "homeward_hook", "name": "Homeward Hook", "hero": "anteater", "type": "attack", "rarity": "common",
			"cost": 1, "target": "enemy", "art": ART_CARD + "moundwarden_homeward_hook.png",
			"damage": 18, "ant_cost": 3, "upgrade": {"damage": 22},
		},
		{
			"id": "tunnel_rush", "name": "Tunnel Ants", "hero": "anteater", "type": "attack", "rarity": "common",
			"cost": 0, "target": "enemy", "art": ART_CARD + "moundwarden_tunnel_rush.png",
			"damage": 6, "retain": true, "fuse": "tunnel", "replicate": 1, "upgrade": {"damage": 8},
		},
		{
			"id": "overrun", "name": "Overrun", "hero": "anteater", "type": "attack", "rarity": "uncommon",
			"cost": 1, "target": "enemy", "art": ART_CARD + "moundwarden_overrun.png",
			"damage": 3, "ant_cost": 1, "all_ants": true, "upgrade": {"damage": 4},
		},
		{
			"id": "living_fortress", "name": "Living Fortress", "hero": "anteater", "type": "skill", "rarity": "uncommon",
			"cost": 1, "target": "self", "art": ART_CARD + "moundwarden_living_fortress.png",
			"block": 3, "ant_cost": 1, "all_ants": true, "upgrade": {"block": 4},
		},
		{
			"id": "soldier_swarm", "name": "Soldier Swarm", "hero": "anteater", "type": "attack", "rarity": "uncommon",
			"cost": 2, "target": "enemy", "art": ART_CARD + "moundwarden_soldier_swarm.png",
			"damage": 33, "ant_cost": 3, "upgrade": {"damage": 39},
		},
		{
			"id": "living_bridge", "name": "Living Bridge", "hero": "anteater", "type": "attack", "rarity": "uncommon",
			"cost": 1, "target": "all_enemies", "art": ART_CARD + "moundwarden_living_bridge.png",
			"damage": 6, "buffs": {"ants": 2}, "upgrade": {"damage": 9},
		},
		{
			"id": "queen_march", "name": "Queen’s March", "hero": "anteater", "type": "attack", "rarity": "rare",
			"cost": 2, "target": "enemy", "art": ART_CARD + "moundwarden_queen_march.png",
			"damage": 9, "hits": 2, "buffs": {"ants": 4}, "upgrade": {"damage": 12},
		},
		{
			"id": "split_the_mound", "name": "Split the Mound", "hero": "anteater", "type": "attack", "rarity": "common",
			"cost": 1, "target": "all_enemies", "art": ART_CARD + "moundwarden_split_the_mound.png",
			"damage": 5, "exhaust_top": 1, "upgrade": {"damage": 8},
		},
		{
			"id": "grub_hunt", "name": "Grub Hunt", "hero": "anteater", "type": "attack", "rarity": "common",
			"cost": 1, "target": "enemy", "art": ART_CARD + "moundwarden_grub_hunt.png",
			"damage": 6, "heal": 3, "exhaust": true, "upgrade": {"damage": 9, "heal": 5},
		},
		{
			"id": "hollow_log", "name": "Hollow Log", "hero": "anteater", "type": "skill", "rarity": "common",
			"cost": 0, "target": "self", "art": ART_CARD + "moundwarden_hollow_log.png",
			"draw": 2, "exhaust_hand": 1, "upgrade": {"draw": 3},
		},
		{
			"id": "bramble_clay", "name": "Bramble Clay", "hero": "anteater", "type": "skill", "rarity": "common",
			"cost": 1, "target": "self", "art": ART_CARD + "moundwarden_bramble_clay.png",
			"block": 10, "exhaust_hand": 1, "upgrade": {"block": 13},
		},
		{
			"id": "bloodied_hooks", "name": "Bloodied Hooks", "hero": "anteater", "type": "attack", "rarity": "common",
			"cost": 1, "target": "enemy", "art": ART_CARD + "moundwarden_bloodied_hooks.png",
			"health_cost": 3, "damage": 6, "hits": 2, "debuffs": {"vulnerable": 1},
			"upgrade": {"damage": 8, "debuffs": {"vulnerable": 2}},
		},
		{
			"id": "red_dust", "name": "Red Dust", "hero": "anteater", "type": "skill", "rarity": "common",
			"cost": 1, "target": "all_enemies", "art": ART_CARD + "moundwarden_red_dust.png",
			"block": 5, "debuffs": {"weak": 1}, "upgrade": {"block": 8, "debuffs": {"weak": 2}},
		},
		{
			"id": "deep_forage", "name": "Deep Forage", "hero": "anteater", "type": "skill", "rarity": "uncommon",
			"cost": 1, "target": "self", "art": ART_CARD + "anteater_forage.png",
			"block": 5, "special": "heal_from_exhaust", "special_val": 10, "exhaust": true,
			"upgrade": {"block": 8, "special_val": 14},
		},
		{
			"id": "deep_roots", "name": "Deep Roots", "hero": "anteater", "type": "power", "rarity": "uncommon",
			"cost": 2, "target": "self", "art": ART_CARD + "moundwarden_deep_forage.png",
			"buffs": {"deep_roots": 1}, "upgrade": {"buffs": {"deep_roots": 2}},
		},
		{
			"id": "bloodlust", "name": "Bloodlust", "hero": "anteater", "type": "power", "rarity": "uncommon",
			"cost": 1, "target": "self", "art": ART_CARD + "anteater_blood.png",
			"buffs": {"bloodlust": 2}, "upgrade": {"buffs": {"bloodlust": 3}},
		},
		{
			"id": "blood_pact", "name": "Blood Pact", "hero": "anteater", "type": "power", "rarity": "uncommon",
			"cost": 1, "target": "self", "art": ART_CARD + "anteater_armor.png",
			"buffs": {"blood_pact": 4}, "upgrade": {"buffs": {"blood_pact": 5}},
		},
		{
			"id": "earthen_armor", "name": "Earthen Armor", "hero": "anteater", "type": "power", "rarity": "uncommon",
			"cost": 1, "target": "self", "art": ART_CARD + "moundwarden_earthen_armor.png",
			"buffs": {"blood_guard": 3}, "upgrade": {"buffs": {"blood_guard": 5}},
		},
		{
			"id": "dig_in", "name": "Dig In", "hero": "anteater", "type": "skill", "rarity": "uncommon",
			"cost": 2, "target": "self", "art": ART_CARD + "moundwarden_dig_in.png",
			"play_exhaust": true, "upgrade": {"cost": 1},
		},
		{
			"id": "pay_in_blood", "name": "Pay in Blood", "hero": "anteater", "type": "skill", "rarity": "uncommon",
			"cost": 0, "target": "self", "art": ART_CARD + "moundwarden_pay_in_blood.png",
			"health_cost": 5, "gain_energy": 1, "draw": 2, "exhaust": true,
			"upgrade": {"health_cost": 4, "gain_energy": 2},
		},
		{
			"id": "feast_below", "name": "Feast Below", "hero": "anteater", "type": "skill", "rarity": "rare",
			"cost": 1, "target": "self", "art": ART_CARD + "moundwarden_feast_below.png",
			"compress": true, "exhaust": true, "upgrade": {"draw": 1},
		},
		{
			"id": "thorn_bastion", "name": "Thorn Bastion", "hero": "anteater", "type": "power", "rarity": "rare",
			"cost": 2, "target": "self", "art": ART_CARD + "moundwarden_thorn_bastion.png",
			"buffs": {"thorns": 3, "metallicize": 1}, "upgrade": {"buffs": {"thorns": 4, "metallicize": 2}},
		},
		{
			"id": "last_reserves", "name": "Last Reserves", "hero": "anteater", "type": "attack", "rarity": "rare",
			"cost": 2, "target": "all_enemies", "art": ART_CARD + "moundwarden_last_reserves.png",
			"health_cost": 6, "damage": 18, "block": 4,
			"upgrade": {"health_cost": 5, "damage": 23, "block": 6},
		},

		# ==================== DOG & CAT CARDS ====================
		{
			"id": "ember_swipe", "name": "Ember's Swipe", "hero": "duo", "partner": "cat",
			"type": "attack", "rarity": "starter", "cost": 1, "target": "enemy",
			"art": ART_CARD + "duo_cat.png", "damage": 6, "upgrade": {"damage": 9},
		},
		{
			"id": "bramble_guard", "name": "Bramble's Guard", "hero": "duo", "partner": "dog",
			"type": "skill", "rarity": "starter", "cost": 1, "target": "self",
			"art": ART_CARD + "duo_dog.png", "block": 5, "upgrade": {"block": 8},
		},
		{
			"id": "warning_bark", "name": "Warning Bark", "hero": "duo", "partner": "dog",
			"type": "skill", "rarity": "starter", "cost": 1, "target": "enemy",
			"art": ART_CARD + "duo_dog.png", "block": 7, "debuffs": {"weak": 1},
			"upgrade": {"block": 10, "debuffs": {"weak": 2}},
		},
		{
			"id": "darting_pounce", "name": "Darting Pounce", "hero": "duo", "partner": "cat",
			"type": "attack", "rarity": "starter", "cost": 1, "target": "enemy",
			"art": ART_CARD + "duo_cat.png", "damage": 7, "relay_damage": 6,
			"upgrade": {"damage": 9, "relay_damage": 8},
		},
		{
			"id": "shielding_dash", "name": "Shielding Dash", "hero": "duo", "partner": "dog",
			"type": "skill", "rarity": "common", "cost": 1, "target": "self",
			"art": ART_CARD + "duo_dog.png", "block": 6, "relay_block": 4,
			"upgrade": {"block": 8, "relay_block": 5},
		},
		{
			"id": "rake_and_run", "name": "Rake and Run", "hero": "duo", "partner": "cat",
			"type": "attack", "rarity": "common", "cost": 1, "target": "enemy",
			"art": ART_CARD + "duo_cat.png", "damage": 7, "debuffs": {"scent": 2},
			"upgrade": {"damage": 10, "debuffs": {"scent": 3}},
		},
		{
			"id": "heel_guard", "name": "Heel Guard", "hero": "duo", "partner": "dog",
			"type": "skill", "rarity": "common", "cost": 1, "target": "self",
			"art": ART_CARD + "duo_dog.png", "block": 8, "fetch": true, "exhaust": true,
			"upgrade": {"block": 11},
		},
		{
			"id": "rooftop_step", "name": "Rooftop Step", "hero": "duo", "partner": "cat",
			"type": "skill", "rarity": "common", "cost": 0, "target": "self",
			"art": ART_CARD + "duo_cat.png", "block": 3, "exhaust": true, "relay_draw": 1,
			"upgrade": {"block": 5, "relay_draw": 2},
		},
		{
			"id": "bay_and_bite", "name": "Bay and Bite", "hero": "duo", "partner": "dog",
			"type": "attack", "rarity": "common", "cost": 1, "target": "enemy",
			"art": ART_CARD + "duo_dog.png", "damage": 8, "debuffs": {"scent": 1},
			"upgrade": {"damage": 11, "debuffs": {"scent": 2}},
		},
		{
			"id": "tandem_charge", "name": "Tandem Charge", "hero": "duo",
			"type": "attack", "rarity": "common", "cost": 1, "target": "all_enemies",
			"art": ART_CARD + "duo_tandem.png", "damage": 3, "hits": 2, "upgrade": {"damage": 5},
		},
		{
			"id": "sentinel_bark", "name": "Sentinel Bark", "hero": "duo", "partner": "dog",
			"type": "power", "rarity": "uncommon", "cost": 1, "target": "self",
			"art": ART_CARD + "duo_dog.png", "buffs": {"metallicize": 3},
			"upgrade": {"buffs": {"metallicize": 4}},
		},
		{
			"id": "strike_from_cover", "name": "Strike from Cover", "hero": "duo", "partner": "cat",
			"type": "attack", "rarity": "uncommon", "cost": 1, "target": "enemy",
			"art": ART_CARD + "duo_cat.png", "damage": 10, "relay_damage": 8,
			"upgrade": {"damage": 13, "relay_damage": 10},
		},
		{
			"id": "crossing_paths", "name": "Crossing Paths", "hero": "duo",
			"type": "skill", "rarity": "uncommon", "cost": 1, "target": "self",
			"art": ART_CARD + "duo_tandem.png", "block": 7, "draw": 2,
			"upgrade": {"block": 10, "draw": 2},
		},
		{
			"id": "scent_of_trouble", "name": "Scent of Trouble", "hero": "duo", "partner": "dog",
			"type": "skill", "rarity": "uncommon", "cost": 0, "target": "all_enemies",
			"art": ART_CARD + "duo_dog.png", "block": 5, "debuffs": {"scent": 2},
			"upgrade": {"block": 8, "debuffs": {"scent": 3}},
		},
		{
			"id": "claim_the_den", "name": "Claim the Den", "hero": "duo",
			"type": "power", "rarity": "rare", "cost": 2, "target": "self",
			"art": ART_CARD + "duo_den.png", "buffs": {"thorns": 2, "metallicize": 2},
			"upgrade": {"buffs": {"thorns": 4, "metallicize": 3}},
		},
		{
			"id": "two_against_the_pride", "name": "Two Against the Pride", "hero": "duo",
			"type": "attack", "rarity": "rare", "cost": 2, "target": "all_enemies",
			"art": ART_CARD + "duo_tandem.png", "damage": 15, "special": "replay",
			"upgrade": {"damage": 20},
		},
		{
			"id": "ember_ambush", "name": "Ember's Ambush", "hero": "duo", "partner": "cat",
			"type": "attack", "rarity": "rare", "cost": 2, "target": "enemy",
			"art": ART_CARD + "duo_cat.png", "damage": 19, "relay_damage": 11,
			"upgrade": {"damage": 24, "relay_damage": 14},
		},

		# ==================== NEUTRAL / COLORLESS CARDS ====================
		{
			"id": "quick_slash", "name": "Flash Strike", "hero": "neutral", "type": "attack", "rarity": "uncommon",
			"cost": 0, "target": "enemy", "art": ART_CARD + "card_claw_strike.png",
			"damage": 5, "hits": 1, "draw": 1,
			"upgrade": {"damage": 8, "draw": 1}
		},
		{
			"id": "fortify", "name": "Savanna Bastion", "hero": "neutral", "type": "skill", "rarity": "uncommon",
			"cost": 1, "target": "self", "art": ART_CARD + "card_defend.png",
			"block": 12, "exhaust": true,
			"upgrade": {"block": 16}
		},
		{
			"id": "adrenaline_surge", "name": "Primal Surge", "hero": "neutral", "type": "skill", "rarity": "rare",
			"cost": 0, "target": "self", "art": ART_CARD + "card_berserk.png",
			"gain_energy": 1, "draw": 2, "exhaust": true,
			"upgrade": {"gain_energy": 2, "draw": 2}
		},
		{
			"id": "savanna_mend", "name": "Savanna Mend", "hero": "neutral", "type": "skill", "rarity": "rare",
			"cost": 1, "target": "self", "art": ART_CARD + "card_scheme.png",
			"heal": 7, "exhaust": true,
			"upgrade": {"heal": 11}
		},
		{
			"id": "intimidate", "name": "Feral Glare", "hero": "neutral", "type": "skill", "rarity": "uncommon",
			"cost": 0, "target": "all_enemies", "art": ART_CARD + "card_roar.png",
			"debuffs": {"weak": 2, "vulnerable": 1}, "exhaust": true,
			"upgrade": {"debuffs": {"weak": 3, "vulnerable": 2}}
		},
		{
			"id": "hunters_mark", "name": "Hunter's Mark", "hero": "neutral", "type": "skill", "rarity": "uncommon",
			"cost": 0, "target": "enemy", "art": ART_CARD + "card_claw_strike.png",
			"debuffs": {"vulnerable": 3}, "exhaust": true,
			"upgrade": {"debuffs": {"vulnerable": 5}}
		},
		{
			"id": "stone_skin", "name": "Obsidian Ward", "hero": "neutral", "type": "skill", "rarity": "rare",
			"cost": 1, "target": "self", "art": ART_CARD + "card_defend.png",
			"block": 7, "buffs": {"artifact": 1}, "exhaust": true,
			"upgrade": {"block": 10, "buffs": {"artifact": 2}}
		},
		{
			"id": "ancient_totem", "name": "Ancient Totem", "hero": "neutral", "type": "power", "rarity": "rare",
			"cost": 1, "target": "self", "art": ART_CARD + "card_power.png",
			"buffs": {"metallicize": 2, "regen": 2},
			"upgrade": {"buffs": {"metallicize": 3, "regen": 3}}
		},

		{
			"id": "armadillo_strike", "name": "Claw Strike", "hero": "armadillo", "type": "attack",
			"rarity": "starter", "cost": 1, "target": "enemy", "damage": 6, "upgrade": {"damage": 9},
		},
		{
			"id": "armadillo_defend", "name": "Curl Up", "hero": "armadillo", "type": "skill",
			"rarity": "starter", "cost": 1, "target": "self", "block": 5, "upgrade": {"block": 8},
		},
		{
			"id": "armadillo_tumble", "name": "Tumble", "hero": "armadillo", "type": "attack",
			"rarity": "starter", "cost": 1, "target": "enemy", "damage": 4, "hits": 2,
			"upgrade": {"damage": 5}, "art": ART_CARD + "expansion/armadillo_01.png",
		},
		{
			"id": "armadillo_tuck", "name": "Buckle In", "hero": "armadillo", "type": "skill",
			"rarity": "common", "cost": 1, "target": "self", "block": 8,
			"upgrade": {"block": 11}, "art": ART_CARD + "expansion/armadillo_11.png",
		},
		{
			"id": "armadillo_dig", "name": "Dig Deep", "hero": "armadillo", "type": "skill",
			"rarity": "starter", "cost": 1, "target": "self", "draw": 2,
			"upgrade": {"draw": 3}, "art": ART_CARD + "expansion/armadillo_22.png",
		},
		# ==================== STATUS CARDS ====================
		{
			"id": "wound", "name": "Wound", "hero": "status", "type": "status", "rarity": "special",
			"cost": -1, "target": "self", "art": ART_CARD + "card_claw_strike.png",
			"unplayable": true
		},
		{
			"id": "dazed", "name": "Dazed", "hero": "status", "type": "status", "rarity": "special",
			"cost": -1, "target": "self", "art": ART_CARD + "card_roar.png",
			"unplayable": true, "ethereal": true
		},
		{
			"id": "burn", "name": "Sunburn", "hero": "status", "type": "status", "rarity": "special",
			"cost": -1, "target": "self", "art": ART_CARD + "card_berserk.png",
			"unplayable": true, "end_turn_damage": 2
		},
		{
			"id": "injury", "name": "Injury", "hero": "status", "type": "curse", "rarity": "special",
			"cost": -1, "target": "self", "art": ART_CARD + "card_claw_strike.png",
			"unplayable": true
		},
	]
	for c in list:
		if c["hero"] not in ["anteater", "duo"] and not (c.hero == "armadillo" and c.has("art")):
			c["art"] = ART_CARD + "unique/" + str(c["id"]) + ".png"
		CARDS[c["id"]] = c

	CARDS.shark_dredge = {
		"id":"shark_dredge", "name":"Dredge", "hero":"shark", "rarity":"rare",
		"type":"skill", "target":"self", "art":ART_CARD + "expansion/shark_03.png",
		"cost":2, "dredge":true, "exhaust":true, "upgrade":{"cost":1},
	}

	# Generated only in combat. Use the shark jaw illustration for Bite.
	CARDS.shark_bite = {
		"id":"shark_bite", "name":"Bite", "hero":"shark", "rarity":"special",
		"type":"attack", "target":"enemy", "art":ART_CARD + "unique/megalodon_jaws.png",
		"cost":0, "damage":4, "draw":1, "exhaust":true,
	}

func make_card_instance(card_id: String, upgraded: bool = false) -> Dictionary:
	var base: Dictionary = CARDS.get(card_id, CARDS["tiger_strike"]).duplicate(true)
	base["upgraded"] = false
	if upgraded:
		upgrade_card_instance(base)
	return base

func upgrade_card_instance(card: Dictionary) -> void:
	if card.get("upgraded", false) or not card.has("upgrade"):
		return
	card["upgraded"] = true
	var upg: Dictionary = card["upgrade"]
	for k in upg.keys():
		if typeof(upg[k]) == TYPE_DICTIONARY and card.has(k) and typeof(card[k]) == TYPE_DICTIONARY:
			var merged: Dictionary = card[k].duplicate(true)
			for dk in upg[k].keys():
				merged[dk] = upg[k][dk]
			card[k] = merged
		else:
			card[k] = upg[k]
			if card.get("etch",{}).has(k):
				card[k] = maxi(0, int(card[k]) + int(card.etch[k]))
	if card.get("burnout",false): card.exhaust = true

func get_card_display_name(card: Dictionary) -> String:
	var suffix := "+" if card.get("upgraded",false) else ""
	if card.get("masterwork",false): suffix = "++"
	elif card.has("etch"): suffix += " ✦"
	return card["name"] + suffix

func _predator_text(card: Dictionary) -> String:
	if card.has("fatal_hp"):
		return "If fatal, gain %d Max HP." % card.fatal_hp
	var effect: Dictionary = card.combo
	var extra := COMBO_HIT_BONUS if card.type == "attack" else 0
	if effect.has("double"): return "Combo: Double damage, then +%d." % extra
	if effect.has("damage"): return "Combo: Deal %d more damage." % (effect.damage + extra)
	var label := "Combo: "
	if extra > 0: label += "+%d damage. " % extra
	if effect.has("block"): return label + "Gain %d more Block." % effect.block
	if effect.has("energy"): return label + "Gain %d Energy." % effect.energy
	if effect.has("heal"): return label + "Heal %d HP." % effect.heal
	return label + ("Draw 1 card." if effect.draw == 1 else "Draw %d cards." % effect.draw)

func _bonus_text(card: Dictionary) -> String:
	var condition := str(card.bonus_if)
	var amount := int(card.bonus_damage)
	match condition:
		"artifact": return "Spend 1 Artifact if available for +%d damage." % amount
		"rapid": return "+%d damage after another Attack this turn." % amount
		"weak", "poison": return "+%d damage if the enemy has %s." % [amount, condition.capitalize()]
		_: return "+%d damage if you have %s." % [amount, condition.capitalize()]

func _all_ants_text(card: Dictionary, preview_dmg: int, preview_blk: int) -> String:
	var attack := card.has("damage")
	var total := preview_dmg if attack else preview_blk
	var effect := "Deal %d damage" if attack else "Gain %d Block"
	var rate := int(card.damage if attack else card.block)
	var text := "Spend all Ants. " + (effect % rate) + " per Ant."
	if total >= 0:
		text += " (%d total)" % total
	return text

func _block_text(card: Dictionary, amount: String, preview_blk: int) -> String:
	if card.has("x_block") and preview_blk < 0: return "Gain %s Block X times." % amount
	if preview_blk < 0 and card.has("block_per_constrict"):
		return "Gain %s Block + %d per Constrict card in your deck." % [amount, card.block_per_constrict]
	return "Gain %s Block." % amount

func get_card_description_bbcode(card: Dictionary, preview_dmg: int = -1, preview_blk: int = -1, conditional_active := false) -> String:
	if card.has("all_ants"): return _all_ants_text(card, preview_dmg, preview_blk)
	var parts: Array[String] = []
	if card.get("unplayable", false):
		parts.append("[color=#b8a8a0]Unplayable.[/color]")
	if card.has("health_cost"):
		parts.append("Spend %d HP (keep 1)." % int(card["health_cost"]))
	if card.has("damage"):
		var base_dmg := int(card["damage"])
		var dmg := preview_dmg if preview_dmg >= 0 else base_dmg
		var dmg_str := str(dmg)
		if preview_dmg >= 0 and dmg > base_dmg:
			dmg_str = "[color=#4dff79][b]%d[/b][/color]" % dmg
		elif preview_dmg >= 0 and dmg < base_dmg:
			dmg_str = "[color=#ff524d][b]%d[/b][/color]" % dmg
		var hits := int(card.get("hits", 1))
		var target_str := "ALL enemies" if card.get("target") == "all_enemies" else ""
		if card.has("x_damage"):
			parts.append("Deal %s damage X times." % dmg_str)
		elif hits > 1:
			parts.append("Deal %s damage %d times%s." % [dmg_str, hits, (" to " + target_str) if target_str != "" else ""])
		else:
			parts.append("Deal %s damage%s." % [dmg_str, (" to " + target_str) if target_str != "" else ""])
	if card.has("block"):
		var base_blk := int(card.get("block", 0))
		var blk := preview_blk if preview_blk >= 0 else base_blk
		var blk_str := str(blk)
		if preview_blk >= 0 and blk > base_blk:
			blk_str = "[color=#4dff79][b]%d[/b][/color]" % blk
		elif preview_blk >= 0 and blk < base_blk:
			blk_str = "[color=#ff524d][b]%d[/b][/color]" % blk
		parts.append(_block_text(card, blk_str, preview_blk))
	if card.has("antivenom"):
		parts.append("Gain Block equal to the target’s Poison.")
	if card.has("heal"):
		parts.append("Heal %d HP." % int(card["heal"]))
	if card.has("climb"):
		parts.append("[color=#4dff9e]Climb[/color] for %d turn%s." % [card.climb, "" if card.climb == 1 else "s"])
	if card.has("debuffs"):
		var tgt := "ALL enemies" if card.get("target") == "all_enemies" else "target"
		for k in card["debuffs"].keys():
			parts.append("Apply %d %s%s." % [int(card["debuffs"][k]), k.capitalize(), (" to " + tgt) if card.get("target") == "all_enemies" else ""])
	if card.has("buffs"):
		for k in card["buffs"].keys():
			var val := int(card["buffs"][k])
			match k:
				"tenacity": parts.append("Gain %d Biteback each turn." % val)
				"ritual":
					parts.append("At start of turn, gain %d Strength." % val)
				"ants":
					parts.append("Recruit %d %s." % [val, "Ant" if val == 1 else "Ants"])
				"forage":
					parts.append("The first time you heal each turn, gain %d Strength." % val)
				"unstoppable": parts.append("Whenever you trigger Combo, gain %d Block." % val)
				"colony_instinct": parts.append("Copy the first Merge card you play each turn into your hand.")
				"prowl": parts.append("Each Skill makes your next Attack this turn cost %d less." % val)
				"boulder_discount": parts.append("Your next Attack costs %d less." % val)
				"prowl_discount": parts.append("Your next Attack this turn costs %d less." % val)
				"twin_fangs": parts.append("Play your next Attack this turn twice.")
				"prowl_guard": parts.append("Gain %d Block on your first discounted Attack each turn." % val)
				"prowl_draw": parts.append("Draw %d whenever you play a discounted Attack." % val)
				"emerald_moon": parts.append("Poison on enemies no longer decreases.")
				"contagion": parts.append("Single-target cards apply their Poison to ALL enemies.")
				"shed_guard": parts.append("Gain %d Block whenever a card evolves." % val)
				"hunt_guard": parts.append("Vulnerable enemies deal 50% less Attack damage to you. Does not stack.")
				"hunt_draw": parts.append("Draw %d per Attack card against a Vulnerable enemy." % val)
				"fortified": parts.append("Keep up to %d Block between turns." % val)
				"exhaust_block": parts.append("Gain %d Block whenever you Exhaust a card." % val)
				"bite_heal": parts.append("Heal 1 HP whenever you play a Bite.")
				"circling_teeth": parts.append("At the start of each turn, add a Bite to your discard pile.")
				"exhaust_replay": parts.append("At turn start, replay the latest exhausted Attack for free. Once per card.")
				"empty_draw": parts.append("Draw %d the first time you empty your hand each turn." % val)
				"discard_energy": parts.append("Gain %d Energy on your first discard each turn." % val)
				"deep_roots": parts.append("The first time you Exhaust a card each turn, draw %d %s." % [val, "card" if val == 1 else "cards"])
				"bloodlust": parts.append("The first time you pay HP for a card each turn, gain %d Strength." % val)
				"blood_pact": parts.append("At turn end, heal %d HP if you paid HP for a card this turn." % val)
				"blood_guard":
					parts.append("Whenever you pay HP for a card, gain %d Block." % val)
				"crystal_guard":
					parts.append("Whenever your Crystals burst, gain %d Block." % val)
				"noxious":
					parts.append("At start of turn, apply %d Poison to ALL." % val)
				"thousand_cuts":
					parts.append("Whenever you play a card, deal %d dmg to ALL." % val)
				"aerie":
					parts.append("At start of turn, gain %d [color=#5cd6ff]Soar[/color]." % val)
				"feather_guard":
					parts.append("Gain %d Block before each Wind Feather hits." % val)
				"soar":
					parts.append("Gain %d [color=#5cd6ff]Soar[/color]." % val)
				"submerge":
					parts.append("[color=#42e3ff]Submerge[/color] %d." % val)
				"pack":
					parts.append("Gain %d [color=#c49bff]Pack[/color]." % val)
				_:
					parts.append("Gain %d %s." % [val, k.capitalize()])
	if card.has("self_debuffs"):
		for k in card["self_debuffs"].keys():
			parts.append("Gain %d %s." % [int(card["self_debuffs"][k]), k.capitalize()])
	if card.has("advance"):
		parts.append("Evolve all Shed cards in your hand." if card.advance == "hand" else "Evolve all Shed cards.")
	if card.has("draw"):
		parts.append("Draw %d %s." % [int(card["draw"]), "card" if int(card["draw"]) == 1 else "cards"])
	if card.has("gain_energy"):
		parts.append("Gain %d Energy." % int(card["gain_energy"]))
	if card.has("add_cards"):
		var add_name := str(CARDS[card.add_cards[0]].name) + ("s" if card.add_cards.size() > 1 else "")
		parts.append("Add %d %s to hand." % [card["add_cards"].size(), add_name])
	if card.has("special"):
		match card["special"]:
			"double_if_vulnerable":
				parts.append("Deals double damage if target is Vulnerable.")
			"multiply_poison":
				var m := int(card.get("special_val", 2))
				parts.append("%s target's Poison." % ("Triple" if m >= 3 else "Double"))
			"soar_burst":
				parts.append("Spend all Soar for 4 extra damage per stack.")
			"energy_if_soar":
				parts.append("If you have Soar, gain 1 Energy.")
			"double_if_submerged":
				parts.append("Deals double damage if you are Submerged.")
			"energy_if_submerged":
				parts.append("If you are Submerged, gain 1 Energy.")
			"pack_burst", "alpha_pack_burst":
				parts.append("+%d damage per Pack." % PACK_DAMAGE[card.special])
			"trigger_pack":
				var tv := int(card.get("special_val", 1))
				parts.append("Trigger your Pack immediately%s." % (" twice" if tv >= 2 else ""))
			"energy_if_pack":
				parts.append("With 4+ Pack, gain 1 Energy.")
			"energy_after_attack":
				parts.append("If you attacked this turn, gain 1 Energy.")
			"climb_counter":
				parts.append("First Climb dodge each turn hits back for 4. No stacking.")
			"heal_from_exhaust":
				parts.append("Heal 2 HP per card already Exhausted this combat, up to %d HP." % int(card["special_val"]))
	if card.has("end_turn_damage"):
		parts.append("At end of turn, take %d damage." % int(card["end_turn_damage"]))
	if card.get("ethereal", false):
		parts.append("[color=#9bb2ff]Ethereal.[/color]")
	if card.has("dredge"):
		parts.append("Exhaust your draw pile. Fill your hand with random cards from Exhaust.")
	if card.get("exhaust", false):
		parts.append("[color=#d4b48c]Exhaust.[/color]")
	if conditional_active and preview_blk >= 0 and card.get("combo", {}).has("block"):
		parts.append("Combo included.")
	elif card.has("combo") or card.has("fatal_hp"):
		parts.append(_predator_text(card))
	if card.has("bonus_if"):
		parts.append(_bonus_text(card))
	if card.has("starlit"):
		parts.append("Play one marked card. Return the other to the draw pile.")
	var gift_text := preload("res://scripts/core/BlessingCards.gd").text(card)
	if not gift_text.is_empty():
		parts.append(gift_text)
	parts.append_array(_describe_tricks(card, conditional_active and (preview_dmg >= 0 or preview_blk >= 0), preview_dmg >= 0))
	parts.append_array(_describe_partner(card, true, conditional_active))
	if card.has("slash_damage") and preview_dmg < 0:
		parts.append("+%d damage with Slash awake." % card.slash_damage)
	if card.has("slash_block") and preview_blk < 0:
		parts.append("+%d Block with Slash awake." % card.slash_block)
	if card.has("slash_heal"):
		parts.append("Heal Slash for %d HP if awake." % card.slash_heal)
	return " ".join(parts)

func get_card_description(card: Dictionary, preview_dmg: int = -1, preview_blk: int = -1) -> String:
	if card.has("all_ants"): return _all_ants_text(card, preview_dmg, preview_blk)
	var parts: Array[String] = []
	if card.get("unplayable", false):
		parts.append("Unplayable.")
	if card.has("ant_cost"): parts.append("Costs %d Ants." % card.ant_cost)
	if card.has("health_cost"):
		parts.append("Spend %d HP. Requires at least 1 HP left." % int(card["health_cost"]))
	if card.has("damage"):
		var dmg := preview_dmg if preview_dmg >= 0 else int(card["damage"])
		var hits := int(card.get("hits", 1))
		var target_str := "ALL enemies" if card.get("target") == "all_enemies" else ""
		if card.has("x_damage"):
			parts.append("Deal %d damage X times." % dmg)
		elif hits > 1:
			parts.append("Deal %d damage %d times%s." % [dmg, hits, (" to " + target_str) if target_str != "" else ""])
		else:
			parts.append("Deal %d damage%s." % [dmg, (" to " + target_str) if target_str != "" else ""])
	if card.has("block"):
		var blk := preview_blk if preview_blk >= 0 else int(card["block"])
		parts.append(_block_text(card, str(blk), preview_blk))
	if card.has("antivenom"):
		parts.append("Gain Block equal to the target’s Poison.")
	if card.has("heal"):
		parts.append("Heal %d HP." % int(card["heal"]))
	if card.has("climb"):
		parts.append("Climb for %d turn%s." % [card.climb, "" if card.climb == 1 else "s"])
	if card.has("debuffs"):
		var tgt := "ALL enemies" if card.get("target") == "all_enemies" else "target"
		for k in card["debuffs"].keys():
			parts.append("Apply %d %s%s." % [int(card["debuffs"][k]), k.capitalize(), (" to " + tgt) if card.get("target") == "all_enemies" else ""])
	if card.has("buffs"):
		for k in card["buffs"].keys():
			var val := int(card["buffs"][k])
			match k:
				"tenacity": parts.append("Gain %d Biteback each turn." % val)
				"ritual":
					parts.append("At start of turn, gain %d Strength." % val)
				"ants":
					parts.append("Recruit %d %s." % [val, "Ant" if val == 1 else "Ants"])
				"forage":
					parts.append("The first time you heal each turn, gain %d Strength." % val)
				"unstoppable": parts.append("Whenever you trigger Combo, gain %d Block." % val)
				"colony_instinct": parts.append("Copy the first Merge card you play each turn into your hand.")
				"prowl": parts.append("Each Skill makes your next Attack this turn cost %d less." % val)
				"boulder_discount": parts.append("Your next Attack costs %d less." % val)
				"prowl_discount": parts.append("Your next Attack this turn costs %d less." % val)
				"twin_fangs": parts.append("Play your next Attack this turn twice.")
				"prowl_guard": parts.append("Gain %d Block on your first discounted Attack each turn." % val)
				"prowl_draw": parts.append("Draw %d whenever you play a discounted Attack." % val)
				"emerald_moon": parts.append("Poison on enemies no longer decreases.")
				"contagion": parts.append("Single-target cards apply their Poison to ALL enemies.")
				"shed_guard": parts.append("Gain %d Block whenever a card evolves." % val)
				"hunt_guard": parts.append("Vulnerable enemies deal 50% less Attack damage to you. Does not stack.")
				"hunt_draw": parts.append("Draw %d per Attack card against a Vulnerable enemy." % val)
				"fortified": parts.append("Keep up to %d Block between turns." % val)
				"exhaust_block": parts.append("Gain %d Block whenever you Exhaust a card." % val)
				"bite_heal": parts.append("Heal 1 HP whenever you play a Bite.")
				"circling_teeth": parts.append("At the start of each turn, add a Bite to your discard pile.")
				"exhaust_replay": parts.append("At turn start, replay the latest exhausted Attack for free. Once per card.")
				"empty_draw": parts.append("Draw %d the first time you empty your hand each turn." % val)
				"discard_energy": parts.append("Gain %d Energy on your first discard each turn." % val)
				"deep_roots": parts.append("The first time you Exhaust a card each turn, draw %d %s." % [val, "card" if val == 1 else "cards"])
				"bloodlust": parts.append("The first time you pay HP for a card each turn, gain %d Strength." % val)
				"blood_pact": parts.append("At turn end, heal %d HP if you paid HP for a card this turn." % val)
				"blood_guard":
					parts.append("Whenever you pay HP for a card, gain %d Block." % val)
				"crystal_guard":
					parts.append("Whenever your Crystals burst, gain %d Block." % val)
				"noxious":
					parts.append("At start of turn, apply %d Poison to ALL." % val)
				"thousand_cuts":
					parts.append("Whenever you play a card, deal %d dmg to ALL." % val)
				"aerie":
					parts.append("At start of turn, gain %d Soar." % val)
				"feather_guard":
					parts.append("Gain %d Block before each Wind Feather hits." % val)
				"soar":
					parts.append("Gain %d Soar." % val)
				"submerge":
					parts.append("Submerge %d." % val)
				"pack":
					parts.append("Gain %d Pack." % val)
				_:
					parts.append("Gain %d %s." % [val, k.capitalize()])
	if card.has("self_debuffs"):
		for k in card["self_debuffs"].keys():
			parts.append("Gain %d %s." % [int(card["self_debuffs"][k]), k.capitalize()])
	if card.has("advance"):
		parts.append("Evolve all Shed cards in your hand." if card.advance == "hand" else "Evolve all Shed cards.")
	if card.has("draw"):
		parts.append("Draw %d %s." % [int(card["draw"]), "card" if int(card["draw"]) == 1 else "cards"])
	if card.has("gain_energy"):
		parts.append("Gain %d Energy." % int(card["gain_energy"]))
	if card.has("add_cards"):
		var add_name := str(CARDS[card.add_cards[0]].name) + ("s" if card.add_cards.size() > 1 else "")
		parts.append("Add %d %s to hand." % [card["add_cards"].size(), add_name])
	if card.has("special"):
		match card["special"]:
			"double_if_vulnerable":
				parts.append("Deals double damage if target is Vulnerable.")
			"multiply_poison":
				var m := int(card.get("special_val", 2))
				parts.append("%s target's Poison." % ("Triple" if m >= 3 else "Double"))
			"soar_burst":
				parts.append("Spend all Soar for 4 extra damage per stack.")
			"energy_if_soar":
				parts.append("If you have Soar, gain 1 Energy.")
			"double_if_submerged":
				parts.append("Deals double damage if you are Submerged.")
			"energy_if_submerged":
				parts.append("If you are Submerged, gain 1 Energy.")
			"pack_burst", "alpha_pack_burst":
				parts.append("+%d damage per Pack." % PACK_DAMAGE[card.special])
			"trigger_pack":
				var tv := int(card.get("special_val", 1))
				parts.append("Trigger your Pack immediately%s." % (" twice" if tv >= 2 else ""))
			"energy_if_pack":
				parts.append("With 4+ Pack, gain 1 Energy.")
			"energy_after_attack":
				parts.append("If you attacked this turn, gain 1 Energy.")
			"climb_counter":
				parts.append("For this combat, your first Climb dodge each turn deals 4 damage to the attacker. Does not stack.")
			"heal_from_exhaust":
				parts.append("Heal 2 HP per card already Exhausted this combat, up to %d HP." % int(card["special_val"]))
	if card.has("end_turn_damage"):
		parts.append("At end of turn, take %d damage." % int(card["end_turn_damage"]))
	if card.get("ethereal", false):
		parts.append("Ethereal.")
	if card.has("dredge"):
		parts.append("Exhaust your draw pile. Fill your hand with random cards from Exhaust.")
	if card.get("exhaust", false):
		parts.append("Exhaust.")
	if card.has("combo") or card.has("fatal_hp"):
		parts.append(_predator_text(card))
	if card.has("bonus_if"):
		parts.append(_bonus_text(card))
	if card.has("starlit"):
		parts.append("Play one marked card. Return the other to the draw pile.")
	var gift_text := preload("res://scripts/core/BlessingCards.gd").text(card)
	if not gift_text.is_empty():
		parts.append(gift_text)
	parts.append_array(_describe_tricks(card))
	parts.append_array(_describe_partner(card))
	if card.has("slash_damage") and preview_dmg < 0:
		parts.append("+%d damage with Slash awake." % card.slash_damage)
	if card.has("slash_block") and preview_blk < 0:
		parts.append("+%d Block with Slash awake." % card.slash_block)
	if card.has("slash_heal"):
		parts.append("Heal Slash for %d HP if awake." % card.slash_heal)
	return " ".join(parts)

func _describe_tricks(card: Dictionary, bonus_included := false, damage_shown := false) -> Array[String]:
	var parts: Array[String] = []
	if card.get("id") == "shark_bite": parts.append("All Bites gain 1 damage this combat.")
	if card.has("return_bites"): parts.append("Return all exhausted Bites to your hand.")
	if card.has("discard_bites"):
		var count := int(card.discard_bites)
		parts.append("Add %s to your discard pile." % ("a Bite" if count == 1 else "%d Bites" % count))
	if card.has("transform_hand"):
		parts.append("Transform a card into a Bite.")
	if card.has("damage_per_bite"):
		parts.append("Bite bonus included." if damage_shown else "+%d damage per Bite played this combat." % card.damage_per_bite)
	if card.has("discard_hand"): parts.append("Discard %d." % card.discard_hand)
	if card.has("on_discard_draw"): parts.append("When discarded, draw %d." % card.on_discard_draw)
	if card.has("on_discard_energy"): parts.append("When discarded, gain %d Energy once per turn." % card.on_discard_energy)
	if card.has("damage_per_discard"): parts.append("Discard bonus included." if damage_shown else "+%d damage per discard this turn." % card.damage_per_discard)
	if card.has("damage_per_exhaust"): parts.append("Exhaust bonus included." if damage_shown else "+%d damage per exhausted card." % card.damage_per_exhaust)
	if card.has("exhaust_hand"): parts.append("Exhaust %d other card." % card.exhaust_hand)
	if card.has("exhaust_top"): parts.append("Exhaust the top %d of your draw pile." % card.exhaust_top)
	if card.has("play_exhaust"): parts.append("Replay an exhausted Attack for free. Once per card.")
	if card.has("compress"): parts.append("Exhaust a matching pair in hand. Add an upgraded copy costing 0.")
	if card.has("fuse"): parts.append("Merge.")
	if card.has("spectral_copy"): parts.append("Add a spectral copy to hand." if not card.has("spectral") else "Add another spectral copy.")
	if card.has("reveal_top"): parts.append("See the top card of your deck this combat.")
	if card.has("play_top"): parts.append("Play the top card of your deck for free if eligible.")
	if card.has("put_on_top"): parts.append("Place a card from your hand on top of your deck.")
	if card.has("grow_damage"): parts.append("This gains %d damage each play." % card.grow_damage)
	if card.has("next_energy"): parts.append("Gain %d Energy next turn." % card.next_energy)
	if card.has("delayed_damage"): parts.append("In 2 turns, deal %d damage%s." % [card.delayed_damage," to ALL" if card.target=="all_enemies" else ""])
	if card.has("retain"): parts.append("Retain.")
	if card.has("retain_gain"): parts.append("Gain %d damage each turn held." % card.retain_gain)
	if card.has("constrict"):
		parts.append("Constrict %d%s." % [card.constrict, " ALL enemies" if card.target == "all_enemies" else ""])
	if card.get("special") == "squeeze":
		parts.append("Add the enemy’s Constrict to this damage.")
	if card.has("shed"):
		parts.append("Shed.")
	if card.get("cleanse", false):
		parts.append("Remove all debuffs.")
	if card.get("fetch", false):
		parts.append("Fetch an Attack.")
	match card.get("special", ""):
		"pursuit": parts.append("Each hit gains 4 damage per Scent.")
		"replay": parts.append("Fetch bonus included." if bonus_included else "+6 damage per hit if you used Fetch this turn.")
	return parts

func _describe_partner(card: Dictionary, in_frame := false, active := false) -> Array[String]:
	var parts: Array[String] = []
	if card.get("hero") != "duo":
		return parts
	var partner: String = card.get("partner", "")
	if partner.is_empty():
		if not in_frame: parts.append("Shared card.")
		return parts
	if not in_frame: parts.append("%s card." % partner.capitalize())
	var previous := "Cat" if partner == "dog" else "Dog"
	if active and (card.has("relay_damage") or card.has("relay_block")):
		parts.append("%s bonus included." % previous)
		return parts
	if card.has("relay_damage"):
		parts.append("After %s: +%d damage per hit." % [previous, int(card["relay_damage"])])
	if card.has("relay_block"):
		parts.append("After %s: +%d Block." % [previous, int(card["relay_block"])])
	if card.has("relay_draw"):
		parts.append("After %s: Draw %d." % [previous, int(card["relay_draw"])])
	return parts

func get_reward_card_pool(hero_id: String, rarity_filter: String = "") -> Array:
	var pool: Array = []
	for cid in CARDS.keys():
		var c: Dictionary = CARDS[cid]
		if c.get("slash", false):
			continue
		if c["hero"] != hero_id and c["hero"] != "neutral":
			continue
		if c["rarity"] in ["starter", "special"]:
			continue
		if rarity_filter != "" and c["rarity"] != rarity_filter:
			continue
		pool.append(cid)
	return pool

func _init_enemies() -> void:
	# The pride and its allies.
	ENEMIES = {
		"tusk_runner": {
			"id":"tusk_runner", "name":"Tusk Runner", "hp_min":44, "hp_max":49,
			"sprite":ART_ENEMY + "tusk_runner.png", "scale":1.0,
			"moves":[
				{"type":"defend_buff", "block":7, "buffs":{"strength":2}, "label":"Paw the Earth"},
				{"type":"attack", "damage":12, "label":"Tusk Charge"},
				{"type":"attack_debuff", "damage":5, "debuffs":{"frail":1}, "label":"Kick Dust"},
			]
		},
		"bone_kite": {
			"id":"bone_kite", "name":"Canyon Vulture", "hp_min":49, "hp_max":55,
			"sprite":ART_ENEMY + "bone_kite.png", "scale":0.98,
			"moves":[
				{"type":"attack_status", "damage":8, "status_card":"dazed", "label":"Wing Buffet"},
				{"type":"attack_debuff", "damage":6, "debuffs":{"weak": 1}, "label":"Hooked Talon"},
				{"type":"attack", "damage":4, "hits":3, "label":"Feeding Frenzy"},
			]
		},
		"marsh_maw": {
			"id":"marsh_maw", "name":"Marsh Crocodile", "hp_min":106, "hp_max":116,
			"sprite":ART_ENEMY + "marsh_maw.png", "scale":1.16,
			"moves":[
				{"type":"attack_debuff", "damage":11, "debuffs":{"vulnerable":1}, "label":"Clamp Down"},
				{"type":"attack", "damage":7, "hits":2, "label":"Death Roll"},
				{"type":"defend_buff", "block":21, "buffs":{"metallicize":4}, "label":"Sink Below"},
			]
		},
		"cinder_quill": {
			"id":"cinder_quill", "name":"Cinder Porcupine", "hp_min":88, "hp_max":98,
			"sprite":ART_ENEMY + "cinder_quill.png", "scale":1.0,
			"moves":[
				{"type":"defend_buff", "block":15, "buffs":{"thorns":3}, "label":"Raise Spines"},
				{"type":"attack_status", "damage":14, "status_card":"burn", "label":"Hot Needle"},
				{"type":"attack", "damage":6, "hits":3, "label":"Quill Fan"},
			]
		},
		"crown_bull": {
			"id":"crown_bull", "name":"Crown Buffalo", "hp_min":128, "hp_max":138,
			"sprite":ART_ENEMY + "crown_bull.png", "scale":1.16,
			"moves":[
				{"type":"attack_debuff", "damage":16, "debuffs":{"frail":2}, "label":"Horn Toss"},
				{"type":"defend_buff", "block":22, "buffs":{"strength":4}, "label":"Rally"},
				{"type":"attack", "damage":9, "hits":2, "label":"Trample"},
			]
		},
		"royal_rhino": {
			"id":"royal_rhino", "name":"Citadel Rhino", "hp_min":256, "hp_max":276,
			"sprite":ART_ENEMY + "royal_rhino.png", "scale":1.31, "is_elite":true,
			"moves":[
				{"type":"attack_status", "damage":21, "status_card":"wound", "label":"Gore"},
				{"type":"defend_buff", "block":32, "buffs":{"ritual":3}, "label":"Siege Stance"},
				{"type":"attack", "damage":28, "label":"Breach"},
				{"type":"attack", "damage":9, "hits":3, "label":"Stampede"},
			]
		},
		"lioness_scout": {
			"id": "lioness_scout", "name": "Savanna Lioness", "hp_min": 38, "hp_max": 44,
			"sprite": ART_ENEMY + "enemy_lioness.png", "scale": 1.0,
			"moves": [
				{"type": "attack", "damage": 8, "label": "Pounce"},
				{"type": "attack_debuff", "damage": 6, "debuffs": {"vulnerable": 1}, "label": "Hamstring"},
				{"type": "defend_buff", "block": 7, "buffs": {"strength": 2}, "label": "Pride Howl"},
			]
		},
		"cheetah_sprinter": {
			"id": "cheetah_sprinter", "name": "Cheetah Sprinter", "hp_min": 30, "hp_max": 36,
			"sprite": ART_ENEMY + "enemy_cheetah.png", "scale": 0.95,
			"moves": [
				{"type": "attack", "damage": 4, "hits": 2, "label": "Blur Claws"},
				{"type": "buff", "buffs": {"strength": 2}, "block": 5, "label": "Sprint"},
				{"type": "attack", "damage": 5, "hits": 2, "label": "Razor Dash"},
			]
		},
		"caracal_leaper": {
			"id": "caracal_leaper", "name": "Caracal Leaper", "hp_min": 24, "hp_max": 29,
			"sprite": ART_ENEMY + "enemy_caracal.png", "scale": 0.85,
			"moves": [
				{"type": "attack", "damage": 7, "label": "Tuft Strike"},
				{"type": "attack_debuff", "damage": 5, "debuffs": {"weak": 1}, "label": "Blinding Leap"},
				{"type": "defend", "block": 8, "label": "Crouch"},
			]
		},
		"lion_cub_60": {
			"id": "lion_cub_60", "name": "Fierce Lion Cub", "hp_min": 60, "hp_max": 60,
			"sprite": ART_ENEMY + "lion_cub.png", "scale": 0.78,
			"moves": [
				{"type": "attack", "damage": 9, "label": "Cub Pounce"},
				{"type": "attack_debuff", "damage": 6, "debuffs": {"vulnerable": 1}, "label": "Ankle Bite"},
				{"type": "defend_buff", "block": 8, "buffs": {"strength": 2}, "label": "Defiant Growl"},
			]
		},
		"lion_cub_30": {
			"id": "lion_cub_30", "name": "Stray Lion Cub", "hp_min": 30, "hp_max": 30,
			"sprite": ART_ENEMY + "stray_cub.png", "scale": 0.72,
			"moves": [
				{"type": "attack", "damage": 7, "label": "Scrappy Swipe"},
				{"type": "defend", "block": 7, "label": "Hunker Down"},
				{"type": "attack", "damage": 5, "hits": 2, "label": "Wild Scratch"},
			]
		},
		"spotted_leopard": {
			"id": "spotted_leopard", "name": "Spotted Leopard", "hp_min": 76, "hp_max": 84,
			"sprite": ART_ENEMY + "enemy_leopard.png", "scale": 1.12, "is_elite": true,
			"moves": [
				{"type": "attack_debuff", "damage": 9, "debuffs": {"vulnerable": 1}, "label": "Ambush Rake"},
				{"type": "defend_buff", "block": 10, "buffs": {"strength": 2}, "label": "Tree Stalk"},
				{"type": "attack", "damage": 7, "hits": 2, "label": "Feral Flurry"},
			]
		},
		"boss_sun_mane": {
			"id": "boss_sun_mane", "name": "Sun-Mane Warden", "hp_min": 155, "hp_max": 163,
			"sprite": ART_ENEMY + "boss_sun_mane.png", "scale": 1.32, "is_boss": true,
			"moves": [
				{"type": "debuff_buff", "debuffs": {"weak": 2, "frail": 2}, "buffs": {"strength": 2}, "label": "Solar Roar"},
				{"type": "attack", "damage": 14, "label": "Blazing Claw"},
				{"type": "defend_buff", "block": 16, "buffs": {"thorns": 2}, "label": "Golden Guard"},
				{"type": "attack_status", "damage": 9, "hits": 2, "status_card": "burn", "label": "Scorching Maul"},
			]
		},

		# Act 2
		"black_panther": {
			"id": "black_panther", "name": "Shadow Panther", "hp_min": 58, "hp_max": 66,
			"sprite": ART_ENEMY + "night_prowler.png", "scale": 1.05,
			"moves": [
				{"type": "attack_debuff", "damage": 10, "debuffs": {"weak": 2}, "label": "Night Slash"},
				{"type": "attack", "damage": 6, "hits": 2, "label": "Phantom Claws"},
				{"type": "defend_buff", "block": 11, "buffs": {"strength": 2}, "label": "Shadow Meld"},
			]
		},
		"obsidian_jaguar": {
			"id": "obsidian_jaguar", "name": "Jaguar Bonebreaker", "hp_min": 72, "hp_max": 80,
			"sprite": ART_ENEMY + "enemy_jaguar.png", "scale": 1.12,
			"moves": [
				{"type": "attack", "damage": 15, "label": "Skull Crunch"},
				{"type": "defend", "block": 15, "label": "Obsidian Hide"},
				{"type": "attack_debuff", "damage": 11, "debuffs": {"vulnerable": 2}, "label": "Armor Shatter"},
			]
		},
		"shadow_panther_assassin": {
			"id": "shadow_panther_assassin", "name": "Panther Assassin", "hp_min": 108, "hp_max": 118,
			"sprite": ART_ENEMY + "night_assassin.png", "scale": 1.18, "is_elite": true,
			"moves": [
				{"type": "attack_debuff", "damage": 8, "hits": 2, "debuffs": {"frail": 1}, "label": "Twilight Rend"},
				{"type": "buff", "buffs": {"strength": 3, "thorns": 2}, "block": 12, "label": "Umbral Focus"},
				{"type": "attack_status", "damage": 16, "status_card": "wound", "label": "Silent Execution"},
			]
		},
		"boss_obsidian_jaguar": {
			"id": "boss_obsidian_jaguar", "name": "Obsidian Jaguar Sovereign", "hp_min": 235, "hp_max": 245,
			"sprite": ART_ENEMY + "obsidian_sovereign.png", "scale": 1.35, "is_boss": true,
			"moves": [
				{"type": "defend_buff", "block": 20, "buffs": {"strength": 3, "metallicize": 4}, "label": "Gorge Armor"},
				{"type": "attack_debuff", "damage": 18, "debuffs": {"vulnerable": 2}, "label": "Canyon Crusher"},
				{"type": "attack", "damage": 10, "hits": 2, "label": "Twin Obsidian Fangs"},
				{"type": "attack_status", "damage": 14, "status_card": "dazed", "label": "Earthshaker Roar"},
			]
		},

		# Mangroves and the stair
		"reed_stalker": {
			"id":"reed_stalker", "name":"Reed Stalker", "hp_min":78, "hp_max":88,
			"sprite":ART_ENEMY + "reed_stalker.png", "scale":1.08,
			"moves":[
				{"type":"attack_debuff", "damage":13, "debuffs":{"weak": 1}, "label":"Reed Cuts"},
				{"type":"defend_buff", "block":14, "buffs":{"strength":3}, "label":"Slip Below"},
				{"type":"attack", "damage":8, "hits":2, "label":"Ambush"},
			]
		},
		"boss_jade_queen": {
			"id":"boss_jade_queen", "name":"The Jade Queen", "hp_min":312, "hp_max":327,
			"sprite":ART_ENEMY + "jade_queen.png", "scale":1.4, "is_boss":true,
			"moves":[
				{"type":"attack_debuff", "damage":16, "debuffs":{"frail": 1}, "label":"Briar Wake"},
				{"type":"defend_buff", "block":22, "buffs":{"ritual":2}, "label":"Rising Tide"},
				{"type":"attack_status", "damage":19, "status_card":"dazed", "label":"Marsh Mist"},
				{"type":"attack", "damage":8, "hits":3, "label":"Riptide"},
			]
		},
		"ember_sentinel": {
			"id":"ember_sentinel", "name":"Ember Sentinel", "hp_min":109, "hp_max":123,
			"sprite":ART_ENEMY + "ember_scorpion.png", "scale":1.12,
			"moves":[
				{"type":"attack_status", "damage":15, "status_card":"burn", "label":"Coal Rain"},
				{"type":"defend_buff", "block":18, "buffs":{"thorns":3}, "label":"Molten Shell"},
				{"type":"attack", "damage":11, "hits":2, "label":"Twin Sparks"},
			]
		},
		"boss_ash_marshal": {
			"id":"boss_ash_marshal", "name":"The Ivory Colossus", "hp_min":435, "hp_max":450,
			"sprite":ART_ENEMY + "ivory_colossus.png", "scale":1.4, "is_boss":true,
			"moves":[
				{"type":"attack_status", "damage":22, "status_card":"burn", "label":"Cinder Shower"},
				{"type":"attack_debuff", "damage":19, "debuffs":{"frail":2}, "label":"Tusk Crush"},
				{"type":"attack", "damage":10, "hits":3, "label":"Thunderous Trample"},
				{"type":"defend_buff", "block":28, "buffs":{"strength":4}, "label":"Brace the Gate"},
			]
		},
		# Pride Citadel
		"royal_lion_guard": {
			"id": "royal_lion_guard", "name": "Royal Lion Guard", "hp_min": 100, "hp_max": 110,
			"sprite": ART_ENEMY + "enemy_lion_guard.png", "scale": 1.12,
			"moves": [
				{"type": "defend_buff", "block": 16, "buffs": {"strength": 2}, "label": "Phalanx"},
				{"type": "attack", "damage": 18, "label": "Halberd Cleave"},
				{"type": "attack_debuff", "damage": 12, "debuffs": {"frail": 2}, "label": "Shield Bash"},
			]
		},
		"snow_leopard_mystic": {
			"id": "snow_leopard_mystic", "name": "Snow Leopard Mystic", "hp_min": 88, "hp_max": 98,
			"sprite": ART_ENEMY + "enemy_snow_leopard.png", "scale": 1.08,
			"moves": [
				{"type": "attack_debuff", "damage": 12, "debuffs": {"weak": 2, "frail": 2}, "label": "Frost Hex"},
				{"type": "defend_buff", "block": 14, "buffs": {"ritual": 2}, "label": "Runic Chant"},
				{"type": "attack_status", "damage": 10, "hits": 2, "status_card": "dazed", "label": "Blizzard Claws"},
			]
		},
		"frost_leopard_elder": {
			"id": "frost_leopard_elder", "name": "Frost Leopard Elder", "hp_min": 150, "hp_max": 160,
			"sprite": ART_ENEMY + "frost_elder.png", "scale": 1.2, "is_elite": true,
			"moves": [
				{"type": "debuff_buff", "debuffs": {"vulnerable": 2, "weak": 2}, "buffs": {"strength": 3}, "label": "Glacial Curse"},
				{"type": "attack", "damage": 11, "hits": 2, "label": "Frozen Rend"},
				{"type": "defend_buff", "block": 20, "buffs": {"thorns": 3}, "label": "Ice Shroud"},
				{"type": "attack_status", "damage": 20, "status_card": "wound", "label": "Rime Spear"},
			]
		},
		"boss_lion_emperor": {
			"id": "boss_lion_emperor", "name": "The Lion Emperor", "hp_min": 396, "hp_max": 411,
			"sprite": ART_ENEMY + "boss_lion_emperor.png", "scale": 1.49, "is_boss": true,
			"moves": [
				{"type": "attack_debuff", "damage": 22, "debuffs": {"weak": 1}, "label": "Imperial Roar"},
				{"type": "attack_debuff", "damage": 28, "debuffs": {"vulnerable": 2}, "label": "Crown Breaker"},
				{"type": "defend_buff", "block": 24, "buffs": {"thorns": 3}, "label": "Bloodmoon Mantle"},
				{"type": "attack", "damage": 11, "hits": 3, "label": "Sovereign Rampage"},
			],
			"second_phase": {
				"name": "Bloodmoon Ascendant", "hp": 205, "block": 24, "strength": 2,
				"moves": [
					{"type": "attack", "damage": 13, "hits": 3, "label": "Bloodmoon Rampage"},
					{"type": "attack_status", "damage": 32, "status_card": "burn", "label": "Emperor's Decree"},
					{"type": "defend_buff", "block": 28, "buffs": {"strength": 2}, "label": "Unbroken Crown"},
				],
			},
		},
	}

func _init_encounters() -> void:
	ENCOUNTERS = {
		"act1_normal": [
			["tusk_runner"],
			["lioness_scout"],
			["cheetah_sprinter"],
			["caracal_leaper", "caracal_leaper"],
			["lioness_scout", "caracal_leaper"],
		],
		"act1_elite": [
			["spotted_leopard"],
			["lioness_scout", "tusk_runner"],
		],
		"act1_boss": ["boss_sun_mane"],

		"act2_normal": [
			["bone_kite", "caracal_leaper"], ["tusk_runner", "bone_kite"],
			["black_panther"],
			["obsidian_jaguar"],
			["cheetah_sprinter", "black_panther"],
			["spotted_leopard", "caracal_leaper"],
		],
		"act2_elite": [
			["shadow_panther_assassin"],
			["obsidian_jaguar", "lioness_scout"],
		],
		"act2_boss": ["boss_obsidian_jaguar"],

		"act3_normal": [
			["marsh_maw"], ["reed_stalker", "bone_kite"],
			["reed_stalker"], ["obsidian_jaguar", "caracal_leaper"],
			["reed_stalker", "cheetah_sprinter"], ["black_panther", "lioness_scout"],
		],
		"act3_elite": [["marsh_maw", "reed_stalker"], ["shadow_panther_assassin", "caracal_leaper"]],
		"act3_boss": ["boss_jade_queen"],
		"act4_normal": [
			["cinder_quill", "bone_kite"], ["marsh_maw", "caracal_leaper"],
			["ember_sentinel"], ["snow_leopard_mystic", "caracal_leaper"],
			["ember_sentinel", "lioness_scout"], ["royal_lion_guard", "cheetah_sprinter"],
		],
		"act4_elite": [["crown_bull", "cinder_quill"], ["frost_leopard_elder", "cheetah_sprinter"], ["ember_sentinel", "royal_lion_guard"]],
		"act4_boss": ["boss_ash_marshal"],
		"act5_normal": [
			["crown_bull", "snow_leopard_mystic"], ["crown_bull", "bone_kite"],
			["royal_lion_guard", "reed_stalker"],
			["snow_leopard_mystic", "ember_sentinel"],
			["royal_lion_guard", "cheetah_sprinter"],
			["black_panther", "snow_leopard_mystic"],
		],
		"act5_elite": [
			["royal_rhino"],
			["frost_leopard_elder", "royal_lion_guard"],
			["ember_sentinel", "shadow_panther_assassin"],
		],
		"act5_boss": ["boss_lion_emperor"],
	}

func _init_relics() -> void:
	const LIVING_DECK_HP := 3
	var list := [
		{"id":"watchful_eye", "name":"Watchful Eye", "rarity":"uncommon", "desc":"See the top card of your draw pile face-up.", "color":Color("65e4b4")},
		{"id":"sun_vessel", "name":"Sun Vessel", "rarity":"rare", "desc":"Keep unspent Energy between turns.", "color":Color("ffe077")},
		{"id":"resting_stone", "name":"Resting Stone", "rarity":"uncommon", "desc":"At turn end, gain 3 Block per unspent Energy.", "color":Color("65e4b4")},
		{"id":"second_sunrise", "name":"Second Sunrise", "rarity":"rare", "desc":"After turn 1, the party takes an extra turn with 1 base Energy. Keep Block. Once per combat.", "color":Color("ffe077")},
		{"id":"amber_comb", "name":"Amber Comb", "rarity":"starter", "hero":"badger", "desc":"Gain 3 Biteback each turn. Fully block a hit to deal all Biteback to the attacker.", "color":Color("ffba52")},
		{"id":"broken_fang", "name":"Broken Fang", "rarity":"uncommon", "hero":"badger", "desc":"Start combat with 1 Artifact and 5 Block.", "color":Color("ffba52")},
		{"id": "river_knot", "name": "River Knot", "rarity": "starter", "desc": "The first time you reshuffle each combat, draw 2 cards and gain 1 Energy.", "hero": "python", "color": Color("65e4b4")},
		{"id": "opal_husk", "name": "Opal Husk", "rarity": "uncommon", "desc": "Gain 3 Block whenever a card evolves.", "hero": "python", "color": Color("65e4b4")},
		{"id": "ember_talon", "name": "Raking Claw", "rarity": "uncommon", "desc": "Draw 1 card the first time you trigger Combo each turn.", "hero": "tiger", "color": Color("65e4b4")},
		{"id": "vine_knot", "name": "Canopy Knot", "rarity": "uncommon", "desc": "Gain 5 Block on your first Climb card each turn.", "hero": "chimp", "color": Color("65e4b4")},
		{"id": "sky_ring", "name": "Sky Ring", "rarity": "uncommon", "desc": "Start each combat with 3 Soar.", "hero": "eagle", "color": Color("65e4b4")},
		{"id": "reef_fin", "name": "Reef Fin", "rarity": "uncommon", "desc": "Start each combat with 2 Submerge.", "hero": "shark", "color": Color("65e4b4")},
		{"id": "moon_paw", "name": "Moon Paw", "rarity": "uncommon", "desc": "Gain 1 Pack at the start of every turn.", "hero": "wolf", "color": Color("65e4b4")},
		{"id": "amber_ant", "name": "Amber Queen", "rarity": "uncommon", "desc": "Start each combat with 2 extra Ants.", "hero": "anteater", "color": Color("65e4b4")},
		{"id": "tandem_bell", "name": "Tandem Bell", "rarity": "uncommon", "desc": "Gain 1 Energy the first time you switch partners each turn.", "hero": "duo", "color": Color("65e4b4")},
		{"id": "geode_shell", "name": "Geode Shell", "rarity": "uncommon", "desc": "Gain 1 Crystal at the start of every turn.", "hero": "armadillo", "color": Color("65e4b4")},
		{"id": "jade_hourglass", "name": "Jade Hourglass", "rarity": "rare", "desc": "Gain 2 Energy on turn 3 of each combat.", "color": Color("65e4b4")},
		{"id": "red_flask", "name": "Trail Flask", "rarity": "common", "desc": "Start each combat with 2 Regen.", "color": Color("65e4b4")},
		{"id": "savage_fang", "name": "Savage Fang", "rarity": "starter", "icon": "🦷", "color": Color(0.95, 0.45, 0.2), "desc": "Heal 6 HP after combat."},
		{"id": "jungle_charm", "name": "Jungle Charm", "rarity": "starter", "icon": "🍃", "color": Color(0.3, 0.85, 0.45), "desc": "At the start of each combat, draw 2 additional cards."},
		{"id": "storm_plume", "name": "Storm Plume", "rarity": "starter", "icon": "🪶", "color": Color(0.32, 0.78, 0.98), "desc": "Every 3rd card each turn deals 4 damage to ALL enemies. Your first all-enemy Attack each turn grants 4 Block."},
		{"id": "serrated_tooth", "name": "Serrated Tooth", "rarity": "starter", "icon": "🦈", "color": Color(0.24, 0.78, 0.90), "desc": "Your first Attack against each enemy deals 5 extra damage."},
		{"id": "lunar_fang", "name": "Lunar Fang", "rarity": "starter", "icon": "🐺", "color": Color(0.72, 0.58, 1.0), "desc": "Start each combat with 1 Pack. Every 2nd Attack each turn grants 2 Block."},
		{"id": "living_deck", "name": "Living Deck", "card_hp": LIVING_DECK_HP, "rarity": "starter", "icon": "♥", "color": Color(0.84, 0.59, 0.33), "desc": "Start combat with a temporary copy of a random Ant card in your draw pile. Gain %d Max HP per permanent card added." % LIVING_DECK_HP},
		{"id": "sunscale", "name": "Sunscale", "rarity": "starter", "icon": "☀", "color": Color("54dfce"), "desc": "Start each combat with 8 Block."},
		{"id": "trail_bond", "name": "Trail Bond", "rarity": "starter", "icon": "🐾", "color": Color(0.87, 0.67, 0.36), "desc": "The first time you switch partners each turn, gain 5 Block and draw 1 card."},
		{"id": "acacia_bark", "name": "Acacia Bark", "rarity": "common", "icon": "🛡", "color": Color(0.65, 0.52, 0.35), "desc": "Start each combat with 8 Block."},
		{"id": "cheetah_claw", "name": "Cheetah Claw", "rarity": "common", "icon": "⚡", "color": Color(0.95, 0.8, 0.25), "desc": "Start each combat with 1 Strength."},
		{"id": "amber_shard", "name": "Amber Shard", "rarity": "common", "icon": "🔶", "color": Color(0.95, 0.65, 0.2), "desc": "Start each combat with 1 Dexterity."},
		{"id": "cracked_fang", "name": "Cracked Fang", "rarity": "common", "icon": "🦴", "color": Color(0.88, 0.82, 0.72), "desc": "All enemies start combat with 1 Vulnerable."},
		{"id": "thorny_collar", "name": "Thorny Collar", "rarity": "common", "icon": "🌿", "color": Color(0.35, 0.78, 0.4), "desc": "Start each combat with 3 Thorns."},
		{"id": "swift_anklet", "name": "Swift Anklet", "rarity": "common", "icon": "🪶", "color": Color(0.45, 0.78, 0.95), "desc": "Draw 1 additional card on turn 1."},
		{"id": "hushbell", "name": "Hushbell", "rarity": "common", "color": Color("68d6bc"), "desc": "Prevent surprise fights in mystery rooms for the whole party."},
		{"id": "hunters_compass", "name": "Hunter's Compass", "rarity": "common", "icon": "🧭", "color": Color(0.85, 0.72, 0.32), "desc": "Gain 15 bonus Gold after every combat."},
		{"id": "crimson_vial", "name": "Crimson Vial", "rarity": "uncommon", "icon": "🩸", "color": Color(0.85, 0.2, 0.25), "desc": "Heal 3 HP at the end of every combat."},
		{"id": "venom_gland", "name": "Venom Gland", "rarity": "uncommon", "icon": "☠", "color": Color(0.35, 0.9, 0.35), "desc": "All enemies start combat with 3 Poison."},
		{"id": "lion_tooth", "name": "Lion's Fang", "rarity": "uncommon", "icon": "🔥", "color": Color(0.98, 0.5, 0.15), "desc": "Start each combat with 2 Strength."},
		{"id": "iron_bracer", "name": "Iron Bracer", "rarity": "uncommon", "icon": "⛓", "color": Color(0.62, 0.68, 0.76), "desc": "Start each combat with 3 Metallicize."},
		{"id": "ancestral_mask", "name": "Ancestral Mask", "rarity": "uncommon", "icon": "🎭", "color": Color(0.75, 0.48, 0.92), "desc": "Start each combat with 1 Artifact."},
		{"id": "herbal_pouch", "name": "Herbal Pouch", "rarity": "rare", "icon": "🧺", "color": Color(0.4, 0.85, 0.55), "desc": "On pickup, gain 12 Max HP."},
		{"id": "war_drum", "name": "Savanna War Drum", "rarity": "rare", "icon": "🥁", "color": Color(0.9, 0.35, 0.25), "desc": "At the start of every 3rd turn, gain 2 Strength."},
		{"id": "bone_talisman", "name": "Bone Talisman", "rarity": "rare", "icon": "💀", "color": Color(0.85, 0.8, 0.68), "desc": "Every 3rd Attack played in a turn grants 6 Block."},
		{"id": "golden_mane", "name": "Golden Mane", "rarity": "rare", "icon": "👑", "color": Color(0.98, 0.82, 0.22), "desc": "Heal 10 HP upon arriving at a Rest Site. Gain 20% more Gold from fight rewards."},
		# Signature relics belong to a single blessing giver.
		{"id":"tusk_charm", "name":"Kazi’s Tusk", "guardian":0, "giver":"Kazi", "rarity":"guardian", "color":Color("ecd79c"), "desc":"Gain 5 Block on turns 1 and 2."},
		{"id":"dawn_dial", "name":"Dawn Dial", "guardian":0, "giver":"Kazi", "rarity":"guardian", "color":Color("ffb555"), "desc":"Gain 1 extra Energy on turn 1."},
		{"id":"oracle_eye", "name":"Oracle’s Eye", "guardian":1, "giver":"Nuru", "rarity":"guardian", "color":Color("bf8aff"), "desc":"Draw 1 extra card on even turns."},
		{"id":"echo_shell", "name":"Echo Shell", "guardian":1, "giver":"Baro", "rarity":"guardian", "color":Color("ff9278"), "desc":"Your first Attack each turn grants 3 Block."},
		{"id":"moon_lily", "name":"Moon Lily", "guardian":2, "giver":"Tamu", "rarity":"guardian", "color":Color("98e5ea"), "desc":"Start each fight with 3 Regen."},
		{"id":"marsh_light", "name":"Marsh Light", "guardian":2, "giver":"Luma", "rarity":"guardian", "color":Color("6deca1"), "desc":"All enemies start with 2 Weak."},
		{"id":"bronze_horns", "name":"Bronze Horns", "guardian":3, "giver":"Roko", "rarity":"guardian", "color":Color("ffb965"), "desc":"Gain 2 Strength and 6 Block on turn 2."},
		{"id":"ember_heart", "name":"Ember Heart", "guardian":3, "giver":"Kito", "rarity":"guardian", "color":Color("fa7154"), "desc":"Gain 1 Energy every third turn."},
		{"id":"rhino_aegis", "name":"Watchtower Aegis", "guardian":4, "giver":"Nala", "rarity":"guardian", "color":Color("afcdf3"), "desc":"Start each fight with 12 Block and 1 Artifact."},
		{"id":"eclipse_seal", "name":"Eclipse Seal", "guardian":4, "giver":"Eli", "rarity":"guardian", "color":Color("fa637d"), "desc":"Start boss battles with 3 Strength and 2 Dexterity."},

		{"id":"ancient_footprints", "name":"Ancient Footprints", "guardian":0, "giver":"Kazi", "rarity":"guardian", "color":Color("eeb745"), "desc":"Once per fight, end a turn with no Block to gain 8 Block."},
		{"id":"golden_seed", "name":"Golden Seed", "guardian":0, "giver":"Kazi", "rarity":"guardian", "color":Color("eeb745"), "desc":"Earn 5 Gold after a win, then 10, then 15, then 20 per win. Resets each act."},
		{"id":"trail_satchel", "name":"Trail Satchel", "guardian":0, "giver":"Kazi", "rarity":"guardian", "color":Color("eeb745"), "desc":"Draw 2 extra cards on turn 1."},
		{"id":"oracles_mirror", "name":"Oracle’s Mirror", "guardian":1, "giver":"Nuru", "rarity":"guardian", "color":Color("bb91ff"), "desc":"Repeat the effects of your first Skill each combat for free."},
		{"id":"sands_of_time", "name":"Last Watch", "guardian":1, "giver":"Safi", "rarity":"guardian", "color":Color("bb91ff"), "desc":"Draw 2 extra cards every fourth turn."},
		{"id":"amethyst_quill", "name":"Amethyst Quill", "guardian":1, "giver":"Nuru", "rarity":"guardian", "color":Color("bb91ff"), "desc":"Draw 1 card the first time you play a Power each turn."},
		{"id":"moon_lantern", "name":"Moon Lantern", "guardian":1, "giver":"Safi", "rarity":"guardian", "color":Color("bb91ff"), "desc":"Gain 1 Energy on turn 2."},
		{"id":"moonlit_reed", "name":"Moonlit Reed", "guardian":2, "giver":"Luma", "rarity":"guardian", "color":Color("75e5d9"), "desc":"Heal 5 HP after victory if you lost no HP on turn 1."},
		{"id":"mangrove_roots", "name":"Mangrove Roots", "guardian":2, "giver":"Tamu", "rarity":"guardian", "color":Color("75e5d9"), "desc":"Keep up to 5 unused Block between turns."},
		{"id":"heron_feather", "name":"Heron Feather", "guardian":2, "giver":"Luma", "rarity":"guardian", "color":Color("75e5d9"), "desc":"Start combat with 1 Artifact and 1 Dexterity."},
		{"id":"river_shell", "name":"River Shell", "guardian":2, "giver":"Moyo", "rarity":"guardian", "color":Color("75e5d9"), "desc":"Gain 4 Block on even turns."},
		{"id":"burning_hooves", "name":"Solar Dive", "guardian":3, "giver":"Asha", "rarity":"guardian", "color":Color("ff8550"), "desc":"Every fifth Attack each combat deals 6 extra damage per hit."},
		{"id":"heart_of_the_herd", "name":"Tempered Heart", "guardian":3, "giver":"Roko", "rarity":"guardian", "color":Color("ff8550"), "desc":"Gain 1 Strength per 15 total HP lost in a fight, including HP paid for cards."},
		{"id":"cinder_crown", "name":"Cinder Crown", "guardian":3, "giver":"Kito", "rarity":"guardian", "color":Color("ff8550"), "desc":"Start combat with 1 Strength and 2 Thorns."},
		{"id":"stampede_horn", "name":"Dawn Chorus", "guardian":3, "giver":"Asha", "rarity":"guardian", "color":Color("ff8550"), "desc":"Gain 1 Energy on your first Attack each combat."},
		{"id":"emperors_bane", "name":"Emperor's Bane", "guardian":4, "giver":"Nala", "rarity":"guardian", "color":Color("9fcaff"), "desc":"Attacks deal 15% more damage in boss fights, rounded down per hit."},
		{"id":"last_stand", "name":"Last Thread", "guardian":4, "giver":"Zuri", "rarity":"guardian", "color":Color("9fcaff"), "desc":"Once per fight, if you survive HP loss with less than 25% HP, gain 25 Block."},
		{"id":"iron_gate", "name":"Iron Gate", "guardian":4, "giver":"Nala", "rarity":"guardian", "color":Color("9fcaff"), "desc":"Gain 15 Block on turn 2 of boss fights."},
		{"id":"sun_star", "name":"Sun Star", "guardian":4, "giver":"Eli", "rarity":"guardian", "color":Color("9fcaff"), "desc":"Draw 2 cards the first time you empty your hand by playing a card each turn."},
		# Former boss rewards now belong to the act openings. Keep IDs for saves.
		{"id": "bloodmoon_idol", "name": "Bloodmoon Idol", "rarity": "guardian", "guardian": 4, "giver":"Zuri", "icon": "🌙", "color": Color(0.92, 0.22, 0.32), "desc": "Gain +1 Energy each turn. You can no longer Rest at Campfires."},
		{"id": "obsidian_crown", "name": "Obsidian Horns", "rarity": "guardian", "guardian": 1, "giver":"Baro", "icon": "💎", "color": Color(0.6, 0.35, 0.95), "desc": "Gain +1 Energy each turn. Start every combat with 2 Vulnerable."},
		{"id": "cursed_fang", "name": "Splintered Tusk", "rarity": "guardian", "guardian": 0, "giver":"Kazi", "icon": "🦷", "color": Color(0.88, 0.42, 0.22), "desc": "Gain 1 Energy each turn. Lose %d HP at the start of each combat." % TUSK_HP_LOSS},
		{"id": "shackled_mane", "name": "Smith’s Lien", "rarity": "guardian", "guardian": 3, "giver":"Roko", "icon": "⛓", "color": Color(0.68, 0.62, 0.56), "desc": "Gain +1 Energy each turn. Keep your Gold but receive no more, even from relics."},
		{"id": "sunstone_amulet", "name": "Sunstone Amulet", "rarity": "guardian", "guardian": 4, "giver":"Eli", "icon": "☀", "color": Color(1.0, 0.78, 0.2), "desc": "Draw 1 additional card every turn and start each combat with 1 Artifact."},
		{"id": "sacred_bark_idol", "name": "Elder Baobab Heart", "rarity": "guardian", "guardian": 2, "giver":"Moyo", "icon": "🌳", "color": Color(0.32, 0.88, 0.48), "desc": "Gain 18 Max HP."},
		# Visiting spirits and ordinary finds.
		{"id":"foxfire_wick","name":"Foxfire Wick","guardian":1,"giver":"Safi","rarity":"guardian","color":Color("ff8145"),"desc":"Gain 1 Energy the first time you play a Power each turn."},
		{"id":"trail_star","name":"Trail Star","guardian":1,"giver":"Safi","rarity":"guardian","color":Color("5de0fc"),"desc":"Draw 1 extra card on turns 1 and 2."},
		{"id":"crag_hammer","name":"Crag Hammer","guardian":1,"giver":"Baro","rarity":"guardian","color":Color("d39660"),"desc":"On turn 2, apply 2 Vulnerable to all enemies."},
		{"id":"granite_hoof","name":"Granite Hoof","guardian":1,"giver":"Baro","rarity":"guardian","color":Color("cab8e8"),"desc":"Gain 5 Block on your first Skill each turn."},
		{"id":"falling_star","name":"Falling Star","guardian":1,"giver":"Nuru","rarity":"guardian","color":Color("d692ff"),"desc":"On your second Skill each turn, draw 2 marked cards. Play one to put the other back on top."},
		{"id":"spring_gourd","name":"Spring Gourd","guardian":2,"giver":"Moyo","rarity":"guardian","color":Color("55eddc"),"desc":"Heal 4 HP on turn 3. Gain 2 Block per excess HP."},
		{"id":"torrent_stone","name":"Torrent Stone","guardian":2,"giver":"Moyo","rarity":"guardian","color":Color("65c2ff"),"desc":"Gain 10 Block and 1 Energy on turn 3."},
		{"id":"reed_flute","name":"Reed Flute","guardian":2,"giver":"Luma","rarity":"guardian","color":Color("b4e65b"),"desc":"After your first Skill each fight, gain 2 Dexterity."},
		{"id":"lotus_pearl","name":"Lotus Pearl","guardian":2,"giver":"Tamu","rarity":"guardian","color":Color("ffaacf"),"desc":"The first time you restore missing HP each turn, gain 5 Block."},
		{"id":"jade_shell","name":"Jade Shell","guardian":2,"giver":"Tamu","rarity":"guardian","color":Color("51d49a"),"desc":"Gain 2 Metallicize and 1 Thorns on turn 2."},
		{"id":"coal_scale","name":"Coal Scale","guardian":3,"giver":"Kito","rarity":"guardian","color":Color("ff7751"),"desc":"Your first Power each turn grants 8 Block."},
		{"id":"live_coal","name":"Cinder Shrapnel","guardian":3,"giver":"Kito","rarity":"guardian","color":Color("ff5530"),"desc":"On turn 3, apply 2 Weak to all enemies."},
		{"id":"dawn_feather","name":"Dawn Feather","guardian":3,"giver":"Asha","rarity":"guardian","color":Color("ffb24b"),"desc":"Gain 1 Strength at the start of every even turn."},
		{"id":"sun_nectar","name":"Sunbird Nectar","guardian":3,"giver":"Asha","rarity":"guardian","color":Color("ffe65e"),"desc":"Start each fight with 1 Dexterity and 1 extra Energy."},
		{"id":"molten_anvil","name":"Molten Anvil","guardian":3,"giver":"Roko","rarity":"guardian","color":Color("ff7647"),"desc":"Gain 6 Block on your third card each turn."},
		{"id":"comet_pendant","name":"Comet Pendant","guardian":4,"giver":"Eli","rarity":"guardian","color":Color("78eeed"),"desc":"Every third turn, gain 1 Energy and draw 2 extra cards."},
		{"id":"silk_spindle","name":"Silk Spindle","guardian":4,"giver":"Zuri","rarity":"guardian","color":Color("de8af6"),"desc":"Your first Power each fight grants 2 Energy and draws 2 cards."},
		{"id":"royal_plume","name":"Royal Plume","guardian":4,"giver":"Zuri","rarity":"guardian","color":Color("65c8e8"),"desc":"Gain 2 Strength on turns 2 and 4."},
		{"id":"horizon_lens","name":"Horizon Lens","guardian":4,"giver":"Nala","rarity":"guardian","color":Color("b6e264"),"desc":"In boss fights, gain 2 extra Energy on turns 1 and 2."},
		{"id":"honeycomb","name":"Wild Honeycomb","rarity":"common","color":Color("ffbb33"),"desc":"Heal 2 HP at the start of turn 2."},
		{"id":"porcupine_quills","name":"Porcupine Quills","rarity":"common","color":Color("ffe2ac"),"desc":"Start each fight with 4 Block and 2 Thorns."},
		{"id":"sparrow_whistle","name":"Sparrow Whistle","rarity":"uncommon","color":Color("faad58"),"desc":"Draw 1 card on your second Attack each turn."},
		{"id":"copper_buckle","name":"Copper Buckle","rarity":"uncommon","color":Color("fc9955"),"desc":"Your first Skill each fight grants 6 Block and draws 1 card."},
		{"id":"spotted_fang","name":"Spotted Fang","rarity":"rare","color":Color("acdf64"),"desc":"Your first Attack each turn applies 2 Poison to all enemies."},
		{"id":"rainbow_scarab","name":"Rainbow Scarab","rarity":"rare","color":Color("49e1ff"),"desc":"On your fifth card each turn, gain 1 Energy and draw 1 card."},
	]
	for r in list:
		RELICS[r["id"]] = r

func _init_potions() -> void:
	var list := [
		{"id": "fire_potion", "name": "Ember Brew", "icon": "🔥", "color": Color(0.95, 0.35, 0.18), "target": "enemy", "desc": "Deal 20 damage to target enemy."},
		{"id": "block_potion", "name": "Iron Sap", "icon": "🛡", "color": Color(0.35, 0.68, 0.95), "target": "self", "desc": "Gain 12 Block."},
		{"id": "strength_potion", "name": "Fury Tonic", "icon": "💪", "color": Color(0.95, 0.28, 0.28), "target": "self", "desc": "Gain 2 Strength."},
		{"id": "dexterity_potion", "name": "Wind Elixir", "icon": "💨", "color": Color(0.32, 0.88, 0.65), "target": "self", "desc": "Gain 2 Dexterity."},
		{"id": "poison_potion", "name": "Viper Draught", "icon": "☠", "color": Color(0.38, 0.92, 0.32), "target": "enemy", "desc": "Apply 6 Poison to target enemy."},
		{"id": "bleed_potion", "name": "Crimson Extract", "icon": "🩸", "color": Color(0.85, 0.15, 0.22), "target": "all_enemies", "desc": "Apply 2 Vulnerable to all enemies."},
		{"id": "energy_potion", "name": "Sun Nectar", "icon": "⚡", "color": Color(0.98, 0.82, 0.2), "target": "self", "desc": "Gain 2 Energy."},
		{"id": "swift_potion", "name": "Canopy Mist", "icon": "🍃", "color": Color(0.45, 0.85, 0.95), "target": "self", "desc": "Draw 3 cards."},
		{"id": "healing_brew", "name": "Baobab Balm", "icon": "❤", "color": Color(0.95, 0.42, 0.52), "target": "self", "desc": "Heal 15 HP."},
		{"id": "fear_potion", "name": "Roar Vial", "icon": "👁", "color": Color(0.75, 0.42, 0.92), "target": "enemy", "desc": "Apply 3 Vulnerable and 3 Weak to target enemy."},
	]
	for p in list:
		POTIONS[p["id"]] = p

# Each event sheet has two rows of three scenes. Inset the edges to exclude seams.
func _event_art(sheet: String, tile: int, rows: int = 2) -> AtlasTexture:
	var scene := AtlasTexture.new()
	scene.atlas = load("res://assets/art/events/%s.png" % sheet)
	var cell := scene.atlas.get_size() / Vector2(3, rows)
	scene.region = Rect2(Vector2(tile % 3, floori(tile / 3.0)) * cell, cell).grow(-4)
	scene.filter_clip = true
	return scene

func _init_events() -> void:
	EVENTS = [
		{
			"id":"slash_steps", "title":"Paws Above the Falls", "art":_event_art("footsteps", 0, 3),
			"text":"Slash leaps from post to post. Each time you slip, he doubles back and braces your foot with his shoulder. On the last crossing, he gets there before you slip.",
			"choices":[
				{"label":"Practice guarding · Start fights with 4 Block while Slash is awake", "action":"train_slash", "result":"Slash learns to guard your first step. Gain 4 Block at the start of each fight while he’s awake."},
				{"label":"Practice your own footwork · Upgrade a card", "action":"upgrade_card"},
			]
		},
		{
			"id":"slash_spring", "title":"A Sip of Moonlight", "art":_event_art("footsteps", 1, 3),
			"text":"Every drop from the spring closes another scratch on Slash’s nose. He looks up at you. There’s just enough moonlight left for one long drink.",
			"choices":[
				{"label":"Let Slash drink · He recovers 1 extra HP each turn", "action":"train_slash", "result":"Moonlight glows in his whiskers. Slash recovers 1 extra HP each turn while awake."},
				{"label":"Drink from the spring · Heal 25 HP", "action":"heal", "amount":25},
			]
		},
		{
			"id":"slash_roar_lesson", "title":"A Roar of His Own", "art":_event_art("footsteps", 2, 3),
			"text":"A mighty lion answers Slash from across the gorge. He ducks behind you. When he peeks out and tries a tiny squeak, the other lion squeaks too.",
			"choices":[
				{"label":"Roar together · Slash gains 12 Max HP", "action":"train_slash", "result":"Slash fills his lungs and shakes the whole valley. He gains 12 Max HP."},
				{"label":"Take the lead · Gain 5 Max HP", "action":"max_hp", "amount":5},
			]
		},
		{
			"id":"coin_nests", "title":"The Gilded Nest", "art":_event_art("footsteps", 3, 3),
			"text":"A weaverbird has lined her nest with coins. Now the branch is bending. She offers you a handful if you can lighten the load.",
			"choices":[
				{"label":"Pocket the loose coins · Gain 48 Gold", "action":"gold", "amount":48},
				{"label":"Weave a stronger nest · Upgrade a card", "action":"upgrade_card"},
				{"label":"Rest in the shade · Heal 12 HP", "action":"heal", "amount":12},
			]
		},
		{
			"id":"scale_scribe", "title":"The Pangolin’s Archive", "art":_event_art("footsteps", 4, 3),
			"text":"A pangolin peers over his glasses. ‘I can copy your best trick exactly, or rub out a mistake. Mind the ink.’",
			"choices":[
				{"label":"Borrow his quill · Duplicate a non-Slash card", "action":"duplicate_card", "result":"The ink dries. You have another copy of %s."},
				{"label":"Buy an eraser · Remove a card for 30 Gold", "action":"remove_card", "gold_cost":30, "result":"The scribe erases every trace of %s."},
				{"label":"Read by lamplight · Gain 3 Max HP", "action":"max_hp", "amount":3},
			]
		},
		{
			"id":"berry_stall", "title":"The Last Blue Bottle", "art":_event_art("footsteps", 5, 3),
			"text":"‘One berry in a hundred turns blue,’ says the fruit seller. ‘Eat the reds by the handful or take what I brewed from the blue.’",
			"choices":[
				{"label":"Take the bottle · Gain a random Potion", "action":"potion"},
				{"label":"Eat a basket of berries · Heal 20 HP", "action":"heal", "amount":20},
				{"label":"Help sort the harvest · Gain 38 Gold", "action":"gold", "amount":38},
			]
		},
		{
			"id":"honey_bridge", "title":"Honey on the High Road", "art":_event_art("footsteps", 6, 3),
			"text":"A bridge hums beneath your feet. The bees have built a hive so big that honey drips through the planks. A merchant below holds up an empty jar.",
			"choices":[
				{"label":"Catch a drop · Gain 4 Max HP", "action":"max_hp", "amount":4},
				{"label":"Fill the jar · Gain 65 Gold", "action":"gold", "amount":65},
			]
		},
		{
			"id":"mask_drum", "title":"The Missing Beat", "art":_event_art("footsteps", 7, 3),
			"text":"A masked drummer stops one beat short of the end of every song. At last he slides a drum across the firelight. He’s been waiting for you.",
			"choices":[
				{"label":"Finish his rhythm · Upgrade a card", "action":"upgrade_card"},
				{"label":"Invent a new beat · Transform a card", "action":"transform_card", "result":"You trade the rhythm of %s for %s."},
				{"label":"Pass the drum · Heal 15 HP", "action":"heal", "amount":15},
			]
		},
		{
			"id":"violet_crater", "title":"Where the Star Fell", "art":_event_art("footsteps", 8, 3),
			"text":"Violet shards ring like tiny bells. One sings a note you remember from home. Another hums the tune of a road you have yet to walk.",
			"choices":[
				{"label":"Leave a memory · Remove a card", "action":"remove_card", "result":"The star takes %s into the night sky."},
				{"label":"Follow the tune · Transform a card", "action":"transform_card", "result":"In the starlight, %s becomes %s."},
				{"label":"Carry a shard · Gain 5 Max HP", "action":"max_hp", "amount":5},
			]
		},
		{
			"id": "root_supper", "title": "Supper Under the Roots",
			"art": _event_art("trails", 0),
			"text": "Steam curls out of a termite mound. An anteater lifts the lid off a clay pot. 'One bowl now, or a bundle of roots for the road?'",
			"choices": [
				{"label": "Pull up a stool · Heal 24 HP", "action": "heal", "amount": 24},
				{"label": "Pack the roots · Gain 5 Max HP", "action": "max_hp", "amount": 5},
				{"label": "Ask for the cook's special · Gain a random Potion", "action": "potion"},
			]
		},
		{
			"id": "reed_ferry", "title": "The Last Reed Ferry",
			"art": _event_art("trails", 1),
			"text": "The ferryman counts your bottles as you board. 'Glass is worth more than gold this far upriver. I'll buy the first one on your belt.'",
			"choices": [
				{"label": "Sell your first Potion for 65 Gold", "action": "sell_potion", "amount": 65},
				{"label": "Help pole the ferry · Gain 25 Gold", "action": "gold", "amount": 25},
				{"label": "Sleep through the crossing · Heal 13 HP", "action": "heal", "amount": 13},
			]
		},
		{
			"id": "ash_steps", "title": "The Race Up Ash Stair",
			"art": _event_art("trails", 2),
			"text": "A young runner taps the first step. 'The trick is to land before the ash gives way.' She offers to teach you her footwork on the climb.",
			"choices": [
				{"label": "Match her pace · Choose a card to upgrade", "action": "upgrade_card"},
				{"label": "Run the stairs twice · Gain 7 Max HP", "action": "max_hp", "amount": 7},
			]
		},
		{
			"id": "buried_toll", "title": "The Toll Keeper's Ledger",
			"art": _event_art("trails", 3),
			"text": "A hollow log holds the emperor's toll money and a book of merchant debts. Tear out a page and the shopkeepers will owe you a favor.",
			"choices": [
				{"label": "Cancel a debt · Reduce shop card removal prices by 35 Gold", "action": "shop_discount", "amount": 35},
				{"label": "Empty the coin box · Gain 50 Gold", "action": "gold", "amount": 50},
				{"label": "Take the keeper's flask · Gain a random Potion", "action": "potion"},
			]
		},
		{
			"id": "echo_choir", "title": "The Canyon Choir",
			"art": _event_art("trails", 4),
			"text": "You call across the ravine. A hundred voices answer in perfect time. One voice keeps singing long after the rest fall quiet.",
			"choices": [
				{"label": "Teach the choir a refrain · Choose a card to duplicate", "action": "duplicate_card", "result": "The choir sings %s back to you. A second copy joins your deck."},
				{"label": "Learn the solo · Choose a card to transform", "action": "transform_card", "result": "The last voice fades. %s becomes %s."},
				{"label": "Stay for the chorus · Heal 15 HP", "action": "heal", "amount": 15},
			]
		},
		{
			"id": "dust_tracks", "title": "Tracks in the Red Dust",
			"art": _event_art("trails", 5),
			"text": "A patrol is following your prints. A tracker offers to sweep the trail clean, but you'll have to leave something behind.",
			"choices": [
				{"label": "Pay the tracker · Remove a card for 25 Gold", "action": "remove_card", "gold_cost": 25, "result": "The tracker brushes %s out of the dust. The patrol passes by."},
				{"label": "Take the long way · Gain 4 Max HP", "action": "max_hp", "amount": 4},
			]
		},
		{
			"id": "night_watch", "title": "The Midnight Watch",
			"art": _event_art("roots", 0),
			"text": "A guard nods off beside the last coals. The caravan pays extra for every relic you can hang from the alarm wire.",
			"choices": [
				{"label": "Stand watch · Gain 20 Gold plus 8 per Relic (max 84)", "action": "watch_pay"},
				{"label": "Take the spare bedroll · Heal 20 HP", "action": "heal", "amount": 20},
			]
		},
		{
			"id": "thorn_school", "title": "The Thorn School",
			"art": _event_art("roots", 1),
			"text": "A porcupine coach rattles a sack of painted stones. 'Pick your own drill, or draw two and let chance decide what you practice.'",
			"choices": [
				{"label": "Draw two stones · Upgrade two random cards", "action": "random_drills"},
				{"label": "Practice one move · Choose a card to upgrade", "action": "upgrade_card"},
				{"label": "Carry the equipment · Gain 4 Max HP", "action": "max_hp", "amount": 4},
			]
		},
		{
			"id": "baobab_shrine",
			"art": _event_art("roots", 2),
			"title": "The Hollow Baobab",
			"text": "Inside an ancient baobab trunk, you discover a carved altar smeared with crimson ochre. A warm hum vibrates from a glowing relic nested in the roots.",
			"choices": [
				{"label": "Offer blood (-10 HP): Claim a random Relic", "action": "hp_for_relic", "hp_cost": 10},
				{"label": "Rest in the shade: Heal 15 HP", "action": "heal", "amount": 15},
				{"label": "Search the roots: Gain 45 Gold", "action": "gold", "amount": 45},
			]
		},
		{
			"id": "abandoned_pack",
			"art": _event_art("roots", 3),
			"title": "Pride's Supply Cache",
			"text": "A wrecked caravan of bronze-trimmed chests lies half-buried in red dust. Lion patrol tracks circle the clearing—they will return soon.",
			"choices": [
				{"label": "Ransack everything: Gain 80 Gold, take 8 damage", "action": "gold_and_hurt", "gold": 80, "damage": 8},
				{"label": "Grab a potion & run: Gain a random Potion", "action": "potion"},
				{"label": "Leave quietly", "action": "leave"},
			]
		},
		{
			"id": "ancient_whetstone",
			"art": _event_art("roots", 4),
			"title": "Volcanic Whetstone",
			"text": "A pillar of jagged obsidian juts from the canyon floor, scored with deep claw marks from warriors long past.",
			"choices": [
				{"label": "Choose a card to upgrade", "action": "upgrade_card"},
				{"label": "Meditate by the stone: Gain +6 Max HP", "action": "max_hp", "amount": 6},
				{"label": "Move on", "action": "leave"},
			]
		},
		{
			"id": "wandering_mandrill",
			"art": _event_art("roots", 5),
			"title": "The Blind Mandrill Mystic",
			"text": "A wizened mandrill sits beside smoking incense, rattling bone dice. 'The Lion Emperor fears those who shed their past,' he whispers.",
			"choices": [
				{"label": "Choose a card to transform into a random card", "action": "transform_card"},
				{"label": "Choose a card to remove  ·  40 Gold", "action": "remove_card", "gold_cost": 40},
				{"label": "Choose two cards to upgrade  ·  −8 HP", "action": "upgrade_two_hurt", "hp_cost": 8},
				{"label": "Decline politely", "action": "leave"},
			]
		},
		{
			"id": "oasis_spring",
			"art": _event_art("pride", 0),
			"title": "Moonlit Oasis",
			"text": "Clear silver water pools beneath swaying palms, untouched by the pride's patrols. The water shimmers with restorative magic.",
			"choices": [
				{"label": "Drink deeply: Heal to 50% missing HP (min 18)", "action": "heal_oasis"},
				{"label": "Bottle the water: Gain a Baobab Balm potion", "action": "specific_potion", "potion_id": "healing_brew"},
			]
		},
		{
			"id": "fallen_hunter",
			"art": _event_art("pride", 1),
			"title": "Fallen Hyena Scout",
			"text": "You find a fallen rebel scout clutching a leather satchel marked with anti-pride symbols. Inside gleams a rare artifact and a pouch of coins.",
			"choices": [
				{"label": "Claim the satchel: Gain a Relic & 35 Gold", "action": "relic_and_gold", "gold": 35},
				{"label": "Honor the fallen · Gain 4 Max HP. Heal 16 HP.", "action": "honor_heal"},
			]
		},
		{
			"id": "orphaned_lion_cub",
			"art": _event_art("pride", 2),
			"title": "The Lion Cub's Den",
			"text": "Beneath a sun-bleached acacia ridge, two lion cubs guard a stash of stolen spoils. You could search the stash or earn a cub's trust in a sparring match. A cub that joins you takes combat damage in your place.",
			"choices": [
				{"label": "Loot the side stash: Choose from 3 Card Rewards", "action": "three_card_rewards"},
				{"label": "Fight the Fierce Cub (60 HP): Gain Injury, recruit 45 HP Slash on victory", "action": "fight_cub_60_curse"},
				{"label": "Challenge the Stray Cub (30 HP): Recruit Slash on victory", "action": "fight_cub_30_relic"},
			]
		},
		{
			"id": "wandering_alchemist",
			"art": _event_art("pride", 3),
			"title": "The Hyena Alchemist",
			"text": "A cackling hyena stirs a glowing emerald cauldron beneath a tattered awning. 'Fresh brews, traveler! Or dare you sip my mystery elixir?'",
			"choices": [
				{"label": "Pay 55 Gold: Buy 2 Random Potions", "action": "buy_two_potions", "gold_cost": 55},
				{"label": "Sip the mystery cauldron · Heal 25 HP OR take 8 damage, then gain 8 Max HP", "action": "mystery_brew"},
				{"label": "Leave the awning", "action": "leave"},
			]
		},
		{
			"id": "pride_ambush",
			"art": _event_art("pride", 4),
			"title": "Ambush in the Tall Grass!",
			"text": "The golden savanna grass rustles on all sides—a pride patrol has spotted your trail! Their eyes glint through the dry reeds.",
			"choices": [
				{"label": "Stand and Fight! (Enter Combat for full spoils)", "action": "ambush_fight"},
				{"label": "Toss 40 Gold as a distraction and slip away", "action": "pay_escape", "gold_cost": 40},
				{"label": "Sprint through the thorns: Escape (-7 HP)", "action": "hurt_escape", "hp_cost": 7},
			]
		},
		{
			"id": "cursed_vault",
			"art": _event_art("pride", 5),
			"title": "The Gilded Vault",
			"text": "Half-sunken in the red earth sits a sealed imperial strongbox overflowing with gold—and pulsing with an ominous crimson hex.",
			"choices": [
				{"label": "Break the seal: Gain 150 Gold & an Injury Curse", "action": "gold_and_curse", "gold": 150},
				{"label": "Pocket the loose coins outside: Gain 55 Gold", "action": "gold", "amount": 55},
				{"label": "Leave the cursed vault alone", "action": "leave"},
			]
		},
		{
			"id": "spirit_mirror",
			"art": _event_art("legends", 0),
			"title": "Mirror of the Ancients",
			"text": "An unbroken obsidian mirror stands upright in the wilderness, reflecting your silhouette surrounded by shimmering battle-memories.",
			"choices": [
				{"label": "Gaze into the reflection  ·  Choose a card to duplicate", "action": "duplicate_card"},
				{"label": "Shatter the glass  ·  Choose a card to remove  ·  −6 HP", "action": "hurt_remove_card", "hp_cost": 6},
				{"label": "Turn away", "action": "leave"},
			]
		},
		{
			"id": "bone_gambler",
			"art": _event_art("legends", 1),
			"title": "The Jackal's Dice",
			"text": "A sly desert jackal flicks carved ivory dice across a flat stone. 'Care to test your luck against the savanna, warrior?'",
			"choices": [
				{"label": "Roll for Gold: 50% win 120 Gold, 50% lose 10 HP", "action": "gamble_gold"},
				{"label": "Wager 35 Gold for a Relic: 60% win a Relic, 40% lose Gold", "action": "gamble_relic", "gold_cost": 35},
				{"label": "Keep walking", "action": "leave"},
			]
		},
		{
			"id": "ancient_forge",
			"art": _event_art("legends", 2),
			"title": "Embers of the Old Forge",
			"text": "Beneath a hollowed cliffside, an ancestral anvil still glows with living embers—ready to temper blades or warm weary bones.",
			"choices": [
				{"label": "Choose two cards to upgrade  ·  −12 HP", "action": "upgrade_two_hurt", "hp_cost": 12},
				{"label": "Choose one card to upgrade", "action": "upgrade_card"},
				{"label": "Rest by the warm embers: Heal 14 HP", "action": "heal", "amount": 14},
			]
		},
		{
			"id": "whispering_idol",
			"art": _event_art("legends", 3),
			"title": "The Whispering Idol",
			"text": "A towering stone totem hums with forgotten power. Its hollow eyes seem to weigh the strength of your spirit.",
			"choices": [
				{"label": "Claim the Idol (-6 Max HP): Gain a random Relic", "action": "maxhp_for_relic", "max_hp_cost": 6},
				{"label": "Pay 50 Gold: Receive a Vitality Blessing (+10 Max HP)", "action": "gold_for_maxhp", "gold_cost": 50, "amount": 10},
				{"label": "Leave the idol silent", "action": "leave"},
			]
		},
		{
			"id": "starlit_library",
			"art": _event_art("legends", 4),
			"title": "The Starlit Cairn",
			"text": "Ancient warrior glyphs are etched across a circle of standing stones, glowing softly with forgotten combat techniques.",
			"choices": [
				{"label": "Study the glyphs: Choose 1 of 3 Rare Cards", "action": "rare_card_pick"},
				{"label": "Meditate among the stones: Heal 20 HP", "action": "heal", "amount": 20},
				{"label": "Continue onward", "action": "leave"},
			]
		},
	]

func mechanic_tags(card: Dictionary) -> PackedStringArray:
	var tags := PackedStringArray()
	if card.get("slash", false):
		tags.append("Slash")
	if card.has("build"):
		tags.append(card.build + " build" if card.get("hero") == "python" else card.build)
	if card.get("id") in ["predator_stance","apex_fury","apex_predator","savage_bite"]:
		tags.append("Prowl")
	if card.has("partner"):
		tags.append(str(card.partner).capitalize())
	if card.get("buffs", {}).has("ants") or card.has("ant_cost"):
		tags.append("Ants")
	if card.has("health_cost") and "Blood Price" not in tags:
		tags.append("Blood Price")
	if card.has("x_damage") or card.has("x_block") or card.has("all_ants"): tags.append("X cost")
	if card.has("delayed_damage"): tags.append("Delayed")
	if card.has("spectral_copy"): tags.append("Spectral")
	if card.has("fuse") or card.get("buffs", {}).has("colony_instinct"): tags.append("Merge")
	var description := get_card_description(card).to_lower()
	if "biteback" in description:
		if "Biteback" not in tags:
			tags.append("Biteback")
		description = description.replace("biteback", "")
	for keyword in ["Retain", "Discard", "Shed", "Constrict", "Ants", "Fetch", "Scent", "Momentum", "Plating", "Crystal", "Pack", "Climb", "Submerge", "Wind Feather", "Soar", "Combo", "Transform", "Bite", "Poison", "Shiv", "Strength", "Vulnerable", "Thorns", "Weak", "Frail", "Metallicize", "Dexterity", "Heal", "Exhaust", "Draw", "Block"]:
		if keyword == "Constrict" and not card.has("constrict") and card.get("special") != "squeeze":
			continue
		if keyword not in tags and description.contains(keyword.to_lower()):
			tags.append(keyword)
	return tags

const SLASH_RELICS := ["slash_bell", "slash_paw", "slash_fang"]
const SLASH_LESSONS := ["slash_steps", "slash_spring", "slash_roar_lesson"]
const SLASH_CARDS := {
	"slash_pounce": {"name":"Slash’s Pounce", "cost":1, "damage":7, "slash_damage":5, "upgrade":{"damage":11}},
	"slash_roar": {"name":"Little Thunder", "cost":2, "damage":9, "slash_damage":5, "target":"all_enemies", "rarity":"rare", "upgrade":{"damage":13}},
	"slash_dash": {"name":"River Race", "cost":0, "damage":3, "slash_damage":3, "draw":1, "upgrade":{"damage":6}},
	"slash_guard": {"name":"Pride Shield", "cost":1, "block":6, "slash_block":6, "upgrade":{"block":10}},
	"slash_nap": {"name":"Firefly Nap", "cost":1, "block":7, "slash_heal":10, "exhaust":true, "rarity":"rare", "upgrade":{"block":10, "slash_heal":15}},
	"slash_play": {"name":"Butterfly Chase", "cost":1, "block":4, "slash_block":3, "draw":2, "upgrade":{"block":7}},
}

func _init_slash() -> void:
	for id in SLASH_CARDS:
		var card: Dictionary = SLASH_CARDS[id].duplicate(true)
		card.id = id
		card.slash = true
		card.hero = "neutral"
		card.rarity = card.get("rarity", "uncommon")
		card.type = "attack" if card.has("damage") else "skill"
		card.target = card.get("target", "enemy" if card.has("damage") else "self")
		card.art = "res://assets/art/cards/slash/%s.tres" % id
		CARDS[id] = card
	RELICS.slash_bell = {"id":"slash_bell", "name":"Den Bell", "rarity":"uncommon", "color":Color.GOLD,
		"desc":"If Slash is awake, draw an extra card on your first turn."}
	RELICS.slash_paw = {"id":"slash_paw", "name":"Jade Paw", "rarity":"rare", "color":Color.LIGHT_GREEN,
		"desc":"Slash recovers 1 extra HP each turn while awake."}
	RELICS.slash_fang = {"id":"slash_fang", "name":"Crimson Claw", "rarity":"rare", "color":Color.SALMON,
		"desc":"Start each fight with 1 extra Strength if Slash is awake."}
