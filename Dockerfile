# Manifest-list digest for golang:1.26.7-bookworm.
FROM golang:1.26.7-bookworm@sha256:e8c859f5632dcfde7b32d2012b4351728f6437930887c2f6a91ea242459e5514 AS builder

# renovate: datasource=github-releases depName=ProtonMail/proton-bridge
ARG BRIDGE_VERSION=v3.27.3
ARG BRIDGE_COMMIT=4bc8b5de314532a03d5a02fedbed919adb8740eb

RUN apt-get update \
    && apt-get install -y --no-install-recommends \
        ca-certificates \
        git \
        libsecret-1-dev \
        libfido2-dev \
        libcbor-dev \
        libssl-dev \
        pkg-config \
    && rm -rf /var/lib/apt/lists/*

WORKDIR /src
RUN git clone --depth 1 --branch "${BRIDGE_VERSION}" \
        https://github.com/ProtonMail/proton-bridge.git . \
    && test "$(git rev-parse HEAD)" = "${BRIDGE_COMMIT}"

RUN make build-nogui \
    && ./bridge --version \
    && install -D -m 0755 bridge /out/proton-bridge

# Manifest-list digest for debian:bookworm-slim.
FROM debian:bookworm-slim@sha256:8fc23199a66929a35c183c2592c022cd5a99f07fd512fc0e1b9cee4b7329fe2c

RUN apt-get update \
    && apt-get install -y --no-install-recommends \
        ca-certificates \
        gnupg \
        libsecret-1-0 \
        libfido2-1 \
        libcbor0.8 \
        libssl3 \
        pass \
        pinentry-curses \
        tzdata \
    && rm -rf /var/lib/apt/lists/* \
    && groupadd --gid 1000 bridge \
    && useradd --uid 1000 --gid 1000 --home-dir /home/bridge --create-home --shell /usr/sbin/nologin bridge \
    && chmod 0700 /home/bridge

COPY --from=builder /out/proton-bridge /usr/local/bin/proton-bridge
COPY scripts/entrypoint.sh /usr/local/bin/entrypoint.sh
COPY scripts/healthcheck.sh /usr/local/bin/healthcheck.sh
COPY scripts/gpgparams /usr/local/share/mail-bridge/gpgparams

RUN chmod 0755 /usr/local/bin/entrypoint.sh /usr/local/bin/healthcheck.sh /usr/local/bin/proton-bridge

ENV HOME=/home/bridge \
    GNUPGHOME=/home/bridge/.gnupg

USER bridge
WORKDIR /home/bridge
VOLUME ["/home/bridge"]

HEALTHCHECK --interval=30s --timeout=5s --start-period=40s --retries=3 \
    CMD ["/usr/local/bin/healthcheck.sh"]

ENTRYPOINT ["/usr/local/bin/entrypoint.sh"]
