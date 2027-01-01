#!/bin/bash
# Thử tải tăng dần: bash godot/tests/check_load.sh "25 50 100" [--wide]   Máy thử và máy chủ dùng chung CPU nên số thật trên VPS riêng sẽ khá hơn.
T=$(mktemp -d); cd "$(dirname "$0")/../.." || exit 1
export CATBA_STEPS=${1:-25 50 100} CATBA_DATA=$T CATBA_API_PORT=18795 CATBA_HASH_ROUNDS=1000 CATBA_TOKENS=$T/phien.txt; N=${CATBA_STEPS##* }
node --no-warnings --input-type=module -e "
import { Kho } from '$PWD/server/backend/kho.mjs'; import { createHash, randomBytes } from 'node:crypto'; import { writeFileSync } from 'node:fs'
const k = new Kho('$T/catba.sqlite'), out = []
for (let i = 0; i < $N; i++) { const a = k.addAccount('may' + i, 'x'), t = randomBytes(32).toString('base64url'); k.addSession(createHash('sha256').update(t).digest('hex'), a.id, Date.now() + 1e7); k.putCharacter(a.id, 'Máy ' + i, {}); out.push(t) }
writeFileSync('$CATBA_TOKENS', out.join('\n')); k.close()"
node --no-warnings server/backend/may-chu.mjs >"$T/api.log" 2>&1 & API=$!
sleep 1
sed -e "s|^url=.*|url=\"http://127.0.0.1:18795\"|" -e "s|server/du-lieu|$T|" -e "s|^port=.*|port=24695|" -e "s|^max_players=.*|max_players=$N|" -e "s|^save_every=.*|save_every=10.0\nstats_every=5.0|" server/may-chu.mau.cfg >"$T/mc.cfg"
godot --headless --path godot res://scenes/server.tscn -- --config="$T/mc.cfg" >"$T/game.log" 2>&1 & GAME=$!
for i in $(seq 20); do grep -q "mở ở cổng" "$T/game.log" && break; sleep 0.5; done
CATBA_BACKEND=http://127.0.0.1:18795 CATBA_USER=x timeout 280 godot --headless --path godot -s res://tests/net_load.gd -- $2 >"$T/may.log" 2>&1
touch "$T/dung-lai"; (sleep 20; kill $GAME) 2>/dev/null & wait $GAME; kill $API
grep -E "^BẬC|SCRIPT ERROR|Parse Error|res://tests" "$T/may.log" | head -20; grep -E "SỐ LIỆU|BẤT|LỖI|CHƯA" "$T/game.log" | head -60; grep -E "SCRIPT ERROR" -A2 "$T/game.log" | head; echo "log: $T"
