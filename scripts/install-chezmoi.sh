#!/bin/sh
# install-chezmoi.sh: install a pinned, checksum-verified chezmoi.
#
# Usage: install-chezmoi.sh <bin-dir>
#
# chezmoi runs every script in this source on every machine, so the binary is
# pinned by version and verified by SHA-256 rather than piped from an installer
# as "latest". Used by install.sh on a fresh machine and by every workflow.
# Runs on macOS and Linux, x86-64 and arm64. Windows installs with winget.
#
# To upgrade, run scripts/bump-chezmoi.sh, which rewrites the version and the
# four digests together from the release's checksums file. A monthly workflow
# does that and opens a pull request.

set -eu

VERSION="2.75.0"
SHA256_linux_amd64="b98d9f3b398399417924a8f999b36a3bad6f970d0758897f7299abf437e18f84"
SHA256_linux_arm64="e591b245c90a553ca7c5cdf124db4f91fecce93a7e1d8ebdb7bc9cca07143133"
SHA256_darwin_amd64="a18794438c8ab013783aeaab29fe88469829afbb87ac8ce83afd4bd53cfa37f1"
SHA256_darwin_arm64="685845cb4018e9c99c6ab3aa8d14bef095f2d3eef74daf18bf88001bd69de013"

[ $# -eq 1 ] || {
  echo "usage: install-chezmoi.sh <bin-dir>" >&2
  exit 2
}

case "$(uname -s)" in
  Linux) os=linux ;;
  Darwin) os=darwin ;;
  *)
    echo "install-chezmoi: unsupported OS $(uname -s); install chezmoi $VERSION another way" >&2
    exit 1
    ;;
esac
case "$(uname -m)" in
  x86_64 | amd64) arch=amd64 ;;
  aarch64 | arm64) arch=arm64 ;;
  *)
    echo "install-chezmoi: unsupported architecture $(uname -m); install chezmoi $VERSION another way" >&2
    exit 1
    ;;
esac

# The digest for this platform. CHEZMOI_SHA256 replaces it, which is how the
# CI control proves that a wrong digest stops the install.
case "$os-$arch" in
  linux-amd64) want="$SHA256_linux_amd64" ;;
  linux-arm64) want="$SHA256_linux_arm64" ;;
  darwin-amd64) want="$SHA256_darwin_amd64" ;;
  darwin-arm64) want="$SHA256_darwin_arm64" ;;
esac
want="${CHEZMOI_SHA256:-$want}"

# GNU coreutils has sha256sum; macOS has shasum.
sha256_of() {
  if command -v sha256sum >/dev/null 2>&1; then
    sha256sum "$1" | cut -d' ' -f1
  else
    shasum -a 256 "$1" | cut -d' ' -f1
  fi
}

tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT

asset="chezmoi_${VERSION}_${os}_${arch}.tar.gz"
curl -fsSL --retry 3 -o "$tmp/$asset" \
  "https://github.com/twpayne/chezmoi/releases/download/v${VERSION}/${asset}"

got="$(sha256_of "$tmp/$asset")"
if [ "$got" != "$want" ]; then
  echo "install-chezmoi: checksum mismatch for $asset" >&2
  echo "  expected $want" >&2
  echo "  got      $got" >&2
  exit 1
fi

mkdir -p "$1"
tar -xzf "$tmp/$asset" -C "$tmp" chezmoi
install -m 0755 "$tmp/chezmoi" "$1/chezmoi"
"$1/chezmoi" --version
