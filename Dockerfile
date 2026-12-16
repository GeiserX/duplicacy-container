FROM alpine:3.23

ARG TARGETARCH
ARG TARGETVARIANT
ARG DUPLICACY_VERSION=3.2.5
ARG SHOUTRRR_VERSION=0.8.0

# Fail a RUN when any command in a pipe fails, not only the last one.
SHELL ["/bin/ash", "-eo", "pipefail", "-c"]

WORKDIR /config

# The bundle upgrade drops the compromised eMudhra intermediates, which the base
# image's ca-certificates-bundle 20260909-r0 still trusts.
RUN apk add --no-cache \
    busybox-openrc \
    wget \
    tar \
    && apk upgrade --no-cache ca-certificates-bundle

# Download duplicacy for the target architecture
# TARGETARCH is empty under the legacy builder, so fall back to the build host.
RUN case "${TARGETARCH:-$(uname -m)}" in \
      amd64|x86_64)       DUPLICACY_ARCH="x64" ;; \
      arm64|aarch64)      DUPLICACY_ARCH="arm64" ;; \
      arm|armv7l|armv6l)  DUPLICACY_ARCH="arm" ;; \
      *) echo "Unsupported architecture: ${TARGETARCH:-$(uname -m)}" && exit 1 ;; \
    esac && \
    wget -q -O /usr/local/bin/duplicacy \
      "https://github.com/gilbertchen/duplicacy/releases/download/v${DUPLICACY_VERSION}/duplicacy_linux_${DUPLICACY_ARCH}_${DUPLICACY_VERSION}" && \
    chmod +x /usr/local/bin/duplicacy

# Download shoutrrr for the target architecture
RUN case "${TARGETARCH:-$(uname -m)}" in \
      amd64|x86_64)       SHOUTRRR_ARCH="amd64" ;; \
      arm64|aarch64)      SHOUTRRR_ARCH="arm64" ;; \
      arm|armv7l|armv6l)  SHOUTRRR_ARCH="armv6" ;; \
      *) echo "Unsupported architecture: ${TARGETARCH:-$(uname -m)}" && exit 1 ;; \
    esac && \
    wget -q -O - "https://github.com/containrrr/shoutrrr/releases/download/v${SHOUTRRR_VERSION}/shoutrrr_linux_${SHOUTRRR_ARCH}.tar.gz" \
      | tar xz -C /usr/local/bin shoutrrr && \
    chmod +x /usr/local/bin/shoutrrr

RUN mkdir -p /etc/periodic/15min /etc/periodic/hourly /etc/periodic/daily /etc/periodic/weekly /etc/periodic/monthly

COPY entrypoint.sh /entrypoint.sh
RUN chmod +x /entrypoint.sh

CMD ["/entrypoint.sh"]