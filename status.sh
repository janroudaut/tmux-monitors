#!/bin/bash
# tmux status text: the segments named as arguments, in order. A segment whose status() prints nothing is hidden.
. "$(dirname "$0")/lib.sh"
out=
for s in $*; do
  t=$(load_segment "$s" && t=$(status 2>/dev/null) && [ -n "$t" ] && printf '%s' "#[fg=$COLOR]$t")
  # tmux expands @monitor (set by lib.sh while a menu is open) at each redraw
  [ -n "$t" ] && out+="${out:+$SEP}#[range=user|mon-$s]#{?#{==:#{@monitor},$s},#[bg=$LIT],}$t#[norange]#[bg=default]"
done
printf '%s' "$out"
