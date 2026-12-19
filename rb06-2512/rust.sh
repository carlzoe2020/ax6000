#!/usr/bin/env bash
# Match the feed's toolchain exactly. Use its normal source build as a fallback.
set -euo pipefail
mk=$1
version=$(sed -n 's/^PKG_VERSION:=//p' "$mk")
target=aarch64-unknown-linux-musl
[[ "$version" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]]
if command -v rustup >/dev/null &&
   rustup toolchain install "$version" --profile minimal --target "$target" --component rust-src,llvm-tools-preview --no-self-update &&
   sysroot=$(rustup run "$version" rustc --print sysroot) &&
   [[ -x "$sysroot/bin/cargo" && -x "$sysroot/bin/rustc" && -d "$sysroot/lib/rustlib/$target/lib" ]] &&
   "$sysroot/bin/rustc" --version | grep -F "rustc $version " &&
   printf 'fn main() {}\n' | "$sysroot/bin/rustc" - --target "$target" --emit=obj -o /dev/null; then
  ln -s "$sysroot" "$PWD/.rust-release"
  python3 - "$mk" <<'PY'
from pathlib import Path
import sys
p=Path(sys.argv[1])
s=p.read_text()
assert s.count('$(eval $(call HostBuild))')==1
s=s[:s.index('define Host/Uninstall')]+'''define Host/Uninstall
	rm -f $(STAGING_DIR)/host/bin/{cargo,rustc,rustdoc}
endef
define Host/Prepare
	mkdir -p $(HOST_BUILD_DIR)
endef
define Host/Configure
	true
endef
define Host/Compile
	test "$(RUSTC_TARGET_ARCH)" = aarch64-unknown-linux-musl
endef
define Host/Install
	mkdir -p $(STAGING_DIR)/host/bin
	ln -sf $(TOPDIR)/.rust-release/bin/rustc $(STAGING_DIR)/host/bin/rustc
	ln -sf $(TOPDIR)/.rust-release/bin/cargo $(STAGING_DIR)/host/bin/cargo
	ln -sf $(TOPDIR)/.rust-release/bin/rustdoc $(STAGING_DIR)/host/bin/rustdoc
endef

'''+s[s.index('$(eval $(call HostBuild))'):]
p.write_text(s)
PY
  echo "Rust $version official host + $target" | tee ../provenance/rust.txt
else
  echo "Rust $version from source, CI LLVM disabled" | tee ../provenance/rust.txt
fi
