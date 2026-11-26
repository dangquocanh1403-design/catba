import { StrictMode } from 'react'
import { createRoot } from 'react-dom/client'
import App from './App'
import { loadWorldData } from './game/world/WorldData'

const root = createRoot(document.getElementById('root')!)
root.render(<div style={{ padding: 24, color: '#315b55', fontFamily: 'sans-serif' }}>Đang tải dữ liệu địa hình Cát Bà…</div>)
loadWorldData().then(() => {
  root.render(<StrictMode><App /></StrictMode>)
}).catch((error: unknown) => {
  console.error(error)
  root.render(<div style={{ padding: 24, color: '#8b3d32', fontFamily: 'sans-serif' }}>Không tải được dữ liệu bản đồ. Hãy kiểm tra các tệp trong thư mục public/data rồi tải lại trang.</div>)
})
