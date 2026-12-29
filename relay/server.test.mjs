import assert from 'node:assert/strict'
import { execFileSync } from 'node:child_process'
import { once, on } from 'node:events'
import { mkdtempSync, readFileSync, rmSync } from 'node:fs'
import { createConnection } from 'node:net'
import { tmpdir } from 'node:os'
import { join } from 'node:path'
import { setTimeout as sleep } from 'node:timers/promises'
import { createServer as createTLSServer } from 'node:tls'
import { test } from 'node:test'
import { WebSocket } from 'ws'
import { createRelay } from './server.mjs'

const version = 'build 1'
const data = n => Buffer.from('packet-' + n).toString('base64')

async function fixture(t, options = {}) {
  const { server, close } = createRelay(options)
  t.after(close)
  server.listen(0, '127.0.0.1')
  await once(server, 'listening')
  const url = 'ws://127.0.0.1:' + server.address().port
  async function connect({ endpoint = url, path = '/v1', ...opts } = {}) {
    const ws = new WebSocket(endpoint + path, opts)
    const closed = new Promise(resolve => ws.once('close', resolve))
    await once(ws, 'open')
    const stream = on(ws, 'message', { close: ['close'] })
    ws.on('message', raw => {
      if (!opts.linger && raw.toString().startsWith('["error",')) ws.close()
    })
    const send = (...args) => ws.send(JSON.stringify(args))
    const read = async () => {
      const { value, done } = await stream.next()
      assert.equal(done, false, 'socket closed before expected message')
      return JSON.parse(value[0].toString())
    }
    const expect = async (...args) => assert.deepEqual(await read(), args)
    return { ws, closed, send, read, expect }
  }
  async function enter(code, prior, ack = 0, opts) {
    const client = await connect(opts)
    if (prior) client.send('resume', version, code, prior.token, ack)
    else if (code) client.send('join', version, code)
    else client.send('host', version)
    const [type, room, id, token, count, grace] = await client.read()
    assert.equal(type, 'welcome')
    assert.match(room, /^[A-HJ-NP-Z2-9]{10}$/)
    assert.match(token, /^[A-Za-z0-9_-]{43}$/)
    assert.equal(grace, options.graceSeconds ?? 45)
    if (!code) assert.equal(id, 1)
    else assert.equal(room, code)
    if (prior) {
      assert.equal(id, prior.id)
      assert.equal(token, prior.token)
    } else assert.equal(count, 0)
    return { ...client, code: room, id, token, count }
  }
  const resume = (prior, ack) => enter(prior.code, prior, ack)
  async function reject(reason, ...hello) {
    const client = await connect()
    client.send(...hello)
    await client.expect('error', reason)
    await client.closed
  }
  return { connect, enter, reject, resume, url }
}

test('a temporary relay only opens one room via its private path', async t => {
  const path = '/host/test-secret'
  const { enter, reject, connect } = await fixture(t, { hostPath: path, maxRooms: 1 })
  await reject('locked', 'host', version)
  const host = await enter(null, null, 0, { path })
  for (let id = 2; id <= 4; id++) assert.equal((await enter(host.code)).id, id)
  await reject('full', 'join', version, host.code)
  const second = await connect({path})
  second.send('host', version)
  await second.expect('error', 'busy')
})

test('private rooms authorize only the host to kick, lock, and close', async t => {
  const { enter, reject, resume } = await fixture(t)
  const host = await enter()
  const { code } = host
  await reject('missing', 'join', version, 'AAAAAAAAAA' === code ? 'BBBBBBBBBB' : 'AAAAAAAAAA')
  await reject('version', 'join', 'other', code)
  await reject('expired', 'resume', version, code, 'bad-token', 0)
  const a = await enter(code)
  const b = await enter(code)
  const c = await enter(code)
  assert.deepEqual([a.id, b.id, c.id], [2, 3, 4])
  assert.equal(new Set([host.token, a.token, b.token, c.token]).size, 4)
  await reject('full', 'join', version, code)
  host.send('kick', a.id)
  await a.expect('error', 'closed')
  await host.expect('left', a.id)
  await b.expect('left', a.id)
  host.send('kick', a.id)
  await reject('expired', 'resume', version, code, a.token, 0)
  const replacement = await enter(code)
  assert.equal(replacement.id, 5)
  host.send('lock')
  host.send('lock')
  host.send('ping')
  await host.expect('pong')
  c.send('leave')
  await host.expect('left', c.id)
  await replacement.expect('left', c.id)
  await reject('locked', 'join', version, code)
  b.ws.terminate()
  await host.expect('away', b.id)
  const back = await resume(b)
  await host.expect('back', b.id)
  host.send('leave')
  await back.expect('error', 'closed')
  await replacement.expect('away', b.id)
  await replacement.expect('back', b.id)
  await replacement.expect('error', 'closed')
  await reject('missing', 'join', version, code)
})

test('replay across guest and host disconnects, duplicate data, lost ACKs and cursor loss', async t => {
  const { enter, resume, reject } = await fixture(t)
  const host = await enter()
  const guest = await enter(host.code)
  host.send('data', 1, 2, data(1))
  host.send('data', 1, 2, data(1))
  await host.expect('ack', 1)
  await host.expect('ack', 1)
  await guest.expect('data', 1, 1, data(1))
  guest.send('cursor', 1, data(2))
  guest.send('data', 1, 1, data(3))
  await host.expect('cursor', 2, data(2))
  await host.expect('data', 1, 2, data(3))
  await guest.expect('ack', 1)
  guest.ws.terminate()
  await host.expect('away', 2)
  host.send('cursor', 2, data(4))
  host.send('data', 2, 2, data(5))
  host.send('data', 3, 2, data(6))
  await host.expect('ack', 2)
  await host.expect('ack', 3)
  const g2 = await resume(guest, 1)
  assert.equal(g2.count, 1)
  await host.expect('back', 2)
  await g2.expect('data', 2, 1, data(5))
  await g2.expect('data', 3, 1, data(6))
  g2.send('ack', 3)
  g2.send('ack', 2)
  g2.send('ping')
  await g2.expect('pong')
  await reject('invalid', 'resume', version, g2.code, g2.token, 2)
  await reject('invalid', 'resume', version, g2.code, g2.token, 4)
  host.ws.terminate()
  await g2.expect('away', 1)
  await reject('busy', 'join', version, host.code)
  g2.send('data', 1, 1, data(3))
  g2.send('data', 2, 1, data(7))
  await g2.expect('ack', 1)
  await g2.expect('ack', 2)
  g2.send('leave')
  await g2.closed
  const h2 = await resume(host, 0)
  assert.equal(h2.count, 3)
  await h2.expect('data', 1, 2, data(3))
  await h2.expect('data', 2, 2, data(7))
  await h2.expect('left', 2)
  h2.send('data', 4, 2, data(8))
  await h2.expect('ack', 4)
  const g3 = await enter(host.code)
  g3.send('data', 1, 1, data(9))
  await h2.expect('data', 3, 3, data(9))
  const h3 = await resume(h2, 3)
  await h2.closed
  h3.send('ping')
  await h3.expect('pong')
})

test('absences reported on welcome and expired seats removed, including while host disconnected', {timeout: 5000}, async t => {
  const { enter, resume, reject } = await fixture(t, { graceSeconds: 0.6 })
  const host = await enter()
  const guest = await enter(host.code)
  const other = await enter(host.code)
  guest.send('data', 1, 1, data(1))
  await host.expect('data', 1, guest.id, data(1))
  guest.ws.terminate()
  await host.expect('away', guest.id)
  await other.expect('away', guest.id)
  const g = await enter(host.code)
  await g.expect('away', guest.id)
  await sleep(300)
  host.ws.terminate()
  await other.expect('away', 1)
  await other.expect('left', guest.id)
  await reject('expired', 'resume', version, guest.code, guest.token, 0)
  const resumed = await resume(host, 0)
  await resumed.expect('data', 1, guest.id, data(1))
  await resumed.expect('left', guest.id)
  await other.expect('back', 1)
  resumed.ws.terminate()
  await other.expect('away', 1)
  await other.expect('error', 'closed')
  await reject('missing', 'resume', version, host.code, host.token, 1)
})

test('guest cannot relay directly to a peer, send invalid sequences or control room state', async t => {
  const { enter, resume } = await fixture(t)
  const host = await enter()
  const victim = await enter(host.code)
  let guest = await enter(host.code)
  for (const frame of [
    ['kick', victim.id], ['lock'], ['ack', 1], ['data', 2, 1, data(1)], ['data', 1.5, 1, data(1)],
    ['data', 1, victim.id, data(1)], ['cursor', victim.id, data(1)],
    ['cursor', 1, 'A'.repeat(4100)], ['data', 1, 1, '!!!!'], ['data', 1, 1, 'A'.repeat(524292)]
  ]) {
    guest.send(...frame)
    await guest.expect('error', 'invalid')
    await host.expect('away', guest.id)
    await victim.expect('away', guest.id)
    guest = await resume(guest)
    await host.expect('back', guest.id)
    await victim.expect('back', guest.id)
  }
  const max = 'A'.repeat(524288)
  guest.send('data', 1, 1, max)
  await host.expect('data', 1, guest.id, max)
  await guest.expect('ack', 1)
  const replacement = await enter(host.code)
  assert.equal(replacement.id, 4)
})

test('reject malformed handshakes and oversized WebSocket frames', async t => {
  const { connect, reject } = await fixture(t)
  for (const raw of ['[', '{}', 'null', '"host"', Buffer.from('["host","ok"]')]) {
    const c = await connect()
    c.ws.send(raw)
    await c.expect('error', 'invalid')
  }
  await reject('invalid', 'host', '')
  await reject('invalid', 'host', 1)
  await reject('invalid', 'resume', version)
  const c = await connect()
  c.ws.send('A'.repeat(600000))
  await c.closed
})

test('health, endpoint, origin restrictions and connection throttling', async t => {
  const { url, connect } = await fixture(t, { upgradeBurst: 1 })
  const http = url.replace('ws:', 'http:')
  const health = await fetch(http + '/healthz')
  assert.equal(health.status, 200)
  assert.equal(await health.text(), 'ok\n')
  assert.equal((await fetch(http + '/v1')).status, 404)
  await assert.rejects(connect({ origin: 'https://example.org' }), /403/)
  await assert.rejects(once(new WebSocket(url + '/v2'), 'open'), /403/)
  await connect()
  await assert.rejects(connect(), /429/)
})

test('trusted proxy only accepts valid individual upstream addresses', async t => {
  const { connect } = await fixture(t, { trustProxy: true, upgradeBurst: 1 })
  await assert.rejects(connect(), /403/)
  const address = ip => connect({ headers: { 'X-Real-IP': ip } })
  await assert.rejects(address('bad'), /403/)
  await address('192.0.2.1')
  await address('2001:db8::1')
  await assert.rejects(address('192.0.2.1'), /429/)
})

test('room cap, message flood and slow receivers are bounded', async t => {
  const { enter, reject } = await fixture(t, { maxRooms: 1, queueBytes: 128, messageBurst: 5 })
  const host = await enter()
  await reject('busy', 'host', version)
  const guest = await enter(host.code)
  host.send('data', 1, guest.id, 'A'.repeat(128))
  await guest.expect('error', 'busy')
  await host.expect('left', guest.id)
  await host.expect('ack', 1)
  const spammer = await enter(host.code)
  for (let i = 0; i < 100; i++) spammer.send('cursor', 1, data(i))
  await spammer.expect('error', 'busy')
})

test('terminal error is readable before close and prevents further routing', async t => {
  const { enter, connect } = await fixture(t)
  const host = await enter()
  const guest = await connect({ linger: true })
  guest.send('join', version, host.code)
  assert.equal((await guest.read())[0], 'welcome')
  host.send('data', 1, 2, data(1))
  host.send('leave')
  await sleep(100)
  assert.equal(guest.ws.readyState, WebSocket.OPEN)
  await guest.expect('data', 1, 1, data(1))
  await guest.expect('error', 'closed')
  guest.send('host', version)
  guest.send('ping')
  await sleep(50)
  guest.ws.close()
  await guest.closed
  await assert.rejects(guest.read(), /socket closed/)
})

test('dead sockets removed by handshake and WebSocket heartbeat timeouts', {timeout: 2000}, async t => {
  const { connect } = await fixture(t, { handshakeMs: 80, heartbeatMs: 50 })
  const idle = await connect()
  const halfOpen = await connect({ autoPong: false })
  halfOpen.send('host', version)
  assert.equal((await halfOpen.read())[0], 'welcome')
  await idle.closed
  await halfOpen.closed
})

test('240 two- to four-seat sessions, independent rooms and socket takeovers', {timeout: 30000}, async t => {
  const { enter, resume } = await fixture(t, { upgradeBurst: 2000 })
  async function session(index) {
    const host = await enter()
    const guests = await Promise.all(Array.from({length: 1 + index % 3}, () => enter(host.code)))
    for (let seq = 1; seq <= guests.length; seq++) {
      const guest = guests[seq - 1]
      const text = data(index + '-' + seq)
      guest.send('data', 1, 1, text)
      await host.expect('data', seq, guest.id, text)
      await guest.expect('ack', 1)
      host.send('ack', seq)
      host.send('data', seq, guest.id, text)
      await host.expect('ack', seq)
      await guest.expect('data', 1, 1, text)
    }
    const h = await resume(host, guests.length)
    assert.equal(h.count, guests.length)
    h.send('leave')
    for (const guest of guests) {
      await guest.expect('back', 1)
      await guest.expect('error', 'closed')
      await guest.closed
    }
    await h.closed
  }
  for (let i = 0; i < 240; i += 8) {
    await Promise.all(Array.from({length: 8}, (_, j) => session(i + j)))
  }
})

test('WSS through a TLS terminator validates the certificate and resumes delivery', {timeout: 10000}, async t => {
  const { url, enter, connect } = await fixture(t)
  const dir = mkdtempSync(join(tmpdir(), 'lion-slayer-wss-'))
  t.after(() => rmSync(dir, { recursive: true, force: true }))
  execFileSync('openssl', [
    'req', '-x509', '-newkey', 'rsa:2048', '-nodes', '-days', '1', '-subj', '/CN=localhost',
    '-addext', 'subjectAltName=IP:127.0.0.1', '-keyout', 'key.pem', '-out', 'cert.pem'
  ], { cwd: dir, stdio: 'ignore' })
  const key = readFileSync(join(dir, 'key.pem'))
  const cert = readFileSync(join(dir, 'cert.pem'))
  const proxy = createTLSServer({ key, cert }, client => {
    const upstream = createConnection(Number(new URL(url).port), '127.0.0.1')
    upstream.on('error', () => client.destroy())
    client.on('error', () => upstream.destroy())
    client.pipe(upstream).pipe(client)
  })
  t.after(() => proxy.close())
  proxy.listen(0, '127.0.0.1')
  await once(proxy, 'listening')
  const endpoint = 'wss://127.0.0.1:' + proxy.address().port
  await assert.rejects(connect({ endpoint }), /self.signed/i)
  const opts = { endpoint, ca: cert }
  const host = await enter(undefined, undefined, 0, opts)
  const guest = await enter(host.code, undefined, 0, opts)
  guest.ws.terminate()
  await host.expect('away', 2)
  host.send('data', 1, 2, data(1))
  await host.expect('ack', 1)
  const resumed = await enter(host.code, guest, 0, opts)
  await resumed.expect('data', 1, 1, data(1))
  await host.expect('back', 2)
  host.send('leave')
  await resumed.expect('error', 'closed')
  await resumed.closed
})

test('the full client outbox fits in a reconnect burst and cannot exceed the queue limit', async t => {
  const { enter, resume } = await fixture(t)
  const host = await enter()
  const guest = await enter(host.code)
  guest.ws.terminate()
  await host.expect('away', 2)
  for (let seq = 1; seq <= 2048; seq++) host.send('data', seq, 2, data(seq))
  for (let seq = 1; seq <= 2048; seq++) await host.expect('ack', seq)
  const g = await resume(guest)
  await host.expect('back', 2)
  for (let seq = 1; seq <= 2048; seq++) await g.expect('data', seq, 1, data(seq))
  host.send('data', 2049, 2, data(2049))
  await g.expect('error', 'busy')
  await host.expect('left', 2)
  await host.expect('ack', 2049)
})

test('guest IDs cannot be reused or accumulate unbounded departure markers', async t => {
  const { enter, reject, resume } = await fixture(t, { upgradeBurst: 200 })
  const host = await enter()
  for (let id = 2; id <= 128; id++) {
    const guest = await enter(host.code)
    assert.equal(guest.id, id)
    guest.send('leave')
    await host.expect('left', id)
  }
  await reject('locked', 'join', version, host.code)
  const h = await resume(host)
  for (let id = 2; id <= 128; id++) await h.expect('left', id)
  h.send('ping')
  await h.expect('pong')
})

test('aggregate capacity recovers after ACK, kick and room shutdown', async t => {
  const { enter, connect } = await fixture(t, { totalQueueBytes: 100, maxConnections: 3 })
  const host = await enter()
  const a = await enter(host.code)
  const b = await enter(host.code)
  await assert.rejects(connect(), /429/)
  const payload = 'A'.repeat(64)
  host.send('data', 1, a.id, payload)
  await a.expect('data', 1, 1, payload)
  a.send('ack', 1)
  a.send('ping')
  await a.expect('pong')
  host.send('data', 2, a.id, payload)
  await a.expect('data', 2, 1, payload)
  host.send('data', 3, b.id, payload)
  await b.expect('error', 'busy')
  await b.closed
  host.send('kick', a.id)
  await a.expect('left', b.id)
  await a.expect('error', 'closed')
  await a.closed
  const replacement = await enter(host.code)
  host.send('data', 4, replacement.id, payload)
  await replacement.expect('data', 1, 1, payload)
  host.send('leave')
  await replacement.closed
  await host.closed
  const next = await enter()
  const guest = await enter(next.code)
  next.send('data', 1, guest.id, payload)
  await guest.expect('data', 1, 1, payload)
})
