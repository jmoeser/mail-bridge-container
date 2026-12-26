#!/usr/bin/env bash
set -euo pipefail

if [ -r /proc/1/cmdline ]; then
  cmdline=$(tr '\0' ' ' </proc/1/cmdline)
  case " ${cmdline} " in
    *" init "*|*" --cli "*|*" -c "*)
      exit 0
      ;;
  esac
fi

probe_imap() {
  { exec 3<>/dev/tcp/127.0.0.1/1143; } 2>/dev/null || return 1
  IFS= read -r -t 3 -u 3 _ || return 1
  printf 'a LOGOUT\r\n' >&3 || return 1
  while IFS= read -r -t 2 -u 3 _; do :; done
  exec 3<&- 3>&-
}

probe_imap
