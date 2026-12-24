#!/usr/bin/env bash
# osmium-depot — envoie un dépôt signé (signer.sh) dans une release : paquets, puis la liste qui les annonce, puis le ménage
#  Usage : bash outils/publier.sh RELEASE DOSSIER AVANT     (AVANT : noms déjà en ligne, un par ligne ; signature.txt à côté)
set -euo pipefail
if ! grep -qx 'ajout=1' signature.txt; then echo "Rien de nouveau."; exit 0; fi
R="$1"; AVANT="$(realpath "$3")"; cd "$2"
for f in *.pkg.tar.zst *.pkg.tar.zst.sig; do grep -qxF "$f" "$AVANT" || gh release upload "$R" "$f"; done
gh release upload "$R" osmiumos.* --clobber
while read -r f; do [[ -e "$f" ]] || gh release delete-asset "$R" "$f" -y; done < "$AVANT"
