extends Node

# A seat lasts across socket changes. Keep its credentials and sequence counters
# in memory only. Long outages use the game's shared checkpoint instead.
signal opened(code: String)
signal received(sender: int, kind: String, data: Array)
signal interrupted(id: int, away: bool)
signal left(id: int)
signal failed(reason: String)

const MAX_DATA := 512 * 1024
const MAX_CURSOR := 4096
const MAX_BACKLOG := 8 * 1024 * 1024
const MAX_PACKETS := 2048
const IN_FLIGHT := 256
const BURST := MAX_PACKETS + 32.0
const HELLO_MS := 10000
const PING_MS := 3000
const SILENCE_MS := 12000
const DRAIN_MS := 5000

var id := 0
var online := false
var refuse_new_connections := false
var _url := ""
var _version := ""
var _code := ""
var _token := ""
var _socket: WebSocketPeer
var _hello_sent := false
var _lock_sent := false
var _away := {}
var _departed := {}
var _kicks := {}

# Each direction has a separate cumulative acknowledgement. The outbox
# contains exactly the frames numbered _acked+1 through _acked+size.
var _outbox: Array[String] = []
var _bytes := 0
var _acked := 0
var _sent := 0
var _processed := 0
var _ack_due := false
# Keep replay bursts below relay limits. Leave headroom for ACKs and pings.
var _packet_budget := BURST
var _refilled := 0

var _grace_ms := 0
var _retry_at := 0
var _retry_delay := 250
var _expires := 0
var _hello_deadline := 0
var _last_read := 0
var _last_poll := 0
var _next_ping := 0
var _closing := 0
var _leaving := false
var _finished := false

func _valid_endpoint(url: String) -> bool:
	if url.length() > 512:
		return false
	var pattern := RegEx.create_from_string(r"\A(wss?)://([a-zA-Z0-9.-]+|\[[a-fA-F0-9:]+\])(?::([0-9]{1,5}))?(?:/[a-zA-Z0-9._/-]*)?\z")
	var parts := pattern.search(url)
	if not parts:
		return false
	var port := parts.get_string(3)
	if port and (port.to_int() == 0 or port.to_int() > 65535):
		return false
	# Cleartext is for a local relay or a local test proxy only.
	return parts.get_string(1) == "wss" or parts.get_string(2) in ["127.0.0.1", "localhost", "[::1]"]

func open(url: String, version: String, code := "") -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_url = url
	_version = version
	_code = code.to_upper().replace(" ", "").replace("-", "")
	if not _valid_endpoint(_url):
		_finish("url")
		return
	if not code.is_empty() and (_code.length() != 10 or not Array(_code.split("")).all(func(c): return c in "ABCDEFGHJKLMNPQRSTUVWXYZ23456789")):
		_finish("invalid")
		return
	_connect_socket()

func _connect_socket() -> void:
	_packet_budget = BURST
	_socket = WebSocketPeer.new()
	_socket.inbound_buffer_size = 2 * MAX_DATA
	_socket.outbound_buffer_size = 2 * MAX_DATA
	_hello_sent = false
	_lock_sent = false
	_hello_deadline = Time.get_ticks_msec() + HELLO_MS
	if _socket.connect_to_url(_url) != OK:
		_lost()

func _lost() -> void:
	if _socket:
		_socket.close(-1)
		_socket = null
	online = false
	if _leaving or id == 0:
		_finish("connection")
		return
	var now := Time.get_ticks_msec()
	_retry_at = now + _retry_delay
	_retry_delay = mini(3000, _retry_delay * 2)
	if not _expires:
		_expires = now + _grace_ms
		if not _closing:
			interrupted.emit(0, true)

func interrupt_for_test() -> void:
	if online:
		_lost()

func close() -> void:
	if _finished or _closing:
		return
	# The game can drop its reference now. Keep polling long enough for the
	# relay to accept final checkpoint messages before relinquishing the seat.
	_closing = Time.get_ticks_msec() + DRAIN_MS
	if id == 0:
		_finish()

func _finish(reason := "") -> void:
	if _finished:
		return
	_finished = true
	online = false
	if _socket:
		_socket.close(-1)
		_socket = null
	_token = ""
	if reason and not _closing:
		failed.emit(reason)
	queue_free()

func disconnect_peer(peer_id: int) -> void:
	if id == 1 and peer_id > 1 and not _departed.has(peer_id):
		_kicks[peer_id] = false

func send(peer_id: int, kind: String, data: Array, ephemeral := false) -> void:
	if _finished or _closing or id == 0 or _departed.has(peer_id):
		return
	if ephemeral and (not online or _packet_budget < 60 or _socket.get_current_outbound_buffered_amount() > MAX_CURSOR):
		return
	var encoded := Marshalls.raw_to_base64(var_to_bytes([kind, data]))
	if ephemeral:
		if encoded.length() <= MAX_CURSOR:
			_packet_budget -= 1
			_socket.send_text(JSON.stringify(["cursor", peer_id, encoded]))
		return
	if encoded.length() > MAX_DATA:
		_finish("size")
		return
	var frame := JSON.stringify(["data", _acked + _outbox.size() + 1, peer_id, encoded])
	if _outbox.size() >= MAX_PACKETS or _bytes + frame.length() > MAX_BACKLOG:
		_finish("queue")
		return
	_outbox.append(frame)
	_bytes += frame.length()

func _process(_delta: float) -> void:
	if _finished or _url.is_empty():
		return
	var now := Time.get_ticks_msec()
	# Wall time reveals stalls even when the engine clamps frame delta.
	if online and _last_poll and now - _last_poll >= 2000:
		print("Co-op [%d ms] local polling paused for %d ms" % [now, now - _last_poll])
	_last_poll = now
	if _closing and now >= _closing:
		_finish()
		return
	if _expires and now >= _expires:
		_finish("expired")
		return
	if not _socket:
		if now >= _retry_at:
			_connect_socket()
		return
	_socket.poll()
	if _socket.get_ready_state() == WebSocketPeer.STATE_CLOSED:
		if _socket.get_close_code() == 1008:
			_finish(_socket.get_close_reason() if _socket.get_close_reason() else "invalid")
		else:
			_lost()
		return
	if _leaving:
		return
	if (not online and now >= _hello_deadline) or (online and now - _last_read >= SILENCE_MS):
		if online:
			print("Co-op [%d ms] no relay messages for %d ms" % [now, now - _last_read])
		_lost()
		return
	if _socket.get_ready_state() != WebSocketPeer.STATE_OPEN:
		return
	if not _hello_sent:
		_socket.set_no_delay(true)
		var hello := ["host", _version] if _code.is_empty() else ["join", _version, _code]
		if id:
			hello = ["resume", _version, _code, _token, _processed]
		_hello_sent = _write(JSON.stringify(hello))
		return
	while _socket and _socket.get_available_packet_count():
		var packet := _socket.get_packet()
		if not _socket.was_string_packet() or packet.size() > MAX_DATA + 128:
			_finish("invalid")
			return
		_last_read = now
		_handle(JSON.parse_string(packet.get_string_from_utf8()))
	if online:
		_flush(now)

func _write(frame: String) -> bool:
	if _packet_budget < 1:
		return false
	_packet_budget -= 1
	if _socket.send_text(frame) == OK:
		return true
	_lost()
	return false

func _flush(now: int) -> void:
	_packet_budget = minf(BURST, _packet_budget + (now - _refilled) * 0.25)
	_refilled = now
	if _ack_due:
		if not _write(JSON.stringify(["ack", _processed])):
			return
		_ack_due = false
	if id == 1 and refuse_new_connections and not _lock_sent:
		if not _write('["lock"]'):
			return
		_lock_sent = true
	for target in _kicks:
		if not _kicks[target]:
			if not _write(JSON.stringify(["kick", target])):
				return
			_kicks[target] = true
	if now >= _next_ping:
		if not _write('["ping"]'):
			return
		_next_ping = now + PING_MS
	# Leave room for control traffic and avoid blocking a whole frame on replay.
	while _sent - _acked < mini(IN_FLIGHT, _outbox.size()):
		if _socket.get_current_outbound_buffered_amount() > MAX_DATA - 1024:
			return
		if not _write(_outbox[_sent - _acked]):
			return
		_sent += 1
	if _closing and _outbox.is_empty():
		_leaving = _write('["leave"]')

func _sequence(value: Variant) -> bool:
	return (value is float or value is int) and value >= 0 and value <= 9007199254740991 and value == int(value)

func _ack(value: Variant) -> bool:
	if not _sequence(value) or value < _acked or value > _sent:
		return false
	while _acked < value:
		_bytes -= _outbox.pop_front().length()
		_acked += 1
	return true

func _handle(frame: Variant) -> void:
	if not frame is Array or frame.is_empty():
		_finish("invalid")
		return
	if frame[0] == "error" and frame.size() == 2 and frame[1] is String:
		_finish(frame[1])
		return
	if not online:
		_welcome(frame)
		return
	match frame[0]:
		"pong":
			pass
		"ack":
			if frame.size() != 2 or not _ack(frame[1]):
				_finish("invalid")
		"away", "back", "left":
			if frame.size() != 2 or not _sequence(frame[1]):
				_finish("invalid")
				return
			var who := int(frame[1])
			if _closing or _departed.has(who):
				return
			if frame[0] == "left":
				var was_away := _away.erase(who)
				_kicks.erase(who)
				_departed[who] = true
				if id == 1:
					left.emit(who)
				elif was_away:
					interrupted.emit(who, false)
			else:
				var away: bool = frame[0] == "away"
				if away != _away.has(who):
					if away:
						_away[who] = true
					else:
						_away.erase(who)
					interrupted.emit(who, away)
		"data":
			if frame.size() != 4 or not _sequence(frame[1]) or frame[1] > _processed + 1:
				_finish("invalid")
				return
			_ack_due = true
			if frame[1] == _processed + 1:
				_processed += 1
				_deliver(frame[2], frame[3], false)
		"cursor":
			if frame.size() == 3:
				_deliver(frame[1], frame[2], true)
		_:
			_finish("invalid")

func _welcome(frame: Array) -> void:
	if frame.size() != 6 or frame[0] != "welcome" or not frame[1] is String or not _sequence(frame[2]) or not frame[3] is String or not _sequence(frame[5]) or not _ack(frame[4]):
		_finish("invalid")
		return
	var resumed := id != 0
	if frame[1].length() != 10 or (_code and _code != frame[1]) or frame[2] < 1 or (resumed and id != frame[2]) or frame[3].is_empty():
		_finish("invalid")
		return
	_code = frame[1]
	id = int(frame[2])
	_token = frame[3]
	_grace_ms = int(frame[5]) * 1000
	_expires = 0
	_retry_delay = 250
	_next_ping = Time.get_ticks_msec() + PING_MS
	_sent = _acked
	_ack_due = false
	for target in _kicks:
		_kicks[target] = false
	online = true
	if _closing:
		return
	if resumed:
		# Relay follows welcome with the complete current absence list.
		for who in _away:
			interrupted.emit(who, false)
		_away.clear()
		interrupted.emit(0, false)
	else:
		opened.emit(_code)

func _deliver(source: Variant, encoded: Variant, ephemeral: bool) -> void:
	if _closing or not _sequence(source) or not encoded is String:
		return
	var sender := int(source)
	if (sender <= 1 if id == 1 else sender != 1) or _departed.has(sender) or _kicks.has(sender):
		return
	if encoded.length() > (MAX_CURSOR if ephemeral else MAX_DATA):
		return
	# Never deserialize objects or call methods by the name supplied on the wire.
	var body = bytes_to_var(Marshalls.base64_to_raw(encoded))
	if body is Array and body.size() == 2 and body[0] is String and body[1] is Array:
		if ephemeral != (body[0] in ["_pointer", "_hand", "_aim"]):
			return
		received.emit(sender, body[0], body[1])
	elif id == 1:
		disconnect_peer(sender)
	else:
		_finish("invalid")
