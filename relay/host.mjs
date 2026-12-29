// Private game helper. stdout is a private pipe to Godot, never a log.
// The random host-only path stays on loopback. Invites contain only /v1.
import { spawn } from 'node:child_process'
import { randomBytes } from 'node:crypto'
import { mkdtempSync, rmSync, writeFileSync } from 'node:fs'
import { tmpdir } from 'node:os'
import { join } from 'node:path'
import { createInterface } from 'node:readline'
import { fileURLToPath } from 'node:url'
import { setTimeout as sleep } from 'node:timers/promises'
import { createRelay } from './server.mjs'

const parent = process.ppid
const home = mkdtempSync(join(tmpdir(), 'lion-room-'))
const config = join(home, 'config.yml')
writeFileSync(config, '{}\n', { mode: 0o600 })
const hostPath = '/host/' + randomBytes(24).toString('hex')
const relay = createRelay({ maxRooms: 1, maxConnections: 12, hostPath })
let tunnel
let stopping = false
let attempts = 0
let ready = false
const timeout = setTimeout(() => stop(1), 60000)
const watchdog = setInterval(() => {
  if (process.ppid !== parent || parent === 1) stop()
}, 1000)
process.stdin.on('data', () => stop())
process.stdin.on('end', () => stop())
process.stdin.on('error', () => stop())
process.stdout.on('error', () => stop())
process.on('SIGTERM', () => stop())
process.on('SIGINT', () => stop())
relay.server.on('error', () => stop(1))

function stop(code = 0) {
  if (stopping) return
  stopping = true
  clearInterval(watchdog)
  clearTimeout(timeout)
  if (ready && tunnel) {
    // Let the host flush its final actions, then tell every guest that this
    // was a deliberate exit before taking the WebSocket route offline.
    relay.server.close()
    setTimeout(relay.endRooms, 250)
    setTimeout(() => shutdown(code), 1300)
    return
  }
  shutdown(code)
}

function shutdown(code) {
  relay.close()
  function done() {
    rmSync(home, { recursive: true, force: true })
    process.exit(code)
  }
  if (!tunnel?.pid || tunnel.exitCode !== null || tunnel.signalCode !== null) return done()
  tunnel.once('exit', done)
  tunnel.kill('SIGTERM')
  setTimeout(() => tunnel.kill('SIGKILL'), 1800)
}

async function check(child, host, local) {
  // A premature lookup can cache a negative answer on macOS. Allow time
  // for the freshly provisioned name to propagate before querying it.
  await sleep(11000)
  while (!stopping && child === tunnel) {
    try {
      const res = await fetch('https://' + host + '/healthz', {
        redirect: 'error', signal: AbortSignal.timeout(3500)
      })
      if (res.ok && await res.text() === 'ok\n' && !stopping && child === tunnel) {
        ready = true
        clearTimeout(timeout)
        process.stdout.write('ws://' + local + hostPath + ' wss://' + host + '/v1\n')
        return
      }
      await res.body?.cancel()
    } catch { /* pending registration, DNS or connection */ }
    await sleep(1000)
  }
}

relay.server.listen(0, '127.0.0.1', () => {
  const local = '127.0.0.1:' + relay.server.address().port
  launch(local)
})

function launch(local) {
  attempts++
  let checking = false
  const binary = fileURLToPath(new URL('../../MacOS/Lion-tunnel', import.meta.url))
  // Avoid inheriting Cloudflare account tokens, config or log paths.
  tunnel = spawn(binary, ['tunnel', '--config', config, '--no-autoupdate',
    '--metrics', '127.0.0.1:0', '--grace-period', '1s', '--url', 'http://' + local], {
    env: { HOME: home, TMPDIR: home, PATH: '/usr/bin:/bin' }, cwd: home,
    stdio: ['ignore', 'pipe', 'pipe']
  })
  // Some resolvers cache a negative DNS response longer than the startup
  // budget. Retry with a fresh URL only before an invitation has been issued.
  const child = tunnel
  const retry = setTimeout(() => {
    if (!ready && child === tunnel && !stopping) child.kill('SIGTERM')
  }, 28000)
  child.on('error', () => stop(1))
  child.on('close', () => {
    clearTimeout(retry)
    if (stopping) return
    tunnel = undefined
    if (ready || attempts >= 2) return stop(1)
    setTimeout(() => { if (!stopping) launch(local) }, 500)
  })
  for (const input of [tunnel.stdout, tunnel.stderr]) {
    createInterface({ input }).on('line', line => {
      if (!ready && child === tunnel && !stopping && /provisioning failed with status 429/i.test(line)) {
        process.stdout.write('limited\n')
        stop(1)
        return
      }
      const match = line.match(/https:\/\/([a-z0-9-]+\.trycloudflare\.com)(?:\s|$)/)
      if (!checking && match) {
        checking = true
        check(child, match[1], local)
      }
    })
  }
}
