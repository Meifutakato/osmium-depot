#!/usr/bin/env bash
# Les deux pilotes NVIDIA se fabriquent-ils pour le noyau d'Arch de ce lot ? Aucune carte n'est nécessaire.
#   pilotes.sh           canal « essai » (workflow « Paquets »)
#   pilotes.sh DOSSIER   dépôt déjà signé dans ce dossier (essai de la branche)
set -uo pipefail
R=0; ok() { if eval "$2"; then echo "✓ $1"; else echo "✗ $1"; R=1; fi; }
ICI="$(cd "$(dirname "$0")/.." && pwd)"
SERVEUR=https://github.com/Meifutakato/osmium-depot/releases/download/essai; [[ -z "${1:-}" ]] || SERVEUR="file://$1"
pacman-key --init >/dev/null 2>&1; pacman-key --populate archlinux >/dev/null 2>&1; sed -i '/^NoExtract/d' /etc/pacman.conf
if [[ "${ARCH_DATE:-}" =~ ^20[0-9]{2}/[01][0-9]/[0-3][0-9]$ ]]; then
  { sed -n 's/^Server *= */CacheServer = /p' /etc/pacman.d/mirrorlist | grep -viE 'fastly|cloudflare|cdn' | head -4; echo "Server = https://archive.archlinux.org/repos/$ARCH_DATE/\$repo/os/\$arch"; } > /tmp/miroirs
  cat /tmp/miroirs > /etc/pacman.d/mirrorlist; rm -f /var/lib/pacman/sync/*; echo "Arch du $ARCH_DATE"
fi
curl -fsSL -o /tmp/cle "$SERVEUR/osmiumos.asc" && pacman-key --add /tmp/cle >/dev/null 2>&1
E=$(gpg --show-keys --with-colons /tmp/cle 2>/dev/null | awk -F: '/^fpr/{print $10; exit}'); pacman-key --lsign-key "$E" >/dev/null 2>&1
printf '[multilib]\nInclude = /etc/pacman.d/mirrorlist\n[osmiumos]\nSigLevel = Required\nServer = %s\n' "$SERVEUR" >> /etc/pacman.conf
pacman -Syu --noconfirm --needed base-devel dkms linux linux-headers >/tmp/a 2>&1 || { tail -5 /tmp/a; exit 1; }
mapfile -t TIERS < <(grep -vE '^[[:space:]]*(#|$)' "$ICI/outils/pilotes.txt")
N=$(ls /usr/lib/modules | sort -V | tail -1); echo "noyau : $N"
poser() { pacman -S --noconfirm --needed "$@" >/tmp/p 2>&1 || { grep -E '^(error|::)' /tmp/p | tail -8; return 1; }; }
ok "chwd et le pilote 580, avec toutes leurs dépendances" 'poser "${TIERS[@]}"'
ok "signés par OsmiumOS" '[[ $(pacman -Qi "${TIERS[@]}" | LC_ALL=C grep -c "^Validated By.*Signature") -eq ${#TIERS[@]} ]]'
ok "licence de NVIDIA jointe" '[[ -s /usr/share/licenses/nvidia-580xx-dkms/LICENSE && -s /usr/share/licenses/nvidia-utils/LICENSE ]]'
module() { modinfo -k "$N" nvidia >/dev/null 2>&1 || { dkms status; find /var/lib/dkms -name make.log | xargs -r grep -hE 'error:|Error ' | cut -c1-200 | head -8; return 1; }; echo "   nvidia $(modinfo -k "$N" -F version nvidia), $(modinfo -k "$N" -F license nvidia)"; }
ok "pilote 580 fabriqué pour ce noyau" module
pacman -Rdd --noconfirm $(pacman -Qq | grep 580xx) >/dev/null 2>&1
ok "pilote actuel d'Arch" 'poser nvidia-open-dkms nvidia-utils nvidia-settings opencl-nvidia lib32-nvidia-utils lib32-opencl-nvidia libva-nvidia-driver'
ok "pilote actuel fabriqué pour ce noyau" module
ok "pilote Wi-Fi Broadcom" 'poser broadcom-wl-dkms && modinfo -k "$N" wl >/dev/null 2>&1'
[[ $R == 0 ]] && echo "TOUT EST BON"; exit $R
