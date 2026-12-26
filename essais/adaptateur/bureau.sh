#!/usr/bin/env bash
# Étape 4 en vrai : OsmiumOS installé, vrai Hyprland (écran virtuel), vrai gardien, vrai Osmium Defender.
# Obsidian pour Windows arrive dans Téléchargements → l'îlot demande → adaptation → ouverture → Osmium Store.
set -uo pipefail
R=0; ok() { if eval "$2"; then echo "✓ $1"; else echo "✗ $1"; R=1; fi; }
attendre() { local i; for i in $(seq "$1"); do eval "$2" && return 0; sleep 1; done; return 1; }
pacman-key --init >/dev/null 2>&1; pacman-key --populate archlinux >/dev/null 2>&1; sed -i '/^NoExtract/d' /etc/pacman.conf
pacman -Syu --noconfirm --needed sudo procps-ng jq >/dev/null 2>&1 || exit 1
[[ $(wc -c < /etc/machine-id) == 33 ]] || tr -d '\n-' < /proc/sys/kernel/random/uuid | sed 's/$/\n/' > /etc/machine-id
useradd -m -G wheel lea; H=/home/lea; echo KEYMAP=fr-latin1 > /etc/vconsole.conf
mkdir /essai; cp /paquets/*.pkg.tar.zst /essai/; (cd /essai && repo-add -q essai.db.tar.gz ./*.pkg.tar.zst); chmod -R a+rX /essai
sed -i 's|^\[core\]|[essai]\nSigLevel = Optional TrustAll\nServer = file:///essai\n\n[core]|' /etc/pacman.conf
bash /depot/installer.sh lea essai > /tmp/i.txt 2>&1; ok "OsmiumOS installé" '[[ $? -eq 0 ]]'; tail -2 /tmp/i.txt
ok "l'adaptateur arrive avec le Store" 'pacman -Q osmium-adaptateur'
pacman -S --noconfirm --needed seatd grim >/dev/null 2>&1
timeout 400 freshclam > /tmp/clam.txt 2>&1; ok "base de l'antivirus" 'ls /var/lib/clamav/main.c?d >/dev/null' || tail -3 /tmp/clam.txt
CARTES=(); for c in /sys/class/drm/card[0-9]; do d=$(basename "$(readlink -f $c/device/driver)"); n=/dev/dri/$(basename $c); echo "   écran : $n · $d · $(ls -d $c-* 2>/dev/null | xargs -rn1 basename | tr '\n' ' ')"
  [[ $d == faux_driver || $d == vkms ]] && CARTES+=($n) || CARTES=($n "${CARTES[@]}"); done; [[ ${#CARTES[@]} -gt 0 ]] || { echo "✗ pas d'écran virtuel"; exit 1; }
pacman -Q hyprland aquamarine mesa | tr '\n' ' '; echo
chmod 666 /dev/dri/card* 2>/dev/null; seatd -u lea >/tmp/seatd.log 2>&1 & sleep 1
RUN=/run/user/$(id -u lea); mkdir -p $RUN /tmp/sortie; chown lea: $RUN /tmp/sortie; chmod 700 $RUN
echo 'hl.monitor({ output = "", mode = "1600x900@60", position = "0x0", scale = 1 })' > $H/.config/hypr/perso.lua; chown lea: $H/.config/hypr/perso.lua
# Pas de systemd de session dans ce conteneur : « systemd-run » lance simplement le programme
printf '#!/bin/bash\nwhile [[ $# -gt 0 && "$1" != -- ]]; do shift; done; shift; exec "$@"\n' > /usr/local/bin/systemd-run; chmod +x /usr/local/bin/systemd-run
EX=$(sed -n 's/^Exec=//p' /usr/share/wayland-sessions/osmiumos.desktop)
for CARTE in "${CARTES[@]}"; do   # la machine prêtée n'a pas toujours le même écran : on prend le premier qui marche
su lea -c "XDG_RUNTIME_DIR=$RUN XDG_CURRENT_DESKTOP=Hyprland LIBSEAT_BACKEND=seatd AQ_DRM_DEVICES=$CARTE LIBGL_ALWAYS_SOFTWARE=1 QT_QUICK_BACKEND=software dbus-run-session -- $EX" > /tmp/session.log 2>&1 &
if attendre 40 'ls $RUN/hypr/*/hyprland.lock >/dev/null 2>&1 && pgrep -u lea -x quickshell >/dev/null'; then echo "   bureau sur $CARTE"; break; fi
echo "   pas de bureau sur $CARTE"; pkill -u lea -f 'start-hyprland|dbus-run-session'; sleep 2; pkill -9 -u lea; rm -rf $RUN/hypr; sleep 2
done; sleep 20
V=$(ls $RUN/hypr/*/hyprland.lock | tail -1); SIG=$(basename "$(dirname "$V")"); W=$(sed -n 2p "$V")
U() { su lea -c "LANG=C.UTF-8 XDG_RUNTIME_DIR=$RUN WAYLAND_DISPLAY=$W HYPRLAND_INSTANCE_SIGNATURE=$SIG $1"; }
Q() { U "quickshell ipc call $1"; }
photo() { U "grim -t jpeg -q 80 ${2:+-g '$2'} /tmp/sortie/$1.jpg"; }
ILOT="400,0 800x130"
if ! U "quickshell ipc show" 2>/dev/null | grep -q "target adaptateur"; then   # bureau pas démarré : inutile de continuer, on dit pourquoi
  echo "✗ le bureau n'a pas démarré"; echo "   programmes : $(ps -u lea -o comm= | sort | uniq -c | tr -s ' \n' ' ') · écran $W · carte $CARTE"
  echo "=== session"; grep -v '^$' /tmp/session.log | cut -c1-240 | tail -40 | sed 's/^/   /'; echo "=== hyprland"; tail -25 $RUN/hypr/*/hyprland.log | cut -c1-220 | sed 's/^/   /'
  echo "=== quickshell"; U "quickshell log" 2>&1 | tail -30 | cut -c1-240 | sed 's/^/   /'; echo "DES ESSAIS ONT ÉCHOUÉ"; exit 1
fi
for d in adapter adapter-travail adapter-fini adapter-wine adapter-impossible; do Q "ilot demo $d" >/dev/null; sleep 2; photo "ilot-$d" "$ILOT"; Q "adaptateur fermer" >/dev/null; sleep 1; done
# Flathub : sans Internet le Store le dit et propose le bouton ; avec Internet, il se prépare tout seul
F=(); for f in {/usr/share,/etc}/flatpak/remotes.d/flathub.flatpakrepo; do [[ -f $f ]] && { mv $f $f.cache; F+=($f); }; done; echo "   fiche Flathub livrée par Arch : ${F[*]:-non}"
FH() { U "osmium-store mes" | jq -r .pret; }
cp /etc/hosts /tmp/hosts; echo "127.0.0.1 dl.flathub.org" >> /etc/hosts
ok "un compte neuf n'a pas Flathub" '[[ "$(FH)" == false ]]'
Q "store page mes" >/dev/null; sleep 10; photo 0-flathub-sans-internet; ok "sans Internet : rien de cassé, l'erreur est claire" '[[ "$(FH)" == false && "$(U "osmium-store taches")" == *"connexion à Internet"* ]]'
Q "store fermer" >/dev/null; sleep 2; cat /tmp/hosts > /etc/hosts
Q "store page mes" >/dev/null; ok "avec Internet : le Store prépare Flathub tout seul" 'attendre 60 "[[ \"\$(FH)\" == true ]]"'; sleep 4; photo 0-flathub-pret
Q "store fermer" >/dev/null; for f in "${F[@]}"; do mv $f.cache $f; done
# Une fenêtre déjà ouverte derrière une autre revient devant (vu sur un vrai PC : « Version Linux » semblait ne rien faire)
actif() { U "hyprctl activewindow -j" | jq -r .title; }
Q "store ouvrir" >/dev/null; sleep 4; Q "parametres ouvrir" >/dev/null; sleep 4; echo "   devant : $(actif)"
Q "store page categories" >/dev/null; sleep 3; ok "le Store déjà ouvert revient devant" '[[ "$(actif)" == "Osmium Store" ]]'
Q "parametres ouvrir" >/dev/null; sleep 3; ok "les Paramètres aussi" '[[ "$(actif)" == "Paramètres OsmiumOS" ]]'
U "hyprctl dispatch 'hl.dsp.window.fullscreen({ mode = \"maximized\" })'" >/dev/null; sleep 2; Q "store page categories" >/dev/null; sleep 3
ok "même derrière une fenêtre agrandie" '[[ "$(actif)" == "Osmium Store" ]]'; photo 8-devant
U "hyprctl dispatch 'hl.dsp.focus({ workspace = 2 })'" >/dev/null; sleep 2; Q "store page categories" >/dev/null; sleep 3
ok "même depuis un autre bureau" '[[ "$(actif)" == "Osmium Store" && "$(U "hyprctl activeworkspace -j" | jq .id)" == 2 ]]'
Q "store fermer" >/dev/null; Q "parametres fermer" >/dev/null; U "hyprctl dispatch 'hl.dsp.focus({ workspace = 1 })'" >/dev/null; sleep 2
# Dock par-dessus un jeu en plein écran : il vient au bord bas, et repart (vu sur un vrai PC : il restait affiché)
pacman -S --noconfirm --needed gcc wayland wlr-protocols foot >/dev/null 2>&1
(cd /tmp; X=$(find /usr/share/wlr-protocols -name 'wlr-virtual-pointer-unstable-v1.xml'); wayland-scanner client-header "$X" vp.h; wayland-scanner private-code "$X" vp.c; gcc -o souris -I/tmp /depot/essais/adaptateur/souris.c vp.c -lwayland-client) || echo "   souris virtuelle : non construite"
trap "" PIPE; mkfifo $RUN/souris.fifo; chown lea: $RUN/souris.fifo; U "/tmp/souris 1600 900 < $RUN/souris.fifo" >/tmp/souris.txt 2>&1 & exec 7>$RUN/souris.fifo
S() { echo "$1 $2" >&7; }; dock() { Q "barre etat"; }
U "foot -T Jeu" >/dev/null 2>&1 & FOOT=$!; sleep 4; U "hyprctl dispatch 'hl.dsp.window.fullscreen({ mode = \"fullscreen\" })'" >/dev/null; S 800 400; sleep 3; echo "   devant : $(actif) · dock $(dock) · $(cat /tmp/souris.txt)"
ok "en plein écran, le dock se cache" '[[ "$(dock)" == cachee ]]'
S 100 897; S 100 899; sleep 2; ok "la souris au bord bas le fait revenir, et il reste tant qu'elle y est" '[[ "$(dock)" == visible ]]'; photo 9-dock-revenu
S 100 400; sleep 3; ok "la souris repartie à côté du dock, il se recache" '[[ "$(dock)" == cachee ]]'; photo 9-dock-reparti
S 800 899; sleep 1; S 800 850; sleep 3; ok "il reste quand la souris est dessus" '[[ "$(dock)" == visible ]]'
S 800 400; sleep 3; ok "et repart quand elle le quitte" '[[ "$(dock)" == cachee ]]'
exec 7>&-; pkill -u lea foot; sleep 2
# Pas de systemd ici : le gardien est lancé à la main, comme le ferait son service
U "osmium-gardien demon" > /tmp/gardien.log 2>&1 & sleep 4
TEL=$(U "xdg-user-dir DOWNLOAD"); echo "   téléchargements : $TEL"
lien() { curl -fsSL ${GH_TOKEN:+-H "Authorization: Bearer $GH_TOKEN"} "https://api.github.com/repos/$1/releases/latest" | jq -r '.assets[].browser_download_url' | grep -E "$2" | head -1; }
# L'avant-dernière version, pour qu'il y ait une vraie mise à jour à faire
curl -fsSL -o /tmp/Obsidian.exe "$(curl -fsSL ${GH_TOKEN:+-H "Authorization: Bearer $GH_TOKEN"} 'https://api.github.com/repos/obsidianmd/obsidian-releases/releases?per_page=30' | jq -r '.[]|select(.prerelease|not)|.assets[].browser_download_url' | grep -E '/Obsidian-[0-9.]+\.exe$' | sort -uV | tail -2 | head -1)"
pacman -S --noconfirm --needed zip >/dev/null 2>&1; echo salut > /tmp/a.txt; (cd /tmp; zip -q photos.zip a.txt)
arrive() { install -o lea -g lea -m 644 "$1" "$TEL/.$2.part" && mv "$TEL/.$2.part" "$TEL/$2"; }   # comme un navigateur qui finit
E() { Q "adaptateur etat" | jq -r "${1:-.}" 2>/dev/null; }
arrive /tmp/photos.zip photos.zip; sleep 25; ok "une archive ordinaire ne pose aucune question" '[[ "$(Q "adaptateur etat")" == null ]]'
arrive /tmp/Obsidian.exe Obsidian.exe
ok "l'îlot pose la question après le passage du gardien" 'attendre 240 "[[ \"\$(E .phase)\" == choix ]]"'; echo "   $(E -c)"; tail -3 /tmp/gardien.log | cut -c1-200 | sed 's/^/   /'
sleep 5; photo 1-question "$ILOT"; ok "convertible, et la version Linux est proposée" '[[ "$(E .avis)" == convertible && "$(E .linux.nom)" == Obsidian ]]'
ok "rien n'est installé sans accord" '[[ "$(U "osmium-adaptateur liste")" == "[]" ]]'
Q "adaptateur adapter" >/dev/null; sleep 12; photo 2-travail "$ILOT"
attendre 600 '[[ "$(E .phase)" == fini || "$(E .phase)" == echec ]]'; echo "   $(E -c)"; sleep 2; photo 3-fini "$ILOT"
ok "adaptée après la vraie analyse d'Osmium Defender" '[[ "$(E .phase)" == fini ]]'
# Écran très haut, et une fausse nouvelle version, pour voir toute la page « Mes applis »
S=$(ls $H/.local/share/osmium-adaptateur/obsidian/suivi.json); cp -p $S /tmp/suivi.json
jq -c '.derniere="99.0"|.vu=4000000000' /tmp/suivi.json > $S; sed -i 's/1600x900@60/1600x2000@60/' $H/.config/hypr/perso.lua; U "hyprctl reload" >/dev/null; sleep 4
Q "store page mes" >/dev/null; sleep 10; photo 4-store
cp -p /tmp/suivi.json $S; sed -i 's/1600x2000@60/1600x900@60/' $H/.config/hypr/perso.lua; U "hyprctl reload" >/dev/null; sleep 3
ok "le Store la connaît, avec son icône" '[[ "$(U "osmium-store mes --frais" | jq -r ".adaptees[0]|.nom+\" \"+.systeme+\" \"+(.icone!=\"\"|tostring)")" == "Obsidian Windows true" ]]'
ok "suivie, sur sa vraie source" '[[ "$(U "osmium-store mes" | jq -r ".adaptees[0]|(.suivi|tostring)+\" \"+.source")" == "true github.com/obsidianmd/obsidian-releases" ]]'
v0=$(U "osmium-store mes --frais" | jq -r ".adaptees[0].version"); ok "le Store voit la nouvelle version (depuis la $v0)" '[[ "$(U "osmium-store mes" | jq -r ".adaptees[0].maj")" == true ]]'
U "timeout 500 osmium-store _travail mettre-a-jour tout" >/tmp/nuit.txt 2>&1; tail -2 /tmp/nuit.txt
ok "la mise à jour de la nuit l'a faite" '[[ "$(U "osmium-store mes" | jq -r ".adaptees[0]|(.maj|tostring)+\" \"+.avant")" == "false $v0" ]]'; echo "   $(U "osmium-store mes" | jq -c ".adaptees[0]|{version,avant,maj}")"
Q "store fermer" >/dev/null; Q "adaptateur ouvrir" >/dev/null
ok "« Ouvrir » ouvre Obsidian sur le bureau OsmiumOS" 'attendre 60 "U \"hyprctl clients\" > /tmp/c.txt; grep -qi obsidian /tmp/c.txt"'; sleep 15; photo 5-ouverte; ok "le dock montre Obsidian avec sa propre icône" 'Q "barre applis" | grep -qE "^adapte-obsidian file://"'; grep -iE 'class:|title:|xwayland' /tmp/c.txt | head -4
if ! grep -qi obsidian /tmp/c.txt; then
  cp -r /var/lib/osmium-adaptateur/$(id -u lea)/obsidian/app /tmp/obs; chmod -R a+rX /tmp/obs; pacman -S --noconfirm --needed obsidian xorg-xwayland >/dev/null 2>&1
  voir() {  # nom, commande : une fenêtre en combien de temps ?
    local n=$1 i; su lea -c "LANG=C.UTF-8 XDG_RUNTIME_DIR=$RUN WAYLAND_DISPLAY=$W DISPLAY=:0 ELECTRON_OZONE_PLATFORM_HINT=auto XDG_SESSION_TYPE=wayland XDG_CURRENT_DESKTOP=Hyprland timeout 60 $2" > /tmp/v.txt 2>&1 &
    for i in $(seq 50); do sleep 1; U "hyprctl clients" | grep -qi 'title:.*obsidian' && break; done; echo "   D $n : $([[ $i == 50 ]] && echo "pas de fenêtre en 50 s" || echo "fenêtre en $i s")"
    grep -iE 'gpu|wayland|ozone|egl|gbm|vulkan|viz|fatal' /tmp/v.txt | cut -c1-200 | sort -u | head -6 | sed 's/^/     D   /'; pkill -u lea -f 'obsidian' ; sleep 3; }
  voir "version Linux officielle d'Arch" "obsidian --user-data-dir=/tmp/u1"
  voir "adaptée, dans sa bulle" "/usr/lib/osmium-adaptateur/coffre lancer obsidian"
  voir "adaptée, sans bulle" "/tmp/obs/obsidian --user-data-dir=/tmp/u2"
  voir "adaptée, sans bulle, sans carte graphique" "/tmp/obs/obsidian --user-data-dir=/tmp/u3 --disable-gpu"
  voir "adaptée, sans bulle, X11" "/tmp/obs/obsidian --user-data-dir=/tmp/u4 --ozone-platform=x11"
fi
ok "l'îlot est revenu au repos" '[[ "$(Q "adaptateur etat")" == null ]]'
ok "désinstaller depuis le menu la retire du coffre" '[[ "$(U "osmium-store desinstaller-infos adapte-obsidian" | jq -r .genre)" == adaptee && "$(U "osmium-store desinstaller adapte-obsidian" | jq -r .ok)" == true && "$(U "osmium-adaptateur liste")" == "[]" ]]'
# Programme Windows ordinaire : double-clic → îlot → Wine installé, réglé → ouvert. sudo remplace la fenêtre de mot de passe.
printf '#!/bin/sh\nexec sudo -n "$@"\n' > /usr/local/bin/pkexec; chmod +x /usr/local/bin/pkexec; echo 'lea ALL=(ALL) NOPASSWD: ALL' > /etc/sudoers.d/lea
mkdir -p $H/Programmes; curl -fsSL -o $H/Programmes/putty.exe https://the.earth.li/~sgtatham/putty/latest/w64/putty.exe; chown -R lea: $H/Programmes
ok "double-clic sur un .exe : jamais Wine sans bulle" '[[ "$(U "xdg-mime query default $(U "xdg-mime query filetype $H/Programmes/putty.exe")")" == osmium-programme-windows.desktop ]]'
U "osmium-adaptateur demander $H/Programmes/putty.exe"; attendre 30 '[[ "$(E .phase)" == choix ]]'; sleep 2; photo 6-windows "$ILOT"; ok "l'îlot propose de l'installer" '[[ "$(E .avis)" == wine ]]'
(while [[ ! -e /tmp/fini ]]; do U "hyprctl clients" | grep -E "class:|title:"; sleep 0.4; done) > /tmp/fenetres.txt 2>/dev/null &
Q "adaptateur adapter" >/dev/null; sleep 20; photo 6-windows-travail "$ILOT"; attendre 900 '[[ "$(E .phase)" == fini || "$(E .phase)" == echec ]]'; echo "   $(E -c)"; ok "installé" '[[ "$(E .phase)" == fini ]]'
touch /tmp/fini; sort -u /tmp/fenetres.txt | sed 's/^/     vu :/' | head; ok "aucune fenêtre de Wine pendant la préparation" '! grep -qiE "wine|\.exe" /tmp/fenetres.txt'
ok "Wine posé : le double-clic n'a pas changé" '[[ "$(U "xdg-mime query default application/vnd.microsoft.portable-executable")" == osmium-programme-windows.desktop ]]'
sed -i 's/1600x900@60/1600x2000@60/' $H/.config/hypr/perso.lua; U "hyprctl reload" >/dev/null; sleep 4; Q "store page mes" >/dev/null; sleep 10; photo 6-windows-store; Q "store fermer" >/dev/null; sed -i 's/1600x2000@60/1600x900@60/' $H/.config/hypr/perso.lua; U "hyprctl reload" >/dev/null; sleep 3
Q "adaptateur ouvrir" >/dev/null; ok "PuTTY s'ouvre sur le bureau" 'attendre 60 "U \"hyprctl clients\" > /tmp/c.txt; grep -qi \"title:.*putty\" /tmp/c.txt"'; sleep 4; photo 6-windows-ouvert; photo 6-windows-dock "400,780 800x120"
grep -iE "class:|title:" /tmp/c.txt | sort -u | sed 's/^/    /'; Q "barre applis" | grep -iE "putty|exe" | sed 's/^/     dock : /'; ls -la $H/.local/share/osmium-adaptateur/win-putty-suite/ | tail -n +4; grep -E "^(Icon|StartupWMClass)" $H/.local/share/applications/adapte-win-putty-suite.desktop
ok "le dock montre PuTTY avec sa propre icône" 'Q "barre applis" | grep -qE "^adapte-win-putty-suite file://.*win-putty-suite/icone\.(ico|png)$"'
ok "le désinstaller la reconnaît" '[[ "$(U "osmium-store desinstaller-infos adapte-win-putty-suite" | jq -r .genre)" == adaptee ]]'
# Composants : un clic, plus jamais une commande à taper
K() { U "osmium-maj composants" | jq -r ".[]|select(.nom==\"$1\")|.present"; }
Q "store fermer" >/dev/null; echo "   $(U "osmium-maj composants" | jq -c "map({(.nom):.present})|add")"
Q "parametres page apropos" >/dev/null; sleep 4; Q "parametres defiler 99999" >/dev/null; sleep 2; photo 7-composants
ok "le masquage des captures n'est pas là au départ" '[[ "$(K captures)" == false ]]'
ok "sans mot de passe, rien n'est installé et c'est dit" 'mv /usr/local/bin/pkexec /tmp/pk; printf "#!/bin/sh\nexit 126\n" > /usr/local/bin/pkexec; chmod +x /usr/local/bin/pkexec; r=$(U "osmium-maj composant captures" 2>&1); mv /tmp/pk /usr/local/bin/pkexec; [[ "$r" == *"mot de passe non donné"* && "$(K captures)" == false ]]'
ok "installé d'un clic" 'U "osmium-maj composant captures" && [[ "$(K captures)" == true ]] && command -v tesseract >/dev/null'
mkdir /tmp/cla; mv /var/lib/clamav/* /tmp/cla/; Q "parametres page securite" >/dev/null; sleep 5; photo 7-antivirus
ok "base antivirus absente : le composant la retélécharge" '[[ "$(K antivirus)" == false ]] && U "osmium-maj composant antivirus" && [[ "$(K antivirus)" == true ]]'; [[ "$(K antivirus)" == true ]] || cp -a /tmp/cla/. /var/lib/clamav/
ok "un nom inventé est refusé, même en root" '! U "osmium-maj composant linux" >/dev/null 2>&1 && ! osmium-maj composant-root "captures --overwrite" >/dev/null 2>&1'
ok "la partie root refuse un compte ordinaire" '! U "osmium-maj composant-root captures" >/dev/null 2>&1'
for p in apropos securite telephone jeux bluetooth; do Q "parametres page $p" >/dev/null; sleep 3; done; Q "parametres fermer" >/dev/null
for p in vue regles windows analyste isolation; do Q "defender page $p" >/dev/null; sleep 3; [[ $p == analyste ]] && photo 7-analyste; done; Q "defender fermer" >/dev/null
for w in taches agenda mail maj; do Q "$w ouvrir" >/dev/null; sleep 3; Q "$w fermer" >/dev/null; done
Q "store page mes" >/dev/null; U "quickshell ipc call store fermer"; L=$(U 'quickshell log' 2>/dev/null | sed 's/\x1b\[[0-9;]*m//g')
grep -E 'Adapt|Store|shell.qml|Haut|PCompos|PMettre|Defender|Page[A-Z]|Mail|Agenda|Gestionnaire' <<<"$L" | grep -iE 'error|not a type|undefined|cannot' | sort | uniq -c | head -8
ok "aucune page ne renvoie au terminal" '! grep -rnE "phase[0-9][a-z]*_|pacman -S|[Ee]n root" /usr/share/osmiumos/quickshell --include=*.qml | grep -vE ":[0-9]+: *//"'
ok "interface sans erreur dans les nouveaux fichiers" '! grep -E "Adapt(er|ateur).qml|PCompos|PMettre|Defender[A-Za-z]*.qml|Page[A-Z][A-Za-z]*.qml|Store[A-Za-z]*.qml|Mail.qml|Agenda.qml|Gestionnaire" <<<"$L" | grep -qiE "error|undefined|cannot|not a type"'
for f in /tmp/sortie/*.jpg; do n=$(basename "$f" .jpg); i=0; base64 -w 3000 "$f" | while read -r m; do echo "IMG $n $i $m"; i=$((i+1)); done; done
[[ $R == 0 ]] && echo "TOUT EST BON" || echo "DES ESSAIS ONT ÉCHOUÉ"; exit $R
