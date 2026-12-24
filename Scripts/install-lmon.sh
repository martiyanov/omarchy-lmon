#!/bin/sh
# Fetch the official lmon 1.57.4 helper for this Omarchy plugin.
# The tarball and the executable are both pinned by SHA-256.
set -eu

VERSION="1.57.4"
TAG="v$VERSION"
case "$(uname -s 2>/dev/null || true):$(uname -m 2>/dev/null || true)" in
  Linux:x86_64|Linux:amd64)
    ARCH="amd64"
    TAR_SHA="2664d5831d8cd987d92c082aa6088af6f8169da05233474c4e321f62ff2c21bd"
    BIN_SHA="ae1db21b00dcac861530b59c9e8c92947ecf505c3440b0a5973773641fb910d8"
    ;;
  Linux:aarch64|Linux:arm64)
    ARCH="arm64"
    TAR_SHA="4dbf66f2327e362d67bbfe319fad15b87c60e2034d3e13edab804a85cf6b2a0f"
    BIN_SHA="55e3b27942de664778c9cd9c418b77645d05f9d6846825a2e79ec8ac5df9b8d1"
    ;;
  *)
    echo "lmon: unsupported CPU architecture: $(uname -m)" >&2
    exit 2
    ;;
esac

DATA="${XDG_DATA_HOME:-$HOME/.local/share}/omarchy-lmon"
DEST="$DATA/lmon"

if [ -x "$DEST" ] && printf '%s  %s\n' "$BIN_SHA" "$DEST" | sha256sum -c - >/dev/null 2>&1; then
  exit 0
fi

TMP="$(mktemp -d "${TMPDIR:-/tmp}/omarchy-lmon.XXXXXX")"
DEST_TMP=""
cleanup() {
  [ -n "${DEST_TMP:-}" ] && rm -f -- "$DEST_TMP"
  rm -rf -- "$TMP"
}
trap cleanup EXIT HUP INT TERM
ARCHIVE="$TMP/lmon_linux_$ARCH.tar.gz"
URL="https://github.com/martiyanov/lmon/releases/download/$TAG/lmon_linux_$ARCH.tar.gz"

echo "lmon: installing official lmon $VERSION ($ARCH)…" >&2
curl -fsSL --retry 2 --retry-delay 2 --connect-timeout 10 --max-time 60 "$URL" -o "$ARCHIVE"
printf '%s  %s\n' "$TAR_SHA" "$ARCHIVE" | sha256sum -c - >&2
tar -xzf "$ARCHIVE" -C "$TMP" lmon
printf '%s  %s\n' "$BIN_SHA" "$TMP/lmon" | sha256sum -c - >&2

mkdir -p "$DATA"
# A unique temp file in the destination directory avoids two concurrent
# installers writing the same staging file; mv within the same directory is
# atomic, so a reader sees either the old complete binary or the new one.
DEST_TMP="$(mktemp "$DATA/.lmon.XXXXXX")"
install -m 755 "$TMP/lmon" "$DEST_TMP"
mv -f -- "$DEST_TMP" "$DEST"
DEST_TMP=""
