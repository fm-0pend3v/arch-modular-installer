#!/bin/bash
set -e
source ./config.env

# 1. Abilitazione [multilib] nell'ambiente Live e aggiornamento repo
echo "Abilitazione repository [multilib] e sincronizzazione..."
sed -i '/\[multilib\]/,/Include/s/^#//' /etc/pacman.conf
pacman -Sy --noconfirm

# Sincronizzazione orologio
timedatectl set-ntp true

# 2. PARTIZIONAMENTO (GPT: EFI 2GB + Root resto del disco)
echo "Partizionamento di $DISK in corso..."
wipefs -af "$DISK"
sgdisk -Z "$DISK"

# Crea partizione 1: EFI System da +2G
sgdisk -n 1:0:+2G -t 1:ef00 -c 1:"EFI" "$DISK"
# Crea partizione 2: Linux filesystem con lo spazio rimanente
sgdisk -n 2:0:0 -t 2:8300 -c 2:"ROOT" "$DISK"

# Ricarica la tabella delle partizioni nel kernel e verifica
partprobe "$DISK"
sleep 2
lsblk "$DISK"

# Gestione corretta dei nomi partizione (es. /dev/nvme0n1p1 vs /dev/sda1)
if [[ "$DISK" == *"nvme"* ]] || [[ "$DISK" == *"mmcblk"* ]]; then
    EFI_PART="${DISK}p1"
    ROOT_PART="${DISK}p2"
else
    EFI_PART="${DISK}1"
    ROOT_PART="${DISK}2"
fi

# 3. FORMATTAZIONE E CIFRATURA LUKS
echo "Formattazione partizione EFI ($EFI_PART)..."
mkfs.fat -F32 "$EFI_PART"

if [ "$ENCRYPT" == "yes" ]; then
    echo "Configurazione cifratura LUKS su $ROOT_PART..."
    # Passa la passphrase via stdin evitando il prompt interattivo "YES"
    echo -n "$LUKS_PASS" | cryptsetup --use-random luksFormat --batch-mode "$ROOT_PART" -
    echo -n "$LUKS_PASS" | cryptsetup luksOpen "$ROOT_PART" cryptRoot -
    TARGET_DEV="/dev/mapper/cryptRoot"
else
    TARGET_DEV="$ROOT_PART"
fi

# 4. FILESYSTEM E MOUNTING
BTRFS_OPTS="noatime,ssd,compress=zstd,space_cache=v2,discard=async"

if [ "$FS_TYPE" == "btrfs" ]; then
    echo "Formattazione Btrfs e creazione subvolume (@ e @home)..."
    mkfs.btrfs -f "$TARGET_DEV"

    mount --mkdir "$TARGET_DEV" /mnt
    btrfs subvolume create /mnt/@
    btrfs subvolume create /mnt/@home
    umount /mnt

    mount -o "${BTRFS_OPTS},subvol=@" "$TARGET_DEV" /mnt
    mount --mkdir -o "${BTRFS_OPTS},subvol=@home" "$TARGET_DEV" /mnt/home
else
    echo "Formattazione ext4..."
    mkfs.ext4 -F "$TARGET_DEV"
    mount --mkdir "$TARGET_DEV" /mnt
fi

# Mount EFI in /mnt/boot
mount --mkdir "$EFI_PART" /mnt/boot

# Stampa gli UUID (come nei tuoi appunti) per log/debug
echo "Riepilogo UUID partizioni:"
blkid

# 5. PACSTRAP E CONFIGURAZIONE BASE PACMAN
# Lista pacchetti base + i tuoi pacchetti personalizzati
BASE_PKGS=(
    base
    base-devel
    linux-lts
    linux-lts-headers
    linux-firmware
    dosfstools
    networkmanager
    openssh
    sudo
    nano
    git
    htop
    fastfetch
    inxi
    usbutils
    firewalld
    acpid
    man-db
    man-pages
    texinfo
    ttf-roboto-mono
    ttf-roboto-mono-nerd
    texlive-latexextra
    ttf-firacode-nerd
    ttf-jetbrains-mono
    ttf-jetbrains-mono-nerd
)

UCODE=""
[ "$CPU" == "intel" ] && UCODE="intel-ucode"
[ "$CPU" == "amd" ] && UCODE="amd-ucode"

EXTRA_BASE=""
[ "$ENCRYPT" == "yes" ] && EXTRA_BASE="$EXTRA_BASE cryptsetup"
[ "$FS_TYPE" == "btrfs" ] && EXTRA_BASE="$EXTRA_BASE btrfs-progs"

echo "Installazione pacchetti con pacstrap..."
pacstrap -K /mnt "${BASE_PKGS[@]}" $UCODE $EXTRA_BASE

# Generazione fstab
echo "Generazione /mnt/etc/fstab..."
genfstab -U -p /mnt >> /mnt/etc/fstab

# Abilitazione [multilib] nel nuovo sistema e aggiornamento database
echo "Abilitazione [multilib] sul sistema installato..."
sed -i '/\[multilib\]/,/Include/s/^#//' /mnt/etc/pacman.conf
arch-chroot /mnt pacman -Sy --noconfirm




# ==========================================
# 5. PACSTRAP, FSTAB E MULTILIB
# ==========================================


# Generazione fstab PRIMA del chroot (con -U -p come nei tuoi appunti)



