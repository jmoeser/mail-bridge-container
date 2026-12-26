#!/usr/bin/env bash
set -euo pipefail

ROOT=$(cd "$(dirname "$0")/.." && pwd)
IMAGE=${1:-mail-bridge:ci}
BRIDGE_VERSION=$(awk '/^ARG BRIDGE_VERSION=/{sub(/^ARG BRIDGE_VERSION=v/,""); print; exit}' "${ROOT}/Dockerfile")
failures=0

pass() { printf 'ok %s\n' "$1"; }
fail() { printf 'not ok %s\n' "$1"; failures=$((failures + 1)); }

user=$(docker image inspect --format '{{.Config.User}}' "${IMAGE}")
if [ "${user}" = "bridge" ]; then
  pass "image user is bridge"
else
  fail "image user is bridge (got ${user})"
fi

uid=$(docker run --rm --entrypoint id "${IMAGE}" -u)
if [ "${uid}" = "1000" ]; then
  pass "container runs as uid 1000"
else
  fail "container runs as uid 1000 (got ${uid})"
fi

version=$(docker run --rm "${IMAGE}" --version)
if printf '%s\n' "${version}" | grep -q "${BRIDGE_VERSION}"; then
  pass "proton-bridge --version reports ${BRIDGE_VERSION}"
else
  fail "proton-bridge --version reports ${BRIDGE_VERSION} (got ${version})"
fi

if docker run --rm --entrypoint sh "${IMAGE}" -c 'command -v pass && command -v gpg'; then
  pass "pass and gpg are present"
else
  fail "pass and gpg are present"
fi

if docker run --rm --entrypoint sh "${IMAGE}" -c 'command -v socat'; then
  fail "socat is absent"
else
  pass "socat is absent"
fi

if docker run --rm --entrypoint sh "${IMAGE}" -c 'ldd /usr/local/bin/proton-bridge | grep -qi qt'; then
  fail "runtime binary has no Qt libraries"
else
  pass "runtime binary has no Qt libraries"
fi

expected_arch=${SMOKE_ARCH:-aarch64}
arch=$(docker run --rm --entrypoint uname "${IMAGE}" -m)
if [ "${arch}" = "${expected_arch}" ]; then
  pass "image architecture is ${expected_arch}"
else
  fail "image architecture is ${expected_arch} (got ${arch})"
fi

volume="mail-bridge-smoke-$$"
docker volume create "${volume}" >/dev/null
cleanup() {
  docker rm -f mail-bridge-init-smoke >/dev/null 2>&1 || true
  docker volume rm "${volume}" >/dev/null 2>&1 || true
}
trap cleanup EXIT

docker run -d --name mail-bridge-init-smoke -v "${volume}:/home/bridge" "${IMAGE}" init >/dev/null

ready=0
for _ in $(seq 1 60); do
  if docker exec mail-bridge-init-smoke test -f /home/bridge/.password-store/.gpg-id; then
    ready=1
    break
  fi
  sleep 1
done

if [ "${ready}" -eq 1 ] && docker exec mail-bridge-init-smoke gpg --list-secret-keys >/dev/null; then
  pass "init creates a GPG key and pass store in the volume"
else
  docker logs mail-bridge-init-smoke || true
  fail "init creates a GPG key and pass store in the volume"
fi

docker rm -f mail-bridge-init-smoke >/dev/null

if docker run --rm --entrypoint /usr/local/bin/healthcheck.sh "${IMAGE}"; then
  fail "healthcheck fails before Bridge IMAP is listening"
else
  pass "healthcheck fails before Bridge IMAP is listening"
fi

if [ "${failures}" -ne 0 ]; then
  exit 1
fi
