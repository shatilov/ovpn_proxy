FROM ubuntu:latest

ENV DEBIAN_FRONTEND=noninteractive

RUN apt-get update \
    && apt-get install -y --no-install-recommends \
        ca-certificates \
        curl \
        dante-server \
        iproute2 \
        iptables \
        openvpn \
        procps \
        tinyproxy \
    && rm -rf /var/lib/apt/lists/*

COPY docker/entrypoint.sh /entrypoint.sh
COPY docker/danted.conf.template /etc/danted.conf.template
COPY docker/tinyproxy.conf /etc/tinyproxy/tinyproxy.conf.template

RUN chmod +x /entrypoint.sh

EXPOSE 8888 1080

ENTRYPOINT ["/entrypoint.sh"]
