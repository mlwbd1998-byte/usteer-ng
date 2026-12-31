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

# Generate a non-interactive SDK configuration before any package target.
# Without this, the SDK may fall back to menuconfig and fail in CI with
# "Error opening terminal: unknown".
make defconfig >/dev/null

# OpenWrt 25.12 carries this security fix as a backport because its
# packaged hostapd source predates it. Verify the newer upstream source
# before removing the now-redundant backport.
make package/hostapd/download
SRC_ARCHIVE="dl/hostapd-2026.08.07~831364bf.tar.zst"
[ -f "$SRC_ARCHIVE" ] || { echo "Expected upstream hostapd source archive not found"; exit 1; }
TMP_SRC="$(mktemp -d)"
trap 'rm -rf "$TMP_SRC"' EXIT
zstd -dc "$SRC_ARCHIVE" | tar -xf - -C "$TMP_SRC"
EHT_SRC="$(find "$TMP_SRC" -path '*/src/ap/ieee802_11_eht.c' -print -quit)"
[ -n "$EHT_SRC" ] || { echo "Could not locate upstream ieee802_11_eht.c"; exit 1; }
if grep -Fq 'link_id >= MAX_NUM_MLD_LINKS' "$EHT_SRC" &&
   grep -Fq 'Invalid Link ID in Per-STA Profile subelement' "$EHT_SRC"; then
    echo "Verified: upstream hostapd already contains the AP MLD Link ID bounds-check fix."
    find . -type f -path '*/hostapd/patches/001-AP-MLD-Fix-link-ID-validation-in-Basic-MLE-parsing.patch' -print -delete
    if find . -type f -path '*/hostapd/patches/001-AP-MLD-Fix-link-ID-validation-in-Basic-MLE-parsing.patch' -print -quit | grep -q .; then
        echo "ERROR: AP MLD backport still exists in an active hostapd package tree"
        exit 1
    fi
else
    echo "ERROR: upstream source lacks the AP MLD Link ID bounds check; refusing to omit the security patch."
    exit 1
fi

# The 25.12 branch also backports a separate supplicant-side bounds check.
# The newer upstream snapshot may already contain it; verify the exact guard
# and diagnostic before removing that backport, otherwise keep the patch and
# let the build fail safely rather than dropping a security fix.
BSS_SRC="$(find "$TMP_SRC" -path '*/wpa_supplicant/bss.c' -print -quit)"
[ -n "$BSS_SRC" ] || { echo "Could not locate upstream wpa_supplicant/bss.c"; exit 1; }
if grep -Fq 'link_id >= MAX_NUM_MLD_LINKS' "$BSS_SRC" &&
   grep -Fq 'Invalid link ID %u in Basic MLE' "$BSS_SRC" &&
   grep -Fq 'goto out;' "$BSS_SRC"; then
    echo "Verified: upstream supplicant already contains the Basic MLE Link ID bounds-check fix."
    find . -type f -path '*/hostapd/patches/002-BSS-Add-bounds-check-for-link_id-in-Basic-MLE-parsing.patch' -print -delete
    if find . -type f -path '*/hostapd/patches/002-BSS-Add-bounds-check-for-link_id-in-Basic-MLE-parsing.patch' -print -quit | grep -q .; then
        echo "ERROR: supplicant bounds-check backport still exists in an active hostapd package tree"
        exit 1
    fi
else
    echo "ERROR: upstream supplicant lacks the exact Basic MLE Link ID bounds check; refusing to omit the security patch."
    exit 1
fi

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
