#!/bin/zsh
[ -n "${ZSH_VERSION:-}" ] || exec /bin/zsh "$0" "$@"
set -uo pipefail
cd "$(dirname "$0")/.."
zmodload zsh/datetime
T0=$EPOCHREALTIME

APP=MyCalendar.app
BIN=""
DATA=""; BACKUPS=""
PASS=0; FAIL=0
BASE=""; LOG=""; PID=""; HELPER_PID=""; PDF_PID=""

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
    mkdir -p "$root/data" "$root/backups" "$root/test/fixtures" "$root/modules/Travel" || return 1
    cp -Rc "$APP" "$root/$APP" || return 1
    cp test/fixtures/mycalendar.json "$root/data/" || return 1
    cp test/fixtures/travel.json "$root/test/fixtures/" || return 1
    cp test/fixtures/travel.json "$root/modules/Travel/data.json" || return 1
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
    for _ in {1..200}; do
        kill -0 "$victim" 2>/dev/null || break
        sleep 0.01
    done
    kill -9 "$victim" 2>/dev/null
    wait "$victim" 2>/dev/null
    PID=""
}

stop_helper() {
    [[ -n "$HELPER_PID" ]] || return 0
    local victim=$HELPER_PID
    kill "$victim" 2>/dev/null
    for _ in {1..200}; do
        kill -0 "$victim" 2>/dev/null || break
        sleep 0.01
    done
    kill -9 "$victim" 2>/dev/null
    wait "$victim" 2>/dev/null
    HELPER_PID=""
}

wait_log() {
    local pattern=$1 timeout=${2:-10} content
    local deadline=$(( EPOCHREALTIME + timeout ))
    while (( EPOCHREALTIME < deadline )); do
        if [[ -f $LOG ]]; then
            content=$(<"$LOG")
            [[ $content == *"$pattern"* ]] && return 0
        fi
        sleep 0.01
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

probe_window() {
    local pid=${1:-$PID} mode=${2:-}
    local out
    for _ in {1..60}; do
        if out=$("$PROBE" "$pid" ${mode:+$mode} 2>/dev/null); then
            print -r -- "$out"
            return 0
        fi
        kill -0 "$pid" 2>/dev/null || break
        sleep 0.02
    done
    print -r -- "${out:-无输出}"
    return 1
}

check_module_app() {
    local id=$1 name=$2 title=$3
    local dir="$BASE/root/$APP/Contents/Applications/$name.app"
    local plist="$dir/Contents/Info.plist"
    local actual_id actual_title
    actual_id=$(plutil -extract CFBundleIdentifier raw -o - "$plist" 2>/dev/null)
    actual_title=$(plutil -extract CFBundleDisplayName raw -o - "$plist" 2>/dev/null)
    if [[ -x $dir/Contents/MacOS/MyCalendar && $actual_id == "com.xiaoqinfan.mycalendar.$id" && $actual_title == "$title" ]]; then
        ok "独立应用：$title"
    else
        bad "独立应用配置错误：$title"
    fi
}

check_window() {
    local out rg tg
    out=$(probe_window) || { bad "窗口检查失败: $out"; return 1; }
    ok "$out"
    rg=${${out#*right_gap=}%% *}
    tg=${out##*top_gap=}
    if [[ -n $rg && -n $tg ]] && (( rg > 14.5 && rg < 17.5 && tg > 10.5 && tg < 13.5 )); then
        ok "窗口锚定在右上角（右边距 ${rg}pt，上边距 ${tg}pt）"
    else
        bad "窗口未锚定在右上角（右边距 ${rg}pt，上边距 ${tg}pt）"
    fi
}

cleanup() {
    stop_app
    stop_helper
    if [[ -n "$PDF_PID" ]]; then
        kill "$PDF_PID" 2>/dev/null
        wait "$PDF_PID" 2>/dev/null
    fi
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
"$BIN" travel --export-pdf "$BASE/trip.pdf" > "$BASE/pdf.log" 2>&1 &
PDF_PID=$!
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

check_module_app travel Travel 旅行
check_module_app album Album 暗房
check_module_app books Books 书房
check_module_app research Research 科研

HELPER="$BASE/root/$APP/Contents/Applications/Books.app/Contents/MacOS/MyCalendar"
"$HELPER" > "$BASE/books.log" 2>&1 &
HELPER_PID=$!
if out=$(probe_window "$HELPER_PID" normal); then
    ok "书房独立应用窗口：$out"
else
    bad "书房独立应用窗口检查失败：$out"
fi
stop_helper

"$BIN" --verify-data > "$BASE/verify.log" 2>&1 &
"$BIN" travel --verify-data > "$BASE/travel-verify.log" 2>&1 &
wait "$PDF_PID" 2>/dev/null
PDF_PID=""
wait

if grep -q "✓ 数据文件读取正常" "$BASE/verify.log"; then ok "数据文件自检通过"; else bad "数据文件自检失败: $(<$BASE/verify.log)"; fi
if grep -q "✓ 数据文件读取正常" "$BASE/travel-verify.log"; then ok "旅行数据自检通过"; else bad "旅行数据自检失败: $(<$BASE/travel-verify.log)"; fi
if head -c 5 "$BASE/trip.pdf" 2>/dev/null | grep -q "%PDF"; then ok "旅行 PDF 导出正常"; else bad "旅行 PDF 导出失败: $(<$BASE/pdf.log)"; fi

echo "== 结果：通过 $PASS 项，失败 $FAIL 项（用时 $(( EPOCHREALTIME - T0 )) 秒）=="
(( FAIL == 0 ))
