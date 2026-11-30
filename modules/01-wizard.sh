#!/bin/bash
set -e

CONFIG_FILE="./config.env"
> "$CONFIG_FILE"

# 1. Selezione Disco
DISKS=$(lsblk -d -p -n -l -o NAME,SIZE | grep -v "loop" | awk '{print $1 " " $2}')
DISK=$(whiptail --title "Disco di Destinazione" --menu "Scegli il disco su cui installare Arch (VERRA' FORMATTATO):" 15 60 5 $DISKS 3>&1 1>&2 2>&3)

# 2. Cifratura LUKS
if whiptail --title "Sicurezza Disco" --yesno "Vuoi criptare il disco con LUKS?" 8 50; then
    ENCRYPT="yes"
    LUKS_PASS=$(whiptail --title "Password LUKS" --passwordbox "Inserisci la passphrase per sbloccare il disco all'avvio:" 10 60 3>&1 1>&2 2>&3)
else
    ENCRYPT="no"
fi

# 3. Filesystem
FS_TYPE=$(whiptail --title "Filesystem" --menu "Scegli il filesystem per la partizione Root:" 12 50 2 \
    "ext4" "Standard, veloce e affidabile" \
    "btrfs" "Moderno, con supporto subvolume e snapshot" 3>&1 1>&2 2>&3)

# 4. Lingua e Tastiera
LOCALE=$(whiptail --title "Lingua Sistema" --menu "Scegli la lingua principale:" 12 50 2 \
    "it_IT.UTF-8" "Italiano" \
    "en_US.UTF-8" "Inglese (US)" 3>&1 1>&2 2>&3)

KEYMAP=$(whiptail --title "Layout Tastiera" --menu "Scegli il layout della tastiera:" 12 50 2 \
    "it" "Italiana" \
    "us" "Americana" 3>&1 1>&2 2>&3)

# 5. Hostname e Utente
HOSTNAME=$(whiptail --title "Rete" --inputbox "Inserisci l'Hostname della macchina:" 10 50 "arch-linux" 3>&1 1>&2 2>&3)
USERNAME=$(whiptail --title "Utente" --inputbox "Inserisci il nome del tuo utente:" 10 50 3>&1 1>&2 2>&3)
USER_PASS=$(whiptail --title "Password Utente" --passwordbox "Password per $USERNAME (e per root):" 10 50 3>&1 1>&2 2>&3)

# 6. Hardware (CPU e GPU)
# --- Rilevamento CPU ---
CPU_MODEL=$(grep -m1 "model name" /proc/cpuinfo | cut -d':' -f2 | xargs)
DETECTED_CPU="none"

if grep -qi "GenuineIntel" /proc/cpuinfo; then
    DETECTED_CPU="intel"
elif grep -qi "AuthenticAMD" /proc/cpuinfo; then
    DETECTED_CPU="amd"
fi

CPU=$(whiptail --title "Processore" --default-item "$DETECTED_CPU" \
    --menu "Rilevato: ${CPU_MODEL:-Sconosciuto}\nConsigliato: [ $DETECTED_CPU ]\n\nConferma o modifica il produttore della CPU:" 15 65 3 \
    "intel" "Intel (installa intel-ucode)" \
    "amd" "AMD (installa amd-ucode)" \
    "none" "Altro / Macchina Virtuale" 3>&1 1>&2 2>&3)

# --- Rilevamento GPU ---
GPU_INFO=$(lspci | grep -iE "vga|3d|display")
DETECTED_GPU="none"

# Controllo in ordine di priorità (es. sui portatili con grafica ibrida Intel+NVIDIA)
if echo "$GPU_INFO" | grep -qi "nvidia"; then
    DETECTED_GPU="nvidia"
elif echo "$GPU_INFO" | grep -qiE "amd|radeon"; then
    DETECTED_GPU="amd"
elif echo "$GPU_INFO" | grep -qi "intel"; then
    DETECTED_GPU="intel"
fi

# Pulizia testo GPU per mostrarlo in modo leggibile nel box
GPU_CLEAN=$(echo "$GPU_INFO" | sed 's/.*: //' | tr '\n' ' ')

GPU=$(whiptail --title "Scheda Video" --default-item "$DETECTED_GPU" \
    --menu "Rilevata: ${GPU_CLEAN:-Nessuna}\nConsigliato: [ $DETECTED_GPU ]\n\nConferma o modifica i driver GPU:" 16 70 4 \
    "nvidia" "NVIDIA (driver proprietari + utils)" \
    "amd" "AMD (Mesa + Vulkan)" \
    "intel" "Intel (Mesa + Vulkan)" \
    "none" "Nessuno / Server headless" 3>&1 1>&2 2>&3)

# 7. Ambiente Desktop / WM
DESKTOP=$(whiptail --title "Ambiente Grafico" --menu "Scegli il Desktop Environment o Window Manager:" 14 60 4 \
    "wm-niri-noctalia" "Niri Wayland compositor + Noctalia Shell" \
    "de-kde" "KDE Plasma Desktop" \
    "de-gnome" "GNOME Desktop" \
    "none" "Solo terminale (Server / Minimal)" 3>&1 1>&2 2>&3)

# Riepilogo e Conferma
SUMMARY="Riepilogo Configurazione:\n
- Disco: $DISK (Criptato: $ENCRYPT, FS: $FS_TYPE)
- Hostname: $HOSTNAME | Utente: $USERNAME
- Lingua: $LOCALE | Tastiera: $KEYMAP
- CPU: $CPU | GPU: $GPU
- Desktop: $DESKTOP\n
Procedere con l'installazione? Tutti i dati su $DISK andranno persi!"

if ! whiptail --title "Conferma Installazione" --yesno "$SUMMARY" 18 65; then
    echo "Installazione annullata dall'utente."
    exit 1
fi

# Salvataggio variabili
cat <<EOF > "$CONFIG_FILE"
DISK="$DISK"
ENCRYPT="$ENCRYPT"
LUKS_PASS="$LUKS_PASS"
FS_TYPE="$FS_TYPE"
LOCALE="$LOCALE"
KEYMAP="$KEYMAP"
HOSTNAME="$HOSTNAME"
USERNAME="$USERNAME"
USER_PASS="$USER_PASS"
CPU="$CPU"
GPU="$GPU"
DESKTOP="$DESKTOP"
EOF


