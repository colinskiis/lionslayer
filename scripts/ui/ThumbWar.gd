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
var bout := 0
var scores := {}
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
	bout = 0
	scores.clear()
	for slot in round_data.slots: scores[slot] = 0
	icon = UITheme.icon("relics", round_data.relic)
	origin = origins.get(round_data.relic, CENTER)
	_start_bout()

func _start_bout() -> void:
	var duel: Dictionary = round_data.bouts[bout]
	slots = duel.slots
	winner = duel.winner
	variant = duel.variant
	elapsed = 0.0
	AudioManager.play("card_play")
	queue_redraw()

func _final() -> bool:
	return bout == round_data.bouts.size() - 1

func _duration() -> float:
	return END + 1.55 if _final() and round_data.regular > 1 else END

func _process(delta: float) -> void:
	var old := elapsed
	# Keep a full-length duel for two, and quicker exchanges in a tournament.
	elapsed += delta * (1.0 if round_data.regular == 1 else (1.35 if _final() else 1.85))
	if old < 0.46 and elapsed >= 0.46:
		AudioManager.play("block")
	if old < PIN and elapsed >= PIN:
		if bout < round_data.regular: scores[winner] += 1
		AudioManager.play("heavy_hit")
	if _final() and old < 2.89 and elapsed >= 2.89:
		AudioManager.play("gold")
	if elapsed >= _duration():
		if not _final():
			bout += 1
			_start_bout()
			return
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
	var t := elapsed
	var fade := smoothstep(0.0, 0.24, elapsed) if bout == 0 else 1.0
	if _final(): fade *= 1.0 - smoothstep(_duration()-0.19, _duration(), t)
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
	var heading := "THUMB WAR!"
	if round_data.regular > 1:
		heading = "Duel %d of %d" % [bout + 1, round_data.regular] if bout < round_data.regular else "Tiebreak"
	var podium: bool = _final() and round_data.regular > 1 and t >= 3.48
	if t >= PIN: heading = "CHAMPION" if podium else "PIN!"
	_text(heading, Vector2(640, 61), 38 + roundi(11 * burst), GOLD)
	_text(GameData.RELICS[round_data.relic].name, Vector2(640, 94), 21, CREAM)
	if podium:
		var champion: int = round_data.winner
		var art := UITheme.load_tex(GameData.HEROES[heroes[champion]].sprite)
		var extent := art.get_size() * (300.0 / maxf(art.get_width(), art.get_height()))
		draw_texture_rect(art, Rect2(CENTER - extent * 0.5, extent), false)
		_prize(CENTER + Vector2(139, 82), 103)
		_text(_label(champion) + " takes the relic!", Vector2(640,565), 32, Hands.COLORS[champion], 1100)
	else:
		_draw_duel(t)
	if round_data.regular > 1:
		var width := 248.0
		for i in round_data.slots.size():
			var slot: int = round_data.slots[i]
			var pos := Vector2(640 + (i - (round_data.slots.size()-1)*0.5)*width, 615)
			var caption := "P%d   ·   %d win%s" % [slot + 1, scores[slot], "" if scores[slot] == 1 else "s"]
			_text(caption, pos, 21, Hands.COLORS[slot], width)
	draw_set_transform(Vector2.ZERO)

func _pulse(t: float, start: float, peak: float, end: float) -> float:
	return smoothstep(start, peak, t) - smoothstep(peak, end, t)

func _prize(at: Vector2, extent: float) -> void:
	draw_circle(at, extent * 0.56, Color("322219"))
	draw_arc(at, extent * 0.56, 0, TAU, 60, GOLD, 2, true)
	draw_texture_rect(icon, Rect2(at - Vector2.ONE * extent/2, Vector2.ONE * extent), false)

func _label(slot: int) -> String:
	return "P%d  %s" % [slot + 1, names[slot]]

# Angles are relative to the previous link, in radians. The palm rolls
# first, then the knuckle drives forward and the tip curls over the rival.
func _pose(t: float, side: int, first: int, wins: bool, style: int) -> Vector3:
	var own := side == first
	var attack := _pulse(t, 0.48, 0.86, 1.24) if own else _pulse(t, 1.08, 1.54, 1.94)
	var dodge := _pulse(t, 1.16, 1.53, 1.93) if own else _pulse(t, 0.57, 0.86, 1.24)
	var windup := _pulse(t, 1.77, 2.06, 2.33)
	var hook := _pulse(t, 0.66, 0.96, 1.32) if own else _pulse(t, 1.31, 1.65, 2.03)
	var base := -1.42 + 0.50 * attack - 0.22 * dodge - 0.28 * windup
	var knuckle := 0.44 + 0.43 * attack - 0.23 * dodge + 0.10 * sin(12*t + style)
	var tip := 0.42 + 0.57 * hook - 0.25 * windup + 0.16 * sin(15*t + style)
	var pin := smoothstep(2.10, PIN, t)
	var end := Vector3(-1.05, 0.85, 1.10) if wins else Vector3(-0.40, 0.48, 0.44)
	return Vector3(lerpf(base, end.x, pin), lerpf(knuckle, end.y, smoothstep(2.16, PIN, t)),
		lerpf(tip, end.z, smoothstep(2.23, PIN, t)))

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
	var grip := CENTER + Vector2(lead * 12, 67 + 2 * sin(t*12) + 5 * flash)
	for slot in [slots[1] if direction == 1 else slots[0], winner]:
		var side := 1 if slot == slots[0] else -1
		var push := lead * side
		var wins: bool = slot == winner
		var withdraw := retreat * (340 if wins and round_data.regular == 1 else 820)
		var wrist := grip + Vector2(-side * (44 + 780 * (1-entry) + withdraw), -push*6)
		var style := Hands.HEROES.find(heroes[slot])
		var pose := _pose(t, side, first, wins, style)
		var tilt := -0.12 + push * 0.04 + 0.025 * sin(t * 10 + side)
		_hand(slot, wrist, side, tilt, pose, 1.05)
		var badge := Vector2(640-side*395, 219)
		_text(_label(slot), badge, 25, Hands.COLORS[slot], 440)
		_text(GameData.HEROES[heroes[slot]].name, badge + Vector2(0,29), 17, CREAM, 440)
	if flash > 0:
		for i in 18:
			var dir := Vector2.RIGHT.rotated(i * TAU / 18)
			var spark := grip + dir * (85 + (1-flash) * 74)
			draw_line(spark, spark + dir * (25+i%3*13), Color(GOLD,flash), 4 * flash, true)
	var lift := Vector2(640,164 + 4*sin(t*6))
	var prize := origin.lerp(lift, entry) if bout == 0 else lift
	if _final() and round_data.regular > 1:
		prize = prize.lerp(CENTER + Vector2(139, 82), smoothstep(3.03, 3.48, t))
	elif round_data.regular == 1:
		prize = prize.lerp(grip, smoothstep(2.73, 3.10, t))
		prize.x -= direction * 340 * retreat
	_prize(prize, lerpf(84,97,entry) + flash * 13)
	if t < PIN:
		var line := Vector2(640,557)
		draw_line(line - Vector2(183,0), line + Vector2(183,0), Color("644639"), 10)
		draw_line(line - Vector2(183,0), line + Vector2(170*lead,0), Hands.COLORS[slots[0]], 6)
		draw_line(line + Vector2(170*lead,0), line + Vector2(183,0), Hands.COLORS[slots[1]], 6)
		draw_circle(line + Vector2(170*lead,0), 10, CREAM)
	else:
		var title := " takes the relic!" if round_data.regular == 1 else " wins the duel!"
		_text(_label(winner) + title, Vector2(640,565), 30, Hands.COLORS[winner], 1100)

func _hand(slot: int, wrist: Vector2, side: int, tilt: float, pose: Vector3, scale_factor: float) -> void:
	var hero: int = Hands.HEROES.find(heroes[slot])
	var transform := Transform2D(tilt * side, Vector2(side,1) * scale_factor, 0, wrist)
	if hero == 6:
		# Ember sneaks a second paw under Bramble's grip.
		_paw(6, transform * Transform2D(-0.18,Vector2(-120 + 57*sin(elapsed*9),78)).scaled_local(Vector2.ONE*0.73), pose*0.67)
		hero = 9
	if hero == 8:
		_tail(transform, pose.x * 0.7 + pose.y * 0.4)
	else:
		_paw(hero, transform, pose)

func _piece(tex: Texture2D, frame: Transform2D, origin: Vector2, region: PackedVector2Array) -> void:
	var uv := PackedVector2Array()
	for pt in region:
		uv.append((pt + origin) / tex.get_size())
	draw_polygon(frame * region, PackedColorArray([Color.WHITE]), uv, tex)

func _reach(frame: Transform2D) -> float:
	var fit := maxf(0.01, minf(size.x/1280, size.y/620))
	return (size.x / fit * 0.5 + 180) / frame.x.length()

func _paw(hero: int, frame: Transform2D, pose: Vector3) -> void:
	var top: int = Hands.ROWS[hero/2]
	var base := Vector2((hero%2)*768, top)
	var h: int = Hands.ROWS[hero/2+1]-top
	var p: Vector2 = JOINT[hero]
	var edge: int = KNUCKLE[hero]
	_thumb(frame, base, p, edge, pose)
	# Extend just the forearm beyond the screen edge, preserving the hand.
	var sleeve := PackedVector2Array([Vector2.ZERO, Vector2(270,0), Vector2(270,h), Vector2(0,h)])
	var span := _reach(frame)
	var stretch := (span - p.x + 270) / 270
	var elbow := Transform2D(0, Vector2(-span,-p.y)).scaled_local(Vector2(stretch,1))
	_piece(Hands.ART, frame * elbow, base, sleeve)
	var fist := PackedVector2Array([Vector2(270,0), Vector2(p.x-10,0), p+Vector2(26,-10), p+Vector2(43,12),
		Vector2(edge,p.y+33),Vector2(edge+8,h),Vector2(270,h)])
	_piece(Hands.ART, frame * Transform2D(0,-p), base, fist)

# Skin a short, broad thumb as a continuous strip. Adjacent links share
# their cross sections, so opening a joint never opens a gap in the artwork.
func _thumb(frame: Transform2D, atlas: Vector2, pivot: Vector2, edge: float, pose: Vector3) -> void:
	var length := 151.0
	var center := Vector2.ZERO
	var previous := pose.x
	var vertices := PackedVector2Array()
	var uvs := PackedVector2Array()
	var triangles := PackedInt32Array()
	for i in 17:
		var u := i / 16.0
		var angle := pose.x + pose.y * smoothstep(0.03, 0.56, u) + pose.z * smoothstep(0.42, 0.98, u)
		if i > 0: center += Vector2(length / 16, 0).rotated((angle + previous) / 2)
		var x := lerpf(pivot.x - 12, 766, u)
		var y := 18.0 + 11 * smoothstep(edge - 8, edge + 16, x) + 35 * smoothstep(0.76, 0.98, u)
		var normal := Vector2.DOWN.rotated(angle) * (1.34 - 0.20 * u)
		# A seam along the spine lets the outside stretch while the inside
		# compresses. The extended lower edge preserves the curved claws.
		for offset in [2.0 - pivot.y, 0.0, y]:
			var j := vertices.size()
			vertices.append(frame * (center + normal * offset))
			uvs.append((atlas + Vector2(x, pivot.y + offset)) / Hands.ART.get_size())
			if i and j % 3:
				triangles.append_array(PackedInt32Array([j-4, j-1, j, j-4, j, j-3]))
		previous = angle
	RenderingServer.canvas_item_add_triangle_array(get_canvas_item(), triangles, vertices,
		PackedColorArray([Color.WHITE]), uvs, PackedInt32Array(), PackedFloat32Array(), Hands.ART.get_rid())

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
