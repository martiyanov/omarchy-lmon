#!/usr/bin/env bash
set -euo pipefail

ROOT="$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)"
WORK="$(mktemp -d)"
cleanup() { rm -rf "$WORK"; }
trap cleanup EXIT HUP INT TERM

case "$(uname -m)" in
  x86_64|amd64)
    ARCH=amd64
    BIN_SHA=ae1db21b00dcac861530b59c9e8c92947ecf505c3440b0a5973773641fb910d8
    ;;
  aarch64|arm64)
    ARCH=arm64
    BIN_SHA=55e3b27942de664778c9cd9c418b77645d05f9d6846825a2e79ec8ac5df9b8d1
    ;;
  *) echo "unsupported test arch: $(uname -m)" >&2; exit 2 ;;
esac

CACHE="$WORK/lmon_linux_${ARCH}.tar.gz"
if [ -n "${LMON_TEST_TARBALL:-}" ]; then
  cp "$LMON_TEST_TARBALL" "$CACHE"
else
  curl -fsSL --retry 1 --connect-timeout 10 --max-time 60 \
    "https://github.com/martiyanov/lmon/releases/download/v1.57.4/lmon_linux_${ARCH}.tar.gz" -o "$CACHE"
fi

FAKEBIN="$WORK/fakebin"
mkdir -p "$FAKEBIN"
cat > "$FAKEBIN/curl" <<'CURL'
#!/bin/sh
out=""
while [ "$#" -gt 0 ]; do
  if [ "$1" = "-o" ]; then out="$2"; shift 2; else shift; fi
done
[ -n "${LMON_TEST_PIDFILE:-}" ] && echo "$$" > "$LMON_TEST_PIDFILE"
sleep "${LMON_TEST_SLEEP:-0}"
cp "${LMON_TEST_ARCHIVE:?}" "$out"
CURL
chmod +x "$FAKEBIN/curl"

echo "== concurrent first installs into one shared destination =="
DATA_SHARED="$WORK/data-shared"
PATH="$FAKEBIN:$PATH" LMON_TEST_ARCHIVE="$CACHE" LMON_TEST_SLEEP=1 XDG_DATA_HOME="$DATA_SHARED" \
  /bin/sh "$ROOT/Scripts/install-lmon.sh" >"$WORK/a.log" 2>&1 &
p1=$!
PATH="$FAKEBIN:$PATH" LMON_TEST_ARCHIVE="$CACHE" LMON_TEST_SLEEP=1 XDG_DATA_HOME="$DATA_SHARED" \
  /bin/sh "$ROOT/Scripts/install-lmon.sh" >"$WORK/b.log" 2>&1 &
p2=$!
set +e
wait "$p1"; s1=$?
wait "$p2"; s2=$?
set -e
[ "$s1" -eq 0 ] && [ "$s2" -eq 0 ] || { echo "concurrent install failed: $s1/$s2"; cat "$WORK/a.log" "$WORK/b.log"; exit 1; }
got="$DATA_SHARED/omarchy-lmon/lmon"
actual="$(sha256sum "$got" | awk '{print $1}')"
[ "$actual" = "$BIN_SHA" ] || { echo "bad installed sha: $actual"; exit 1; }
[ "$(ls -A "$DATA_SHARED/omarchy-lmon")" = "lmon" ] || { echo "staging leftovers in $DATA_SHARED"; ls -la "$DATA_SHARED/omarchy-lmon"; exit 1; }
echo "two concurrent installs (same destination): OK, final binary matches pinned SHA, no staging leftovers"

echo "== slow download is bounded and leaves no orphan =="
DATA_C="$WORK/data-c"
PIDFILE="$WORK/slow.pid"
set +e
PATH="$FAKEBIN:$PATH" LMON_TEST_ARCHIVE="$CACHE" LMON_TEST_SLEEP=30 \
  LMON_TEST_PIDFILE="$PIDFILE" XDG_DATA_HOME="$DATA_C" \
  timeout --kill-after=2 2 /bin/sh "$ROOT/Scripts/install-lmon.sh" >"$WORK/slow.log" 2>&1
rc=$?
set -e
[ "$rc" -eq 124 ] || { echo "expected timeout exit 124, got $rc"; cat "$WORK/slow.log"; exit 1; }
sleep 1
if [ -f "$PIDFILE" ]; then
  pid="$(cat "$PIDFILE")"
  if kill -0 "$pid" 2>/dev/null; then
    echo "slow curl child is still alive: pid $pid"; exit 1
  fi
fi
[ ! -e "$DATA_C/omarchy-lmon/lmon" ] || { echo "a timed-out install left a helper"; exit 1; }
echo "slow download: timeout 124, curl child gone, no helper left behind"
