#!/usr/bin/bash
# SPDX-License-Identifier: 0BSD

targets=(generic v2 v3 v4 znver4)

target_settings() {
  case "$1" in
    generic) march=x86-64; package_arch=x86_64 ;;
    v2|v3|v4) march="x86-64-$1"; package_arch="x86_64_$1" ;;
    znver4) march=znver4; package_arch=x86_64_v4 ;;
    *) printf 'Unknown build target: %s\n' "$1" >&2; return 1 ;;
  esac
  repo_name=pipewire-aac
  archive_prefix=novesce-
  if [[ $1 != znver4 ]]; then
    repo_name="pipewire-aac-$1"
    archive_prefix="novesce-$1-"
  fi
}
