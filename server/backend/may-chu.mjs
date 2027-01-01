// Backend CAT BA LIFE RP: tài khoản, phiên đăng nhập, nhân vật, vé vào game. Không cần cài thêm gói nào (Node 22.13 trở lên).
// Chạy: node server/backend/may-chu.mjs   Cấu hình bằng biến môi trường, xem server/README.md.
import { createServer } from 'node:http'
import { createServer as createSecure } from 'node:https'
import { createHash, pbkdf2, randomBytes, timingSafeEqual } from 'node:crypto'
import { existsSync, mkdirSync, readFileSync, writeFileSync } from 'node:fs'
import { dirname, join, resolve } from 'node:path'
import { fileURLToPath } from 'node:url'
import { promisify } from 'node:util'
import { Kho } from './kho.mjs'
import { nameError, passwordError, shownName } from './luat.mjs'

const derive = promisify(pbkdf2)
const env = process.env
const DATA = resolve(env.CATBA_DATA || join(dirname(fileURLToPath(import.meta.url)), '..', 'du-lieu'))
const HOST = env.CATBA_API_HOST || '127.0.0.1'
const PORT = Number(env.CATBA_API_PORT || 8787)
const ROUNDS = Number(env.CATBA_HASH_ROUNDS || 600_000)
const PROXY = env.CATBA_TRUST_PROXY === '1' // chỉ bật khi đứng sau Caddy, Nginx của chính mình
const DAYS = 30
const TICKET = 60_000 // ms: vé vào game dùng một lần
const STALE = 15_000 // ms không thấy máy chủ game báo thì coi như đang tắt
const MAX_BODY = 64 * 1024
const MAX_LOOK = 16 * 1024

mkdirSync(DATA, { recursive: true })
const KEY_FILE = env.CATBA_KEY_FILE || join(DATA, 'khoa-may-chu.txt')
if (!env.CATBA_SERVER_KEY && !existsSync(KEY_FILE)) writeFileSync(KEY_FILE, randomBytes(32).toString('hex'), { mode: 0o600 })
const SERVER_KEY = sha(env.CATBA_SERVER_KEY || readFileSync(KEY_FILE, 'utf8').trim())

const kho = new Kho(join(DATA, 'catba.sqlite'))
const tickets = new Map() // băm vé -> {account, expires}
const games = new Map() // tên máy chủ game -> {host, port, online, max, state, seen}

function sha(text) { return createHash('sha256').update(String(text)).digest('hex') }
function same(a, b) { return a.length === b.length && timingSafeEqual(Buffer.from(a), Buffer.from(b)) }
function log(...a) { console.log(new Date().toISOString(), ...a) }

class Loi extends Error {
  constructor(status, error, message, more = {}) { super(message); Object.assign(this, { status, error, more }) }
}

// ---------- mật khẩu ----------

async function hashPass(pass) {
  const salt = randomBytes(16)
  return `pbkdf2$${ROUNDS}$${salt.toString('hex')}$${(await derive(pass, salt, ROUNDS, 32, 'sha256')).toString('hex')}`
}

async function checkPass(pass, kept) {
  const [, rounds, salt, hash] = kept.split('$')
  return timingSafeEqual(await derive(pass, Buffer.from(salt, 'hex'), Number(rounds), 32, 'sha256'), Buffer.from(hash, 'hex'))
}
const DUMMY = await hashPass(randomBytes(12).toString('hex')) // tên không tồn tại vẫn tốn thời gian như thật

// ---------- giới hạn tần suất ----------

const buckets = new Map()
function limit(key, most, perSecond) {
  const now = Date.now()
  const b = buckets.get(key) || { n: most, at: now }
  b.n = Math.min(most, b.n + (now - b.at) / 1000 * perSecond)
  b.at = now
  b.full = now + most / perSecond * 1000
  buckets.set(key, b)
  if (b.n < 1) throw new Loi(429, 'rate', 'Bạn thao tác quá nhanh, đợi một chút rồi thử lại.', { wait: Math.ceil((1 - b.n) / perSecond) })
  b.n -= 1
}

const misses = new Map() // tên (kể cả tên không có) -> {n, until, seen}
function missed(key) {
  const m = misses.get(key) || { n: 0, until: 0 }
  m.n += 1
  m.seen = Date.now()
  if (m.n % 5 === 0) m.until = Date.now() + Math.min(30 * 2 ** (m.n / 5 - 1), 900) * 1000
  misses.set(key, m)
}

// ---------- việc ----------

function session(account) {
  const token = randomBytes(32).toString('base64url')
  kho.addSession(sha(token), account.id, Date.now() + DAYS * 86_400_000)
  return { token, account: card(account), character: kho.character(account.id) }
}

function who(req) {
  const m = /^Bearer ([\w-]{20,100})$/.exec(req.headers.authorization || '')
  const a = m && kho.accountBySession(sha(m[1]))
  if (!a) throw new Loi(401, 'session', 'Phiên đăng nhập đã hết hạn, hãy đăng nhập lại.')
  a.session = sha(m[1])
  return a
}

function fromGame(req) {
  if (!same(sha(req.headers['x-server-key'] || ''), SERVER_KEY)) throw new Loi(403, 'forbidden', 'Không có quyền.')
}

function liveGame() {
  const all = [...games.values()].filter((g) => Date.now() - g.seen < STALE)
  return all.find((g) => g.state === 'mo' && g.online < g.max) || all.find((g) => g.state === 'mo') || all[0]
}

const card = (a) => ({ id: a.id, name: a.name, admin: a.role === 'admin' })
const plain = (v) => v !== null && typeof v === 'object' && !Array.isArray(v)

const ROUTES = {
  'GET /v1/status': () => {
    const g = liveGame()
    return { ok: true, state: g ? g.state : 'tat', online: g?.online ?? 0, max: g?.max ?? 0 }
  },

  'POST /v1/register': async ({ body, ip }) => {
    limit(`reg:${ip}`, 5, 1 / 60)
    const bad = nameError(body.username)
    if (bad) throw new Loi(400, 'bad_name', bad)
    const weak = passwordError(body.password, body.username)
    if (weak) throw new Loi(400, 'bad_password', weak)
    if (kho.accountByName(body.username)) throw new Loi(409, 'taken', 'Tên tài khoản này đã có người dùng.')
    const a = kho.addAccount(body.username, await hashPass(body.password))
    if (!a) throw new Loi(409, 'taken', 'Tên tài khoản này đã có người dùng.')
    log('tài khoản mới', a.id)
    return session(a)
  },

  'POST /v1/login': async ({ body, ip }) => {
    limit(`login:${ip}`, 20, 1 / 4)
    const name = String(body.username ?? '').slice(0, 64).toLowerCase()
    const pass = String(body.password ?? '').slice(0, 256)
    const m = misses.get(name)
    if (m && m.until > Date.now()) {
      const wait = Math.ceil((m.until - Date.now()) / 1000)
      throw new Loi(429, 'rate', `Nhập sai nhiều lần quá, thử lại sau ${wait} giây.`, { wait })
    }
    const a = kho.accountByName(name)
    const good = await checkPass(pass, a ? a.pass : DUMMY)
    if (!a || !good) {
      missed(name)
      throw new Loi(401, 'wrong', 'Sai tên tài khoản hoặc mật khẩu.')
    }
    if (a.banned) throw new Loi(403, 'banned', 'Tài khoản này đã bị khóa.')
    misses.delete(name)
    return session(a)
  },

  // đổi mã phiên cũ lấy mã mới, mã cũ hết hiệu lực
  'POST /v1/resume': ({ req, ip }) => {
    limit(`login:${ip}`, 20, 1 / 4)
    const a = who(req)
    kho.dropSession(a.session)
    return session(a)
  },

  'POST /v1/logout': ({ req }) => { kho.dropSession(who(req).session); return {} },

  'GET /v1/me': ({ req }) => {
    const a = who(req)
    return { account: card(a), character: kho.character(a.id) }
  },

  'PUT /v1/character': ({ req, body }) => {
    const a = who(req)
    limit(`char:${a.id}`, 10, 1 / 5)
    const name = shownName(body.name, a.name)
    if (name === null) throw new Loi(400, 'bad_character', 'Tên hiển thị gồm 2 đến 20 chữ cái, chữ số, dấu cách, gạch hoặc chấm.')
    if (!plain(body.look) || JSON.stringify(body.look).length > MAX_LOOK) throw new Loi(400, 'bad_character', 'Dữ liệu nhân vật không hợp lệ.')
    return { character: kho.putCharacter(a.id, name, body.look) }
  },

  'POST /v1/join': ({ req }) => {
    const a = who(req)
    limit(`join:${a.id}`, 10, 1 / 3)
    if (!kho.character(a.id)) throw new Loi(409, 'no_character', 'Bạn chưa tạo nhân vật.')
    const g = liveGame()
    if (!g) throw new Loi(503, 'offline', 'Máy chủ đang tắt hoặc đang khởi động lại.')
    if (g.state !== 'mo') throw new Loi(503, 'maintenance', 'Máy chủ đang bảo trì, bạn quay lại sau nhé.')
    if (g.online >= g.max) throw new Loi(503, 'full', `Máy chủ đầy người (${g.online}/${g.max}).`)
    const ticket = randomBytes(24).toString('base64url')
    tickets.set(sha(ticket), { account: a.id, expires: Date.now() + TICKET })
    return { ticket, host: g.host, port: g.port }
  },

  // ---------- chỉ máy chủ game gọi được (X-Server-Key) ----------

  'POST /v1/server/beat': ({ req, body }) => {
    fromGame(req)
    const first = !games.has(body.name)
    games.set(String(body.name), { host: String(body.host || ''), port: Number(body.port), online: Number(body.online), max: Number(body.max), state: body.state === 'mo' ? 'mo' : 'bao_tri', seen: Date.now() })
    if (body.state === 'tat') games.delete(String(body.name))
    if (plain(body.world)) kho.setWorld(String(body.name), body.world)
    return first ? { world: kho.world(String(body.name)) } : {}
  },

  'POST /v1/server/redeem': ({ req, body }) => {
    fromGame(req)
    const key = sha(body.ticket)
    const t = tickets.get(key)
    tickets.delete(key)
    const a = t && t.expires > Date.now() && kho.account(t.account)
    const c = a && !a.banned && kho.character(a.id)
    if (!c) throw new Loi(401, 'ticket', 'Vé vào game không hợp lệ hoặc đã hết hạn.')
    return { account: card(a), character: c }
  },

  'POST /v1/server/save': ({ req, body }) => {
    fromGame(req)
    const list = (Array.isArray(body.characters) ? body.characters : []).filter((c) => typeof c.id === 'string' && plain(c.state))
    return { saved: kho.saveStates(list) }
  },
}

// ---------- HTTP ----------

async function read(req) {
  const parts = []
  let size = 0
  for await (const p of req) {
    size += p.length
    if (size > (req.headers['x-server-key'] ? MAX_BODY * 64 : MAX_BODY)) throw new Loi(413, 'big', 'Dữ liệu quá lớn.')
    parts.push(p)
  }
  if (!size) return {}
  try {
    const v = JSON.parse(Buffer.concat(parts).toString('utf8'))
    if (plain(v)) return v
  } catch { /* rơi xuống dưới */ }
  throw new Loi(400, 'json', 'Dữ liệu gửi lên không đọc được.')
}

async function handle(req, res) {
  let status = 200
  let out
  try {
    const ip = (PROXY && String(req.headers['x-forwarded-for'] || '').split(',').pop().trim()) || req.socket.remoteAddress
    if (!req.headers['x-server-key']) limit(`ip:${ip}`, 60, 10)
    const route = ROUTES[`${req.method} ${req.url.split('?')[0]}`]
    if (!route) throw new Loi(404, 'path', 'Không có đường dẫn này.')
    out = { ok: true, ...(await route({ req, ip, body: req.method === 'GET' ? {} : await read(req) })) }
  } catch (e) {
    status = e.status || 500
    if (status === 500) log('LỖI', req.method, req.url, e.stack)
    out = { ok: false, error: e.error || 'server', message: e.status ? e.message : 'Máy chủ gặp lỗi, thử lại sau.', ...e.more }
  }
  const text = JSON.stringify(out)
  res.writeHead(status, { 'content-type': 'application/json; charset=utf-8', 'content-length': Buffer.byteLength(text), 'cache-control': 'no-store', 'x-content-type-options': 'nosniff' })
  res.end(text)
}

const secure = env.CATBA_TLS_CERT && env.CATBA_TLS_KEY
const web = secure ? createSecure({ cert: readFileSync(env.CATBA_TLS_CERT), key: readFileSync(env.CATBA_TLS_KEY) }, handle) : createServer(handle)
web.requestTimeout = 15_000
web.headersTimeout = 10_000
web.listen(PORT, HOST, () => log(`Backend chạy ở ${secure ? 'https' : 'http'}://${HOST}:${PORT}, dữ liệu: ${DATA}`))
if (!secure && !['127.0.0.1', '::1', 'localhost'].includes(HOST)) log('CẢNH BÁO: đang mở HTTP không mã hóa ra ngoài, mật khẩu đi dạng thường. Đặt Caddy (HTTPS) phía trước, xem server/README.md.')

const sweep = setInterval(() => {
  const now = Date.now()
  kho.sweep()
  for (const [k, t] of tickets) if (t.expires < now) tickets.delete(k)
  for (const [k, b] of buckets) if (b.full < now) buckets.delete(k)
  for (const [k, m] of misses) if (now - m.seen > 3_600_000) misses.delete(k)
}, 60_000)

function stop() {
  clearInterval(sweep)
  web.close(() => { kho.close(); process.exit(0) })
  web.closeIdleConnections()
  setTimeout(() => process.exit(0), 3000).unref()
}
process.on('SIGINT', stop)
process.on('SIGTERM', stop)
