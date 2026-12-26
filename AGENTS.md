# mail-bridge-container

Headless Proton Mail Bridge image for `linux/arm64`, built from `ProtonMail/proton-bridge` and published to `ghcr.io/jmoeser/mail-bridge-container`.

## Rules

- Never merge pull requests. Jordan merges all PRs.
- Keep diffs clean. No narrating comments, unused files, or unrelated edits.
- Never commit credentials, tokens, vault data, or personal mail.
- Pin GitHub Actions to full commit SHAs with version comments.
- Top-level workflow `permissions` stay `{}`. Grant least privilege per job.
- Do not use `pull_request_target`. Do not give untrusted PR code write, package, or OIDC permissions.
- Do not add registry passwords or Cosign keys. Publish with `GITHUB_TOKEN` and sign with keyless OIDC.
- Keep Bridge pinned by release tag and commit SHA in the Dockerfile. After a version bump, update `BRIDGE_COMMIT` to that tag's commit.
- IMAP stays on `127.0.0.1:1143`. Do not add `socat` or bind Bridge to `0.0.0.0`.
- Run as the non-root `bridge` user. Persist state in `/home/bridge`.

## Verify

```sh
shellcheck scripts/entrypoint.sh scripts/healthcheck.sh tests/test-healthcheck.sh tests/smoke.sh
bash tests/test-healthcheck.sh
docker buildx build --platform linux/arm64 --load -t mail-bridge:ci .
bash tests/smoke.sh mail-bridge:ci
```
