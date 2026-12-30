#!/usr/bin/env bash
# ============================================================
#  osmium-depot — recopie chwd et les pilotes de CachyOS (outils/pilotes.txt), déjà fabriqués par eux
#  Usage (root, dans un Arch Linux) : bash outils/recopier.sh SORTIE
#  DEJA=fichier : noms des paquets déjà publiés (un par ligne) ; ceux-là ne sont pas repris
#
#   · signature de CachyOS obligatoire, avec leur clé rangée ici (outils/cachyos.gpg) et son empreinte écrite plus bas ;
#   · tout ou rien : les pièces d'un pilote vont ensemble, un groupe incomplet n'est jamais recopié ;
#   · fichiers jamais modifiés (condition de la licence de NVIDIA, qui reste dans chaque paquet) ;
#   · CachyOS injoignable ou signature refusée : rien n'est pris, le dépôt garde ce qu'il a, et la nuit continue.
#  Ensuite, même chemin que le reste : signature d'OsmiumOS, essai de nuit, 3 jours, puis « stable ».
# ============================================================
set -euo pipefail
[[ $EUID -eq 0 && $# -eq 1 ]] || { echo "Usage (root) : $0 SORTIE"; exit 1; }
ICI="$(cd "$(dirname "$0")" && pwd)"; mkdir -p "$1"; SORTIE="$(cd "$1" && pwd)"
EMPREINTE=882DCFE48E2051D48E2562ABF3B607488DB35A47
SERVEUR="${SERVEUR_CACHYOS:-https://mirror.cachyos.org/repo/x86_64/cachyos}"
T=$(mktemp -d); trap 'gpgconf --homedir "$T/cles" --kill all 2>/dev/null || true; rm -rf "$T"' EXIT
chmod 755 "$T"
laisser() { echo "::warning title=Pilotes::$1 : rien n'est recopié, le dépôt garde les versions actuelles"; exit 0; }

mapfile -t PAQUETS < <(grep -vE '^[[:space:]]*(#|$)' "$ICI/pilotes.txt")
# Un trousseau à part, qui ne connaît que cette clé
[[ "$(gpg --show-keys --with-colons "$ICI/cachyos.gpg" 2>/dev/null | awk -F: '/^fpr/{print $10}' | head -1)" == "$EMPREINTE" ]] || { echo "✗ outils/cachyos.gpg n'est pas la clé attendue"; exit 1; }
mkdir -m700 "$T/cles"; mkdir -p "$T/base" "$T/cache"
{ pacman-key --gpgdir "$T/cles" --init; pacman-key --gpgdir "$T/cles" --add "$ICI/cachyos.gpg"; pacman-key --gpgdir "$T/cles" --lsign-key "$EMPREINTE"; } >/dev/null 2>&1
printf '[options]\nArchitecture = x86_64\nSigLevel = Required DatabaseOptional\n[cachyos]\nServer = %s\n' "$SERVEUR" > "$T/pacman.conf"
P=(pacman --config "$T/pacman.conf" --dbpath "$T/base" --gpgdir "$T/cles" --cachedir "$T/cache" --logfile /dev/null --noconfirm --noprogressbar)

"${P[@]}" -Sy >/dev/null 2>&1 || laisser "CachyOS est injoignable"
# -dd : leurs dépendances viennent d'Arch, on ne prend que la liste
"${P[@]}" -Spdd --print-format '%n %v %f' "${PAQUETS[@]}" > "$T/liste" 2>"$T/err" || laisser "Un paquet de la liste n'existe plus chez CachyOS ($(tail -1 "$T/err" | cut -c1-120))"
[[ $(wc -l < "$T/liste") -eq ${#PAQUETS[@]} ]] || laisser "Liste incomplète chez CachyOS"
# Le pilote et ses bibliothèques doivent être de la même version
[[ $(awk '$1 ~ /nvidia-580xx-(utils|dkms)$/ || $1 ~ /opencl-nvidia-580xx$/ {sub(/-[^-]*$/,"",$2); print $2}' "$T/liste" | sort -u | wc -l) -eq 1 ]] || laisser "Pilote NVIDIA en cours de publication chez CachyOS"

neufs=()
while read -r nom version fichier; do
  # GitHub change les « : » des noms de fichiers
  [[ "$fichier" =~ ^[A-Za-z0-9@._+-]+-(x86_64|any)\.pkg\.tar\.zst$ ]] || laisser "Nom de fichier inattendu pour $nom"
  if [[ -n "${DEJA:-}" ]] && grep -qxF "$fichier" "$DEJA"; then echo "= $nom $version (déjà publié)"; else neufs+=("$nom"); fi
done < "$T/liste"
[[ ${#neufs[@]} -gt 0 ]] || exit 0
"${P[@]}" -Swdd "${neufs[@]}" >"$T/err" 2>&1 || laisser "Téléchargement ou signature refusés ($(grep -i '^error' "$T/err" | tail -1 | cut -c1-120))"
for nom in "${neufs[@]}"; do
  f=$(awk -v n="$nom" '$1==n {print $3}' "$T/liste"); [[ -s "$T/cache/$f" ]] || laisser "$nom manque"
done
for nom in "${neufs[@]}"; do
  read -r _ version f < <(awk -v n="$nom" '$1==n' "$T/liste"); mv "$T/cache/$f" "$SORTIE/"; echo "+ $nom $version (CachyOS, tel quel)"
done
