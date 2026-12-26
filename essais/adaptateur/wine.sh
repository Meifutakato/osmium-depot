#!/usr/bin/env bash
# Étape 3 en vrai : de vrais programmes Windows, installés avec Wine réglé tout seul, chacun dans sa pièce.
set -uo pipefail
R=0; T=$(mktemp -d); chmod 755 "$T"; cd "$T"
ok() { if eval "$2"; then echo "✓ $1"; else echo "✗ $1"; R=1; fi; }
lien() { curl -fsSL ${GH_TOKEN:+-H "Authorization: Bearer $GH_TOKEN"} "https://api.github.com/repos/$1/releases/latest" | jq -r '.assets[].browser_download_url' | grep -E "$2" | head -1; }
useradd -m lea; install -d -o lea -g lea -m 700 /run/user/$(id -u lea)
printf '#!/bin/sh\necho "{\\"fin\\":true}"\n' > /usr/local/bin/faux-defender
# La fenêtre de mot de passe est remplacée par sudo : c'est la seule chose simulée
printf '#!/bin/sh\nexec sudo -n "$@"\n' > /usr/local/bin/pkexec; chmod +x /usr/local/bin/*; echo 'lea ALL=(ALL) NOPASSWD: ALL' > /etc/sudoers.d/lea
L() { runuser -u lea -- env HOME=/home/lea DISPLAY=:9 LANG=C.UTF-8 XDG_RUNTIME_DIR=/run/user/$(id -u lea) PATH=/usr/local/bin:/usr/bin OSMIUM_ADAPTATEUR_DEFENDER=faux-defender "$@"; }
X() { DISPLAY=:9 xdotool "$@" 2>/dev/null; }
Xvfb :9 -screen 0 1280x800x24 -nolisten tcp >/dev/null 2>&1 & sleep 2; DISPLAY=:9 openbox >/dev/null 2>&1 & sleep 1
photo() { DISPLAY=:9 import -window root $1.jpg; local k=0; base64 -w 3000 $1.jpg | while read -r m; do echo "IMG $1 $k $m"; k=$((k+1)); done; }
titres() { X search --onlyvisible --name '.' getwindowname %@ | sort -u | tr '\n' '|' | cut -c1-120; }
dit() { L osmium-adaptateur liste | jq -r ".[]|select(.id==\"$1\")|$2"; }
suivre_fenetres() {  # valide chaque page avec Entrée, et ferme le programme s'il s'ouvre à la fin
  local i t; for i in $(seq 150); do sleep 3; kill -0 $1 2>/dev/null || return 0; t=$(titres); [[ "$t" != "${vu:-}" ]] && echo "     fenêtres : $t"; vu=$t
    [[ $i == 8 ]] && photo "$2"
    if [[ -n "${3:-}" ]] && X search --onlyvisible --name "$3" >/dev/null; then for w in $(X search --onlyvisible --name "$3"); do X windowclose $w; done; continue; fi
    for w in $(X search --onlyvisible --name '.'); do X windowactivate --sync $w; sleep 0.3; X key Return; [[ "$2" == *setup* ]] && X key alt+i; break; done; done; return 1; }
installe() {  # nom lisible, fichier, id attendu, titre du programme
  echo "=== $1"; [[ -s "$2" ]] || { echo "— téléchargement impossible, pas essayé"; return 1; }; L osmium-adaptateur convertir "$PWD/$2" > $3.txt 2>&1 & local p=$!; suivre_fenetres $p "$3-pose" "$4" || { echo "     toujours en cours"; pkill -u lea bwrap; }
  wait $p; local s=$?; sed 's/^/     /' $3.txt | cut -c1-200; ok "$1 : installé" "[[ $s == 0 && -n \"$(dit $3 .programme)\" ]]"; echo "     $(L osmium-adaptateur liste | jq -c ".[]|select(.id==\"$3\")|{nom,version,programme,manquants}")"; }
ouvre() {  # id, titre attendu
  L osmium-adaptateur ouvrir $1 > $1.log 2>&1 & local i; for i in $(seq 45); do sleep 1; X search --onlyvisible --name "$2" >/dev/null && break; done; sleep 4; photo "$1"
  ok "$1 s'ouvre depuis le menu ($(titres))" "X search --onlyvisible --name '$2' >/dev/null"; [[ "${3:-}" == garder ]] || { pkill -u lea bwrap; sleep 2; }; }
PT=https://the.earth.li/~sgtatham/putty/latest/w64
curl -fsSL -o putty.exe $PT/putty.exe; curl -fsSL -o puttysetup.msi "$PT/$(curl -fsSL $PT/ | grep -oE 'putty-64bit-[0-9.]+-installer\.msi' | head -1)"
curl -fsSL -o npp.exe "$(lien notepad-plus-plus/notepad-plus-plus 'Installer\.x64\.exe$')"; curl -fsSL -o sharex.zip "$(lien ShareX/ShareX 'portable-x64\.zip$')"
curl -fsSL -o keepassxc.zip "$(lien keepassxreboot/keepassxc '[Ww]in.*\.zip$')"; curl -fsSL -o gif.zip "$(lien NickeManarin/ScreenToGif '[Ll]ight.*x64\.zip$')"; chmod 644 *; ls -la | awk 'NR>3{print "     "$5,$9}'
fenetres_wine() { grep -qx "Wine" /tmp/titres-$1.txt; }; suivre_titres() { (while [[ ! -e /tmp/arret-$1 ]]; do X search --onlyvisible --name '.' getwindowname %@; sleep 0.2; done) > /tmp/titres-$1.txt 2>/dev/null & }
suivre_titres pose
installe "PuTTY, un simple .exe" putty.exe win-putty-suite ""; ok "Wine est arrivé tout seul" 'pacman -Q wine wine-mono wine-gecko winetricks'
echo "     taille : modèle $(du -sh /home/lea/Windows/modele | cut -f1), pièce $(du -sh /home/lea/Windows/applis/win-putty-suite | cut -f1)"
ouvre win-putty-suite 'PuTTY Configuration' garder
installe "Notepad++, un installateur" npp.exe win-notepad 'Notepad\+\+$'
ouvre win-notepad 'Notepad\+\+'
touch /tmp/arret-pose; ok "aucune fenêtre de Wine pendant les préparations" '! fenetres_wine pose'
# Comme après une mise à jour de Wine : le « C: » est refait avant l'ouverture, sans fenêtre
TS=/home/lea/Windows/applis/win-notepad/prefixe/.update-timestamp; BON=$(cat $TS); echo 1 > $TS; sleep 1; suivre_titres maj; ouvre win-notepad 'Notepad\+\+'; touch /tmp/arret-maj
ok "Wine mis à jour : le programme s'ouvre, sans fenêtre de Wine" '! fenetres_wine maj && [[ "$(cat $TS)" == "$BON" ]]'
for i in $(sed -n 's/^Icon=//p' /home/lea/.local/share/applications/adapte-win-*.desktop); do identify "$i" 2>&1 | head -1 | cut -c1-160; done
ok "chaque programme a son icône" '! grep -L "^Icon=/" /home/lea/.local/share/applications/adapte-win-*.desktop | grep -q .'
installe "PuTTY, un .msi" puttysetup.msi win-puttysetup ""
installe "KeePassXC, un .zip" keepassxc.zip win-keepassxc "" && ouvre win-keepassxc KeePassXC
installe "ShareX, .NET, un .zip" sharex.zip win-sharex ""; ouvre win-sharex ShareX
[[ -s gif.zip ]] && { installe "ScreenToGif, .NET récent à ajouter" gif.zip win-gif ""; grep -q "Composant de Microsoft : dotnet" win-gif.txt && echo "✓ .NET récent repéré et ajouté" || { echo "✗ .NET récent repéré"; R=1; }; ouvre win-gif '^(ScreenToGif( .*)?|Start.*)$'; }
echo "=== la bulle"; P=/home/lea/Windows/applis; touch /home/lea/secret.txt; chown lea /home/lea/secret.txt
I=$(ls $P | head -1); ok "un programme ne voit ni tes fichiers, ni les autres pièces" '! L osmium-cloison wine --piece $I cmd /c "dir Z:\\home\\lea & dir Z:\\home\\lea\\Windows\\applis" 2>/dev/null | tee vus.txt | grep -qiE "secret|win-[a-z]+" || { grep -c "win-" vus.txt | grep -qx 1; }'; grep -iE 'secret|win-|DIR' vus.txt | tr -d '\r' | sed 's/^/     /' | head
E1=$(dit win-putty-suite .programme); mv "$P/win-putty-suite/prefixe/$E1" /tmp/p.exe; ln -s /home/lea/secret.txt "$P/win-putty-suite/prefixe/$E1"
ok "un lien vers tes fichiers est refusé" '[[ "$(L osmium-cloison wine --piece win-putty-suite "$P/win-putty-suite/prefixe/$E1" 2>&1)" == *"hors de sa pièce"* ]]'
echo "=== retirer"; L osmium-adaptateur retirer win-putty-suite; ok "la pièce et le menu sont vides, les autres restent" '[[ ! -e $P/win-putty-suite && ! -e /home/lea/.local/share/applications/adapte-win-putty-suite.desktop && -d $P/win-notepad ]]'
ok "le lanceur de Wine sans bulle est masqué" 'grep -q Hidden=true /home/lea/.local/share/applications/wine.desktop'
[[ $R == 0 ]] && echo "TOUT EST BON" || echo "DES ESSAIS ONT ÉCHOUÉ"; exit $R
