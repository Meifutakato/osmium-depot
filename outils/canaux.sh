#!/usr/bin/env bash
# ============================================================
#  osmium-depot — de « essai » à « stable »
#   Tout ce qui est fabriqué arrive dans « essai » (release « essai »). Le lot complet est essayé dans un vrai Arch
#   démarré ; s'il passe, et qu'aucun problème n'est signalé pendant JOURS jours, il devient « stable » (release « paquets »).
#
#   Le carnet (suivi.txt, publié dans « essai ») a une ligne par lot :  DATE ⇥ ok|echec ⇥ fichier fichier … ⇥ date d'Arch (AAAA/MM/JJ)
#   et, si la promotion automatique est arrêtée à la main, la ligne « PAUSE ».
#
#  Usage :
#    canaux.sh lot DEPOT                               les paquets annoncés par la liste d'un dépôt
#    canaux.sh noter SUIVI ok|echec DEPOT [DATE] [ARCH]  ajoute le lot actuel au carnet, avec la date d'Arch de l'essai
#    canaux.sh choisir SUIVI auto|maintenant [DATE]    le lot à promouvoir (rien : aucun)
#    canaux.sh arch SUIVI auto|maintenant [DATE]       la date d'Arch de ce même lot (rien : inconnue)
#    canaux.sh pause|reprendre SUIVI
#    canaux.sh ranger SUIVI [FICHIER…]                 oublie les lots plus vieux que celui qui vient d'être promu
#    canaux.sh garder SUIVI                            paquets encore attendus : le ménage n'y touche pas
# ============================================================
set -euo pipefail
JOURS="${JOURS:-3}"
quoi="${1:?commande}"; shift

lot() {
  local d; d=$(mktemp -d)
  tar -xzf "$1/osmiumos.db.tar.gz" -C "$d"
  sed -n '/^%FILENAME%$/{n;p}' "$d"/*/desc | sort
  rm -rf "$d"
}
# Un nom de paquet du carnet ne sert jamais de chemin
# Les nôtres, et ceux de CachyOS recopiés tels quels (pilotes.txt)
TIERS=$(grep -vE '^[[:space:]]*(#|$)' "$(dirname "${BASH_SOURCE[0]}")/pilotes.txt" | tr '\n' '|')
valide() { [[ "$1" =~ ^(${TIERS}osmium[a-z0-9-]*)-[0-9][A-Za-z0-9._]*-[0-9]+(\.[0-9]+)?-(x86_64|any)\.pkg\.tar\.zst$ ]]; }
date_arch() { [[ "$1" =~ ^20[0-9]{2}/[01][0-9]/[0-3][0-9]$ ]]; }

case "$quoi" in
  lot) lot "$1" ;;
  noter)
    [[ "$2" == ok || "$2" == echec ]] || { echo "ok ou echec" >&2; exit 1; }
    a="${5:-}"; [[ -z "$a" ]] || date_arch "$a" || { echo "date d'Arch refusée : $a" >&2; exit 1; }
    printf '%s\t%s\t%s\t%s\n' "${4:-$(date +%s)}" "$2" "$(lot "$3" | xargs)" "$a" >> "$1" ;;
  choisir|arch)
    [[ -f "$1" ]] || exit 0
    if [[ "$2" == auto ]] && grep -qx PAUSE "$1"; then echo "promotion automatique en pause" >&2; exit 0; fi
    t="${3:-$(date +%s)}"; limite=$(( t - JOURS*86400 + 7200 ))   # 2 h de marge : la tâche de nuit n'est jamais à la minute
    [[ "$2" == maintenant ]] && limite=$t
    # Le plus récent des lots réussis et assez vieux
    if [[ "$quoi" == arch ]]; then
      a=$(awk -F'\t' -v l="$limite" '$2=="ok" && $1+0<=l+0 {a=$4} END{print a}' "$1")
      [[ -z "$a" ]] || { date_arch "$a" && echo "$a"; }; exit 0
    fi
    choix=$(awk -F'\t' -v l="$limite" '$2=="ok" && $1+0<=l+0 {f=$3} END{print f}' "$1")
    for f in $choix; do valide "$f" || { echo "nom refusé : $f" >&2; exit 1; }; echo "$f"; done ;;
  pause) touch "$1"; grep -qx PAUSE "$1" || echo PAUSE >> "$1" ;;
  reprendre) [[ ! -f "$1" ]] || sed -i '/^PAUSE$/d' "$1" ;;
  ranger)
    s="$1"; shift; promu="$*"
    [[ -f "$s" && -n "$promu" ]] || exit 0
    n=$(awk -F'\t' -v p="$promu" '$2=="ok" && $3==p {n=NR} END{print n+0}' "$s")
    { grep -x PAUSE "$s" || true; awk -v n="$n" 'NR>=n && $0!="PAUSE"' "$s"; } > "$s.neuf"; mv "$s.neuf" "$s" ;;
  garder) [[ ! -f "$1" ]] || awk -F'\t' '$2=="ok"{print $3}' "$1" | tr ' ' '\n' | sort -u ;;
  *) echo "Commande inconnue : $quoi" >&2; exit 1 ;;
esac
