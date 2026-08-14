#!/usr/bin/env bash
set -euo pipefail

repo_root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
workflow="$repo_root/.github/workflows/build.yml"
customizer="$repo_root/scripts/customize.sh"
readme="$repo_root/README.md"

workflow_value() {
  local key="$1"
  ruby -ryaml -e '
    workflow = YAML.load_file(ARGV.fetch(0))
    puts workflow.fetch("env").fetch(ARGV.fetch(1))
  ' "$workflow" "$key"
}

test "$(workflow_value REPO_URL)" = 'https://github.com/immortalwrt/immortalwrt'
test "$(workflow_value REPO_REF)" = 'v23.05.7'

grep -Fq 'CONFIG_TARGET_mediatek_filogic_DEVICE_xiaomi_redmi-router-ax6000=y' "$workflow"
! grep -Fq 'CONFIG_TARGET_mediatek_filogic_DEVICE_xiaomi_redmi-router-ax6000-stock=y' "$workflow"
! grep -Fq 'CONFIG_TARGET_mediatek_filogic_DEVICE_xiaomi_redmi-router-ax6000-ubootmod=y' "$workflow"

grep -Fq '*xiaomi_redmi-router-ax6000-squashfs-factory.bin' "$workflow"
grep -Fq '*xiaomi_redmi-router-ax6000-squashfs-sysupgrade.bin' "$workflow"
grep -Fq -- '-stock-' "$workflow"
grep -Fq -- '-ubootmod-' "$workflow"
grep -Fq 'Redmi-AX6000-ImmortalWrt-23.05.7-Custom-Uboot-OpenClash-Argon' "$workflow"

for required in \
  PACKAGE_firewall4 \
  PACKAGE_nftables-json \
  PACKAGE_dnsmasq-full \
  PACKAGE_kmod-nft-tproxy \
  PACKAGE_luci-app-openclash \
  PACKAGE_luci-theme-argon \
  PACKAGE_luci-app-argon-config; do
  grep -Fq "$required" "$customizer"
done

grep -Fq "192.168.6.1" "$customizer"
grep -Fq "255.255.255.0" "$customizer"
grep -Fq "#5e72e4" "$customizer"
grep -Fq "#483d8b" "$customizer"
grep -Fq "files/etc/openclash/core/clash_meta" "$customizer"
grep -Fq "root::" "$workflow"
! grep -Fq 'reboot' "$customizer"

for forbidden in \
  PACKAGE_luci-app-passwall \
  PACKAGE_luci-app-ssr-plus \
  PACKAGE_luci-app-adguardhome \
  PACKAGE_luci-app-mosdns \
  PACKAGE_dockerd \
  PACKAGE_luci-app-istorex; do
  grep -Fq "$forbidden" "$customizer"
done

grep -Fq 'v23.05.7' "$readme"
grep -Fq 'custom U-Boot layout' "$readme"
