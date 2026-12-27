#!/usr/bin/env bash
# Osmium Store met à jour une appli d'OsmiumOS seule ; la mise à jour du système les lui laisse. Dans un Arch neuf.
# /w/osmiumos : le code (branche essayée, avec origin/main) ; /w/depot : les recettes ; /w/avant : recettes de main
set -uo pipefail
R=0; ok() { if eval "$2"; then echo "✓ $1"; else echo "✗ $1"; R=1; fi; }
pacman-key --init >/dev/null 2>&1; pacman-key --populate archlinux >/dev/null 2>&1; sed -i '/^NoExtract/d' /etc/pacman.conf
pacman -Syu --noconfirm --needed base-devel rust git jq sway quickshell grim noto-fonts inter-font ttf-jetbrains-mono-nerd papirus-icon-theme mesa qt6-svg qt6-imageformats qt6-declarative dbus procps-ng libarchive flatpak >/tmp/p.log 2>&1 || { tail -5 /tmp/p.log; exit 1; }
git config --global --add safe.directory '*'; git config --global user.name e; git config --global user.email e@e
cp -r /w/osmiumos /tmp/code; cd /tmp/code; NEUF=$(git rev-parse HEAD)
L="interface fichiers store mail agenda profil maj adaptateur coffre lecteur"
fab() {   # recettes, dossier : fabrique le code en place
  local o; rm -rf /tmp/rec; mkdir -p /tmp/rec "$2"; for o in $L veille apparmor cloison; do cp -r "$1/paquets/osmium-$o" /tmp/rec/; done
  ls /tmp/l?/ 2>/dev/null | grep zst$ > /tmp/deja    # rien n'est fabriqué deux fois
  PAQUETS=/tmp/rec DEJA=/tmp/deja bash "$1/outils/fabriquer.sh" /tmp/code "$2" > /tmp/f.log || { cat /tmp/f.log; echo "fabrication ratée"; exit 1; }
  cat /tmp/f.log; sed -n 's/^= \(.*\) \(.*\) (déjà.*/\1-\2-/p' /tmp/f.log | while read -r d; do cp $(ls /tmp/l?/$d*.zst | head -1) "$2/" 2>/dev/null; done; true; }
echo "--- fabrication : avant"; git checkout -q origin/main; fab /w/avant /tmp/l1
echo "--- fabrication : après"; git checkout -q "$NEUF"; fab /w/depot /tmp/l2
echo "--- fabrication : plus tard (Mail et l'interface ont changé, chacun de leur côté)"
echo "// essai mail" >> theme-osmiumos/config/quickshell/Mail.qml; git commit -qam mail; echo "// essai interface" >> theme-osmiumos/config/quickshell/Etat.qml; git commit -qam interface; fab /w/depot /tmp/l3

gpg --batch --passphrase '' --quick-gen-key essai default default never >/dev/null 2>&1; K=$(gpg --list-keys --with-colons essai | awk -F: '/^fpr/{print $10; exit}')
gpg --export "$K" > /tmp/k; pacman-key --add /tmp/k >/dev/null 2>&1; pacman-key --lsign-key "$K" >/dev/null 2>&1
S=/srv/osmiumos; mkdir -p $S
publier() { rm -rf $S/*; cp $1/*.zst $S/; (cd $S; for f in *.zst; do gpg --batch --yes --detach-sign -u "$K" "$f"; done; repo-add -q --sign --key "$K" osmiumos.db.tar.gz ./*.zst) >/dev/null 2>&1; chmod -R a+rX /srv; rm -f /var/lib/osmium-maj/applis-base/vue; }
publier /tmp/l1; printf '[osmiumos]\nSigLevel = Required\nServer = file://%s\n' $S >> /etc/pacman.conf
echo "--- le PC d'aujourd'hui"
pacman -Sy --noconfirm $(printf 'osmium-%s ' $L) >/tmp/i.log 2>&1; ok "installation des paquets d'aujourd'hui" 'pacman -Q $(printf "osmium-%s " $L) >/dev/null' ; [[ $R -eq 0 ]] || { tail -8 /tmp/i.log; exit 1; }
v() { pacman -Q "osmium-$1" | cut -d' ' -f2; }
Q=/usr/share/osmiumos/quickshell; ok "la fenêtre Mail est dans l'interface" 'pacman -Qqo $Q/Mail.qml | grep -qx osmium-interface'
useradd -m essai; H=/home/essai; RUN=/run/user/$(id -u essai); mkdir -p $RUN; chown essai: $RUN; chmod 700 $RUN
publier /tmp/l2
ok "aucun fichier en double entre les nouveaux paquets" '[[ -z "$(for p in /tmp/l2/*.zst; do bsdtar -tf $p | grep -v "/$\|^\.[A-Z]"; done | sort | uniq -d)" ]]'
# Le nouveau service, posé d'avance pour essayer son refus
bsdtar -xf /tmp/l2/osmium-maj-*.zst -C /tmp usr/bin/osmium-maj; install -m755 /tmp/usr/bin/osmium-maj /usr/local/bin/osmium-maj
OSMIUM_MAJ_SANS_AUR=1 OSMIUM_MAJ_SANS_AVANCE=1 OSMIUM_MAJ_SANS_ENTRETIEN=1 OSMIUM_MAJ_SANS_NOTIF=1 OSMIUM_MAJ_SANS_SNAPSHOT=1 OSMIUM_MAJ_ESSAI=1 OSMIUM_MAJ_PREMIERE=99999 /usr/local/bin/osmium-maj servir essai >/tmp/service.log 2>&1 &
sleep 2; M() { runuser -u essai -- env HOME=$H /usr/local/bin/osmium-maj "$@"; }
attendre() { local i; for i in $(seq 240); do M etat | jq -e "$1" >/dev/null 2>&1 && return 0; sleep 1; done; M etat | head -c 1500; return 1; }

echo "--- le passage : interface trop ancienne"
M applis frais > /tmp/a.json; jq -r '.applis[]|"   \(.id) \(.version) → \(.nouvelle) système:\(.systeme)"' /tmp/a.json || head -c 600 /tmp/a.json
ok "Mail attend la mise à jour du système" 'jq -e ".ok and (.applis[]|select(.id==\"mail\")|.systeme)" /tmp/a.json >/dev/null'
A=$(v mail); M appli mail > /tmp/r 2>&1; tail -1 /tmp/r; ok "refus clair, rien d'installé" 'grep -q "Mises à jour" /tmp/r && [[ $(v mail) == $A ]]'
M verifier >/dev/null; sleep 1; attendre '.phase=="repos"'; ok "le système propose l'interface et les applis ensemble" '[[ $(M etat | jq "[.systeme[].nom]|contains([\"osmium-interface\",\"osmium-mail\",\"osmium-fichiers\"])") == true ]]'
M installer >/dev/null; sleep 1; attendre '.phase=="fini" or .phase=="erreur"'; ok "mise à jour du système faite" '[[ $(M etat | jq -r .phase) == fini ]]'; M etat | jq -r '.erreur,.bloque'
ok "chaque fenêtre est maintenant dans son appli" '[[ $(pacman -Qqo $Q/{Mail,Fichiers,Store,Agenda,Atelier}.qml | paste -sd" ") == "osmium-mail osmium-fichiers osmium-store osmium-agenda osmium-profil" ]]'

echo "--- plus tard : Mail seul"
publier /tmp/l3; I=$(v interface); A=$(v mail); D=$(sha256sum /var/lib/pacman/sync/osmiumos.db)
M verifier >/dev/null; sleep 1; attendre '.phase=="repos"'; M etat | jq -c '[.systeme[].nom]'
ok "Paramètres › Mises à jour : l'interface, mais pas Mail" '[[ $(M etat | jq "[.systeme[].nom]|(index(\"osmium-interface\")!=null) and (index(\"osmium-mail\")==null)") == true ]]'
runuser -u essai -- env HOME=$H OSMIUM_STORE_MAJ=/usr/local/bin/osmium-maj osmium-store mes --frais | jq -c '.osmium[]|[.id,.maj,.nouvelleVersion]'
cp $S/osmium-mail-*.zst /tmp/bon.zst; F=$(ls $S/osmium-mail-*.zst); echo x >> "$F"
M appli mail > /tmp/r 2>&1; tail -1 /tmp/r; ok "fichier abîmé : refusé" '[[ $(v mail) == $A ]] && grep -q "pas celui publié" /tmp/r'; cp /tmp/bon.zst "$F"
runuser -u essai -- env HOME=$H OSMIUM_STORE_MAJ=/usr/local/bin/osmium-maj osmium-store mettre-a-jour-osmium osmium:mail; for i in $(seq 40); do [[ $(v mail) != $A ]] && break; sleep 1; done; sleep 2
runuser -u essai -- env HOME=$H osmium-store taches | head -c 500; echo
ok "Osmium Store a mis Mail à jour ($A → $(v mail))" '[[ $(v mail) != $A ]] && grep -q "essai mail" $Q/Mail.qml'
ok "rien d'autre n'a bougé" '[[ $(v interface) == $I && $(sha256sum /var/lib/pacman/sync/osmiumos.db) == "$D" ]] && ! grep -q "essai interface" $Q/Etat.qml'
ok "une deuxième fois : déjà à jour" 'M appli mail | grep -q "^ok $(v mail)"'
ok "appli hors liste refusée" '! M appli interface >/tmp/r 2>&1 && grep -q "Osmium Store" /tmp/r'
M installer >/dev/null; sleep 1; attendre '.phase=="fini" or .phase=="erreur"'; ok "puis l'interface, avec le système" '[[ $(v interface) != $I ]] && grep -q "essai interface" $Q/Etat.qml'
ok "aucune dépendance manquante, aucun fichier abîmé" '[[ -z "$(pacman -Dk 2>&1 | grep -v "^No database errors")" && -z "$(pacman -Qk $(pacman -Qq | grep ^osmium) 2>&1 | grep -v " 0 missing files")" ]]'

echo "--- les fenêtres s'ouvrent"
printf 'output HEADLESS-1 resolution 1600x900\nexec quickshell -p %s > /tmp/qs.log 2>&1\n' $Q > $H/sway.conf; chown essai: $H/sway.conf; mkdir -p /tmp/sortie; chmod 777 /tmp/sortie
cat > /tmp/s.sh <<'S'
export XDG_RUNTIME_DIR=/run/user/$(id -u) WLR_BACKENDS=headless WLR_RENDERER=pixman WLR_LIBINPUT_NO_DEVICES=1 QT_QUICK_BACKEND=software OSMIUM_STORE_MAJ=/usr/local/bin/osmium-maj
sway -c $HOME/sway.conf >/tmp/sway.log 2>&1 & sleep 14; export WAYLAND_DISPLAY=$(basename "$(ls $XDG_RUNTIME_DIR/wayland-? | head -1)")
export SWAYSOCK=$(ls $XDG_RUNTIME_DIR/sway-ipc.*.sock | head -1)
ipc() { quickshell ipc -p /usr/share/osmiumos/quickshell call "$@"; }
for f in "mail ouvrir" "agenda ouvrir" "atelier ouvrir" "store ouvrir"; do set -- $f; ipc $1 $2; sleep 5; swaymsg -t get_tree | jq -r '..|.name? // empty' | sort -u > /tmp/sortie/$1.txt; grim -t jpeg -q 80 /tmp/sortie/$1.jpg; [[ $1 == store ]] || ipc $1 fermer; done
ipc store page mes; sleep 8; grim -t jpeg -q 80 /tmp/sortie/store-mes.jpg; ipc store fermer
ipc fichiers ouvrir "$HOME"; sleep 5; swaymsg -t get_tree | jq -r '..|.name? // empty' | sort -u > /tmp/sortie/fichiers.txt; grim -t jpeg -q 80 /tmp/sortie/fichiers.jpg
S
su essai -c "dbus-run-session -- bash /tmp/s.sh"
[[ -s /tmp/qs.log ]] || { ls -la /run/user; tail -5 /tmp/sway.log; }
for f in mail agenda atelier store fichiers; do echo "   $f : $(grep -vE '^(root|__i3|HEADLESS|1$|__)' /tmp/sortie/$f.txt | paste -sd,)"; done
ok "les cinq fenêtres s'ouvrent" 'grep -qi mail /tmp/sortie/mail.txt && grep -qi agenda /tmp/sortie/agenda.txt && grep -qi atelier /tmp/sortie/atelier.txt && grep -qi store /tmp/sortie/store.txt && grep -qi fichiers /tmp/sortie/fichiers.txt'
sed 's/\x1b\[[0-9;]*m//g' /tmp/qs.log | grep -iE 'not a type|no such file|ReferenceError|failed to load|SyntaxError' | sort | uniq -c | sort -rn | head -12
ok "aucun composant introuvable" '! grep -qiE "not a type|failed to load" /tmp/qs.log'
[[ $R -eq 0 ]] && echo "TOUT EST BON" || { echo "DES ESSAIS ONT ÉCHOUÉ"; tail -5 /tmp/service.log; }; exit $R
