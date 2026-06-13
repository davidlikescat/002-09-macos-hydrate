#!/bin/bash
#
# hydrate.1m.sh - 물/스트레칭 리마인더 (SwiftBar)
# 시간이 되면 (1) 메뉴바가 빨갛게 "물 마실 시간"으로 바뀌고 클릭 전까지 유지,
# (2) 소리(afplay) 재생, (3) 배너 알림은 보너스로 시도.
# 파일명 .1m. = SwiftBar 화면 새로고침 주기(1분). 알림 간격과는 별개(INT_FILE).
#
# <bitbar.title>물/스트레칭 리마인더</bitbar.title>
# <bitbar.version>2.0</bitbar.version>
# <bitbar.author>aicoder-lab</bitbar.author>
# <bitbar.desc>N분마다 물 마시기/스트레칭 알림. 메뉴바 색+소리로 알림.</bitbar.desc>

STATE_DIR="$HOME/.hydrate-reminder"
NEXT_FILE="$STATE_DIR/next"        # 다음 알림 epoch
INT_FILE="$STATE_DIR/interval"     # 현재 알림 주기(초) - 메뉴에서 변경
PAUSE_FILE="$STATE_DIR/paused"
FIRED_FILE="$STATE_DIR/fired"      # 이번 주기에 이미 소리/알림 냈는지 마커
DEFAULT_INTERVAL=${HYDRATE_INTERVAL:-1800}   # 최초 1회 기본 30분
SNOOZE=600                                    # 스누즈 10분
SOUND="/System/Library/Sounds/Glass.aiff"

mkdir -p "$STATE_DIR"
SELF="${SWIFTBAR_PLUGIN_PATH:-$0}"
now=$(date +%s)

get_interval() {
  local v; v=$(cat "$INT_FILE" 2>/dev/null)
  if [[ "$v" =~ ^[0-9]+$ ]]; then echo "$v"; else echo "$DEFAULT_INTERVAL"; fi
}

urlenc() { printf '%s' "$1" | od -An -v -tx1 | tr -d ' \n' | sed 's/../%&/g'; }

# 한 주기에 1회만: 소리 + 배너 알림 (배너는 뜨면 보너스)
alert_once() {
  [ -f "$SOUND" ] && afplay "$SOUND" >/dev/null 2>&1 &
  local t b
  t=$(urlenc "잠깐 쉬어가기")
  b=$(urlenc "물 한 잔 마시고 스트레칭 한 번 하세요")
  open "swiftbar://notify?plugin=hydrate&title=$t&body=$b&silent=false" >/dev/null 2>&1
  osascript -e 'display notification "물 한 잔 마시고 스트레칭 한 번 하세요" with title "잠깐 쉬어가기"' >/dev/null 2>&1
}

# --- 클릭 액션 처리 (처리 후 FIRED 마커 제거) ---
case "$1" in
  drink)  echo $((now + $(get_interval))) > "$NEXT_FILE"; rm -f "$PAUSE_FILE" "$FIRED_FILE"; exit 0 ;;
  snooze) echo $((now + SNOOZE))          > "$NEXT_FILE"; rm -f "$PAUSE_FILE" "$FIRED_FILE"; exit 0 ;;
  pause)  touch "$PAUSE_FILE"; rm -f "$FIRED_FILE"; exit 0 ;;
  resume) rm -f "$PAUSE_FILE" "$FIRED_FILE"; echo $((now + $(get_interval))) > "$NEXT_FILE"; exit 0 ;;
  setint) echo "$2" > "$INT_FILE"; echo $((now + $2)) > "$NEXT_FILE"; rm -f "$PAUSE_FILE" "$FIRED_FILE"; exit 0 ;;
  test)   echo $((now - 1)) > "$NEXT_FILE"; rm -f "$FIRED_FILE"; exit 0 ;;
esac

INTERVAL=$(get_interval)

# --- 일시정지 상태 ---
if [ -f "$PAUSE_FILE" ]; then
  echo "| sfimage=pause.circle"
  echo "---"
  echo "일시정지됨 | color=gray"
  echo "재개 | shell=\"$SELF\" param1=resume terminal=false refresh=true"
  exit 0
fi

# --- next 초기화 ---
if [ ! -f "$NEXT_FILE" ]; then echo $((now + INTERVAL)) > "$NEXT_FILE"; fi
next=$(cat "$NEXT_FILE" 2>/dev/null || echo $((now + INTERVAL)))
remaining=$((next - now))

# =========================================================
#  시간 됨 (DUE): 메뉴바 빨갛게 + 소리, 클릭 전까지 유지
# =========================================================
if [ "$remaining" -le 0 ]; then
  # 이번 주기에 아직 안 울렸으면 1회 알림
  if [ "$(cat "$FIRED_FILE" 2>/dev/null)" != "$next" ]; then
    alert_once
    echo "$next" > "$FIRED_FILE"
  fi
  echo "물 마실 시간 | color=red sfimage=drop.fill"
  echo "---"
  echo "지금 쉬는 시간입니다 | color=red"
  echo "물 한 잔 마시고 스트레칭 한 번 | color=red"
  echo "---"
  echo "마셨음 (다음 $((INTERVAL/60))분) | shell=\"$SELF\" param1=drink terminal=false refresh=true"
  echo "10분 뒤 다시 | shell=\"$SELF\" param1=snooze terminal=false refresh=true"
  echo "일시정지 | shell=\"$SELF\" param1=pause terminal=false refresh=true"
  exit 0
fi

# =========================================================
#  대기 중: 남은 시간 카운트다운
# =========================================================
mins=$(( (remaining + 59) / 60 ))

echo "${mins}m | sfimage=drop.fill"
echo "---"
echo "다음 알림까지 약 ${mins}분 | color=gray"
echo "현재 주기: $((INTERVAL/60))분 | color=gray"
echo "---"
echo "지금 물 마심 (리셋) | shell=\"$SELF\" param1=drink terminal=false refresh=true"
echo "지금 바로 알림 테스트 | shell=\"$SELF\" param1=test terminal=false refresh=true"
echo "일시정지 | shell=\"$SELF\" param1=pause terminal=false refresh=true"
echo "---"
echo "주기 변경"
echo "-- 1분 (테스트) | shell=\"$SELF\" param1=setint param2=60 terminal=false refresh=true"
echo "-- 15분 | shell=\"$SELF\" param1=setint param2=900 terminal=false refresh=true"
echo "-- 30분 | shell=\"$SELF\" param1=setint param2=1800 terminal=false refresh=true"
echo "-- 60분 | shell=\"$SELF\" param1=setint param2=3600 terminal=false refresh=true"
