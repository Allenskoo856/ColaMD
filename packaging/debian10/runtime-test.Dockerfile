FROM debian:10

# Debian 10 is archived. This image is used only as a networked test-image
# build; the actual package install/start smoke is run with --network none.
RUN printf '%s\n' \
      'deb [check-valid-until=no] http://archive.debian.org/debian buster main' \
      'deb [check-valid-until=no] http://archive.debian.org/debian-security buster/updates main' \
      > /etc/apt/sources.list \
    && printf 'Acquire::Check-Valid-Until "false";\n' > /etc/apt/apt.conf.d/99no-check-valid \
    && apt-get update -qq \
    && DEBIAN_FRONTEND=noninteractive apt-get install -y -qq --no-install-recommends \
         libgtk-3-0 libnotify4 libnss3 libxss1 libxtst6 xdg-utils \
         libatspi2.0-0 libuuid1 libsecret-1-0 libasound2 libgbm1 \
         xvfb xauth procps \
    && rm -rf /var/lib/apt/lists/*

COPY packaging/debian10/verify-offline-deb.sh /usr/local/bin/verify-colamd-debian10
RUN chmod 0755 /usr/local/bin/verify-colamd-debian10
