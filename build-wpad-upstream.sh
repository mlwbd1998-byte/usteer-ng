#!/bin/sh
# Build a newer upstream hostapd/wpa_supplicant snapshot for OpenWrt 25.12.7.
# Keep the 25.12.7 SDK, package integration, target ABI and mbedTLS backend.
# Deliberately do NOT apply the custom FT patch.
set -eu

VARIANT="${VARIANT:-wpad-mbedtls}"
[ "$VARIANT" = "wpad-mbedtls" ] || {
    echo "This build is intentionally limited to wpad-mbedtls"
    exit 1
}

./scripts/feeds update base
./scripts/feeds install hostapd

D="$(readlink -f package/feeds/base/hostapd)"
[ -f "$D/Makefile" ] || { echo "hostapd package Makefile not found"; exit 1; }

# OpenWrt master hostapd snapshot: 2026-08-07 (upstream hostapd 2.12).
# Keep the stable 25.12.7 package recipe and dependency ABI.
sed -i \
  -e 's/^PKG_RELEASE:=.*/PKG_RELEASE:=1/' \
  -e 's/^PKG_SOURCE_DATE:=.*/PKG_SOURCE_DATE:=2026-08-07/' \
  -e 's/^PKG_SOURCE_VERSION:=.*/PKG_SOURCE_VERSION:=831364bf02710ad09c2f27d3efa92abeeb5634c0/' \
  -e 's/^PKG_MIRROR_HASH:=.*/PKG_MIRROR_HASH:=d1b9ca0e6aaaba928fc5d5b02c0084083e745a38ae1214d0e2dc5d1ea6d50393/' \
  "$D/Makefile"

grep -E '^PKG_(RELEASE|SOURCE_DATE|SOURCE_VERSION|MIRROR_HASH):=' "$D/Makefile"

make defconfig >/dev/null
sed -i '/^CONFIG_PACKAGE_wpad-mbedtls=/d' .config
echo 'CONFIG_PACKAGE_wpad-mbedtls=m' >> .config
make defconfig >/dev/null

# Build both wpad-mbedtls and the exactly matching hostapd-common dependency.
make package/hostapd/clean
make package/hostapd/compile -j"$(nproc)" V=s

echo "=== Built packages ==="
find bin/packages -type f \( -name 'wpad-mbedtls-*.apk' -o -name 'hostapd-common-*.apk' \) -print
test -n "$(find bin/packages -type f -name 'wpad-mbedtls-*.apk' -print -quit)"
test -n "$(find bin/packages -type f -name 'hostapd-common-*.apk' -print -quit)"

# Trigger a fresh build after adding the upstream-only workflow.
