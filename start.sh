#!/bin/bash
set -e

REPO_URL="https://github.com/fm-0pend3v/arch-modular-installer"
INSTALL_DIR="/tmp/arch-installer"

echo "Aggiornamento keyring e installazione dipendenze Live (git, libnewt)..."
pacman -Sy --noconfirm archlinux-keyring
pacman -S --noconfirm --needed git libnewt

rm -rf "$INSTALL_DIR"
git clone "$REPO_URL" "$INSTALL_DIR"
cd "$INSTALL_DIR"
chmod +x modules/*.sh modules/hardware/*.sh modules/desktop/*.sh

# 2.a Wizard Visuale
./modules/01-wizard.sh
source ./config.env

# 2.b Preparazione Disco e Pacstrap
./modules/02-disk-init.sh

# Copia progetto nel sistema target per esecuzione isolata
mkdir -p /mnt/root/installer
cp -r "$INSTALL_DIR"/* /mnt/root/installer/

# 2.c Configurazione Base in Chroot
arch-chroot /mnt /root/installer/modules/03-base-chroot.sh

# 2.d Modulo Hardware (CPU/GPU)
if [ -f "modules/hardware/gpu-${GPU}.sh" ]; then
    arch-chroot /mnt "/root/installer/modules/hardware/gpu-${GPU}.sh"
fi

# 2.e Modulo Desktop / WM
if [ -f "modules/desktop/${DESKTOP}.sh" ]; then
    arch-chroot /mnt "/root/installer/modules/desktop/${DESKTOP}.sh"
fi

# Pulizia e chiusura
rm -rf /mnt/root/installer
umount -R /mnt

whiptail --title "Installazione Completata" --msgbox "Arch Linux è stato installato con successo!\nRimuovi la ISO e riavvia il sistema." 10 50
