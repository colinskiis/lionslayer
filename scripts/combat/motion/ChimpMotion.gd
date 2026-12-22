extends "res://scripts/combat/motion/HeroMotion.gd"

func _build() -> void:
	accent = Color("a2ed6a")
	_cut("cloak", [32,282, 109,246, 126,211, 144,137, 173,135, 156,239, 129,330, 103,353, 86,405, 29,402])
	_cut("legs", [66,453, 82,399, 133,329, 143,244, 215,221, 283,241, 293,266, 363,293, 365,353, 389,439, 259,430, 295,327, 271,306, 242,386, 182,357, 145,382, 163,453])
	_cut("chest", [134,266, 155,135, 159,77, 235,31, 286,42, 362,134, 392,208, 338,203, 305,249, 273,272, 183,254, 132,283])
	_cut("head", [234,68, 254,0, 391,0, 391,153, 330,156, 286,145, 264,109])
	_cut("upper", [76,153, 95,94, 153,83, 185,94, 200,130, 132,140, 116,167])
	_cut("knife", [0,70, 66,93, 77,145, 100,138, 128,154, 110,185, 131,234, 106,256, 0,212])
	_cut("arm", [330,201, 365,191, 415,216, 409,285, 390,296, 349,240])
	_cut("blade", [370,266, 415,242, 421,287, 431,287, 499,189, 499,355, 363,357, 369,308, 385,291])

func _configure() -> void:
	leap = move_id in ["branch_kick", "skirmish"]
	contact = 0.285 if leap else 0.185
	cadence = 0.265
	effect = "slice"

func _pose() -> void:
	var bounce := sin(5.1 * cycle)
	var vault := guard if move_id == "canopy_leap" else 0.0
	var base := _root(stride - 36 * evade, 67 * evade + 46 * vault + (54 if leap else 10) * flight + 14 * sin(PI * back) + 18 * power)
	var hips := _offset_by(5 * breath + 15 * strike, 5 * bounce + 35 * gather + 16 * land + 29 * guard + 64 * fall)
	var lean := 0.035 * breath + 0.27 * strike - 0.15 * gather - 0.21 * flinch - 0.47 * evade + 0.59 * fall
	var body := base * hips * _pivot(Vector2(219, 247), lean)
	# The off - hand crosses the chest as the lead knife pulls back.
	var cross := clampf(strike - 0.45 * cut, 0, 1)
	var elbow := -2.37 * cross - 1.16 * guard + 0.33 * power - 0.68 * evade + 0.08 * bounce
	var arm := body * _pivot(Vector2(166, 114), elbow)
	var lead := body * _pivot(Vector2(357, 206), 0.08 * breath - 1.04 * strike - 0.79 * guard + 0.44 * cut + 0.36 * gather - 0.9 * evade)
	_part("cloak", body * _pivot(Vector2(176, 133), 0.06 * breath + 0.27 * flight + 0.09 * reach))
	_part("legs", hips * _pivot(Vector2(212, 251), -0.23 * flight + 0.24 * evade), 12 * gather, base.origin)
	_part("arm", lead)
	_part("blade", lead * _pivot(Vector2(396, 270), 0.09 * bounce + 0.8 * cut - 0.48 * guard + 0.46 * power))
	_part("chest", body)
	_part("head", body * _pivot(Vector2(294, 118), -0.12 * strike - 0.24 * power + 0.18 * guard + 0.05 * bounce + 0.28 * fall))
	_part("upper", arm)
	_part("knife", arm * _pivot(Vector2(101, 153), -elbow - 1.95 * cross - 0.58 * cut - 0.46 * guard))
