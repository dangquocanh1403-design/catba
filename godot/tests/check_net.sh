#!/bin/bash
# Bài thử mạng thật: 1 Backend + 1 máy chủ game + 2 máy khách đầy đủ. Chạy ở gốc repo: bash godot/tests/check_net.sh [ảnh.png]
# GOI=/thư-mục/opt/catba: dùng máy chủ đã đóng gói bằng server/trien-khai/cai-dat.sh thay cho mã trong repo.
export SCENE; N=${N:-0}; T=$(mktemp -d); cd "$(dirname "$0")/../.." || exit 1
export CATBA_DATA=$T CATBA_API_PORT=$((18790 + N)) CATBA_HASH_ROUNDS=20000
node --no-warnings server/backend/may-chu.mjs >"$T/api.log" 2>&1 & API=$!
sleep 1
sed -e "s|^url=.*|url=\"http://127.0.0.1:$((18790 + N))\"|" -e "s|server/du-lieu|$T|" -e "s|^port=.*|port=$((24690 + N))|" server/may-chu.mau.cfg >"$T/mc.cfg"
game() { ${GOI:+$GOI/bin/}godot --headless --path ${GOI:+$GOI/}godot res://scenes/server.tscn -- --config="$T/mc.cfg" >>"$T/game.log" 2>&1 & GAME=$!; }
game; sleep 6
grep -q "mở ở cổng" "$T/game.log" || { cat "$T/game.log"; kill $API; exit 1; }
export CATBA_BACKEND=http://127.0.0.1:$((18790 + N))
if [ -n "$LOGIN" ]; then # chỉ thử màn hình đăng nhập, chat (2 phút)
  HOME=$T/vao timeout 240 godot --headless --path godot -s res://tests/net_login.gd -- --account --no-traffic --no-animals --no-bathers >"$T/vao.log" 2>&1; R=$?
  touch "$T/dung-lai"; wait $GAME; kill $API
  grep -E "^\[vao\]|SCRIPT ERROR|at: .*(net|account)" "$T/vao.log"; grep -vE "^Godot|^$" "$T/game.log"; echo "log: $T"; exit $R
fi
if [ -n "$CARS$GOODS$SCENE" ]; then # chỉ thử xe, hoặc chỉ thử tiền, balo, máu, đánh nhau (2 phút)
  test=net_cars; [ -n "$GOODS" ] && test=net_goods; [ -n "$SCENE" ] && test=net_scene
  for r in lai nhin; do
    mkdir -p "$T/$r"
    curl -s --noproxy 127.0.0.1 "$CATBA_BACKEND/v1/register" -d "{\"username\":\"thu_$r\",\"password\":\"matkhau_88x\"}" >/dev/null
    [ -n "$CARS$SCENE" ] && node --no-warnings server/backend/quyen.mjs thu_$r admin
    how=(--headless); [ "$r$1" != "$r" ] && [ $r = nhin ] && how=(--rendering-method gl_compatibility --resolution 1280x720)
    (HOME=$T/$r CATBA_USER=thu_$r CATBA_PASS=matkhau_88x CATBA_NAME="Bạn $r" timeout 200 $([ ${#how[@]} -gt 1 ] && echo xvfb-run -a) godot "${how[@]}" --path godot -s res://tests/$test.gd -- --new-bag $([ -z "$SCENE" ] && echo --no-traffic) --no-bathers --no-animals --quality=0 --role=$r ${1:+--pic=$1} >"$T/$r.log" 2>&1; echo $? >"$T/$r.ma") &
  done
  while [ ! -f "$T/lai.ma" ] || [ ! -f "$T/nhin.ma" ]; do sleep 1; grep -qE "Parse Error" "$T"/*.log && break; done
  touch "$T/dung-lai"; wait $GAME; kill $API
  grep -hE "^\[(lai|nhin)\]" "$T/lai.log" "$T/nhin.log"; grep -vE "^Godot|^$" "$T/game.log"; grep -hE "SCRIPT ERROR|Parse Error" -A2 "$T"/*.log | sort | uniq -c | head -20
  echo "log: $T"; exit $(($(cat "$T/lai.ma") + $(cat "$T/nhin.ma")))
fi
play() { HOME=$T/$1 CATBA_USER=thu_$1 CATBA_PASS=matkhau_88x CATBA_NAME="$2" timeout 200 godot ${3:---headless} --path godot -s res://tests/net_play.gd -- --new-bag --no-traffic --no-bathers --no-animals --role=$1 "${@:4}"; }
mkdir -p "$T/xem" "$T/di"
if [ -n "$1" ]; then
  HOME=$T/xem CATBA_USER=thu_xem CATBA_PASS=matkhau_88x CATBA_NAME="Bạn Xem" xvfb-run -a godot --rendering-method gl_compatibility --resolution 1280x720 --path godot -s res://tests/net_play.gd -- --new-bag --no-traffic --no-bathers --no-animals --quality=0 --role=xem --pic="$1" >"$T/xem.log" 2>&1 & A=$!
else play xem "Bạn Xem" >"$T/xem.log" 2>&1 & A=$!; fi
play di "Bạn Đi" >"$T/di.log" 2>&1; R=$?
grep -q "Parse Error" "$T/di.log" && { grep -A1 "Parse Error" "$T/di.log"; kill $GAME $API $A; exit 1; }
sleep 3
if [ -n "$KILL" ]; then kill -9 $GAME; else touch "$T/dung-lai"; fi # KILL=1: máy chủ chết đột ngột
wait $GAME; sleep 2; game
node --no-warnings server/backend/quyen.mjs thu_di admin
cp -r "$T/di" "$T/ve"; export CATBA_AT=$(grep -oP "CUỐI \K.*" "$T/di.log")
(HOME=$T/ve CATBA_USER=thu_di CATBA_PASS=matkhau_88x timeout 200 godot --headless --path godot -s res://tests/net_play.gd -- --new-bag --no-traffic --no-bathers --no-animals --role=ve >"$T/ve.log" 2>&1) & V=$!
wait $A; R2=$?; wait $V; R2=$((R2 + $?))
sleep 1; touch "$T/dung-lai"; (sleep 20; kill $GAME) 2>/dev/null & wait $GAME; kill $API
grep -hE "^\[(xem|di|ve)\]" "$T/di.log" "$T/ve.log" "$T/xem.log"; grep -vE "^Godot|^$" "$T/game.log"; grep -hE "SCRIPT ERROR|at: .*net|Parse Error" "$T"/*.log | sort | uniq -c | head -20
node --no-warnings -e "const {DatabaseSync:D}=require('node:sqlite');for(const r of new D('$T/catba.sqlite').prepare('select id,name,state from characters').all())console.log('LƯU',r.id,r.name,r.state)"
echo "log: $T"; exit $((R + R2))
