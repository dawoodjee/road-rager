#!/bin/bash
# Runs every suite in parallel, each with its own throw-away home folder so real saves are never touched.
# Any engine or script error in the output counts as a failure, except in "break", which causes them on purpose.
cd "$(dirname "$0")/.." || exit 1
OUT=$(mktemp -d)
mkdir -p "$OUT/import" && HOME="$OUT/import" godot --headless --path . --import >/dev/null 2>&1
run() {
  local log="$OUT/$1-$2.log"
  mkdir -p "$OUT/home-$1-$2"
  local guard=()
  case $1 in sound|memory) [ -f /usr/lib/libgmalloc.dylib ] && guard=(DYLD_INSERT_LIBRARIES=/usr/lib/libgmalloc.dylib MALLOC_STRICT_SIZE=1);; esac
  for g in "${guard[@]}"; do local "$g"; export "${g%%=*}"; done
  HOME="$OUT/home-$1-$2" SUITE=$1 SHARD=$2 perl -e 'alarm 400; exec @ARGV' godot --headless --path . -s tests/run_tests.gd >"$log" 2>&1
  echo "exit $?" >>"$log"
}
JOBS=("save 0" "rules 0" "layout 0" "abuse 0" "abuse 1" "abuse 2" "bot 0" "bot 1" "human 0" "human 1" "duel 0" "duel 1" "duel 2" "duel 3" "junk 0" "junk 1" "balance 0" "sound 0" "memory 0" "memory 1" "solid 0" "solid 1" "levels 0" "levels 1" "levels 2" "levels 3" "levels 4" "break 0" "audience 0" "endless 0" "endless 1" "endless 2" "knockout 0" "knockout 1" "knockout 2" "knockout 3" "bosses 0" "villains 0" "rage 0" "surprise 0" "missile 0" "missile 1" "missile 2" "missile 3" "verge 0" "guests 0" "goals 0" "scenes 0" "sprint 0" "folk 0" "legends 0" "trips 0" "trips 1" "trips 2" "trips 3" "trips 4" "trips 5" "trips 6" "trips 7" "trips 8" "trips 9" "trips 10" "trips 11" "trips 12" "trips 13" "trips 14" "trips 15" "trips 16" "trips 17" "trips 18" "trips 19" "trips 20" "trips 21" "trips 22" "trips 23" "trips 24" "trips 25" "trips 26" "trips 27" "trips 28" "seasons 0" "account 0" "eras 0" "gift 0" "signs 0" "pack 0" "pack 1" "pack 2" "pack 3")
export OUT; export -f run
# As many at a time as there are cores: more only makes a busy machine miss its time limits
(printf "%s\n" "${JOBS[@]}" | xargs -P "$(getconf _NPROCESSORS_ONLN)" -L 1 bash -c 'run "$1" "$2"' _) &
(python3 tests/relay_test.py >"$OUT/relay-0.log" 2>&1; echo "exit $?" >>"$OUT/relay-0.log") &
wait
run wire 0 # real sockets in real time: alone, or a busy machine makes it fail
run packwire 0
bad=0
for log in "$OUT"/*.log; do
  grep -hE "^(RESULT|BOT|FAIL)" "$log"
  if ! grep -q "^exit 0" "$log" || ! grep -q "^RESULT" "$log" || { [[ $log != *break* ]] && grep -qE "ERROR:" "$log"; }; then
    bad=1; echo "BROKEN $(basename "$log")"; grep -hE -A4 "ERROR:" "$log" | head -12
  fi
done
[ -n "$KEEP" ] && echo "logs in $OUT" || rm -rf "$OUT"
[ $bad = 0 ] && echo "ALL GREEN" || { echo "RED"; exit 1; }
