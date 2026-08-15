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

# ---- Target: Redmi AX6000 ubootmod used by the tested H-da immortalwrt-110m flow ----
touch .config
config_set TARGET_mediatek
config_set TARGET_mediatek_filogic
config_unset TARGET_MULTI_PROFILE
config_unset TARGET_PER_DEVICE_ROOTFS

while IFS= read -r key; do
  config_unset "$key"
done < <(grep -o '^CONFIG_TARGET_DEVICE_mediatek_filogic_DEVICE_[A-Za-z0-9_.+-]*=y' .config \
  | sed 's/^CONFIG_//;s/=y$//' || true)

config_unset TARGET_mediatek_filogic_DEVICE_xiaomi_redmi-router-ax6000
config_unset TARGET_mediatek_filogic_DEVICE_xiaomi_redmi-router-ax6000-stock
config_set TARGET_mediatek_filogic_DEVICE_xiaomi_redmi-router-ax6000-ubootmod

# ---- Remove extra LuCI applications from the upstream DAE profile ----
# Keep base LuCI and MTK Wi-Fi management; requested applications are re-enabled below.
while IFS= read -r key; do
  case "$key" in
    PACKAGE_luci-app-mtwifi-cfg)
      ;;
    *)
      config_unset "$key"
      ;;
  esac
done < <(grep -o '^CONFIG_PACKAGE_luci-app-[A-Za-z0-9_.+-]*=y' .config \
  | sed 's/^CONFIG_//;s/=y$//' || true)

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
  PACKAGE_uboot-envtools \
  PACKAGE_wpad-openssl; do
  config_set "$pkg"
done

# ---- Current OpenClash source and nftables dependencies ----
rm -rf package/luci-app-openclash
mkdir -p package/luci-app-openclash
pushd package/luci-app-openclash >/dev/null
git init -q
git remote add origin https://github.com/vernesong/OpenClash.git
git config core.sparseCheckout true
echo 'luci-app-openclash' > .git/info/sparse-checkout
git pull --depth 1 origin master
popd >/dev/null

for pkg in \
  PACKAGE_luci-app-openclash \
  PACKAGE_dnsmasq-full \
  PACKAGE_bash \
  PACKAGE_curl \
  PACKAGE_ca-bundle \
  PACKAGE_ip-full \
  PACKAGE_ruby \
  PACKAGE_ruby-yaml \
  PACKAGE_unzip \
  PACKAGE_kmod-tun \
  PACKAGE_kmod-inet-diag \
  PACKAGE_kmod-nft-tproxy \
  PACKAGE_luci-compat; do
  config_set "$pkg"
done
config_unset PACKAGE_dnsmasq

# ---- Argon theme, settings page and Chinese translation ----
rm -rf package/luci-theme-argon
git clone --depth 1 https://github.com/jerrykuku/luci-theme-argon.git \
  package/luci-theme-argon
config_set PACKAGE_luci-theme-argon
config_set PACKAGE_luci-app-argon-config
config_set PACKAGE_luci-i18n-argon-config-zh-cn
config_unset PACKAGE_luci-theme-bootstrap-mod

if [ -f feeds/luci/collections/luci/Makefile ]; then
  sed -i 's/luci-theme-bootstrap/luci-theme-argon/g' \
    feeds/luci/collections/luci/Makefile
fi

# ---- Default management address and empty initial root password ----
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

curl -fL --retry 3 "$MIHOMO_URL" -o /tmp/mihomo-24.10.gz
gzip -dc /tmp/mihomo-24.10.gz > files/etc/openclash/core/clash_meta
chmod 0755 files/etc/openclash/core/clash_meta

mkdir -p files/etc
cat > files/etc/ax6000-build-info <<EOF
Source: https://github.com/padavanonly/immortalwrt-mt798x-6.6
Branch: openwrt-24.10-6.6
Target: mediatek/filogic/xiaomi_redmi-router-ax6000-ubootmod
Layout: H-da immortalwrt-110m (UBI 0x600000 + 0x6e00000)
Firmware: squashfs-sysupgrade.bin (not official OpenWrt U-Boot sysupgrade.itb)
LAN: 192.168.6.1/24
Root password: empty
Firewall: firewall4/nftables
OpenClash: current master source
Mihomo: ${MIHOMO_URL}
Argon: purple primary #5e72e4, dark primary #483d8b
EOF

make defconfig

echo '===== Selected target and packages ====='
grep -E 'TARGET_(DEVICE_)?mediatek_filogic_DEVICE_xiaomi_redmi-router-ax6000|PACKAGE_(firewall4|nftables|luci-app-openclash|luci-theme-argon|luci-app-argon-config|dnsmasq-full)' .config || true
