# syntax=docker/dockerfile:1

FROM --platform=$BUILDPLATFORM debian:trixie-slim AS builder

ARG BUILDARCH
ARG TARGETARCH
ARG BLOOD_VERSION=0.0.26

RUN apt-get update && apt-get install -y --no-install-recommends \
        ca-certificates \
        clang \
        curl \
        lld \
    && if [ "${TARGETARCH}" = "amd64" ] && [ "${BUILDARCH}" != "amd64" ]; then \
        apt-get install -y --no-install-recommends gcc-x86-64-linux-gnu libc6-dev-amd64-cross; \
    elif [ "${TARGETARCH}" = "arm64" ] && [ "${BUILDARCH}" != "arm64" ]; then \
        apt-get install -y --no-install-recommends gcc-aarch64-linux-gnu libc6-dev-arm64-cross; \
    fi \
    && rm -rf /var/lib/apt/lists/*

RUN set -eux; \
    HOST_ARCH="${BUILDARCH:-$(uname -m)}"; \
    case "${HOST_ARCH}" in \
        amd64|x86_64) BLOOD_ARCH="x86_64" ;; \
        arm64|aarch64) BLOOD_ARCH="arm64" ;; \
        *) echo "Unsupported build architecture: ${HOST_ARCH}" >&2; exit 1 ;; \
    esac; \
    mkdir -p /opt/blood /out; \
    curl -fsSL "https://github.com/anomalyco/blood/releases/download/v${BLOOD_VERSION}/blood-${BLOOD_VERSION}-linux-${BLOOD_ARCH}.tar.gz" \
        -o /tmp/blood.tar.gz; \
    tar -xzf /tmp/blood.tar.gz -C /opt/blood; \
    rm -f /tmp/blood.tar.gz; \
    BLOOD_BIN="$(find /opt/blood -maxdepth 3 -name blood -type f | head -n 1)"; \
    test -n "${BLOOD_BIN}"; \
    chmod +x "${BLOOD_BIN}"; \
    ln -sf "${BLOOD_BIN}" /usr/local/bin/blood; \
    blood --version

WORKDIR /src
COPY package.blood ./
COPY src ./src

ENV BLOOD_CPU=generic
RUN set -eux; \
    HOST_ARCH="${BUILDARCH:-$(uname -m)}"; \
    ARCH="${TARGETARCH:-${HOST_ARCH}}"; \
    case "${ARCH}" in \
        amd64|x86_64) BLOOD_TARGET="linux-x64"; CROSS_TRIP="x86_64-linux-gnu"; WRAPPER_NAME="x86_64-unknown-linux-gnu-clang" ;; \
        arm64|aarch64) BLOOD_TARGET="linux-arm64"; CROSS_TRIP="aarch64-linux-gnu"; WRAPPER_NAME="aarch64-unknown-linux-gnu-clang" ;; \
        *) echo "Unsupported target architecture: ${ARCH}" >&2; exit 1 ;; \
    esac; \
    if [ "${ARCH}" != "${HOST_ARCH}" ]; then \
        GCC_DIR="$(dirname "$("${CROSS_TRIP}-gcc" -print-libgcc-file-name)")"; \
        printf '#!/bin/sh\nexec clang -Wno-unused-command-line-argument -B/usr/%s/lib -B%s -L/usr/%s/lib -L%s "$@"\n' \
            "${CROSS_TRIP}" "${GCC_DIR}" "${CROSS_TRIP}" "${GCC_DIR}" \
            > "/usr/local/bin/${WRAPPER_NAME}"; \
        chmod +x "/usr/local/bin/${WRAPPER_NAME}"; \
        export BLOOD_CC="/usr/local/bin/${WRAPPER_NAME}"; \
    fi; \
    blood build --release --target "${BLOOD_TARGET}" -o /out/bloodb; \
    chmod +x /out/bloodb; \
    ls -lh /out/bloodb

FROM debian:trixie-slim AS runtime

COPY --from=builder /out/bloodb /usr/local/bin/bloodb

WORKDIR /data
VOLUME ["/data"]
EXPOSE 27017

ENTRYPOINT ["/usr/local/bin/bloodb"]
CMD ["--bind", "0.0.0.0", "--port", "27017", "--dbpath", "/data"]
