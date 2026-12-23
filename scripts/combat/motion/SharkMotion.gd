extends "res://scripts/combat/motion/HeroMotion.gd"

func _build() -> void:
	accent = Color("70ddeb")
	_cut("tail", [0,274, 62,304, 96,346, 155,324, 154,345, 133,376, 81,375, 33,421, 0,416])
	_cut("legs", [84,470, 122,386, 153,338, 194,329, 228,341, 274,324, 287,278, 301,261, 343,289, 364,331, 343,367, 322,354, 318,381, 334,389, 398,444, 290,439, 296,392, 310,390, 316,357, 275,337, 237,380, 224,348, 171,405, 172,470])
	_cut("knee", [294,325, 348,348, 333,393, 300,395], [302,297, 340,314, 350,350, 321,344])
	_cut("belt", [160,285, 289,254, 300,305, 248,362, 213,332, 157,336], [182,261, 252,259, 275,272, 266,326, 207,306, 173,290])
	_cut("chest", [143,159, 187,116, 341,147, 361,193, 303,244, 287,269, 199,280, 185,231])
	_cut("head", [185,86, 192,0, 400,0, 410,143, 304,185, 251,168, 215,131])
	_cut("fist", [293,197, 335,162, 371,221, 438,256, 426,309, 325,258])
	_cut("arm", [87,216, 123,142, 131,103, 197,76, 235,145, 229,174, 164,206, 151,246, 109,244])
	_cut("blade", [38,245, 107,267, 96,222, 131,213, 157,222, 154,264, 170,292, 183,275, 187,304, 222,313, 258,330, 307,355, 380,377, 336,393, 265,376, 190,329, 157,337, 161,310, 142,321, 114,311, 97,288, 75,308, 43,275])

func _configure() -> void:
	leap = move_id == "breach_strike"
	bite = move_id in ["serrated_bite","megalodon_jaws"]
	heavy = true
	contact = 0.315 if leap else 0.27
	recovery = 0.395
	cadence = 0.33
	effect = "slam" if leap else "slice"

func _pose() -> void:
	var tide := sin(1.7 * cycle)
	var base := _root(stride - 8 * gather + 6 * follow, (30 if leap else 4) * flight)
	var hips := _offset_by(5 * tide - 13 * gather + 22 * reach, 4 * tide + 28 * gather + 18 * guard + 13 * follow + 76 * fall)
	var ram := leap or bite
	var lean := -0.17 * gather + (0.41 if ram else 0.23) * strike + 0.08 * follow - 0.13 * flinch - 0.19 * power + 0.45 * fall
	var body := base * hips * _pivot(Vector2(231, 256), lean)
	var sweep_weight := 0.38 if ram else 1.0
	var arm := body * _pivot(Vector2(172, 141), 0.04 * tide - 1.54 * strike * sweep_weight + 0.31 * gather - 0.86 * guard)
	_part("tail", base * hips * _pivot(Vector2(151, 348), 0.19 * breath - 0.24 * gather + 0.31 * strike))
	_part("legs", hips, 11 * gather, base.origin)
	_part("knee", hips, 11 * gather, base.origin)
	_part("belt", base * hips)
	_part("fist", body * _pivot(Vector2(323, 195), -0.79 * reach - 0.53 * guard + 0.08 * breath))
	_part("chest", body)
	_part("head", body * _pivot(Vector2(267, 135), 0.04 * breath + (0.13 if bite else -0.15) * strike - 0.32 * power + 0.12 * guard))
	_part("arm", arm)
	_part("blade", arm * _pivot(Vector2(131, 236), 0.05 * breath + 0.93 * strike * sweep_weight + 0.47 * cut * sweep_weight - 0.45 * guard))
