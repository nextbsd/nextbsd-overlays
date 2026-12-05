# nextbsd-overlays

Seed-once, admin-owned system configuration for NextBSD images.

These files are laid onto the image root at **build time** by the image
assembler (`nextbsd/build.sh`) and the nextbsd-userland CI image assembly.
They are deliberately **not** owned by any package, so `pkg upgrade` never
touches them — once a system is installed, the administrator owns them
(accounts, SSH config, PAM stacks, mounts, …).

## Layout

- `rootfs/` — copied onto the image root: `cp -R rootfs/. "$RF"/`
  (`private/etc/*` account + service config, `pam.d/*`, pkg's
  `pkg.conf`, `pkg/NextBSD.conf` and `pkg/NextBSD.channel`, and the
  `boot/loader.conf.d/nextbsd.conf` loader fragment)
- `iso/` — reserved for the live-ISO boot layer (currently inline in
  `nextbsd/build.sh`; to be migrated here)

`seed.sh <destroot>` is an only-if-absent variant for a future first-boot
seed onto an already-populated system; the image build uses a plain `cp -R`.

The overlay may hold symlinks; git stores them as links and both `cp -R` and
`seed.sh` copy them as links, never following them (their targets usually
belong to a package). Git cannot store an empty directory, so the overlay has
none.

## Package channel (nextbsd/nextbsd#799)

`/etc/pkg/NextBSD.channel` names the package channel the system follows:
`continuous`, `beta` or `release`. **Each branch of this repository carries
its own channel** (`main` is `continuous`), and the installer copies it with
the rest of `rootfs/`.

`/etc/pkg/NextBSD.conf` points pkg at that channel's release of
nextbsd-pkg (`<channel>-${MACHINE}`). pkg can't read the channel from
another file or the environment, so the url spells it out. The two files
must agree, and `ci/check-channel.sh`, run by this repository's CI on every
branch and pull request, fails if they don't.

No package owns either file, so `pkg upgrade` never changes the channel.
Update.app switches it by rewriting both. pkg reads only `*.conf` files in
`/etc/pkg`, so it ignores `NextBSD.channel`.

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
  `/private/etc/fonts/conf.d` to `/private/usr/share` and dangle. To enable
  or disable a rule, add or remove its link; local rules go in
  `/etc/fonts/local.conf` (read through `51-local.conf`). One file in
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
`pam.d/loginwindow`, which explains its lines). This copy is the one source:
images get it from here, and a system installed from an older image gets the
same text from `NextBSD-desktop-apps`' post-install script, which nextbsd-pkg
builds from this file and which writes it only where `/etc/pam.d/loginwindow`
is missing (nextbsd/nextbsd#676). The package never owns, replaces or removes
it.

## pkg configuration

NextBSD's pkg (nextbsd-contrib `src/pkg`, patches 0002 and 0003) reads its
configuration from Darwin's real `/etc` path rather than `/usr/local/etc`:

- **`/etc/pkg.conf`** sets only `IGNORE_OSVERSION = yes`. It does not set
  `ABI`: pkg reads the ABI from the ELF note of `/usr/bin/uname`, which on
  NextBSD is branded `FreeBSD` with `__FreeBSD_version` 1501000, so pkg gets
  `FreeBSD:15:amd64` or `FreeBSD:15:aarch64` (what nextbsd-pkg stamps on
  its packages) on either architecture, with the running OSVERSION. A
  pinned `ABI` would need an `OSVERSION` too (pkg otherwise warns on every
  run) and would tie the file to one architecture.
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

Config that ships inside a package gets overwritten on upgrade — NextBSD's
`pkg` marks nothing `@config`, so there is no `.pkgnew` and local edits are
lost. Pulling the user-editable `/etc` out of the package and seeding it from
here means an upgrade can never clobber a user's configuration.

Plan / rationale: https://pkgdemon.github.io/nextbsd-overlays-plan.html
