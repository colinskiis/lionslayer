extends SceneTree

# Run with: godot --headless --path . --script res://tools/process_art.gd
# Processes generated painterly JPGs into transparent PNGs and synthesizes cohesive painterly variants
# for any remaining enemy/boss/background/card slots.

var SOURCE_DIR := OS.get_environment("LION_ART_SOURCE")
const OUT_BG := "res://assets/art/backgrounds/"
const OUT_HERO := "res://assets/art/heroes/"
const OUT_ENEMY := "res://assets/art/enemies/"
const OUT_CARD := "res://assets/art/cards/"

func _init() -> void:
	if OS.get_environment("LION_ART_SOURCE").is_empty() or not DirAccess.dir_exists_absolute(SOURCE_DIR):
		push_error("Set LION_ART_SOURCE to the original art directory before regenerating artwork.")
		quit(2)
		return
	DirAccess.make_dir_recursive_absolute(OUT_BG)
	DirAccess.make_dir_recursive_absolute(OUT_HERO)
	DirAccess.make_dir_recursive_absolute(OUT_ENEMY)
	DirAccess.make_dir_recursive_absolute(OUT_CARD)

	print("=== Processing Generated Backgrounds ===")
	var bg_title := _load_jpg("title_bg_1796604458834.jpg")
	var bg_act1 := _load_jpg("act1_savanna_1796604468036.jpg")
	var bg_act3 := _load_jpg("act3_citadel_1796604484987.jpg")
	var bg_camp := _load_jpg("campfire_bg_1796604491889.jpg")

	_save_resized(bg_title, OUT_BG + "title_bg.png", 1280, 720)
	# Chimpanzee Title Screen background: lush emerald-indigo moonlit jungle canopy mood
	var bg_title_chimp := _grade_image(bg_title, Color(0.42, 1.05, 0.78), Color(-0.04, 0.04, 0.06), 1.15, true)
	_save_resized(bg_title_chimp, OUT_BG + "title_bg_chimp.png", 1280, 720)
	# Eagle Title Screen background: dramatic high-altitude cerulean-gold storm sky
	var bg_title_eagle := _grade_image(bg_title, Color(0.56, 0.88, 1.24), Color(-0.02, 0.03, 0.12), 1.16, false)
	_save_resized(bg_title_eagle, OUT_BG + "title_bg_eagle.png", 1280, 720)
	# Shark Title Screen background: deep abyssal teal-navy ocean storm
	var bg_title_shark := _grade_image(bg_title, Color(0.42, 0.92, 1.24), Color(0.00, 0.06, 0.14), 1.15, true)
	_save_resized(bg_title_shark, OUT_BG + "title_bg_shark.png", 1280, 720)
	# Wolf Title Screen background: silver-indigo moonlit savanna night
	var bg_title_wolf := _grade_image(bg_title, Color(0.72, 0.66, 1.26), Color(0.04, 0.02, 0.16), 1.16, false)
	_save_resized(bg_title_wolf, OUT_BG + "title_bg_wolf.png", 1280, 720)
	_save_resized(bg_act1, OUT_BG + "act1_savanna.png", 1280, 720)
	_save_resized(bg_act3, OUT_BG + "act3_citadel.png", 1280, 720)
	_save_resized(bg_camp, OUT_BG + "campfire_bg.png", 1280, 720)

	# Act 2 Twilight Canyon: painterly crimson-violet dusk grade + flip of savanna
	var bg_act2 := _grade_image(bg_act1, Color(0.88, 0.56, 0.72), Color(0.10, 0.02, 0.14), 1.15, true)
	_save_resized(bg_act2, OUT_BG + "act2_canyon.png", 1280, 720)

	print("=== Processing Hero Sprites (Alpha Cutout) ===")
	var hero_tiger := _cutout_white_bg(_load_jpg("hero_tiger_1796604455702.jpg"), 512)
	var hero_chimp := _cutout_white_bg(_load_jpg("hero_chimp_1796604464677.jpg"), 512)
	hero_tiger.save_png(OUT_HERO + "hero_tiger.png")
	hero_chimp.save_png(OUT_HERO + "hero_chimp.png")

	# Optional Floor 1 NPC & Eagle Hero cutouts
	var dir_b := DirAccess.open(SOURCE_DIR)
	if dir_b:
		dir_b.list_dir_begin()
		var fn := dir_b.get_next()
		while fn != "":
			if fn.begins_with("npc_ancient_tusker") and fn.ends_with(".jpg"):
				var npc_img := _cutout_white_bg(_load_jpg(fn), 560)
				npc_img.save_png(OUT_HERO + "npc_ancient_tusker.png")
				print("Processed npc_ancient_tusker.png!")
			elif fn.begins_with("npc_canyon_oracle") and fn.ends_with(".jpg"):
				var npc2_img := _cutout_white_bg(_load_jpg(fn), 560)
				npc2_img.save_png(OUT_HERO + "npc_canyon_oracle.png")
				print("Processed npc_canyon_oracle.png!")
			elif fn.begins_with("npc_citadel_rhino") and fn.ends_with(".jpg"):
				var npc3_img := _cutout_white_bg(_load_jpg(fn), 560)
				npc3_img.save_png(OUT_HERO + "npc_citadel_rhino.png")
				print("Processed npc_citadel_rhino.png!")
			elif fn.begins_with("hero_eagle") and fn.ends_with(".jpg"):
				var eagle_img := _cutout_white_bg(_load_jpg(fn), 512)
				eagle_img.save_png(OUT_HERO + "hero_eagle.png")
				print("Processed hero_eagle.png!")
			elif fn.begins_with("hero_shark") and fn.ends_with(".jpg"):
				var shark_img := _cutout_white_bg(_load_jpg(fn), 512)
				shark_img.save_png(OUT_HERO + "hero_shark.png")
				print("Processed hero_shark.png!")
			elif fn.begins_with("hero_wolf") and fn.ends_with(".jpg"):
				var wolf_img := _cutout_white_bg(_load_jpg(fn), 512)
				wolf_img.save_png(OUT_HERO + "hero_wolf.png")
				print("Processed hero_wolf.png!")
			fn = dir_b.get_next()
		dir_b.list_dir_end()

	print("=== Processing Enemy & Boss Sprites (Alpha Cutout + Cohesive Painterly Variants) ===")
	var e_lioness := _cutout_white_bg(_load_jpg("enemy_lioness_1796604459604.jpg"), 512)
	var e_caracal := _cutout_white_bg(_load_jpg("enemy_caracal_1796604480226.jpg"), 512)
	var e_jaguar := _cutout_white_bg(_load_jpg("enemy_jaguar_1796604462601.jpg"), 512)
	var e_snow := _cutout_white_bg(_load_jpg("enemy_snow_leopard_1796604481520.jpg"), 512)

	e_lioness.save_png(OUT_ENEMY + "enemy_lioness.png")
	e_caracal.save_png(OUT_ENEMY + "enemy_caracal.png")
	e_jaguar.save_png(OUT_ENEMY + "enemy_jaguar.png")
	e_snow.save_png(OUT_ENEMY + "enemy_snow_leopard.png")

	# Cheetah: sleek golden-ochre swift grade of caracal/lioness
	var e_cheetah := _tint_sprite(e_caracal, Color(1.08, 0.96, 0.68), Color(0.05, 0.02, -0.02), 1.08)
	e_cheetah.save_png(OUT_ENEMY + "enemy_cheetah.png")

	# Spotted Leopard: rich amber-gold predator grade of snow leopard
	var e_leopard := _tint_sprite(e_snow, Color(1.18, 0.88, 0.44), Color(0.06, 0.01, -0.06), 1.15)
	e_leopard.save_png(OUT_ENEMY + "enemy_leopard.png")

	# Black Panther: deep obsidian-indigo shadow assassin with bright violet rim
	var e_panther := _tint_sprite(e_lioness, Color(0.48, 0.40, 0.68), Color(0.02, 0.00, 0.08), 1.18)
	_add_aura_glow(e_panther, Color(0.74, 0.34, 1.00, 0.72), 12)
	e_panther.save_png(OUT_ENEMY + "enemy_panther.png")

	# Royal Lion Guard: crimson & tarnished-bronze armored guard
	var e_guard := _tint_sprite(e_jaguar, Color(1.15, 0.78, 0.52), Color(0.08, -0.02, -0.04), 1.12)
	_add_aura_glow(e_guard, Color(0.88, 0.22, 0.18, 0.45), 8)
	e_guard.save_png(OUT_ENEMY + "enemy_lion_guard.png")

	# Act 1 Boss: Sun-Mane Warden (blazing solar-gold lion with radiant fire mane aura)
	var b_sun := _tint_sprite(e_lioness, Color(1.22, 0.92, 0.42), Color(0.10, 0.04, -0.04), 1.18)
	_add_aura_glow(b_sun, Color(1.0, 0.62, 0.12, 0.72), 18)
	b_sun.save_png(OUT_ENEMY + "boss_sun_mane.png")

	# Act 3 Final Boss: The Lion Emperor (colossal crimson-and-gold dark sovereign with obsidian aura & crown)
	var b_emp := _tint_sprite(e_jaguar, Color(1.18, 0.54, 0.42), Color(0.08, -0.04, -0.02), 1.24)
	_add_aura_glow(b_emp, Color(0.95, 0.16, 0.18, 0.78), 22)
	_paint_crown(b_emp)
	b_emp.save_png(OUT_ENEMY + "boss_lion_emperor.png")

	print("=== Processing Card Artworks ===")
	var c_claw := _load_jpg("card_claw_strike_1796604458129.jpg")
	var c_def := _load_jpg("card_defend_1796604473053.jpg")
	var c_roar := _load_jpg("card_roar_1796604489194.jpg")

	_save_resized(c_claw, OUT_CARD + "card_claw_strike.png", 360, 260)
	_save_resized(c_def, OUT_CARD + "card_defend.png", 360, 260)
	_save_resized(c_roar, OUT_CARD + "card_roar.png", 360, 260)

	# Cohesive painterly card variants derived from our dark-fantasy brushwork
	_save_resized(_grade_image(c_claw, Color(1.20, 0.35, 0.35), Color(0.08, -0.04, -0.04), 1.25, true), OUT_CARD + "card_bleed.png", 360, 260)
	_save_resized(_grade_image(bg_title, Color(1.15, 0.72, 0.42), Color(0.04, 0.0, 0.0), 1.18, false), OUT_CARD + "card_pounce.png", 360, 260)
	_save_resized(_grade_image(c_roar, Color(1.28, 0.45, 0.25), Color(0.10, -0.02, -0.05), 1.22, true), OUT_CARD + "card_berserk.png", 360, 260)
	_save_resized(_grade_image(c_claw, Color(0.45, 1.18, 0.72), Color(-0.04, 0.06, 0.02), 1.18, true), OUT_CARD + "card_dagger_flurry.png", 360, 260)
	_save_resized(_grade_image(c_roar, Color(0.38, 1.22, 0.42), Color(-0.06, 0.08, -0.04), 1.22, false), OUT_CARD + "card_venom.png", 360, 260)
	_save_resized(_grade_image(c_def, Color(0.48, 0.92, 1.18), Color(-0.02, 0.04, 0.08), 1.15, true), OUT_CARD + "card_dodge.png", 360, 260)
	_save_resized(_grade_image(c_def, Color(0.45, 1.05, 0.52), Color(-0.02, 0.06, -0.04), 1.20, false), OUT_CARD + "card_thorns.png", 360, 260)
	_save_resized(_grade_image(bg_camp, Color(0.85, 0.95, 1.15), Color(0.02, 0.04, 0.08), 1.18, false), OUT_CARD + "card_scheme.png", 360, 260)
	_save_resized(_grade_image(bg_act3, Color(1.22, 0.92, 0.45), Color(0.08, 0.04, -0.02), 1.22, false), OUT_CARD + "card_power.png", 360, 260)

	print("=== Art Processing Complete! ===")
	quit(0)

func _load_jpg(filename: String) -> Image:
	var img := Image.new()
	var err := img.load(SOURCE_DIR.path_join(filename))
	if err != OK:
		push_error("Failed to load " + filename + " err=" + str(err))
		img = Image.create(512, 512, false, Image.FORMAT_RGBA8)
		img.fill(Color(0.2, 0.15, 0.12))
	img.convert(Image.FORMAT_RGBA8)
	return img

func _save_resized(img: Image, out_path: String, w: int, h: int) -> void:
	var copy: Image = img.duplicate() as Image
	copy.resize(w, h, Image.INTERPOLATE_LANCZOS)
	copy.save_png(out_path)

func _cutout_white_bg(src: Image, target_max: int) -> Image:
	var img: Image = src.duplicate() as Image
	img.convert(Image.FORMAT_RGBA8)
	var w: int = img.get_width()
	var h: int = img.get_height()
	if w > target_max or h > target_max:
		var scale: float = float(target_max) / float(maxi(w, h))
		img.resize(int(w * scale), int(h * scale), Image.INTERPOLATE_LANCZOS)
		w = img.get_width()
		h = img.get_height()

	# BFS flood-fill from image borders to remove contiguous white/near-white background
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
		if lum > 0.86 and sat < 0.14:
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

	# Also clear enclosed pure-white background pockets trapped between legs/arms/cloaks
	# (Connected components of pure neutral white >= 28 pixels, preserving small bright eye/tooth glints)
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
			if comp.size() >= 28:
				for p_idx in comp:
					visited[p_idx] = 1
					img.set_pixel(p_idx % w, p_idx / w, Color(0, 0, 0, 0))

	# Soft anti-aliased fringe cleanup on pixels bordering transparent background
	for y in range(1, h - 1):
		for x in range(1, w - 1):
			if visited[y * w + x] == 1:
				continue
			var touches_bg: bool = (
				visited[y * w + (x - 1)] == 1 or visited[y * w + (x + 1)] == 1 or
				visited[(y - 1) * w + x] == 1 or visited[(y + 1) * w + x] == 1
			)
			if touches_bg:
				var c: Color = img.get_pixel(x, y)
				var lum: float = c.r * 0.299 + c.g * 0.587 + c.b * 0.114
				var sat: float = maxf(c.r, maxf(c.g, c.b)) - minf(c.r, minf(c.g, c.b))
				if lum > 0.72 and sat < 0.18:
					var alpha: float = clampf((0.88 - lum) / 0.20, 0.0, 1.0)
					img.set_pixel(x, y, Color(c.r * 0.75, c.g * 0.75, c.b * 0.75, alpha))

	# Trim transparent margins with 16px padding
	var min_x: int = w
	var max_x: int = 0
	var min_y: int = h
	var max_y: int = 0
	for y in range(h):
		for x in range(w):
			if img.get_pixel(x, y).a > 0.1:
				if x < min_x: min_x = x
				if x > max_x: max_x = x
				if y < min_y: min_y = y
				if y > max_y: max_y = y
	if max_x > min_x and max_y > min_y:
		var pad: int = 16
		var rx: int = maxi(0, min_x - pad)
		var ry: int = maxi(0, min_y - pad)
		var rw: int = mini(w - rx, (max_x - min_x + 1) + pad * 2)
		var rh: int = mini(h - ry, (max_y - min_y + 1) + pad * 2)
		var cropped: Image = img.get_region(Rect2i(rx, ry, rw, rh))
		return cropped
	return img

func _grade_image(src: Image, mult: Color, add: Color, contrast: float, flip_x: bool) -> Image:
	var img: Image = src.duplicate() as Image
	img.convert(Image.FORMAT_RGBA8)
	if flip_x:
		img.flip_x()
	var w: int = img.get_width()
	var h: int = img.get_height()
	for y in range(h):
		for x in range(w):
			var c: Color = img.get_pixel(x, y)
			var r: float = clampf(((c.r - 0.5) * contrast + 0.5) * mult.r + add.r, 0.0, 1.0)
			var g: float = clampf(((c.g - 0.5) * contrast + 0.5) * mult.g + add.g, 0.0, 1.0)
			var b: float = clampf(((c.b - 0.5) * contrast + 0.5) * mult.b + add.b, 0.0, 1.0)
			img.set_pixel(x, y, Color(r, g, b, c.a))
	return img

func _tint_sprite(src: Image, mult: Color, add: Color, contrast: float) -> Image:
	var img: Image = src.duplicate() as Image
	img.convert(Image.FORMAT_RGBA8)
	var w: int = img.get_width()
	var h: int = img.get_height()
	for y in range(h):
		for x in range(w):
			var c: Color = img.get_pixel(x, y)
			if c.a < 0.02:
				continue
			var r: float = clampf(((c.r - 0.5) * contrast + 0.5) * mult.r + add.r, 0.0, 1.0)
			var g: float = clampf(((c.g - 0.5) * contrast + 0.5) * mult.g + add.g, 0.0, 1.0)
			var b: float = clampf(((c.b - 0.5) * contrast + 0.5) * mult.b + add.b, 0.0, 1.0)
			img.set_pixel(x, y, Color(r, g, b, c.a))
	return img

func _add_aura_glow(img: Image, glow_color: Color, radius: int) -> void:
	var w: int = img.get_width()
	var h: int = img.get_height()
	var orig: Image = img.duplicate() as Image
	var step: int = maxi(2, radius / 4)
	for y in range(h):
		for x in range(w):
			var c: Color = orig.get_pixel(x, y)
			if c.a > 0.65:
				continue
			var best: float = 0.0
			for dy in range(-radius, radius + 1, step):
				var ny: int = y + dy
				if ny < 0 or ny >= h: continue
				for dx in range(-radius, radius + 1, step):
					var nx: int = x + dx
					if nx < 0 or nx >= w: continue
					var dist: float = sqrt(float(dx * dx + dy * dy))
					if dist > radius: continue
					var na: float = orig.get_pixel(nx, ny).a
					if na > 0.5:
						var strength: float = (1.0 - dist / float(radius)) * na
						if strength > best:
							best = strength
			if best > 0.01:
				var ga: float = best * glow_color.a
				var out_a: float = clampf(c.a + ga * (1.0 - c.a), 0.0, 1.0)
				if out_a > 0.01:
					var out_r: float = (c.r * c.a + glow_color.r * ga * (1.0 - c.a)) / out_a
					var out_g: float = (c.g * c.a + glow_color.g * ga * (1.0 - c.a)) / out_a
					var out_b: float = (c.b * c.a + glow_color.b * ga * (1.0 - c.a)) / out_a
					img.set_pixel(x, y, Color(out_r, out_g, out_b, out_a))

func _paint_crown(img: Image) -> void:
	# Paints an ornate jagged golden-crimson crown above the Lion Emperor's head
	var w: int = img.get_width()
	var h: int = img.get_height()
	var top_y: int = h
	var top_x_sum: int = 0
	var top_count: int = 0
	for y in range(h):
		for x in range(w):
			if img.get_pixel(x, y).a > 0.7:
				if y < top_y:
					top_y = y
				if y <= top_y + 12:
					top_x_sum += x
					top_count += 1
		if top_count > 40:
			break
	if top_count == 0:
		return
	var cx: int = int(top_x_sum / top_count)
	var base_y: int = maxi(26, top_y + 6)
	var cw: int = 44
	var ch: int = 28
	for dy in range(-ch, 6):
		for dx in range(-cw, cw + 1):
			var px: int = cx + dx
			var py: int = base_y + dy
			if px < 0 or px >= w or py < 0 or py >= h:
				continue
			var nx: float = absf(float(dx)) / float(cw)
			var spike_h: float = 10.0
			if nx < 0.25:
				spike_h = lerpf(28.0, 12.0, nx / 0.25)
			elif nx < 0.65:
				spike_h = lerpf(12.0, 23.0, (nx - 0.25) / 0.40)
			else:
				spike_h = lerpf(23.0, 8.0, (nx - 0.65) / 0.35)
			if float(-dy) <= spike_h:
				var is_border: bool = (absf(float(-dy) - spike_h) < 2.5 or abs(dx) >= cw - 2 or dy >= 4)
				var col: Color = Color(0.16, 0.08, 0.05, 1.0) if is_border else Color(0.98, 0.78, 0.20, 1.0)
				if not is_border and abs(dx) < 5 and dy > -10 and dy < 0:
					col = Color(0.92, 0.14, 0.20, 1.0)
				img.set_pixel(px, py, col)
