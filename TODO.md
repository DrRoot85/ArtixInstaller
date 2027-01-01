sudo pacman -S waybar matugen swaybg rofi foot pipewire wireplumber pipewire-pulse \
  xdg-desktop-portal-wlr brightnessctl ttf-jetbrains-mono-nerd
yay -S mangowm-git
bash mango-setup.sh


sudo pacman -S grim slurp wl-clipboard cliphist wf-recorder satty dunst
bash mango-mybinds.sh

dbus-run-session mango
