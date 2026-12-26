#!/usr/bin/env bash
pacman -Syu --noconfirm --needed quickshell >/dev/null 2>&1; pacman -Q quickshell qt6-base
mkdir /q; cat > /q/shell.qml <<'Q'
import QtQuick
import Quickshell
ShellRoot {
    function dire(q) { const e = DesktopEntries.heuristicLookup("putty.exe"); console.log("ETAT", q, e ? e.id + " classe=" + e.startupClass : "rien", "parId=" + !!DesktopEntries.byId("adapte-win-putty-suite"), "nb=" + DesktopEntries.applications.values.length); }
    Connections { target: DesktopEntries.applications; function onValuesChanged() { dire("changement"); } }
    Timer { interval: 2000; running: true; repeat: true; onTriggered: dire("toutes les 2 s") }
}
Q
poser() { printf '[Desktop Entry]\nType=Application\nName=PuTTY suite\nComment=Programme Windows, isolé\nExec=osmium-adaptateur ouvrir win-putty-suite\nIcon=/tmp/a.ico\nCategories=Utility;\nTerminal=false\nStartupWMClass=putty.exe\nX-Osmium-Adaptateur=win-putty-suite\n' > $1/adapte-win-putty-suite.desktop
printf '[Desktop Entry]\nType=Application\nName=Wine (non isolé)\nExec=wine start /unix %%f\nHidden=true\n' > $1/wine.desktop; }
for cas in dossier-present dossier-absent; do echo "=== $cas"; export HOME=/tmp/$cas XDG_RUNTIME_DIR=/tmp/run-$cas QT_QPA_PLATFORM=offscreen; mkdir -p $HOME $XDG_RUNTIME_DIR; chmod 700 $XDG_RUNTIME_DIR
  A=$HOME/.local/share/applications; [[ $cas == dossier-present ]] && mkdir -p $A
  timeout 14 quickshell -p /q > /tmp/$cas.txt 2>&1 & sleep 5; mkdir -p $A; poser $A; wait; grep -aE "ETAT|WARN|ERROR" /tmp/$cas.txt | cut -c1-200 | tail -12; done
