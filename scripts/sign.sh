#!/usr/bin/bash
# SPDX-License-Identifier: 0BSD
set -euo pipefail
export LC_ALL=C
export GNUPGHOME=/signing
fingerprint=$(cat /workspace/repo-signing-fingerprint)
cd /out
for package in *.pkg.tar.zst; do
  gpg --batch --yes --local-user "$fingerprint" --detach-sign "$package"
done
repo-add --sign --key "$fingerprint" pipewire-aac.db.tar.zst ./*.pkg.tar.zst

# Convert repo-add's symlinks to actual files at the URLs pacman requests.
for extension in db files; do
  for suffix in '' .sig; do
    cp -L "pipewire-aac.$extension$suffix" "download-$extension$suffix"
    mv -fT "download-$extension$suffix" "pipewire-aac.$extension$suffix"
  done
done
for signature in *.pkg.tar.zst.sig pipewire-aac.db.sig pipewire-aac.files.sig; do
  gpg --verify "$signature" "${signature%.sig}"
done
