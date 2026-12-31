#!/bin/sh
# Build OpenWrt 25.12.7 wpad-mbedtls with PR #26652's FT PTK deferral patch.
set -eu
VARIANT=${VARIANT:-wpad-mbedtls}
PATCH=ft-defer-PTK-installation-for-unassociated-AP-clients.patch
[ -d ./scripts ] || ./setup.sh
./scripts/feeds update base
./scripts/feeds install hostapd
D=$(readlink -f package/feeds/base/hostapd)
[ -n "$D" ] && [ -d "$D" ] || { echo "Hostapd feed directory not found"; exit 1; }
# The router already has the stock r11 packages. Bump the patched pair
# together so apk can upgrade both hostapd-common and wpad-mbedtls.
if grep -q '^PKG_RELEASE:=11for f in "$D"/patches/*-"$PATCH"; do
    [ -e "$f" ] || continue
    if git -C "$D" ls-files --error-unmatch "$f" >/dev/null 2>&1; then
        echo "SDK already includes the patch: $(basename "$f")"
        exit 1
    fi
    rm -f "$f"
done
URL=
for SRC in \
    "WiFiGUY512/openwrt/contents/package/network/services/hostapd/patches?ref=hostapd-ft-ptk-after-assoc" \
    "openwrt/openwrt/contents/package/network/services/hostapd/patches?ref=openwrt-25.12"; do
    URL=$(wget -q -O - "https://api.github.com/repos/$SRC" |
        grep -o "\"download_url\": *\"[^\"]*-$PATCH\"" |
        grep -o 'https://[^"]*') || true
    [ -n "$URL" ] && break
done
[ -n "$URL" ] || { echo "Could not locate upstream patch"; exit 1; }
NAME=9999-pr26652-$PATCH
wget -q -O "/tmp/$NAME" "$URL"
echo "Using patch: ${URL##*/}"

# Generate the SDK's initial configuration before editing it.
# Preserve all SDK toolchain/runtime selections; change only wpad-mbedtls.
make defconfig >/dev/null
sed -i "/^CONFIG_PACKAGE_$VARIANT=/d" .config
echo "CONFIG_PACKAGE_$VARIANT=m" >> .config
make defconfig >/dev/null

# Prepare once to inspect this release's hostapd headers, then add the patch
# and clean only hostapd so the patch is applied on the next prepare.
make package/hostapd/prepare >/dev/null
if ! find build_dir -path '*hostapd*' -name sta_info.h -exec grep -l ap_sta_is_epp {} + 2>/dev/null | grep -q .; then
    sed -i 's/ && !ap_sta_is_epp(sta))/)/' "/tmp/$NAME"
    echo "Omitting ap_sta_is_epp condition for this hostapd version."
fi
cp "/tmp/$NAME" "$D/patches/$NAME"
make package/hostapd/clean >/dev/null
make package/hostapd/compile -j"$(nproc)" V=s

echo "Built APKs:"
find bin/packages -type f \( -name "$VARIANT-*.apk" -o -name 'hostapd-common-*.apk' \) -print
test -n "$(find bin/packages -type f -name "$VARIANT-*.apk" -print -quit)"
 "$D/Makefile"; then
    sed -i 's/^PKG_RELEASE:=11$/PKG_RELEASE:=12/' "$D/Makefile"
elif ! grep -q '^PKG_RELEASE:=12for f in "$D"/patches/*-"$PATCH"; do
    [ -e "$f" ] || continue
    if git -C "$D" ls-files --error-unmatch "$f" >/dev/null 2>&1; then
        echo "SDK already includes the patch: $(basename "$f")"
        exit 1
    fi
    rm -f "$f"
done
URL=
for SRC in \
    "WiFiGUY512/openwrt/contents/package/network/services/hostapd/patches?ref=hostapd-ft-ptk-after-assoc" \
    "openwrt/openwrt/contents/package/network/services/hostapd/patches?ref=openwrt-25.12"; do
    URL=$(wget -q -O - "https://api.github.com/repos/$SRC" |
        grep -o "\"download_url\": *\"[^\"]*-$PATCH\"" |
        grep -o 'https://[^"]*') || true
    [ -n "$URL" ] && break
done
[ -n "$URL" ] || { echo "Could not locate upstream patch"; exit 1; }
NAME=9999-pr26652-$PATCH
wget -q -O "/tmp/$NAME" "$URL"
echo "Using patch: ${URL##*/}"

# Generate the SDK's initial configuration before editing it.
# Preserve all SDK toolchain/runtime selections; change only wpad-mbedtls.
make defconfig >/dev/null
sed -i "/^CONFIG_PACKAGE_$VARIANT=/d" .config
echo "CONFIG_PACKAGE_$VARIANT=m" >> .config
make defconfig >/dev/null

# Prepare once to inspect this release's hostapd headers, then add the patch
# and clean only hostapd so the patch is applied on the next prepare.
make package/hostapd/prepare >/dev/null
if ! find build_dir -path '*hostapd*' -name sta_info.h -exec grep -l ap_sta_is_epp {} + 2>/dev/null | grep -q .; then
    sed -i 's/ && !ap_sta_is_epp(sta))/)/' "/tmp/$NAME"
    echo "Omitting ap_sta_is_epp condition for this hostapd version."
fi
cp "/tmp/$NAME" "$D/patches/$NAME"
make package/hostapd/clean >/dev/null
make package/hostapd/compile -j"$(nproc)" V=s

echo "Built APKs:"
find bin/packages -type f \( -name "$VARIANT-*.apk" -o -name 'hostapd-common-*.apk' \) -print
test -n "$(find bin/packages -type f -name "$VARIANT-*.apk" -print -quit)"
 "$D/Makefile"; then
    echo "Unexpected hostapd PKG_RELEASE; refusing to build an ambiguous package version."
    grep '^PKG_RELEASE:=' "$D/Makefile" || true
    exit 1
fi
for f in "$D"/patches/*-"$PATCH"; do
    [ -e "$f" ] || continue
    if git -C "$D" ls-files --error-unmatch "$f" >/dev/null 2>&1; then
        echo "SDK already includes the patch: $(basename "$f")"
        exit 1
    fi
    rm -f "$f"
done
URL=
for SRC in \
    "WiFiGUY512/openwrt/contents/package/network/services/hostapd/patches?ref=hostapd-ft-ptk-after-assoc" \
    "openwrt/openwrt/contents/package/network/services/hostapd/patches?ref=openwrt-25.12"; do
    URL=$(wget -q -O - "https://api.github.com/repos/$SRC" |
        grep -o "\"download_url\": *\"[^\"]*-$PATCH\"" |
        grep -o 'https://[^"]*') || true
    [ -n "$URL" ] && break
done
[ -n "$URL" ] || { echo "Could not locate upstream patch"; exit 1; }
NAME=9999-pr26652-$PATCH
wget -q -O "/tmp/$NAME" "$URL"
echo "Using patch: ${URL##*/}"

# Generate the SDK's initial configuration before editing it.
# Preserve all SDK toolchain/runtime selections; change only wpad-mbedtls.
make defconfig >/dev/null
sed -i "/^CONFIG_PACKAGE_$VARIANT=/d" .config
echo "CONFIG_PACKAGE_$VARIANT=m" >> .config
make defconfig >/dev/null

# Prepare once to inspect this release's hostapd headers, then add the patch
# and clean only hostapd so the patch is applied on the next prepare.
make package/hostapd/prepare >/dev/null
if ! find build_dir -path '*hostapd*' -name sta_info.h -exec grep -l ap_sta_is_epp {} + 2>/dev/null | grep -q .; then
    sed -i 's/ && !ap_sta_is_epp(sta))/)/' "/tmp/$NAME"
    echo "Omitting ap_sta_is_epp condition for this hostapd version."
fi
cp "/tmp/$NAME" "$D/patches/$NAME"
make package/hostapd/clean >/dev/null
make package/hostapd/compile -j"$(nproc)" V=s

echo "Built APKs:"
find bin/packages -type f \( -name "$VARIANT-*.apk" -o -name 'hostapd-common-*.apk' \) -print
test -n "$(find bin/packages -type f -name "$VARIANT-*.apk" -print -quit)"
