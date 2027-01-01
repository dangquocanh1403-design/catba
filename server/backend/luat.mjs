// Quy định tên, mật khẩu, tên hiển thị. Khớp với godot/scripts/account (AccountStore.name_error, password_error, CharStore.name_error).
const KEPT = new Set(['admin', 'administrator', 'quantri', 'quantrivien', 'system', 'server', 'local', 'support'])
const COMMON = new Set(['password1', 'matkhau1', 'matkhau123', 'password123', 'qwerty123', 'abc12345', 'abcd1234', 'a1234567', '1q2w3e4r', 'iloveyou1', '123456789a', 'a123456789', 'catba123', '12345678a'])

export function nameError(name) {
  if (typeof name !== 'string' || name.length < 4 || name.length > 20) return 'Tên tài khoản phải có từ 4 đến 20 ký tự.'
  if (!/^[A-Za-z]/.test(name)) return 'Tên tài khoản phải bắt đầu bằng một chữ cái.'
  if (!/^[A-Za-z0-9_]+$/.test(name)) return 'Tên tài khoản chỉ gồm chữ không dấu, chữ số và dấu gạch dưới.'
  if (KEPT.has(name.toLowerCase())) return 'Tên tài khoản này không dùng được.'
  return ''
}

export function passwordError(pass, name) {
  if (typeof pass !== 'string' || pass.length < 8 || pass.length > 64) return 'Mật khẩu phải có từ 8 đến 64 ký tự.'
  if (!/^[\x21-\x7e]+$/.test(pass)) return 'Mật khẩu chỉ gồm chữ không dấu, chữ số và ký hiệu, không có dấu cách.'
  if (!/[A-Za-z]/.test(pass) || !/[0-9]/.test(pass)) return 'Mật khẩu phải có ít nhất một chữ cái và một chữ số.'
  const low = pass.toLowerCase()
  if (low.includes(String(name).toLowerCase())) return 'Mật khẩu không được chứa tên tài khoản.'
  if (COMMON.has(low)) return 'Mật khẩu này quá dễ đoán.'
  return ''
}

/** Tên hiển thị đã dọn, hoặc null nếu không hợp lệ. Rỗng thì dùng tên tài khoản. */
export function shownName(raw, account) {
  const text = String(raw ?? '').normalize('NFC').replace(/ +/g, ' ').trim()
  if (text === '') return account
  const n = [...text].length
  return n >= 2 && n <= 20 && /^[\p{L}\p{M}\p{Nd} _.\-]+$/u.test(text) ? text : null
}
