#!/usr/bin/env bash
set -euo pipefail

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

# ---- Target: Redmi AX6000 custom U-Boot layout; no stock or OpenWrt U-Boot image ----
touch .config
config_set TARGET_mediatek
config_set TARGET_mediatek_filogic
config_unset TARGET_MULTI_PROFILE
config_unset TARGET_PER_DEVICE_ROOTFS

while IFS= read -r key; do
  config_unset "$key"
done < <(grep -o '^CONFIG_TARGET_DEVICE_mediatek_filogic_DEVICE_[A-Za-z0-9_.+-]*=y' .config \
  | sed 's/^CONFIG_//;s/=y$//' || true)

config_unset TARGET_mediatek_filogic_DEVICE_xiaomi_redmi-router-ax6000-stock
config_unset TARGET_mediatek_filogic_DEVICE_xiaomi_redmi-router-ax6000-ubootmod
config_set TARGET_mediatek_filogic_DEVICE_xiaomi_redmi-router-ax6000

# ---- Remove extra LuCI applications not requested for this firmware ----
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

# ---- Base system, Firewall4 and LuCI ----
for pkg in \
  PACKAGE_autocore \
  PACKAGE_block-mount \
  PACKAGE_bridger \
  PACKAGE_ca-bundle \
  PACKAGE_default-settings-chn \
  PACKAGE_firewall4 \
  PACKAGE_nftables-json \
  PACKAGE_kmod-nft-offload \
  PACKAGE_luci \
  PACKAGE_luci-app-firewall \
  PACKAGE_luci-app-opkg \
  PACKAGE_luci-compat \
  PACKAGE_luci-lib-base \
  PACKAGE_luci-lib-ipkg \
  PACKAGE_uboot-envtools \
  PACKAGE_wpad-openssl; do
  config_set "$pkg"
done

# ---- OpenClash from the ImmortalWrt 23.05 feed and its nftables dependencies ----
for pkg in \
  PACKAGE_luci-app-openclash \
  PACKAGE_dnsmasq-full \
  PACKAGE_bash \
  PACKAGE_curl \
  PACKAGE_ip-full \
  PACKAGE_ruby \
  PACKAGE_ruby-yaml \
  PACKAGE_unzip \
  PACKAGE_kmod-tun \
  PACKAGE_kmod-inet-diag \
  PACKAGE_kmod-nft-tproxy; do
  config_set "$pkg"
done
config_unset PACKAGE_dnsmasq

# ---- ImmortalWrt 23.05 feed's compatible Argon packages ----
config_set PACKAGE_luci-theme-argon
config_set PACKAGE_luci-app-argon-config
config_set PACKAGE_luci-i18n-argon-config-zh-cn

# ---- Default management address and empty root password ----
sed -i 's/192\.168\.1\.1/192.168.6.1/g; s/192\.168\.31\.1/192.168.6.1/g' \
  package/base-files/files/bin/config_generate
sed -i 's#^root:[^:]*:#root::#' package/base-files/files/etc/shadow

mkdir -p files/etc/uci-defaults
cat > files/etc/uci-defaults/99-customer-defaults <<'EOF'
#!/bin/sh

uci -q set network.lan.ipaddr='192.168.6.1'
uci -q set network.lan.netmask='255.255.255.0'
uci -q commit network

uci -q set luci.main.mediaurlbase='/luci-static/argon'
uci -q commit luci

uci -q set argon.@global[0].primary='#5e72e4'
uci -q set argon.@global[0].dark_primary='#483d8b'
uci -q commit argon

passwd -d root >/dev/null 2>&1 || true
exit 0
EOF
chmod 0755 files/etc/uci-defaults/99-customer-defaults

# ---- Preload the current stable Mihomo arm64 core for OpenClash ----
mkdir -p files/etc/openclash/core
MIHOMO_URL="$(curl -fsSL https://api.github.com/repos/MetaCubeX/mihomo/releases/latest \
  | jq -r '.assets[].browser_download_url' \
  | grep -E '/mihomo-linux-arm64-v[^/]+\.gz$' \
  | head -n1)"

if [ -z "$MIHOMO_URL" ]; then
  echo 'Unable to resolve the latest Mihomo linux-arm64 asset' >&2
  exit 1
fi

curl -fL --retry 3 "$MIHOMO_URL" -o /tmp/mihomo.gz
gzip -dc /tmp/mihomo.gz > files/etc/openclash/core/clash_meta
chmod 0755 files/etc/openclash/core/clash_meta

mkdir -p files/etc
cat > files/etc/ax6000-build-info <<EOF
Source: https://github.com/immortalwrt/immortalwrt
Release: v23.05.7
Target: mediatek/filogic/xiaomi_redmi-router-ax6000
Layout: custom U-Boot layout (not stock, not ubootmod)
LAN: 192.168.6.1/24
Root password: empty
Firewall: firewall4/nftables
OpenClash: ImmortalWrt 23.05 feed package
Mihomo: ${MIHOMO_URL}
Argon: ImmortalWrt 23.05 feed, purple primary colors
EOF

make defconfig

echo '===== Selected target and packages ====='
grep -E 'TARGET_(DEVICE_)?mediatek_filogic_DEVICE_xiaomi_redmi-router-ax6000|PACKAGE_(firewall4|nftables|luci-app-openclash|luci-theme-argon|luci-app-argon-config|dnsmasq-full)' .config || true
