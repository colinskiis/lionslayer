extends Control

# The host has already reserved every prize. All clients play the same short
# sequence, with no input, local random rolls or network timing dependencies.
signal finished
const Hands = preload("res://scripts/ui/RelicHands.gd")
const GOLD := Color("ffd47b")
const CREAM := Color("fff0c5")
const CENTER := Vector2(640, 330)
const PIN := 2.46
const END := 3.78
# Thumb joint, then the inner and outer edges of the curled knuckles in each
# painted hand's atlas cell. Draw the thumb behind the knuckles as it rotates.
const JOINT := [
	Vector2(585,70), Vector2(555,75), Vector2(562,63), Vector2(565,66),
	Vector2(578,62), Vector2(551,65), Vector2(572,59), Vector2(565,58),
	Vector2(580,60), Vector2(575,64)
]
const KNUCKLE := [647,647,636,638,650,623,653,647,644,647]
var rounds: Array
var heroes: Array
var names: Array
var elapsed := 0.0
var index := 0
var tug := 0.0
var icon: Texture2D
var origins := {}
var origin := CENTER
var round_data: Dictionary
var slots: Array
var winner: int
var variant: int

func play(contests: Array, ids: Array, players: Array) -> void:
	rounds = contests
	heroes = ids.duplicate()
	names = players.duplicate()
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	z_index = 110
	mouse_filter = MOUSE_FILTER_STOP
	_start_round()

func _start_round() -> void:
	round_data = rounds[index]
	slots = round_data.slots
	winner = round_data.winner
	variant = round_data.variant
	icon = UITheme.icon("relics", round_data.relic)
	origin = origins.get(round_data.relic, CENTER)
	tug = 0.0 if slots.size() == 2 else 0.75 + 0.5 * (slots.size()-2)
	elapsed = 0.0
	AudioManager.play("card_play")
	queue_redraw()

func _process(delta: float) -> void:
	var old := elapsed - tug
	elapsed += delta
	var t := elapsed - tug
	if old < 0.46 and t >= 0.46:
		AudioManager.play("block")
	if old < PIN and t >= PIN:
		AudioManager.play("heavy_hit")
	if old < 2.89 and t >= 2.89:
		AudioManager.play("gold")
	if t >= END:
		index += 1
		if index == rounds.size():
			set_process(false)
			finished.emit()
			return
		_start_round()
	queue_redraw()

func _text(words: String, pos: Vector2, px: int, tint: Color, width := 610.0) -> void:
	var font := ThemeDB.fallback_font
	var start := pos - Vector2(width * 0.5, 0)
	draw_string_outline(font, start, words, HORIZONTAL_ALIGNMENT_CENTER, width, px, 7, Color("1c1111"))
	draw_string(font, start, words, HORIZONTAL_ALIGNMENT_CENTER, width, px, tint)

func _draw() -> void:
	var t := elapsed - tug
	var fade := smoothstep(0.0, 0.24, elapsed) * (1.0 - smoothstep(END-0.19, END, t))
	modulate.a = fade
	draw_rect(Rect2(Vector2.ZERO, size), Color("160e12fc"))
	var fit := minf(size.x / 1280, size.y / 620)
	var offset := size / 2 - CENTER * fit
	draw_set_transform(offset, 0, Vector2.ONE * fit)
	var burst := _pulse(t, PIN-0.06, PIN+0.02, PIN+0.42)
	var sun := CENTER + Vector2(0, 14)
	for i in 42:
		var radius := 310 + (i % 4) * 63 + burst * 60
		var ray := Vector2.RIGHT.rotated(i * TAU / 42 + elapsed * 0.13)
		draw_colored_polygon(PackedVector2Array([sun + ray * 82, sun + ray * radius, sun + ray.rotated(0.084) * radius]),
			Color(1,0.6,0.13,0.035 + 0.045 * burst))
	draw_arc(sun, 205, 0, TAU, 96, Color(GOLD,0.26), 2, true)
	draw_arc(sun, 213, 0, TAU, 96, Color(GOLD,0.12), 1.5, true)
	var heading := "TUG OF WAR" if t < 0 else ("THUMB WAR!" if t < PIN else "PIN!")
	_text(heading, Vector2(640, 65), 40 + roundi(11 * burst), GOLD)
	_text(GameData.RELICS[round_data.relic].name, Vector2(640, 99), 21, CREAM)
	if t < 0:
		_draw_tug()
	else:
		_draw_duel(t)
	draw_set_transform(Vector2.ZERO)

func _pulse(t: float, start: float, peak: float, end: float) -> float:
	return smoothstep(start, peak, t) - smoothstep(peak, end, t)

func _prize(at: Vector2, extent: float) -> void:
	draw_circle(at, extent * 0.56, Color("322219"))
	draw_arc(at, extent * 0.56, 0, TAU, 60, GOLD, 2, true)
	draw_texture_rect(icon, Rect2(at - Vector2.ONE * extent/2, Vector2.ONE * extent), false)

func _label(slot: int) -> String:
	return "P%d  %s" % [slot + 1, names[slot]]

func _draw_tug() -> void:
	var join := smoothstep(0.0, 0.37, elapsed)
	var at := CENTER + Vector2(sin(13 * elapsed) * 45, cos(17 * elapsed) * 21)
	for i in slots.size():
		var slot: int = slots[i]
		var out := smoothstep(tug - (i-1)*0.50 - 0.24, tug - (i-1)*0.50 + 0.19, elapsed) if i >= 2 else 0.0
		var side := 1 if i % 2 == 0 else -1
		var tilt := 0.34 if i < 2 else -0.34
		var wrist := at + Vector2(-side * (165 + (1-join + out)*720), -tilt * 160)
		_hand(slot, wrist, side, tilt, -0.08, 0.85)
		_text(_label(slot), Vector2(640-side*(395+out*850), 165 if i < 2 else 560), 23, Hands.COLORS[slot], 435)
	_prize(origin.lerp(at, join), lerpf(84,115,join) + 10 * sin(elapsed*13))

func _draw_duel(t: float) -> void:
	var entry := smoothstep(0.0, 0.46, t)
	var direction := 1 if winner == slots[0] else -1
	var pin := smoothstep(PIN-0.29, PIN, t)
	var retreat := smoothstep(2.96, 3.62, t)
	# The first near pin can go either way. The final lunge always follows
	# the result of the host's draw, including when two relics are contested.
	var first := 1 if variant % 4 < 2 else -1
	t += 0.08 * (variant / 4 - 1) * _pulse(t, 0.47, 1.15, 2.12)
	var swing := first * (_pulse(t,0.47,0.86,1.35) - _pulse(t,1.04,1.54,1.99))
	swing += 0.42 * first * _pulse(t,1.77,2.04,2.33)
	var lead := lerpf(swing, direction * 1.0, pin)
	var flash := _pulse(t,0.39,0.48,0.76) + _pulse(t,PIN-0.06,PIN+0.01,PIN+0.46)
	var grip := CENTER + Vector2(lead * 77, 82 + 6 * sin(t*19) - 8 * flash)
	for slot in [slots[1] if direction == 1 else slots[0], winner]:
		var side := 1 if slot == slots[0] else -1
		var push := lead * side
		var wins: bool = slot == winner
		var withdraw := retreat * (340 if wins else 820)
		var part := 104.0 if tug else 780.0
		var wrist := grip + Vector2(-side * (52 + part * (1-entry) + withdraw), -push*18)
		var style := Hands.HEROES.find(heroes[slot])
		var jitter := sin(t * (12 + style) + variant) * 0.065
		var angle := -0.91 + jitter + push * 0.44
		var tilt := -0.19 + push * 0.10 + 0.07 * sin(t * 11 + side)
		match heroes[slot]:
			"tiger":
				angle += 0.3 * (_pulse(t,0.53,0.68,0.8) + _pulse(t,0.8,0.93,1.06))
			"chimp":
				angle += 0.12 * sin(t * 26)
			"eagle":
				var hook := _pulse(t,0.8,1.04,1.44)
				wrist.y -= 17 * hook
				angle += 0.29 * hook
			"shark":
				wrist.y -= 23 * _pulse(t,1.21,1.35,1.52)
			"wolf":
				wrist.x += side * 17 * _pulse(t,1.13,1.36,1.95)
			"anteater":
				tilt -= 0.13 * _pulse(t,1.48,1.79,2.12)
			"armadillo":
				tilt *= 0.42
		angle = lerpf(angle, 0.12 if wins else 0.55, pin)
		_hand(slot, wrist, side, tilt, angle, 1.05)
		var badge := Vector2(640-side*395, 219)
		_text(_label(slot), badge, 25, Hands.COLORS[slot], 440)
		_text(GameData.HEROES[heroes[slot]].name, badge + Vector2(0,29), 17, CREAM, 440)
	if flash > 0:
		for i in 18:
			var dir := Vector2.RIGHT.rotated(i * TAU / 18)
			var spark := grip + dir * (85 + (1-flash) * 74)
			draw_line(spark, spark + dir * (25+i%3*13), Color(GOLD,flash), 4 * flash, true)
	var lift := Vector2(640,164 + 4*sin(t*6))
	var prize := (CENTER if tug else origin).lerp(lift, entry)
	prize = prize.lerp(grip + Vector2(0,-12), smoothstep(2.63,2.98,t))
	prize.x -= direction * 340 * retreat
	_prize(prize, lerpf(84,97,entry) + flash * 13)
	if t < PIN:
		var line := Vector2(640,557)
		draw_line(line - Vector2(183,0), line + Vector2(183,0), Color("644639"), 10)
		draw_line(line - Vector2(183,0), line + Vector2(170*lead,0), Hands.COLORS[slots[0]], 6)
		draw_line(line + Vector2(170*lead,0), line + Vector2(183,0), Hands.COLORS[slots[1]], 6)
		draw_circle(line + Vector2(170*lead,0), 10, CREAM)
	else:
		_text(_label(winner) + " wins!", Vector2(640,571), 32, Hands.COLORS[winner], 950)

func _hand(slot: int, wrist: Vector2, side: int, tilt: float, angle: float, scale_factor: float) -> void:
	var hero: int = Hands.HEROES.find(heroes[slot])
	var transform := Transform2D(tilt * side, Vector2(side,1) * scale_factor, 0, wrist)
	if hero == 6:
		# Ember sneaks a second paw under Bramble's grip.
		_paw(6, transform * Transform2D(-0.18,Vector2(-120 + 57*sin(elapsed*9),78)).scaled_local(Vector2.ONE*0.73), angle*0.47)
		hero = 9
	if hero == 8:
		_tail(transform, angle)
	else:
		_paw(hero, transform, angle)

func _piece(tex: Texture2D, frame: Transform2D, origin: Vector2, region: PackedVector2Array) -> void:
	var uv := PackedVector2Array()
	for pt in region:
		uv.append((pt + origin) / tex.get_size())
	draw_polygon(frame * region, PackedColorArray([Color.WHITE]), uv, tex)

func _reach(frame: Transform2D) -> float:
	var fit := maxf(0.01, minf(size.x/1280, size.y/620))
	return (size.x / fit * 0.5 + 180) / frame.x.length()

func _paw(hero: int, frame: Transform2D, angle: float) -> void:
	var top: int = Hands.ROWS[hero/2]
	var base := Vector2((hero%2)*768, top)
	var h: int = Hands.ROWS[hero/2+1]-top
	var p: Vector2 = JOINT[hero]
	var edge: int = KNUCKLE[hero]
	var finger := PackedVector2Array([Vector2(p.x-26,2), Vector2(766,3), Vector2(766,p.y+63),
		Vector2(edge+12,p.y+35), p+Vector2(8,23), p+Vector2(-26,20)])
	_piece(Hands.ART, frame * Transform2D(angle, -p.rotated(angle)), base, finger)
	# Extend just the forearm beyond the screen edge, preserving the hand.
	var sleeve := PackedVector2Array([Vector2.ZERO, Vector2(270,0), Vector2(270,h), Vector2(0,h)])
	var span := _reach(frame)
	var stretch := (span - p.x + 270) / 270
	var elbow := Transform2D(0, Vector2(-span,-p.y)).scaled_local(Vector2(stretch,1))
	_piece(Hands.ART, frame * elbow, base, sleeve)
	var fist := PackedVector2Array([Vector2(270,0), Vector2(p.x-10,0), p+Vector2(26,-10), p+Vector2(43,12),
		Vector2(edge,p.y+33),Vector2(edge+8,h),Vector2(270,h)])
	_piece(Hands.ART, frame * Transform2D(0,-p), base, fist)

func _tail(frame: Transform2D, angle: float) -> void:
	# Bend a continuous strip of Rivercoil's tail around the opposing paw.
	var parent := frame.scaled_local(Vector2.ONE * 0.40)
	var spine := Vector2(-1500,-350)
	var prev_top := Vector2(-_reach(parent), -350)
	var prev_bottom := prev_top + Vector2(0,724)
	for i in 10:
		var x := 1350 + i * 92
		var bend := angle * 1.72 * smoothstep(0, 7, i) + 0.1 * sin(elapsed*9+i)
		if i == 0:
			spine += Vector2(x,375)
		else:
			spine += Vector2(92,0).rotated(bend)
		var up := spine + Vector2(0,-375).rotated(bend)
		var down := spine + Vector2(0,349).rotated(bend)
		var a := 0 if i == 0 else x-92
		var uv := PackedVector2Array([Vector2(a/2172.0,0), Vector2(x/2172.0,0), Vector2(x/2172.0,1), Vector2(a/2172.0,1)])
		# Two triangles keep the tapered tip continuous around tight bends.
		for tri in [[0,1,2],[0,2,3]]:
			var shape := [prev_top,up,down,prev_bottom]
			draw_polygon(parent * PackedVector2Array([shape[tri[0]], shape[tri[1]], shape[tri[2]]]),
				PackedColorArray([Color.WHITE]), PackedVector2Array([uv[tri[0]], uv[tri[1]], uv[tri[2]]]), Hands.TAIL)
		prev_top = up
		prev_bottom = down
