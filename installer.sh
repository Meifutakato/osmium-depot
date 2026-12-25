#!/usr/bin/env bash
# ============================================================
#  OsmiumOS sur un Arch Linux déjà installé
#   1. ajoute le dépôt signé d'OsmiumOS (signature obligatoire)
#   2. met le système à jour et installe le paquet « osmiumos »
#   3. met en place le bureau pour ton compte et le pare-feu, sauf si tu en as déjà un (osmiumos activer : tout peut être défait)
#  Usage (root) : bash installer.sh [COMPTE] [essai]
#    essai : les nouveautés en avance (moins sûr). Sans rien : canal stable. Se change ensuite dans
#    Paramètres › Mises à jour, ou : osmium-maj canal stable
# ============================================================
set -euo pipefail
EMPREINTE=AE312E54108CB19ED50129D927D864FC5AEE4A01
DEPOT=https://github.com/Meifutakato/osmium-depot/releases/download
SERVEUR=$DEPOT/paquets   # stable
if [[ "${!#}" == essai && $# -gt 0 ]]; then SERVEUR=$DEPOT/essai; set -- "${@:1:$#-1}"; fi
dire() { echo -e "\e[1;35m[OsmiumOS]\e[0m $*"; }
stop() { echo "✗ $*" >&2; exit 1; }
[[ $EUID -eq 0 ]] || stop "À lancer en root : sudo bash $0"
[[ "$(uname -m)" == x86_64 ]] || stop "OsmiumOS demande un processeur Intel ou AMD 64 bits."
command -v pacman >/dev/null && command -v pacman-key >/dev/null || stop "Ce script est pour Arch Linux."
[[ ! -e /var/lib/pacman/db.lck ]] || stop "Une autre installation est en cours (pacman). Réessaie après."
COMPTE="${1:-${SUDO_USER:-$(awk -F: '$3>=1000 && $3<60000 {print $1; exit}' /etc/passwd)}}"
[[ -n "$COMPTE" && "$COMPTE" != root ]] && id "$COMPTE" >/dev/null 2>&1 || stop "Crée d'abord ton compte : useradd -m -G wheel NOM && passwd NOM, puis : bash $0 NOM"

dire "1/3 Dépôt signé d'OsmiumOS"
CLE=$(mktemp); trap 'rm -f "$CLE"' EXIT
curl -fsSL -o "$CLE" "$SERVEUR/osmiumos.asc" || stop "Clé introuvable : vérifie la connexion à Internet."
lue=$(gpg --show-keys --with-colons "$CLE" 2>/dev/null | awk -F: '/^fpr/{print $10; exit}')
[[ "$lue" == "$EMPREINTE" ]] || stop "La clé téléchargée n'est pas la bonne : j'arrête, rien n'est changé."
[[ -s /etc/pacman.d/gnupg/pubring.gpg || -s /etc/pacman.d/gnupg/pubring.kbx ]] || { pacman-key --init; pacman-key --populate archlinux; } >/dev/null 2>&1
pacman-key --add "$CLE" >/dev/null 2>&1; pacman-key --lsign-key "$EMPREINTE" >/dev/null 2>&1 || stop "Clé refusée par pacman."
if ! grep -q '^\[osmiumos\]' /etc/pacman.conf; then
  printf '\n# OsmiumOS — paquets signés (phase7zb_paquets.sh)\n[osmiumos]\nSigLevel = Required\nServer = %s\n# OsmiumOS — fin des paquets signés\n' "$SERVEUR" >> /etc/pacman.conf
fi

dire "2/3 Système à jour et OsmiumOS (environ 700 Mo à télécharger)"
pacman -Syu --needed --noconfirm osmiumos || stop "L'installation n'a pas abouti (voir ci-dessus). Ton bureau n'a pas été changé ; tu peux relancer ce script."

dire "3/3 Bureau et pare-feu de $COMPTE"
osmiumos activer "$COMPTE"
