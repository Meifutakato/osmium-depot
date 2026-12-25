#!/usr/bin/env bash
# Étape 2 en vrai : le paquet installé, un compte ordinaire, de vraies applis Windows et macOS converties puis ouvertes.
set -uo pipefail
R=0; T=$(mktemp -d); chmod 755 "$T"; cd "$T"
ok() { if eval "$2"; then echo "✓ $1"; else echo "✗ $1"; R=1; fi; }
lien() { curl -fsSL ${GH_TOKEN:+-H "Authorization: Bearer $GH_TOKEN"} "https://api.github.com/repos/$1/releases/latest" | jq -r '.assets[].browser_download_url' | grep -E "$2" | head -1; }
[[ $(wc -c < /etc/machine-id) == 33 ]] || tr -d '\n-' < /proc/sys/kernel/random/uuid | sed 's/$/\n/' > /etc/machine-id
useradd -m lea; useradd -m tom; install -d -o lea -g lea -m 700 /run/user/$(id -u lea)
printf '#!/bin/sh\necho "{\\"fin\\":true}"\n' > /usr/local/bin/faux-defender; chmod +x /usr/local/bin/faux-defender
L() { runuser -u lea -- env HOME=/home/lea DISPLAY=:9 LANG=C.UTF-8 PATH=/usr/bin:/usr/local/bin OSMIUM_ADAPTATEUR_DEFENDER="${DEF:-faux-defender}" "$@"; }
C=/usr/lib/osmium-adaptateur/coffre
ouvrir() {  # id : vraiment ouverte ? une fenêtre à elle, et une image qui n'est pas vide
  Xvfb :9 -screen 0 1280x800x24 -nolisten tcp >/dev/null 2>&1 & local x=$!; sleep 2
  L $C lancer $1 > $1.log 2>&1 & sleep 30
  local f coul; f=$(DISPLAY=:9 xdotool search --onlyvisible --name '.' getwindowname %@ 2>/dev/null | tr '\n' ',' | cut -c1-80)
  DISPLAY=:9 import -window root $1.jpg; coul=$(magick $1.jpg -colorspace gray -resize 320x200 -format '%k %[fx:standard_deviation]' info:)
  ok "$1 s'ouvre (fenêtres : ${f:-aucune} ; couleurs, contraste : $coul)" '[[ -n "$f" ]] && awk "{exit !(\$1>40 && \$2>0.02)}" <<<"$coul"'
  grep -vE 'dbus|bus\.cc|gpu|vaapi|GLX|viz|^$' $1.log | cut -c1-230 | sort -u | head -${2:-6} | sed 's/^/     journal : /'
  local k=0; base64 -w 3000 $1.jpg | while read -r m; do echo "IMG $1$3 $k $m"; k=$((k+1)); done
  pkill -u lea; sleep 1; kill $x 2>/dev/null; wait 2>/dev/null
}
O=obsidianmd/obsidian-releases
curl -fsSL -o obsidian.exe "$(lien $O '/Obsidian-[0-9.]+\.exe$')"; curl -fsSL -o obsidian.dmg "$(lien $O '\.dmg$')"; curl -fsSL -o joplin.exe "$(lien laurent22/joplin '/Joplin-Setup-[0-9.]+\.exe$')"; chmod 644 *
echo "=== refus"
ok "sans Osmium Defender, rien n'est installé" '! DEF=absent L osmium-adaptateur convertir obsidian.exe >/dev/null 2>&1'
ok "une appli Windows classique n'est pas « convertie »" 'curl -fsSL -o putty.exe https://the.earth.li/~sgtatham/putty/latest/w64/putty.exe && ! L osmium-adaptateur convertir putty.exe >/dev/null 2>&1'
echo "=== Obsidian pour Windows"; S=$(sha256sum obsidian.exe)
ok "convertie" 'L osmium-adaptateur convertir "$PWD/obsidian.exe" 2>&1 | sed "s/^/     /"; [[ ${PIPESTATUS[0]} == 0 ]]'
ok "fichier de départ intact" '[[ "$S" == "$(sha256sum obsidian.exe)" ]]'
ouvrir obsidian 6 ""
echo "=== le coffre"; M=/home/lea; U=$(id -u lea); V=/var/lib/osmium-adaptateur
ok "Léa ne peut ni voir ni copier l'appli" '! L ls $V >/dev/null 2>&1 && ! L ls $V/$U/obsidian >/dev/null 2>&1 && ! L cp -r $V/$U/obsidian /tmp/x 2>/dev/null'
ok "aucun morceau de l'appli dans ses fichiers" '[[ -z "$(find $M \( -name "*.asar" -o -name "travail-*" \))" ]]'
ok "le coffre ne sait pas exporter" '! L $C exporter obsidian >/dev/null 2>&1 && ! L $C copier obsidian /tmp >/dev/null 2>&1'
ok "un autre compte n'y a pas accès" '! runuser -u tom -- $C lancer obsidian >/dev/null 2>&1 && [[ "$(runuser -u tom -- $C liste)" == "[]" ]]'
ok "les fichiers de l'appli gardent le groupe de Léa" '[[ -z "$(find $M ! -group lea)" ]] || { find $M ! -group lea | head -3; false; }'
ok "dans le menu, avec une icône" 'grep -q "^Exec=$C lancer obsidian$" $M/.local/share/applications/adapte-obsidian.desktop && [[ -s "$(sed -n s/^Icon=//p $M/.local/share/applications/adapte-obsidian.desktop)" ]]'
cp /etc/machine-id mid; echo 0123456789abcdef0123456789abcdef > /etc/machine-id
ok "coffre recopié sur un autre PC : refus" '[[ "$(L $C lancer obsidian 2>&1)" == *"autre PC"* ]]'; cat mid > /etc/machine-id
echo "=== Obsidian pour Mac (remplace la première)"
ok "convertie" 'L osmium-adaptateur convertir "$PWD/obsidian.dmg" 2>&1 | sed "s/^/     /"; [[ ${PIPESTATUS[0]} == 0 ]]'
ouvrir obsidian 6 -mac
echo "=== Joplin pour Windows"
ok "convertie" 'L osmium-adaptateur convertir "$PWD/joplin.exe" 2>&1 | sed "s/^/     /"; [[ ${PIPESTATUS[0]} == 0 ]]'
ouvrir joplin 25 ""
echo "=== mises à jour"
ancienne() { curl -fsSL ${GH_TOKEN:+-H "Authorization: Bearer $GH_TOKEN"} "https://api.github.com/repos/$1/releases?per_page=30" | jq -r '[.[]|select(.prerelease|not)|.assets[].browser_download_url]|.[]' | grep -E "$2" | sort -uV | tail -2 | head -1; }
dit() { L osmium-adaptateur liste | jq -r ".[]|select(.id==\"$1\")|$2"; }
for x in "obsidian obsidianmd/obsidian-releases /Obsidian-[0-9.]+\.exe$" "joplin laurent22/joplin /Joplin-Setup-[0-9.]+\.exe$"; do set -- $x; ap=$1 dep=$2 motif=$3
  f=$(ancienne $dep "$motif"); [[ -n "$f" ]] && curl -fsSL -o ancien-$ap.exe "$f" && chmod 644 ancien-$ap.exe || { echo "— $ap : pas d'ancienne version trouvée"; continue; }
  L osmium-adaptateur retirer $ap >/dev/null 2>&1
  ok "$ap : ancienne version adaptée ($(basename "$f"))" 'L osmium-adaptateur convertir "$PWD/ancien-$ap.exe" >/tmp/a.txt 2>&1 || { tail -3 /tmp/a.txt; false; }'; grep -i "pas ouverte" /tmp/a.txt
  v0=$(dit $ap .version); echo "   source : $(dit $ap .source)"
  L osmium-adaptateur verifier --frais; ok "$ap : nouvelle version vue ($v0 → $(dit $ap .nouvelleVersion))" '[[ "$(dit $ap .maj)" == true ]]'
  ok "$ap : mise à jour" 'L osmium-adaptateur maj $ap 2>&1 | sed "s/^/     /"; [[ ${PIPESTATUS[0]} == 0 && "$(dit $ap .version)" != "$v0" && "$(dit $ap .avant)" == "$v0" ]]'
done
ouvrir joplin 3 -maj
cp -r $V/$U/joplin casse; jq -c '.version="99.0"' casse/info.json > i.json && mv i.json casse/info.json; printf '#!/bin/sh\nsleep 1\n' > casse/app/joplin; chmod -R a+rX casse; chmod +x casse/app/joplin; vj=$(dit joplin .version)
ok "une nouvelle version qui ne s'ouvre pas est refusée, l'ancienne reste" '[[ "$(L $C mettre-a-jour "$PWD/casse" 2>&1)" == *"ne s'"'"'ouvre pas"* && "$(dit joplin .version)" == "$vj" ]]'
ok "revenir à la version d'avant" 'L osmium-adaptateur revenir joplin && [[ "$(dit joplin .version)" != "$vj" && "$(dit joplin .refusee)" == "$vj" && "$(dit joplin .maj)" == false ]]'
ok "deux adaptations en même temps : chacune son tour" 'L osmium-adaptateur convertir "$PWD/ancien-obsidian.exe" >/tmp/p1 2>&1 & p1=$!; L osmium-adaptateur convertir "$PWD/ancien-joplin.exe" >/tmp/p2 2>&1; r=$?; wait $p1 && [[ $r == 0 && "$(L osmium-adaptateur liste | jq length)" == 2 ]]'
ok "suivi coupé : plus de recherche" 'L osmium-adaptateur suivre obsidian non && [[ "$(dit obsidian .suivi)" == false ]]'
echo "=== retirer"
L osmium-adaptateur liste | cut -c1-600 | sed 's/^/     /'
ok "retirée du coffre et du menu, ses données restent" 'L osmium-adaptateur retirer obsidian >/dev/null && [[ ! -e $V/$U/obsidian && ! -e $M/.local/share/applications/adapte-obsidian.desktop && -d $M/.local/share/osmium-adaptateur/obsidian/maison ]]'
[[ $R == 0 ]] && echo "TOUT EST BON" || echo "DES ESSAIS ONT ÉCHOUÉ"; exit $R
