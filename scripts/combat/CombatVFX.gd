class_name CombatVFX
extends Control

# Procedural painterly 2D impact VFX bursts (claw slashes, dagger arcs, venom clouds, roar shockwaves).

var _kind: String = "claw"
var _color: Color = Color(1.0, 0.55, 0.18)
var _progress: float = 0.0
var _duration: float = 0.36
var _march_size := 0

static func march(parent: Control, center: Vector2, count: int, defending: bool) -> void:
	var fx := CombatVFX.new()
	fx._kind = "guard" if defending else "march"
	fx._march_size = mini(count, 12)
	fx._duration = .72
	fx.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fx.z_index = 75
	fx.position = center - parent.global_position - Vector2(110, 55)
	parent.add_child(fx)

func _draw_march(p: float) -> void:
	var home := _kind == "guard"
	var direction := -1 if home else 1
	for i in _march_size:
		var t := (p - minf(.045, .18 / maxi(1, _march_size - 1)) * i) / .82
		if t <= 0 or t >= 1:
			continue
		var stride := sin(t * TAU * 7)
		var pos := Vector2(110 + direction * (t - .5) * 190, (140 if home else 110) + sin(t * TAU) * 7 + stride * 1.5 + (i % 2) * 13)
		draw_set_transform(pos, 0, Vector2(direction, 1))
		var ink := Color("101521" if home else "ff3024")
		ink.a = minf(1, minf(t, 1 - t) * 8)
		draw_circle(Vector2.ZERO, 11, Color(.7, .9, 1, ink.a * .85) if home else Color(.24, .03, .01, ink.a * .8))
		for side in [-1, 1]:
			for leg in [-1, 0, 1]:
				var step: float = stride * side * (-1 if leg == 0 else 1)
				draw_line(Vector2.ZERO, Vector2(leg * 5 + step * 2, side * 7), ink, 1.4, true)
			draw_line(Vector2(5, 0), Vector2(10, side * 4), ink, 1.2, true)
		draw_circle(Vector2(-5, 0), 3.6, ink)
		draw_circle(Vector2.ZERO, 2.3, ink)
		draw_circle(Vector2(5, 0), 2.8, ink)

static func spawn_on(parent: Control, global_center: Vector2, kind: String, col: Color = Color(1.0, 0.55, 0.18)) -> void:
	var fx := CombatVFX.new()
	fx._kind = kind
	fx._color = col
	fx._duration = 0.44 if kind in ["roar", "poison"] else 0.34
	fx.custom_minimum_size = Vector2(220, 220)
	fx.size = Vector2(220, 220)
	fx.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fx.z_index = 75
	fx.position = global_center - parent.global_position - Vector2(110, 110)
	parent.add_child(fx)

func _process(delta: float) -> void:
	_progress += delta / _duration
	if _progress >= 1.0:
		queue_free()
		return
	queue_redraw()

func _draw() -> void:
	var p := clampf(_progress, 0.0, 1.0)
	var alpha := (1.0 - p) * minf(1.0, p * 5.0)
	var c := Vector2(110, 110)
	var col := Color(_color.r, _color.g, _color.b, alpha)
	var hot := Color(1.0, 0.96, 0.85, alpha)

	match _kind:
		"absorb", "shatter":
			_draw_shield(p, c)
		"rake", "parry", "bite", "slice", "slam":
			_draw_contact(p, c)
		"march", "guard":
			_draw_march(p)
		"claw":
			# 3 fiery diagonal claw rakes
			for i in range(-1, 2):
				var off := Vector2(i * 18.0, i * -14.0)
				var len_f := lerpf(20.0, 74.0, minf(1.0, p * 2.2))
				var p1 := c + off + Vector2(-len_f, -len_f * 0.75)
				var p2 := c + off + Vector2(len_f, len_f * 0.75)
				draw_line(p1, p2, col, lerpf(11.0, 3.0, p), true)
				draw_line(p1, p2, hot, lerpf(4.5, 1.0, p), true)
		"dagger":
			# Swift criss-cross emerald slashes
			var len_f := lerpf(18.0, 68.0, minf(1.0, p * 2.5))
			draw_line(c + Vector2(-len_f, -len_f * 0.5), c + Vector2(len_f, len_f * 0.5), col, lerpf(8.0, 2.0, p), true)
			draw_line(c + Vector2(len_f, -len_f * 0.5), c + Vector2(-len_f, len_f * 0.5), hot, lerpf(6.0, 1.5, p), true)
		"poison":
			# Rising toxic bubbles & mist ring
			var rad := lerpf(16.0, 78.0, p)
			draw_arc(c, rad, 0.0, TAU, 28, col, 4.0 * (1.0 - p), true)
			for i in range(6):
				var ang := float(i) * TAU / 6.0 + p * 1.4
				var bpos := c + Vector2(cos(ang) * rad * 0.7, sin(ang) * rad * 0.5 - p * 32.0)
				draw_circle(bpos, lerpf(10.0, 3.0, p), col)
		"roar":
			# Expanding golden/crimson shockwave rings
			var r1 := lerpf(18.0, 96.0, p)
			var r2 := lerpf(8.0, 68.0, p)
			draw_arc(c, r1, 0.0, TAU, 36, col, lerpf(9.0, 1.5, p), true)
			draw_arc(c, r2, 0.0, TAU, 32, hot, lerpf(5.0, 1.0, p), true)

static func shield_hit(parent: Control, center: Vector2, broken: bool) -> void:
	var fx := CombatVFX.new()
	fx._kind = "shatter" if broken else "absorb"
	fx._duration = 0.44 if broken else 0.29
	fx.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fx.z_index = 39
	fx.position = parent.get_global_transform().affine_inverse() * center - Vector2(110,110)
	parent.add_child(fx)

func _draw_shield(p: float, center: Vector2) -> void:
	var fade := 1.0 - p * p
	var split := maxf(0.0, (p - 0.13) / 0.87) if _kind == "shatter" else 0.0
	var rim := Color(Color("ccf6ff"), fade)
	var blue := Color(Color("54caff"), fade)
	draw_arc(center, 28 + 42 * sqrt(p), 0, TAU, 48, blue, 4 * fade, true)
	for side in [-1, 1]:
		var pos := center + Vector2(side * 39 * sqrt(split), 31 * split * split)
		draw_set_transform(pos, side * split * 0.6, Vector2.ONE * (0.84 + 0.24 * sqrt(p)))
		var half := PackedVector2Array([
			Vector2(0,-39), Vector2(side * 34,-26), Vector2(side * 31,5),
			Vector2(side * 22,24), Vector2(0,42), Vector2(5,9),
			Vector2(-6,-3), Vector2(3,-16)])
		draw_colored_polygon(half, Color(Color("236ad2" if side < 0 else "2fb9ed"), 0.72 * fade))
		half.append(half[0])
		draw_polyline(half if split > 0 else half.slice(0, 5), rim, 3 * fade, true)
	draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)
	for i in 7:
		var ray := Vector2.RIGHT.rotated(i * TAU / 7.0 + 0.23)
		var shard := center + ray * (25 + sqrt(p) * (42 + i % 3 * 10))
		draw_line(shard, shard + ray * 15 * fade, rim, 4 * fade, true)

static func hero_hit(parent: Control, center: Vector2, reverse: bool, heavy: bool, blocked: bool, bite: bool, effect := "rake", accent := Color("ffb53e")) -> void:
	var fx := CombatVFX.new()
	fx._kind = "parry" if blocked else ("bite" if bite else effect)
	fx._duration = 0.26 if heavy else 0.18
	fx._color = Color("85dcff") if blocked else (Color("ff7026") if heavy and effect == "rake" else accent)
	fx.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fx.z_index = 40
	fx.position = center - parent.global_position - Vector2(110,110)
	fx.pivot_offset = Vector2(110,110)
	fx.scale = Vector2(1.2 if heavy else 1.0, -1.0 if reverse else 1.0)
	parent.add_child(fx)

func _draw_contact(p: float, center: Vector2) -> void:
	var fade := 1.0 - p * p
	var rim := Color(_color, fade)
	var core := Color(Color("fff9dc"), fade)
	if _kind == "parry":
		draw_arc(center, 22 + 45 * p, -1.32, 1.32, 32, rim, 6 * fade, true)
	elif _kind == "slam":
		draw_arc(center, 12 + 61 * sqrt(p), 0, TAU, 36, rim, 9 * fade, true)
		draw_arc(center, 8 + 44 * sqrt(p), 0, TAU, 36, core, 4 * fade, true)
	else:
		var count := 0 if _kind == "slice" else 1
		for j in range(-count, count+1):
			var curve := PackedVector2Array()
			for i in 13:
				var u := lerpf(maxf(0.0, p * 1.45 - 0.53), minf(1.0, p * 3.2 + 0.18), i / 12.0)
				var pt := Vector2(-69 + 132 * u, -61 + 118 * u - 22 * sin(PI * u))
				if _kind == "bite":
					pt = Vector2(-22 + 45 * u, -47 + 54 * u)
				curve.append(center + pt + Vector2(j * 12, -j * 9))
			for i in 12:
				var width := (1 + 7 * sin(PI * (i + 0.5) / 12.0)) * fade
				draw_line(curve[i], curve[i + 1], rim, width, true)
				draw_line(curve[i], curve[i + 1], core, width * 0.43, true)
				if _kind == "bite":
					draw_line(curve[i].reflect(Vector2.RIGHT) + Vector2(0,220), curve[i + 1].reflect(Vector2.RIGHT) + Vector2(0,220), core, width * 0.6, true)
	for i in 10:
		var ray := Vector2.RIGHT.rotated(i * TAU / 10.0 + 0.13)
		var pos := center + ray * (10.0 + sqrt(p) * (47 + i % 3 * 18))
		draw_line(pos, pos + ray * 17 * fade, rim, 3.0 * fade, true)
