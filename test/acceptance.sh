#!/bin/zsh
set -uo pipefail
cd "$(dirname "$0")/.."
zmodload zsh/datetime
T0=$EPOCHREALTIME

APP=MyCalendar.app
BIN=""
DATA=""; BACKUPS=""
PASS=0; FAIL=0
BASE=""; LOG=""; PID=""

ok()  { echo "  ✅ $1"; PASS=$((PASS+1)) }
bad() { echo "  ❌ $1"; FAIL=$((FAIL+1)) }

ensure_app_built() {
    [[ "${MYCAL_APP_READY:-}" == "1" ]] && return 0
    ./scripts/build.sh --no-install || { echo "❌ 构建失败"; exit 1; }
}

begin_base() {
    export MYCAL_TEST_ENVIRONMENT=1
    BASE=$(mktemp -d "${TMPDIR:-/tmp}/$1.XXXXXX") || return 1
    LOG="$BASE/debug.log"
    local root="$BASE/root"
    mkdir -p "$root/data" "$root/backups" "$root/test/fixtures" || return 1
    cp -Rc "$APP" "$root/$APP" || return 1
    cp test/fixtures/mycalendar.json "$root/data/" || return 1
    cp test/fixtures/travel.json "$root/test/fixtures/" || return 1
    mkdir -p "$root/modules/Travel" && cp test/fixtures/travel.json "$root/modules/Travel/data.json" || return 1
    BIN="$root/$APP/Contents/MacOS/MyCalendar"
    DATA="$root/data/mycalendar.json"
    BACKUPS="$root/backups"
    [[ $BIN == "$BASE"/* && $DATA == "$BASE"/* && $BACKUPS == "$BASE"/* ]] || return 1
}

launch_app() {
    [[ -n "$BASE" && "$BIN" == "$BASE/root/$APP/Contents/MacOS/MyCalendar" ]] || return 1
    "$BIN" > "$BASE/stdout.log" 2>&1 &
    PID=$!
    wait_log "启动完成" 10 || { bad "启动超时"; return 1; }
}

stop_app() {
    [[ -n "$PID" ]] || return 0
    local victim=$PID
    kill "$victim" 2>/dev/null
    for _ in {1..50}; do
        kill -0 "$victim" 2>/dev/null || break
        sleep 0.05
    done
    kill -9 "$victim" 2>/dev/null
    wait "$victim" 2>/dev/null
    PID=""
}

wait_log() {
    local pattern=$1 timeout=${2:-10} n1
    local deadline=$(( EPOCHREALTIME + timeout ))
    while (( EPOCHREALTIME < deadline )); do
        n1=$(grep -c "$pattern" "$LOG" 2>/dev/null); n1=${n1:-0}
        (( n1 > 0 )) && return 0
        sleep 0.05
    done
    return 1
}

append_task() {
    python3 - "$DATA" "$1" "$2" <<'PYEOF'
import json, sys, uuid
path, day, text = sys.argv[1], sys.argv[2], sys.argv[3]
d = json.load(open(path, encoding="utf-8"))
d.setdefault('days', {}).setdefault(day, []).append({
    "id": str(uuid.uuid4()).upper(),
    "text": text,
    "done": False,
})
json.dump(d, open(path, 'w', encoding="utf-8"), ensure_ascii=False, indent=2, sort_keys=True)
PYEOF
}

check_window() {
    local out rc rg tg
    out=$("$PROBE" "$PID" 2>/dev/null); rc=$?
    if [[ $rc -ne 0 ]]; then bad "窗口检查失败: ${out:-无输出}"; return 1; fi
    ok "$out"
    rg=$(echo "$out" | sed -E 's/.*right_gap=([-0-9.]+).*/\1/')
    tg=$(echo "$out" | sed -E 's/.*top_gap=([-0-9.]+).*/\1/')
    if awk -v r="$rg" -v t="$tg" 'BEGIN{exit !(r-16<1.5 && 16-r<1.5 && t-12<1.5 && 12-t<1.5)}'; then
        ok "窗口锚定在右上角（右边距 ${rg}pt，上边距 ${tg}pt）"
    else
        bad "窗口未锚定在右上角（右边距 ${rg}pt，上边距 ${tg}pt）"
    fi
}

cleanup() {
    stop_app
    [[ -n "$BASE" ]] && rm -rf "$BASE"
}
trap cleanup EXIT

echo "== MyCalendar 验收测试 =="
ensure_app_built
begin_base mycal-accept || exit 1
PROBE=.build/window_probe
[[ -x $PROBE && ! test/window_probe.swift -nt $PROBE ]] || swiftc -O test/window_probe.swift -o "$PROBE" > /dev/null 2>&1 || { echo "窗口探针编译失败"; exit 1; }

TODAY=$(date +%Y-%m-%d)
N0=$(python3 -c "import json;d=json.load(open('$DATA'));print(sum(len(v) for v in d['days'].values()))" 2>/dev/null || echo 0)

export MYCAL_DEBUG_LOG="$LOG"
launch_app || exit 1

if kill -0 "$PID" 2>/dev/null; then ok "启动后进程存活"; else bad "启动后进程不存在"; fi
check_window
if [[ -f "$BACKUPS/mycalendar-$TODAY.json" ]]; then ok "启动时创建了每日快照"; else bad "未创建每日快照"; fi

append_task "2099-01-01" "验收测试标记任务"
if wait_log "外部修改已重载" 10; then ok "外部手改 JSON 已自动重载"; else bad "外部修改未被重载（10 秒内）"; fi
if grep -q "任务=$((N0 + 1))" "$LOG" 2>/dev/null; then
    ok "重载后任务数正确（$((N0 + 1)) 条）"
else
    bad "重载后任务数与预期不符"
fi

stop_app

"$BIN" --verify-data > "$BASE/verify.log" 2>&1 &
"$BIN" travel --verify-data > "$BASE/travel-verify.log" 2>&1 &
"$BIN" travel --export-pdf "$BASE/trip.pdf" > "$BASE/pdf.log" 2>&1 &
wait

if grep -q "✓ 数据文件读取正常" "$BASE/verify.log"; then ok "数据文件自检通过"; else bad "数据文件自检失败: $(<$BASE/verify.log)"; fi
if grep -q "✓ 数据文件读取正常" "$BASE/travel-verify.log"; then ok "旅行数据自检通过"; else bad "旅行数据自检失败: $(<$BASE/travel-verify.log)"; fi
if head -c 5 "$BASE/trip.pdf" 2>/dev/null | grep -q "%PDF"; then ok "旅行 PDF 导出正常"; else bad "旅行 PDF 导出失败: $(<$BASE/pdf.log)"; fi

echo "== 结果：通过 $PASS 项，失败 $FAIL 项（用时 $(( EPOCHREALTIME - T0 )) 秒）=="
(( FAIL == 0 ))
