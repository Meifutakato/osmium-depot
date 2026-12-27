#!/usr/bin/env bash
# Lancé dans le système démarré par canal.sh, puis relancé après le redémarrage
set -uo pipefail
R=0; [[ -e /root/rate ]] && R=1; CAS=$(cat /root/cas)
ok() { if eval "$2"; then echo "✓ $1"; else echo "✗ $1"; R=1; touch /root/rate; fi; }
fin() { [[ $R -eq 0 ]] && echo "TOUT EST BON" || echo "DES ESSAIS ONT ÉCHOUÉ"; exit 0; }
H=/home/lea; RUN=/run/user/1000; attendre() { local i; for i in $(seq "$1"); do eval "$2" && return 0; sleep 1; done; return 1; }
U() { runuser -u lea -- env HOME=$H XDG_RUNTIME_DIR=$RUN DBUS_SESSION_BUS_ADDRESS=unix:path=$RUN/bus "$@"; }
SESSION="osmium-gardien.service osmium-store-maj.timer osmium-safezone.timer osmium-mail-synchro.timer"
outils() {   # chaque outil installé répond, sans planter
  local o c rate=
  for o in $(pacman -Qql $(pacman -Qq | grep '^osmium') | grep '^/usr/bin/osmium[a-z-]*$' | sort -u); do
    case "$o" in */osmium-secours-entree|*/osmium-retour-windows|*/osmium-choisir-fichier|*/osmium-pdf|*/osmium-lecteur) continue ;; esac   # attendent un écran
    timeout 10 runuser -u lea -- env HOME=$H XDG_RUNTIME_DIR=$RUN "$o" aide >/dev/null 2>/tmp/err </dev/null; c=$?; case $c in 0|1|2) ;; *) rate+=" $(basename $o)(code $c)" ;; esac
    grep -q 'panicked\|error while loading' /tmp/err && rate+=" $(basename $o)"
  done
  [[ -z "$rate" ]] || { echo "   en panne :$rate"; return 1; }
}
bon() {
  attendre 30 '[[ -S $RUN/bus ]]'; sleep 5
  ok "services du système" '[[ $(systemctl is-enabled sddm NetworkManager osmium-maj | sort -u) == enabled ]] && attendre 20 "[[ \$(systemctl is-active NetworkManager osmium-maj | sort -u) == active ]]"'
  ok "services de la session" '[[ $(U systemctl --user is-active $SESSION | sort -u) == active ]]'
  ok "aucun service d'OsmiumOS en échec" '[[ -z "$(systemctl list-units --failed --plain --no-legend "osmium*"; U systemctl --user list-units --failed --plain --no-legend "osmium*")" ]]'
  ok "configuration du bureau acceptée par Hyprland" 'U osmium-hypr verifier $H/.config/hypr/hyprland.lua >/dev/null'
  ok "tous les outils répondent" outils
  ok "aucune dépendance manquante, aucun fichier abîmé" '[[ -z "$(pacman -Dk 2>&1 | grep -v "^No database errors")" && -z "$(pacman -Qk $(pacman -Qq | grep ^osmium) 2>&1 | grep -v " 0 missing files")" ]]'
}
if [[ -e /root/encore ]]; then rm /root/encore; echo "--- après le redémarrage"; bon; fin; fi

useradd -m -G wheel lea; echo KEYMAP=fr-latin1 > /etc/vconsole.conf; loginctl enable-linger lea; attendre 60 'curl -sfI --max-time 5 https://archlinux.org >/dev/null'
if [[ $CAS == neuf ]]; then
  echo "--- PC neuf, canal essai"; bash /root/installer.sh lea essai > /root/i.txt 2>&1; c=$?
else
  echo "--- PC sur stable"; bash /root/installer.sh lea > /root/i.txt 2>&1; c=$?
fi
ok "installation" '[[ $c -eq 0 ]]'; if [[ $c -ne 0 ]]; then tail -25 /root/i.txt; fin; fi
if [[ $CAS != neuf ]]; then
  # Comme un PC réglé par son propriétaire
  U systemctl --user daemon-reload; U systemctl --user start $SESSION; systemctl start osmium-maj
  echo "-- à moi" | U tee $H/.config/hypr/perso.lua >/dev/null; pacman -Q | grep '^osmium' > /root/avant
  sed -i 's|releases/download/paquets$|releases/download/essai|' /etc/pacman.conf; rm -f /var/lib/pacman/sync/osmiumos.*
  pacman -Syu --noconfirm > /root/m.txt 2>&1; c=$?; pacman -Q | grep '^osmium' | diff /root/avant - | grep '^>' | sed 's/^/   /'
  ok "mise à jour vers le lot en essai" '[[ $c -eq 0 ]]'; if [[ $c -ne 0 ]]; then tail -25 /root/m.txt; fin; fi
  ok "réglages personnels gardés" '[[ $(cat $H/.config/hypr/perso.lua) == "-- à moi" ]]'
fi
ok "signatures vérifiées, canal essai" '[[ -z "$(for o in $(pacman -Qq | grep ^osmium); do pacman -Qi $o | grep -q "Validated By.*Signature" || echo $o; done)" ]] && grep -q "download/essai$" /etc/pacman.conf'
touch /root/encore; exit 0
