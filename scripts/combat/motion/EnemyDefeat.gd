extends RefCounted

# A short, deterministic finish on the existing enemy mesh. No combat RNG,
# physics objects or damage timers. All coordinates are relative to the feet.
enum { STUMBLE, KNEEL, HEAVY, DIVE, DISSOLVE }
var style := STUMBLE
var accent := Color("ffc887")
var duration := 0.82
var colors := PackedColorArray()
var shadow: Control
var progress := 0.0
var drift := 0.0
var contact := 0.64

func _init(id: String, boss: bool, ground: Control) -> void:
	shadow = ground
	duration = 1.12 if boss else 0.82
	match id:
		"bone_kite":
			style = DIVE
			contact = 0.69
		"boss_lion_emperor", "royal_lion_guard", "boss_sun_mane":
			style = KNEEL
			contact = 0.56
		"marsh_maw", "crown_bull", "royal_rhino", "boss_ash_marshal", "tusk_runner", "cinder_quill":
			style = HEAVY
			contact = 0.59
		"boss_jade_queen", "snow_leopard_mystic", "frost_leopard_elder", "boss_obsidian_jaguar", "ember_sentinel", "shadow_panther_assassin", "black_panther":
			style = DISSOLVE
			accent = Color("c5a0ff")
			if id == "boss_jade_queen": accent = Color("78ffbe")
			if id.begins_with("snow") or id.begins_with("frost"): accent = Color("b6efff")
			if id == "ember_sentinel": accent = Color("ff8832")

func pose(rig: Control, p: float) -> void:
	progress = p
	var extent: Vector2 = rig._rest_verts[-1]
	var recoil := sin(PI * minf(p / 0.32, 1.0))
	var fall := smoothstep(0.21, contact, p)
	var settle := smoothstep(contact, 1.0, p)
	var bounce := sin(PI * minf(1.0, maxf(0.0, (p - contact) * 5.4)))
	var tilt := 0.0
	var lift := 0.0
	var fold := 0.0
	drift = 0.04 * recoil
	match style:
		STUMBLE:
			# Two backward steps, front paws give way first.
			drift = 0.10 * smoothstep(0.0, 0.23, p) + 0.06 * fall
			lift = 0.05 * recoil + 0.03 * bounce
			tilt = 0.16 * recoil - 0.27 * fall
			fold = 0.52 * fall + 0.06 * settle
		HEAVY:
			fall = pow(clampf((p - 0.19) / (contact - 0.19), 0, 1), 2)
			fold = 0.44 * fall - 0.07 * bounce
			tilt = 0.07 * recoil - 0.13 * fall
			drift += 0.03 * fall
		KNEEL:
			# The legs buckle, then the head bows over the planted knee.
			fold = 0.39 * fall - 0.04 * bounce
			tilt = 0.09 * recoil - 0.31 * smoothstep(0.42, 0.82, p)
		DIVE:
			lift = 0.12 * recoil + 0.05 * bounce
			tilt = 0.12 * recoil - 0.38 * fall + 0.09 * bounce
			drift += 0.08 * fall
			fold = 0.42 * smoothstep(0.47, contact, p)
		DISSOLVE:
			lift = 0.13 * p * p
			tilt = 0.07 * recoil
	var fade := smoothstep(0.67, 1.0, p)
	if shadow:
		shadow.modulate.a = 1.0 - (smoothstep(0.17, 0.8, p) if style == DISSOLVE else fade)
		shadow.position.x = drift * extent.x
	colors.resize(rig._rest_verts.size())
	for i in colors.size():
		var uv: Vector2 = rig._uvs[i]
		var height := 1.0 - uv.y
		var joint := smoothstep(0.0, 0.46, height)
		var pos: Vector2 = rig._rest_verts[i] - Vector2(extent.x * 0.5, extent.y)
		# Weight leg compression toward the ground and rotate above the hips.
		pos.y += extent.y * fold * (0.52 * joint + 0.48 * height)
		pos.x += extent.x * drift
		pos = pos.rotated(tilt * joint)
		pos.y -= extent.y * lift
		var ink := Color("ff9971").lerp(Color.WHITE, smoothstep(0.0, 0.15, p))
		if style == DISSOLVE:
			# An irregular luminous edge travels from the feet to the crown.
			var edge := p * 1.65 - 0.31 - height + 0.09 * sin(uv.x * 17.0 + height * 5.0)
			pos.y -= maxf(edge, 0.0) * extent.y * 0.14
			ink = ink.lerp(accent * 1.6, smoothstep(-0.18, 0.03, edge))
			ink.a = 1.0 - smoothstep(0.0, 0.22, edge)
		else:
			if style == DIVE:
				pos.y += extent.y * absf(uv.x - 0.5) * sin(p * TAU * 2) * 0.26 * (1.0 - fall)
				# Keep the beak above ground as the far wing folds down.
				pos.y -= extent.y * 0.17 * fall * (1.0 - uv.x)
				pos.y += extent.y * 0.20 * fall * height * uv.x
			elif style == KNEEL:
				pos.x += extent.x * sin(PI * joint) * 0.07 * fall
			pos.y = minf(0.0, pos.y)
			ink = ink.lerp(Color("633541"), settle)
			ink.a = 1.0 - fade
		colors[i] = ink
		rig._deformed_verts[i] = pos + Vector2(extent.x * 0.5, extent.y) + rig._draw_offset

func draw_trail(rig: Control) -> void:
	var extent: Vector2 = rig._rest_verts[-1]
	var origin: Vector2 = rig._draw_offset + Vector2(extent.x * (0.5 + drift), extent.y)
	var magic := style == DISSOLVE
	for i in (32 if magic else 14):
		var side := sin(i * 17.39)
		var rank := fmod(float(i) * 0.618, 1.0)
		var start := 0.17 + rank * 0.55 if magic else contact + 0.035 * rank
		var t := (progress - start) / (1.0 - start)
		if t <= 0.0 or t >= 1.0: continue
		var at := origin + Vector2(side * extent.x * (0.24 + 0.24 * t), 0)
		var color := accent
		color.a = sin(PI * t) * (0.94 if magic else 0.52)
		if magic:
			at.y -= extent.y * (0.75 * rank + 0.32 * t)
			at.x += 6 * sin(t * TAU + i)
			rig.draw_line(at, at + Vector2(-side * 3, 6), color, 2, true)
			rig.draw_circle(at, 2.0, color)
		else:
			at.y -= extent.y * (0.045 + rank * 0.12) * 4 * t * (1 - t)
			rig.draw_circle(at, (2 + 5 * rank) * (1 - t) * (1.6 if style == HEAVY else 1.0), color)
