#!/usr/bin/env bash
set -euo pipefail

# This file intentionally triggers the AX6000 build workflow when updated.
# Rebuild trigger: 2026-08-12 after AX6000 base-config workflow fix.

config_set() {
  local key="$1"
  local config_tmp
  config_tmp="$(mktemp .config.XXXXXX)"
  sed "/^CONFIG_${key}=.*/d;/^# CONFIG_${key} is not set/d" .config > "$config_tmp"
  mv "$config_tmp" .config
  echo "CONFIG_${key}=y" >> .config
}

config_unset() {
  local key="$1"
  local config_tmp
  config_tmp="$(mktemp .config.XXXXXX)"
  sed "/^CONFIG_${key}=.*/d;/^# CONFIG_${key} is not set/d" .config > "$config_tmp"
  mv "$config_tmp" .config
  echo "# CONFIG_${key} is not set" >> .config
}

# ---- Target: only Redmi AX6000 ubootmod image used with tested H-da 110M U-Boot flow ----
config_unset TARGET_MULTI_PROFILE
config_unset TARGET_PER_DEVICE_ROOTFS
config_unset TARGET_DEVICE_mediatek_filogic_DEVICE_glinet_gl-mt6000
config_unset TARGET_DEVICE_mediatek_filogic_DEVICE_jdcloud_re-cp-03
config_unset TARGET_DEVICE_mediatek_filogic_DEVICE_tplink_tl-xdr6086
config_unset TARGET_DEVICE_mediatek_filogic_DEVICE_tplink_tl-xdr6088
config_unset TARGET_DEVICE_mediatek_filogic_DEVICE_xiaomi_redmi-router-ax6000-stock
config_unset TARGET_DEVICE_mediatek_filogic_DEVICE_xiaomi_redmi-router-ax6000-ubootmod
config_set TARGET_mediatek_filogic_DEVICE_xiaomi_redmi-router-ax6000-ubootmod

# ---- Remove extra LuCI applications from upstream defconfig ----
# Keep only base LuCI, MTK Wi-Fi management, OpenClash and Argon.
while IFS= read -r key; do
  case "$key" in
    PACKAGE_luci-app-mtwifi-cfg|PACKAGE_luci-app-openclash)
      ;;
    *)
      config_unset "$key"
      ;;
  esac
done < <(grep -o '^CONFIG_PACKAGE_luci-app-[A-Za-z0-9_.+-]*=y' .config | sed 's/^CONFIG_//;s/=y$//' || true)

# Explicitly remove common packages not wanted in customer firmware.
for pkg in \
  PACKAGE_luci-app-passwall \
  PACKAGE_luci-app-ssr-plus \
  PACKAGE_luci-app-adguardhome \
  PACKAGE_luci-app-mosdns \
  PACKAGE_luci-app-dockerman \
  PACKAGE_dockerd \
  PACKAGE_docker \
  PACKAGE_luci-app-store \
  PACKAGE_luci-app-istorex; do
  config_unset "$pkg"
done

# ---- OpenClash ----
rm -rf package/luci-app-openclash
mkdir -p package/luci-app-openclash
pushd package/luci-app-openclash >/dev/null
git init -q
git remote add origin https://github.com/vernesong/OpenClash.git
git config core.sparseCheckout true
echo 'luci-app-openclash' > .git/info/sparse-checkout
git pull --depth 1 origin master
popd >/dev/null

config_set PACKAGE_luci-app-openclash
config_set PACKAGE_dnsmasq-full
config_unset PACKAGE_dnsmasq
config_set PACKAGE_bash
config_set PACKAGE_curl
config_set PACKAGE_ca-bundle
config_set PACKAGE_ipset
config_set PACKAGE_ip-full
config_set PACKAGE_ruby
config_set PACKAGE_ruby-yaml
config_set PACKAGE_unzip
config_set PACKAGE_kmod-tun
config_set PACKAGE_luci-compat
config_set PACKAGE_kmod-inet-diag
config_set PACKAGE_kmod-nft-tproxy

# ---- Argon theme ----
rm -rf package/luci-theme-argon
git clone --depth 1 https://github.com/jerrykuku/luci-theme-argon.git package/luci-theme-argon
config_set PACKAGE_luci-theme-argon
config_unset PACKAGE_luci-theme-bootstrap-mod

# Replace LuCI collection's default theme dependency with Argon where present.
if [ -f feeds/luci/collections/luci/Makefile ]; then
  sed -i 's/luci-theme-bootstrap/luci-theme-argon/g' feeds/luci/collections/luci/Makefile
fi

# ---- Default management address and empty root password ----
# This upstream currently defaults LAN to 192.168.6.1; enforce it for future source changes too.
sed -i 's/192\.168\.1\.1/192.168.6.1/g; s/192\.168\.31\.1/192.168.6.1/g' package/base-files/files/bin/config_generate
sed -i 's#^root:[^:]*:#root::#' package/base-files/files/etc/shadow

# ---- First boot enforcement ----
mkdir -p files/etc/uci-defaults
cat > files/etc/uci-defaults/99-customer-defaults <<'EOF'
#!/bin/sh
uci -q set network.lan.ipaddr='192.168.6.1'
uci -q commit network
uci -q set luci.main.mediaurlbase='/luci-static/argon'
uci -q commit luci
passwd -d root >/dev/null 2>&1 || true
exit 0
EOF
chmod +x files/etc/uci-defaults/99-customer-defaults

# ---- Preload latest Mihomo arm64 core for OpenClash ----
mkdir -p files/etc/openclash/core
MIHOMO_URL="$(curl -fsSL https://api.github.com/repos/MetaCubeX/mihomo/releases/latest \
  | jq -r '.assets[].browser_download_url' \
  | grep -E '/mihomo-linux-arm64-v[^/]+\.gz$' \
  | head -n1)"

if [ -z "$MIHOMO_URL" ]; then
  echo 'Unable to resolve latest Mihomo linux-arm64 asset' >&2
  exit 1
fi

curl -fL --retry 3 "$MIHOMO_URL" -o /tmp/mihomo.gz
gzip -dc /tmp/mihomo.gz > files/etc/openclash/core/clash_meta
chmod 0755 files/etc/openclash/core/clash_meta

# Keep useful build metadata.
mkdir -p files/etc
cat > files/etc/ax6000-build-info <<EOF
Source: padavanonly/immortalwrt-mt798x-6.6
Branch: openwrt-24.10-6.6
Target: Redmi AX6000 / H-da immortalwrt-110m workflow
LAN: 192.168.6.1
OpenClash: bundled
Mihomo: bundled from ${MIHOMO_URL}
Argon: bundled/default
EOF

make defconfig

echo '===== Selected target / packages ====='
grep -E 'TARGET_(DEVICE_)?mediatek_filogic_DEVICE_xiaomi_redmi-router-ax6000|PACKAGE_luci-app-openclash|PACKAGE_luci-theme-argon|PACKAGE_dnsmasq-full' .config || true
