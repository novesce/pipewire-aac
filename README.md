# PipeWire AAC for CachyOS

A signed pacman repository for AMD Zen 4–compatible CachyOS systems. It contains PipeWire's AAC bitrate-ceiling backport and a WirePlumber rule that turns on AAC constant bitrate for AirPods Max 2. The rule uses Apple's Bluetooth model ID and also works if the headphones have been renamed.

The `pipewire-audio` split is compiled in the official CachyOS Docker build image with `-march=znver4`, `-O3` and LTO. The package is marked `x86_64_v4`. The separate `airpods-max-2-aac` package contains the rule and is installed as a dependency. The other PipeWire splits come from your existing distribution repositories. [CachyOS Docker builder](https://github.com/CachyOS/docker-makepkg) · [Upstream AAC patch](https://github.com/PipeWire/pipewire/commit/9b7c9ef01a8adefa8bbc3929303492adb80390fb)

## Install

Install on a CachyOS system with a Zen 4–compatible CPU and `x86_64_v4` listed by `pacman-conf Architecture`. WirePlumber applies the included rule.

Download the key and compare its fingerprint with the value shown below. Import and locally sign it to trust packages and repository indexes from this publisher.

```bash
curl -fLO https://raw.githubusercontent.com/novesce/pipewire-aac/main/repo-signing-key.asc
gpg --show-keys --with-fingerprint repo-signing-key.asc
sudo pacman-key --add repo-signing-key.asc
sudo pacman-key --lsign-key 9D8975F0815B1C8C829F8D61BCB3AEABA5670FE0
```

Add this block to `/etc/pacman.conf` above the CachyOS and Arch repositories.

```ini
[pipewire-aac]
SigLevel = Required DatabaseRequired
Server = https://github.com/novesce/pipewire-aac/releases/latest/download
```

Install the AAC split explicitly once. Its version matches the distribution package, so a normal update can consider an already-installed stock package current.

```bash
sudo pacman -Syu pipewire-aac/pipewire-audio
systemctl --user restart pipewire.service pipewire-pulse.service wireplumber.service
```

Reconnect the headphones after restarting audio. If the current GitHub release says the AAC fix has shipped in Arch, use `sudo pacman -Syu airpods-max-2-aac` instead. The configuration package works with upstream PipeWire.

### Migrating from the local build wrapper

On a machine with the earlier local AAC build setup, the local guard rejects hosted packages. After adding the signed repository, move the two local entry points aside before the first hosted install. These commands apply to machines where those files were installed by that setup.

```bash
sudo mv /usr/local/bin/pacman /usr/local/bin/pacman.local-aac-disabled
sudo mv /etc/pacman.d/hooks/00-pipewire-aac-guard.hook /etc/pacman.d/hooks/00-pipewire-aac-guard.hook.disabled
sudo /usr/bin/pacman -Syu pipewire-aac/pipewire-audio
```

## Updates

Use your usual `sudo pacman -Syu`. GitHub Actions checks for new Arch releases, verifies the Arch packaging tag and checks source checksums before building. When a release already includes the upstream fix, the index drops the custom audio split, keeps the WirePlumber rule, and ends scheduled rebuilds. When a new release needs the backport and the patch fails to apply, the job fails and the previous signed repository remains published. PipeWire's exact split dependencies can hold up a system update until a matching build is available.

The workflow publishes only the audio split out of the PipeWire build. The release assets provide the pacman database, file index and detached OpenPGP signatures. The Docker build steps are in [scripts/build.sh](scripts/build.sh).
