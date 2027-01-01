sudo pacman -S waybar matugen swaybg rofi foot pipewire wireplumber pipewire-pulse \
  xdg-desktop-portal-wlr brightnessctl ttf-jetbrains-mono-nerd
yay -S mangowm-git
bash mango-setup.sh


sudo pacman -S grim slurp wl-clipboard cliphist wf-recorder satty dunst
bash mango-mybinds.sh

dbus-run-session mango



cp ~/.config/waybar/config.jsonc ~/.config/waybar/config.jsonc.old
cp ~/.config/waybar/style.css ~/.config/waybar/style.css.old
cp ~/Downloads/config.jsonc ~/Downloads/style.css ~/.config/waybar/
sudo pacman -S playerctl blueman network-manager-applet



cat >> ~/.config/mango/config.conf <<'EOF'
blur=1
blur_layer=1
blur_optimized=1
EOF
mmsg dispatch reload_config
pkill -x waybar; waybar &
