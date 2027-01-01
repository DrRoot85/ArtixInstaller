#!/usr/bin/env bash
set -Eeuo pipefail

# ThinkPad P50 — NVIDIA Quadro M1000M (Maxwell) on Artix OpenRC + MangoWC (ext4-safe)
# Targets the 580xx legacy AUR split-package build without clobbering ext4 initramfs.

if [[ "${EUID:-$(id -u)}" -eq 0 ]]; then
    echo "Run this script as a normal user (it uses sudo where needed)." >&2
    exit 1
fi

BACKUP_DIR="$HOME/nvidia-backups/$(date +%Y%m%d-%H%M%S)"
WORKDIR="$HOME/nvidia-build"

echo "==> Backing up boot configs to $BACKUP_DIR"
mkdir -p "$BACKUP_DIR"
for f in /etc/mkinitcpio.conf /etc/default/grub; do
    [[ -f "$f" ]] && sudo cp -a "$f" "$BACKUP_DIR/"
done
sudo mkdir -p "$BACKUP_DIR/modprobe.d" "$BACKUP_DIR/modules-load.d"
sudo cp -a /etc/modprobe.d/. "$BACKUP_DIR/modprobe.d/" 2>/dev/null || true
sudo cp -a /etc/modules-load.d/. "$BACKUP_DIR/modules-load.d/" 2>/dev/null || true

echo "==> Detecting running kernel and matching headers"
KVER="$(uname -r)"
case "$KVER" in
    *-lts*)  HEADERS_PKG="linux-lts-headers" ;;
    *-zen*)  HEADERS_PKG="linux-zen-headers" ;;
    *-hardened*) HEADERS_PKG="linux-hardened-headers" ;;
    *)       HEADERS_PKG="linux-headers" ;;
esac
echo "Kernel: $KVER -> Headers: $HEADERS_PKG"

sudo pacman -S --needed --noconfirm base-devel dkms git "$HEADERS_PKG"

echo "==> Building and installing nvidia-580xx split packages"
mkdir -p "$WORKDIR"
if [[ ! -d "$WORKDIR/nvidia-580xx-utils/.git" ]]; then
    git clone https://aur.archlinux.org/nvidia-580xx-utils.git "$WORKDIR/nvidia-580xx-utils"
else
    git -C "$WORKDIR/nvidia-580xx-utils" pull --ff-only || true
fi
(
    cd "$WORKDIR/nvidia-580xx-utils"
    makepkg -si --needed
)

echo "==> Writing nouveau blacklist and module-load configs (idempotent)"
sudo install -d -m 0755 /etc/modprobe.d /etc/modules-load.d
cat <<'EOF' | sudo tee /etc/modprobe.d/blacklist-nouveau.conf >/dev/null
blacklist nouveau
options nouveau modeset=0
EOF

cat <<'EOF' | sudo tee /etc/modules-load.d/nvidia.conf >/dev/null
nvidia
nvidia_modeset
nvidia_uvm
nvidia_drm
EOF

echo "==> Merging Nvidia modules into /etc/mkinitcpio.conf (preserving ext4/existing modules)"
sudo python3 - <<'PY'
from pathlib import Path

path = Path("/etc/mkinitcpio.conf")
lines = path.read_text().splitlines(keepends=True)
nvidia_mods = ["nvidia", "nvidia_modeset", "nvidia_uvm", "nvidia_drm"]
out = []
updated = False

for line in lines:
    stripped = line.lstrip()
    if stripped.startswith("MODULES=("):
        indent = line[: len(line) - len(stripped)]
        inside = stripped[len("MODULES=(") :]
        close_idx = inside.rfind(")")
        if close_idx != -1:
            body = inside[:close_idx].strip()
            existing = body.split() if body else []
            # Drop btrfs if it was previously injected by the old script and not already in backups
            merged = list(existing)
            for m in nvidia_mods:
                if m not in merged:
                    merged.append(m)
            newline = "\n" if line.endswith("\n") else ""
            out.append(f"{indent}MODULES=({' '.join(merged)}){newline}")
            updated = True
            continue
    out.append(line)

if not updated:
    raise SystemExit("Could not find MODULES=(...) in /etc/mkinitcpio.conf")

path.write_text("".join(out))
PY

echo "==> Rebuilding initramfs"
sudo mkinitcpio -P

echo "==> Ensuring nvidia-drm.modeset=1 in /etc/default/grub"
sudo python3 - <<'PY'
import re
from pathlib import Path

path = Path("/etc/default/grub")
text = path.read_text()
param = "nvidia-drm.modeset=1"

def repl(match):
    prefix, val, quote = match.group(1), match.group(2), match.group(3)
    tokens = val.split()
    if param not in tokens:
        tokens.append(param)
    return f"{prefix}{' '.join(tokens)}{quote}"

new_text, count = re.subn(
    r'^(GRUB_CMDLINE_LINUX_DEFAULT=)("|\')(.*)\2$',
    repl,
    text,
    flags=re.MULTILINE,
)
if count == 0:
    raise SystemExit("Could not find GRUB_CMDLINE_LINUX_DEFAULT in /etc/default/grub")
path.write_text(new_text)
PY

echo "==> Regenerating GRUB config"
sudo grub-mkconfig -o /boot/grub/grub.cfg

echo "==> Checking OpenRC seat daemon and DRM groups"
if command -v rc-status >/dev/null 2>&1; then
    rc-status | grep -E "elogind|seatd" || echo "Warning: neither elogind nor seatd showed up in rc-status."
fi
sudo usermod -aG video,render,input "$USER"

echo "==> Done. Backups saved to: $BACKUP_DIR"
echo "After reboot, check: dkms status && cat /sys/module/nvidia_drm/parameters/modeset && nvidia-smi"
