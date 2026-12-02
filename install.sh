#!/bin/sh
# Install the newest Clew release.
#
#   curl -fsSL https://raw.githubusercontent.com/clewdb/clew/main/install.sh | sh
#
# The script reads the channel manifest on github.com/clewdb/releases to find the newest release,
# downloads the archive for this computer, checks its SHA-256 and puts the `clew` binary in a
# folder on your path. It does not use sudo.
#
# Settings (environment variables):
#   CLEW_VERSION      A version to install, for example 0.1.0-rc.1. Default: the newest release.
#   CLEW_CHANNEL      stable, rc or nightly. Default: stable, else rc while no stable release exists.
#   CLEW_INSTALL_DIR  The folder for the binary. Default: $HOME/.local/bin.
#   CLEW_LIBC         gnu or musl, Linux only. Default: gnu if glibc is 2.34 or newer, else musl.

set -eu

REPO_URL="https://github.com/clewdb/releases/releases/download"
INSTALL_DIR="${CLEW_INSTALL_DIR:-$HOME/.local/bin}"

say() { printf 'clew-install: %s\n' "$*" >&2; }
fail() { say "error: $*"; exit 1; }

need() { command -v "$1" >/dev/null 2>&1 || fail "this script needs '$1'"; }
need curl
need tar
need uname

# The platform of this computer.
os=$(uname -s)
arch=$(uname -m)
case "$arch" in
  x86_64 | amd64) arch=x86_64 ;;
  aarch64 | arm64) arch=aarch64 ;;
  *) fail "no Clew binary for the CPU '$arch'. Use Docker: https://www.clewdb.com/docs/get-started/quickstart/" ;;
esac

glibc_ok() {
  # True if the C library is glibc 2.34 or newer.
  v=$(ldd --version 2>&1 | head -n 1 | grep -o '[0-9][0-9]*\.[0-9][0-9]*$' || true)
  [ -n "$v" ] || return 1
  major=${v%%.*}
  minor=${v#*.}
  [ "$major" -gt 2 ] || { [ "$major" -eq 2 ] && [ "$minor" -ge 34 ]; }
}

case "$os" in
  Linux)
    libc="${CLEW_LIBC:-}"
    if [ -z "$libc" ]; then
      if glibc_ok; then libc=gnu; else libc=musl; fi
    fi
    case "$libc" in gnu | musl) ;; *) fail "CLEW_LIBC must be gnu or musl" ;; esac
    platform="linux-$arch-$libc"
    ;;
  Darwin)
    [ "$arch" = aarch64 ] || fail "Clew has a macOS binary for Apple silicon only. On an Intel Mac, use Docker: https://www.clewdb.com/docs/get-started/quickstart/"
    platform="macos-aarch64"
    ;;
  *) fail "no Clew binary for '$os'. Use Docker: https://www.clewdb.com/docs/get-started/quickstart/" ;;
esac

tmp=$(mktemp -d 2>/dev/null || mktemp -d -t clew)
trap 'rm -rf "$tmp"' EXIT INT TERM

fetch() { curl -fsSL --retry 3 -o "$2" "$1"; }

# The version, and the SHA-256 of the archive.
sha=""
if [ -n "${CLEW_VERSION:-}" ]; then
  version=${CLEW_VERSION#v}
  fetch "$REPO_URL/v$version/SHA256SUMS" "$tmp/SHA256SUMS" || fail "no release $version on https://github.com/clewdb/releases/releases"
  sha=$(grep " clew-$version-$platform.tar.gz\$" "$tmp/SHA256SUMS" | cut -d ' ' -f 1 || true)
else
  if [ -n "${CLEW_CHANNEL:-}" ]; then channels=$CLEW_CHANNEL; else channels="stable rc"; fi
  version=""
  for channel in $channels; do
    if fetch "$REPO_URL/channel/$channel.json" "$tmp/manifest.json" 2>/dev/null; then
      manifest=$(tr -d '\n' <"$tmp/manifest.json")
      version=$(printf '%s' "$manifest" | sed -n 's/.*"name":"\([^"]*\)".*/\1/p')
      sha=$(printf '%s' "$manifest" | grep -o "{[^{}]*\"platform\":\"$platform\"[^{}]*}" |
        sed -n 's/.*"sha256":"\([0-9a-f]*\)".*/\1/p' | head -n 1)
      [ -n "$version" ] && break
    fi
  done
  [ -n "$version" ] || fail "no release found in the channel '$channels'"
fi
[ -n "$sha" ] || fail "release $version has no binary for $platform"

file="clew-$version-$platform.tar.gz"
say "installing Clew $version ($platform)"
fetch "$REPO_URL/v$version/$file" "$tmp/$file" || fail "could not download $REPO_URL/v$version/$file"

# Check the archive.
if command -v sha256sum >/dev/null 2>&1; then
  got=$(sha256sum "$tmp/$file" | cut -d ' ' -f 1)
elif command -v shasum >/dev/null 2>&1; then
  got=$(shasum -a 256 "$tmp/$file" | cut -d ' ' -f 1)
else
  fail "this script needs 'sha256sum' or 'shasum' to check the download"
fi
[ "$got" = "$sha" ] || fail "the SHA-256 of $file is $got, not $sha. The download is not correct."

tar -xzf "$tmp/$file" -C "$tmp" clew
mkdir -p "$INSTALL_DIR"
# Move into place in one step, so a running `clew` keeps its old file.
mv -f "$tmp/clew" "$INSTALL_DIR/clew.new"
chmod 0755 "$INSTALL_DIR/clew.new"
mv -f "$INSTALL_DIR/clew.new" "$INSTALL_DIR/clew"

say "installed $INSTALL_DIR/clew"
"$INSTALL_DIR/clew" --version >&2 || true

case ":$PATH:" in
  *":$INSTALL_DIR:"*) say "start a node with: clew start" ;;
  *)
    say "$INSTALL_DIR is not on your PATH. Add this line to your shell profile:"
    say "  export PATH=\"$INSTALL_DIR:\$PATH\""
    say "then start a node with: clew start"
    ;;
esac

