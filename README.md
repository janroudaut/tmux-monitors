# tmux-monitors

Load, memory, disks, battery, GPU, containers… in the tmux status bar. **Click one** and a live menu opens
with gradient bars, an hour of history as braille sparklines, and the processes behind the
number. Its segment stays lit while the menu is open; click anywhere to close it. Plain bash, no plugin manager.

![The GPU menu opened from the tmux status bar: load, VRAM, power and temperature bars, then an hour of history](img/gpu.png)

## Install

```sh
git clone https://github.com/janroudaut/tmux-monitors.git ~/.config/tmux-monitors
```

```tmux
# ~/.tmux.conf
set -g @monitors "load mem batt gpu"     # yours, in your order
source-file ~/.config/tmux-monitors/tmux-monitors.conf
```

Needs Linux or WSL, tmux 3.4 or later (tested on 3.5a) and a true-colour terminal. The `.conf` is short:
it turns the mouse on and sets `status-right`. If you already have one, put this where you like in it:

```tmux
#('#{@monitors_dir}/status.sh' #{@monitors})
```

## Segments

| Name | In the bar | In the menu |
|---|---|---|
| `load` | 1 min load | 1, 5 and 15 min against the cores, last hour, top CPU |
| `mem` | memory, swap, stall time when there is some | last hour, top memory and swap users |
| `disk` | the fullest disk | all of them |
| `batt` | charge | state, time left |
| `gpu` | power, load, VRAM (NVIDIA) | temperature, throttling, last hour |
| `docker` | running containers, red if one is ill | status of each, top CPU and memory |
| `f2b` | banned addresses (root only) | per jail |
| `units` | failed systemd units | which ones |
| `reboot` | a reboot is pending (Debian, Ubuntu) | why |

**A segment with nothing to say hides itself**: no GPU, no battery, no failed unit, nothing in the
bar. So the same list works on a laptop and on a server.

![The load menu](img/load.png)

![The memory menu](img/mem.png)

![The battery menu](img/batt.png)

## Make it yours

Your files live in `~/.config/tmux-monitors.d/`, so `git pull` never touches them.

**A new segment is one file** with two functions: `status` prints the bar text, `details` prints the
menu. This one is complete; save it as `~/.config/tmux-monitors.d/net`, then add `net` to `@monitors`:

```sh
COLOR='#94e2d5' LIVE=2     # LIVE: refresh the open menu every 2 s; leave it out for a still one
status() { local n; n=$(ss -Htn state established | wc -l); hist_add net "$n"; echo "net $n"; }
details() {
  h "Connections, last hour"; graph '' net; echo
  h "Busiest ports"; ss -Htn state established | awk '{sub(/.*:/, "", $4); print $4}' | sort | uniq -c | sort -rn | head -5
}
```

See it without leaving your terminal, errors included:

```sh
~/.config/tmux-monitors/preview net
```

What you can use in there:

| Helper | Draws |
|---|---|
| `h TEXT` | a title; an empty line draws a separator |
| `bar PERCENT [WIDTH]` | `■■■■■·······`, green to red |
| `c PERCENT TEXT` | text coloured by level |
| `hist_add KEY INTEGER` | nothing: keeps one sample, call it from `status` |
| `graph LABEL KEY` | the last hour of that key, at the menu's full width |

**To change a bundled segment**, copy it from `segments/` to your folder under the same name: yours wins.

**The GPU power bar** is scaled on the limit `nvidia-smi` reports. Laptops often never reach it: put the real
one in `tmux.conf` with `set-environment -g GPU_MAX_W 115`.

**Colours** go in `~/.config/tmux-monitors.d/theme.sh`:

```sh
COLORS[gpu]='#ff79c6' LIT='#44475a' SEP=' '     # one segment, the open one, between segments
LOW=(80 250 123) MID=(241 250 140) HIGH=(255 85 85)     # the gradient, in RGB
```

Segment names: letters, digits, `-` and `_`, 11 characters at most (a tmux limit). Your files are
bash, run by your tmux: read before you copy someone else's.

## Files

| File | What |
|---|---|
| `status.sh` | the bar |
| `popup.sh` | the menu behind each segment |
| `preview` | both, in your terminal |
| `lib.sh` | settings, gradients, bars, sparklines, loading animation, menus |
| `segments/` | one file per segment |

## License

[WTFPL](http://www.wtfpl.net/) — Do What The Fuck You Want To Public License. See `LICENSE`.
