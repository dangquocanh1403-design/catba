#!/bin/bash
# Cài hoặc cập nhật máy chủ CAT BA LIFE RP trên Ubuntu 22.04, 24.04 hoặc Debian 12 (x86-64, ARM64). Chạy lại bao nhiêu lần cũng được, không đụng tới dữ liệu.
#   sudo bash server/trien-khai/cai-dat.sh ten-mien-cua-ban.vn
# GOC=/thu-muc để thử cài vào một thư mục, không đụng tới hệ thống.
set -euo pipefail
NODE=22.24.0
GODOT=4.7.2
CADDY=2.11.9
case "$(uname -m)" in
x86_64) NA=x64 GA=x86_64 CA=amd64
	NS=d97f6cf3dcda8aac8401ffc168b0e6b6debb387a10816752e40e4bc88de33fa2
	GS=9aa00f7a605200940bce3027a567b782f49bd8e940dd06ae9e987bd65aee1b1467edd56ed84fcdcbdd44354bf613bdbb4e5d2913e925850368e150c59ed54c65
	CS=0e85544340290a16ce4bfb76fe7d65e9de1bf3a6e67f5ccfff30b30d27ea4c73e078077b7bf3e58ae60b6b12e44327705287059c775bca5782e8ee85ea7edd75 ;;
aarch64) NA=arm64 GA=arm64 CA=arm64
	NS=2c80687029b236cb3db838be270e061391b6cee0bf32ac9aa303a3f15c405152
	GS=dd59918da086bd49bde2f5450b5e567ff8650cbde9abbd7b8f4ca1197ff8c609baa38834666d032deafb47099078d7822279e2a0e06e5665745468f26533e7e2
	CS=9e5e76d7888542924de2c25353ae87c5f77e2a22c5b1198633cae13688922282e05383d142599205c88d8d80eee5e967d291214d7abce4835329a191b20dd6e0 ;;
*) echo "Chưa hỗ trợ loại máy $(uname -m)"; exit 1 ;;
esac

MIEN=${1:-}
GOC=${GOC:-}
[[ $MIEN =~ ^[a-zA-Z0-9-]+(\.[a-zA-Z0-9-]+)+$ ]] || { echo "Cách dùng: sudo bash $0 ten-mien-cua-ban.vn"; exit 1; }
[ "$(id -u)" = 0 ] || { echo "Cần chạy bằng sudo"; exit 1; }
NGUON=$(cd "$(dirname "$0")/../.." && pwd)
CAI=$GOC/opt/catba; CFG=$GOC/etc/catba; DL=$GOC/var/lib/catba
TAM=$(mktemp -d); trap 'rm -rf "$TAM"' EXIT

echo "1. Gói hệ thống, tài khoản chạy máy chủ"
if [ -z "$GOC" ]; then
	apt-get update -qq
	apt-get install -y -qq curl unzip xz-utils ca-certificates libfontconfig1 >/dev/null
	id catba >/dev/null 2>&1 || useradd --system --home-dir /var/lib/catba --shell /usr/sbin/nologin catba
fi
mkdir -p "$CAI/bin" "$CFG" "$DL"

lay() { # tệp, địa chỉ, lệnh kiểm, mã kiểm
	curl -fsSL --retry 3 -o "$TAM/$1" "$2"
	echo "$4  $TAM/$1" | $3 -c --quiet || { echo "Tệp $1 tải về không đúng mã kiểm, dừng lại"; exit 1; }
}
echo "2. Node, Godot, Caddy"
if [ "$("$CAI/bin/node" --version 2>/dev/null)" != "v$NODE" ]; then
	lay node.tar.xz "https://nodejs.org/dist/v$NODE/node-v$NODE-linux-$NA.tar.xz" sha256sum $NS
	tar -xJf "$TAM/node.tar.xz" -C "$TAM" "node-v$NODE-linux-$NA/bin/node"
	install -m 755 "$TAM/node-v$NODE-linux-$NA/bin/node" "$CAI/bin/node"
fi
if [[ "$("$CAI/bin/godot" --version 2>/dev/null)" != $GODOT.stable* ]]; then
	lay godot.zip "https://github.com/godotengine/godot/releases/download/$GODOT-stable/Godot_v$GODOT-stable_linux.$GA.zip" sha512sum $GS
	unzip -q "$TAM/godot.zip" -d "$TAM"
	install -m 755 "$TAM/Godot_v$GODOT-stable_linux.$GA" "$CAI/bin/godot"
fi
if [[ "$("$CAI/bin/caddy" version 2>/dev/null)" != v$CADDY* ]]; then
	lay caddy.tgz "https://github.com/caddyserver/caddy/releases/download/v$CADDY/caddy_${CADDY}_linux_$CA.tar.gz" sha512sum $CS
	tar -xzf "$TAM/caddy.tgz" -C "$TAM" caddy
	install -m 755 "$TAM/caddy" "$CAI/bin/caddy"
fi

echo "3. Mã máy chủ (chỉ phần cần để chạy, khoảng 5 MB, không có map 3D)"
MOI=$TAM/moi; mkdir -p "$MOI/server" "$MOI/godot/"{scenes,data,characters}
cp -r "$NGUON/server/backend" "$NGUON/server/trien-khai" "$MOI/server/"
cp -r "$NGUON/godot/scripts" "$NGUON/godot/project.godot" "$MOI/godot/"
cp "$NGUON/godot/scenes/server.tscn" "$MOI/godot/scenes/"
cp "$NGUON/godot/data/vehicles.json" "$MOI/godot/data/"
cp "$NGUON/godot/characters/catalog.json" "$MOI/godot/characters/"
HOME=$TAM "$CAI/bin/godot" --headless --path "$MOI/godot" --import >"$TAM/nhap.log" 2>&1 || true
grep -q "SCRIPT ERROR" "$TAM/nhap.log" && { grep -A2 "SCRIPT ERROR" "$TAM/nhap.log" | head; echo "Mã máy chủ bị lỗi, giữ nguyên bản đang chạy"; exit 1; }
chmod -R a+rX "$MOI"

echo "4. Cấu hình"
if [ ! -f "$CFG/may-chu.cfg" ]; then
	sed -e "s|^public_host=\"\"|public_host=\"$MIEN\"|" -e 's|server/du-lieu|/var/lib/catba|g' "$NGUON/server/may-chu.mau.cfg" >"$CFG/may-chu.cfg"
fi
sed "s|^TEN_MIEN|$MIEN|" "$NGUON/server/trien-khai/Caddyfile.mau" >"$CFG/Caddyfile"

if [ -n "$GOC" ]; then
	rm -rf "$CAI/server" "$CAI/godot"; mv "$MOI/server" "$MOI/godot" "$CAI/"
	echo "Đã cài thử vào $GOC"; exit 0
fi

echo "5. Dừng bản cũ (có lưu nhân vật), thay mã, chạy lại"
systemctl stop catba-game catba-backend 2>/dev/null || true
rm -rf "$CAI/server" "$CAI/godot"; mv "$MOI/server" "$MOI/godot" "$CAI/"
chown -R root:root "$CAI" "$CFG"
chown -R catba:catba "$DL"; chmod 700 "$DL"
cp "$CAI"/server/trien-khai/catba-*.{service,timer} /etc/systemd/system/
systemctl daemon-reload
systemctl enable -q catba-backend catba-game catba-caddy catba-sao-luu.timer
systemctl restart catba-backend catba-caddy
sleep 3
systemctl restart catba-game catba-sao-luu.timer
if command -v ufw >/dev/null && ufw status | grep -q "Status: active"; then
	ufw allow 80/tcp >/dev/null; ufw allow 443/tcp >/dev/null; ufw allow 24600/udp >/dev/null
fi
# Ảnh Ubuntu của Oracle Cloud chặn sẵn bằng iptables (trừ cổng 22): thêm các cổng cần mở vào đầu và ghi lại
LUAT=/etc/iptables/rules.v4
if [ -f $LUAT ] && iptables -S INPUT | grep -q -- '-j REJECT'; then
	for c in "tcp 80" "tcp 443" "udp 24600"; do
		set -- $c
		iptables -C INPUT -p $1 --dport $2 -j ACCEPT 2>/dev/null || iptables -I INPUT 1 -p $1 --dport $2 -j ACCEPT
		grep -q -- "-A INPUT -p $1 .*--dport $2 -j ACCEPT" $LUAT || sed -i "0,/^-A INPUT/s//-A INPUT -p $1 -m $1 --dport $2 -j ACCEPT\n&/" $LUAT
	done
fi
sleep 8
for s in catba-backend catba-game catba-caddy; do printf '%-16s %s\n' $s "$(systemctl is-active $s || true)"; done
echo "Xong. Kiểm tra: bash $CAI/server/trien-khai/kiem-tra.sh $MIEN"
