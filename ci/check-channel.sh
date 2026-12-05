#!/bin/sh
# check-channel.sh [ROOT]: the package channel in etc/pkg/NextBSD.channel is
# one of NextBSD's channels, and etc/pkg/NextBSD.conf's url points at that
# channel's release of nextbsd-pkg (nextbsd/nextbsd#799).
set -eu
R=${1:-rootfs}/private/etc/pkg
channel=$(grep -v '^[[:space:]]*#' "$R/NextBSD.channel" | grep -v '^[[:space:]]*$' | head -1 | tr -d '[:space:]')
case "$channel" in
  continuous|beta|release) ;;
  *) echo "FAIL: NextBSD.channel names '$channel', not continuous, beta or release" >&2; exit 1 ;;
esac
n=$(grep -v '^[[:space:]]*#' "$R/NextBSD.channel" | grep -c -v '^[[:space:]]*$')
[ "$n" -eq 1 ] || { echo "FAIL: NextBSD.channel has $n values; it must have one" >&2; exit 1; }
url=$(sed -n 's/^[[:space:]]*url:[[:space:]]*"\(.*\)",*$/\1/p' "$R/NextBSD.conf")
want="https://github.com/nextbsd/nextbsd-pkg/releases/download/${channel}-\${MACHINE}"
[ "$url" = "$want" ] || { echo "FAIL: NextBSD.conf's url is '$url'; for the $channel channel it must be '$want'" >&2; exit 1; }
echo "OK: channel $channel, NextBSD.conf points at ${channel}-\${MACHINE}"
