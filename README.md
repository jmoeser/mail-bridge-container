# mail-bridge-container

Self-built `linux/arm64` image of [Proton Mail Bridge](https://github.com/ProtonMail/proton-bridge) for Mail Loom on the Raspberry Pi. Proton does not publish Linux arm64 packages, so this image is compiled from Proton's official source at a pinned tag and commit.

The runtime is headless (`make build-nogui`). Bridge listens on loopback only (`127.0.0.1:1143` IMAP, `127.0.0.1:1025` SMTP). There is no `socat` and nothing binds to `0.0.0.0`. The Mail Loom ingest worker is expected to share this container's network namespace and talk to `127.0.0.1:1143`.

Published image: `ghcr.io/jmoeser/mail-bridge-container`.

## Run

Create a named volume for Bridge state (`pass`, GnuPG, vault, mailbox cache):

```sh
podman volume create mail-loom-bridge-data
```

One-time interactive login:

```sh
podman run --rm -it \
  --name mail-loom-bridge-init \
  -v mail-loom-bridge-data:/home/bridge \
  ghcr.io/jmoeser/mail-bridge-container:3.27.3 \
  init
```

On first `init`, the entrypoint creates a passwordless GnuPG key and `pass` store in the volume if they are missing, then starts `proton-bridge --cli`. In that shell:

```
login
info
updates autoupdates disable
cert export
```

Use `/tmp` if `cert export` asks for a path. Copy out only `cert.pem`. The password from `info` is Bridge's generated mailbox password, not the Proton account password. Confirm the IMAP port is `1143`.

Daemon mode is the default command. It removes stale `S.gpg-agent*` sockets and any staged `~/.local/share/protonmail/bridge-v3/updates` directory so the pinned image binary always runs:

```sh
podman run -d \
  --name mail-loom-bridge \
  -v mail-loom-bridge-data:/home/bridge \
  ghcr.io/jmoeser/mail-bridge-container:3.27.3
```

The container runs as user `bridge` (uid/gid 1000). Mount the volume at `/home/bridge`.

Docker works the same way; replace `podman` with `docker`.

## Pin by digest

Tags `3.27.3`, `v3.27.3`, `sha-<commit>`, and `latest` are published from `main`. On the Pi, pin the Quadlet `Image=` line to the digest, not a moving tag:

```
Image=ghcr.io/jmoeser/mail-bridge-container:3.27.3@sha256:<digest>
```

Read the digest after a release:

```sh
podman image inspect --format '{{index .RepoDigests 0}}' \
  ghcr.io/jmoeser/mail-bridge-container:3.27.3
```

The GHCR package must be public for an unauthenticated pull.

## Verify the Cosign signature

Images from `main` are signed with keyless Cosign (GitHub OIDC):

```sh
cosign verify \
  --certificate-identity-regexp 'https://github.com/jmoeser/mail-bridge-container/\.github/workflows/ci\.yml@.*' \
  --certificate-oidc-issuer 'https://token.actions.githubusercontent.com' \
  ghcr.io/jmoeser/mail-bridge-container@sha256:<digest>
```

## Bump Proton Bridge

1. Set `BRIDGE_VERSION` in the Dockerfile to the new upstream tag.
2. Set `BRIDGE_COMMIT` to that tag's commit (`git ls-remote https://github.com/ProtonMail/proton-bridge.git refs/tags/vX.Y.Z^{}`).
3. Check `go.mod` in that tag for the Go toolchain and confirm `make build-nogui` is still the headless target.
4. Rebuild and run `bash tests/smoke.sh`.

The build clones the tag and fails if `HEAD` is not `BRIDGE_COMMIT`. Renovate can open a PR for a new `BRIDGE_VERSION`; update `BRIDGE_COMMIT` in the same change.

## Build locally

```sh
docker buildx build --platform linux/arm64 --load -t mail-bridge:ci .
bash tests/smoke.sh mail-bridge:ci
```
