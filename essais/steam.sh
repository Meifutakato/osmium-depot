#!/usr/bin/env bash
# Steam en vrai, dans sa bulle : il arrive par les paquets, garde les jeux déjà là, et s'ouvre jusqu'à l'écran de connexion.
set -uo pipefail
R=0; ok() { if eval "$2"; then echo "✓ $1"; else echo "✗ $1"; R=1; fi; }
[[ $(wc -c < /etc/machine-id) == 33 ]] || tr -d '\n-' < /proc/sys/kernel/random/uuid | sed 's/$/\n/' > /etc/machine-id
cd "$(mktemp -d)"; useradd -m lea; H=/home/lea; RUN=/run/user/$(id -u lea); install -d -o lea -g lea -m 700 $RUN
L() { runuser -u lea -- env HOME=$H DISPLAY=:9 LANG=C.UTF-8 XDG_RUNTIME_DIR=$RUN LIBGL_ALWAYS_SOFTWARE=1 PATH=/usr/local/bin:/usr/bin "$@"; }
X() { DISPLAY=:9 xdotool "$@" 2>/dev/null; }
photo() { DISPLAY=:9 import -window root $1.jpg; local k=0; base64 -w 3000 $1.jpg | while read -r m; do echo "IMG $1 $k $m"; k=$((k+1)); done; }
titres() { X search --onlyvisible --name '.' getwindowname %@ | sort -u | tr '\n' '|' | cut -c1-120; }
B=/usr/local/share/applications/steam.desktop
echo "=== avec les paquets"
ok "sans Steam, aucun lanceur" '[[ ! -e $B && ! -e /usr/local/bin/steam ]]'
printf '\n[multilib]\nInclude = /etc/pacman.d/mirrorlist\n' >> /etc/pacman.conf
pacman -Syu --noconfirm --needed mesa lib32-mesa vulkan-swrast lib32-vulkan-swrast >/dev/null 2>&1; pacman -S --noconfirm --needed steam > p.txt 2>&1 || tail -5 p.txt
grep -i "bulle" p.txt; ok "installer Steam pose le lanceur isolé" 'grep -q "^Exec=osmium-cloison steam" $B && ! grep -qE "^Exec=(/usr/bin/)?steam" $B && [[ "$(L sh -c "command -v steam")" == /usr/local/bin/steam ]]'
ok "les liens steam:// aussi" '[[ "$(L xdg-mime query default x-scheme-handler/steam)" == steam.desktop ]]'
ok "Osmium Defender le voit isolé" '[[ "$(L osmium-cloison json | jq .steamIsole)" == true ]]'
echo "=== des jeux déjà là, sans bulle"
S=$H/.local/share/Steam/steamapps; mkdir -p $S $H/.steam $H/Documents $H/Games/Steam/steamapps; echo secret > $H/Documents/secret.txt
acf() { printf '"AppState"\n{\n\t"appid"\t\t"%s"\n\t"name"\t\t"%s"\n\t"StateFlags"\t\t"4"\n}\n' "$2" "$3" > "$1/appmanifest_$2.acf"; }
acf $S 570 "Jeu un"; acf $H/Games/Steam/steamapps 620 "Jeu deux"
printf '"libraryfolders"\n{\n\t"0"\n\t{\n\t\t"path"\t\t"%s"\n\t}\n\t"1"\n\t{\n\t\t"path"\t\t"%s"\n\t}\n\t"2"\n\t{\n\t\t"path"\t\t"%s"\n\t}\n}\n' $H/.local/share/Steam $H/Games/Steam $H/Documents > $S/libraryfolders.vdf
chown -R lea: $H
jeux() { L osmium-jeux etat 2>/dev/null; }
ok "l'écran de jeux voit les deux" '[[ "$(jeux)" == *"Jeu un"* && "$(jeux)" == *"Jeu deux"* ]]'
echo "=== le vrai Steam"
Xvfb :9 -screen 0 1280x800x24 -nolisten tcp >/dev/null 2>&1 & sleep 2; DISPLAY=:9 openbox >/dev/null 2>&1 & sleep 1
(L steam > steam.log 2>&1; echo "code $? après $((SECONDS)) s" >> steam.log) & t0=$SECONDS; vu=""
for i in $(seq 240); do sleep 3; t=$(titres); [[ "$t" != "$vu" ]] && echo "     fenêtres ($((SECONDS-t0)) s) : $t"; vu=$t; X search --onlyvisible --class steamwebhelper >/dev/null && break; pgrep -u lea bwrap >/dev/null || break; [[ $i == 20 ]] && photo steam-debut; done; sleep 25
photo steam-ouvert; C=$(magick steam-ouvert.jpg -colorspace gray -resize 320x200 -format '%k %[fx:standard_deviation]' info:)
w=$(X search --onlyvisible --class '.' | while read -r i; do X getwindowgeometry --shell $i | grep -E 'WIDTH|HEIGHT' | cut -d= -f2 | paste -sd x; done | sort -u | tr '\n' ' '); echo "     fenêtres : $w · image : $C"
ok "Steam s'ouvre jusqu'à la connexion, dans sa bulle" 'awk "{exit !(\$1>60 && \$2>0.05)}" <<<"$C" && pgrep -u lea steamwebhelper >/dev/null'; tail -5 steam.log | cut -c1-200 | sed 's/^/     journal : /'
ok "les jeux ont suivi, rien ne reste dehors" '[[ ! -e $H/.local/share/Steam && ! -e $H/.steam && -f $H/Jeux/Steam-maison/.local/share/Steam/steamapps/appmanifest_570.acf ]]'
ok "l'écran de jeux voit toujours les deux" '[[ "$(jeux)" == *"Jeu un"* && "$(jeux)" == *"Jeu deux"* ]]'
P=$(pgrep -u lea -x steam | head -1); echo "     Steam voit : $(ls -A /proc/$P/root$H | tr '\n' ' ')"
ok "Steam ne voit pas tes documents" '[[ -n "$P" && ! -e /proc/$P/root$H/Documents && -d /proc/$P/root$H/Games/Steam/steamapps ]]'
ok "ni les autres programmes" '! ls /proc/$P/root/proc | grep -qx "$(pgrep Xvfb | head -1)" || [[ $(ls /proc/$P/root/proc | grep -c "^[0-9]") -lt $(ls /proc | grep -c "^[0-9]") ]]'
D=$H/Jeux/Steam-maison/.local/share/Steam; for f in $D/logs/{console-linux,bootstrap_log,stderr,webhelper-linux}.txt; do [[ -s $f ]] && { echo "     -- $(basename $f)"; tail -${N:-25} $f | cut -c1-200 | sed 's/^/     /'; }; done
echo "     processus : $(ps -u lea -o comm= | sort | uniq -c | tr -s ' \n' ' ')"; ls $D/steamapps | sed 's/^/     steamapps : /'; tr -d '\n\t' < $D/steamapps/libraryfolders.vdf | cut -c1-400 | sed 's/^/     /'; echo
echo "=== un clic de plus"
n=$(pgrep -u lea -c bwrap)
timeout 20 runuser -u lea -- env HOME=$H PATH=/usr/local/bin:/usr/bin steam steam://open/games; r=$?; sleep 8; grep cloison steam.log | sed 's/^/     /'; echo "     code $r, bulles $n → $(pgrep -u lea -c bwrap)"
ok "la demande arrive au Steam déjà ouvert, sans en ouvrir un autre" '[[ $r == 0 && $(grep -c "transmise à Steam : steam://open/games (exit status: 0)" steam.log) == 1 && $(pgrep -u lea -x steam -c) -ge 1 && $(pgrep -u lea -c bwrap) -le $((n+2)) ]]'
rm $H/Jeux/Steam-maison/.osmium-demandes; echo intact > $H/Documents/cible; ln -s $H/Documents/cible $H/Jeux/Steam-maison/.osmium-demandes
L steam steam://open/games; ok "un lien piégé par un jeu n'est pas suivi" '[[ "$(cat $H/Documents/cible)" == intact ]]'
pkill -u lea bwrap; sleep 3; ok "fermer la bulle ferme tout" '! pgrep -u lea -x steam >/dev/null'
echo "=== ce que voit un jeu"; L osmium-cloison verifier > v.txt 2>&1; sed -n '/Steam et ses jeux/,$p' v.txt | sed 's/^/     /'; ok "le faux dossier de jeux (Documents) est refusé" '! sed -n "/Steam et ses jeux/,\$p" v.txt | grep -q "Documents"'
echo "=== un lanceur à toi, et le retrait"
ok "retirer osmium-cloison rend Steam normal, le remettre l'isole" 'pacman -Rdd --noconfirm osmium-cloison >/dev/null 2>&1; [[ ! -e $B && ! -e /usr/local/bin/steam ]] && pacman -U --noconfirm /paquets/osmium-cloison-*.pkg.tar.zst >/dev/null 2>&1; grep -q "osmium-cloison steam" $B'
echo "# à moi" > /usr/local/bin/steam; /usr/lib/osmium-cloison/steam-isole; ok "un fichier à toi n'est pas remplacé" '[[ "$(cat /usr/local/bin/steam)" == "# à moi" ]]'; rm /usr/local/bin/steam
ok "désinstaller Steam retire le lanceur" 'pacman -Rns --noconfirm steam >/dev/null 2>&1; [[ ! -e $B ]]'
[[ $R == 0 ]] && echo "TOUT EST BON" || echo "DES ESSAIS ONT ÉCHOUÉ"; exit $R
