#!/usr/bin/env bash
# ============================================================
#  osmium-depot — donne à la fabrication l'accès au code privé (dépôt osmiumos), sans copier-coller.
#  À lancer sur ton PC, sans root :   bash ~/osmium-depot/outils/acces-code.sh
#    · crée une clé d'accès : ce seul dépôt, en LECTURE SEULE, sans date d'expiration
#    · moitié publique  → osmiumos › Settings › Deploy keys (« osmium-depot »)
#    · moitié privée    → osmium-depot, secret OSMIUM_CLE_LECTURE ; aucune copie ne reste sur le PC
#    · retire l'ancien secret OSMIUM_TOKEN, remplacé par cette clé
#  Relancer le script remplace la clé.
# ============================================================
set -euo pipefail
[[ $EUID -ne 0 ]] || { echo "Lance ce script avec ton compte, pas en root."; exit 1; }
DEPOT=Meifutakato/osmium-depot
CODE=Meifutakato/osmiumos
TITRE=osmium-depot
log() { echo -e "\e[1;35m[OsmiumOS]\e[0m $*"; }

log "1/3 Connexion à GitHub"
command -v gh >/dev/null || sudo pacman -S --needed --noconfirm github-cli
command -v ssh-keygen >/dev/null || sudo pacman -S --needed --noconfirm openssh
CONNECTE_ICI=
if ! gh auth status --hostname github.com >/dev/null 2>&1; then
  echo "   Un code va s'afficher : appuie sur Entrée, et tape ce code dans la page qui s'ouvre."
  gh auth login --hostname github.com --git-protocol ssh --skip-ssh-key --web
  CONNECTE_ICI=1
fi

log "2/3 Clé d'accès en lecture seule"
T=$(mktemp -d); trap 'rm -rf "$T"' EXIT
ssh-keygen -q -t ed25519 -N '' -C "$TITRE" -f "$T/cle"
ANCIENNES=$(gh repo deploy-key list -R "$CODE" --json id,title --jq ".[] | select(.title == \"$TITRE\") | .id")
gh repo deploy-key add "$T/cle.pub" -R "$CODE" --title "$TITRE" >/dev/null     # sans --allow-write : lecture seule
gh secret set OSMIUM_CLE_LECTURE -R "$DEPOT" < "$T/cle"
for id in $ANCIENNES; do gh repo deploy-key delete "$id" -R "$CODE" >/dev/null; done

log "3/3 Vérification"
if GIT_SSH_COMMAND="ssh -i $T/cle -o IdentitiesOnly=yes -o StrictHostKeyChecking=accept-new -o UserKnownHostsFile=$T/hotes" \
     git ls-remote "git@github.com:$CODE.git" refs/heads/main 2>"$T/erreur" | grep -q refs/heads/main; then
  echo "   ✓ la clé ouvre bien $CODE"
else
  echo "   ✗ la clé n'ouvre pas $CODE :"; tail -n 3 "$T/erreur"; exit 1
fi
gh secret delete OSMIUM_TOKEN -R "$DEPOT" >/dev/null 2>&1 || true
if [[ -n "$CONNECTE_ICI" ]]; then gh auth logout --hostname github.com >/dev/null 2>&1 || true; fi
log "Fait."
