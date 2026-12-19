#!/usr/bin/env bash
set -euo pipefail
# Exclude application selections from the toolchain fingerprint. Never restore
# a toolchain with a different ABI, compiler, SDK source or absolute host path.
cd firmware
{
  head -3 ../provenance/commits.txt
  pwd
  gcc --version
  uname -m
  grep -E '^CONFIG_(TARGET_mediatek|TARGET_ARCH_PACKAGES|ARCH|GCC|BINUTILS|LIBC|MUSL|USE_|TOOLCHAIN|KERNEL_HEADERS|HOST|CCACHE|DEVEL|BUILD_ALL_HOST_TOOLS|GDB|NASM|EXTERNAL_TOOLCHAIN|SOFT_FLOAT|TARGET_OPTIMIZATION|IB)[^=]*=' .config | LC_ALL=C sort
  git ls-files -s -- tools toolchain include
} > ../provenance/toolchain-inputs
tc=$(sha256sum ../provenance/toolchain-inputs | cut -c1-24)
dl=$(cat ../provenance/commits.txt feeds.conf.default .config | sha256sum | cut -c1-24)
printf 'tc=%s\ndl=%s\n' "$tc" "$dl" >> "$GITHUB_OUTPUT"
