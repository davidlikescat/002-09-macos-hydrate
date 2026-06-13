#!/bin/bash
#
# hydrate.1m.sh - 내 맞춤 휴식 리마인더 (SwiftBar)
# ------------------------------------------------------------------
#  - 메뉴바: 오늘 챙긴 누적 횟수 (파란 물방울)
#  - 알림  : 여러 멘트를 번갈아 (물/스트레칭/눈휴식/자세...) + 소리 + 빨간 메뉴바
#  - 시간  : 업무시간(아래 WORK_START~WORK_END)에만 울림. 그 외엔 조용.
#  파일명 .1m. = 화면 새로고침 주기(1분). 알림 간격과는 별개(INT_FILE).
#
# <bitbar.title>휴식 리마인더 (맞춤)</bitbar.title>
# <bitbar.version>3.0</bitbar.version>
# <bitbar.author>aicoder-lab</bitbar.author>
# <bitbar.desc>업무시간에만 물/스트레칭 등 멘트 로테이션 알림, 오늘 누적 카운트 표시.</bitbar.desc>

# ===================== 내 설정 (여기만 바꾸면 됨) =====================
WORK_START=9          # 업무 시작 시(0~23)
WORK_END=18           # 업무 종료 시(이 시각 전까지 알림). 예: 18 = 18시 직전까지
WEEKEND_OFF=false     # true 로 바꾸면 토·일 알림 안 함
DEFAULT_INTERVAL=1800 # 기본 알림 주기(초). 30분. 메뉴에서도 변경 가능
SNOOZE=600            # "10분 뒤 다시" (초)
SOUND="/System/Library/Sounds/Glass.aiff"   # 알림 소리. 바꾸려면 /System/Library/Sounds/ 안의 다른 파일
DROP_COLOR=dodgerblue # 대기중 물방울 색 (CSS 색이름 또는 #HEX)

# 번갈아 나올 멘트 - 자유롭게 추가/수정/삭제하세요
MENTIONS=(
  "물 한 잔 마시기"
  "일어나서 어깨 한 번 돌리기"
  "먼 곳 20초 바라보기 (눈 휴식)"
  "허리 펴고 자세 고쳐 앉기"
  "크게 기지개 한 번 켜기"
  "물 한 모금 + 깊게 숨쉬기"
  "손목·목 가볍게 풀기"
)
# ====================================================================

STATE_DIR="$HOME/.hydrate-reminder"
NEXT_FILE="$STATE_DIR/next"        # 다음 알림 epoch
INT_FILE="$STATE_DIR/interval"     # 현재 주기(초)
PAUSE_FILE="$STATE_DIR/paused"
FIRED_FILE="$STATE_DIR/fired"      # 이번 주기 이미 울렸는지 마커(=next 값)
COUNT_FILE="$STATE_DIR/count"      # "YYYY-MM-DD N" 오늘 누적
MIDX_FILE="$STATE_DIR/mindex"      # 다음에 쓸 멘트 인덱스
CURMSG_FILE="$STATE_DIR/curmsg"    # 이번 주기에 뽑힌 멘트
LASTDAY_FILE="$STATE_DIR/lastday"  # 마지막으로 본 날짜(자정 롤오버용)

mkdir -p "$STATE_DIR"
SELF="${SWIFTBAR_PLUGIN_PATH:-$0}"
now=$(date +%s)
today=$(date +%Y-%m-%d)
hour=$((10#$(date +%H)))
dow=$(date +%u)   # 1=월 ... 7=일

get_interval() {
  local v; v=$(cat "$INT_FILE" 2>/dev/null)
  if [[ "$v" =~ ^[0-9]+$ ]]; then echo "$v"; else echo "$DEFAULT_INTERVAL"; fi
}

# 오늘 누적 횟수 읽기 (날짜 바뀌면 0)
get_count() {
  local line d n
  line=$(cat "$COUNT_FILE" 2>/dev/null)
  d=${line%% *}; n=${line##* }
  if [ "$d" = "$today" ] && [[ "$n" =~ ^[0-9]+$ ]]; then echo "$n"; else echo 0; fi
}

# 지금이 업무시간인가
is_worktime() {
  if [ "$WEEKEND_OFF" = "true" ] && { [ "$dow" -eq 6 ] || [ "$dow" -eq 7 ]; }; then return 1; fi
  [ "$hour" -ge "$WORK_START" ] && [ "$hour" -lt "$WORK_END" ]
}

urlenc() { printf '%s' "$1" | od -An -v -tx1 | tr -d ' \n' | sed 's/../%&/g'; }

# 한 주기 1회: 소리 + 배너(뜨면 보너스). 인자=멘트
alert_once() {
  [ -f "$SOUND" ] && afplay "$SOUND" >/dev/null 2>&1 &
  local t b
  t=$(urlenc "잠깐 쉬어가기")
  b=$(urlenc "$1")
  open "swiftbar://notify?plugin=hydrate&title=$t&body=$b&silent=false" >/dev/null 2>&1
  osascript -e "display notification \"$1\" with title \"잠깐 쉬어가기\"" >/dev/null 2>&1
}

# --- 매일 00시 롤오버: 날짜가 바뀌면 카운트 0 + 멘트 처음부터 ---
if [ "$(cat "$LASTDAY_FILE" 2>/dev/null)" != "$today" ]; then
  echo "$today 0" > "$COUNT_FILE"
  echo 0 > "$MIDX_FILE"
  echo "$today" > "$LASTDAY_FILE"
fi

# --- 클릭 액션 ---
case "$1" in
  drink)  # 챙김 → 카운트 +1, 다음 주기로
    c=$(get_count); echo "$today $((c+1))" > "$COUNT_FILE"
    echo $((now + $(get_interval))) > "$NEXT_FILE"; rm -f "$PAUSE_FILE" "$FIRED_FILE" "$CURMSG_FILE"; exit 0 ;;
  minus)  # 실수 취소 → 카운트 -1 (0 미만 방지)
    c=$(get_count); [ "$c" -gt 0 ] && echo "$today $((c-1))" > "$COUNT_FILE"; exit 0 ;;
  snooze) echo $((now + SNOOZE)) > "$NEXT_FILE"; rm -f "$PAUSE_FILE" "$FIRED_FILE" "$CURMSG_FILE"; exit 0 ;;
  pause)  touch "$PAUSE_FILE"; rm -f "$FIRED_FILE"; exit 0 ;;
  resume) rm -f "$PAUSE_FILE" "$FIRED_FILE"; echo $((now + $(get_interval))) > "$NEXT_FILE"; exit 0 ;;
  setint) echo "$2" > "$INT_FILE"; echo $((now + $2)) > "$NEXT_FILE"; rm -f "$PAUSE_FILE" "$FIRED_FILE" "$CURMSG_FILE"; exit 0 ;;
  test)   echo $((now - 1)) > "$NEXT_FILE"; rm -f "$FIRED_FILE" "$CURMSG_FILE"; exit 0 ;;
esac

INTERVAL=$(get_interval)
COUNT=$(get_count)

# --- 일시정지 ---
if [ -f "$PAUSE_FILE" ]; then
  echo "| sfimage=pause.circle"
  echo "---"
  echo "일시정지됨 | color=gray"
  echo "오늘 챙긴 횟수: ${COUNT}회 | color=gray"
  echo "재개 | shell=\"$SELF\" param1=resume terminal=false refresh=true"
  exit 0
fi

# --- 업무시간 외: 조용히 카운트만 ---
if ! is_worktime; then
  echo "${COUNT} | sfimage=drop.fill sfcolor=gray"
  echo "---"
  echo "업무시간(${WORK_START}~${WORK_END}시) 외 — 알림 꺼짐 | color=gray"
  echo "오늘 챙긴 횟수: ${COUNT}회"
  echo "---"
  echo "지금 한 번 기록 (+1) | shell=\"$SELF\" param1=drink terminal=false refresh=true"
  echo "기록 -1 (되돌리기) | shell=\"$SELF\" param1=minus terminal=false refresh=true"
  echo "일시정지 | shell=\"$SELF\" param1=pause terminal=false refresh=true"
  exit 0
fi

# --- next 초기화 ---
if [ ! -f "$NEXT_FILE" ]; then echo $((now + INTERVAL)) > "$NEXT_FILE"; fi
next=$(cat "$NEXT_FILE" 2>/dev/null || echo $((now + INTERVAL)))
remaining=$((next - now))

# =========================================================
#  시간 됨(DUE): 멘트 1개 뽑아 알림 + 빨간 메뉴바 유지
# =========================================================
if [ "$remaining" -le 0 ]; then
  if [ "$(cat "$FIRED_FILE" 2>/dev/null)" != "$next" ]; then
    # 멘트 로테이션: 인덱스 읽어 멘트 선택 후 다음 인덱스 저장
    idx=$(cat "$MIDX_FILE" 2>/dev/null); [[ "$idx" =~ ^[0-9]+$ ]] || idx=0
    msg="${MENTIONS[$((idx % ${#MENTIONS[@]}))]}"
    echo "$msg" > "$CURMSG_FILE"
    echo $((idx + 1)) > "$MIDX_FILE"
    alert_once "$msg"
    echo "$next" > "$FIRED_FILE"
  fi
  msg=$(cat "$CURMSG_FILE" 2>/dev/null); [ -z "$msg" ] && msg="잠깐 쉬어가기"
  echo "쉬는 시간 | color=red sfimage=drop.fill sfcolor=red"
  echo "---"
  echo "${msg} | color=red"
  echo "오늘 챙긴 횟수: ${COUNT}회 | color=gray"
  echo "---"
  echo "완료 (+1, 다음 $((INTERVAL/60))분) | shell=\"$SELF\" param1=drink terminal=false refresh=true"
  echo "10분 뒤 다시 | shell=\"$SELF\" param1=snooze terminal=false refresh=true"
  echo "일시정지 | shell=\"$SELF\" param1=pause terminal=false refresh=true"
  exit 0
fi

# =========================================================
#  대기 중: 메뉴바엔 오늘 누적 카운트
# =========================================================
mins=$(( (remaining + 59) / 60 ))

echo "${COUNT} | sfimage=drop.fill sfcolor=${DROP_COLOR}"
echo "---"
echo "오늘 챙긴 횟수: ${COUNT}회"
echo "다음 알림까지 약 ${mins}분 | color=gray"
echo "현재 주기: $((INTERVAL/60))분 · 업무시간 ${WORK_START}~${WORK_END}시 | color=gray"
echo "---"
echo "지금 한 번 기록 (+1) | shell=\"$SELF\" param1=drink terminal=false refresh=true"
echo "기록 -1 (되돌리기) | shell=\"$SELF\" param1=minus terminal=false refresh=true"
echo "지금 바로 알림 테스트 | shell=\"$SELF\" param1=test terminal=false refresh=true"
echo "일시정지 | shell=\"$SELF\" param1=pause terminal=false refresh=true"
echo "---"
echo "주기 변경"
echo "-- 1분 (테스트) | shell=\"$SELF\" param1=setint param2=60 terminal=false refresh=true"
echo "-- 15분 | shell=\"$SELF\" param1=setint param2=900 terminal=false refresh=true"
echo "-- 30분 | shell=\"$SELF\" param1=setint param2=1800 terminal=false refresh=true"
echo "-- 45분 | shell=\"$SELF\" param1=setint param2=2700 terminal=false refresh=true"
echo "-- 60분 | shell=\"$SELF\" param1=setint param2=3600 terminal=false refresh=true"
