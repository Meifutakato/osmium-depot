#!/usr/bin/env bash
# Le lot du canal « essai » sur un vrai PC virtuel, avec un écran : UEFI, menu GRUB, noyau d'Arch, écran de connexion, bureau.
#   démarrage 1  Arch d'il y a quelques jours + OsmiumOS stable, installés par installer.sh
#   démarrage 2  le bureau s'ouvre ; mise à jour vers le lot en essai, avec la date d'Arch que recevra « stable »
#   démarrage 3  tout redémarre : bureau, Paramètres, Fichiers, Store, photos
# canal.sh fait l'installation sans noyau ni écran ; ici, un noyau, un pilote ou un Hyprland cassé par Arch arrête le lot.
# Usage (root, conteneur archlinux --privileged, /dev/kvm) : ARCH_DATE=AAAA/MM/JJ bash essais/ecran.sh
set -uo pipefail
ICI="$(cd "$(dirname "$0")" && pwd)"; I=/tmp/pc.img; ESP=/tmp/esp.img; M=/mnt/pc; date_ok='^20[0-9]{2}/[01][0-9]/[0-3][0-9]$'
[[ "${ARCH_DATE:-}" =~ $date_ok ]] || ARCH_DATE=$(date -u -d yesterday +%Y/%m/%d)
VIEUX=$(date -u -d "${ARCH_DATE//\//-} 5 days ago" +%Y/%m/%d); echo "Arch du $VIEUX → $ARCH_DATE"
pacman-key --init >/dev/null 2>&1; pacman-key --populate archlinux >/dev/null 2>&1; sed -i '/^NoExtract/d' /etc/pacman.conf
pacman -Syu --noconfirm --needed qemu-system-x86 qemu-hw-display-virtio-vga qemu-hw-display-virtio-gpu arch-install-scripts btrfs-progs dosfstools edk2-ovmf python >/dev/null 2>&1 || { echo "pacman a échoué"; exit 1; }
miroirs() { sed -n 's/^Server *= */CacheServer = /p' /etc/pacman.d/mirrorlist | grep -viE 'fastly|cloudflare|cdn' | head -4; echo "Server = https://archive.archlinux.org/repos/$1/\$repo/os/\$arch"; }
truncate -s 1G $ESP; mkfs.vfat -F32 $ESP >/dev/null; truncate -s 24G $I; mkfs.btrfs -q $I
B=$(losetup -f --show $I); E=$(losetup -f --show $ESP); U=$(blkid -s UUID -o value $I); UE=$(blkid -s UUID -o value $ESP); mkdir -p $M
mount "$B" $M; for v in @ @home; do btrfs subvolume create $M/$v >/dev/null; done; umount $M
mount -o subvol=@,compress=zstd:1 "$B" $M; mkdir -p $M/{home,boot,etc/pacman.d,etc/mkinitcpio.conf.d}; mount -o subvol=@home "$B" $M/home; mount "$E" $M/boot
printf 'MODULES=(btrfs virtio_blk virtio_pci virtio_gpu)\nHOOKS=(base systemd modconf block filesystems)\n' > $M/etc/mkinitcpio.conf.d/essai.conf
miroirs "$VIEUX" > /tmp/vieux.liste; miroirs "$ARCH_DATE" > /tmp/neuf.liste
sed 's|/etc/pacman.d/mirrorlist|/tmp/vieux.liste|' /etc/pacman.conf > /tmp/vieux.conf
for _ in 1 2 3; do pacstrap -C /tmp/vieux.conf $M base linux grub efibootmgr btrfs-progs networkmanager sudo diffutils mesa vulkan-swrast grim jq >/tmp/ps.log 2>&1 && break; sleep 10; done
[[ -x $M/usr/bin/grim ]] || { tail -5 /tmp/ps.log; exit 1; }
cp /etc/pacman.conf $M/etc/; cp /tmp/vieux.liste $M/etc/pacman.d/mirrorlist; cp /tmp/neuf.liste $M/etc/pacman.d/neuf.liste
printf 'UUID=%s / btrfs rw,noatime,subvol=@ 0 0\nUUID=%s /home btrfs rw,subvol=@home 0 0\nUUID=%s /boot vfat rw 0 2\n' "$U" "$U" "$UE" > $M/etc/fstab
echo pc-de-lea > $M/etc/hostname; echo KEYMAP=fr-latin1 > $M/etc/vconsole.conf
rm -f $M/etc/resolv.conf; echo nameserver 10.0.2.3 > $M/etc/resolv.conf
arch-chroot $M useradd -m -G wheel lea; arch-chroot $M systemctl enable -q NetworkManager
printf 'GRUB_DEFAULT=0\nGRUB_TIMEOUT=1\nGRUB_CMDLINE_LINUX="console=tty0 console=ttyS0"\nGRUB_DISABLE_OS_PROBER=true\n' > $M/etc/default/grub
arch-chroot $M grub-install --target=x86_64-efi --efi-directory=/boot --boot-directory=/boot --removable --no-nvram >/dev/null 2>&1
arch-chroot $M grub-mkconfig -o /boot/grub/grub.cfg >/dev/null 2>&1; grep -q vmlinuz $M/boot/grub/grub.cfg || { echo "✗ menu GRUB"; exit 1; }
mkdir -p $M/home/essai; install -m755 "$ICI/../installer.sh" "$ICI/ecran-dedans.sh" $M/home/essai/; echo installer > $M/home/essai/phase
printf '[Unit]\nAfter=multi-user.target\n[Service]\nType=oneshot\nExecStart=/home/essai/ecran-dedans.sh\nExecStopPost=/usr/bin/systemctl poweroff --no-block\nTimeoutStartSec=30min\nStandardOutput=append:/home/essai/resultat.txt\nStandardError=inherit\n' > $M/etc/systemd/system/essai.service
mkdir -p $M/etc/systemd/system/multi-user.target.wants; ln -s /etc/systemd/system/essai.service $M/etc/systemd/system/multi-user.target.wants/
sync; umount -R $M; losetup -d "$B" "$E"; cp /usr/share/edk2/x64/OVMF_VARS.4m.fd /tmp/vars.fd
KVM=(); [[ -e /dev/kvm ]] && KVM=(-enable-kvm -cpu host); echo "accélération : ${KVM[*]:-aucune}"
lire() { local b; b=$(losetup -f --show -r $I); mkdir -p /tmp/lu /tmp/essai; mount -o ro,subvol=@home,rescue=nologreplay "$b" /tmp/lu && cp -r /tmp/lu/essai/. /tmp/essai/; umount /tmp/lu; losetup -d "$b"; cat /tmp/essai/phase; }
photo() { printf 'screendump /tmp/ecran.png -f png\n' | timeout 3 python3 -c 'import socket,sys,time
s=socket.socket(socket.AF_UNIX); s.connect("/tmp/mon"); s.sendall(sys.stdin.buffer.read()); time.sleep(1)' 2>/dev/null; }
image() { local i=0 m; base64 -w 3000 "$1" | while read -r m; do echo "IMG $2 $i $m"; i=$((i+1)); done; }
R=0; avant=installer
for tour in 1 2 3; do
  rm -f /tmp/ecran.png /tmp/mon
  timeout 1900 qemu-system-x86_64 -machine q35 "${KVM[@]}" -m 4096 -smp "$(nproc)" -no-reboot -display none -device virtio-vga -device qemu-xhci -device usb-tablet \
    -drive if=pflash,format=raw,readonly=on,file=/usr/share/edk2/x64/OVMF_CODE.4m.fd -drive if=pflash,format=raw,file=/tmp/vars.fd \
    -drive file=$I,format=raw,if=virtio,cache=unsafe -drive file=$ESP,format=raw,if=virtio,cache=unsafe -nic user,model=virtio-net-pci \
    -serial file:/tmp/serie-$tour.txt -monitor unix:/tmp/mon,server,nowait < /dev/null &
  q=$!; while kill -0 $q 2>/dev/null; do sleep 20; photo; done; wait $q
  apres=$(lire); echo "démarrage $tour : $avant → $apres"
  if [[ "$avant" == "$apres" ]]; then
    echo "✗ démarrage $tour bloqué"; tail -c 2500 /tmp/serie-$tour.txt | tr -d '\r'; [[ -s /tmp/ecran.png ]] && image /tmp/ecran.png bloque.png; R=1; break
  fi
  avant=$apres
done
cat /tmp/essai/resultat.txt 2>/dev/null || R=1
for f in /tmp/essai/*.jpg; do [[ -s $f ]] && image "$f" "$(basename "$f")"; done
grep -q '^FIN$' /tmp/essai/resultat.txt && ! grep -q '^✗' /tmp/essai/resultat.txt || R=1
[[ $R -eq 0 ]] && echo "TOUT EST BON" || echo "DES ESSAIS ONT ÉCHOUÉ"; exit $R
