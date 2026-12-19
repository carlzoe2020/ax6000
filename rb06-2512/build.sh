#!/usr/bin/env bash
set -euo pipefail
root=$PWD
tools=$root/rb06-2512
release=4fc16f2985a358bd43bb522e43f05395fcbd6ed5
mtk=6b6cb49719cc3ec228ee373fe767ddf48c525a70
cutoff=7e9c221aed5a738a24d2665dc80184a84c9ec595
dae=2feceaca37f9f54754a95a574a86220f508854ac
fetch() {
  git -C "$1" -c protocol.version=2 fetch --no-tags --depth=1 "https://github.com/$2.git" "$3"
  test "$(git -C "$1" rev-parse FETCH_HEAD)" = "$3"
}
case "$1" in
prepare)
  mkdir -p provenance
  git init -q firmware
  fetch firmware immortalwrt/immortalwrt "$release"
  git -C firmware checkout --detach "$release"
  git init -q cutoff
  git init -q donor
  fetch cutoff immortalwrt/immortalwrt "$cutoff"
  fetch donor chasey-dev/immortalwrt-mt798x-rebase "$mtk"
  printf '%s\n' "$root/cutoff/.git/objects" "$root/donor/.git/objects" > firmware/.git/objects/info/alternates
  git init -q dae
  fetch dae daeuniverse/openwrt-packages "$dae"
  git -C dae checkout --detach "$dae"
  cd firmware
  # Keep 25.12.2's release metadata, feeds, base userspace and toolchain.
  # Take the full matching generic + target patch stack and kernel packages.
  git restore --source="$mtk" --staged --worktree -- target/linux/generic target/linux/mediatek package/kernel
  # Bring in MTK additions, deletions and build glue relative to its documented baseline.
  git diff --no-renames --name-only -z "$cutoff" "$mtk" -- package tools include scripts config target/linux defconfig toolchain \
    ':(exclude)include/version.mk' ':(exclude)package/base-files/image-config.in' > ../paths0
  python3 "$tools/port.py"
  git diff --cached --stat > ../provenance/port.txt
  git diff --exit-code "$release" -- feeds.conf.default include/version.mk package/base-files/image-config.in
  grep -F '25.12.2' include/version.mk
  grep -F 'r38135-0c4cd0f9920a' include/version.mk
  cp feeds.conf.default ../provenance/
  printf '%s\n' "$release" "$mtk" "$cutoff" "$dae" > ../provenance/commits.txt
  python3 "$tools/packages.py"
  # Keep source timestamps stable across identical fresh checkouts.
  stamp=$(git -C ../donor log -1 --format=%ct "$mtk")
  find tools toolchain include -exec touch -h -d "@$stamp" {} +
  ;;
config)
  cd firmware
  ./scripts/feeds update -a
  # The archived Rust 1.96.0 CI LLVM binary returned HTTP 404.
  rust=feeds/packages/lang/rust/Makefile
  sed -i 's/--set=llvm.download-ci-llvm=true/--set=llvm.download-ci-llvm=false/' "$rust"
  grep -F -- '--set=llvm.download-ci-llvm=false' "$rust"
  bash "$tools/rust.sh" "$rust"
  ./scripts/feeds install -a
  python3 "$tools/config.py"
  make defconfig
  python3 "$tools/config.py" check
  ./scripts/diffconfig.sh > ../provenance/diffconfig
  df -h .
  ;;
*) exit 2 ;;
esac
