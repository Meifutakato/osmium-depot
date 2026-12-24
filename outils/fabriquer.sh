#!/usr/bin/env bash
# ============================================================
#  osmium-depot — fabrique les paquets de paquets/*/
#  Usage (root, dans un Arch Linux) : bash outils/fabriquer.sh CODE SORTIE
#    CODE   : copie du dépôt osmiumos, avec tout son historique (il donne le numéro de version)
#    SORTIE : dossier où mettre les .pkg.tar.zst
#  DEJA=fichier : noms des paquets déjà publiés (un par ligne) ; ceux-là ne sont pas refabriqués
#  Le code est privé et les journaux de GitHub Actions sont publics :
#  en cas d'échec on n'affiche que le titre des erreurs, jamais les lignes de code.
# ============================================================
set -euo pipefail
[[ $EUID -eq 0 && $# -eq 2 ]] || { echo "Usage (root) : $0 CODE SORTIE"; exit 1; }
ICI="$(cd "$(dirname "$0")/.." && pwd)"
CODE="$(cd "$1" && pwd)"
mkdir -p "$2"; SORTIE="$(cd "$2" && pwd)"
PAQUETS="${PAQUETS:-$ICI/paquets}"
G() { git -c safe.directory='*' -C "$CODE" "$@"; }
[[ "$(G rev-parse --is-shallow-repository)" == false ]] || { echo "Historique incomplet : versions impossibles à calculer"; exit 1; }

id constructeur >/dev/null 2>&1 || useradd -m constructeur      # makepkg refuse root
TRAVAIL=$(mktemp -d); trap 'rm -rf "$TRAVAIL"' EXIT
chmod 755 "$TRAVAIL"

echecs=0
for recette in "$PAQUETS"/*/PKGBUILD; do
  nom=$(basename "$(dirname "$recette")")
  # Dossiers du code : celui du même nom, ou ceux listés dans « dossiers » (interface, Osmium PDF)
  dossiers=("$nom"); [[ -f "$(dirname "$recette")/dossiers" ]] && mapfile -t dossiers < "$(dirname "$recette")/dossiers"
  [[ -f "$(dirname "$recette")/dossiers" || -f "$CODE/$nom/Cargo.toml" ]] || { echo "✗ $nom : absent du code"; echecs=1; continue; }
  # « 0.1.0.r5 » : version du module, puis nombre de modifications (augmente toujours)
  version="$(sed -n 's/^version = "\(.*\)"/\1/p' "$CODE/$nom/Cargo.toml" "$CODE/$nom/demon/Cargo.toml" 2>/dev/null | head -n1 || true)"
  version="${version:-0.1.0}.r$(G rev-list --count HEAD -- "${dossiers[@]}")"
  fichier="$nom-$version-$(sed -n 's/^pkgrel=//p' "$recette")-x86_64.pkg.tar.zst"
  if [[ -n "${DEJA:-}" ]] && grep -qxF "$fichier" "$DEJA"; then echo "= $nom $version (déjà publié)"; continue; fi
  mkdir -p "$TRAVAIL/$nom"
  # LICENCE du paquet : GPL-3.0, sauf les outils d'Osmium Defender ; LICENCE-DEFENDER sert aux paquets mixtes
  cp "$ICI/LICENCE" "$ICI/LICENCE-DEFENDER" "$TRAVAIL/$nom/"
  if grep -q "^license=('LicenseRef-OsmiumOS'" "$recette"; then cp "$ICI/LICENCE-DEFENDER" "$TRAVAIL/$nom/LICENCE"; fi
  cp "$(dirname "$recette")"/* "$TRAVAIL/$nom/"     # PKGBUILD, et .install s'il y en a un
  if [[ -f "$(dirname "$recette")/dossiers" ]]; then G archive --prefix=code/ HEAD "${dossiers[@]}" | tar -x -C "$TRAVAIL/$nom"
  else G archive --prefix=code/ "HEAD:$nom" | tar -x -C "$TRAVAIL/$nom"; fi
  chown -R constructeur: "$TRAVAIL/$nom"
  journal="$TRAVAIL/$nom.log"
  if runuser -u constructeur -- env HOME=/home/constructeur OSMIUM_PKGVER="$version" PACKAGER="OsmiumOS" \
       bash -c "cd '$TRAVAIL/$nom' && makepkg -d --noconfirm" > "$journal" 2>&1; then
    cp "$TRAVAIL/$nom"/*.pkg.tar.zst "$SORTIE/"
    echo "✓ $nom $version"
  else
    echo "✗ $nom $version"
    { grep -E '^(error(\[E[0-9]+\])?:|==> ERROR|test result:|test .* FAILED)' "$journal" || true; } | cut -c1-160 | head -n 15 | sed 's/^/    /'
    echecs=1
  fi
done
exit $echecs
