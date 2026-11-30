#!/bin/bash
set -e
source /root/installer/config.env

# 1. LOCALIZZAZIONE E OROLOGIO
echo "Configurazione fuso orario e localizzazione..."
ln -sf /usr/share/zoneinfo/Europe/Rome /etc/localtime
hwclock --systohc

sed -i "s/#${LOCALE} UTF-8/${LOCALE} UTF-8/" /etc/locale.gen
sed -i "s/#en_US.UTF-8 UTF-8/en_US.UTF-8 UTF-8/" /etc/locale.gen
locale-gen

echo "LANG=${LOCALE}" > /etc/locale.conf
echo "KEYMAP=${KEYMAP}" > /etc/vconsole.conf

# 2. HOSTNAME E HOSTS
echo "Configurazione Hostname ($HOSTNAME)..."
echo "$HOSTNAME" > /etc/hostname
cat <<EOF > /etc/hosts
127.0.0.1   localhost
::1         localhost
127.0.1.1   $HOSTNAME.localdomain $HOSTNAME
EOF

# 3. UTENTI, PASSWORD E SUDO
echo "Creazione utente $USERNAME e configurazione sudo..."
echo "root:$USER_PASS" | chpasswd
useradd -m -G wheel -s /bin/bash "$USERNAME"
echo "$USERNAME:$USER_PASS" | chpasswd
sed -i 's/^# %wheel ALL=(ALL:ALL) ALL/%wheel ALL=(ALL:ALL) ALL/' /etc/sudoers

# 4. MKINITCPIO (Btrfs + systemd/sd-encrypt)
echo "Configurazione mkinitcpio.conf..."
pacman -S --noconfirm --needed lvm2

# Aggiunge btrfs ai MODULES se scelto Btrfs
if [ "$FS_TYPE" == "btrfs" ]; then
    sed -i 's/^MODULES=(.*)/MODULES=(btrfs)/' /etc/mkinitcpio.conf
fi

# Configura HOOKS con systemd e sd-encrypt (come nei tuoi appunti)
if [ "$ENCRYPT" == "yes" ]; then
    sed -i 's/^HOOKS=(.*)/HOOKS=(base systemd autodetect microcode modconf kms keyboard sd-vconsole block sd-encrypt lvm2 filesystems fsck)/' /etc/mkinitcpio.conf
else
    sed -i 's/^HOOKS=(.*)/HOOKS=(base systemd autodetect microcode modconf kms keyboard sd-vconsole block lvm2 filesystems fsck)/' /etc/mkinitcpio.conf
fi

mkinitcpio -P

# 5. INSTALLAZIONE E CONFIGURAZIONE GRUB
echo "Installazione e configurazione GRUB..."
GRUB_PKGS="grub efibootmgr"
[ "$FS_TYPE" == "btrfs" ] && GRUB_PKGS="$GRUB_PKGS grub-btrfs"
pacman -S --noconfirm --needed $GRUB_PKGS

grub-install --target=x86_64-efi --efi-directory=/boot --bootloader-id=GRUB

# Individuazione partizione Root fisica (non criptata) per ricavare l'UUID
if [[ "$DISK" == *"nvme"* ]] || [[ "$DISK" == *"mmcblk"* ]]; then
    RAW_ROOT="${DISK}p2"
else
    RAW_ROOT="${DISK}2"
fi
RAW_UUID=$(blkid -s UUID -o value "$RAW_ROOT")

# Costruzione parametro GRUB_CMDLINE_LINUX_DEFAULT
if [ "$ENCRYPT" == "yes" ]; then
    KERNEL_PARAMS="rd.luks.name=${RAW_UUID}=cryptRoot root=/dev/mapper/cryptRoot loglevel=3 quiet"
else
    KERNEL_PARAMS="root=UUID=${RAW_UUID} loglevel=3 quiet"
fi

sed -i "s|^GRUB_CMDLINE_LINUX_DEFAULT=.*|GRUB_CMDLINE_LINUX_DEFAULT=\"${KERNEL_PARAMS}\"|" /etc/default/grub
grub-mkconfig -o /boot/grub/grub.cfg

# 6. PACCHETTI AGGIUNTIVI E SERVIZI DI SISTEMA
echo "Installazione pacchetti aggiuntivi e abilitazione servizi..."
OTHER_PKGS=(
    networkmanager
    network-manager-applet
    wireless_tools
    wpa_supplicant
    bluez
    bluez-utils
    blueman
    cups
    dialog
    mtools
    xdg-utils
    xdg-user-dirs
    ttf-croscore
)

pacman -S --noconfirm --needed "${OTHER_PKGS[@]}"

systemctl enable NetworkManager
systemctl enable bluetooth
systemctl enable cups
systemctl enable sshd
systemctl enable fstrim.timer
systemctl enable firewalld
systemctl enable acpid

echo "Modulo 03-base-chroot completato con successo!"
