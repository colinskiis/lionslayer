"""Offline Mac one-click regression. Simulate only Cloudflare's public edge."""
import argparse
from pathlib import Path
import os
import select
import shutil
import socket
import subprocess
import sys
import tempfile
import time
from unittest.mock import patch

import verify_coop
from verify_coop import ROOT, prepare


def offline_project(path, *args):
    prepare(path, *args)
    # Keep the real invite, parser, process pipes, relay, reconnect and cleanup.
    # Route the disposable guest's WebSocket over loopback rather than public DNS.
    script = path / "scripts/coop/OnlineLink.gd"
    old = "if _socket.connect_to_url(_url) != OK:"
    new = '''var endpoint := _url
	var tls: TLSOptions
	if _url.begins_with("wss://test-"):
		endpoint = "wss://127.0.0.1:" + _url.trim_prefix("wss://test-").get_slice(".", 0) + "/v1"
		var cert := X509Certificate.new()
		assert(cert.load(OS.get_environment("LS_TEST_BIN").path_join("cert.pem")) == OK)
		tls = TLSOptions.client(cert)
	if _socket.connect_to_url(endpoint, tls) != OK:'''
    assert old in script.read_text()
    script.write_text(script.read_text().replace(old, new))


def fixture(tmp, package):
    app = tmp / "Test.app"
    binary = app / "Contents/MacOS"
    binary.mkdir(parents=True)
    node = package / "Contents/MacOS/Lion-node"
    (binary / "Lion-node").symlink_to(node.resolve(strict=True))
    dest = app / "Contents/Resources/Online"
    shutil.copytree(package / "Contents/Resources/Online", dest)
    for name in ("host.mjs", "server.mjs"):
        source = ROOT / "relay" / name
        assert (dest / name).read_bytes() == source.read_bytes(), "Restage the helper package first"
    host = dest / "host.mjs"
    host.write_text('''const realFetch = globalThis.fetch
globalThis.fetch = (url, opts) => {
  const match = url.match(/^https:\\/\\/test-([0-9]+)\\.trycloudflare\\.com\\/healthz$/)
  if (!match) throw Error('Unexpected network request')
  return realFetch('https://127.0.0.1:' + match[1] + '/healthz', opts)
}
''' + host.read_text().replace("await sleep(11000)", "await sleep(200)"))
    # A separate TLS terminator on loopback keeps the actual relay and
    # guest TLS negotiation. Trust this temporary cert only in test processes.
    subprocess.run(["openssl", "req", "-x509", "-newkey", "rsa:2048", "-nodes",
                    "-days", "1", "-subj", "/CN=localhost", "-addext",
                    "subjectAltName=IP:127.0.0.1", "-keyout", "key.pem", "-out", "cert.pem"],
                   cwd=binary, check=True, capture_output=True)
    (binary / "edge.mjs").write_text('''
import { createServer } from 'node:tls'
import { connect } from 'node:net'
import { readFileSync } from 'node:fs'
const edge = createServer({key:readFileSync("key.pem"), cert:readFileSync("cert.pem")}, guest => {
  const upstream = connect(Number(process.argv[2]), '127.0.0.1')
  for (const [from, to] of [[guest, upstream], [upstream, guest]]) {
    from.on('error', () => to.destroy())
    from.on('close', () => to.destroy())
    from.on('data', buf => setTimeout(() => { if (!to.destroyed) to.write(buf) }, 65))
  }
})
edge.listen(0, '127.0.0.1', () => {
  console.error('https://test-' + edge.address().port + '.trycloudflare.com')
})
''')
    tunnel = binary / "Lion-tunnel"
    tunnel.write_text('''#!/bin/sh
set -eu
here=$(dirname "$0")
test -z "${TUNNEL_TOKEN:-}"
test -f "$HOME/config.yml"
echo $$ > "$here/pid"
if [ -f "$here/limited" ]; then
    echo 'quick tunnel provisioning failed with status 429' >&2
    exit 1
fi
for arg in "$@"; do url=$arg; done
case "$url" in
  http://127.0.0.1:*) cd "$here"; exec ./Lion-node edge.mjs "${url##*:}" ;;
  *) exit 1 ;;
esac
''')
    tunnel.chmod(0o755)
    return app


def check_parent_exit(app):
    # Simulate an abrupt game exit with its pipe still held by a third
    # process. Only the parent watchdog can release the room in this case.
    binary = app / "Contents/MacOS"
    script = app / "Contents/Resources/Online/host.mjs"
    wrapper = """import subprocess, sys
p = subprocess.Popen(sys.argv[1:])
print(p.pid, flush=True)
sys.stdin.readline()
"""
    with subprocess.Popen([sys.executable, "-c", wrapper, binary / "Lion-node",
                           "--no-addons", script], stdin=subprocess.PIPE,
                          stdout=subprocess.PIPE, bufsize=0) as parent:
        assert select.select([parent.stdout], [], [], 8)[0]
        helper = int(parent.stdout.readline())
        assert select.select([parent.stdout], [], [], 8)[0]
        assert b" wss://test-" in parent.stdout.readline()
        tunnel = int((binary / "pid").read_text())
        parent.kill()
        parent.wait()
        for pid in (helper, tunnel):
            for _ in range(70):
                try:
                    os.kill(pid, 0)
                except ProcessLookupError:
                    break
                time.sleep(.1)
            else:
                raise RuntimeError("A room process outlived its parent")
    print("Parent watchdog cleanup passed")


def main():
    cli = argparse.ArgumentParser(description=__doc__)
    cli.add_argument("app", type=Path)
    cli.add_argument("--shots", type=Path)
    cli.add_argument("--ui-only", action="store_true")
    cli.add_argument("--players", type=int, choices=(2, 3, 4), help="One party size (default all)")
    cli.add_argument("--full", action="store_true", help="Play to the end instead of seven rooms")
    args = cli.parse_args()
    with tempfile.TemporaryDirectory(prefix="lion-quick-") as temp:
        tmp = Path(temp)
        app = fixture(tmp, args.app)
        os.environ["NODE_EXTRA_CA_CERTS"] = str(app / "Contents/MacOS/cert.pem")
        path = tmp / "ui"
        offline_project(path)
        script = path / "scripts/coop/QuickHost.gd"
        script.write_text(script.read_text().replace('OS.get_executable_path().get_base_dir()',
                                                     'OS.get_environment("LS_TEST_BIN")'))
        shutil.copy2(ROOT / "tools/verify_quick_ui.gd", path / "tools")
        flags = ["--headless"]
        if args.shots:
            args.shots.mkdir(parents=True, exist_ok=True)
            flags = ["--resolution", "1280x720", "--audio-driver", "Dummy"]
        # Bind without listening to exercise an unavailable default without contacting the Internet.
        with socket.socket() as offline:
            offline.bind(("127.0.0.1", 0))
            url = f"ws://127.0.0.1:{offline.getsockname()[1]}/v1"
            for preset, marker in (("", "QUICK UI PASS"), (url, "DEFAULT UI PASS")):
                out = subprocess.run(["godot", *flags, "--quit-after", "1800", "--path", path, "--script", "res://tools/verify_quick_ui.gd"],
                                     env=dict(os.environ, LS_RELAY_URL="", LS_TEST_PRESET=preset, LS_TEST_BIN=str(app / "Contents/MacOS"),
                                              TUNNEL_TOKEN="must-not-reach-child",
                                              LS_SHOTS=str(args.shots.resolve()) if args.shots else ""),
                                     timeout=75, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True)
                print(out.stdout)
                out.check_returncode()
                assert "ERROR:" not in out.stdout and marker in out.stdout
        if args.ui_only:
            return
        check_parent_exit(app)
        for count in ([args.players] if args.players else [2, 3, 4]):
            with patch.object(verify_coop, "prepare", offline_project), patch.object(sys, "argv", [
                    "verify_coop.py", "--quick-host", str(app), "--players", str(count),
                    "--campaign", "--rooms", "0" if args.full else "7", "--timeout", "1800" if args.full else "240"]):
                verify_coop.main()
            print(f"One-click loopback passed for {count} players")


if __name__ == "__main__":
    main()
