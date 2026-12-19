#!/usr/bin/env bash
# Archive overlay separately to preserve permissions when downloading a ZIP.
set -euo pipefail
dir=firmware/bin/targets/mediatek/filogic
shopt -s nullglob
archives=("$dir"/*-imagebuilder-*.tar.zst)
manifests=("$dir"/*xiaomi_redmi-router-ax6000-110m*.manifest)
[[ ${#archives[@]} == 1 ]]
mkdir -p builder
cp "${archives[0]}" builder/
tar -C firmware -czf builder/overlay.tar.gz files
cp rb06-2512/README.md builder/
if (( ${#manifests[@]} )); then cp "${manifests[0]}" builder/profile.manifest; fi
cd builder
tar --zstd -tf ./*.tar.zst > contents.txt
for pkg in luci-app-openclash honk luci-app-honk luci-theme-argon; do
  grep -Eq "/packages/${pkg}[-_][0-9]" contents.txt || { echo "Standalone package missing: $pkg"; exit 1; }
done
sha256sum ./* > ../builder.sha256
mv ../builder.sha256 sha256sums
