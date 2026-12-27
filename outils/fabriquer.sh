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

# Dossiers du code d'un paquet : celui du même nom, ou ceux listés dans « dossiers » (interface, applis avec fenêtre…)
dossiers_de() { if [[ -f "$PAQUETS/$1/dossiers" ]]; then cat "$PAQUETS/$1/dossiers"; elif [[ -f "$ICI/paquets/$1/dossiers" ]]; then cat "$ICI/paquets/$1/dossiers"; else echo "$1"; fi; }
# « 0.1.0.r5 » : version du module, puis nombre de modifications (augmente toujours). $2 : à quel moment du code
version_de() {
  local v d; mapfile -t d < <(dossiers_de "$1")
  v="$(G show "$2:$1/Cargo.toml" 2>/dev/null || G show "$2:$1/demon/Cargo.toml" 2>/dev/null || true)"
  v="$(sed -n '/^version = /{s/^version = "\(.*\)"/\1/p;q}' <<< "$v")"
  echo "${v:-0.1.0}.r$(G rev-list --count "$2" -- "${d[@]}")"
}
# Les applis mises à jour par Osmium Store et l'interface avancent séparément : jusqu'où peuvent-elles s'éloigner ?
# Chaque fichier donne la dernière fois où l'une a eu besoin d'une nouveauté de l'autre (absent : aucune limite).
OSMIUM_INTERFACE_MIN=0; OSMIUM_APPLIS_MIN=""
quand="$(G log -1 --format=%H -- outils/interface_minimum.txt)"
[[ -z "$quand" ]] || OSMIUM_INTERFACE_MIN="$(version_de osmium-interface "$quand")"
quand="$(G log -1 --format=%H -- outils/applis_minimum.txt)"
[[ -z "$quand" ]] || for a in fichiers store mail agenda profil; do OSMIUM_APPLIS_MIN+="osmium-$a<$(version_de "osmium-$a" "$quand") "; done
# --- fin des versions

echecs=0
for recette in "$PAQUETS"/*/PKGBUILD; do
  nom=$(basename "$(dirname "$recette")")
  mapfile -t dossiers < <(dossiers_de "$nom")
  [[ -f "$(dirname "$recette")/dossiers" || -f "$CODE/$nom/Cargo.toml" ]] || { echo "✗ $nom : absent du code"; echecs=1; continue; }
  version="$(version_de "$nom" HEAD)"
  fichier="$nom-$version-$(sed -n 's/^pkgrel=//p' "$recette")-x86_64.pkg.tar.zst"
  if [[ -n "${DEJA:-}" ]] && grep -qxF "$fichier" "$DEJA"; then echo "= $nom $version (déjà publié)"; continue; fi
  mkdir -p "$TRAVAIL/$nom"
  cp "$ICI/LICENCE" "$TRAVAIL/$nom/"
  cp "$(dirname "$recette")"/* "$TRAVAIL/$nom/"     # PKGBUILD, et .install s'il y en a un
  if [[ -f "$(dirname "$recette")/dossiers" ]]; then G archive --prefix=code/ HEAD "${dossiers[@]}" | tar -x -C "$TRAVAIL/$nom"
  else G archive --prefix=code/ "HEAD:$nom" | tar -x -C "$TRAVAIL/$nom"; fi
  chown -R constructeur: "$TRAVAIL/$nom"
  journal="$TRAVAIL/$nom.log"
  if runuser -u constructeur -- env HOME=/home/constructeur OSMIUM_PKGVER="$version" OSMIUM_INTERFACE_MIN="$OSMIUM_INTERFACE_MIN" OSMIUM_APPLIS_MIN="$OSMIUM_APPLIS_MIN" PACKAGER="OsmiumOS" \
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
