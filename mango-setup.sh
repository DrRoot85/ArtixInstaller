#!/usr/bin/env bash
# MangoWM + Waybar + Matugen, dwm-style keys. Existing files are backed up.
set -eu
C="$HOME/.config"
mkdir -p "$C/mango" "$C/waybar" "$C/matugen/templates"
stamp=$(date +%s)
for f in mango/config.conf mango/autostart.sh mango/wall.sh waybar/config.jsonc waybar/style.css \
         matugen/config.toml mango/colors.conf waybar/colors.css; do
  [ -e "$C/$f" ] && cp "$C/$f" "$C/$f.bak-$stamp"
done

cat > "$C/mango/config.conf" <<'EOF'
xkb_rules_layout=us
new_is_master=1
default_master_factor=0.55
border_px=2
border_radius=6
gap_inner_horizontal=5
gap_inner_vertical=5
gap_outer_horizontal=10
gap_outer_vertical=10
sloppy_focus=1
animations=1

tag_rule=id:1,layout_name:tile
tag_rule=id:2,layout_name:tile
tag_rule=id:3,layout_name:tile
tag_rule=id:4,layout_name:tile
tag_rule=id:5,layout_name:tile
tag_rule=id:6,layout_name:tile
tag_rule=id:7,layout_name:tile
tag_rule=id:8,layout_name:tile
tag_rule=id:9,layout_name:tile

# matugen colors
source_optional=~/.config/mango/colors.conf
exec_once=bash ~/.config/mango/autostart.sh

# apps
bind=SUPER+SHIFT,Return,spawn,foot
bind=SUPER,p,spawn,rofi -show drun
bind=SUPER,w,spawn_shell,bash ~/.config/mango/wall.sh

# windows (dwm style)
bind=SUPER,j,focusstack,next
bind=SUPER,k,focusstack,prev
bind=SUPER,h,setmfact,-0.05
bind=SUPER,l,setmfact,+0.05
bind=SUPER,i,incnmaster,+1
bind=SUPER,d,incnmaster,-1
bind=SUPER,Return,zoom
bind=SUPER+SHIFT,c,killclient
bind=SUPER+SHIFT,space,togglefloating
bind=SUPER+SHIFT,f,togglefullscreen

# layouts
bind=SUPER,t,setlayout,tile
bind=SUPER,m,setlayout,monocle
bind=SUPER,s,setlayout,scroller
bind=SUPER,space,switch_layout

# session
bind=SUPER,b,spawn,pkill -SIGUSR1 waybar
bind=SUPER+SHIFT,r,reload_config
bind=SUPER+SHIFT,q,quit

# tags
bind=SUPER,Tab,view,-1
bind=SUPER,0,view,00
bind=SUPER+SHIFT,0,tag,1|2|3|4|5|6|7|8|9
EOF
for n in 1 2 3 4 5 6 7 8 9; do
  printf 'bind=SUPER,%s,view,%s\nbind=SUPER+SHIFT,%s,tag,%s\nbind=SUPER+CTRL,%s,toggleview,%s\nbind=SUPER+CTRL+SHIFT,%s,toggletag,%s\n' $n $n $n $n $n $n $n $n
done >> "$C/mango/config.conf"
cat >> "$C/mango/config.conf" <<'EOF'

# monitors
bind=SUPER,comma,focusmon,left
bind=SUPER,period,focusmon,right
bind=SUPER+SHIFT,comma,tagmon,left
bind=SUPER+SHIFT,period,tagmon,right

# media
bind=NONE,XF86AudioRaiseVolume,spawn,wpctl set-volume @DEFAULT_SINK@ 5%+
bind=NONE,XF86AudioLowerVolume,spawn,wpctl set-volume @DEFAULT_SINK@ 5%-
bind=NONE,XF86AudioMute,spawn,wpctl set-mute @DEFAULT_SINK@ toggle
bind=NONE,XF86MonBrightnessUp,spawn,brightnessctl s +5%
bind=NONE,XF86MonBrightnessDown,spawn,brightnessctl s 5%-

mousebind=SUPER,btn_left,moveresize,curmove
mousebind=SUPER,btn_right,moveresize,curresize
EOF

cat > "$C/mango/autostart.sh" <<'EOF'
#!/usr/bin/env bash
dbus-update-activation-environment WAYLAND_DISPLAY XDG_CURRENT_DESKTOP
pgrep -x pipewire >/dev/null || pipewire &
sleep 1
pgrep -x wireplumber >/dev/null || wireplumber &
pgrep -x pipewire-pulse >/dev/null || pipewire-pulse &
[ -f "$HOME/.config/wallpaper" ] && swaybg -m fill -i "$HOME/.config/wallpaper" &
waybar &
EOF

cat > "$C/mango/wall.sh" <<'EOF'
#!/usr/bin/env bash
# pick a wallpaper from ~/Pictures/Wallpapers and recolor everything
dir="$HOME/Pictures/Wallpapers"
pick=$(ls "$dir" | rofi -dmenu -p wallpaper) || exit 0
[ -n "$pick" ] || exit 0
ln -sf "$dir/$pick" "$HOME/.config/wallpaper"
pkill -x swaybg
swaybg -m fill -i "$HOME/.config/wallpaper" >/dev/null 2>&1 &
matugen image "$dir/$pick" --source-color-index 0
EOF

cat > "$C/waybar/config.jsonc" <<'EOF'
{
  "layer": "top",
  "position": "top",
  "height": 28,
  "modules-left": ["mango/workspaces", "mango/layout", "mango/window"],
  "modules-right": ["tray", "network", "wireplumber", "cpu", "memory", "battery", "clock"],
  "mango/workspaces": { "format": "{icon}", "hide-empty": true, "on-click": "activate", "on-click-right": "toggle" },
  "mango/layout": { "format": "{}" },
  "mango/window": { "format": "{}" },
  "network": { "format-wifi": "wifi {signalStrength}%", "format-ethernet": "eth", "format-disconnected": "offline" },
  "wireplumber": { "format": "vol {volume}%", "format-muted": "muted" },
  "cpu": { "format": "cpu {usage}%" },
  "memory": { "format": "ram {percentage}%" },
  "battery": { "format": "bat {capacity}%" },
  "clock": { "format": "{:%a %d %b  %H:%M}" }
}
EOF

cat > "$C/waybar/style.css" <<'EOF'
@import "colors.css";
* { font-family: "JetBrainsMono Nerd Font", monospace; font-size: 13px; border: none; min-height: 0; }
window#waybar { background: @surface; color: @on_surface; }
#workspaces button { padding: 0 8px; color: @on_surface; border-radius: 0; }
#workspaces button.active { background: @primary; color: @on_primary; }
#workspaces button.urgent { background: @error; color: @on_error; }
#layout, #window, #tray, #network, #wireplumber, #cpu, #memory, #battery, #clock { padding: 0 10px; }
#layout, #clock { color: @primary; }
EOF

# fallback colors until matugen runs
printf '@define-color %s %s;\n' surface '#1e1e2e' on_surface '#cdd6f4' primary '#89b4fa' \
  on_primary '#1e1e2e' error '#f38ba8' on_error '#1e1e2e' > "$C/waybar/colors.css"
printf 'focus_color=0x89b4faff\nborder_color=0x45475aff\n' > "$C/mango/colors.conf"

cat > "$C/matugen/templates/mango.conf" <<'EOF'
root_color=0x{{colors.surface.default.hex_stripped}}ff
border_color=0x{{colors.outline_variant.default.hex_stripped}}ff
focus_color=0x{{colors.primary.default.hex_stripped}}ff
urgent_color=0x{{colors.error.default.hex_stripped}}ff
EOF

cat > "$C/matugen/templates/waybar.css" <<'EOF'
@define-color surface {{colors.surface.default.hex}};
@define-color on_surface {{colors.on_surface.default.hex}};
@define-color primary {{colors.primary.default.hex}};
@define-color on_primary {{colors.on_primary.default.hex}};
@define-color error {{colors.error.default.hex}};
@define-color on_error {{colors.on_error.default.hex}};
EOF

cat > "$C/matugen/config.toml" <<'EOF'
[config]

[templates.mango]
input_path = "~/.config/matugen/templates/mango.conf"
output_path = "~/.config/mango/colors.conf"
post_hook = "mmsg dispatch reload_config"

[templates.waybar]
input_path = "~/.config/matugen/templates/waybar.css"
output_path = "~/.config/waybar/colors.css"
post_hook = "pkill -SIGUSR2 waybar"
EOF
echo "Done. Put wallpapers in ~/Pictures/Wallpapers, start mango, press Super+W."
