extends RefCounted

# The bundled helper owns one room and its public tunnel for the lifetime
# of this pipe. Keep the private host endpoint out of UI, logs and invites.
const TIMEOUT_MS := 65000
var process := {}
var closing: Array[int] = []
var deadline := 0
var reply := ""
var invite_url := ""

func _bin() -> String:
	return OS.get_executable_path().get_base_dir()

func _script() -> String:
	return _bin().get_base_dir().path_join("Resources/Online/host.mjs")

func available() -> bool:
	return OS.get_name() == "macOS" and FileAccess.file_exists(_script()) \
		and FileAccess.file_exists(_bin().path_join("Lion-node")) \
		and FileAccess.file_exists(_bin().path_join("Lion-tunnel"))

func start() -> bool:
	if not available() or not process.is_empty(): return false
	process = OS.execute_with_pipe(_bin().path_join("Lion-node"), ["--no-addons", _script()], false)
	if process.is_empty(): return false
	deadline = Time.get_ticks_msec() + TIMEOUT_MS
	return true

# Pipe closure starts graceful shutdown. Reap children asynchronously so
# leaving and immediately hosting again doesn't accumulate zombie processes.
func reap() -> void:
	for i in range(closing.size() - 1, -1, -1):
		if not OS.is_process_running(closing[i]): closing.remove_at(i)

func _running() -> bool:
	if OS.is_process_running(process.pid): return true
	process.pid = 0
	return false

func stop() -> void:
	if not process.is_empty():
		if process.pid: closing.append(process.pid)
		process.stdio.close()
		process.stderr.close()
	process = {}
	reply = ""
	invite_url = ""
	deadline = 0

func poll(now: int) -> String:
	if process.is_empty(): return ""
	if not deadline: return "" if _running() else "failed"
	if now >= deadline: return "failed"
	var pipe: FileAccess = process.stdio
	for i in 256:
		var part := pipe.get_buffer(1)
		if part.is_empty(): break
		if part[0] == 10:
			if reply == "limited": return reply
			var match_url := RegEx.create_from_string(r"^ws://127\.0\.0\.1:[0-9]{1,5}/host/[a-f0-9]{48} wss://[a-z0-9-]+\.trycloudflare\.com/v1$")
			if not match_url.search(reply): return "failed"
			deadline = 0
			invite_url = reply.get_slice(" ", 1)
			var url := reply.get_slice(" ", 0)
			reply = ""
			return url
		if part[0] < 32 or part[0] > 126 or reply.length() >= 255: return "failed"
		reply += char(part[0])
	return "" if _running() else "failed"
