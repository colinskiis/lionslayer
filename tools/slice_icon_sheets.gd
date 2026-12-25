extends SceneTree

# Run with: godot --headless --path . --script res://tools/slice_icon_sheets.gd
# Slices generated 4x4 / 3x3 painterly icon sprite sheets into clean 64x64 transparent PNGs
# under res://assets/art/icons/{relics,potions,statuses,intents,map,ui}/.

var SOURCE_DIR := OS.get_environment("LION_ART_SOURCE")
const OUT_BASE := "res://assets/art/icons/"

func _init() -> void:
	if OS.get_environment("LION_ART_SOURCE").is_empty() or not DirAccess.dir_exists_absolute(SOURCE_DIR):
		push_error("Set LION_ART_SOURCE to the original art directory before regenerating artwork.")
		quit(2)
		return
	call_deferred("_run")

func _run() -> void:
	for sub in ["relics", "potions", "statuses", "intents", "map", "ui"]:
		DirAccess.make_dir_recursive_absolute(OUT_BASE + sub + "/")

	var sheets := _find_sheets()
	print("Found icon sheets: ", sheets.keys())

	# Sheet 1 (4x4): Relics 1..16
	var s1_map := [
		["relics", "savage_fang"], ["relics", "jungle_charm"], ["relics", "acacia_bark"], ["relics", "cheetah_claw"],
		["relics", "amber_shard"], ["relics", "cracked_fang"], ["relics", "thorny_collar"], ["relics", "swift_anklet"],
		["relics", "hunters_compass"], ["relics", "crimson_vial"], ["relics", "venom_gland"], ["relics", "lion_tooth"],
		["relics", "iron_bracer"], ["relics", "ancestral_mask"], ["relics", "herbal_pouch"], ["relics", "war_drum"],
	]
	var s2_map := [
		["relics", "bone_talisman"], ["relics", "golden_mane"], ["relics", "bloodmoon_idol"], ["relics", "obsidian_crown"],
		["relics", "cursed_fang"], ["relics", "shackled_mane"], ["relics", "sunstone_amulet"], ["relics", "sacred_bark_idol"],
		["potions", "fire_potion"], ["potions", "block_potion"], ["potions", "strength_potion"], ["potions", "dexterity_potion"],
		["potions", "poison_potion"], ["potions", "bleed_potion"], ["potions", "energy_potion"], ["potions", "swift_potion"],
	]
	var s3_map := [
		["potions", "healing_brew"], ["potions", "fear_potion"], ["statuses", "vulnerable"], ["statuses", "weak"],
		["statuses", "frail"], ["statuses", "strength"], ["statuses", "dexterity"], null, # Retired status slot. Keep the sheet aligned.
		["statuses", "poison"], ["statuses", "thorns"], ["statuses", "metallicize"], ["statuses", "ritual"],
		["statuses", "artifact"], ["statuses", "regen"], ["statuses", "noxious"], ["statuses", "thousand_cuts"],
	]
	var s4_map := [
		["map", "combat"], ["map", "elite"], ["map", "rest"], ["map", "shop"],
		["map", "treasure"], ["map", "event"], ["map", "boss"], ["intents", "attack_light"],
		["intents", "attack_med"], ["intents", "attack_heavy"], ["intents", "defend"], ["intents", "buff"],
		["intents", "debuff"], ["ui", "heart"], ["ui", "gold"], ["ui", "energy"],
	]
	var s5_map := [
		["ui", "block"], ["ui", "deck"], ["ui", "map"],
		["ui", "compendium"], ["ui", "settings"], ["ui", "music"],
		["ui", "audio_on"], ["ui", "audio_off"], ["ui", "smith"],
	]
	_process_sheet(sheets.get("sheet_relics_1", ""), 4, 4, s1_map)
	_process_sheet(sheets.get("sheet_statuses", ""), 4, 4, s3_map)
	_process_sheet(sheets.get("sheet_map_intents", ""), 4, 4, s4_map)
	_process_sheet(sheets.get("sheet_ui_misc", ""), 3, 3, s5_map)
	# Process sheet 2 last so painterly fallbacks derive from freshly sliced sheets 1/3/4/5
	_process_sheet(sheets.get("sheet_relics_2_potions", ""), 4, 4, s2_map)
	# Also generate Climb, Soar, Aerie, Submerge, Pack, Storm Plume, Serrated Tooth & Lunar Fang icons
	for extra in [["statuses", "climb"], ["statuses", "soar"], ["statuses", "aerie"], ["statuses", "submerge"], ["statuses", "pack"], ["relics", "storm_plume"], ["relics", "serrated_tooth"], ["relics", "lunar_fang"]]:
		var ex_img := _make_fallback_icon(extra[0], extra[1])
		ex_img.save_png(OUT_BASE + extra[0] + "/" + extra[1] + ".png")

	print("=== Icon Slicing Complete! ===")
	quit(0)

func _find_sheets() -> Dictionary:
	var res: Dictionary = {}
	var dir := DirAccess.open(SOURCE_DIR)
	if dir == null:
		return res
	var prefixes := ["sheet_relics_1", "sheet_relics_2_potions", "sheet_statuses", "sheet_map_intents", "sheet_ui_misc"]
	dir.list_dir_begin()
	var fn := dir.get_next()
	while fn != "":
		if fn.ends_with(".jpg") or fn.ends_with(".png"):
			for p in prefixes:
				if fn.begins_with(p):
					res[p] = SOURCE_DIR.path_join(fn)
		fn = dir.get_next()
	dir.list_dir_end()
	return res

func _process_sheet(path: String, cols: int, rows: int, mapping: Array) -> void:
	var sheet_img: Image = null
	if path != "" and FileAccess.file_exists(path):
		sheet_img = Image.new()
		if sheet_img.load(path) == OK:
			sheet_img.convert(Image.FORMAT_RGBA8)
		else:
			sheet_img = null

	var sw: int = sheet_img.get_width() if sheet_img != null else 0
	var sh: int = sheet_img.get_height() if sheet_img != null else 0
	var cw: int = sw / cols if sheet_img != null else 64
	var ch: int = sh / rows if sheet_img != null else 64

	for i in range(mapping.size()):
		if mapping[i] == null: continue
		var cat: String = mapping[i][0]
		var id: String = mapping[i][1]
		var out_path := OUT_BASE + cat + "/" + id + ".png"
		var icon_img: Image
		if sheet_img != null:
			var cx: int = i % cols
			var cy: int = i / cols
			var cell: Image = sheet_img.get_region(Rect2i(cx * cw, cy * ch, cw, ch))
			icon_img = _cutout_and_fit(cell, 64)
		else:
			icon_img = _make_fallback_icon(cat, id)
		icon_img.save_png(out_path)

func _cutout_and_fit(src: Image, out_size: int) -> Image:
	var img: Image = src.duplicate() as Image
	img.convert(Image.FORMAT_RGBA8)
	var w: int = img.get_width()
	var h: int = img.get_height()

	# Border BFS flood-fill to strip pure white background
	var visited := PackedByteArray()
	visited.resize(w * h)
	var queue := PackedInt32Array()
	var head: int = 0

	var try_push := func(x: int, y: int) -> void:
		var idx: int = y * w + x
		if visited[idx] == 1:
			return
		var c: Color = img.get_pixel(x, y)
		var lum: float = c.r * 0.299 + c.g * 0.587 + c.b * 0.114
		var sat: float = maxf(c.r, maxf(c.g, c.b)) - minf(c.r, minf(c.g, c.b))
		if lum > 0.85 and sat < 0.15:
			visited[idx] = 1
			queue.append(idx)

	for x in range(w):
		try_push.call(x, 0)
		try_push.call(x, h - 1)
	for y in range(h):
		try_push.call(0, y)
		try_push.call(w - 1, y)

	while head < queue.size():
		var cur: int = queue[head]
		head += 1
		var cx: int = cur % w
		var cy: int = cur / w
		img.set_pixel(cx, cy, Color(0, 0, 0, 0))
		if cx > 0: try_push.call(cx - 1, cy)
		if cx < w - 1: try_push.call(cx + 1, cy)
		if cy > 0: try_push.call(cx, cy - 1)
		if cy < h - 1: try_push.call(cx, cy + 1)

	# Enclosed pure-white pockets (>= 16 px)
	var inner_vis := PackedByteArray()
	inner_vis.resize(w * h)
	for sy in range(1, h - 1):
		for sx in range(1, w - 1):
			var sidx: int = sy * w + sx
			if visited[sidx] == 1 or inner_vis[sidx] == 1:
				continue
			var sc: Color = img.get_pixel(sx, sy)
			var slum: float = sc.r * 0.299 + sc.g * 0.587 + sc.b * 0.114
			var ssat: float = maxf(sc.r, maxf(sc.g, sc.b)) - minf(sc.r, minf(sc.g, sc.b))
			if slum <= 0.90 or ssat >= 0.09:
				continue
			var comp := PackedInt32Array()
			var q2 := PackedInt32Array([sidx])
			var h2: int = 0
			inner_vis[sidx] = 1
			while h2 < q2.size():
				var cidx: int = q2[h2]
				h2 += 1
				comp.append(cidx)
				var ux: int = cidx % w
				var uy: int = cidx / w
				for off in [Vector2i(-1, 0), Vector2i(1, 0), Vector2i(0, -1), Vector2i(0, 1)]:
					var nx: int = ux + off.x
					var ny: int = uy + off.y
					if nx <= 0 or nx >= w - 1 or ny <= 0 or ny >= h - 1:
						continue
					var nidx: int = ny * w + nx
					if visited[nidx] == 1 or inner_vis[nidx] == 1:
						continue
					var nc: Color = img.get_pixel(nx, ny)
					var nlum: float = nc.r * 0.299 + nc.g * 0.587 + nc.b * 0.114
					var nsat: float = maxf(nc.r, maxf(nc.g, nc.b)) - minf(nc.r, minf(nc.g, nc.b))
					if nlum > 0.88 and nsat < 0.11:
						inner_vis[nidx] = 1
						q2.append(nidx)
			if comp.size() >= 16:
				for p_idx in comp:
					visited[p_idx] = 1
					img.set_pixel(p_idx % w, p_idx / w, Color(0, 0, 0, 0))

	# Trim to opaque bounding box & center-fit into out_size x out_size
	var min_x: int = w; var max_x: int = 0; var min_y: int = h; var max_y: int = 0
	for y in range(h):
		for x in range(w):
			if img.get_pixel(x, y).a > 0.15:
				if x < min_x: min_x = x
				if x > max_x: max_x = x
				if y < min_y: min_y = y
				if y > max_y: max_y = y

	var out := Image.create(out_size, out_size, false, Image.FORMAT_RGBA8)
	out.fill(Color(0, 0, 0, 0))
	if max_x <= min_x or max_y <= min_y:
		return out
	var cropped: Image = img.get_region(Rect2i(min_x, min_y, max_x - min_x + 1, max_y - min_y + 1))
	var pad: int = 3
	var avail: float = float(out_size - pad * 2)
	var sc: float = minf(avail / float(cropped.get_width()), avail / float(cropped.get_height()))
	var nw: int = maxi(1, int(round(float(cropped.get_width()) * sc)))
	var nh: int = maxi(1, int(round(float(cropped.get_height()) * sc)))
	cropped.resize(nw, nh, Image.INTERPOLATE_LANCZOS)
	var ox: int = (out_size - nw) / 2
	var oy: int = (out_size - nh) / 2
	out.blit_rect(cropped, Rect2i(0, 0, nw, nh), Vector2i(ox, oy))
	return out

func _make_fallback_icon(cat: String, id: String) -> Image:
	# Derives cohesive hand-inked painterly icons from our already-sliced AI-painted potion bottles & relics!
	var recipes := {
		"potions/fire_potion":      ["potions/healing_brew", Color(1.25, 0.65, 0.25)],
		"potions/block_potion":     ["potions/fear_potion",  Color(0.45, 0.85, 1.25)],
		"potions/strength_potion":  ["potions/healing_brew", Color(1.28, 0.38, 0.32)],
		"potions/dexterity_potion": ["potions/fear_potion",  Color(0.38, 1.18, 0.86)],
		"potions/poison_potion":    ["relics/venom_gland",   Color(0.88, 1.18, 0.72)],
		"potions/bleed_potion":     ["relics/crimson_vial",  Color(1.22, 0.32, 0.36)],
		"potions/energy_potion":    ["potions/healing_brew", Color(1.28, 1.04, 0.34)],
		"potions/swift_potion":     ["potions/fear_potion",  Color(0.62, 1.12, 1.28)],
		"relics/bone_talisman":     ["map/elite",            Color(1.12, 1.02, 0.86)],
		"relics/golden_mane":       ["map/boss",             Color(1.20, 0.96, 0.42)],
		"relics/bloodmoon_idol":    ["relics/amber_shard",   Color(1.28, 0.34, 0.42)],
		"relics/obsidian_crown":    ["map/boss",             Color(0.76, 0.48, 1.28)],
		"relics/cursed_fang":       ["relics/cracked_fang",  Color(1.25, 0.56, 0.34)],
		"relics/shackled_mane":     ["relics/iron_bracer",   Color(0.88, 0.84, 0.92)],
		"relics/sunstone_amulet":   ["ui/energy",            Color(1.18, 0.96, 0.42)],
		"relics/sacred_bark_idol":  ["relics/jungle_charm",  Color(0.82, 1.18, 0.68)],
		"statuses/climb":           ["statuses/dexterity",   Color(0.48, 1.24, 0.68)],
		"statuses/soar":            ["statuses/dexterity",   Color(0.55, 0.96, 1.32)],
		"statuses/aerie":           ["ui/energy",            Color(0.52, 0.96, 1.28)],
		"statuses/submerge":        ["statuses/metallicize", Color(0.32, 0.96, 1.26)],
		"statuses/pack":            ["statuses/strength",    Color(0.86, 0.68, 1.38)],
		"relics/storm_plume":       ["statuses/dexterity",   Color(0.46, 0.92, 1.35)],
		"relics/serrated_tooth":    ["relics/savage_fang",   Color(0.42, 0.94, 1.26)],
		"relics/lunar_fang":        ["relics/savage_fang",   Color(0.84, 0.72, 1.38)],
	}
	var key := cat + "/" + id
	if recipes.has(key):
		var src_path := OUT_BASE + str(recipes[key][0]) + ".png"
		var mult: Color = recipes[key][1]
		if FileAccess.file_exists(src_path):
			var img := Image.new()
			if img.load(src_path) == OK:
				img.convert(Image.FORMAT_RGBA8)
				for y in range(img.get_height()):
					for x in range(img.get_width()):
						var c := img.get_pixel(x, y)
						if c.a > 0.02:
							img.set_pixel(x, y, Color(
								clampf(c.r * mult.r, 0.0, 1.0),
								clampf(c.g * mult.g, 0.0, 1.0),
								clampf(c.b * mult.b, 0.0, 1.0),
								c.a
							))
				return img
	var fallback := Image.create(64, 64, false, Image.FORMAT_RGBA8)
	fallback.fill(Color(0, 0, 0, 0))
	return fallback
