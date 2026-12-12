extends SceneTree

# Run with: godot --headless --path . --script res://tools/generate_unique_card_art.gd
# Generates 57 distinct, non-repeating painterly card art PNGs (one per card ID in GameData.CARDS)
# into res://assets/art/cards/unique/<card_id>.png using our library of AI-painted dark-fantasy artworks
# combined with unique focal crops, color lighting, and painted energy/weapon/status overlays!

var SOURCE_DIR := OS.get_environment("LION_ART_SOURCE")
const OUT_DIR := "res://assets/art/cards/unique/"

var _sources: Dictionary = {}

func _init() -> void:
	if OS.get_environment("LION_ART_SOURCE").is_empty() or not DirAccess.dir_exists_absolute(SOURCE_DIR):
		push_error("Set LION_ART_SOURCE to the original art directory before regenerating artwork.")
		quit(2)
		return
	call_deferred("_run")

func _run() -> void:
	DirAccess.make_dir_recursive_absolute(OUT_DIR)
	_load_all_sources()

	var gd = root.get_node("GameData")
	var card_ids: Array = gd.CARDS.keys()
	card_ids.sort()
	print("Composing %d unique painterly card artworks from %d base illustrations..." % [card_ids.size(), _sources.size()])

	# Curated per-card visual recipe: [source_key, crop_rect_norm (x,y,w,h), flip_x, tint_mult, accent_color, motif]
	var recipes := _build_recipes()

	var idx := 0
	for cid in card_ids:
		var card: Dictionary = gd.CARDS[cid]
		var rec: Dictionary = recipes.get(cid, _fallback_recipe(cid, card, idx))
		var src_key: String = rec["src"]
		if not _sources.has(src_key):
			src_key = _sources.keys()[idx % _sources.size()]
		var src_img: Image = _sources[src_key]
		var out_img := _compose_card_art(src_img, rec)
		out_img.save_png(OUT_DIR + str(cid) + ".png")
		idx += 1

	print("=== Generated %d unique non-repeating card art PNGs! ===" % idx)
	quit(0)

func _load_all_sources() -> void:
	var dir := DirAccess.open(SOURCE_DIR)
	if dir == null:
		return
	var map_prefixes := {
		"card_claw_strike_": "claw",
		"card_defend_": "defend",
		"card_roar_": "roar",
		"card_art_jaws_": "jaws",
		"card_art_blood_": "blood",
		"card_art_totem_": "totem",
		"card_art_curse_": "curse",
		"card_art_daggers_": "daggers",
		"card_art_venom_": "venom",
		"card_art_thorns_": "thorns",
		"card_art_leap_": "leap",
		"card_eagle_talons_": "eagle_talons",
		"card_eagle_wings_": "eagle_wings",
		"card_eagle_feathers_": "eagle_feathers",
		"card_eagle_storm_": "eagle_storm",
		"card_shark_jaws_": "shark_jaws",
		"card_shark_dive_": "shark_dive",
		"card_shark_armor_": "shark_armor",
		"card_shark_maelstrom_": "shark_maelstrom",
		"card_wolf_fangs_": "wolf_fangs",
		"card_wolf_howl_": "wolf_howl",
		"card_wolf_pack_": "wolf_pack",
		"card_wolf_pelt_": "wolf_pelt",
		"title_bg_": "savanna_dusk",
		"act1_savanna_": "savanna_day",
		"act3_citadel_": "citadel",
		"campfire_bg_": "campfire",
	}
	dir.list_dir_begin()
	var fname := dir.get_next()
	while fname != "":
		if fname.ends_with(".jpg"):
			for pref in map_prefixes.keys():
				if fname.begins_with(pref):
					var img := Image.new()
					if img.load(SOURCE_DIR.path_join(fname)) == OK:
						img.convert(Image.FORMAT_RGBA8)
						_sources[map_prefixes[pref]] = img
					break
		fname = dir.get_next()
	dir.list_dir_end()

func _build_recipes() -> Dictionary:
	return {
		# === TIGER (22) ===
		"tiger_strike":     {"src": "claw",        "crop": Rect2(0.00, 0.00, 1.00, 1.00), "flip": false, "tint": Color(1.05, 0.96, 0.90), "accent": Color(1.00, 0.55, 0.15), "motif": "none"},
		"tiger_defend":     {"src": "defend",      "crop": Rect2(0.00, 0.00, 1.00, 1.00), "flip": false, "tint": Color(1.04, 0.96, 0.88), "accent": Color(0.95, 0.72, 0.25), "motif": "none"},
		"rending_claw":     {"src": "blood",       "crop": Rect2(0.00, 0.00, 1.00, 1.00), "flip": false, "tint": Color(1.08, 0.92, 0.92), "accent": Color(0.98, 0.22, 0.20), "motif": "none"},
		"ferocious_swipe":  {"src": "claw",        "crop": Rect2(0.08, 0.12, 0.84, 0.76), "flip": true,  "tint": Color(1.18, 0.82, 0.55), "accent": Color(1.00, 0.72, 0.18), "motif": "arc_sweep"},
		"bleed_slash":      {"src": "blood",       "crop": Rect2(0.10, 0.08, 0.80, 0.80), "flip": true,  "tint": Color(1.22, 0.65, 0.65), "accent": Color(0.95, 0.12, 0.18), "motif": "drops"},
		"primal_roar":      {"src": "roar",        "crop": Rect2(0.00, 0.00, 1.00, 1.00), "flip": false, "tint": Color(1.05, 0.98, 0.92), "accent": Color(1.00, 0.78, 0.25), "motif": "none"},
		"pounce":           {"src": "savanna_dusk","crop": Rect2(0.06, 0.10, 0.84, 0.78), "flip": false, "tint": Color(1.18, 0.85, 0.62), "accent": Color(1.00, 0.52, 0.14), "motif": "pounce_streak"},
		"thick_hide":       {"src": "defend",      "crop": Rect2(0.12, 0.10, 0.76, 0.78), "flip": true,  "tint": Color(0.95, 0.88, 0.70), "accent": Color(0.82, 0.68, 0.34), "motif": "spikes"},
		"blood_scent":      {"src": "jaws",        "crop": Rect2(0.08, 0.10, 0.82, 0.80), "flip": true,  "tint": Color(1.25, 0.52, 0.50), "accent": Color(0.96, 0.16, 0.22), "motif": "drops"},
		"savage_bite":      {"src": "jaws",        "crop": Rect2(0.00, 0.00, 1.00, 1.00), "flip": false, "tint": Color(1.06, 0.96, 0.90), "accent": Color(1.00, 0.62, 0.18), "motif": "none"},
		"predator_stance":  {"src": "roar",        "crop": Rect2(0.14, 0.08, 0.74, 0.76), "flip": true,  "tint": Color(1.22, 0.68, 0.42), "accent": Color(1.00, 0.45, 0.15), "motif": "rings"},
		"crimson_frenzy":   {"src": "claw",        "crop": Rect2(0.14, 0.14, 0.72, 0.72), "flip": false, "tint": Color(1.30, 0.42, 0.38), "accent": Color(1.00, 0.22, 0.18), "motif": "triple_slash"},
		"hemorrhage":       {"src": "blood",       "crop": Rect2(0.16, 0.14, 0.68, 0.70), "flip": false, "tint": Color(1.35, 0.38, 0.45), "accent": Color(1.00, 0.14, 0.24), "motif": "burst"},
		"battle_trance":    {"src": "campfire",    "crop": Rect2(0.10, 0.12, 0.80, 0.76), "flip": false, "tint": Color(1.25, 0.72, 0.48), "accent": Color(1.00, 0.74, 0.25), "motif": "swirl"},
		"iron_pelt":        {"src": "defend",      "crop": Rect2(0.05, 0.16, 0.82, 0.72), "flip": false, "tint": Color(0.76, 0.88, 1.12), "accent": Color(0.55, 0.80, 1.00), "motif": "shield_arc"},
		"apex_fury":        {"src": "citadel",     "crop": Rect2(0.12, 0.08, 0.76, 0.78), "flip": false, "tint": Color(1.28, 0.56, 0.36), "accent": Color(1.00, 0.50, 0.14), "motif": "rays"},
		"blood_frenzy":     {"src": "citadel",     "crop": Rect2(0.06, 0.18, 0.82, 0.74), "flip": true,  "tint": Color(1.18, 0.48, 0.55), "accent": Color(0.95, 0.24, 0.32), "motif": "shield_arc"},
		"reckless_charge":  {"src": "savanna_day", "crop": Rect2(0.12, 0.14, 0.78, 0.74), "flip": true,  "tint": Color(1.28, 0.68, 0.42), "accent": Color(1.00, 0.36, 0.16), "motif": "pounce_streak"},
		"maul":             {"src": "jaws",        "crop": Rect2(0.14, 0.14, 0.72, 0.72), "flip": false, "tint": Color(1.28, 0.74, 0.38), "accent": Color(1.00, 0.78, 0.20), "motif": "triple_slash"},
		"apex_predator":    {"src": "totem",       "crop": Rect2(0.06, 0.06, 0.88, 0.86), "flip": false, "tint": Color(1.16, 0.88, 0.56), "accent": Color(1.00, 0.82, 0.24), "motif": "rays"},
		"king_slayer":      {"src": "citadel",     "crop": Rect2(0.16, 0.06, 0.68, 0.78), "flip": false, "tint": Color(1.30, 0.78, 0.45), "accent": Color(1.00, 0.84, 0.22), "motif": "triple_slash"},
		"primal_wrath":     {"src": "roar",        "crop": Rect2(0.10, 0.14, 0.80, 0.74), "flip": false, "tint": Color(1.32, 0.50, 0.26), "accent": Color(1.00, 0.40, 0.12), "motif": "burst"},

		# === CHIMPANZEE (23) ===
		"chimp_strike":     {"src": "daggers",     "crop": Rect2(0.00, 0.00, 1.00, 1.00), "flip": false, "tint": Color(1.02, 1.04, 0.98), "accent": Color(0.32, 0.95, 0.56), "motif": "none"},
		"chimp_defend":     {"src": "leap",        "crop": Rect2(0.00, 0.00, 1.00, 1.00), "flip": false, "tint": Color(0.92, 1.05, 1.08), "accent": Color(0.36, 0.86, 0.96), "motif": "none"},
		"venom_dart":       {"src": "venom",       "crop": Rect2(0.00, 0.00, 1.00, 1.00), "flip": false, "tint": Color(1.00, 1.06, 0.96), "accent": Color(0.34, 0.96, 0.36), "motif": "none"},
		"agile_feint":      {"src": "leap",        "crop": Rect2(0.10, 0.08, 0.80, 0.80), "flip": true,  "tint": Color(0.84, 1.08, 0.96), "accent": Color(0.42, 0.92, 0.74), "motif": "arc_sweep"},
		"bone_shiv":        {"src": "daggers",     "crop": Rect2(0.16, 0.14, 0.68, 0.70), "flip": true,  "tint": Color(0.88, 1.15, 0.88), "accent": Color(0.55, 1.00, 0.68), "motif": "pounce_streak"},
		"dagger_toss":      {"src": "daggers",     "crop": Rect2(0.06, 0.14, 0.84, 0.74), "flip": false, "tint": Color(0.76, 1.06, 1.16), "accent": Color(0.40, 0.90, 1.00), "motif": "arc_sweep"},
		"toxic_spit":       {"src": "venom",       "crop": Rect2(0.12, 0.10, 0.76, 0.78), "flip": true,  "tint": Color(0.82, 1.24, 0.68), "accent": Color(0.40, 1.00, 0.30), "motif": "bubbles"},
		"canopy_leap":      {"src": "leap",        "crop": Rect2(0.06, 0.04, 0.84, 0.78), "flip": false, "tint": Color(0.74, 1.14, 0.92), "accent": Color(0.38, 0.96, 0.72), "motif": "shield_arc"},
		"treetop_ambush":   {"src": "daggers",     "crop": Rect2(0.08, 0.04, 0.82, 0.78), "flip": false, "tint": Color(0.60, 1.16, 0.78), "accent": Color(0.36, 0.98, 0.56), "motif": "pounce_streak"},
		"high_branch":      {"src": "thorns",      "crop": Rect2(0.10, 0.04, 0.80, 0.78), "flip": true,  "tint": Color(0.66, 1.22, 0.84), "accent": Color(0.42, 0.98, 0.66), "motif": "rays"},
		"vine_swing":       {"src": "leap",        "crop": Rect2(0.14, 0.06, 0.76, 0.76), "flip": true,  "tint": Color(0.56, 1.24, 0.72), "accent": Color(0.34, 0.98, 0.56), "motif": "swirl"},
		"branch_kick":      {"src": "leap",        "crop": Rect2(0.12, 0.08, 0.78, 0.76), "flip": true,  "tint": Color(0.72, 1.18, 0.66), "accent": Color(0.54, 0.98, 0.42), "motif": "arc_sweep"},
		"canopy_rain":      {"src": "venom",       "crop": Rect2(0.06, 0.04, 0.84, 0.78), "flip": false, "tint": Color(0.54, 1.28, 0.76), "accent": Color(0.32, 1.00, 0.48), "motif": "drops"},
		"bramble_perch":    {"src": "thorns",      "crop": Rect2(0.06, 0.14, 0.82, 0.76), "flip": false, "tint": Color(0.62, 1.16, 0.62), "accent": Color(0.44, 0.96, 0.46), "motif": "spikes"},
		"apex_canopy":      {"src": "thorns",      "crop": Rect2(0.08, 0.06, 0.84, 0.82), "flip": true,  "tint": Color(0.64, 1.26, 0.86), "accent": Color(0.46, 1.00, 0.72), "motif": "burst"},
		"twin_daggers":     {"src": "daggers",     "crop": Rect2(0.10, 0.06, 0.80, 0.82), "flip": true,  "tint": Color(1.06, 1.12, 0.74), "accent": Color(0.68, 1.00, 0.42), "motif": "cross_slash"},
		"thorny_vines":     {"src": "thorns",      "crop": Rect2(0.00, 0.00, 1.00, 1.00), "flip": false, "tint": Color(1.00, 1.06, 0.96), "accent": Color(0.38, 0.92, 0.42), "motif": "none"},
		"ambush_flurry":    {"src": "daggers",     "crop": Rect2(0.14, 0.10, 0.74, 0.76), "flip": false, "tint": Color(0.64, 1.18, 0.96), "accent": Color(0.30, 0.96, 0.78), "motif": "triple_slash"},
		"clever_feint":     {"src": "leap",        "crop": Rect2(0.14, 0.12, 0.76, 0.74), "flip": true,  "tint": Color(0.76, 1.08, 1.16), "accent": Color(0.48, 0.88, 1.00), "motif": "swirl"},
		"venom_flask":      {"src": "venom",       "crop": Rect2(0.08, 0.14, 0.84, 0.74), "flip": false, "tint": Color(0.72, 1.18, 0.88), "accent": Color(0.30, 0.98, 0.56), "motif": "rings"},
		"catalyst_brew":    {"src": "venom",       "crop": Rect2(0.18, 0.16, 0.64, 0.68), "flip": true,  "tint": Color(0.95, 1.32, 0.52), "accent": Color(0.62, 1.00, 0.22), "motif": "burst"},
		"acrobatics":       {"src": "leap",        "crop": Rect2(0.14, 0.12, 0.74, 0.74), "flip": false, "tint": Color(0.72, 1.12, 1.22), "accent": Color(0.45, 0.92, 1.00), "motif": "swirl"},
		"blur_step":        {"src": "leap",        "crop": Rect2(0.06, 0.18, 0.82, 0.72), "flip": true,  "tint": Color(0.62, 1.18, 1.10), "accent": Color(0.30, 0.96, 0.86), "motif": "rings"},
		"bramble_armor":    {"src": "thorns",      "crop": Rect2(0.12, 0.10, 0.76, 0.78), "flip": true,  "tint": Color(0.88, 1.16, 0.70), "accent": Color(0.52, 0.96, 0.34), "motif": "spikes"},
		"noxious_canopy":   {"src": "thorns",      "crop": Rect2(0.06, 0.16, 0.84, 0.74), "flip": false, "tint": Color(0.66, 1.24, 0.78), "accent": Color(0.28, 0.98, 0.42), "motif": "bubbles"},
		"blade_dance":      {"src": "daggers",     "crop": Rect2(0.04, 0.08, 0.88, 0.80), "flip": true,  "tint": Color(0.74, 1.22, 0.80), "accent": Color(0.40, 1.00, 0.58), "motif": "burst"},
		"skirmish":         {"src": "daggers",     "crop": Rect2(0.10, 0.10, 0.80, 0.78), "flip": true,  "tint": Color(0.62, 1.18, 0.82), "accent": Color(0.34, 0.96, 0.62), "motif": "cross_slash"},
		"thousand_cuts":    {"src": "daggers",     "crop": Rect2(0.06, 0.06, 0.86, 0.84), "flip": false, "tint": Color(0.68, 1.20, 0.88), "accent": Color(0.34, 0.98, 0.66), "motif": "triple_slash"},
		"deadly_toxin":     {"src": "venom",       "crop": Rect2(0.08, 0.08, 0.84, 0.82), "flip": false, "tint": Color(0.72, 1.28, 0.62), "accent": Color(0.36, 1.00, 0.32), "motif": "bubbles"},
		"canopy_mastery":   {"src": "leap",        "crop": Rect2(0.08, 0.08, 0.82, 0.80), "flip": true,  "tint": Color(0.74, 1.18, 0.96), "accent": Color(0.38, 0.96, 0.78), "motif": "rays"},

		# === EAGLE (21) ===
		"eagle_strike":     {"src": "eagle_talons",   "crop": Rect2(0.00, 0.00, 1.00, 1.00), "flip": false, "tint": Color(1.04, 1.04, 1.06), "accent": Color(0.45, 0.90, 1.00), "motif": "none"},
		"eagle_defend":     {"src": "eagle_wings",    "crop": Rect2(0.00, 0.00, 1.00, 1.00), "flip": false, "tint": Color(1.02, 1.04, 1.06), "accent": Color(0.42, 0.90, 1.00), "motif": "none"},
		"sky_dive":         {"src": "eagle_storm",    "crop": Rect2(0.00, 0.00, 1.00, 1.00), "flip": false, "tint": Color(1.04, 1.04, 1.06), "accent": Color(1.00, 0.86, 0.34), "motif": "none"},
		"wind_feather":     {"src": "eagle_feathers", "crop": Rect2(0.00, 0.00, 1.00, 1.00), "flip": false, "tint": Color(1.02, 1.04, 1.08), "accent": Color(0.68, 0.94, 1.00), "motif": "none"},
		"gale_gust":        {"src": "eagle_wings",    "crop": Rect2(0.08, 0.08, 0.84, 0.82), "flip": true,  "tint": Color(0.84, 1.06, 1.18), "accent": Color(0.45, 0.92, 1.00), "motif": "swirl"},
		"updraft":          {"src": "eagle_feathers", "crop": Rect2(0.08, 0.06, 0.84, 0.82), "flip": true,  "tint": Color(0.88, 1.08, 1.16), "accent": Color(0.58, 0.96, 1.00), "motif": "rays"},
		"feather_barrage":  {"src": "eagle_feathers", "crop": Rect2(0.06, 0.10, 0.86, 0.80), "flip": false, "tint": Color(1.08, 1.04, 1.12), "accent": Color(0.98, 0.88, 0.42), "motif": "arc_sweep"},
		"wind_wall":        {"src": "eagle_wings",    "crop": Rect2(0.10, 0.06, 0.80, 0.82), "flip": false, "tint": Color(0.78, 1.06, 1.22), "accent": Color(0.38, 0.92, 1.00), "motif": "shield_arc"},
		"keen_sight":       {"src": "eagle_storm",    "crop": Rect2(0.12, 0.04, 0.76, 0.78), "flip": true,  "tint": Color(1.08, 1.02, 1.06), "accent": Color(1.00, 0.88, 0.36), "motif": "rings"},
		"talon_rake":       {"src": "eagle_talons",   "crop": Rect2(0.08, 0.08, 0.84, 0.80), "flip": true,  "tint": Color(1.18, 0.86, 0.92), "accent": Color(0.96, 0.34, 0.36), "motif": "drops"},
		"thermal_glide":    {"src": "eagle_wings",    "crop": Rect2(0.12, 0.10, 0.78, 0.78), "flip": true,  "tint": Color(1.12, 1.04, 0.94), "accent": Color(0.98, 0.84, 0.40), "motif": "arc_sweep"},
		"dive_bomb":        {"src": "eagle_storm",    "crop": Rect2(0.08, 0.08, 0.82, 0.82), "flip": false, "tint": Color(1.14, 0.96, 1.12), "accent": Color(1.00, 0.78, 0.24), "motif": "burst"},
		"cyclone_sweep":    {"src": "eagle_storm",    "crop": Rect2(0.12, 0.10, 0.78, 0.78), "flip": true,  "tint": Color(0.78, 1.06, 1.24), "accent": Color(0.42, 0.94, 1.00), "motif": "swirl"},
		"razor_plumes":     {"src": "eagle_feathers", "crop": Rect2(0.12, 0.08, 0.78, 0.80), "flip": true,  "tint": Color(0.92, 1.08, 1.18), "accent": Color(0.56, 0.94, 1.00), "motif": "cross_slash"},
		"aerie_focus":      {"src": "eagle_wings",    "crop": Rect2(0.06, 0.04, 0.86, 0.86), "flip": false, "tint": Color(1.10, 1.04, 1.12), "accent": Color(0.98, 0.86, 0.34), "motif": "rays"},
		"tempest_veil":     {"src": "eagle_wings",    "crop": Rect2(0.14, 0.10, 0.74, 0.78), "flip": true,  "tint": Color(0.74, 0.98, 1.24), "accent": Color(0.56, 0.88, 1.00), "motif": "rings"},
		"stoop_strike":     {"src": "eagle_talons",   "crop": Rect2(0.10, 0.06, 0.80, 0.82), "flip": false, "tint": Color(1.12, 1.04, 1.12), "accent": Color(1.00, 0.86, 0.28), "motif": "pounce_streak"},
		"sky_sovereign":    {"src": "eagle_storm",    "crop": Rect2(0.06, 0.04, 0.88, 0.86), "flip": true,  "tint": Color(1.14, 1.06, 1.04), "accent": Color(0.98, 0.84, 0.32), "motif": "rings"},
		"hurricane_fury":   {"src": "eagle_storm",    "crop": Rect2(0.06, 0.08, 0.86, 0.84), "flip": false, "tint": Color(0.76, 0.98, 1.28), "accent": Color(0.40, 0.92, 1.00), "motif": "burst"},
		"apex_stoop":       {"src": "eagle_talons",   "crop": Rect2(0.06, 0.06, 0.86, 0.84), "flip": true,  "tint": Color(1.16, 1.02, 1.14), "accent": Color(1.00, 0.82, 0.24), "motif": "triple_slash"},
		"wind_god_blessing":{"src": "eagle_feathers", "crop": Rect2(0.08, 0.06, 0.84, 0.84), "flip": false, "tint": Color(1.14, 1.08, 1.16), "accent": Color(1.00, 0.90, 0.36), "motif": "rays"},

		# === SHARK (19) ===
		"shark_strike":     {"src": "shark_jaws",      "crop": Rect2(0.00, 0.00, 1.00, 1.00), "flip": false, "tint": Color(1.02, 1.04, 1.06), "accent": Color(0.28, 0.88, 1.00), "motif": "none"},
		"shark_defend":     {"src": "shark_armor",     "crop": Rect2(0.00, 0.00, 1.00, 1.00), "flip": false, "tint": Color(1.02, 1.04, 1.06), "accent": Color(0.26, 0.82, 0.96), "motif": "none"},
		"deep_dive":        {"src": "shark_armor",     "crop": Rect2(0.06, 0.04, 0.86, 0.84), "flip": true,  "tint": Color(0.76, 1.06, 1.24), "accent": Color(0.22, 0.92, 1.00), "motif": "swirl"},
		"serrated_bite":    {"src": "shark_jaws",      "crop": Rect2(0.08, 0.08, 0.84, 0.82), "flip": true,  "tint": Color(1.16, 0.88, 0.94), "accent": Color(0.96, 0.24, 0.30), "motif": "drops"},
		"riptide_slash":    {"src": "shark_jaws",      "crop": Rect2(0.08, 0.08, 0.84, 0.82), "flip": false, "tint": Color(0.84, 1.08, 1.18), "accent": Color(0.32, 0.94, 1.00), "motif": "arc_sweep"},
		"undertow":         {"src": "shark_armor",     "crop": Rect2(0.10, 0.08, 0.82, 0.80), "flip": false, "tint": Color(0.74, 1.02, 1.22), "accent": Color(0.26, 0.88, 0.98), "motif": "rings"},
		"blood_trail":      {"src": "shark_jaws",      "crop": Rect2(0.12, 0.06, 0.78, 0.80), "flip": false, "tint": Color(1.22, 0.78, 0.86), "accent": Color(0.98, 0.20, 0.28), "motif": "drops"},
		"kelp_armor":       {"src": "shark_armor",     "crop": Rect2(0.08, 0.08, 0.84, 0.82), "flip": true,  "tint": Color(0.84, 1.14, 1.02), "accent": Color(0.28, 0.94, 0.76), "motif": "spikes"},
		"reef_surge":       {"src": "shark_armor",     "crop": Rect2(0.12, 0.06, 0.78, 0.80), "flip": false, "tint": Color(0.88, 1.12, 1.20), "accent": Color(0.38, 0.96, 1.00), "motif": "rays"},
		"thrash":           {"src": "shark_jaws",      "crop": Rect2(0.06, 0.08, 0.86, 0.82), "flip": true,  "tint": Color(1.08, 0.96, 1.10), "accent": Color(0.94, 0.30, 0.34), "motif": "triple_slash"},
		"breach_strike":    {"src": "shark_jaws",      "crop": Rect2(0.06, 0.04, 0.86, 0.86), "flip": true,  "tint": Color(0.96, 1.08, 1.20), "accent": Color(0.34, 0.96, 1.00), "motif": "burst"},
		"abyssal_hide":     {"src": "shark_armor",     "crop": Rect2(0.12, 0.10, 0.78, 0.80), "flip": false, "tint": Color(0.78, 0.98, 1.18), "accent": Color(0.50, 0.90, 1.00), "motif": "shield_arc"},
		"feeding_frenzy":   {"src": "shark_jaws",      "crop": Rect2(0.10, 0.10, 0.80, 0.80), "flip": false, "tint": Color(1.26, 0.74, 0.84), "accent": Color(1.00, 0.18, 0.24), "motif": "cross_slash"},
		"crimson_tide":     {"src": "shark_jaws",      "crop": Rect2(0.10, 0.08, 0.80, 0.82), "flip": true,  "tint": Color(1.24, 0.76, 0.88), "accent": Color(0.98, 0.22, 0.32), "motif": "bubbles"},
		"silent_depths":    {"src": "shark_armor",     "crop": Rect2(0.14, 0.12, 0.76, 0.78), "flip": true,  "tint": Color(0.68, 0.94, 1.22), "accent": Color(0.28, 0.88, 1.00), "motif": "rings"},
		"predator_surge":   {"src": "shark_jaws",      "crop": Rect2(0.06, 0.10, 0.86, 0.80), "flip": false, "tint": Color(0.90, 1.10, 1.22), "accent": Color(0.42, 0.98, 1.00), "motif": "pounce_streak"},
		"megalodon_jaws":   {"src": "shark_jaws",      "crop": Rect2(0.04, 0.04, 0.92, 0.90), "flip": true,  "tint": Color(1.12, 0.96, 1.10), "accent": Color(1.00, 0.28, 0.28), "motif": "burst"},
		"maelstrom":        {"src": "shark_jaws",      "crop": Rect2(0.08, 0.06, 0.84, 0.84), "flip": false, "tint": Color(0.82, 1.06, 1.24), "accent": Color(0.32, 0.96, 1.00), "motif": "swirl"},
		"leviathan_form":   {"src": "shark_armor",     "crop": Rect2(0.06, 0.04, 0.88, 0.86), "flip": true,  "tint": Color(0.92, 1.08, 1.20), "accent": Color(0.42, 0.98, 1.00), "motif": "rays"},

		# === WOLF (19) ===
		"wolf_strike":      {"src": "wolf_fangs",      "crop": Rect2(0.00, 0.00, 1.00, 1.00), "flip": false, "tint": Color(1.02, 1.02, 1.06), "accent": Color(0.76, 0.62, 1.00), "motif": "none"},
		"wolf_defend":      {"src": "wolf_pelt",       "crop": Rect2(0.00, 0.00, 1.00, 1.00), "flip": false, "tint": Color(1.02, 1.02, 1.06), "accent": Color(0.72, 0.66, 1.00), "motif": "none"},
		"call_the_pack":    {"src": "wolf_pack",       "crop": Rect2(0.00, 0.00, 1.00, 1.00), "flip": false, "tint": Color(1.02, 1.02, 1.08), "accent": Color(0.80, 0.64, 1.00), "motif": "none"},
		"moonlit_lunge":    {"src": "wolf_fangs",      "crop": Rect2(0.06, 0.06, 0.88, 0.84), "flip": true,  "tint": Color(0.96, 1.00, 1.14), "accent": Color(0.82, 0.74, 1.00), "motif": "pounce_streak"},
		"lone_howl":        {"src": "wolf_pack",       "crop": Rect2(0.10, 0.06, 0.82, 0.82), "flip": true,  "tint": Color(0.92, 0.94, 1.16), "accent": Color(0.78, 0.60, 1.00), "motif": "rays"},
		"frost_bite":       {"src": "wolf_fangs",      "crop": Rect2(0.08, 0.08, 0.84, 0.82), "flip": true,  "tint": Color(0.84, 1.04, 1.22), "accent": Color(0.68, 0.88, 1.00), "motif": "cross_slash"},
		"pack_rush":        {"src": "wolf_pack",       "crop": Rect2(0.08, 0.08, 0.84, 0.80), "flip": true,  "tint": Color(1.06, 0.94, 1.18), "accent": Color(0.86, 0.58, 1.00), "motif": "pounce_streak"},
		"stalk_prey":       {"src": "wolf_pelt",       "crop": Rect2(0.10, 0.08, 0.80, 0.80), "flip": true,  "tint": Color(0.88, 0.92, 1.14), "accent": Color(0.70, 0.68, 1.00), "motif": "swirl"},
		"hamstring":        {"src": "wolf_fangs",      "crop": Rect2(0.10, 0.10, 0.80, 0.80), "flip": false, "tint": Color(1.20, 0.82, 0.96), "accent": Color(0.96, 0.28, 0.44), "motif": "drops"},
		"night_sprint":     {"src": "wolf_pack",       "crop": Rect2(0.12, 0.06, 0.78, 0.78), "flip": false, "tint": Color(0.94, 0.98, 1.18), "accent": Color(0.84, 0.76, 1.00), "motif": "arc_sweep"},
		"feral_howl":       {"src": "wolf_fangs",      "crop": Rect2(0.10, 0.06, 0.80, 0.80), "flip": false, "tint": Color(1.12, 0.86, 1.18), "accent": Color(0.92, 0.54, 1.00), "motif": "rings"},
		"pack_frenzy":      {"src": "wolf_pack",       "crop": Rect2(0.06, 0.08, 0.86, 0.82), "flip": true,  "tint": Color(1.08, 0.90, 1.18), "accent": Color(0.82, 0.62, 1.00), "motif": "triple_slash"},
		"alpha_command":    {"src": "wolf_pack",       "crop": Rect2(0.06, 0.04, 0.86, 0.84), "flip": false, "tint": Color(1.08, 1.02, 1.18), "accent": Color(0.92, 0.80, 1.00), "motif": "rays"},
		"winter_coat":      {"src": "wolf_pelt",       "crop": Rect2(0.08, 0.08, 0.84, 0.82), "flip": false, "tint": Color(0.86, 1.04, 1.22), "accent": Color(0.78, 0.88, 1.00), "motif": "shield_arc"},
		"moon_scent":       {"src": "wolf_pelt",       "crop": Rect2(0.12, 0.10, 0.78, 0.78), "flip": true,  "tint": Color(0.96, 0.94, 1.18), "accent": Color(0.82, 0.72, 1.00), "motif": "rings"},
		"shadow_ambush":    {"src": "wolf_pack",       "crop": Rect2(0.10, 0.10, 0.80, 0.80), "flip": false, "tint": Color(0.84, 0.86, 1.18), "accent": Color(0.78, 0.56, 1.00), "motif": "burst"},
		"alpha_pounce":     {"src": "wolf_fangs",      "crop": Rect2(0.06, 0.06, 0.88, 0.86), "flip": true,  "tint": Color(1.10, 0.92, 1.20), "accent": Color(0.96, 0.64, 1.00), "motif": "burst"},
		"bloodmoon_howl":   {"src": "wolf_fangs",      "crop": Rect2(0.08, 0.06, 0.84, 0.84), "flip": false, "tint": Color(1.24, 0.76, 1.02), "accent": Color(1.00, 0.36, 0.66), "motif": "burst"},
		"pack_overrun":     {"src": "wolf_pack",       "crop": Rect2(0.04, 0.04, 0.92, 0.90), "flip": true,  "tint": Color(1.06, 0.92, 1.22), "accent": Color(0.88, 0.66, 1.00), "motif": "rays"},

		# === NEUTRAL (8) ===
		"quick_slash":      {"src": "claw",        "crop": Rect2(0.16, 0.06, 0.72, 0.78), "flip": true,  "tint": Color(1.12, 1.10, 0.88), "accent": Color(1.00, 0.92, 0.45), "motif": "pounce_streak"},
		"fortify":          {"src": "defend",      "crop": Rect2(0.14, 0.14, 0.72, 0.72), "flip": false, "tint": Color(1.12, 1.04, 0.86), "accent": Color(0.95, 0.84, 0.42), "motif": "shield_arc"},
		"adrenaline_surge": {"src": "savanna_dusk","crop": Rect2(0.16, 0.14, 0.70, 0.72), "flip": false, "tint": Color(1.26, 0.96, 0.56), "accent": Color(1.00, 0.86, 0.25), "motif": "rays"},
		"savanna_mend":     {"src": "campfire",    "crop": Rect2(0.14, 0.16, 0.72, 0.72), "flip": false, "tint": Color(0.92, 1.18, 0.88), "accent": Color(0.45, 0.98, 0.58), "motif": "rings"},
		"intimidate":       {"src": "roar",        "crop": Rect2(0.16, 0.12, 0.70, 0.74), "flip": true,  "tint": Color(1.08, 0.78, 1.18), "accent": Color(0.84, 0.50, 1.00), "motif": "rings"},
		"hunters_mark":     {"src": "savanna_day", "crop": Rect2(0.16, 0.16, 0.70, 0.70), "flip": false, "tint": Color(1.22, 0.72, 0.62), "accent": Color(1.00, 0.34, 0.26), "motif": "cross_slash"},
		"stone_skin":       {"src": "defend",      "crop": Rect2(0.08, 0.06, 0.82, 0.82), "flip": true,  "tint": Color(0.86, 0.82, 1.16), "accent": Color(0.76, 0.70, 1.00), "motif": "rings"},
		"ancient_totem":    {"src": "totem",       "crop": Rect2(0.00, 0.00, 1.00, 1.00), "flip": false, "tint": Color(1.04, 1.02, 0.96), "accent": Color(1.00, 0.84, 0.30), "motif": "none"},

		# === STATUS & CURSE (4) ===
		"wound":            {"src": "blood",       "crop": Rect2(0.20, 0.18, 0.62, 0.64), "flip": true,  "tint": Color(0.88, 0.42, 0.46), "accent": Color(0.85, 0.18, 0.24), "motif": "cross_slash"},
		"dazed":            {"src": "curse",       "crop": Rect2(0.12, 0.12, 0.76, 0.76), "flip": true,  "tint": Color(0.86, 0.80, 1.24), "accent": Color(0.72, 0.56, 1.00), "motif": "swirl"},
		"burn":             {"src": "campfire",    "crop": Rect2(0.18, 0.22, 0.64, 0.64), "flip": false, "tint": Color(1.36, 0.58, 0.30), "accent": Color(1.00, 0.42, 0.12), "motif": "burst"},
		"injury":           {"src": "curse",       "crop": Rect2(0.00, 0.00, 1.00, 1.00), "flip": false, "tint": Color(1.00, 0.92, 0.98), "accent": Color(0.88, 0.22, 0.34), "motif": "none"},
	}

func _fallback_recipe(_cid: String, card: Dictionary, idx: int) -> Dictionary:
	var keys := _sources.keys()
	return {
		"src": keys[idx % keys.size()],
		"crop": Rect2(0.08, 0.08, 0.84, 0.84),
		"flip": (idx % 2 == 1),
		"tint": Color(1.05, 0.98, 0.95),
		"accent": UITheme.rarity_color(str(card.get("rarity", "common"))),
		"motif": "rings",
	}

func _compose_card_art(src: Image, rec: Dictionary) -> Image:
	var sw := src.get_width()
	var sh := src.get_height()
	var cr: Rect2 = rec["crop"]
	var rx := clampi(int(cr.position.x * sw), 0, sw - 2)
	var ry := clampi(int(cr.position.y * sh), 0, sh - 2)
	var rw := clampi(int(cr.size.x * sw), 2, sw - rx)
	var rh := clampi(int(cr.size.y * sh), 2, sh - ry)
	var img: Image = src.get_region(Rect2i(rx, ry, rw, rh))
	if bool(rec["flip"]):
		img.flip_x()
	img.resize(360, 260, Image.INTERPOLATE_LANCZOS)

	var tint: Color = rec["tint"]
	var w := 360
	var h := 260
	# Apply color mood + subtle painterly dark edge vignette
	for y in range(h):
		var ny := (float(y) / float(h) - 0.5) * 2.0
		for x in range(w):
			var nx := (float(x) / float(w) - 0.5) * 2.0
			var vig := clampf(1.0 - (nx * nx + ny * ny) * 0.24, 0.52, 1.0)
			var c := img.get_pixel(x, y)
			var r := clampf(c.r * tint.r * vig, 0.0, 1.0)
			var g := clampf(c.g * tint.g * vig, 0.0, 1.0)
			var b := clampf(c.b * tint.b * vig, 0.0, 1.0)
			img.set_pixel(x, y, Color(r, g, b, 1.0))

	# Paint bespoke foreground motif so every card reads distinctly at a glance
	var motif: String = rec["motif"]
	var acc: Color = rec["accent"]
	match motif:
		"triple_slash":
			for k in range(-1, 2):
				_paint_glow_line(img, Vector2(65 + k * 46, 36), Vector2(245 + k * 46, 224), 7.5, acc)
		"cross_slash":
			_paint_glow_line(img, Vector2(72, 42), Vector2(288, 218), 8.0, acc)
			_paint_glow_line(img, Vector2(288, 42), Vector2(72, 218), 8.0, acc)
		"pounce_streak":
			_paint_glow_line(img, Vector2(40, 210), Vector2(315, 58), 9.0, acc)
			_paint_glow_line(img, Vector2(62, 228), Vector2(325, 92), 4.5, acc.lightened(0.35))
		"arc_sweep":
			_paint_arc(img, Vector2(180, 155), 95.0, -2.5, -0.55, 8.0, acc)
			_paint_arc(img, Vector2(180, 165), 74.0, -2.4, -0.65, 4.0, Color(1, 0.96, 0.85))
		"shield_arc":
			_paint_arc(img, Vector2(180, 130), 86.0, 0.0, TAU, 6.0, acc)
			_paint_arc(img, Vector2(180, 130), 62.0, -2.3, -0.8, 5.0, Color(1, 0.98, 0.9))
		"rings":
			_paint_arc(img, Vector2(180, 130), 54.0, 0.0, TAU, 5.5, acc)
			_paint_arc(img, Vector2(180, 130), 92.0, 0.0, TAU, 3.5, acc.lightened(0.25))
		"rays":
			for i in range(8):
				var ang := float(i) * TAU / 8.0
				_paint_glow_line(img, Vector2(180, 130) + Vector2(cos(ang), sin(ang)) * 28.0, Vector2(180, 130) + Vector2(cos(ang), sin(ang)) * 125.0, 4.5, acc)
		"burst":
			for i in range(10):
				var ang := float(i) * TAU / 10.0 + 0.15
				_paint_glow_line(img, Vector2(180, 130) + Vector2(cos(ang), sin(ang)) * 16.0, Vector2(180, 130) + Vector2(cos(ang), sin(ang)) * 105.0, 5.5, acc)
		"drops", "bubbles":
			var pts := [Vector2(105, 85), Vector2(180, 65), Vector2(255, 92), Vector2(138, 165), Vector2(226, 175), Vector2(180, 128)]
			var rads := [14.0, 18.0, 12.0, 16.0, 13.0, 22.0]
			for i in range(pts.size()):
				_paint_orb(img, pts[i], rads[i], acc)
		"spikes":
			for i in range(6):
				var sx := 60.0 + float(i) * 48.0
				_paint_glow_line(img, Vector2(sx, 225), Vector2(sx + 14.0, 125 + (i % 2) * 28), 6.0, acc)
		"swirl":
			for i in range(36):
				var t := float(i) / 36.0
				var ang := t * TAU * 1.8
				var r := lerpf(16.0, 96.0, t)
				_paint_orb(img, Vector2(180 + cos(ang) * r, 130 + sin(ang) * r * 0.72), lerpf(7.0, 3.0, t), acc)
	return img

func _blend_px(img: Image, x: int, y: int, col: Color, alpha: float) -> void:
	if x < 0 or x >= img.get_width() or y < 0 or y >= img.get_height() or alpha <= 0.005:
		return
	var dst := img.get_pixel(x, y)
	var a := clampf(alpha, 0.0, 1.0)
	img.set_pixel(x, y, Color(
		clampf(dst.r * (1.0 - a * 0.5) + col.r * a, 0.0, 1.0),
		clampf(dst.g * (1.0 - a * 0.5) + col.g * a, 0.0, 1.0),
		clampf(dst.b * (1.0 - a * 0.5) + col.b * a, 0.0, 1.0),
		1.0
	))

func _paint_glow_line(img: Image, p1: Vector2, p2: Vector2, thickness: float, col: Color) -> void:
	var steps := int(p1.distance_to(p2) * 1.2)
	var rad := int(thickness * 1.8)
	for s in range(steps + 1):
		var t := float(s) / float(maxi(1, steps))
		var pt := p1.lerp(p2, t)
		var taper := sin(t * PI)
		var cur_r := maxf(1.5, thickness * taper)
		for dy in range(-rad, rad + 1):
			for dx in range(-rad, rad + 1):
				var d := sqrt(float(dx * dx + dy * dy))
				if d <= cur_r * 1.6:
					var a := pow(1.0 - d / (cur_r * 1.6), 1.8) * 0.65
					var c := col.lerp(Color(1, 0.98, 0.9), clampf(1.0 - d / maxf(1.0, cur_r * 0.6), 0.0, 1.0))
					_blend_px(img, int(pt.x) + dx, int(pt.y) + dy, c, a)

func _paint_arc(img: Image, center: Vector2, radius: float, a0: float, a1: float, thickness: float, col: Color) -> void:
	var steps := 48
	for i in range(steps):
		var t0 := float(i) / float(steps)
		var t1 := float(i + 1) / float(steps)
		var p1 := center + Vector2(cos(lerpf(a0, a1, t0)), sin(lerpf(a0, a1, t0))) * radius
		var p2 := center + Vector2(cos(lerpf(a0, a1, t1)), sin(lerpf(a0, a1, t1))) * radius
		_paint_glow_line(img, p1, p2, thickness * 0.75, col)

func _paint_orb(img: Image, center: Vector2, radius: float, col: Color) -> void:
	var r := int(radius * 1.6)
	for dy in range(-r, r + 1):
		for dx in range(-r, r + 1):
			var d := sqrt(float(dx * dx + dy * dy))
			if d <= radius * 1.5:
				var a := pow(1.0 - d / (radius * 1.5), 2.0) * 0.75
				var c := col.lerp(Color.WHITE, clampf(1.0 - d / maxf(1.0, radius * 0.55), 0.0, 1.0))
				_blend_px(img, int(center.x) + dx, int(center.y) + dy, c, a)
