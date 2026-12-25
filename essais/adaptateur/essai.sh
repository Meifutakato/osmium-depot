#!/usr/bin/env bash
# Osmium Adaptateur sur de vraies applis, prises chez leurs éditeurs. Elles sont lues, jamais lancées.
set -uo pipefail
R=0; T=$(mktemp -d); cd "$T"; mkdir f
gh_lien() { curl -fsSL ${GH_TOKEN:+-H "Authorization: Bearer $GH_TOKEN"} "https://api.github.com/repos/$1/releases/latest" | jq -r '.assets[].browser_download_url' | grep -E "$2" | head -1; }
vrai() {  # réponse attendue, nom du fichier, lien
  if [[ -z "$3" ]] || ! curl -fsSL --max-time 240 -o "f/$2" "$3"; then echo "— $2 : téléchargement impossible, pas essayé"; return; fi
  local s0 j; s0=$(sha256sum < "f/$2"); j=$(osmium-adaptateur analyser "f/$2" --json) || { echo "✗ $2 : l'analyse a échoué"; R=1; return; }
  if jq -e --arg a "$1" '.avis==$a' <<<"$j" >/dev/null && [[ "$s0" == "$(sha256sum < "f/$2")" ]]; then echo -n "✓ "; else echo -n "✗ (attendu : $1) "; R=1; fi
  echo "$2 ($(du -h "f/$2" | cut -f1))"; osmium-adaptateur analyser "f/$2" | sed 's/^/     /'
}
for d in ShareX/ShareX icsharpcode/ILSpy keepassxreboot/keepassxc; do echo "     ($d : $(curl -fsSL ${GH_TOKEN:+-H "Authorization: Bearer $GH_TOKEN"} https://api.github.com/repos/$d/releases/latest | jq -r '.assets[].name' | tr '\n' ' ' | cut -c1-260))"; done
VS=https://update.code.visualstudio.com/latest; PT=https://the.earth.li/~sgtatham/putty/latest
vrai convertible Obsidian.exe "$(gh_lien obsidianmd/obsidian-releases '/Obsidian-[0-9.]+\.exe$')"
vrai convertible vscode-windows.zip $VS/win32-x64-archive/stable
vrai convertible vscode-mac.zip $VS/darwin-universal/stable
vrai convertible plantuml.jar "$(gh_lien plantuml/plantuml '/plantuml\.jar$')"
vrai wine notepadpp.exe "$(gh_lien notepad-plus-plus/notepad-plus-plus 'Installer\.x64\.exe$')"
vrai wine putty.exe $PT/w64/putty.exe
vrai wine putty.msi "$PT/w64/$(curl -fsSL $PT/w64/ | grep -oE 'putty-64bit-[0-9.]+-installer\.msi' | head -1)"
vrai wine sharex.exe "$(gh_lien ShareX/ShareX 'setup\.exe$')"
vrai wine yt-dlp.exe "$(gh_lien yt-dlp/yt-dlp '/yt-dlp\.exe$')"
vrai wine ilspy.zip "$(gh_lien icsharpcode/ILSpy 'binaries.*\.zip$')"
vrai wine keepassxc.zip "$(gh_lien keepassxreboot/keepassxc 'Win64\.zip$')"
vrai impossible putty-arm.exe $PT/wa64/putty.exe
vrai impossible iterm.zip https://iterm2.com/downloads/stable/latest
vrai impossible rectangle.dmg "$(gh_lien rxhanson/Rectangle '\.dmg$')"
vrai convertible obsidian.dmg "$(gh_lien obsidianmd/obsidian-releases '\.dmg$')"
vrai linux obsidian.AppImage "$(gh_lien obsidianmd/obsidian-releases '/Obsidian-[0-9.]+\.AppImage$')"
# Les mêmes, une fois décompressées : le dossier et son .exe disent la même chose
if [[ -f f/vscode-windows.zip ]]; then mkdir d; bsdtar -xf f/vscode-windows.zip -C d
  for c in d d/Code.exe; do j=$(osmium-adaptateur analyser $c --json); [[ $(jq -r .avis <<<"$j") == convertible ]] && echo "✓ VS Code décompressé ($c)" || { echo "✗ VS Code décompressé ($c)"; R=1; }; jq -r '.raisons[]' <<<"$j" | sed 's/^/     /'; done; fi
if [[ -f f/keepassxc.zip ]]; then mkdir k; bsdtar -xf f/keepassxc.zip -C k; osmium-adaptateur analyser k | sed 's/^/     /'; fi
[[ $R == 0 ]] && echo "TOUT EST BON" || echo "DES ESSAIS ONT ÉCHOUÉ"; exit $R
