#!/usr/bin/bash
# SPDX-License-Identifier: 0BSD
set -euo pipefail
export LC_ALL=C

# Run inside the generic CachyOS Docker image. Explicit flags decouple
# the package's target architecture from the hosted runner's CPU.
source /workspace/scripts/targets.sh
target_settings "${1:?build target required}"
pacman-key --init
pacman-key --populate archlinux cachyos
pacman -Sy --noconfirm --needed archlinux-keyring cachyos-keyring
pacman-key --populate archlinux cachyos
pacman -Su --noconfirm --needed base-devel git
version=$(pacman -Si extra/pipewire-audio | awk '$1 == "Version" { print $3; exit }')
[[ $version =~ ^[0-9]+:[0-9]+\.[0-9]+\.[0-9]+-[0-9]+(\.[0-9]+)?$ ]]
printf '%s\n' "$version" > /out/version.txt

mkdir -p /build/pipewire /build/config /build/pkg
if ! id notroot >/dev/null 2>&1; then useradd -m notroot; fi
install -Dm440 /dev/stdin /etc/sudoers.d/pipewire-aac <<'SUDOERS'
notroot ALL=(root) NOPASSWD: /usr/bin/pacman
SUDOERS

tag=${version/:/-}
git init -q /tmp/pipewire-packaging
git -C /tmp/pipewire-packaging fetch --quiet --depth=1 --no-tags \
  https://gitlab.archlinux.org/archlinux/packaging/packages/pipewire.git \
  "refs/tags/$tag:refs/tags/$tag"
GNUPGHOME=/etc/pacman.d/gnupg git -C /tmp/pipewire-packaging \
  -c gpg.minTrustLevel=fully verify-tag "$tag"
git -C /tmp/pipewire-packaging archive "$tag" | bsdtar -xf - -C /build/pipewire
cp /workspace/airpods-max-2-aac/* /build/config/
chown -R notroot:notroot /build

as_builder() {
  runuser -u notroot -- env PKGDEST=/build/pkg PACKAGER="novesce PipeWire AAC repository <pipewire-aac@users.noreply.github.com>" "$@"
}

if [[ $march == znver4 ]]; then
  # Every repository uses the same architecture-independent configuration.
  cd /build/config
  as_builder makepkg --noconfirm --nocolor
  install -m644 /build/pkg/airpods-max-2-aac-*-any.pkg.tar.zst /out/
fi

cd /build/pipewire
as_builder makepkg --nodeps --nobuild --noconfirm --nocolor
source_file=src/pipewire/spa/plugins/bluez5/a2dp-codec-aac.c
test -f "$source_file"
contains_fix() {
  local source=$1
  grep -Eq 'int[[:space:]]+sink_bitrate[[:space:]]*;' "$source" &&
    sed -n '/^static void \*codec_init(/,/^}/p' "$source" |
      grep -E 'this->sink_bitrate[[:space:]]*=[[:space:]]*this->cur_bitrate[[:space:]]*;' >/dev/null &&
    sed -n '/^static int codec_change_bitrate(/,/^}/p' "$source" |
      grep -E 'new_bitrate[[:space:]]*=[[:space:]]*SPA_MIN\(new_bitrate,[[:space:]]*this->sink_bitrate\)' >/dev/null
}
if contains_fix "$source_file"; then
  printf '%s\n' "$version" > /out/upstream.txt
  exit 0
fi

install -m644 /workspace/aac-negotiated-ceiling.patch .
as_builder git -C src/pipewire apply --check /build/pipewire/aac-negotiated-ceiling.patch
# Extend the signed recipe, keeping the package and exact dependency versions
# identical to the distribution splits.
cat >> PKGBUILD <<'RECIPE'

source+=(aac-negotiated-ceiling.patch)
b2sums+=('1cb556b34168db466c2ae36d8514414e306153ede0501fe710d5142ce736dbf9b2b21225e791d822079c635894e3e9b1302a2c1dc9976a4f5376a21b0841058b')
if declare -F prepare >/dev/null; then
  eval "$(declare -f prepare | sed '1s/^prepare /_prepare_arch_wire /')"
else
  _prepare_arch_wire() { :; }
fi
prepare() {
  (_prepare_arch_wire)
  git -C "$srcdir/pipewire" apply "$srcdir/aac-negotiated-ceiling.patch"
}
eval "$(declare -f package_pipewire-audio | sed '1s/^package_pipewire-audio /_package_arch_audio /')"
package_pipewire-audio() {
  _package_arch_audio
  depends+=(airpods-max-2-aac)
}
RECIPE

cp /etc/makepkg.conf /build/makepkg-target.conf
{
  printf 'TARGET_MARCH=%q\nPACKAGECARCH=%q\n' "$march" "$package_arch"
  cat <<'FLAGS'

# CachyOS-style optimization with the Arch recipe's dependency handling.
CARCH="x86_64"
CFLAGS="-march=$TARGET_MARCH -O3 -pipe -fno-plt -fexceptions \
        -Wp,-D_FORTIFY_SOURCE=3 -Wformat -Werror=format-security \
        -fstack-clash-protection -fcf-protection"
if [[ $TARGET_MARCH == znver4 ]]; then CFLAGS+=" -mpclmul"; fi
CXXFLAGS="$CFLAGS -Wp,-D_GLIBCXX_ASSERTIONS"
LDFLAGS="-Wl,-O1 -Wl,--sort-common -Wl,--as-needed -Wl,-z,relro -Wl,-z,now \
         -Wl,-z,pack-relative-relocs"
LTOFLAGS="-flto=auto"
OPTIONS=(strip docs !libtool !staticlibs emptydirs zipman purge !debug lto autodeps)
FLAGS
} >> /build/makepkg-target.conf
as_builder makepkg --config /build/makepkg-target.conf --cleanbuild --syncdeps \
  --nocheck --noconfirm --nocolor
contains_fix "$source_file"
grep -Fq -- "-march=$march " src/build/compile_commands.json
printf 'Verified compiler target: %s\n' "$march"

shopt -s nullglob
packages=(/build/pkg/pipewire-audio-*.pkg.tar.zst)
(( ${#packages[@]} == 1 ))
metadata=$(bsdtar -xOf "${packages[0]}" .PKGINFO)
grep -Fxq "pkgver = $version" <<< "$metadata"
grep -Fxq "arch = $package_arch" <<< "$metadata"
grep -Fxq "depend = pipewire=$version" <<< "$metadata"
grep -Fxq "depend = libpipewire=$version" <<< "$metadata"
# Distinguish this archive from the stock package in the pacman cache. GitHub
# Release filenames cannot reliably preserve the epoch colon.
filename=${packages[0]##*/}
install -m644 "${packages[0]}" "/out/$archive_prefix${filename//:/_}"
