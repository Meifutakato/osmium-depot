#!/usr/bin/env bash
# ============================================================
#  osmium-depot — crée la clé qui signe les paquets. À lancer UNE fois, sur ton PC, sans root :
#      bash outils/creer-cle.sh
#  Résultat dans ~/osmium-cle/ (lisible par toi seul) :
#    cle-privee.asc      SECRÈTE → secret GitHub DEPOT_CLE_PRIVEE + une copie hors ligne
#    empreinte.txt       publique → variable GitHub DEPOT_EMPREINTE
#    cle-publique.asc    publique
#    revocation.asc      à garder avec la copie : annule la clé si elle est volée
# ============================================================
set -euo pipefail
[[ $EUID -ne 0 ]] || { echo "Lance ce script avec ton compte, pas en root."; exit 1; }
command -v gpg >/dev/null || { echo "GnuPG manque (paquet gnupg)."; exit 1; }
DOSSIER="${1:-$HOME/osmium-cle}"
[[ ! -e "$DOSSIER" ]] || { echo "$DOSSIER existe déjà : je n'écrase jamais une clé."; exit 1; }
umask 077
GNUPGHOME=$(mktemp -d); export GNUPGHOME
trap 'gpgconf --kill all 2>/dev/null || true; rm -rf "$GNUPGHOME"' EXIT
mkdir -p "$DOSSIER"
# Pas de nom ni d'adresse personnelle dans la clé : elle est publique
gpg --batch -q --pinentry-mode loopback --passphrase '' --quick-gen-key "OsmiumOS (dépôt de paquets)" ed25519 sign never
EMPREINTE=$(gpg --batch --with-colons --list-secret-keys | awk -F: '/^fpr/{print $10; exit}')
gpg --batch -q --armor --export-secret-keys "$EMPREINTE" > "$DOSSIER/cle-privee.asc"
gpg --batch -q --armor --export "$EMPREINTE" > "$DOSSIER/cle-publique.asc"
cp "$GNUPGHOME/openpgp-revocs.d/$EMPREINTE.rev" "$DOSSIER/revocation.asc"
echo "$EMPREINTE" > "$DOSSIER/empreinte.txt"
echo "Clé créée dans $DOSSIER"
echo "Empreinte : $EMPREINTE"
echo "Ne montre cle-privee.asc à personne, ne la colle dans aucune conversation."
