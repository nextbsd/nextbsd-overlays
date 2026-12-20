# nextbsd-overlays

System configuration files for NextBSD: `/etc`, the boot loader settings and
the new-account template.

## What updates do with each file

**The system's own files are always replaced by updates. Everything else is
only added if it's missing** ([#43](https://github.com/nextbsd/nextbsd-overlays/issues/43)).

| Files | New install | Update |
|---|---|---|
| On the `system-files` list: the boot settings, fonts, `pkg.conf`, system tables, the new-account template | From the `NextBSD-overlays` package | Replaced |
| On the `machine-files` list: accounts, groups, `hosts`, `fstab`, the package channel | Copied by the image build | Never touched, never added |
| Every other file: PAM, SSH, `sudoers`, CUPS, the shells, `sysctl.conf` and so on | Copied by the image build | Added only where it's missing; an existing one is never changed |

nextbsd-pkg builds the `NextBSD-overlays` package from this repository's
`main`. It owns the first group. Its post-install script adds the third group's
files where they're missing, from copies it keeps in
`/usr/share/nextbsd/defaults`, which are also there to compare with.

Local changes to a file that updates replace go elsewhere:
`/boot/loader.conf.local` for boot settings (not `/boot/loader.conf`, which
`nextbsd.conf` overrides) and `/etc/fonts/local.conf` for fonts. If someone
edited one of these files before the package owned it, pkg keeps their copy as
`<file>.pkgsave`.

A new file in `rootfs/` is in the third group unless it's put on a list.
`ci/check-lists.sh` checks the lists and prints that group.

## Layout

- `rootfs/` — copied onto the image root: `cp -R rootfs/. "$RF"/`
  for the CI image; nextbsd's image build leaves out what the package brought
  (`private/etc/*` account + service config, `pam.d/*`, pkg's
  `pkg.conf`, `pkg/channels/` and the `pkg/NextBSD.conf` link, and the
  `boot/loader.conf.d/nextbsd.conf` loader fragment)
- `iso/` — reserved for the live-ISO boot layer (currently inline in
  `nextbsd/build.sh`; to be migrated here)
- `system-files`, `machine-files` — the lists described above

`seed.sh <destroot>` copies every file that is absent, by hand, onto a root.

The overlay may hold symlinks; git stores them as links and both `cp -R` and
`seed.sh` copy them as links, never following them (their targets usually
belong to a package). Git cannot store an empty directory, so the overlay has
none.

## Package channel (nextbsd/nextbsd#799)

`/etc/pkg/channels/` has one complete repository config per channel:
`continuous.conf`, `beta.conf` and `release.conf`, each pointing at that
channel's release of nextbsd-pkg (`<channel>-${MACHINE}`). They are system
files: updates replace them.

`/etc/pkg/NextBSD.conf` is a link to one of them, and the link is the only
record of the channel a computer follows. It is the person's choice, so no
package contains it. Update.app and `serveradmin update channel` change it.
pkg follows the link and ignores the `channels` folder. A `NextBSD.conf` that
is a file of its own, because someone edited it, is left alone.

**Each branch of this repository links to its own channel**: `main` to
`continuous`, `beta` to `beta`. `ci/check-channel.sh` checks the files and,
in CI, that the link is the branch's.

## Display-server configuration (E25)

The libraries in nextbsd-displayserver-support read their configuration from
`/etc` (nextbsd-overlays#26):

- **`/etc/fonts`** — fontconfig's `fonts.conf` and `conf.d/`, exactly as the
  fontconfig 2.18.3 build in nextbsd-displayserver-support generates them
  (its CI log prints both). Fonts come from `/System/Library/Fonts`,
  `/Local/Library/Fonts`, `/Network/Library/Fonts`, `~/Library/Fonts`, then
  `/usr/X11/share/fonts`; the system cache is `/var/cache/fontconfig`.
  Each `conf.d/NN-*.conf` is a symlink to the template of the same name in
  `/usr/share/fontconfig/conf.avail`, the 23 upstream enables by default.
  The links are absolute: fontconfig's own install makes them relative
  (`../../../usr/share/...`), which on NextBSD would resolve from
  `/private/etc/fonts/conf.d` to `/private/usr/share` and dangle. Local
  rules go in `/etc/fonts/local.conf` (read through `51-local.conf`); a link
  removed from `conf.d` comes back with an update. One file in
  `conf.d` is NextBSD's own, not a link: `60-nextbsd-generic.conf` makes
  Inter the `sans-serif`, `serif` and `system-ui` font and JetBrains Mono
  the `monospace` one, bound strongly. fontconfig's own lists name only
  fonts NextBSD doesn't ship, and Skia (so WebKit) takes a strong match
  only.
- **`/etc/xkb`** — libxkbcommon's extra include path, searched before
  `/usr/share/X11/xkb` for local keymap additions (`rules/`, `symbols/`, ...).
- **`/etc/libinput`** — libinput's `local-overrides.quirks`.

`/etc/xkb` and `/etc/libinput` are not shipped: both are optional override
locations that the libraries skip silently when absent, and git cannot store
an empty directory (a placeholder file would end up in every admin's `/etc`).
Create them when you need an override.

The font cache is built by the `org.nextbsd.fc-cache` launchd job, which
ships with fc-cache in nextbsd-displayserver-support
(`/System/Library/LaunchDaemons`, like cupsd's job in
nextbsd-printing-support), not here: `/System` is package-owned, and the
job must be present exactly when fc-cache is. fc-cache creates
`/var/cache/fontconfig` (0755, root) itself, so the overlay ships no `/var`.

## The graphical login's PAM service

`private/etc/pam.d/loginwindow` is loginwindow's PAM service (from
[apps-loginwindow](https://github.com/nextbsd/apps-loginwindow)'s
`pam.d/loginwindow`, which explains its lines). This copy is the one source.
Like the other PAM files, it's added where it's missing and never replaced.

## pkg configuration

NextBSD's pkg (nextbsd-contrib `src/pkg`, patches 0002 and 0003) reads its
configuration from Darwin's real `/etc` path rather than `/usr/local/etc`:

- **`/etc/pkg.conf`** sets only `IGNORE_OSVERSION = yes`. It does not set
  `ABI`: NextBSD's pkg works it out itself, as `NextBSD:27:amd64` or
  `NextBSD:27:aarch64`.
- **`/etc/pkg/NextBSD.conf`** is the NextBSD repository,
  `https://github.com/nextbsd/nextbsd-pkg/releases/download/continuous-${MACHINE}`,
  unsigned, priority 100. `${MACHINE}` (amd64, arm64) is NextBSD's pkg
  variable for the release tag's architecture name, so one file serves both
  architectures.

pkg also reads `/usr/local/etc/pkg/repos/`, where a user adds any other
repository (for example FreeBSD's). pkg itself only ever comes from the
NextBSD repository, and packages from other repositories may only install
under `/usr/local` and `/var`. The image build no longer writes any pkg
configuration of its own.

## Why a separate repo

Config that ships as a plain package file is overwritten by every upgrade.
Keeping all of `/etc` here, with the lists saying which files are the
system's, means an upgrade can fix those and can't clobber the rest.

Plan / rationale: https://pkgdemon.github.io/nextbsd-overlays-plan.html
