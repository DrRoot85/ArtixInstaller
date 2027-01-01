
#!/usr/bin/env bash
set -Eeuo pipefail

LOG_FILE="/tmp/artix-install.log"
exec > >(tee -a "$LOG_FILE") 2>&1

echo "=================================================="
echo " Artix Linux — ThinkPad P50 Installation"
echo " Stage 1: Partitioning, LUKS2 and Base System"
echo "=================================================="

# Require root
if [[ $EUID -ne 0 ]]; then
    echo "Run this script as root."
    exit 1
fi

# UEFI verification
if [[ ! -d /sys/firmware/efi ]]; then
    echo "ERROR: Boot the installation ISO in UEFI mode."
    exit 1
fi

# Target disk
TARGET_DISK="${TARGET_DISK:-/dev/nvme0n1}"

if [[ ! -b "$TARGET_DISK" ]]; then
    echo "ERROR: Disk not found: $TARGET_DISK"
    exit 1
fi

if lsblk -nrpo MOUNTPOINT "$TARGET_DISK" | grep -q '[^[:space:]]'; then
    echo "ERROR: Target disk or one of its partitions is mounted."
    exit 1
fi

# Correct partition naming for NVMe and SATA
if [[ "$TARGET_DISK" =~ [0-9]$ ]]; then
    PART_SUFFIX="p"
else
    PART_SUFFIX=""
fi

EFI_PART="${TARGET_DISK}${PART_SUFFIX}1"
SWAP_PART="${TARGET_DISK}${PART_SUFFIX}2"
ROOT_PART="${TARGET_DISK}${PART_SUFFIX}3"

# Locate Stage 2
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
STAGE2="${SCRIPT_DIR}/02_2_configure-artix.sh"

if [[ ! -f "$STAGE2" ]]; then
    echo "ERROR: Missing $STAGE2"
    exit 1
fi

# Verify required tools
for cmd in sgdisk wipefs partprobe udevadm \
           cryptsetup mkfs.ext4 mkfs.fat \
           basestrap fstabgen artix-chroot; do
    command -v "$cmd" >/dev/null || {
        echo "ERROR: Missing required command: $cmd"
        exit 1
    }
done

# Disk confirmation
echo
lsblk -o NAME,SIZE,MODEL,TYPE "$TARGET_DISK"
echo
echo "WARNING: ALL DATA ON $TARGET_DISK WILL BE DESTROYED."
echo
echo "Partition layout:"
echo "  EFI  : 1 GiB"
echo "  SWAP : 16 GiB (random-key encrypted at boot)"
echo "  ROOT : Remaining space (LUKS2 + ext4)"
echo

read -r -p "Type ERASE to continue: " confirmation

if [[ "$confirmation" != "ERASE" ]]; then
    echo "Installation cancelled."
    exit 1
fi

# Partition disk
echo
echo "==> Partitioning disk..."

wipefs -af "$TARGET_DISK"
sgdisk --zap-all "$TARGET_DISK"

sgdisk \
    -n 1:0:+1G -t 1:ef00 -c 1:"EFI" \
    -n 2:0:+16G -t 2:8200 -c 2:"SWAP" \
    -n 3:0:0    -t 3:8300 -c 3:"ROOT" \
    "$TARGET_DISK"

partprobe "$TARGET_DISK"
udevadm settle

# EFI
echo "==> Formatting EFI..."
mkfs.fat -F32 -n ESP "$EFI_PART"

# LUKS2 root
echo
echo "==> Creating LUKS2 encrypted root..."
echo "Choose a strong encryption passphrase."

cryptsetup luksFormat \
    --type luks2 \
    --pbkdf argon2id \
    --allow-discards \
    "$ROOT_PART"

cryptsetup open \
    --allow-discards \
    "$ROOT_PART" main

# ext4
echo "==> Formatting ext4..."
mkfs.ext4 -F -L ROOT -m 1 /dev/mapper/main

# Mount
echo "==> Mounting filesystems..."

mkdir -p /mnt
mount -o noatime /dev/mapper/main /mnt

mkdir -p /mnt/boot
mount "$EFI_PART" /mnt/boot

# Base installation
echo "==> Installing Artix base system..."

basestrap /mnt \
    base \
    base-devel \
    openrc \
    elogind-openrc \
    linux \
    linux-headers \
    linux-firmware \
    intel-ucode \
    grub \
    efibootmgr \
    cryptsetup \
    cryptsetup-openrc \
    e2fsprogs \
    dosfstools \
    util-linux \
    networkmanager \
    networkmanager-openrc \
    chrony \
    chrony-openrc \
    sudo \
    vim \
    git \
    dkms \
    mkinitcpio \
    bash-completion

# Generate fstab
echo "==> Generating fstab..."
fstabgen -U /mnt > /mnt/etc/fstab

# Copy Stage 2
echo "==> Preparing Stage 2..."

cp "$STAGE2" /mnt/root/02_2_configure-artix.sh
chmod 700 /mnt/root/02_2_configure-artix.sh

# Enter chroot
echo
echo "=================================================="
echo " Stage 1 complete."
echo " Starting Stage 2..."
echo "=================================================="

artix-chroot /mnt /root/02_2_configure-artix.sh
