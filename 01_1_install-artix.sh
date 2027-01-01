#!/usr/bin/env bash
set -Eeuo pipefail

LOG_FILE="/var/log/artix-install.log"
exec > >(tee -a "$LOG_FILE") 2>&1

echo "=================================================="
echo " Starting Artix Linux Installation (Stage 1)"
echo "=================================================="

# 1. Verify UEFI Boot Mode
if [ ! -d "/sys/firmware/efi" ]; then
    echo "Error: UEFI boot mode not detected. This installer requires UEFI." >&2
    exit 1
fi

# 2. Select Target Disk
TARGET_DISK="/dev/nvme0n1"
echo "Target disk: ${TARGET_DISK}"
if [ ! -b "${TARGET_DISK}" ]; then
    echo "Error: Target disk ${TARGET_DISK} does not exist." >&2
    exit 1
fi

if mount | grep -q "${TARGET_DISK}"; then
    echo "Error: ${TARGET_DISK} or its partitions are currently mounted." >&2
    exit 1
fi

# Stage 2 must exist before we erase anything
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
if [ ! -f "${SCRIPT_DIR}/configure-artix.sh" ]; then
    echo "Error: configure-artix.sh not found next to this script." >&2
    exit 1
fi

# 3. Warning & Confirmation
lsblk -o NAME,SIZE,MODEL "${TARGET_DISK}"
echo "WARNING: All data on ${TARGET_DISK} will be completely erased!"
read -r -p "Type 'ERASE' to confirm: " confirmation
if [ "$confirmation" != "ERASE" ]; then
    echo "Aborted by user."
    exit 1
fi

# 4. Synchronize system time
rc-service ntpd start || true

# 5. Partitioning via sgdisk (EFI 2G, Swap 16G, Root Remainder)
echo "Partitioning ${TARGET_DISK}..."
wipefs -a "${TARGET_DISK}"
sgdisk -Z "${TARGET_DISK}"

sgdisk -n 1:0:+2G -t 1:ef00 -c 1:"EFI" "${TARGET_DISK}"
sgdisk -n 2:0:+16G -t 2:8200 -c 2:"SWAP" "${TARGET_DISK}"
sgdisk -n 3:0:0   -t 3:8300 -c 3:"ROOT" "${TARGET_DISK}"
partprobe "${TARGET_DISK}"
udevadm settle

EFI_PART="${TARGET_DISK}p1"
SWAP_PART="${TARGET_DISK}p2"
ROOT_PART="${TARGET_DISK}p3"

# 6. Format Swap
echo "Setting up swap..."
mkswap -L SWAP "${SWAP_PART}"
swapon "${SWAP_PART}"

# 7. Format EFI Partition
echo "Formatting EFI partition..."
mkfs.fat -F32 "${EFI_PART}"
fatlabel "${EFI_PART}" ESP

# 8. Set up LUKS2 Encryption with GRUB-compatible PBKDF2
echo "Configuring LUKS2 encryption on ${ROOT_PART}..."
cryptsetup luksFormat --type luks2 --pbkdf pbkdf2 "${ROOT_PART}"
cryptsetup luksOpen --allow-discards "${ROOT_PART}" main

# 9. Format ext4 inside LUKS container (1% reserved instead of 5%)
echo "Formatting ext4 filesystem..."
mkfs.ext4 -L MAIN -m 1 /dev/mapper/main

# 10. Mount
echo "Mounting to /mnt..."
mount -o noatime /dev/mapper/main /mnt
mkdir -p /mnt/boot
mount "${EFI_PART}" /mnt/boot

# 11. Install Base System Packages
echo "Installing base system and hardware packages..."
basestrap /mnt base base-devel openrc elogind-openrc linux linux-headers linux-firmware linux-firmware-nvidia intel-ucode \
  grub efibootmgr cryptsetup cryptsetup-openrc e2fsprogs dosfstools util-linux \
  networkmanager networkmanager-openrc chrony chrony-openrc sudo vim \
  dkms nvidia-580xx-dkms nvidia-580xx-utils nvidia-580xx-settings libxnvctrl-580xx \
  nvidia-utils-openrc opencl-nvidia-580xx lib32-nvidia-580xx-utils lib32-opencl-nvidia-580xx bash-completion

# 12. Generate fstab
echo "Generating fstab..."
fstabgen -U /mnt >> /mnt/etc/fstab

# 13. Copy Stage 2 Script into Chroot
cp "${SCRIPT_DIR}/configure-artix.sh" /mnt/root/02_2_configure-artix.sh
chmod +x /mnt/root/02_2_configure-artix.sh

echo "Stage 1 complete. Entering chroot for Stage 2..."
artix-chroot /mnt /root/02_2_configure-artix.sh
