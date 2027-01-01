// Chép cơ sở dữ liệu ra một tệp lành lặn trong lúc Backend vẫn chạy, giữ 14 bản gần nhất.
import { DatabaseSync } from 'node:sqlite'
import { mkdirSync, readdirSync, rmSync } from 'node:fs'
import { join } from 'node:path'

const data = process.env.CATBA_DATA || 'server/du-lieu'
const to = join(data, 'sao-luu')
mkdirSync(to, { recursive: true, mode: 0o700 })
const file = join(to, `catba-${new Date().toISOString().slice(0, 19).replace(/[:T]/g, '-')}.sqlite`)
const db = new DatabaseSync(join(data, 'catba.sqlite'), { readOnly: true })
db.exec(`VACUUM INTO '${file.replaceAll("'", "''")}'`)
db.close()
for (const old of readdirSync(to).filter(f => /^catba-.*\.sqlite$/.test(f)).sort().slice(0, -14)) rmSync(join(to, old))
console.log('Đã sao lưu', file)
