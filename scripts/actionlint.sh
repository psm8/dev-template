#!/usr/bin/env bash
# Lint .github/workflows with a pinned actionlint binary, downloaded once and checked against its sha256.
# Usage: scripts/actionlint.sh [actionlint args...]
set -euo pipefail
root=$(git rev-parse --show-toplevel)
cd "$root"

version=1.7.12
case "$(uname -s)-$(uname -m)" in
  Linux-x86_64)                   asset=linux_amd64.tar.gz;   sha=8aca8db96f1b94770f1b0d72b6dddcb1ebb8123cb3712530b08cc387b349a3d8 ;;
  Linux-aarch64)                  asset=linux_arm64.tar.gz;   sha=325e971b6ba9bfa504672e29be93c24981eeb1c07576d730e9f7c8805afff0c6 ;;
  Darwin-arm64)                   asset=darwin_arm64.tar.gz;  sha=aba9ced2dee8d27fecca3dc7feb1a7f9a52caefa1eb46f3271ea66b6e0e6953f ;;
  Darwin-x86_64)                  asset=darwin_amd64.tar.gz;  sha=5b44c3bc2255115c9b69e30efc0fecdf498fdb63c5d58e17084fd5f16324c644 ;;
  MINGW*-x86_64|MSYS*-x86_64)     asset=windows_amd64.zip;    sha=6e7241b51e6817ea6a047693d8e6fed13b31819c9a0dd6c5a726e1592d22f6e9 ;;
  *) echo "actionlint.sh: unsupported platform $(uname -s)-$(uname -m)" >&2; exit 1 ;;
esac

dir="${XDG_CACHE_HOME:-$HOME/.cache}/ci-tools/actionlint-$version"
bin="$dir/actionlint"; [[ $asset == *.zip ]] && bin="$bin.exe"

if [ ! -x "$bin" ]; then
  mkdir -p "$dir"
  archive="$dir/$asset"
  curl -fsSL -o "$archive" "https://github.com/rhysd/actionlint/releases/download/v$version/actionlint_${version}_$asset"
  echo "$sha  $archive" | sha256sum -c --quiet - || { rm -f "$archive"; echo "actionlint.sh: checksum mismatch" >&2; exit 1; }
  if [[ $asset == *.zip ]]; then unzip -oq "$archive" actionlint.exe -d "$dir"; else tar -xzf "$archive" -C "$dir" actionlint; fi
  rm -f "$archive"
fi

# actionlint lints run: blocks with shellcheck only when it is on PATH (it is on GitHub runners).
exec "$bin" "$@"
