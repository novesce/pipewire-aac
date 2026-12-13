#!/usr/bin/bash
# SPDX-License-Identifier: 0BSD
set -euo pipefail
export LC_ALL=C
export GNUPGHOME=/signing
source /workspace/scripts/targets.sh
fingerprint=$(cat /workspace/repo-signing-fingerprint)
expected=${1:?expected PipeWire version required}
shopt -s nullglob
mkdir -p /out/release
cd /out/release

configs=(/out/znver4/airpods-max-2-aac-*-any.pkg.tar.zst)
(( ${#configs[@]} == 1 ))
config=${configs[0]##*/}
install -m644 "${configs[0]}" "$config"
gpg --batch --local-user "$fingerprint" --detach-sign "$config"
if [[ -f /out/znver4/upstream.txt ]]; then
  install -m644 /out/znver4/upstream.txt upstream.txt
fi

for target in "${targets[@]}"; do
  target_settings "$target"
  [[ $(cat "/out/$target/version.txt") == "$expected" ]]
  packages=(/out/"$target"/"${archive_prefix}"pipewire-audio-*.pkg.tar.zst)
  if [[ -f upstream.txt ]]; then
    cmp upstream.txt "/out/$target/upstream.txt"
    (( ${#packages[@]} == 0 ))
    files=("$config")
  else
    [[ ! -e "/out/$target/upstream.txt" ]]
    (( ${#packages[@]} == 1 ))
    audio=${packages[0]##*/}
    install -m644 "${packages[0]}" "$audio"
    gpg --batch --local-user "$fingerprint" --detach-sign "$audio"
    files=("$config" "$audio")
  fi
  repo-add --sign --key "$fingerprint" "$repo_name.db.tar.zst" "${files[@]}"

  # GitHub release assets must be actual files at the URLs pacman requests.
  for extension in db files; do
    for suffix in '' .sig; do
      filename="$repo_name.$extension$suffix"
      cp -L "$filename" "$filename.download"
      mv -fT "$filename.download" "$filename"
    done
  done
done
for signature in *.pkg.tar.zst.sig *.db.sig *.files.sig; do
  gpg --verify "$signature" "${signature%.sig}"
done
