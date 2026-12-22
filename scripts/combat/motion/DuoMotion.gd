extends "res://scripts/combat/motion/HeroMotion.gd"

func _build() -> void:
	accent = Color("ff9963")
	_cut("wag", [14,0, 148,0, 195,98, 147,129, 112,147, 77,137, 40,109])
	_cut("hound", [102,209, 108,158, 151,111, 228,51, 303,77, 397,24, 473,125, 478,212, 376,252, 337,189, 341,174, 308,192, 276,175, 262,201, 220,207, 161,185])
	_cut("muzzle", [344,106, 393,20, 551,18, 569,165, 465,181, 384,151])
	_cut("fore", [409,202, 467,167, 508,231, 599,352, 512,351, 458,273])
	_cut("leg", [337,210, 368,205, 397,277, 453,356, 372,363, 346,270, 348,244])
	# The cat covers both hind legs in the painting. Reuse the dog's fur
	# and planted paw underneath so either partner can leave the other.
	_cut("hind", [111,162, 189,136, 169,232, 117,300, 134,352, 70,352, 76,299, 95,228],
		[433,198, 471,208, 493,247, 533,306, 589,349, 517,349, 502,304, 451,248])
	_cut("belly", [229,132, 356,126, 374,225, 304,221], [221,91, 356,89, 368,197, 290,174])
	_cut("tail", [11,142, 91,143, 104,176, 55,207, 104,234, 92,264, 21,251])
	_cut("kitten", [15,385, 41,301, 89,232, 156,189, 196,193, 225,211, 269,203, 309,258, 293,305, 170,329, 126,314, 75,326, 64,383])
	_cut("face", [235,231, 268,173, 311,194, 346,171, 339,199, 353,265, 289,281, 254,273])
	_cut("pounce", [252,301, 285,273, 385,357, 385,383, 331,379])
	_cut("paw", [158,279, 195,268, 239,383, 188,387])

func _configure() -> void:
	bite = partner == "dog"
	contact = 0.19 if partner == "cat" else 0.255
	recovery = 0.35

func _pose() -> void:
	var dog := 0.0 if partner == "cat" else 1.0
	var cat := 0.0 if partner == "dog" else 1.0
	var bound := flight + 0.56 * sin(PI * back)
	var dash := stride * dog - 8 * guard
	var jump := (stride + 99 * reach) * cat
	_ground(dash, 16 * bound * dog)
	var bramble := _offset_by(dash / _scale, -16 * bound * dog / _scale + 42 * fall)
	var ember := _offset_by(jump / _scale, -(42 * bound + 24 * reach + 11 * reload) * cat / _scale + 19 * fall)
	if shadow:
		# Keep an independent contact shadow under Ember during a solo pounce.
		var floor_pos := _offset + Vector2(188, 370) * _scale + Vector2(jump, 0)
		_canvas_view.draw_set_transform(floor_pos, 0, Vector2(1, 0.085))
		_canvas_view.draw_circle(Vector2.ZERO, 146 * _scale, Color(0.07, 0.04, 0.02, 0.4 * _tint[0].a * (1 - 0.55 * bound * cat)))
		_canvas_view.draw_set_transform(Vector2.ZERO)
	var hound := bramble * _pivot(Vector2(209, 145), 0.018 * breath + 0.06 * dog * strike - 0.11 * dog * power + 0.07 * guard + 0.19 * fall - 0.07 * flinch)
	var run := bound * dog
	_part("wag", hound * _pivot(Vector2(162, 108), 0.26 * sin(6 * cycle) + 0.28 * power - 0.22 * run))
	_part("hind", bramble * _offset_by(60, -7) * _pivot(Vector2(141, 173), 0.43 * run))
	_part("hind", bramble * _pivot(Vector2(145, 181), 0.22 * run))
	_part("belly", hound)
	_part("fore", bramble * _pivot(Vector2(447, 204), -0.39 * run))
	_part("hound", hound)
	_part("leg", bramble * _pivot(Vector2(351, 219), 0.28 * run))
	_part("muzzle", hound * _pivot(Vector2(413, 121), 0.052 * breath - 0.43 * power * dog + 0.19 * dog * follow - 0.15 * gather))
	var kitten := ember * _pivot(Vector2(185, 274), 0.03 * sin(cycle * 3.9) - 0.26 * cat * flight + 0.13 * guard + 0.14 * fall)
	_part("tail", kitten * _pivot(Vector2(91, 244), 0.17 * sin(3 * cycle) - 0.59 * cat * reach))
	_part("pounce", kitten * _pivot(Vector2(273, 293), cat * (-0.91 * strike + 0.48 * cut)))
	_part("kitten", kitten)
	_part("paw", kitten * _pivot(Vector2(180, 294), cat * (-1.09 * strike - 0.42 * cut)))
	_part("face", kitten * _pivot(Vector2(282, 239), 0.047 * breath + 0.15 * cat * strike - 0.23 * power))
