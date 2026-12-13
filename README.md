# PipeWire AAC for CachyOS

Signed pacman repositories for Arch and CachyOS x86-64 systems. It contains PipeWire's AAC bitrate-ceiling backport and a WirePlumber rule that turns on AAC constant bitrate for AirPods Max 2. The rule uses Apple's Bluetooth model ID and also works if the headphones have been renamed.

Each `pipewire-audio` build uses the official CachyOS Docker image, `-O3`, LTO, and the compiler target in the table below. The separate `airpods-max-2-aac` package contains the rule and is installed as a dependency. The other PipeWire splits come from your existing distribution repositories. [CachyOS Docker builder](https://github.com/CachyOS/docker-makepkg) · [Upstream AAC patch](https://github.com/PipeWire/pipewire/commit/9b7c9ef01a8adefa8bbc3929303492adb80390fb)

## Install

Choose a repository whose CPU target your machine supports and whose package architecture is listed by `pacman-conf Architecture`. WirePlumber applies the included rule.

| Repository | Compiler target | Package architecture |
| --- | --- | --- |
| `pipewire-aac-generic` | `x86-64` | `x86_64` |
| `pipewire-aac-v2` | `x86-64-v2` | `x86_64_v2` |
| `pipewire-aac-v3` | `x86-64-v3` | `x86_64_v3` |
| `pipewire-aac-v4` | `x86-64-v4` | `x86_64_v4` |
| `pipewire-aac` | `znver4` (AMD Zen 4 compatible) | `x86_64_v4` |

Check the supported CPU levels with `/usr/lib/ld-linux-x86-64.so.2 --help | grep 'supported'`. The generic build works with standard Arch's default `x86_64` setting.

Download the key and compare its fingerprint with the value shown below. Import and locally sign it to trust packages and repository indexes from this publisher.

```bash
curl -fLO https://raw.githubusercontent.com/novesce/pipewire-aac/main/repo-signing-key.asc
gpg --show-keys --with-fingerprint repo-signing-key.asc
sudo pacman-key --add repo-signing-key.asc
sudo pacman-key --lsign-key 9D8975F0815B1C8C829F8D61BCB3AEABA5670FE0
```

Add one repository block to `/etc/pacman.conf` above the CachyOS and Arch repositories. This example selects the Zen 4 build. To use another build, substitute its repository name in the header and the install command.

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

Use your usual `sudo pacman -Syu`. GitHub Actions checks for new Arch releases daily, verifies the Arch packaging tag and checks source checksums before building all five variants. The signed indexes are published together after every build succeeds. When Arch's signed packaging recipe includes the upstream fix, the workflow publishes a final signed index for every CPU target with just the WirePlumber rule. Your next `sudo pacman -Syu` gets `pipewire-audio` from your usual distribution repositories. The final release then disables the GitHub Actions workflow, and the hosted indexes stay available. When a new release needs the backport and the patch fails to apply, the job fails and the previous signed repository remains published. PipeWire's exact split dependencies can hold up a system update until a matching build is available.

The workflow publishes only the audio split out of the PipeWire build. The release assets provide the pacman database, file index and detached OpenPGP signatures. The Docker build steps are in [scripts/build.sh](scripts/build.sh).
