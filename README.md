# tmux-monitors

Load, memory, battery and GPU in the tmux status bar. **Click one** and a live menu opens
with gradient bars, an hour of history as braille sparklines, and the processes behind the
number. Click anywhere to close it. Plain bash, no plugin manager.

![The GPU menu opened from the tmux status bar: load, VRAM, power and temperature bars, then an hour of history](img/gpu.png)

Four segments, four menus. Load, memory and GPU refresh every 2 seconds while open.

**Load**: 1, 5 and 15 minutes against the number of cores, the last hour, the top CPU processes.

![The load menu](img/load.png)

**Memory**: RAM, swap, time stalled waiting for memory, the last hour, the top memory and swap users.

![The memory menu](img/mem.png)

**Battery**: charge, state, and the time left when unplugged.

![The battery menu](img/batt.png)

**GPU** (first picture): load, VRAM, power, temperature, why it is throttled, the last hour.

## Install

```sh
git clone <this repo> ~/.config/tmux-monitors
echo 'source-file ~/.config/tmux-monitors/tmux-monitors.conf' >> ~/.tmux.conf
```

Needs tmux 3.4 or later with the mouse on, a true-colour terminal, and `nvidia-smi` for the GPU part.
The battery is read through Windows for now, so it only shows under WSL.
If `nvidia-smi` reports no power limit, the bar assumes 150 W: `set-environment -g GPU_MAX_W 115` in `tmux.conf` changes it.

A stray `>` at the end of some lines means the terminal is too narrow: tmux counts colour codes
in the width of a menu line. 230 columns is enough, 170 is not.

| File | What |
|---|---|
| `status.sh` | the bar; also records one line of history per refresh |
| `popup.sh` | the menu behind each segment |
| `lib.sh` | gradients, bars, sparklines, loading animation, menus |

## License

[WTFPL](http://www.wtfpl.net/) — Do What The Fuck You Want To Public License. See `LICENSE`.
