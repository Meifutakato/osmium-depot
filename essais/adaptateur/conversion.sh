#!/usr/bin/env bash
# Faisabilité de l'étape 2 : prendre une appli Electron pour Windows ou macOS, garder son code tel quel,
# lui donner le moteur Electron de Linux (même version), et regarder si elle s'ouvre. Rien n'est gardé ni publié.
set -uo pipefail
R=0; T=$(mktemp -d); cd "$T"
api() { curl -fsSL ${GH_TOKEN:+-H "Authorization: Bearer $GH_TOKEN"} "https://api.github.com/repos/$1/releases/latest"; }
lien() { api "$1" | jq -r '.assets[].browser_download_url' | grep -E "$2" | head -1; }
Xvfb :9 -screen 0 1280x800x24 >/dev/null 2>&1 & export DISPLAY=:9; sleep 2
moteur() {  # version → dossier, vérifié avec l'empreinte publiée
  [[ -x m/$1/electron ]] && return; local b=https://github.com/electron/electron/releases/download/v$1 z=electron-v$1-linux-x64.zip
  curl -fsSL -o $z $b/$z && curl -fsSL $b/SHASUMS256.txt | grep " \*$z\$" | sha256sum -c --quiet && mkdir -p m/$1 && bsdtar -xf $z -C m/$1 && rm $z
}
convertir() {  # nom, dossier « resources » d'origine, fichier où lire la version du moteur
  local nom=$1 res=$2 v; v=$(strings -n 8 "$3" | grep -oE 'Electron/[0-9]+\.[0-9]+\.[0-9]+' | head -1 | cut -d/ -f2)
  echo "   $nom : moteur Electron ${v:-inconnu}"; [[ -n "$v" ]] && moteur "$v" || { echo "✗ $nom : moteur Linux introuvable"; R=1; return; }
  cp -r m/$v c-$nom; rm -f c-$nom/resources/default_app.asar; cp -r "$res"/. c-$nom/resources/
  find c-$nom/resources -name '*.node' -o -name '*.dll' -o -name '*.exe' -o -name '*.dylib' | sed 's|.*/resources/|     morceau Windows ou Mac : |' | head -8
  chown -R essai: c-$nom; local d=/home/essai/$nom p=$((9300+RANDOM%500))
  runuser -u essai -- env HOME=/home/essai timeout 60 c-$nom/electron --no-sandbox --disable-gpu --user-data-dir=$d --remote-debugging-port=$p > $nom.log 2>&1 &
  local pages="" i; for i in $(seq 25); do sleep 1; pages=$(curl -fs http://127.0.0.1:$p/json | jq -r '.[]|select(.type=="page")|.title+" | "+.url' 2>/dev/null); [[ -n "$pages" ]] && break; done; sleep 10
  pages=$(curl -fs http://127.0.0.1:$p/json | jq -r '.[]|select(.type=="page")|.title+" | "+.url' 2>/dev/null | cut -c1-120)
  import -window root $nom.jpg; [[ -n "$pages" ]] && echo "✓ $nom : s'ouvre sous Linux ($pages)" || { echo "✗ $nom : ne s'ouvre pas"; R=1; }
  grep -iE 'error|cannot|invalid ELF' $nom.log | grep -viE 'dbus|gpu|vaapi|gcm|ssl' | cut -c1-170 | sort -u | head -6 | sed 's/^/     journal : /'
  echo "     mise à jour : $(cat c-$nom/resources/app-update.yml 2>/dev/null | tr '\n' ' ' | cut -c1-150)"
  local k=0; base64 -w 3000 $nom.jpg | while read -r m; do echo "IMG $nom $k $m"; k=$((k+1)); done
  wait %2 2>/dev/null; pkill -u essai; sleep 1
}
useradd -m essai; chmod 755 "$T"
O=obsidianmd/obsidian-releases
curl -fsSL -o w.exe "$(lien $O '/Obsidian-[0-9.]+\.exe$')" && 7z x -y -ow w.exe '$PLUGINSDIR/app-64.7z' >/dev/null && 7z x -y -owin 'w/$PLUGINSDIR/app-64.7z' >/dev/null
convertir obsidian-windows win/resources win/Obsidian.exe
curl -fsSL -o m.dmg "$(lien $O '\.dmg$')" && 7z x -y -omac m.dmg >/dev/null 2>&1
A=$(find mac -maxdepth 3 -name Obsidian.app | head -1); convertir obsidian-mac "$A/Contents/Resources" "$(find "$A/Contents/Frameworks/Electron Framework.framework" -type f -name 'Electron Framework' | head -1)"
rm -rf w* mac m.dmg
curl -fsSL -o j.exe "$(lien laurent22/joplin '/Joplin-Setup-[0-9.]+\.exe$')" && 7z x -y -oj j.exe '$PLUGINSDIR/app-64.7z' >/dev/null && 7z x -y -ojop 'j/$PLUGINSDIR/app-64.7z' >/dev/null
[[ -d jop ]] && convertir joplin-windows jop/resources jop/Joplin.exe
# Où trouver les mises à jour des autres logiciels Windows : catalogue public winget
echo "   winget, Notepad++ : $(curl -fsSL ${GH_TOKEN:+-H "Authorization: Bearer $GH_TOKEN"} https://api.github.com/repos/microsoft/winget-pkgs/contents/manifests/n/Notepad%2B%2B/Notepad%2B%2B | jq -r '.[].name' | sort -V | tail -2 | tr '\n' ' ')"
echo FINI; exit $R
