extends "res://scripts/combat/motion/HeroMotion.gd"

func _build() -> void:
	accent = Color("ffd16b")
	_cut("tail", [0,301, 76,207, 193,201, 270,209, 254,258, 186,364, 0,397])
	_cut("legs", [158,400, 211,334, 255,250, 234,252, 299,164, 379,158, 439,222, 478,272, 443,327, 515,400, 389,400, 383,337, 416,286, 383,263, 327,357, 314,262, 243,347, 265,400])
	_cut("chest", [259,102, 289,39, 392,49, 419,99, 380,176, 318,191, 279,146])
	_cut("head", [291,43, 356,0, 446,0, 531,110, 494,118, 407,68, 359,108])
	_cut("far", [381,113, 411,77, 444,127, 491,150, 488,186, 424,192])
	_cut("talons", [472,188, 473,151, 552,145, 552,233, 485,209])
	_cut("arm", [168,161, 212,106, 197,92, 276,29, 303,37, 327,111, 253,141, 248,201, 198,196])
	_cut("claws", [204,183, 218,149, 287,153, 304,175, 298,196, 272,222, 220,201])

func _configure() -> void:
	leap = move_id == "tunnel_rush"
	reverse = move_id in ["mound_rake","twin_talons"]
	contact = 0.24

func _pose() -> void:
	var wave := sin(2.1 * cycle)
	var snap := strike if move_id == "tongue_snap" else 0.0
	var base := _root(stride - 49 * snap, (12 if leap else 5) * flight + 5 * sin(PI * back))
	var hips := _offset_by(6 * wave + 19 * strike, 4 * breath + 22 * gather + 19 * guard + 47 * fall)
	var body := base * hips * _pivot(Vector2(339, 181), 0.045 * wave + 0.29 * strike - 0.19 * gather - 0.14 * power - 0.19 * flinch + 0.51 * fall)
	var hook := body * _pivot(Vector2(276, 90), -2.03 * strike + 1.65 * snap + 0.24 * gather + 0.32 * cut - 1.24 * guard + 0.06 * breath)
	var lead := body * _pivot(Vector2(409, 121), -0.88 * strike - 0.69 * guard + 0.08 * wave + 0.36 * cut)
	_part("tail", base * hips * _pivot(Vector2(256, 223), 0.14 + 0.15 * sin(cycle * 2.1 - 0.5) + 0.48 * strike + 0.33 * power + 0.14 * guard))
	_part("legs", hips, 9 * gather, base.origin)
	_part("far", lead)
	_part("talons", lead * _pivot(Vector2(480, 170), 0.47 * cut - 0.29 * gather - 0.35 * guard))
	_part("chest", body)
	var head := body * _pivot(Vector2(362, 62), 0.09 * sin(cycle * 3.3) - 0.22 * strike + 0.18 * guard - 0.31 * power)
	if snap > 0:
		var tip := head * Vector2(505, 100) * _scale + _offset
		var length := 113.0 * snap
		var path := PackedVector2Array()
		for i in 13:
			var u := i / 12.0
			path.append(tip + Vector2(length * u, snap * (37 * u + 7 * sin(PI * u + follow) * u)))
		_canvas_view.draw_polyline(path, Color("592024"), 5.0, true)
		_canvas_view.draw_polyline(path, Color("f38678"), 2.6, true)
	_part("head", head)
	_part("arm", hook)
	_part("claws", hook * _pivot(Vector2(233, 169), 1.46 * strike - 1.22 * snap + 0.58 * cut + 0.34 * guard + 0.09 * wave))
