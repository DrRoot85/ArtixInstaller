sudo pacman -S waybar matugen swaybg rofi foot pipewire wireplumber pipewire-pulse \
  xdg-desktop-portal-wlr brightnessctl ttf-jetbrains-mono-nerd
yay -S mangowm-git
bash mango-setup.sh


sudo pacman -S grim slurp wl-clipboard cliphist wf-recorder satty dunst
bash mango-mybinds.sh

dbus-run-session mango

yay -S awww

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



cat > ~/.config/mango/wall.sh <<'EOF'
#!/usr/bin/env bash
dir="$HOME/Pictures/Wallpapers"
pick=$(ls "$dir" | rofi -dmenu -p wallpaper) || exit 0
[ -n "$pick" ] || exit 0
awww img "$dir/$pick" --transition-type grow
matugen image "$dir/$pick" --source-color-index 0
EOF

sed -i '/swaybg/d' ~/.config/mango/autostart.sh
echo 'awww-daemon &' >> ~/.config/mango/autostart.sh



pacman -Sy
pacman -Si nvidia-580xx-settings libxnvctrl-580xx lib32-nvidia-580xx-utils lib32-opencl-nvidia-580xx >/dev/null



check also 
https://github.com/clem612/ryofiles



also Check 

https://github.com/haikal-hakim/athena
https://github.com/Abhra00/Matuprland


