extends RefCounted

# Resolve every pairing on the host before sending the awards. Animation speed,
# leaving the room and saving during the contest cannot change who gets a relic.
static func roll(relic: String, seats: Array, rng: RandomNumberGenerator) -> Dictionary:
	var order := seats.duplicate()
	order.sort()
	var pending := []
	var scores := {}
	for i in order.size():
		scores[order[i]] = 0
		for j in range(i + 1, order.size()):
			pending.append([order[i], order[j]])

	var bouts := []
	var leader := -1
	while not pending.is_empty():
		# Winner stays up whenever they have an unplayed opponent.
		var next := pending.find_custom(func(pair): return leader in pair)
		var pair: Array = pending.pop_at(maxi(0, next))
		leader = pair[rng.randi_range(0, 1)]
		scores[leader] += 1
		bouts.append({"slots":pair, "winner":leader, "variant":rng.randi_range(0, 11)})

	var regular := bouts.size()
	var best: int = scores.values().max()
	var tied := order.filter(func(seat): return scores[seat] == best)
	# A three-way cycle is possible. Draw the first playoff pair uniformly,
	# then the winner faces the remaining tied player.
	while tied.size() > 1:
		var a: int = tied.pop_at(rng.randi_range(0, tied.size() - 1))
		var b: int = tied.pop_at(rng.randi_range(0, tied.size() - 1))
		var victor := a if rng.randi_range(0, 1) == 0 else b
		bouts.append({"slots":[a, b], "winner":victor, "variant":rng.randi_range(0, 11)})
		tied.append(victor)
	return {"relic":relic, "slots":order, "winner":tied.front(), "bouts":bouts, "regular":regular}
