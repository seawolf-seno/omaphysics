#!/usr/bin/env bash
# Copy the plugin's runtime files into the Omarchy plugin folder and put it
# on the bar. Rerun after any change.
#
# The new copy is built and validated in a folder beside the installed one,
# then swapped in, so a failure at any step leaves the installed plugin as it
# was. A folder that isn't a copy made by this script is never touched.
set -euo pipefail
id="seawolf.omaphysics"
src="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
plugins="${XDG_CONFIG_HOME:-$HOME/.config}/omarchy/plugins"
dest="$plugins/$id"

refuse() { echo "install.sh: $*" >&2; exit 1; }

if [[ -L $dest ]]; then
  refuse "$dest is a symlink; remove it first: omarchy plugin remove $id"
elif [[ -e $dest ]]; then
  [[ -d $dest ]] || refuse "$dest is not a folder; move it away first"
  [[ ! -e $dest/.git ]] || refuse "$dest was added with git; update it with: omarchy plugin update $id"
  [[ $(jq -r '.id' "$dest/manifest.json" 2>/dev/null) == "$id" ]] ||
    refuse "$dest is not a copy of Omaphysics; move it away first"
fi

mkdir -p "$plugins"
work="$(mktemp -d "$plugins/.$id.install.XXXXXX")"
cleanup() {
  # Interrupted between the two moves: put the old copy back.
  if [[ -d $work/old && ! -e $dest ]]; then mv -T -- "$work/old" "$dest" || { echo "install.sh: the previous copy is in $work/old" >&2; return; }; fi
  rm -rf -- "$work"
}
trap cleanup EXIT
trap 'exit 130' INT TERM HUP

mkdir "$work/new"
rsync -a \
  --include='manifest.json' --include='*.qml' --include='Tutor.js' --include='Sims.js' --include='Plot.js' \
  --include='i18n/***' --include='data/***' --include='LICENSE' --include='NOTICE.md' --include='README.md' \
  --exclude='*' "$src/" "$work/new/"
omarchy plugin validate "$work/new"

if [[ -e $dest ]]; then mv -T -- "$dest" "$work/old"; fi
mv -T -- "$work/new" "$dest"

omarchy-shell shell rescanPlugins >/dev/null 2>&1 || true
omarchy-shell shell reloadPlugins >/dev/null 2>&1 || true
if [[ ${1:-} != "--no-bar" ]]; then
  omarchy bar put "$id" --section right >/dev/null 2>&1 || true
fi
echo "Installed to $dest"
