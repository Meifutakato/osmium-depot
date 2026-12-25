#!/usr/bin/env bash
# Un compte neuf, un vrai flatpak : « Installer » dans le Store marche du premier coup, sans mot de passe.
set -uo pipefail
R=0; ok() { if eval "$2"; then echo "✓ $1"; else echo "✗ $1"; R=1; fi; }
[[ $(wc -c < /etc/machine-id) == 33 ]] || tr -d '\n-' < /proc/sys/kernel/random/uuid | sed 's/$/\n/' > /etc/machine-id
useradd -m lea; useradd -m tom; for u in lea tom; do install -d -o $u -g $u -m 700 /run/user/$(id -u $u); done
C() { local u=$1; shift; runuser -u $u -- env HOME=/home/$u LANG=C.UTF-8 XDG_RUNTIME_DIR=/run/user/$(id -u $u) PATH=/usr/local/bin:/usr/bin "$@"; }
T() { C lea osmium-store taches | jq -r ".[]|select(.id==\"$1\")|$2"; }
ID=${1:-io.github.nokse22.minitext}
echo "     flatpak $(flatpak --version) · fiche livrée par Arch : $(ls {/usr/share,/etc}/flatpak/remotes.d/ 2>/dev/null | tr '\n' ' ')"
echo "     dépôts du système : $(flatpak remotes --system --columns=name 2>/dev/null | tr '\n' ' ') · de Léa : $(C lea flatpak remotes --user --columns=name | tr '\n' ' ')"
ok "avant : Flathub absent" '[[ "$(C lea osmium-store mes | jq -r .pret)" == false ]]'
ok "« Installer » répond tout de suite" '[[ "$(C lea osmium-store installer $ID | jq -r .ok)" == true ]]'
vu=""; for i in $(seq 600); do e="$(T $ID '.etat+" "+.etape')"; [[ "$e" != "$vu" ]] && echo "     $e"; vu=$e; [[ "$e" == fini* || "$e" == echec* ]] && break; sleep 1; done; T $ID .message | sed 's/^/     /'
ok "$ID installée, Flathub ajouté en passant" '[[ "$(T $ID .etat)" == fini ]] && C lea flatpak list --user --app --columns=application | grep -qx "$ID"'
ok "le Store la montre" 'C lea osmium-store mes | jq -e ".pret and any(.applis[]; .id==\"$ID\")" >/dev/null'
ok "les autres comptes n'ont pas changé" '[[ "$(C tom osmium-store mes | jq -r .pret)" == false ]]'
ok "refaire la préparation ne change rien" 'a=$(C lea flatpak remotes --user --columns=name,url); C lea osmium-store _travail preparer flathub && [[ "$a" == "$(C lea flatpak remotes --user --columns=name,url)" && "$a" == *dl.flathub.org* ]]'
ok "la signature de Flathub est vérifiée" '! C lea flatpak remotes --user --columns=name,options | grep -q no-gpg-verify'
ok "désinstallée par le Store" 'C lea osmium-store _travail retirer $ID && ! C lea flatpak list --user --app --columns=application | grep -qx "$ID"'
[[ $R == 0 ]] && echo "TOUT EST BON" || echo "DES ESSAIS ONT ÉCHOUÉ"; exit $R
