# Releasing ShredOS-Lite on GitHub

This document explains how to organize the repository, prepare release assets, and upload everything to GitHub cleanly.

## Recommended GitHub structure

## Repository contents

The repository should contain **source and documentation only**.

Recommended files and folders on the `main` branch:

```text
README.md
BUILDING.md
RELEASING.md
.gitignore
shredos-lite-external/
```

`README_LEGACY.md` (instructions for v1.0.2 and older) lives on the `archive` branch. `README.md` links to it there.

Do **not** commit generated files such as:

- `output/`
- `dl/`
- `.config`
- `*.img`
- build logs
- downloaded source tarballs

## GitHub Releases contents

Use GitHub Releases for packaged artifacts. The current source builds **seven images**, so a full release contains:

| Asset | Built by |
|---|---|
| `ShredOS-Lite-<version>-x86_64-efi.img` | `pc_x86_64_efi_defconfig` |
| `ShredOS-Lite-<version>-x86_64-bios.img` | `pc_x86_64_bios_defconfig` |
| `ShredOS-Lite-<version>-aarch64-efi.img` | `pc_aarch64_efi_defconfig` |
| `ShredOS-Lite-<version>-rpi4-64.img` | `raspberrypi4_64_nwipe_defconfig` |
| `ShredOS-Lite-<version>-ppc64le.iso` | `ppc64le_nwipe_defconfig` (hybrid ISO: virtual optical or USB stick; untested on real hardware) |
| `ShredOS-Lite-<version>-powermac-g3g4.iso` | `powermac_g3g4_nwipe_defconfig` (Apple G3/G4, New World Macs: CD or USB stick; untested on real hardware) |
| `ShredOS-Lite-<version>-powermac-g5.iso` | `powermac_g5_nwipe_defconfig` (Apple G5: CD or USB stick; untested on real hardware) |
| `SHA256SUMS` | one checksum line per image and ISO above |
| `ShredOS-Lite-<version>.tar.gz` | source archive (Buildroot tree plus `shredos-lite-external/`) |

You can leave out any target you have not built or tested. Just say so in the release notes.

## Why this is better

Older project organization used release assets as the main place where the source lived. That makes it harder for users to discover the maintained source and harder for you to evolve the project.

The modern structure should be:

- **repository** = maintained source + docs
- **release page** = packaged source snapshot + built image artifacts

## Suggested repository cleanup plan

1. Put the modern source layout in the main branch.
2. Keep old releases available, but point users to `README_LEGACY.md`.
3. Make `1.0.3` the first clean modern release.
4. Put a clear note in `README.md` recommending `1.0.3+`.

## Before you package a new release

Assuming your working tree is:

```text
~/src/
  buildroot-2026.08.2/
  shredos-lite-external/
```

and you have already built every target you want to release (see [BUILDING.md](BUILDING.md), section 4).

Set the release version once. Every command below uses it:

```bash
export VER=v1.0.x          # replace with the version you are releasing
```

### 1. Save the built images somewhere safe

Each target writes its final image to `output/<target>/images/release/`. Copy the images out under release names and make one combined checksum file:

```bash
mkdir -p ~/src/release-artifacts
cd ~/src/buildroot-2026.08.2
for t in x86_64-efi x86_64-bios aarch64-efi rpi4-64; do
  img=$(ls output/$t/images/release/*.img 2>/dev/null) || { echo "skipping $t (not built)"; continue; }
  cp "$img" ~/src/release-artifacts/ShredOS-Lite-$VER-$t.img
done
# IBM Power (ppc64le) and Apple PowerMac produce an .iso instead of an .img
for t in ppc64le powermac-g3g4 powermac-g5; do
  iso=$(ls output/$t/images/release/*.iso 2>/dev/null) || { echo "skipping $t (not built)"; continue; }
  cp "$iso" ~/src/release-artifacts/ShredOS-Lite-$VER-$t.iso
done
cd ~/src/release-artifacts
# SHA256SUMS format: <filename> <SHA256SUM> (file name first, one space)
sha256sum ShredOS-Lite-$VER-*.img ShredOS-Lite-$VER-*.iso 2>/dev/null | awk '{print $2, $1}' > SHA256SUMS
cat SHA256SUMS
```

### 2. Clean the Buildroot tree

Do this only after step 1. It deletes every built image.

```bash
cd ~/src/buildroot-2026.08.2
rm -rf output dl .config
```

### 3. Create a release staging directory

```bash
cd ~/src
rm -rf ShredOS-Lite-$VER
mkdir -p ShredOS-Lite-$VER
cp -a buildroot-2026.08.2 ShredOS-Lite-$VER/
cp -a shredos-lite-external ShredOS-Lite-$VER/
```

### 4. Add documentation to the release staging directory

Copy the docs in from your local repo root:

```bash
cd <repo-root>
cp README.md BUILDING.md RELEASING.md ~/src/ShredOS-Lite-$VER/
```

### 5. Create the source archive

```bash
cd ~/src
tar -czf ShredOS-Lite-$VER.tar.gz ShredOS-Lite-$VER
ls -lh ShredOS-Lite-$VER.tar.gz ~/src/release-artifacts/
```

## What to upload where

## A. Push source and docs to the repository

From your local repo root:

```bash
git status
git add README.md BUILDING.md RELEASING.md shredos-lite-external
git commit -m "Prepare ShredOS-Lite $VER"
git push origin main
```

If your repo branch is not `main`, replace it with the correct branch name.

## B. Create the GitHub release

### Using the GitHub web UI

1. Open your repository on GitHub.
2. Click **Releases**.
3. Click **Draft a new release**.
4. Set the tag to your version, for example `v1.0.x`.
5. Set the release title, for example `ShredOS-Lite v1.0.x`.
6. Upload these assets:
   - `ShredOS-Lite-<version>.tar.gz`
   - every `ShredOS-Lite-<version>-<target>.img` you built
   - every `ShredOS-Lite-<version>-<target>.iso` you built (ppc64le, powermac-g3g4, powermac-g5)
   - `SHA256SUMS`
7. Publish the release.

### Using GitHub CLI

If `gh` is installed and authenticated:

```bash
gh release create $VER \
  ~/src/ShredOS-Lite-$VER.tar.gz \
  ~/src/release-artifacts/ShredOS-Lite-$VER-*.img \
  ~/src/release-artifacts/ShredOS-Lite-$VER-*.iso \
  ~/src/release-artifacts/SHA256SUMS \
  --title "ShredOS-Lite $VER" \
  --notes "Buildroot 2026.08.2, nwipe v0.43. No networking; SATA/NVMe/USB storage and FAT32/exFAT built into the kernel. Images: x86_64 UEFI, x86_64 BIOS, AArch64 UEFI, Raspberry Pi 4."
```

Edit the `--notes` text to list only the targets you are actually releasing, and to say which ones were tested on real hardware. If you built none of the ISOs (ppc64le, PowerMac), drop the `*.iso` line, because `gh` fails on a file that does not exist.

## Suggested `.gitignore`

Create a `.gitignore` in the repository root with at least:

```gitignore
output/
dl/
.config
*.img
*.tar.gz
*.zip
*.log
build.log
```

## Suggested main README wording

Include a note like this in `README.md`:

```md
## Use version 1.0.3 or newer

For the best experience, use **1.0.3 or newer** by downloading the latest source from the repository or the latest packaged release from GitHub Releases.

If you need instructions for **1.0.2 or older**, see [README_LEGACY.md](../../blob/archive/README_LEGACY.md).
```

## Final pre-release checklist

Before publishing:

```bash
cd <repo-root>
git status
```

Confirm that:

- only source and docs are staged for commit
- no `output/`, `dl/`, or `.config` files are present
- the images are stored separately as release assets, together with `SHA256SUMS`
- the checksums verify in `~/src/release-artifacts/`. Because `SHA256SUMS` lists the file name first, swap the columns before checking: `awk '{print $2"  "$1}' SHA256SUMS | sha256sum -c`
- your release archive contains both `buildroot-2026.08.2/` and `shredos-lite-external/`

## Recommended release naming

- tag: `v1.0.x` (your version)
- image assets: `ShredOS-Lite-v1.0.x-<target>.img`, where `<target>` is `x86_64-efi`, `x86_64-bios`, `aarch64-efi` or `rpi4-64`, plus `ShredOS-Lite-v1.0.x-<target>.iso`, where `<target>` is `ppc64le` (IBM Power), `powermac-g3g4` or `powermac-g5` (Apple)
- checksum asset: `SHA256SUMS`
- source asset: `ShredOS-Lite-v1.0.x.tar.gz`
