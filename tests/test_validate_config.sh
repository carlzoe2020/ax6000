#!/usr/bin/env bash
set -euo pipefail

repo_root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
workflow="$repo_root/.github/workflows/build.yml"

validation_script="$(ruby -ryaml -e '
  workflow = YAML.load_file(ARGV.fetch(0))
  steps = workflow.fetch("jobs").fetch("build").fetch("steps")
  step = steps.find { |entry| entry["name"] == "Validate requested configuration" }
  abort "validation step not found" unless step
  print step.fetch("run")
' "$workflow")"

test_dir="$(mktemp -d)"
trap 'rm -rf "$test_dir"' EXIT

mkdir -p \
  "$test_dir/files/etc/openclash/core" \
  "$test_dir/files/etc/uci-defaults" \
  "$test_dir/package/base-files/files/etc"

cat > "$test_dir/.config" <<'EOF'
CONFIG_TARGET_mediatek=y
CONFIG_TARGET_mediatek_filogic=y
CONFIG_TARGET_mediatek_filogic_DEVICE_xiaomi_redmi-router-ax6000=y
CONFIG_PACKAGE_firewall4=y
CONFIG_PACKAGE_nftables-json=y
CONFIG_PACKAGE_dnsmasq-full=y
CONFIG_PACKAGE_kmod-nft-tproxy=y
CONFIG_PACKAGE_luci-app-openclash=y
CONFIG_PACKAGE_luci-theme-argon=y
CONFIG_PACKAGE_luci-app-argon-config=y
EOF

cat > "$test_dir/files/etc/uci-defaults/99-customer-defaults" <<'EOF'
uci -q set network.lan.ipaddr='192.168.6.1'
uci -q set network.lan.netmask='255.255.255.0'
uci -q set argon.@global[0].primary='#5e72e4'
EOF

printf 'root::0:0:99999:7:::\n' > "$test_dir/package/base-files/files/etc/shadow"
printf '#!/bin/sh\nexit 0\n' > "$test_dir/files/etc/openclash/core/clash_meta"
chmod 0755 "$test_dir/files/etc/openclash/core/clash_meta"

(cd "$test_dir" && bash -euo pipefail -c "$validation_script")
