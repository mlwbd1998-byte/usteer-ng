ARG CONTAINER=ghcr.io/openwrt/sdk
ARG ARCH=mips_24kc
FROM ${CONTAINER}:${ARCH}

ARG FILE_HOST=https://downloads.cdn.openwrt.org
ENV FILE_HOST=${FILE_HOST}

ADD entrypoint.sh /
RUN chmod 755 /entrypoint.sh
ENTRYPOINT ["/entrypoint.sh"]
