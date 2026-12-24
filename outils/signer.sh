#!/usr/bin/env bash
# ============================================================
#  osmium-depot — signe les nouveaux paquets et met à jour la liste du dépôt « osmiumos »
#  Usage (dans un Arch Linux) : bash outils/signer.sh NOUVEAUX DEPOT EMPREINTE
#    NOUVEAUX  : paquets sortis de fabriquer.sh
#    DEPOT     : ce qui est déjà publié (vide la première fois) ; modifié sur place
#    EMPREINTE : clé de signature, déjà importée dans GnuPG
#  Un paquet déjà publié n'est jamais remplacé à version égale. On garde aussi la version
#  précédente de chaque paquet, pour pouvoir revenir en arrière, et ceux listés dans GARDER=fichier
#  (lots en attente de promotion, voir canaux.sh).
# ============================================================
set -euo pipefail
[[ $# -eq 3 ]] || { echo "Usage : $0 NOUVEAUX DEPOT EMPREINTE"; exit 1; }
NOUVEAUX="$(cd "$1" && pwd)"; mkdir -p "$2"; cd "$2"; CLE="$3"
BASE=osmiumos
shopt -s nullglob

# La liste publiée doit être la nôtre avant qu'on la complète
rm -f $BASE.db $BASE.db.sig $BASE.files $BASE.files.sig      # copies, refaites plus bas
if [[ -f $BASE.db.tar.gz ]]; then gpg --batch -q --verify $BASE.db.tar.gz.sig $BASE.db.tar.gz; fi

ajout=0
for p in "$NOUVEAUX"/*.pkg.tar.zst; do
  f=$(basename "$p")
  if [[ -f "$f" && -f "$f.sig" ]]; then echo "= $f (déjà publié)"; continue; fi
  cp "$p" "$f"
  gpg --batch --yes -q --local-user "$CLE" --detach-sign --no-armor "$f"
  repo-add -q --verify --sign --key "$CLE" $BASE.db.tar.gz "$f"
  echo "+ $f"; ajout=1
done

# Ménage : les deux dernières versions de chaque paquet
for nom in $(for f in *.pkg.tar.zst; do echo "${f%-*-*-*}"; done | sort -u); do
  for vieux in $(for f in "$nom"-[0-9]*.pkg.tar.zst; do [[ "${f%-*-*-*}" == "$nom" ]] && echo "$f"; done | sort -V | head -n -2); do
    if [[ -n "${GARDER:-}" ]] && grep -qxF "$vieux" "$GARDER"; then continue; fi
    rm -f "$vieux" "$vieux.sig"; echo "- $vieux (ancien)"
  done
done

# pacman demande « osmiumos.db » : de vrais fichiers, GitHub ne garde pas les liens
rm -f ./*.old ./*.old.sig
for x in db files; do
  rm -f $BASE.$x $BASE.$x.sig
  cp $BASE.$x.tar.gz $BASE.$x; cp $BASE.$x.tar.gz.sig $BASE.$x.sig
done
gpg --batch --yes --armor --export "$CLE" > $BASE.asc
echo "ajout=$ajout"
