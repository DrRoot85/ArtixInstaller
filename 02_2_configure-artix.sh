#!/usr/bin/env bash
set -Eeuo pipefail

echo "=================================================="
echo " Starting Artix Configuration (Stage 2 in Chroot)"
echo "=================================================="

# 1. Timezone & Locale
ln -sf /usr/share/zoneinfo/Asia/Riyadh /etc/localtime
hwclock --systohc

sed -i 's/#en_US.UTF-8 UTF-8/en_US.UTF-8 UTF-8/' /etc/locale.gen
locale-gen
echo "LANG=en_US.UTF-8" > /etc/locale.conf
echo "KEYMAP=us" > /etc/vconsole.conf

# 2. Hostname & Hosts
echo "P50" > /etc/hostname
cat <<EOF> /etc/hosts
127.0.0.1    localhost
::1          localhost
127.0.1.1    P50.localdomain P50
EOF

# 3. Passwords & User Setup
echo "Set root password:"
passwd

echo "Creating user DrRoot..."
useradd -m -G wheel -s /bin/bash DrRoot
echo "Set password for DrRoot:"
passwd DrRoot

mkdir -p /etc/sudoers.d
chmod 755 /etc/sudoers.d
echo "DrRoot ALL=(ALL) ALL" > /etc/sudoers.d/DrRoot
chmod 0440 /etc/sudoers.d/DrRoot

# 4. Enable Artix Arch Repositories (multilib & extra)
pacman -S --noconfirm artix-archlinux-support
cat <<EOF>> /etc/pacman.conf

[extra]
Include = /etc/pacman.d/mirrorlist-arch

[multilib]
Include = /etc/pacman.d/mirrorlist-arch
EOF

pacman-key --populate archlinux
pacman -Syu --noconfirm

# 5. Install Full Toolchain, Desktop Infrastructure, Audio, and Archive Utils
pacman -S --noconfirm \
  linux-headers e2fsprogs cryptsetup cryptsetup-openrc chrony chrony-openrc networkmanager networkmanager-openrc network-manager-applet \
  openssh openssh-openrc sudo neovim vim git ufw ufw-openrc ufw-extras reflector acpid acpid-openrc \
  cronie cronie-openrc grub elogind dbus dbus-openrc polkit xdg-user-dirs efibootmgr intel-ucode \
  pipewire pipewire-openrc pipewire-audio pipewire-alsa pipewire-pulse pipewire-pulse-openrc pipewire-jack \
  wireplumber wireplumber-openrc alsa-utils sof-firmware bluez bluez-utils bluez-openrc \
  xorg-xwayland xorg-server xorg-xinit libx11 libxft libxinerama mesa vulkan-intel intel-media-driver wl-clipboard brightnessctl udisks2 udiskie udisks2-lvm2 pavucontrol \
  man-db man-pages texinfo nerd-fonts kitty go rustup \
  7zip unrar zip unzip tar gzip bzip2 xz zstd lz4 lzop cpio pigz pbzip2 pixz unar atool file

# 6. Encrypted swap with a new random key each boot (OpenRC reads conf.d, not crypttab)
sed -i -E '/[[:space:]]swap[[:space:]]/d' /etc/fstab
echo "/dev/mapper/swap none swap defaults 0 0" >> /etc/fstab
cat <<EOF>> /etc/conf.d/dmcrypt

swap=swap
source='/dev/disk/by-partlabel/SWAP'
options='--cipher aes-xts-plain64 --key-size 256 --key-file /dev/urandom'
EOF

# 7. Configure OpenRC Services
rc-update add dmcrypt boot
rc-update add elogind boot
rc-update add chronyd default
rc-update add NetworkManager default
rc-update add bluetoothd default
rc-update add sshd default
rc-update add ufw default
rc-update add acpid default
rc-update add cronie default
rc-update add dbus default

# Firewall setup
ufw default deny incoming
ufw default allow outgoing
ufw limit ssh
sed -i 's/^ENABLED=.*/ENABLED=yes/' /etc/ufw/ufw.conf

# Weekly TRIM cron job
echo "@weekly root fstrim -av" > /etc/cron.d/fstrim
chmod 644 /etc/cron.d/fstrim

# 8. Configure mkinitcpio (ext4, Encryption, USB, NVIDIA)
sed -i 's/^MODULES=(.*)/MODULES=(usbhid atkbd nvidia nvidia_modeset nvidia_uvm nvidia_drm)/' /etc/mkinitcpio.conf
sed -i 's/^HOOKS=(.*)/HOOKS=(base udev keyboard autodetect modconf kms keymap block encrypt filesystems fsck)/' /etc/mkinitcpio.conf

mkinitcpio -P

# 9. Configure GRUB Bootloader with LUKS UUID
ROOT_PART_UUID=$(blkid -s UUID -o value /dev/nvme0n1p3)

cat <<EOF>> /etc/default/grub
GRUB_ENABLE_CRYPTODISK=y
GRUB_CMDLINE_LINUX_DEFAULT="loglevel=3 quiet zswap.enabled=1 cryptdevice=UUID=${ROOT_PART_UUID}:main:allow-discards root=/dev/mapper/main nvidia-drm.modeset=1"
EOF

grub-install --target=x86_64-efi --efi-directory=/boot --bootloader-id=GRUB --recheck
grub-mkconfig -o /boot/grub/grub.cfg

# Unblock radio devices before exit
rfkill unblock all || true

echo "Configuration complete! You can now exit and reboot."
