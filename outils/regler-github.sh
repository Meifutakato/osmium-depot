#!/usr/bin/env bash
# ============================================================
#  osmium-depot — crée la clé de signature et l'enregistre dans GitHub, sans copier-coller.
#  À lancer sur ton PC, sans root :   bash ~/osmium-depot/outils/regler-github.sh
#    1. installe l'outil officiel de GitHub (github-cli) s'il manque
#    2. te connecte à GitHub par le navigateur
#    3. met de côté l'ancienne clé s'il y en a une, et en crée une neuve
#    4. enregistre le secret DEPOT_CLE_PRIVEE et la variable DEPOT_EMPREINTE
#  La clé privée n'est jamais affichée ni mise dans le presse-papiers.
#  Une fois des paquets publiés, changer de clé demande de prévenir les utilisateurs :
#  le script refuse alors de continuer.
# ============================================================
set -euo pipefail
[[ $EUID -ne 0 ]] || { echo "Lance ce script avec ton compte, pas en root."; exit 1; }
ICI="$(cd "$(dirname "$0")" && pwd)"
DEPOT=Meifutakato/osmium-depot
DOSSIER="$HOME/osmium-cle"
log() { echo -e "\e[1;35m[OsmiumOS]\e[0m $*"; }

log "1/4 Outil de GitHub"
command -v gh >/dev/null || sudo pacman -S --needed --noconfirm github-cli

log "2/4 Connexion à GitHub"
CONNECTE_ICI=
if ! gh auth status --hostname github.com >/dev/null 2>&1; then
  echo "   Un code va s'afficher : appuie sur Entrée, et tape ce code dans la page qui s'ouvre."
  gh auth login --hostname github.com --git-protocol ssh --skip-ssh-key --web
  CONNECTE_ICI=1
fi
gh secret list -R "$DEPOT" >/dev/null || { log "✗ ce compte GitHub ne peut pas régler $DEPOT"; exit 1; }

log "3/4 Clé de signature neuve"
publies=$(gh api "repos/$DEPOT/releases" --jq '[.[] | select(.tag_name == "paquets") | .assets[]] | length')
[[ "$publies" == 0 ]] || { log "✗ des paquets sont déjà publiés avec la clé actuelle : je n'en change pas"; exit 1; }
if [[ -e "$DOSSIER" ]]; then
  ANCIEN="$DOSSIER-annulee-$(date +%Y%m%d-%H%M%S)"
  mv "$DOSSIER" "$ANCIEN"
  echo "   ancienne clé mise de côté : $ANCIEN (tu peux l'effacer)"
fi
bash "$ICI/creer-cle.sh" "$DOSSIER" 2>/dev/null | grep '^Empreinte'

log "4/4 Enregistrement dans GitHub"
gh secret set DEPOT_CLE_PRIVEE -R "$DEPOT" < "$DOSSIER/cle-privee.asc"
gh variable set DEPOT_EMPREINTE -R "$DEPOT" --body "$(cat "$DOSSIER/empreinte.txt")"
echo "   secrets   : $(gh secret list -R "$DEPOT" --json name --jq 'map(.name) | join(", ")')"
echo "   variables : $(gh variable list -R "$DEPOT" --json name --jq 'map(.name) | join(", ")')"
if [[ -n "$CONNECTE_ICI" ]]; then gh auth logout --hostname github.com >/dev/null 2>&1 || true; fi
if command -v wl-copy >/dev/null; then wl-copy --clear 2>/dev/null || true; fi

log "Fait. Copie le dossier $DOSSIER sur une clé USB rangée à part."
