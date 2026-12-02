#!/usr/bin/env bash
set -u

uid=$(id -u)
to=/tmp/audacity_script_pipe.to.$uid
from=/tmp/audacity_script_pipe.from.$uid
timeout_s=${AUD_TIMEOUT:-120}

die() {
  printf 'audacity: %s\n' "$*" >&2
  exit 2
}

usage() {
  cat >&2 <<'EOF'
usage: audacity.sh send 'Command: Key=Value ...'
       audacity.sh get tracks|clips|selection|labels|commands|preferences
       audacity.sh select START END
       audacity.sh help COMMAND
EOF
  exit 2
}

[[ -p $to && -p $from ]] || die "script pipe missing; start Audacity with mod-script-pipe enabled"
pgrep -x audacity >/dev/null || die "audacity is not running"

exec 3<>"$to" 4<>"$from"
exec 9>"${XDG_RUNTIME_DIR:-/tmp}/audacity-script-$uid.lock"
flock -w 30 9 || die "script pipe held by another client"

send() {
  [[ $1 == *$'\n'* ]] && die "one command per call"
  printf '%s\n' "$1" >&3 || die "write to script pipe failed"
  local line
  while IFS= read -r -t "$timeout_s" line <&4; do
    case $line in
      'BatchCommand finished: OK') return 0 ;;
      'BatchCommand finished: Failed!') return 1 ;;
    esac
    printf '%s\n' "$line"
  done
  printf 'audacity: no reply in %ss\n' "$timeout_s" >&2
  return 3
}

case ${1:-} in
  send)
    shift
    [[ $# -ge 1 ]] || usage
    send "$*"
    ;;
  get)
    [[ $# == 2 ]] || usage
    send "GetInfo: Type=$2 Format=JSON"
    ;;
  select)
    [[ $# == 3 ]] || usage
    [[ $2 =~ ^-?[0-9]+([.][0-9]+)?$ && $3 =~ ^-?[0-9]+([.][0-9]+)?$ ]] || die "START and END must be seconds"
    send "SelectTime: Start=$2 End=$3 RelativeTo=ProjectStart"
    ;;
  help)
    [[ $# == 2 ]] || usage
    send "Help: Command=$2"
    ;;
  *)
    usage
    ;;
esac
