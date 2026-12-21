#!/bin/bash
# Screenshot every view of the Omaphysics panel, the way `omarchy agent look
# plugin` does for the bar widget: a floating window that takes no focus and
# closes when done, the current theme, and the running shell untouched.
# Progress goes to a scratch folder, never ~/.local/state/omaphysics.
#
#   preview/look.sh [out-dir]          → out-dir/01-home.png … and errors
set -uo pipefail
plugin=$(realpath "$(dirname "${BASH_SOURCE[0]}")/..")
out=$(realpath -m "${1:-$plugin/preview/shots}")
mkdir -p "$out"
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
mkdir -p "$work/config" "$work/state"
for item in "$OMARCHY_PATH"/shell/*; do
  [[ $(basename "$item") == "shell.qml" ]] || ln -s "$item" "$work/config/$(basename "$item")"
done
sed -e "s|@PANEL@|file://$plugin/Panel.qml|" -e "s|@OUT@|$out|" "$plugin/preview/Preview.qml" > "$work/config/shell.qml"
command="export HOME=${HOME@Q} XDG_STATE_HOME=${work@Q}/state OMARCHY_PATH=${OMARCHY_PATH@Q} QT_QPA_PLATFORMTHEME= QT_STYLE_OVERRIDE=; exec timeout 150 quickshell -p ${work@Q}/config --no-color >${work@Q}/log 2>&1"
hyprctl dispatch "hl.dsp.exec_cmd($(jq -Rn --arg c "bash -c ${command@Q}" '$c'), { float = true, no_initial_focus = true })" >/dev/null
for _ in {1..300}; do
  grep -qE "PREVIEW_DONE|PREVIEW_ERROR" "$work/log" 2>/dev/null && break
  sleep 0.5
done
sleep 0.3
pgrep -f -- "quickshell -p $work/config" | xargs -r kill 2>/dev/null
cp "$work/log" "$out/log.txt" 2>/dev/null
ls "$out"/*.png 2>/dev/null
grep -E "WARN|ERROR|PREVIEW_ERROR|TypeError|ReferenceError" "$work/log" | grep -v "Theme\|qt.svg" | sed -E 's/^ *(WARN|ERROR)[^:]*: //' | sort -u | head -40
