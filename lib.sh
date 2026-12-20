# Helpers shared by status.sh and popup.sh: bars, sparklines, menus.
# tmux jobs may start with a bare PATH: the WSL tools are added explicitly (no-ops elsewhere).
shopt -s extglob
PATH=$PATH:/usr/lib/wsl/lib:/mnt/c/WINDOWS/System32/WindowsPowerShell/v1.0
# Colours travel as \2rrggbb\3 … \2-\3 markers, turned into tmux styles by menu() after '#' is escaped.
grad() {  # 0-100 → hex on green → yellow → red
  local p=$(( $1 > 100 ? 100 : ($1 < 0 ? 0 : $1) )) a b t
  if (( p < 50 )); then a=(166 227 161) b=(249 226 175) t=$(( p * 2 )); else a=(249 226 175) b=(243 139 168) t=$(( (p - 50) * 2 )); fi
  printf '%02x%02x%02x' $(( a[0] + (b[0] - a[0]) * t / 100 )) $(( a[1] + (b[1] - a[1]) * t / 100 )) $(( a[2] + (b[2] - a[2]) * t / 100 ))
}
bar() {  # bar PCT [WIDTH] [LEVEL]: btop-like gradient in 3 bands (tmux counts style bytes against the screen width);
         # LEVEL paints the whole fill in one colour (e.g. battery: full = green)
  local p=$1 w=${2:-12} i col prev= out=
  for (( i = 0; i < w; i++ )); do
    if (( i * 100 / w < p )); then col=$(grad ${3:-$(( i * 3 / w * 40 + 10 ))}); else col=585b70; fi
    [[ $col != "$prev" ]] && out+=$'\2'$col$'\3' && prev=$col
    (( i * 100 / w < p )) && out+='■' || out+='·'
  done
  printf '%s\2-\3' "$out"
}
spark() {  # spark V... (integers): braille sparkline as in btop, 2 values per char, 4 levels, 3 colour bands
  local -a v=("$@") L=(0 64 68 70 71) R=(0 128 160 176 184) C=($(grad 10) $(grad 50) $(grad 90))
  local top=1 x i a b hi col prev= out= ch
  for x in "${v[@]}"; do (( x > top )) && top=$x; done
  (( ${#v[@]} % 2 )) && v+=(0)
  for (( i = 0; i < ${#v[@]}; i += 2 )); do
    a=$(( v[i] ? 1 + (v[i] * 4 / (top + 1)) : 0 )); b=$(( v[i + 1] ? 1 + (v[i + 1] * 4 / (top + 1)) : 0 ))
    hi=$(( v[i] > v[i + 1] ? v[i] : v[i + 1] ))
    if (( hi )); then x=$(( hi * 100 / top / 34 )); col=${C[x]}; else col=585b70; fi
    [[ $col != "$prev" ]] && out+=$'\2'$col$'\3' && prev=$col
    x=$(( L[a] + R[b] ))  # U+2800+x as raw UTF-8: printf \u needs a UTF-8 locale, tmux jobs may have none
    printf -v ch '\\xe2\\x%x\\x%x' $(( 0xa0 + x / 64 )) $(( 0x80 + x % 64 )); printf -v ch "$ch"; out+=$ch
  done
  printf '%s\2-\3' "$out"
}
HIST=/tmp/tmux-hist.$UID  # one line per status refresh: epoch then the integer samples
hist_add() { echo "$(date +%s) $*" >> $HIST; (( RANDOM % 20 )) || { tail -n 2000 $HIST > $HIST.tmp && mv $HIST.tmp $HIST; }; }
hist() {  # hist FIELD [MINUTES] [POINTS]: bucket averages, oldest first (fields count from 1 after the epoch);
  # an empty bucket repeats the one before it, once: narrow buckets may fall between two samples
  awk -v f=$(( $1 + 1 )) -v span=$(( ${2:-60} * 60 )) -v n=${3:-24} -v now=$(date +%s) '
    { k = int((now - $1) * n / span); if (k >= 0 && k < n) { s[k] += $f; c[k]++ } }
    END { for (k = n - 1; k >= 0; k--) { j = !c[k] && c[k + 1] ? k + 1 : k; printf "%d ", c[j] ? s[j] / c[j] : 0 } }' $HIST 2>/dev/null
}
c() { printf '\2%s\3%s\2-\3' "$(grad "$1")" "$2"; }  # c LEVEL TEXT
h() { printf '\1%s\n' "$*"; }
graph() { printf '\4%s\4%s\n' "$1" "${*:2}"; }  # graph LABEL FIELD|VALUES...: last hour of a hist field, or values, drawn by menu() at its width
show() {  # show TITLE CLIENT ITEMS...: replace this script's menu. @monitor names the open segment, for status.sh to highlight.
  # display-menu returns when its menu closes; the id tells a real close from a replacement by the next frame.
  # A real close sets @closed$$, and set -o then fails and drops the rest: a late frame cannot reopen a closed menu
  local id=$BASHPID.$RANDOM
  tmux set -go @closed$$ 1 \; set -gu @closed$$ \; set -g @monitor "${1%% *}" \; set -g @monitor_id $id \; \
    display-popup -C -c "$2" \; display-menu -c "$2" -x '#{client_width}' -y S -T "#[align=centre] $1 " -- "${@:3}" \; \
    if -F "#{==:#{@monitor_id},$id}" "set -gu @monitor ; set -g @closed$$ 1"
}
menu() {  # menu TITLE CLIENT < lines; -x: R would mean the active pane's edge, a too-large x clamps to the terminal's
  # tmux adds a '>' when the bytes of a line, colours included, exceed the screen width: end makes it an unused list marker
  local items=() lines l w=0 p n i v pts LC_ALL=C.UTF-8 end='#[list=on]#[list=left-marker]'
  mapfile -t lines
  for l in "${lines[@]}"; do
    [[ $l == $'\4'* ]] && continue
    l=${l//$'\2'+([^$'\3'])$'\3'/}; l=${l#$'\1'}; (( ${#l} > w )) && w=${#l}
  done
  for l in "${lines[@]}"; do
    if [[ $l == $'\4'* ]]; then
      l=${l#?}; p=${l##*$'\4'}; l=${l%%$'\4'*}; n=$(( (w - ${#l} - 1) * 2 ))
      case $p in
        '') ;;
        *' '*) v=($p) pts=(); for (( i = 0; i < n; i++ )); do pts+=(${v[i * ${#v[@]} / n]}); done; l+=$(spark ${pts[@]}) ;;
        *) l+=$(spark $(hist $p 60 $n)) ;;
      esac
    fi
    l=${l//#/##}; l=${l//$'\2-\3'/#[fg=default]}
    while [[ $l =~ $'\2'([0-9a-f]{6})$'\3' ]]; do l=${l//"${BASH_REMATCH[0]}"/#[fg=#${BASH_REMATCH[1]}]}; done
    case $l in
      '') items+=('') ;;
      $'\1'*) items+=("-#[nodim,bold,fg=#89dceb]${l#?}$end" '' '') ;;
      *) items+=("-#[nodim]$l$end" '' '') ;;
    esac
  done
  show "$1" "$2" "${items[@]}"
}
loading_frame() {  # loading_frame N TEXT: spinner in a cycling colour, then a highlight sweeping TEXT (styles only on change)
  local i=$1 t=$2 sp=(⣾ ⣽ ⣻ ⢿ ⡿ ⣟ ⣯ ⣷) pal=(89dceb 74c7ec 89b4fa b4befe cba6f7 f5c2e7 f38ba8 fab387) j d col prev= out
  out="#[fg=#${pal[i % 8]}]${sp[i % 8]} "
  for (( j = 0; j < ${#t}; j++ )); do
    d=$(( j - i % (${#t} + 6) + 2 )); d=${d#-}
    if (( d < 1 )); then col=f5e0dc; elif (( d < 3 )); then col=89dceb; else col=6c7086; fi
    [[ $col != "$prev" ]] && out+="#[fg=#$col]" && prev=$col
    out+=${t:j:1}
  done
  printf -- '-#[nodim]%s' "$out"
}
open_menu() {  # open_menu SEGMENT CLIENT [LIVE_SECONDS]: a "loading" menu at once, replaced by details() when ready;
  # live menus redraw until closed. display-menu blocks while its menu is open, so a dead pid means the user closed it;
  # it is a no-op while another menu shows, hence display-popup -C (closes any overlay), in the same tmux call or it flickers. The lock drops repeated clicks while loading.
  exec 9>/tmp/tmux-menu.$UID.lock
  flock -n 9 || return 0
  local title=$1 pid= out
  [ -n "$3" ] && title+=" · live"
  local tmp i=0 first=1
  tmp=$(mktemp)
  while :; do
    [ -n "$3" ] && tmux refresh-client -S -t "$2"  # bar #() jobs rerun: bar and menu show the same sample
    if (( first )); then  # animate a loading menu until details() is done; closing it cancels
      ( details "$1" 2>/dev/null > "$tmp"; echo done > "$tmp.ok" ) 9>&- &
      local job=$!
      for (( i = 0; i < 10; i++ )); do [ -e "$tmp.ok" ] && break; sleep 0.03; done  # fast details need no loading menu
      while [ ! -e "$tmp.ok" ]; do
        if [ -n "$pid" ]; then kill -0 $pid 2>/dev/null || { kill $job 2>/dev/null; rm -f "$tmp" "$tmp.ok"; tmux set -gu @closed$$; return 0; }; fi
        show "$title" "$2" "$(loading_frame $i "loading $1…")" '' '' 9>&- &
        pid=$!; i=$(( i + 1 )); sleep 0.12
      done
      out=$(< "$tmp"); rm -f "$tmp" "$tmp.ok"; first=0
    else
      out=$(details "$1" 2>/dev/null)
    fi
    [ -n "$pid" ] && ! kill -0 $pid 2>/dev/null && break
    exec 9>&-
    menu "$title" "$2" <<< "$out" &
    pid=$!
    [ -n "$3" ] || break
    sleep "$3"
    kill -0 $pid 2>/dev/null || break
  done
  wait $pid; tmux set -gu @closed$$
}
mem_bars() {  # RAM, swap and memory-stall bars from /proc
  local t a st sf psi
  read -r t a st sf < <(awk '/^MemTotal/{t=$2} /^MemAvailable/{a=$2} /^SwapTotal/{st=$2} /^SwapFree/{sf=$2} END{print t, a, st, sf}' /proc/meminfo)
  psi=$(awk -F'[= ]' '/^some/{print $3}' /proc/pressure/memory)
  printf 'RAM   %s %3d %%  %s / %s\n' "$(bar $(( 100 * (t - a) / t )))" $(( 100 * (t - a) / t )) "$(numfmt --to=iec $(( (t - a) * 1024 )))" "$(numfmt --to=iec $(( t * 1024 )))"
  (( st )) && printf 'swap  %s %3d %%  %s / %s\n' "$(bar $(( 100 * (st - sf) / st )))" $(( 100 * (st - sf) / st )) "$(numfmt --to=iec $(( (st - sf) * 1024 )))" "$(numfmt --to=iec $(( st * 1024 )))"
  printf 'stall %s %s %%  (time stalled waiting for memory, 10 s)\n' "$(bar $(( ${psi%.*} * 5 )))" "$psi"
}
load_bars() {
  local n=$(nproc) l i=0 lbl=(1 5 15)
  for l in $(cut -d' ' -f1-3 /proc/loadavg); do
    printf '%2s min %s %5s\n' "${lbl[i++]}" "$(bar $(awk -v l=$l -v n=$n 'BEGIN{printf "%d", 100*l/n}'))" "$l"
  done
}
top_cpu() {  # instantaneous, coloured by % of one core
  top -bn2 -d0.5 -o %CPU -w 100 | awk '/^ *PID/{n++} n==2 && !/PID/{print $9, $1, $12}' | head -${1:-8} |
    while read -r p pid cmd; do printf '%s %7s  %s\n' "$(c "${p%.*}" "$(printf '%6s %%' "$p")")" "$pid" "$cmd"; done
}
top_rss() {
  local t=$(awk '/^MemTotal/{print $2}' /proc/meminfo)
  ps -eo rss=,pid=,comm= --sort=-rss | head -${1:-8} |
    while read -r r pid cmd; do printf '%s %7s  %s\n' "$(c $(( 500 * r / t )) "$(printf '%7s' "$(numfmt --to=iec $(( r * 1024 )))")")" "$pid" "$cmd"; done
}
