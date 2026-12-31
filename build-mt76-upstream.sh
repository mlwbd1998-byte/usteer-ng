#!/bin/sh
# Build the newer upstream MT76 driver and MT7981 firmware against the exact
# OpenWrt 25.12.7 Filogic SDK/kernel ABI used by the Cudy WR3000S.
set -eu

PKG_DIR="package/kernel/mt76"
[ -f "$PKG_DIR/Makefile" ] || {
    echo "ERROR: $PKG_DIR/Makefile is missing from this SDK"
    exit 1
}

# OpenWrt main MT76 snapshot (2026-12-17).
sed -i \
  -e 's/^PKG_RELEASE:=.*/PKG_RELEASE:=1/' \
  -e 's/^PKG_SOURCE_DATE:=.*/PKG_SOURCE_DATE:=2026-12-17/' \
  -e 's/^PKG_SOURCE_VERSION:=.*/PKG_SOURCE_VERSION:=8ff5a5a13ace9dc7156bd53644243b30d9ef7df9/' \
  -e 's/^PKG_MIRROR_HASH:=.*/PKG_MIRROR_HASH:=0d3830403a1e03c10671eedf0cce4ad17f71132f69377de5bc839f2c2fea5e21/' \
  "$PKG_DIR/Makefile"

echo "=== MT76 source selected ==="
grep -E '^PKG_(RELEASE|SOURCE_DATE|SOURCE_VERSION|MIRROR_HASH):=' "$PKG_DIR/Makefile"

make defconfig >/dev/null
for package in \
  kmod-mt76-core \
  kmod-mt76-connac \
  kmod-mt7915e \
  kmod-mt7981-firmware
do
  sed -i "/^CONFIG_PACKAGE_${package}=/d" .config
  echo "CONFIG_PACKAGE_${package}=m" >> .config
done
make defconfig >/dev/null

echo "=== Selected target packages ==="
grep -E '^CONFIG_PACKAGE_kmod-(mt76-core|mt76-connac|mt7915e|mt7981-firmware)=' .config

make "$PKG_DIR/clean"
make "$PKG_DIR/compile" -j"$(nproc)" V=s

echo "=== Built MT7981 packages ==="
find bin/packages -type f \( \
  -name 'kmod-mt76-core-*.apk' -o \
  -name 'kmod-mt76-connac-*.apk' -o \
  -name 'kmod-mt7915e-*.apk' -o \
  -name 'kmod-mt7981-firmware-*.apk' \
\) -print

for package in mt76-core mt76-connac mt7915e mt7981-firmware; do
  find bin/packages -type f -name "kmod-${package}-*.apk" -print -quit | grep -q .
done
