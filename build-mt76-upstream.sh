#!/bin/sh
# Build the newer upstream MT76 driver and MT7981 firmware against the exact
# OpenWrt 25.12.7 Filogic SDK/kernel ABI used by the Cudy WR3000S.
set -eu

# Restore the complete matching OpenWrt 25.12 mac80211 package directory.
# The SDK omits this source recipe, but MT76 needs its Build/InstallDev headers.
MAC80211_DIR="package/kernel/mac80211"
if [ ! -f "$MAC80211_DIR/Makefile" ] || [ ! -d "$MAC80211_DIR/patches" ]; then
    echo "=== Restoring OpenWrt 25.12 mac80211 package recipe and patches ==="
    command -v git >/dev/null 2>&1 || {
        echo "ERROR: git is required to restore the mac80211 package directory"
        exit 1
    }
    rm -rf /tmp/openwrt-mac80211
    git clone --depth 1 --filter=blob:none --sparse --branch openwrt-25.12 \
      https://github.com/openwrt/openwrt.git /tmp/openwrt-mac80211
    git -C /tmp/openwrt-mac80211 sparse-checkout set package/kernel/mac80211
    mkdir -p package/kernel
    cp -a /tmp/openwrt-mac80211/package/kernel/mac80211 "$MAC80211_DIR"
fi

PKG_DIR="package/kernel/mt76"
mkdir -p "$PKG_DIR"

# SDK images omit some source package recipes. Restore the matching 25.12
# packaging recipe (not the newer main-branch recipe), then point it at the
# selected upstream MT76 source snapshot. This keeps OpenWrt build integration
# aligned with the SDK's 25.12 kernel/mac80211-backports environment.
RECIPE_URL="https://raw.githubusercontent.com/openwrt/openwrt/openwrt-25.12/package/kernel/mt76/Makefile"
wget -qO "$PKG_DIR/Makefile" "$RECIPE_URL"
[ -s "$PKG_DIR/Makefile" ] || {
    echo "ERROR: failed to retrieve the OpenWrt 25.12 MT76 package recipe"
    exit 1
}

# OpenWrt main MT76 snapshot (2026-12-17).
sed -i \
  -e 's/^PKG_RELEASE:=.*/PKG_RELEASE:=1/' \
  -e 's/^PKG_SOURCE_DATE:=.*/PKG_SOURCE_DATE:=2026-12-17/' \
  -e 's/^PKG_SOURCE_VERSION:=.*/PKG_SOURCE_VERSION:=8ff5a5a13ace9dc7156bd53644243b30d9ef7df9/' \
  -e 's/^PKG_MIRROR_HASH:=.*/PKG_MIRROR_HASH:=0d3830403a1e03c10671eedf0cce4ad17f71132f69377de5bc839f2c2fea5e21/' \
  "$PKG_DIR/Makefile"

echo "=== MT76 package recipe ==="
echo "$RECIPE_URL"
echo "=== MT76 source selected ==="
grep -E '^PKG_(RELEASE|SOURCE_DATE|SOURCE_VERSION|MIRROR_HASH):=' "$PKG_DIR/Makefile"

# The SDK can fall back to interactive menuconfig when package recipes
# change its configuration dependencies. Generate the complete non-interactive
# SDK configuration first, before any package download/prepare target.
echo "=== Generating non-interactive SDK configuration ==="
make defconfig >/dev/null

# Use OpenWrt's own mac80211 package compile/install-dev path. Prepare alone
# does not generate backport/autoconf.h; Build/Compile runs allnoconfig and
# Build/InstallDev stages the complete, correctly laid-out header tree.
# Ensure no mac80211/cfg80211 kernel modules are selected, so this only builds
# the header export and does not compile or replace the router's Wi-Fi driver.
# Prevent mac80211/cfg80211 kernel-module compilation in this helper step.
# Their Build/InstallDev headers are exported by the package recipe independently
# of the kernel-module selection; keep both unset before invoking defconfig.
sed -i '/^CONFIG_PACKAGE_kmod-cfg80211=/d; /^CONFIG_PACKAGE_kmod-mac80211=/d' .config
printf '%s\n' 'CONFIG_PACKAGE_kmod-cfg80211=n' 'CONFIG_PACKAGE_kmod-mac80211=n' >> .config
make defconfig >/dev/null

if grep -Eq '^CONFIG_PACKAGE_kmod-(cfg80211|mac80211)=[ym]$' .config; then
    echo "ERROR: cfg80211/mac80211 kernel modules remain selected after defconfig"
    grep -E '^CONFIG_PACKAGE_kmod-(cfg80211|mac80211)=' .config
    exit 1
fi

echo "=== Generating mac80211 backports development headers (without kernel modules) ==="
make package/kernel/mac80211/download
make package/kernel/mac80211/compile V=s
MAC80211_HEADERS="$(find staging_dir -path '*/usr/include/mac80211-backport/backport/autoconf.h' -print -quit)"
[ -n "$MAC80211_HEADERS" ] || {
    echo "ERROR: OpenWrt mac80211 Build/InstallDev did not stage backport/autoconf.h"
    echo "=== Available backport autoconf headers ==="
    find staging_dir -iname '*autoconf.h' -print | head -50
    exit 1
}
echo "=== OpenWrt mac80211 development headers staged ==="
echo "$MAC80211_HEADERS"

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
 .config; then
    echo "ERROR: cfg80211/mac80211 kernel modules remain selected after defconfig"
    grep -E '^CONFIG_PACKAGE_kmod-(cfg80211|mac80211)=' .config
    exit 1
fi

echo "=== Generating mac80211 backports development headers (without kernel modules) ==="
make package/kernel/mac80211/download
make package/kernel/mac80211/compile V=s

MAC80211_HEADERS="$(find staging_dir -path '*/usr/include/mac80211-backport/backport/autoconf.h' -print -quit)"
[ -n "$MAC80211_HEADERS" ] || {
    echo "ERROR: OpenWrt mac80211 Build/InstallDev did not stage backport/autoconf.h"
    echo "=== Available backport autoconf headers ==="
    find staging_dir -iname '*autoconf.h' -print | head -50
    exit 1
}
echo "=== OpenWrt mac80211 development headers staged ==="
echo "$MAC80211_HEADERS"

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
