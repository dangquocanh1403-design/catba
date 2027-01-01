#!/bin/bash
# Xem máy chủ có vào được từ ngoài không. Chạy ở máy nào cũng được: bash kiem-tra.sh ten-mien-cua-ban.vn
M=${1:?Thiếu tên miền}; loi=0
noi() { if [ "$2" = "$3" ]; then echo "ĐẠT   $1"; else echo "HỎNG  $1 (nhận được: $2)"; loi=1; fi; }
ma() { curl -s -o /dev/null -m 10 -w '%{http_code}' "$@"; }
noi "HTTPS và Backend trả lời" "$(ma -X POST -d '{"username":"khong_co_ai","password":"sai_mat_khau"}' "https://$M/v1/login")" 401
noi "Đường riêng của máy chủ game không lộ ra ngoài" "$(ma -X POST -d '{}' "https://$M/v1/server/beat")" 404
noi "Cổng 8787 đóng với bên ngoài" "$(ma "http://$M:8787/")" 000
if command -v systemctl >/dev/null && systemctl cat catba-game >/dev/null 2>&1; then
	noi "Máy chủ game đang chạy" "$(systemctl is-active catba-game)" active
	journalctl -u catba-game -n 5 --no-pager -o cat
fi
exit $loi
