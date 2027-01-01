// Cấp, bỏ quyền admin. Chạy trên máy đặt Backend: node --no-warnings server/backend/quyen.mjs <tên tài khoản> admin|choi
import { dirname, join, resolve } from 'node:path'
import { fileURLToPath } from 'node:url'
import { Kho } from './kho.mjs'

const [name, role] = process.argv.slice(2)
if (!name || !['admin', 'choi'].includes(role)) {
  console.log('Cách dùng: node server/backend/quyen.mjs <tên tài khoản> admin|choi')
  process.exit(1)
}
const kho = new Kho(join(resolve(process.env.CATBA_DATA || join(dirname(fileURLToPath(import.meta.url)), '..', 'du-lieu')), 'catba.sqlite'))
const ok = kho.setRole(name, role)
kho.close()
console.log(ok ? `${name}: ${role}. Có hiệu lực từ lần vào game tới.` : `Không có tài khoản ${name}`)
process.exit(ok ? 0 : 1)
