#!/bin/sh
# check-channel.sh [ROOT] [CHANNEL]: every channel's file in etc/pkg/channels
# points at that channel's release of nextbsd-pkg, and etc/pkg/NextBSD.conf is
# a link to one of them, CHANNEL's if given (nextbsd/nextbsd#799).
set -eu
R=${1:-rootfs}/private/etc/pkg
WANT=${2:-}
for c in continuous beta release; do
  f="$R/channels/$c.conf"
  [ -f "$f" ] || { echo "FAIL: no $f" >&2; exit 1; }
  url=$(sed -n 's/^[[:space:]]*url:[[:space:]]*"\(.*\)",*$/\1/p' "$f")
  want="https://github.com/nextbsd/nextbsd-pkg/releases/download/$c-\${MACHINE}"
  [ "$url" = "$want" ] || { echo "FAIL: $c.conf's url is '$url', not '$want'" >&2; exit 1; }
done
[ -L "$R/NextBSD.conf" ] || { echo "FAIL: NextBSD.conf is not a link" >&2; exit 1; }
to=$(readlink "$R/NextBSD.conf")
case "$to" in
  channels/continuous.conf|channels/beta.conf|channels/release.conf) ;;
  *) echo "FAIL: NextBSD.conf links to '$to', not a channel's file" >&2; exit 1 ;;
esac
[ -z "$WANT" ] || [ "$to" = "channels/$WANT.conf" ] || { echo "FAIL: NextBSD.conf links to '$to'; this branch's channel is $WANT" >&2; exit 1; }
echo "OK: NextBSD.conf links to $to"
