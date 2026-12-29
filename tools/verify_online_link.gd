extends SceneTree

# Start a disposable relay first. Avoid loading the game's profile autoloads.
# scratch=$(mktemp -d) && touch "$scratch/project.godot"
# godot --headless --path "$scratch" --script "$PWD/tools/verify_online_link.gd" -- ws://127.0.0.1:8787/v1
const Link := preload("../scripts/coop/OnlineLink.gd")
const VERSION := "link-smoke-1"
var url := "ws://127.0.0.1:8787/v1"
var failed := false

class Probe:
	var link := Link.new()
	var code := ""
	var opens := 0
	var failures := []
	var changes := []
	var departures := []
	var packets := []

	func _init(tree: SceneTree, endpoint: String, version: String, room: String) -> void:
		tree.root.add_child(link)
		link.opened.connect(func(value):
			code = value
			opens += 1)
		link.received.connect(func(sender, kind, data): packets.append([sender, kind, data]))
		link.failed.connect(func(reason): failures.append(reason))
		link.interrupted.connect(func(who, away): changes.append([who, away]))
		link.left.connect(func(who): departures.append(who))
		link.open(endpoint, version, room)

func _initialize() -> void:
	if OS.get_cmdline_user_args():
		url = OS.get_cmdline_user_args()[0]
	_run.call_deferred()

func _check(ok: bool, description: String) -> void:
	if not ok:
		failed = true
		printerr("FAIL ", description)
		quit(1)

func _wait(predicate: Callable, description: String) -> void:
	var deadline := Time.get_ticks_msec() + 10000
	while not predicate.call():
		if Time.get_ticks_msec() > deadline:
			_check(false, description)
			await process_frame
			return
		await process_frame

# Exercise local caps without creating orphan rooms on the test relay.
func _check_limits() -> void:
	var errors := []
	for case in ["size", "queue", "expired"]:
		var link := Link.new()
		root.add_child(link)
		link.failed.connect(func(reason): errors.append(reason))
		link.id = 1
		match case:
			"size":
				link.send(2, "oversize", ["x".repeat(Link.MAX_DATA)])
			"queue":
				for i in Link.MAX_PACKETS:
					link.send(2, "pending", [i])
				_check(link._outbox.size() == Link.MAX_PACKETS, "queue reaches limit")
				link.send(2, "overflow", [])
			"expired":
				link._url = url
				link._expires = Time.get_ticks_msec() - 1
				link._process(0)
	_check(errors == ["size", "queue", "expired"], "oversize, queue and expiry fail explicitly")

func _run() -> void:
	_check_limits()
	for endpoint in ["ws://example.invalid/v1", "ws://localhost@example.invalid", "wss://user:pass@site", "wss://site/\r\n", "wss://site/" + "a".repeat(512)]:
		var insecure := Probe.new(self, endpoint, VERSION, "")
		_check(insecure.failures == ["url"], "reject insecure or malformed relay address")
	var host := Probe.new(self, url, VERSION, "")
	await _wait(func(): return host.opens or host.failures, "host welcome")
	_check(host.opens == 1 and host.code.length() == 10 and host.link.id == 1, "host seat %s" % [host.failures])
	var wrong := Probe.new(self, url, VERSION + "-other", host.code)
	await _wait(func(): return wrong.failures, "reject version")
	_check(wrong.failures == ["version"], "version error %s" % [wrong.failures])
	var guests := []
	for i in 3:
		var guest := Probe.new(self, url, VERSION, host.code.to_lower().insert(5, "-"))
		await _wait(func(): return guest.opens, "guest welcome")
		_check(guest.code == host.code and guest.link.id == i + 2, "seat assignment")
		guests.append(guest)
	var full := Probe.new(self, url, VERSION, host.code)
	await _wait(func(): return full.failures, "full room")
	_check(full.failures == ["full"], "full error %s" % [full.failures])
	var first: Probe = guests[0]
	var second: Probe = guests[1]
	var third: Probe = guests[2]

	var payload := [Vector2(0.25, 0.5), {"hp": 50, "label": "A 🐜"}, 9223372036854775806]
	first.link.send(1, "hello", payload)
	first.link.send(1, "_pointer", [Vector2(1, 2)], true)
	await _wait(func(): return host.packets.size() == 2, "reliable and cursor")
	_check(host.packets.has([2, "hello", payload]), "Variant fidelity")
	_check(host.packets.has([2, "_pointer", [Vector2(1, 2)]]), "cursor fidelity")
	host.packets.clear()
	host.link.send(2, "large", ["x".repeat(300000)])
	await _wait(func(): return first.packets.size() == 1, "large snapshot")
	_check(first.packets[0][2][0].length() == 300000, "large snapshot intact")
	first.packets.clear()

	first.link.send(1, "action", [0])
	first.link.interrupt_for_test()
	first.link.send(1, "_pointer", [0], true)
	for i in 20:
		first.link.send(1, "action", [i + 1])
		host.link.send(2, "snapshot", [i])
	await _wait(func(): return first.packets.size() == 20 and host.packets.size() == 21, "bidirectional replay")
	_check(first.changes == [[0, true], [0, false]] and first.opens == 1, "guest resume signals")
	_check(host.changes == [[2, true], [2, false]], "host sees guest away and back")
	for i in 21:
		_check(host.packets[i] == [2, "action", [i]], "action order")
		if i < 20:
			_check(first.packets[i] == [1, "snapshot", [i]], "snapshot order")
	_check(second.packets.is_empty() and third.packets.is_empty(), "private routing")

	# Drop the host after handing its data to the socket but before reading
	# acknowledgements. A guest leaves while the host is reconnecting.
	host.link.send(2, "once", [1])
	host.link._flush(Time.get_ticks_msec())
	host.link.interrupt_for_test()
	second.link.send(1, "final", [2])
	second.link.close()
	await _wait(func(): return host.departures == [3] and first.packets.size() == 21, "resume with ordered departure")
	_check(host.packets.back() == [3, "final", [2]], "graceful drain before departure")
	_check(first.packets.back() == [1, "once", [1]], "host resume replays exactly once")
	host.link.disconnect_peer(4)
	await _wait(func(): return third.failures and host.departures == [3, 4], "kick")
	_check(third.failures == ["closed"], "kick closes guest")
	host.link.refuse_new_connections = true
	host.link.interrupt_for_test()
	host.link.send(2, "barrier", [])
	await _wait(func(): return first.packets.size() == 22, "lock after reconnect")
	var locked := Probe.new(self, url, VERSION, host.code)
	await _wait(func(): return locked.failures, "locked room")
	_check(locked.failures == ["locked"] and host.departures == [3, 4], "lock and no duplicate departure")
	_check(host.opens == 1 and first.opens == 1, "resume preserves seats")

	# Replay across the socket buffer size in both directions.
	host.packets.clear()
	first.packets.clear()
	first.link.interrupt_for_test()
	for i in 12:
		host.link.send(2, "blob", [i, "x".repeat(300000)])
	for i in Link.MAX_PACKETS:
		first.link.send(1, "ordered", [i])
	await _wait(func(): return host.packets.size() == Link.MAX_PACKETS and first.packets.size() == 12, "backlog drain")
	for i in Link.MAX_PACKETS:
		_check(host.packets[i] == [2, "ordered", [i]], "ordered replay under pressure")
	for i in 12:
		_check(first.packets[i][2][0] == i, "large payload replay under pressure")
	await _wait(func(): return first.link._outbox.is_empty(), "full queue acknowledged")
	first.link.send(1, "action", [99], true)
	first.link.send(1, "end", [])
	await _wait(func(): return host.packets.back() == [2, "end", []], "final action")
	_check(host.packets.size() == Link.MAX_PACKETS + 1, "ephemeral actions ignored")

	# Verify idle ping/pong, then advance just the watchdog past its timeout.
	await _wait(func(): return first.link._outbox.is_empty(), "last data acknowledged")
	var last := first.link._last_read
	first.link._next_ping = 0
	await _wait(func(): return first.link._last_read > last, "idle heartbeat")
	first.changes.clear()
	first.link._last_read -= Link.SILENCE_MS
	await _wait(func(): return first.changes == [[0, true], [0, false]], "silent link recovers")

	host.link.send(2, "save_quit", [77])
	host.link.close()
	await _wait(func(): return first.failures, "host closes room")
	_check(first.packets.back() == [1, "save_quit", [77]], "save before room close")
	_check(first.failures == ["closed"] and not host.failures, "clean close")
	if not failed:
		print("PASS OnlineLink 4 seats, errors, payloads, routing, resume, replay, lock, kick, limits, heartbeat, graceful drain")
		quit()
