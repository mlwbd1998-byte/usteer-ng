#!/bin/sh
# Build the OpenWrt 25.12.7 wpad-mbedtls package with PR #26652's FT PTK deferral patch.
set -e
VARIANT=${VARIANT:-wpad-mbedtls}
PATCH=ft-defer-PTK-installation-for-unassociated-AP-clients.patch

[ -d ./scripts ] || ./setup.sh
./scripts/feeds update base
./scripts/feeds install hostapd
D=$(readlink -f package/feeds/base/hostapd)

for f in "$D"/patches/*-"$PATCH"; do
    [ -e "$f" ] || continue
    if git -C "$D" ls-files --error-unmatch "$f" >/dev/null 2>&1; then
        echo "SDK already includes the patch: $(basename "$f")"
        exit 0
    fi
    rm -f "$f"
done

URL=
for SRC in \
    "WiFiGUY512/openwrt/contents/package/network/services/hostapd/patches?ref=hostapd-ft-ptk-after-assoc" \
    "openwrt/openwrt/contents/package/network/services/hostapd/patches?ref=main"; do
    URL=$(wget -q -O - "https://api.github.com/repos/$SRC" |
        grep -o "\"download_url\": *\"[^\"]*-$PATCH\"" |
        grep -o 'https://[^"]*') || true
    [ -n "$URL" ] && break
done
[ -n "$URL" ] || { echo "Could not locate upstream patch"; exit 1; }

NAME=9999-pr26652-$PATCH
wget -q -O "/tmp/$NAME" "$URL"
echo "Using patch: ${URL##*/}"

make defconfig >/dev/null
sed -i -e '/^CONFIG_ALL=/d' -e '/^CONFIG_ALL_NONSHARED=/d' -e '/^CONFIG_ALL_KMODS=/d' \
    -e '/^CONFIG_PACKAGE_.*=m$/d' -e "/CONFIG_PACKAGE_$VARIANT[= ]/d" .config
{
    echo "# CONFIG_ALL is not set"
    echo "# CONFIG_ALL_NONSHARED is not set"
    echo "# CONFIG_ALL_KMODS is not set"
    echo "CONFIG_PACKAGE_$VARIANT=m"
} >> .config
make defconfig >/dev/null

make package/hostapd/prepare >/dev/null
if ! find build_dir -path '*hostapd*' -name sta_info.h -exec grep -l ap_sta_is_epp {} + 2>/dev/null | grep -q .; then
    sed -i 's/ && !ap_sta_is_epp(sta))/)/' "/tmp/$NAME"
    echo "Omitting ap_sta_is_epp condition for 25.12 hostapd."
fi

cp "/tmp/$NAME" "$D/patches/$NAME"
make package/hostapd/clean >/dev/null
make package/hostapd/compile -j"$(nproc)"
echo "Package outputs:"
find bin/packages -name "$VARIANT-*.apk" -o -name 'hostapd-common-*.apk'
