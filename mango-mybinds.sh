#!/usr/bin/env bash
# Your dwm + sxhkd binds for MangoWM. Run AFTER mango-setup.sh. Backs up first.
set -eu
D="$HOME/.config/mango"; mkdir -p "$D" "$HOME/.local/bin"; s=$(date +%s)
for f in config.conf autostart.sh; do [ -e "$D/$f" ] && cp "$D/$f" "$D/$f.bak-$s"; done

cat > "$D/config.conf" <<'EOF'
xkb_rules_layout=us,ara
new_is_master=1
default_master_factor=0.55
default_master_count=1
border_px=1
gap_inner_horizontal=20
gap_inner_vertical=10
gap_outer_horizontal=10
gap_outer_vertical=30
smart_gaps=0
sloppy_focus=1
tag_rule=id:*,layout_name:tile

window_rule=is_floating:1,app_id:(?i)gimp
window_rule=tags:9,app_id:firefox
window_rule=is_term:1,app_id:kitty
window_rule=no_swallow:1,app_id:wev

source_optional=~/.config/mango/colors.conf
exec_once=bash ~/.config/mango/autostart.sh

# ---- from dwm ----
bind=SUPER,p,spawn,rofi -show run
bind=SUPER+SHIFT,Return,spawn,kitty
bind=SUPER,v,spawn_shell,cliphist list | rofi -dmenu | cliphist decode | wl-copy
bind=SUPER,F11,switch_keyboard_layout
bind=NONE,XF86AudioMicMute,spawn,$HOME/.local/bin/volume --toggle-mic
bind=NONE,XF86AudioLowerVolume,spawn,$HOME/.local/bin/volume --dec
bind=NONE,XF86AudioRaiseVolume,spawn,$HOME/.local/bin/volume --inc
bind=NONE,XF86AudioMute,spawn,$HOME/.local/bin/volume --toggle
bind=SUPER,b,spawn,pkill -SIGUSR1 waybar
bind=SUPER,j,focusstack,next
bind=SUPER,k,focusstack,prev
bind=SUPER,i,incnmaster,+1
bind=SUPER,d,incnmaster,-1
bind=SUPER,h,setmfact,-0.05
bind=SUPER,l,setmfact,+0.05
bind=SUPER+SHIFT,h,resizewin,+0,+50
bind=SUPER+SHIFT,l,resizewin,+0,-50
bind=SUPER,Return,zoom
bind=SUPER,Tab,view,-1
bind=SUPER,q,killclient
bind=SUPER,t,setlayout,tile
bind=SUPER,f,setlayout,monocle
bind=SUPER,m,setlayout,dwindle
bind=SUPER,space,switch_layout
bind=SUPER+SHIFT,space,togglefloating
bind=SUPER,0,view,00
bind=SUPER+SHIFT,0,tag,1|2|3|4|5|6|7|8|9
bind=SUPER,comma,focusmon,left
bind=SUPER,period,focusmon,right
bind=SUPER+SHIFT,comma,tagmon,left
bind=SUPER+SHIFT,period,tagmon,right
bind=SUPER,r,toggleoverview
bind=SUPER+SHIFT,r,reload_config
bind=SUPER+SHIFT,q,reload_config
bind=SUPER+CTRL+SHIFT,q,quit

# gaps (moved to Super+Alt: they collided with tags and nmaster)
bind=SUPER+ALT,u,incgaps,1
bind=SUPER+ALT+SHIFT,u,incgaps,-1
bind=SUPER+ALT,0,togglegaps

# ---- from sxhkd ----
bind=SUPER,Escape,reload_config
bind=SUPER,e,spawn_shell,kitty yazi "$HOME"
bind=SUPER+SHIFT,e,spawn_shell,thunar "$HOME"
bind=SUPER+SHIFT,b,spawn,firefox
bind=SUPER+SHIFT,a,spawn,$HOME/.local/bin/wallheeavnrandom
bind=SUPER,w,spawn,$HOME/.local/bin/smooth
bind=SUPER+SHIFT,w,spawn,$HOME/.local/bin/setbgsmooth
bind=SUPER,a,spawn,$HOME/.local/bin/wallhaven random
bind=SUPER+SHIFT,p,spawn_shell,bash ~/.config/mango/wall.sh
bind=SUPER,s,spawn,subl
bind=SUPER,z,spawn,zeditor
bind=NONE,XF86MonBrightnessUp,spawn,$HOME/.local/bin/backlight --inc
bind=NONE,XF86MonBrightnessDown,spawn,$HOME/.local/bin/backlight --dec
bind=NONE,Print,spawn_shell,grim -g "$(slurp)" - | wl-copy
bind=SUPER,Print,spawn_shell,grim -g "$(slurp)" - | satty --filename -
bind=SUPER,F9,spawn,$HOME/.local/bin/wlrecord region
bind=NONE,XF86Tools,spawn,$HOME/.local/bin/wlrecord screen

mousebind=SUPER,btn_left,moveresize,curmove
mousebind=SUPER,btn_middle,togglefloating
mousebind=SUPER,btn_right,moveresize,curresize
EOF
for n in 1 2 3 4 5 6 7 8 9; do
  printf 'bind=SUPER,%s,view,%s\nbind=SUPER+SHIFT,%s,tag,%s\nbind=SUPER+CTRL,%s,toggleview,%s\nbind=SUPER+CTRL+SHIFT,%s,toggletag,%s\n' $n $n $n $n $n $n $n $n
done >> "$D/config.conf"

cat > "$HOME/.local/bin/wlrecord" <<'EOF'
#!/usr/bin/env bash
# press once to start, again to stop
pkill -INT -x wf-recorder && exit 0
mkdir -p "$HOME/Videos"
out="$HOME/Videos/$(date +%F_%H-%M-%S).mp4"
if [ "$1" = region ]; then
  g=$(slurp) || exit 0
  exec wf-recorder -g "$g" -f "$out"
fi
exec wf-recorder -f "$out"
EOF
chmod +x "$HOME/.local/bin/wlrecord"

[ -f "$D/autostart.sh" ] || { echo "Run mango-setup.sh first."; exit 1; }
grep -q cliphist "$D/autostart.sh" || printf 'wl-paste --watch cliphist store &\ndunst &\n' >> "$D/autostart.sh"
echo "Done. Reload with Super+Escape."
