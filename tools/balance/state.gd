extends RefCounted

# A snapshot is a value, never a reference to a live card or a scene node.
# Full checkpoints are taken between room decisions. Inner search nodes need
# only the run fields combat can mutate, plus every fighter and pile.
const FIGHT := [
	"encounter_kind","current_enemy_ids","_cub_reward_hp","energy","max_energy",
	"turn_number","attacks_played_this_turn","cards_played_this_turn","last_partner",
	"_starter_triggers","_guardian_state","_climb_counter_used","is_player_turn",
	"turn_ready","combat_over","draw_pile","hand","discard_pile","exhaust_pile",
]
const UNIT := [
	"fighter_id","display_name","is_player","hp","max_hp","block","dead","statuses",
	"climb_dodge_pct","moves","move_index","current_intent","_second_phase","_phase_name",
]
const MUTABLE := ["hp","max_hp","cub_hp","cub_max_hp","gold","deck","relics","relic_counters","potions"]
const STATS := ["stats_enemies_slain","stats_bosses_slain","stats_damage_dealt","stats_cards_played","stats_turns_taken","report"]
var game
var profile
var fight
var run_fields := []
var profile_fields := []

func _init(main):
	game = main
	fight = main._combat_screen
	profile = main.get_node("/root/Compendium")
	for pair in [[fight.run_state,run_fields],[profile,profile_fields]]:
		for field in pair[0].get_script().get_script_property_list():
			if field.usage & PROPERTY_USAGE_SCRIPT_VARIABLE and field.name not in ["rng","shuffle_rng"]:
				pair[1].append(field.name)

static func read(obj, fields: Array) -> Dictionary:
	var row := {}
	for key in fields:
		row[key] = obj.get(key)
	return row

static func write(obj, values: Dictionary) -> void:
	for key in values:
		obj.set(key, values[key])

func party() -> Array:
	return [fight] + fight.teammates

func player(member, full: bool) -> Dictionary:
	var rs = member.run_state
	return {
		"run": read(rs,run_fields if full else MUTABLE),
		"rng": [rs.rng.seed,rs.rng.state,rs.shuffle_rng.seed,rs.shuffle_rng.state],
		"combat": read(member,FIGHT), "hero": read(member.player_view,UNIT),
		"cub": read(member._cub_view,UNIT) if member._cub_view != null else {},
	}

func position(full := false) -> Dictionary:
	var s := {"players":[], "enemies":[]}
	for member in party():
		s.players.append(player(member,full))
	for enemy in fight.enemies:
		s.enemies.append(read(enemy,UNIT))
	return s

func capture(full := false) -> Dictionary:
	var s := position(full)
	s.logs = []
	for member in party():
		s.logs.append([member._entries, read(member.run_state,STATS)])
	s.discovery = read(profile,profile_fields if full else ["seen_cards","seen_relics"])
	return s.duplicate(true)

static func apply_run(rs, p: Dictionary) -> void:
	write(rs,p.run)
	rs.rng.seed = p.rng[0]
	rs.rng.state = p.rng[1]
	rs.shuffle_rng.seed = p.rng[2]
	rs.shuffle_rng.state = p.rng[3]

func restore(snapshot: Dictionary) -> void:
	var s := snapshot.duplicate(true)
	var members := party()
	assert(s.players.size() == members.size() and s.enemies.size() == fight.enemies.size())
	for i in members.size():
		var m = members[i]
		var p = s.players[i]
		apply_run(m.run_state,p)
		write(m,p.combat)
		write(m.player_view,p.hero)
		if not p.cub.is_empty(): write(m._cub_view,p.cub)
		m._entries = s.logs[i][0]
		write(m.run_state,s.logs[i][1])
		m._newly_drawn_cards.clear()
	for i in fight.enemies.size():
		write(fight.enemies[i],s.enemies[i])
	write(profile,s.discovery)

# Rebuild the room before restoring data so connected signals, controls,
# shared enemy nodes and cub slots all point at the right objects.
func checkpoint() -> Dictionary:
	assert(not game._end_modal.visible)
	var room: Dictionary = game._capture_resume_info()
	var s := {"room":room,"last_event":game._event_screen._last_event_id,
		"schema":OS.get_environment("LS_SCHEMA"),"version":1}
	if room.screen == "combat":
		assert(fight.is_player_turn and not fight.combat_over and not fight._after_combo.is_valid())
		s.state = capture(true)
	else:
		assert(fight.teammates.is_empty())
		var rs = fight.run_state
		s.state = {"run":read(rs,run_fields),"rng":[rs.rng.seed,rs.rng.state,rs.shuffle_rng.seed,rs.shuffle_rng.state],
			"discovery":read(profile,profile_fields)}
	return s.duplicate(true)

func resume(snapshot: Dictionary) -> void:
	var s := snapshot.duplicate(true)
	assert(s.version == 1 and s.schema == OS.get_environment("LS_SCHEMA"))
	game._end_modal.hide()
	fight.stop_combat()
	write(profile,s.state.discovery.duplicate(true))
	if s.room.screen == "combat":
		var members := party()
		for i in members.size():
			apply_run(members[i].run_state,s.state.players[i].duplicate(true))
		game._restore_room(s.room)
		restore(s.state)
	else:
		apply_run(fight.run_state,s.state.duplicate(true))
		game._restore_room(s.room)
		# Opening a screen can trigger healing, unlocks or cosmetic draws.
		apply_run(fight.run_state,s.state)
		write(profile,s.state.discovery)
	game._event_screen._last_event_id = s.last_event
