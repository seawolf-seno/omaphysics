#!/usr/bin/env bash
# Copy the plugin's runtime files into the Omarchy plugin folder and put it
# on the bar. Rerun after any change.
#
# The new copy is built and validated in a folder beside the installed one,
# then swapped in, so a failure at any step leaves the installed plugin as it
# was. A folder that isn't a copy made by this script is never touched. Only one
# install runs at a time, and the old copy is deleted only once the new one is in.
set -euo pipefail
id="seawolf.omaphysics"
src="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
plugins="${XDG_CONFIG_HOME:-$HOME/.config}/omarchy/plugins"
dest="$plugins/$id"

refuse() { echo "install.sh: $*" >&2; exit 1; }

# Held on the plugin folder itself until the new copy is in (or, on failure,
# until this script ends), so checks, swap and rollback never overlap another
# install.
mkdir -p "$plugins"
exec {lock}<"$plugins"
flock -n "$lock" || refuse "another install is running; try again when it finishes"

if [[ -L $dest ]]; then
  refuse "$dest is a symlink; remove it first: omarchy plugin remove $id"
elif [[ -e $dest ]]; then
  [[ -d $dest ]] || refuse "$dest is not a folder; move it away first"
  [[ ! -e $dest/.git ]] || refuse "$dest was added with git; update it with: omarchy plugin update $id"
  [[ $(jq -r '.id' "$dest/manifest.json" 2>/dev/null) == "$id" ]] ||
    refuse "$dest is not a copy of Omaphysics; move it away first"
fi

swapped=""
work="$(mktemp -d "$plugins/.$id.install.XXXXXX")"
cleanup() {
  # The new copy didn't go in: put the old one back. If something else is in
  # its place by now, leave both and say where the old one is.
  if [[ -z $swapped && -d $work/old ]]; then
    if [[ -e $dest || -L $dest ]] || ! mv -T -- "$work/old" "$dest"; then
      echo "install.sh: the previous copy is kept in $work/old" >&2
      return
    fi
  fi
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
swapped=1

# Done with the plugin folder. Let go of the lock now, so nothing started
# below can inherit it and keep holding it.
exec {lock}<&-

omarchy-shell shell rescanPlugins >/dev/null 2>&1 || true
omarchy-shell shell reloadPlugins >/dev/null 2>&1 || true
if [[ ${1:-} != "--no-bar" ]]; then
  omarchy bar put "$id" --section right >/dev/null 2>&1 || true
fi
echo "Installed to $dest"
