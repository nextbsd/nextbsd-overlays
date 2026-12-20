#!/bin/sh
# check-lists.sh: every line of system-files and machine-files matches a file
# in rootfs/, and no file is on both lists (#43).
set -eu
cd "$(dirname "$0")/.."
expand() {
  sed -e 's/#.*//' -e '/^[[:space:]]*$/d' "$1" | while IFS= read -r pat; do
    ( cd rootfs; n=0
      for f in $pat; do
        if [ -e "$f" ] || [ -L "$f" ]; then echo "$f"; n=1; fi
      done
      [ "$n" = 1 ] || { echo "FAIL: $1: nothing in rootfs/ matches $pat" >&2; exit 1; } ) || exit 1
  done
}
s=$(expand system-files)
m=$(expand machine-files)
both=$(printf '%s\n%s\n' "$s" "$m" | sort | uniq -d)
[ -z "$both" ] || { echo "FAIL: on both lists: $both" >&2; exit 1; }
echo "OK: $(echo "$s" | wc -l | tr -d ' ') system files, $(echo "$m" | wc -l | tr -d ' ') of the computer's own"
echo "Added only where missing:"
( cd rootfs && find . \( -type f -o -type l \) | sed 's#^\./##' ) | sort > /tmp/all.$$
printf '%s\n%s\n' "$s" "$m" | sort | comm -23 /tmp/all.$$ - | sed 's/^/  /'
rm -f /tmp/all.$$
