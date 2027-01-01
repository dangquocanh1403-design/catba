// node --test server/backend/   Chạy backend thật trên cơ sở dữ liệu tạm.
import { after, before, test } from 'node:test'
import assert from 'node:assert/strict'
import { execFileSync, spawn } from 'node:child_process'
import { mkdtempSync, readFileSync, rmSync } from 'node:fs'
import { tmpdir } from 'node:os'
import { join } from 'node:path'

const dir = mkdtempSync(join(tmpdir(), 'catba-'))
const base = 'http://127.0.0.1:18787'
let proc
const call = async (method, path, body, headers = {}) => {
  const r = await fetch(base + path, { method, headers, body: body ? JSON.stringify(body) : undefined })
  return { status: r.status, ...(await r.json()) }
}
const bearer = (t) => ({ authorization: `Bearer ${t}` })

before(async () => {
  proc = spawn(process.execPath, [new URL('./may-chu.mjs', import.meta.url).pathname], { env: { ...process.env, CATBA_DATA: dir, CATBA_API_PORT: '18787', CATBA_HASH_ROUNDS: '1000' }, stdio: 'inherit' })
  for (let i = 0; i < 50; i++) {
    try { await call('GET', '/v1/status'); return } catch { await new Promise((r) => setTimeout(r, 100)) }
  }
})
after(() => { proc.kill(); rmSync(dir, { recursive: true, force: true }) })

test('tài khoản, nhân vật, vé', async () => {
  const key = { 'x-server-key': readFileSync(join(dir, 'khoa-may-chu.txt'), 'utf8') }
  assert.equal((await call('POST', '/v1/register', { username: 'ab', password: 'abcd12345' })).error, 'bad_name')
  assert.equal((await call('POST', '/v1/register', { username: 'quoc_anh', password: 'khongcoso' })).error, 'bad_password')
  const a = await call('POST', '/v1/register', { username: 'quoc_anh', password: 'daoCatBa88' })
  assert.match(a.account.id, /^CB-\d{8}$/)
  assert.equal((await call('POST', '/v1/register', { username: 'QUOC_ANH', password: 'daoCatBa88' })).error, 'taken')
  const raw = readFileSync(join(dir, 'catba.sqlite')).toString('latin1') + readFileSync(join(dir, 'catba.sqlite-wal')).toString('latin1')
  assert.ok(!raw.includes('daoCatBa88') && !raw.includes(a.token), 'không lưu mật khẩu, mã phiên dạng thường')
  assert.equal((await call('GET', '/v1/me')).error, 'session')
  assert.equal((await call('POST', '/v1/join', {}, bearer(a.token))).error, 'no_character')
  assert.equal((await call('PUT', '/v1/character', { name: '<b>', look: {} }, bearer(a.token))).error, 'bad_character')
  const c = await call('PUT', '/v1/character', { name: 'Quốc  Anh', look: { gender: 'nam' } }, bearer(a.token))
  assert.equal(c.character.name, 'Quốc Anh')
  assert.equal((await call('POST', '/v1/join', {}, bearer(a.token))).error, 'offline')
  const beat = { name: 'm1', host: '', port: 24600, online: 0, max: 2, state: 'mo' }
  assert.equal((await call('POST', '/v1/server/beat', beat)).status, 403)
  await call('POST', '/v1/server/beat', { ...beat, state: 'bao_tri' }, key)
  assert.equal((await call('POST', '/v1/join', {}, bearer(a.token))).error, 'maintenance')
  await call('POST', '/v1/server/beat', { ...beat, online: 2 }, key)
  assert.equal((await call('POST', '/v1/join', {}, bearer(a.token))).error, 'full')
  await call('POST', '/v1/server/beat', beat, key)
  const j = await call('POST', '/v1/join', {}, bearer(a.token))
  assert.equal(j.port, 24600)
  assert.equal((await call('POST', '/v1/server/redeem', { ticket: j.ticket })).status, 403)
  const r = await call('POST', '/v1/server/redeem', { ticket: j.ticket }, key)
  assert.equal(r.account.id, a.account.id)
  assert.equal((await call('POST', '/v1/server/redeem', { ticket: j.ticket }, key)).error, 'ticket', 'vé chỉ dùng một lần')
  assert.equal((await call('POST', '/v1/server/save', { characters: [{ id: r.character.id, state: { pos: [1, 2, 3] } }] }, key)).saved, 1)
  assert.deepEqual((await call('GET', '/v1/me', null, bearer(a.token))).character.state.pos, [1, 2, 3])
  assert.equal(r.account.admin, false)
  await call('PUT', '/v1/character', { name: 'Anh', look: {}, admin: true, role: 'admin' }, bearer(a.token))
  assert.equal((await call('GET', '/v1/me', null, bearer(a.token))).account.admin, false, 'không tự phong admin được')
  execFileSync(process.execPath, [new URL('./quyen.mjs', import.meta.url).pathname, 'quoc_anh', 'admin'], { env: { ...process.env, CATBA_DATA: dir } })
  assert.equal((await call('GET', '/v1/me', null, bearer(a.token))).account.admin, true)
  const old = a.token
  a.token = (await call('POST', '/v1/resume', {}, bearer(old))).token
  assert.equal((await call('GET', '/v1/me', null, bearer(old))).error, 'session', 'mã cũ hết hiệu lực')
  assert.equal((await call('GET', '/v1/me', null, bearer(a.token))).account.admin, true)
  await call('POST', '/v1/logout', {}, bearer(a.token))
  assert.equal((await call('GET', '/v1/me', null, bearer(a.token))).error, 'session')
})

test('sai mật khẩu 5 lần thì khóa tạm, tên có hay không đều như nhau', async () => {
  for (const name of ['quoc_anh', 'khong_co_ai']) {
    for (let i = 0; i < 5; i++) assert.equal((await call('POST', '/v1/login', { username: name, password: 'sai' })).error, 'wrong')
    const r = await call('POST', '/v1/login', { username: name, password: 'daoCatBa88' })
    assert.equal(r.error, 'rate')
    assert.ok(r.wait > 20)
  }
})
