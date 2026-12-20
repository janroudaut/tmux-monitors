#!/bin/bash
# Menu of a clicked segment; a menu and not a popup, so that a click anywhere closes it. Usage: popup.sh mon-<segment> <client>
. "$(dirname "$0")/lib.sh"
load_segment "${1#mon-}" && open_menu "${1#mon-}" "$2" "$LIVE"
exit 0  # run-shell shows any failure in the active pane and freezes it in view mode
