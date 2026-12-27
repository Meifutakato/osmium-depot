#!/usr/bin/env bash
# Le lot du canal « essai », installé comme chez quelqu'un, dans un vrai Arch Linux démarré puis redémarré (systemd-nspawn).
#   canal.sh neuf          PC neuf : installer.sh COMPTE essai
#   canal.sh mise-a-jour   PC sur « stable » qui reçoit le lot
# Lancé par le workflow « Paquets » : s'il échoue, le lot ne devient jamais « stable ».
set -uo pipefail
CAS="${1:?neuf ou mise-a-jour}"
pacman-key --init >/dev/null 2>&1; pacman-key --populate archlinux >/dev/null 2>&1; sed -i '/^NoExtract/d' /etc/pacman.conf
# La date d'Arch de cet essai : la même que recevra le canal stable (rien : Arch en direct)
if [[ "${ARCH_DATE:-}" =~ ^20[0-9]{2}/[01][0-9]/[0-3][0-9]$ ]]; then
  { sed -n 's/^Server *= */CacheServer = /p' /etc/pacman.d/mirrorlist | grep -viE 'fastly|cloudflare|cdn' | head -4; echo "Server = https://archive.archlinux.org/repos/$ARCH_DATE/\$repo/os/\$arch"; } > /tmp/miroirs
  cat /tmp/miroirs > /etc/pacman.d/mirrorlist; rm -f /var/lib/pacman/sync/*; echo "Arch du $ARCH_DATE"
fi
pacman -Syu --noconfirm --needed arch-install-scripts >/dev/null 2>&1 || { echo "pacman a échoué"; exit 1; }
M=/racine; mkdir -p $M; pacstrap -c $M base sudo diffutils >/tmp/ps.log 2>&1 || { tail -5 /tmp/ps.log; exit 1; }
cp /etc/pacman.conf $M/etc/pacman.conf; mkdir -p $M/etc/pacman.d; cp /etc/pacman.d/mirrorlist $M/etc/pacman.d/; rm -rf $M/etc/pacman.d/gnupg
install -m755 /depot/installer.sh /depot/essais/canal-dedans.sh $M/root/; echo "$CAS" > $M/root/cas
mkdir -p $M/etc/systemd/system/multi-user.target.wants
printf '[Unit]\nAfter=multi-user.target\n[Service]\nType=oneshot\nExecStart=/root/canal-dedans.sh\nExecStopPost=/usr/bin/systemctl poweroff --no-block\nTimeoutStartSec=25min\nStandardOutput=append:/root/resultat.txt\nStandardError=inherit\n' > $M/etc/systemd/system/essai.service
ln -s /etc/systemd/system/essai.service $M/etc/systemd/system/multi-user.target.wants/
rm -f $M/etc/resolv.conf; cp /etc/resolv.conf $M/etc/resolv.conf; : > $M/etc/machine-id
[[ -s /etc/machine-id ]] || systemd-machine-id-setup >/dev/null 2>&1; systemd-machine-id-setup --root=$M >/dev/null 2>&1
for tour in 1 2; do
  timeout 1500 systemd-nspawn --boot --capability=CAP_NET_ADMIN -D $M --register=no --keep-unit --resolv-conf=off --console=pipe > /tmp/console.txt 2>&1 < /dev/null
  [[ -e $M/root/encore ]] || break
done
if [[ -s $M/root/resultat.txt ]]; then cat $M/root/resultat.txt; else echo "✗ le système n'a pas démarré"; tail -40 /tmp/console.txt; fi
grep -q "^TOUT EST BON" $M/root/resultat.txt
