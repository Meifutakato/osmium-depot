#!/usr/bin/env bash
# Lancé dans le PC virtuel à chaque démarrage (ecran.sh)
set -uo pipefail
D=/home/essai; H=/home/lea; RUN=/run/user/1000; PH=$(cat $D/phase)
ok() { if eval "$2"; then echo "✓ $1"; else echo "✗ $1"; fi; }
attendre() { local i; for i in $(seq "$1"); do eval "$2" && return 0; sleep 1; done; return 1; }
session() { local v; v=$(ls $RUN/hypr/*/hyprland.lock 2>/dev/null | tail -1); SIG=$(basename "$(dirname "$v")"); W=$(sed -n 2p "$v" 2>/dev/null); }
U() { runuser -u lea -- env HOME=$H XDG_RUNTIME_DIR=$RUN DBUS_SESSION_BUS_ADDRESS=unix:path=$RUN/bus WAYLAND_DISPLAY="$W" HYPRLAND_INSTANCE_SIGNATURE="$SIG" "$@"; }
# Un serveur d'Arch qui ne répond plus n'est pas un défaut du lot : on reprend (ce qui est téléchargé reste). Toute autre erreur compte tout de suite.
reprendre() {   # journal commande…
  local j=$1 n c; shift
  for n in 1 2 3 4 5; do
    "$@" > "$j" 2>&1; c=$?
    [[ $c -ne 0 ]] && grep -qE "failed (to retrieve|retrieving)|failed to synchronize" "$j" || return $c
    echo "   téléchargement coupé, reprise $n"; sleep $((n*20))
  done; return $c
}
cap() { U grim -t jpeg -q 60 "$RUN/p.jpg" && cp "$RUN/p.jpg" "$D/$1.jpg"; }
bureau() {
  attendre 150 'pgrep -u lea -x quickshell >/dev/null && pgrep -u lea -x Hyprland >/dev/null'; sleep 25; session
  ok "$1 : le bureau s'ouvre (Hyprland, barre, fond)" 'pgrep -u lea -x Hyprland >/dev/null && pgrep -u lea -x quickshell >/dev/null && pgrep -u lea -x swaybg >/dev/null || { journalctl -b --no-pager _UID=1000 | tail -25; false; }'
  ok "$1 : configuration du bureau sans erreur" '[[ -z "$(U hyprctl configerrors | tr -d "[:space:]")" ]] || { U hyprctl configerrors | head; false; }'
  ok "$1 : réseau et mises à jour en marche" 'attendre 40 "[[ \$(systemctl is-active NetworkManager osmium-maj | sort -u) == active ]]" || { systemctl --no-pager status NetworkManager osmium-maj | head -20; false; }'
  ok "$1 : aucun service en échec" 'l=$(systemctl --failed --plain --no-legend; U systemctl --user --failed --plain --no-legend); [[ -z "$l" ]] || { echo "$l"; false; }'
  cap "$2"
}
sleep 5; echo "--- $PH : noyau $(uname -r)"; attendre 90 'curl -sfI --max-time 5 https://archlinux.org >/dev/null'
case $PH in
installer)
  reprendre $D/i.txt bash $D/installer.sh lea; c=$?; ok "installation (stable)" '[[ $c -eq 0 ]]'; [[ $c -eq 0 ]] || { grep -v downloading $D/i.txt | tail -25; exit 0; }
  mkdir -p /etc/sddm.conf.d; printf '[Autologin]\nUser=lea\nSession=osmiumos\n' > /etc/sddm.conf.d/99-essai.conf
  pacman -Q > $D/avant; echo avant > $D/phase ;;
avant)
  bureau "avant" 1-avant; echo "-- à moi" > $H/.config/hypr/perso.lua; chown lea: $H/.config/hypr/perso.lua; uname -r > $D/noyau
  cp /etc/pacman.d/neuf.liste /etc/pacman.d/mirrorlist; sed -i 's|releases/download/paquets$|releases/download/essai|' /etc/pacman.conf; rm -f /var/lib/pacman/sync/*
  reprendre $D/m.txt pacman -Syu --noconfirm; c=$?; ok "mise à jour vers le lot en essai" '[[ $c -eq 0 ]]'; [[ $c -eq 0 ]] || { grep -v downloading $D/m.txt | tail -25; exit 0; }
  echo "   $(pacman -Q | diff $D/avant - | grep -c '^>') paquets changés, dont : $(pacman -Q | diff $D/avant - | grep -oE '^> (linux|mesa|hyprland|quickshell|systemd|qt6-base) .*' | cut -c3- | paste -sd, )"
  echo apres > $D/phase ;;
apres)
  echo "   noyau : $(cat $D/noyau) → $(uname -r)"; ok "le noyau démarré est celui installé" '[[ -d /usr/lib/modules/$(uname -r) ]]'
  bureau "après" 2-apres
  ok "réglages personnels gardés" '[[ "$(cat $H/.config/hypr/perso.lua)" == "-- à moi" ]]'
  Q="$(pgrep -u lea -x quickshell | head -1)"; ipc() { U quickshell ipc --pid "$Q" call "$@" >/dev/null 2>&1; }
  ouverte() { attendre 20 "U hyprctl clients -j | jq -e 'any(.[]; .title|test(\"$1\"; \"i\"))' >/dev/null"; }
  ipc parametres page maj; ok "Paramètres s'ouvre" 'ouverte "param"'; sleep 3; cap 3-parametres
  ipc store page accueil; ok "Osmium Store s'ouvre" 'ouverte "store"'; sleep 5; cap 4-store
  ok "l'interface n'a pas planté" '[[ "$(pgrep -u lea -x quickshell | head -1)" == "$Q" ]] && ! coredumpctl --no-pager --quiet list 2>/dev/null | grep -qE "quickshell|Hyprland"'
  ok "aucune dépendance manquante" '[[ -z "$(LC_ALL=C pacman -Dk 2>&1 | grep -v "^No database errors")" ]]'
  echo FIN; echo fini > $D/phase ;;
esac
sync
