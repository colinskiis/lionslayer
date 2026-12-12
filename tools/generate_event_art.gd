extends SceneTree

# Run with: godot --headless --path . --script res://tools/generate_event_art.gd
# Composes 15 distinct, atmospheric dark-fantasy painterly event illustrations (380x320)
# into res://assets/art/events/<event_id>.png for every '?' Mystery Room event.

var SOURCE_DIR := OS.get_environment("LION_ART_SOURCE")
const HERO_DIR := "res://assets/art/heroes/"
const ENEMY_DIR := "res://assets/art/enemies/"
const OUT_DIR := "res://assets/art/events/"

var _sources: Dictionary = {}

func _init() -> void:
	if OS.get_environment("LION_ART_SOURCE").is_empty() or not DirAccess.dir_exists_absolute(SOURCE_DIR):
		push_error("Set LION_ART_SOURCE to the original art directory before regenerating artwork.")
		quit(2)
		return
	call_deferred("_run")

func _run() -> void:
	DirAccess.make_dir_recursive_absolute(OUT_DIR)
	_load_sources()

	var recipes := {
		"baobab_shrine":       {"bg": "totem",        "crop": Rect2(0.04, 0.04, 0.92, 0.92), "flip": false, "tint": Color(1.16, 0.78, 0.72), "glow": Color(0.98, 0.34, 0.24, 0.34), "overlay": ""},
		"abandoned_pack":      {"bg": "savanna_day",  "crop": Rect2(0.06, 0.10, 0.88, 0.84), "flip": false, "tint": Color(1.14, 0.96, 0.72), "glow": Color(1.00, 0.78, 0.24, 0.30), "overlay": ""},
		"ancient_whetstone":   {"bg": "citadel",      "crop": Rect2(0.08, 0.06, 0.84, 0.84), "flip": true,  "tint": Color(1.08, 0.88, 1.12), "glow": Color(0.95, 0.52, 0.20, 0.32), "overlay": ""},
		"wandering_mandrill":  {"bg": "campfire",     "crop": Rect2(0.06, 0.06, 0.88, 0.88), "flip": true,  "tint": Color(0.94, 0.76, 1.24), "glow": Color(0.76, 0.42, 0.98, 0.34), "overlay": "npc_canyon_oracle"},
		"oasis_spring":        {"bg": "shark_armor",  "crop": Rect2(0.04, 0.02, 0.92, 0.90), "flip": false, "tint": Color(0.74, 1.12, 1.28), "glow": Color(0.36, 0.92, 1.00, 0.30), "overlay": ""},
		"fallen_hunter":       {"bg": "daggers",      "crop": Rect2(0.04, 0.04, 0.92, 0.92), "flip": true,  "tint": Color(1.12, 0.94, 0.76), "glow": Color(0.95, 0.74, 0.28, 0.28), "overlay": ""},
		"orphaned_lion_cub":   {"bg": "savanna_day",  "crop": Rect2(0.04, 0.06, 0.92, 0.88), "flip": true,  "tint": Color(1.08, 0.96, 0.82), "glow": Color(1.00, 0.76, 0.28, 0.26), "overlay": "enemy_lioness"},
		"wandering_alchemist": {"bg": "venom",        "crop": Rect2(0.04, 0.04, 0.92, 0.92), "flip": false, "tint": Color(0.84, 1.20, 0.82), "glow": Color(0.32, 0.98, 0.46, 0.34), "overlay": ""},
		"pride_ambush":        {"bg": "savanna_dusk", "crop": Rect2(0.06, 0.06, 0.88, 0.86), "flip": false, "tint": Color(1.14, 0.74, 0.68), "glow": Color(0.96, 0.26, 0.20, 0.32), "overlay": "enemy_panther"},
		"cursed_vault":        {"bg": "curse",        "crop": Rect2(0.04, 0.04, 0.92, 0.92), "flip": false, "tint": Color(1.12, 0.82, 1.10), "glow": Color(1.00, 0.72, 0.22, 0.34), "overlay": ""},
		"spirit_mirror":       {"bg": "wolf_pelt",    "crop": Rect2(0.04, 0.04, 0.92, 0.92), "flip": true,  "tint": Color(0.86, 0.88, 1.28), "glow": Color(0.68, 0.62, 1.00, 0.34), "overlay": ""},
		"bone_gambler":        {"bg": "campfire",     "crop": Rect2(0.08, 0.10, 0.84, 0.84), "flip": false, "tint": Color(1.18, 0.94, 0.68), "glow": Color(1.00, 0.78, 0.24, 0.32), "overlay": ""},
		"ancient_forge":       {"bg": "campfire",     "crop": Rect2(0.02, 0.08, 0.94, 0.86), "flip": false, "tint": Color(1.30, 0.82, 0.56), "glow": Color(1.00, 0.48, 0.14, 0.38), "overlay": ""},
		"whispering_idol":     {"bg": "totem",        "crop": Rect2(0.06, 0.04, 0.88, 0.90), "flip": true,  "tint": Color(0.82, 0.94, 1.24), "glow": Color(0.46, 0.78, 1.00, 0.34), "overlay": ""},
		"starlit_library":     {"bg": "eagle_storm",  "crop": Rect2(0.06, 0.04, 0.88, 0.88), "flip": false, "tint": Color(0.82, 0.92, 1.26), "glow": Color(0.58, 0.84, 1.00, 0.34), "overlay": ""},
	}

	var count := 0
	for ev_id in recipes.keys():
		var rec: Dictionary = recipes[ev_id]
		var img := _compose_event_art(rec)
		img.save_png(OUT_DIR + str(ev_id) + ".png")
		count += 1
	print("=== Generated %d unique event illustrations! ===" % count)
	quit(0)

func _load_sources() -> void:
	var dir := DirAccess.open(SOURCE_DIR)
	if dir != null:
		var map_prefixes := {
			"card_art_totem_": "totem",
			"card_art_curse_": "curse",
			"card_art_daggers_": "daggers",
			"card_art_venom_": "venom",
			"card_eagle_storm_": "eagle_storm",
			"card_shark_armor_": "shark_armor",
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

	for pair in [
		["npc_canyon_oracle", HERO_DIR + "npc_canyon_oracle.png"],
		["enemy_lioness", ENEMY_DIR + "enemy_lioness.png"],
		["enemy_panther", ENEMY_DIR + "enemy_panther.png"],
	]:
		if FileAccess.file_exists(pair[1]):
			var ov := Image.new()
			if ov.load(pair[1]) == OK:
				ov.convert(Image.FORMAT_RGBA8)
				_sources[pair[0]] = ov

func _compose_event_art(rec: Dictionary) -> Image:
	var out_w := 380
	var out_h := 320
	var src_key: String = rec["bg"]
	var src: Image = _sources.get(src_key, _sources.values()[0])
	var sw := src.get_width()
	var sh := src.get_height()
	var r: Rect2 = rec["crop"]
	var rx := clampi(int(r.position.x * sw), 0, sw - 2)
	var ry := clampi(int(r.position.y * sh), 0, sh - 2)
	var rw := clampi(int(r.size.x * sw), 2, sw - rx)
	var rh := clampi(int(r.size.y * sh), 2, sh - ry)

	var cropped := src.get_region(Rect2i(rx, ry, rw, rh))
	if rec.get("flip", false):
		cropped.flip_x()
	cropped.resize(out_w, out_h, Image.INTERPOLATE_LANCZOS)

	var tint: Color = rec["tint"]
	var glow: Color = rec["glow"]
	for y in range(out_h):
		var ny := (float(y) / float(out_h) - 0.5) * 2.0
		for x in range(out_w):
			var nx := (float(x) / float(out_w) - 0.5) * 2.0
			var d := sqrt(nx * nx + ny * ny)
			var vig := clampf(1.0 - maxf(0.0, d - 0.52) * 0.58, 0.36, 1.0)
			var g_fac := clampf(1.0 - d * 0.85, 0.0, 1.0) * glow.a
			var c := cropped.get_pixel(x, y)
			var rr := clampf(c.r * tint.r * vig + glow.r * g_fac, 0.0, 1.0)
			var gg := clampf(c.g * tint.g * vig + glow.g * g_fac, 0.0, 1.0)
			var bb := clampf(c.b * tint.b * vig + glow.b * g_fac, 0.0, 1.0)
			cropped.set_pixel(x, y, Color(rr, gg, bb, 1.0))

	var ov_key: String = str(rec.get("overlay", ""))
	if ov_key != "" and _sources.has(ov_key):
		var ov: Image = (_sources[ov_key] as Image).duplicate()
		var target_h := 240
		var target_w := maxi(1, int(float(ov.get_width()) * float(target_h) / float(maxi(1, ov.get_height()))))
		ov.resize(target_w, target_h, Image.INTERPOLATE_LANCZOS)
		var ox := (out_w - target_w) / 2
		var oy := out_h - target_h - 10
		for y in range(target_h):
			var dy := oy + y
			if dy < 0 or dy >= out_h:
				continue
			for x in range(target_w):
				var dx := ox + x
				if dx < 0 or dx >= out_w:
					continue
				var oc := ov.get_pixel(x, y)
				if oc.a > 0.02:
					var bc := cropped.get_pixel(dx, dy)
					cropped.set_pixel(dx, dy, bc.lerp(oc, oc.a))
	return cropped
