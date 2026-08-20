FROM debian:10

ARG NODE_VERSION=20.19.4

ENV NODE_VERSION="$NODE_VERSION" \
    NPM_CONFIG_UPDATE_NOTIFIER=false \
    NPM_CONFIG_FUND=false \
    ELECTRON_CACHE=/tmp/electron-cache \
    npm_config_cache=/tmp/npm-cache \
    DEBIAN_FRONTEND=noninteractive

# Debian 10 is archived. This image is the networked build zone; it is not
# used as a substitute for the no-network runtime smoke below.
RUN printf '%s\n' \
      'deb [check-valid-until=no] http://archive.debian.org/debian buster main' \
      'deb [check-valid-until=no] http://archive.debian.org/debian-security buster/updates main' \
      > /etc/apt/sources.list \
    && printf 'Acquire::Check-Valid-Until "false";\n' > /etc/apt/apt.conf.d/99no-check-valid \
    && apt-get update -qq \
    && apt-get install -y -qq --no-install-recommends \
         ca-certificates curl xz-utils git fakeroot dpkg-dev \
         libgtk-3-0 libnotify4 libnss3 libxss1 libxtst6 xdg-utils \
         libatspi2.0-0 libuuid1 libsecret-1-0 libasound2 libgbm1 \
    && mkdir -p /opt/node \
    && curl -fsSL --retry 3 \
         "https://nodejs.org/dist/v${NODE_VERSION}/node-v${NODE_VERSION}-linux-x64.tar.xz" \
         -o /tmp/node.tar.xz \
    && tar -xJf /tmp/node.tar.xz --strip-components=1 -C /opt/node \
    && rm -f /tmp/node.tar.xz \
    && rm -rf /var/lib/apt/lists/*

ENV PATH="/opt/node/bin:${PATH}"
WORKDIR /src
