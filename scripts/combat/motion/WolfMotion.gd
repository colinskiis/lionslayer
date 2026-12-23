extends "res://scripts/combat/motion/HeroMotion.gd"

func _build() -> void:
	accent = Color("b8c5ff")
	_cut("tail", [0,224, 66,232, 75,285, 157,279, 185,301, 131,361, 11,355])
	_cut("legs", [72,476, 121,368, 148,342, 171,313, 210,310, 227,323, 292,321, 343,302, 363,330, 320,370, 387,443, 304,440, 267,377, 293,341, 276,328, 233,389, 210,342, 143,408, 151,478])
	# Continue the thigh underneath the curved sword.
	_cut("trouser", [252,247, 295,246, 325,273, 353,329, 305,350, 257,307], [288,323, 321,317, 339,316, 351,330, 327,349, 302,337])
	_cut("jerkin", [166,242, 225,233, 283,220, 281,326, 221,316, 153,334], [177,222, 214,230, 272,223, 269,273, 218,270, 173,269])
	_cut("body", [159,141, 178,69, 262,24, 319,122, 286,208, 272,252, 189,264, 175,189])
	_cut("head", [207,76, 224,0, 356,0, 367,127, 332,155, 308,141, 269,162, 234,135])
	_cut("paw", [315,107, 358,67, 405,79, 464,113, 464,175, 386,164, 369,129])
	_cut("arm", [96,188, 117,136, 172,61, 216,72, 239,134, 160,185, 149,214, 112,218])
	_cut("sword", [67,237, 110,241, 101,190, 128,177, 157,190, 149,231, 165,250, 212,241, 196,262, 236,280, 277,291, 335,275, 368,242, 350,287, 318,313, 252,327, 211,317, 219,300, 179,287, 164,315, 152,301, 155,280, 126,286, 105,265, 71,271])

func _configure() -> void:
	leap = move_id in ["alpha_pounce", "moonlit_lunge", "shadow_ambush"]
	bite = move_id == "frost_bite"
	effect = "slice"
	contact = 0.26 if leap else 0.2

func _pose() -> void:
	var stalk := sin(1.9 * cycle)
	var base := _root(stride - 12 * gather, (28 if leap else 6) * flight + 9 * sin(PI * back))
	var hips := _offset_by(9 * stalk + 23 * strike, 8 + 5 * breath + 41 * gather + 15 * reach + 22 * guard - 18 * power + 68 * fall + 10 * land)
	var lean := 0.045 * stalk + 0.12 * gather + 0.36 * strike - 0.17 * power - 0.2 * flinch + 0.42 * fall
	var body := base * hips * _pivot(Vector2(219, 229), lean)
	var slash := 0.35 * strike if bite else strike
	var arm := body * _pivot(Vector2(187, 116), -1.93 * slash + 0.28 * gather - 0.82 * guard + 0.05 * breath + 0.26 * cut)
	_part("tail", base * hips * _pivot(Vector2(151, 302), 0.19 * sin(3 * cycle) - 0.21 * gather + 0.32 * reach + 0.19 * power))
	_part("legs", hips, 14 * gather, base.origin)
	_part("trouser", hips, 14 * gather, base.origin)
	_part("jerkin", base * hips)
	_part("paw", body * _pivot(Vector2(337, 101), -0.36 * strike + 0.06 * breath + 0.45 * guard - 0.32 * power))
	_part("body", body)
	_part("head", body * _pivot(Vector2(276, 108), 0.04 * breath - 0.29 * strike - 0.67 * power + 0.19 * guard + 0.17 * follow))
	_part("arm", arm)
	_part("sword", arm * _pivot(Vector2(129, 197), 1.15 * slash - 0.24 * guard + 0.52 * cut + 0.05 * stalk))
