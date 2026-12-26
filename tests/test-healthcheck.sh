#!/usr/bin/env bash
set -euo pipefail

ROOT=$(cd "$(dirname "$0")/.." && pwd)
HEALTHCHECK="${ROOT}/scripts/healthcheck.sh"
failures=0

pass() { printf 'ok %s\n' "$1"; }
fail() { printf 'not ok %s\n' "$1"; failures=$((failures + 1)); }

python3 - <<'PY' &
import socket
import threading

HOST, PORT = "127.0.0.1", 1143
seen = {"logout": False}

def handle(conn):
    conn.sendall(b"* OK IMAP ready\r\n")
    data = b""
    while b"\n" not in data:
        chunk = conn.recv(1024)
        if not chunk:
            break
        data += chunk
    if b"a LOGOUT" in data:
        seen["logout"] = True
        conn.sendall(b"* BYE\r\na OK LOGOUT completed\r\n")
    conn.close()

sock = socket.socket()
sock.setsockopt(socket.SOL_SOCKET, socket.SO_REUSEADDR, 1)
sock.bind((HOST, PORT))
sock.listen(5)
sock.settimeout(8)
try:
    while True:
        conn, _ = sock.accept()
        threading.Thread(target=handle, args=(conn,), daemon=True).start()
except socket.timeout:
    pass
finally:
    sock.close()
    raise SystemExit(0 if seen["logout"] else 2)
PY
server_pid=$!

for _ in $(seq 1 50); do
  if python3 -c "import socket; s=socket.create_connection(('127.0.0.1', 1143), 0.2); s.close()" 2>/dev/null; then
    break
  fi
  sleep 0.1
done

if "${HEALTHCHECK}"; then
  pass "healthcheck succeeds after IMAP greeting and LOGOUT"
else
  fail "healthcheck succeeds after IMAP greeting and LOGOUT"
fi

if wait "${server_pid}"; then
  pass "fake IMAP server observed a LOGOUT"
else
  fail "fake IMAP server observed a LOGOUT"
fi

if "${HEALTHCHECK}"; then
  fail "healthcheck fails when IMAP is not listening"
else
  pass "healthcheck fails when IMAP is not listening"
fi

if [ "${failures}" -ne 0 ]; then
  exit 1
fi
