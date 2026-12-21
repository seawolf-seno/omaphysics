#!/usr/bin/env bash
# Copy the plugin's runtime files into the Omarchy plugin folder and put it
# on the bar. Rerun after any change; the shell reloads the plugin on save.
set -euo pipefail
src="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
dest="${XDG_CONFIG_HOME:-$HOME/.config}/omarchy/plugins/seawolf.omaphysics"
mkdir -p "$dest"
rsync -a --delete \
  --include='manifest.json' --include='*.qml' --include='Tutor.js' --include='Sims.js' --include='Plot.js' \
  --include='i18n/***' --include='data/***' --include='LICENSE' --include='NOTICE.md' --include='README.md' \
  --exclude='*' "$src/" "$dest/"
omarchy plugin validate "$dest"
if [[ ${1:-} != "--no-bar" ]]; then
  omarchy bar put seawolf.omaphysics --section right >/dev/null 2>&1 || true
fi
echo "Installed to $dest"
