#!/usr/bin/env bash
set -euo pipefail

HOME="${HOME:-/home/bridge}"
GNUPGHOME="${GNUPGHOME:-${HOME}/.gnupg}"
PASSWORD_STORE_DIR="${PASSWORD_STORE_DIR:-${HOME}/.password-store}"
export HOME GNUPGHOME PASSWORD_STORE_DIR

cleanup_runtime_state() {
  rm -rf "${HOME}/.local/share/protonmail/bridge-v3/updates"
  if [ -d "${GNUPGHOME}" ]; then
    rm -f "${GNUPGHOME}"/S.gpg-agent*
  fi
}

ensure_keychain() {
  mkdir -p "${GNUPGHOME}"
  chmod 0700 "${GNUPGHOME}"

  if ! gpg --list-secret-keys --with-colons 2>/dev/null | grep -q '^fpr:'; then
    gpg --batch --generate-key /usr/local/share/mail-bridge/gpgparams
  fi

  if [ ! -f "${PASSWORD_STORE_DIR}/.gpg-id" ]; then
    local fpr
    fpr=$(gpg --list-secret-keys --with-colons | awk -F: '/^fpr:/ { print $10; exit }')
    pass init "${fpr}"
  fi
}

cleanup_runtime_state

case "${1:-}" in
  "")
    if [ ! -f "${PASSWORD_STORE_DIR}/.gpg-id" ]; then
      echo "pass store is not initialized; run the image with init first" >&2
      exit 1
    fi
    exec proton-bridge --noninteractive
    ;;
  init)
    ensure_keychain
    exec proton-bridge --cli
    ;;
  *)
    exec proton-bridge "$@"
    ;;
esac
