// Cơ sở dữ liệu SQLite. Mọi câu lệnh SQL nằm ở tệp này: đổi sang PostgreSQL thì chỉ viết lại lớp Kho.
import { DatabaseSync } from 'node:sqlite'
import { randomInt } from 'node:crypto'

const SCHEMA = `
CREATE TABLE IF NOT EXISTS accounts(
  id TEXT PRIMARY KEY, name TEXT NOT NULL, key TEXT NOT NULL UNIQUE, pass TEXT NOT NULL,
  created INTEGER NOT NULL, last_login INTEGER, banned INTEGER NOT NULL DEFAULT 0);
CREATE TABLE IF NOT EXISTS sessions(
  hash TEXT PRIMARY KEY, account TEXT NOT NULL REFERENCES accounts(id) ON DELETE CASCADE,
  created INTEGER NOT NULL, expires INTEGER NOT NULL);
CREATE INDEX IF NOT EXISTS sessions_account ON sessions(account);
CREATE TABLE IF NOT EXISTS characters(
  id TEXT PRIMARY KEY, account TEXT NOT NULL UNIQUE REFERENCES accounts(id) ON DELETE CASCADE,
  name TEXT NOT NULL, look TEXT NOT NULL, state TEXT NOT NULL DEFAULT '{}',
  created INTEGER NOT NULL, saved INTEGER NOT NULL);
CREATE TABLE IF NOT EXISTS world(key TEXT PRIMARY KEY, value TEXT NOT NULL);
`

export class Kho {
  constructor(file) {
    this.db = new DatabaseSync(file)
    this.db.exec('PRAGMA journal_mode=WAL; PRAGMA synchronous=NORMAL; PRAGMA foreign_keys=ON; PRAGMA busy_timeout=3000;')
    this.db.exec(SCHEMA)
    if (!this.db.prepare('PRAGMA table_info(accounts)').all().some((c) => c.name === 'role')) this.db.exec("ALTER TABLE accounts ADD COLUMN role TEXT NOT NULL DEFAULT 'choi'")
    this.q = new Map()
  }

  run(sql, ...args) { return this.#of(sql).run(...args) }
  get(sql, ...args) { return this.#of(sql).get(...args) }
  #of(sql) {
    if (!this.q.has(sql)) this.q.set(sql, this.db.prepare(sql))
    return this.q.get(sql)
  }

  #newId(table, head) {
    for (;;) {
      const id = `${head}-${randomInt(10_000_000, 100_000_000)}`
      if (!this.get(`SELECT 1 FROM ${table} WHERE id=?`, id)) return id
    }
  }

  accountByName(name) { return this.get('SELECT * FROM accounts WHERE key=?', String(name).toLowerCase()) }

  /** null nếu tên đã có người dùng. */
  addAccount(name, pass) {
    if (this.accountByName(name)) return null
    const id = this.#newId('accounts', 'CB')
    try {
      this.run('INSERT INTO accounts(id,name,key,pass,created) VALUES(?,?,?,?,?)', id, name, name.toLowerCase(), pass, Date.now())
    } catch (e) {
      if (String(e.message).includes('UNIQUE')) return null
      throw e
    }
    return this.accountByName(name)
  }

  /** 'admin' hoặc 'choi'. Chỉ gọi từ quyen.mjs trên máy chủ, không có đường HTTP nào đổi được. */
  setRole(name, role) { return this.run('UPDATE accounts SET role=? WHERE key=?', role, String(name).toLowerCase()).changes }

  addSession(hash, account, expires) {
    this.run('UPDATE accounts SET last_login=? WHERE id=?', Date.now(), account)
    this.run('INSERT INTO sessions(hash,account,created,expires) VALUES(?,?,?,?)', hash, account, Date.now(), expires)
  }

  accountBySession(hash) {
    return this.get('SELECT a.* FROM sessions s JOIN accounts a ON a.id=s.account WHERE s.hash=? AND s.expires>? AND a.banned=0', hash, Date.now())
  }

  dropSession(hash) { this.run('DELETE FROM sessions WHERE hash=?', hash) }
  sweep() { this.run('DELETE FROM sessions WHERE expires<?', Date.now()) }
  account(id) { return this.get('SELECT * FROM accounts WHERE id=?', id) }

  character(account) {
    const c = this.get('SELECT * FROM characters WHERE account=?', account)
    return c ? { id: c.id, name: c.name, look: JSON.parse(c.look), state: JSON.parse(c.state) } : null
  }

  putCharacter(account, name, look) {
    const now = Date.now()
    this.run('INSERT INTO characters(id,account,name,look,created,saved) VALUES(?,?,?,?,?,?) ON CONFLICT(account) DO UPDATE SET name=excluded.name, look=excluded.look, saved=excluded.saved',
      this.#newId('characters', 'NV'), account, name, JSON.stringify(look), now, now)
    return this.character(account)
  }

  /** Máy chủ game lưu: [{id, state, look?}]. Cả loạt trong một giao dịch. */
  saveStates(list) {
    let n = 0
    this.db.exec('BEGIN')
    try {
      for (const c of list) {
        n += this.run('UPDATE characters SET state=?, saved=? WHERE id=?', JSON.stringify(c.state), Date.now(), c.id).changes
        if (c.name) this.run('UPDATE characters SET name=? WHERE id=?', String(c.name).slice(0, 40), c.id)
        if (c.look) this.run('UPDATE characters SET look=? WHERE id=?', JSON.stringify(c.look), c.id)
      }
      this.db.exec('COMMIT')
    } catch (e) {
      this.db.exec('ROLLBACK')
      throw e
    }
    return n
  }

  world(key) {
    const r = this.get('SELECT value FROM world WHERE key=?', key)
    return r ? JSON.parse(r.value) : null
  }
  setWorld(key, value) { this.run('INSERT INTO world(key,value) VALUES(?,?) ON CONFLICT(key) DO UPDATE SET value=excluded.value', key, JSON.stringify(value)) }
  close() { this.db.close() }
}
