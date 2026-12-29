import { randomBytes, randomInt } from 'node:crypto'
import { createServer } from 'node:http'
import { isIP } from 'node:net'
import { pathToFileURL } from 'node:url'
import { WebSocket, WebSocketServer } from 'ws'

const MiB = 1024 * 1024
const MAX_DATA = 512 * 1024
const ALPHABET = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789'

function roomCode() {
  return Array.from({ length: 10 }, () => ALPHABET[randomInt(ALPHABET.length)]).join('')
}

function bucket(capacity, perSecond) {
  let tokens = capacity
  let last = performance.now()
  return (cost = 1) => {
    const now = performance.now()
    tokens = Math.min(capacity, tokens + (now - last) * perSecond / 1000)
    last = now
    if (tokens < cost) return false
    tokens -= cost
    return true
  }
}

function payloadValid(text, limit) {
  return typeof text === 'string' && text.length <= limit &&
    text.length % 4 === 0 && /^[A-Za-z0-9+/]+={0,2}$/.test(text)
}

function send(ws, message) {
  if (ws?.readyState !== WebSocket.OPEN || ws.terminal) return
  if (ws.bufferedAmount > 8 * MiB) return ws.terminate()
  ws.send(typeof message === 'string' ? message : JSON.stringify(message))
}

function reject(ws, reason = 'invalid') {
  if (ws?.readyState !== WebSocket.OPEN || ws.terminal) return
  send(ws, ['error', reason])
  // Godot drops unread packets when a close frame arrives in the same poll.
  // Give it time to process final checkpoint data and close its own socket.
  ws.terminal = setTimeout(() => ws.close(1008, reason), 3000)
}

export function createRelay({
  hostPath = null,
  graceSeconds = 45, maxRooms = 128, maxConnections = 256, trustProxy = false,
  // A reconnect can flush an entire 2048-message client backlog in one frame.
  upgradeBurst = 120, messageBurst = 2304, queueBytes = 8 * MiB,
  totalQueueBytes = 64 * MiB, heartbeatMs = 10000, handshakeMs = 8000
} = {}) {
  const rooms = new Map()
  const ips = new Map()
  let pendingBytes = 0
  const wss = new WebSocketServer({
    noServer: true, maxPayload: MAX_DATA + 64, maxFragments: 1024, maxBufferedChunks: 8192,
    perMessageDeflate: false, closeTimeout: 2000
  })
  const server = createServer({ headersTimeout: 10000, requestTimeout: 15000 }, (req, res) => {
    if (req.method === 'GET' && req.url === '/healthz') {
      res.writeHead(200, { 'Content-Type': 'text/plain', 'Cache-Control': 'no-store' }).end('ok\n')
    } else {
      res.writeHead(404).end()
    }
  })
  server.maxConnections = maxConnections + 64
  server.on('upgrade', (req, socket, head) => {
    const ip = trustProxy ? req.headers['x-real-ip'] : socket.remoteAddress
    function deny(status) {
      socket.end('HTTP/1.1 ' + status + '\r\nConnection: close\r\n\r\n', () => socket.destroy())
    }
    if ((req.url !== '/v1' && req.url !== hostPath) || !isIP(ip) || req.headers.origin) return deny('403 Forbidden')
    if (wss.clients.size >= maxConnections) return deny('429 Too Many Requests')
    if (!ips.has(ip) && ips.size < 4096) {
      ips.set(ip, { accept: bucket(upgradeBurst, 2) })
    }
    const limit = ips.get(ip)
    if (!limit?.accept()) return deny('429 Too Many Requests')
    limit.last = performance.now()
    wss.handleUpgrade(req, socket, head, ws => connect(ws, !hostPath || req.url === hostPath))
  })

  function notify(seat, type) {
    for (const other of seat.room.seats.values()) {
      if (other !== seat) send(other.ws, [type, seat.id])
    }
  }

  function remove(seat, reason = 'closed') {
    const { room, id } = seat
    if (!room.seats.delete(id)) return
    clearTimeout(seat.expiry)
    pendingBytes -= seat.bytes
    seat.queue = []
    reject(seat.ws, reason)
    seat.ws = null
    if (id === 1) {
      rooms.delete(room.code)
      for (const guest of room.seats.values()) remove(guest, 'closed')
    } else {
      // Keep departures ordered after the guest's last packet during a host outage.
      // A later data ACK proves the host has seen this marker. Replays are idempotent.
      const host = room.seats.get(1)
      if (host) {
        const wire = JSON.stringify(['left', id])
        // At most one marker per guest ID, bounded by the room's lifetime ID cap.
        host.queue.push({ seq: host.sent, marker: true, wire })
        for (const other of room.seats.values()) send(other.ws, wire)
      }
    }
  }

  function acknowledge(seat, seq) {
    seat.acked = Math.max(seq, seat.acked)
    while (seat.queue.length) {
      const item = seat.queue[0]
      if (item.seq > seq || (item.marker && item.seq === seq)) break
      if (!item.marker) {
        seat.bytes -= item.wire.length
        pendingBytes -= item.wire.length
      }
      seat.queue.shift()
    }
  }

  function enter(ws, msg) {
    const [action, version, code, token, ack] = msg
    if (typeof version !== 'string' || !version.length || version.length > 128) return reject(ws)
    let room = rooms.get(code)
    let seat
    if (action === 'host' && msg.length === 2) {
      if (rooms.size >= maxRooms) return reject(ws, 'busy')
      let key
      do { key = roomCode() } while (rooms.has(key))
      room = { code: key, version, seats: new Map(), nextId: 1, locked: false }
      rooms.set(key, room)
    } else if ((action === 'join' && msg.length === 3) || (action === 'resume' && msg.length === 5)) {
      if (!room) return reject(ws, 'missing')
      if (version !== room.version) return reject(ws, 'version')
      if (action === 'join') {
        if (room.locked || room.nextId > 128) return reject(ws, 'locked')
        if (room.seats.size >= 4) return reject(ws, 'full')
        if (!room.seats.get(1).ws) return reject(ws, 'busy')
      } else {
        seat = Array.from(room.seats.values()).find(s => s.token === token)
        if (!seat) return reject(ws, 'expired')
        if (!Number.isSafeInteger(ack) || ack < seat.acked || ack > seat.sent) return reject(ws)
        acknowledge(seat, ack)
        clearTimeout(seat.expiry)
        seat.ws?.terminate()
      }
    } else return reject(ws)

    if (!seat) {
      seat = {
        room, id: room.nextId++, token: randomBytes(32).toString('base64url'),
        sent: 0, acked: 0, received: 0, queue: [], bytes: 0
      }
      room.seats.set(seat.id, seat)
    }
    seat.ws = ws
    send(ws, ['welcome', room.code, seat.id, seat.token, seat.received, graceSeconds])
    for (const item of seat.queue) send(ws, item.wire)
    for (const other of room.seats.values()) {
      if (!other.ws) send(ws, ['away', other.id])
    }
    if (action === 'resume') notify(seat, 'back')
    return seat
  }

  function route(seat, msg) {
    const { room, id, ws } = seat
    const [action, arg] = msg
    if (action === 'ping' && msg.length === 1) return send(ws, ['pong'])
    if (action === 'leave' && msg.length === 1) {
      ws.close(1000)
      return remove(seat)
    }
    if (action === 'lock' && id === 1 && msg.length === 1) {
      room.locked = true
      return
    }
    if (action === 'kick' && id === 1 && msg.length === 2 && Number.isSafeInteger(arg) && arg > 1) {
      if (room.seats.has(arg)) remove(room.seats.get(arg))
      return
    }
    if (action === 'ack' && msg.length === 2 && Number.isSafeInteger(arg) && arg >= 0 && arg <= seat.sent) {
      return acknowledge(seat, arg)
    }

    const reliable = action === 'data' && msg.length === 4
    if (!reliable && !(action === 'cursor' && msg.length === 3)) return reject(ws)
    const target = msg.at(-2)
    const payload = msg.at(-1)
    // Never accept a client-supplied sender or route directly between guests.
    if (!Number.isSafeInteger(target) || (id === 1 ? target < 2 : target !== 1) ||
        !payloadValid(payload, reliable ? MAX_DATA : 4096)) return reject(ws)
    const dest = room.seats.get(target)
    if (!reliable) {
      if (dest?.ws && dest.ws.bufferedAmount < 65536) send(dest.ws, ['cursor', id, payload])
      return
    }
    if (!Number.isSafeInteger(arg) || arg < 1 || arg > seat.received + 1) return reject(ws)
    if (arg === seat.received + 1) {
      // A host may have queued messages for a guest who left during an outage.
      // Those IDs are never reissued. Consume their sequence numbers as usual.
      if (dest) {
        const wire = JSON.stringify(['data', dest.sent + 1, id, payload])
        if (dest.sent - dest.acked >= 2048 || dest.bytes + wire.length > queueBytes ||
            pendingBytes + wire.length > totalQueueBytes) {
          // Sacrifice the affected guest rather than dropping a reliable message.
          remove(id === 1 ? dest : seat, 'busy')
          if (id !== 1) return
        } else {
          dest.queue.push({ seq: ++dest.sent, wire })
          dest.bytes += wire.length
          pendingBytes += wire.length
          send(dest.ws, wire)
        }
      }
      seat.received = arg
    }
    send(ws, ['ack', seat.received])
  }

  function connect(ws, canHost) {
    let seat
    const handshake = setTimeout(() => ws.terminate(), handshakeMs)
    const messages = bucket(messageBurst, 300)
    const bytes = bucket(12 * MiB, 4 * MiB)
    ws.alive = true
    ws.on('pong', () => { ws.alive = true })
    ws.on('error', () => ws.terminate())
    ws.on('message', (raw, binary) => {
      if (ws.terminal || ws.readyState !== WebSocket.OPEN || (seat && seat.ws !== ws)) return
      if (!messages() || !bytes(raw.length)) return reject(ws, 'busy')
      if (binary || (!seat && raw.length > 1024)) return reject(ws)
      let msg
      try { msg = JSON.parse(raw.toString()) } catch { return reject(ws) }
      if (!Array.isArray(msg)) return reject(ws)
      if (seat) route(seat, msg)
      else {
        if (!canHost && msg[0] === 'host') return reject(ws, 'locked')
        seat = enter(ws, msg)
        clearTimeout(handshake)
      }
    })
    ws.on('close', () => {
      clearTimeout(ws.terminal)
      clearTimeout(handshake)
      if (!seat || seat.ws !== ws) return
      seat.ws = null
      notify(seat, 'away')
      seat.expiry = setTimeout(() => remove(seat), graceSeconds * 1000)
    })
  }

  const heartbeat = setInterval(() => {
    for (const ws of wss.clients) {
      if (ws.readyState !== WebSocket.OPEN) continue
      if (!ws.alive) ws.terminate()
      else {
        ws.alive = false
        ws.ping()
      }
    }
    for (const [ip, limit] of ips) {
      if (performance.now() - limit.last > 120000) ips.delete(ip)
    }
  }, heartbeatMs)
  function endRooms() {
    for (const room of rooms.values()) remove(room.seats.get(1))
  }
  function close() {
    clearInterval(heartbeat)
    endRooms()
    for (const ws of wss.clients) ws.terminate()
    wss.close()
    server.close()
    server.closeAllConnections()
  }
  return { server, close, endRooms }
}

if (process.argv[1] && import.meta.url === pathToFileURL(process.argv[1]).href) {
  const host = process.env.HOST || '127.0.0.1'
  const port = Number(process.env.PORT || '8787')
  const graceSeconds = Number(process.env.GRACE_SECONDS || '45')
  if (!Number.isInteger(graceSeconds) || graceSeconds < 1 || graceSeconds > 300) {
    throw new Error('GRACE_SECONDS must be an integer from 1 to 300')
  }
  const relay = createRelay({ graceSeconds, trustProxy: process.env.TRUST_PROXY === '1' })
  relay.server.listen(port, host, () => {
    console.log('Lion Slayer relay listening on ' + host + ':' + relay.server.address().port)
  })
  process.once('SIGTERM', relay.close)
  process.once('SIGINT', relay.close)
}
