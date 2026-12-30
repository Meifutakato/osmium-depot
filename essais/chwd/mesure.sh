#!/usr/bin/env bash
# Mesure des paquets de CachyOS dont chwd a besoin, absents d'Arch. Rien n'est publié.
set -uo pipefail
pacman-key --init >/dev/null 2>&1; pacman-key --populate archlinux >/dev/null 2>&1
printf '[multilib]\nInclude = /etc/pacman.d/mirrorlist\n' >> /etc/pacman.conf
pacman -Syu --noconfirm --needed git jq >/dev/null 2>&1
git clone -q --depth 1 https://github.com/CachyOS/CachyOS-PKGBUILDS /tmp/p; cat $(find /tmp/p -name 'cachyos-trusted' -o -name 'cachyos-revoked')
pacman-key --recv-keys F3B607488DB35A47 --keyserver keyserver.ubuntu.com >/dev/null 2>&1; pacman-key --finger F3B607488DB35A47
pacman-key --lsign-key F3B607488DB35A47 >/dev/null 2>&1
printf '[cachyos]\nSigLevel = Required\nServer = https://mirror.cachyos.org/repo/$arch/$repo\n' >> /etc/pacman.conf; pacman -Sy >/dev/null 2>&1
L="chwd cachyos-drm-awaiter nvidia-580xx-utils nvidia-580xx-settings nvidia-580xx-dkms opencl-nvidia-580xx lib32-nvidia-580xx-utils lib32-opencl-nvidia-580xx"
for p in $L; do echo "== $p"; LC_ALL=C pacman -Si cachyos/$p 2>&1 | grep -E '^(Version|Licenses|Depends|Optional|Conflicts|Provides|Download|Installed|Build Date|error)|^  '; done
echo "== tout ce que CachyOS fournirait pour ces paquets"; pacman -Sp --print-format '%r %n %v %f %s' $L | grep '^cachyos '
echo "== pour nvidia-open"; pacman -Sp --print-format '%r %n %v' nvidia-open-dkms nvidia-utils egl-wayland nvidia-settings opencl-nvidia lib32-opencl-nvidia lib32-nvidia-utils libva-nvidia-driver nvidia-prime switcheroo-control broadcom-wl-dkms linux-firmware-broadcom | grep -E '^cachyos|nvidia|broadcom'
mkdir /tmp/c; pacman -Swdd --noconfirm --cachedir /tmp/c $(for p in $L; do echo cachyos/$p; done) >/dev/null 2>&1; echo "code $?"; ls -l /tmp/c | awk '{print $5,$9}'
for f in /tmp/c/*.zst; do bsdtar -tf $f | grep -iE 'licen' | sed "s|^|$(basename $f | cut -c1-24) |" | head -3; done
bsdtar -tf /tmp/c/chwd-*.zst | grep -v '/$'; bsdtar -xOf /tmp/c/chwd-*.zst .INSTALL 2>/dev/null; bsdtar -tf /tmp/c/cachyos-drm*.zst
