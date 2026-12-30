#!/usr/bin/env bash
# outils/recopier.sh avec le vrai CachyOS, puis avec un serveur qui ment. Le dépôt obtenu est signé avec une clé jetable,
# passe par canaux.sh, puis essais/pilotes.sh l'installe. Rien n'est publié.
set -uo pipefail
R=0; ok() { if eval "$2"; then echo "✓ $1"; else echo "✗ $1"; R=1; fi; }
ICI="$(cd "$(dirname "$0")/.." && pwd)"; T=/tmp/recopie; mkdir -p $T; cd $T
pacman -Syu --noconfirm --needed base-devel >/dev/null 2>&1
bash "$ICI/outils/recopier.sh" $T/sortie; c=$?
N=$(grep -cvE '^[[:space:]]*(#|$)' "$ICI/outils/pilotes.txt")
ok "recopie : $N paquets" '[[ $c == 0 && $(ls sortie/*.pkg.tar.zst | wc -l) == $N && $(ls sortie | wc -l) == $N ]]'; du -sh sortie | cut -f1
ls sortie > deja.txt; DEJA=$T/deja.txt bash "$ICI/outils/recopier.sh" $T/rien > r.txt; ok "déjà publiés : rien n'est repris" '[[ -z "$(ls rien)" && $(grep -c "déjà publié" r.txt) == $N ]]'
# Un miroir qui ment : chwd modifié. Rien ne doit être pris, même les autres.
mkdir faux; curl -fsSL -o faux/cachyos.db https://mirror.cachyos.org/repo/x86_64/cachyos/cachyos.db
for f in $(cat deja.txt); do cp "sortie/$f" faux/; curl -fsSL -o "faux/$f.sig" "https://mirror.cachyos.org/repo/x86_64/cachyos/$f.sig"; done
essayer() { rm -rf refus; SERVEUR_CACHYOS="file://$T/faux" bash "$ICI/outils/recopier.sh" $T/refus > r.txt 2>&1; }
essayer; ok "témoin : le même miroir, honnête, passe" '[[ $(ls refus | wc -l) == $N ]]'
printf x >> faux/chwd-*.zst; essayer; c=$?; ok "paquet modifié : rien n'est pris, la nuit continue" '[[ $c == 0 && -z "$(ls refus)" ]] && grep -q "::warning" r.txt'; cut -c1-200 r.txt
rm faux/cachyos.db; essayer; c=$?; ok "miroir injoignable : rien n'est pris, la nuit continue" '[[ $c == 0 && -z "$(ls refus)" ]]'
rm -rf faux refus
export GNUPGHOME=$T/gnupg; mkdir -m700 $GNUPGHOME; gpg --batch -q --passphrase '' --quick-gen-key 'Essai <essai@exemple.fr>' ed25519 sign never 2>/dev/null
CLE=$(gpg --list-secret-keys --with-colons | awk -F: '/^fpr/{print $10; exit}'); mkdir depot
bash "$ICI/outils/signer.sh" sortie depot "$CLE" | tail -1
bash "$ICI/outils/canaux.sh" noter depot/suivi.txt ok depot 1; bash "$ICI/outils/canaux.sh" choisir depot/suivi.txt maintenant > lot.txt
ok "canaux.sh accepte ces paquets" '[[ $(wc -l < lot.txt) == $N ]]'; rm -rf sortie; unset GNUPGHOME; chmod -R a+rX $T
bash "$ICI/essais/pilotes.sh" $T/depot || R=1
[[ $R == 0 ]] && echo "RECOPIE : TOUT EST BON"; exit $R
