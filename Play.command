#!/bin/zsh
set -e
cd "${0:A:h}"
engine="$HOME/Applications/Godot.app/Contents/MacOS/Godot"
if [[ ! -x "$engine" ]]; then
  print -u2 "Cannot find Godot at $engine"
  exit 1
fi
# Refresh imported assets on the next explicit launch after an art pass.
for asset in assets/models/*.glb assets/audio/*.wav assets/textures/*.png; do
  if [[ project.godot -nt .godot/.cup-imported || ! -d .godot/imported || ! -f .godot/.cup-imported || "$asset" -nt .godot/.cup-imported ]]; then
    print "Refreshing game assets before launch…"
    "$engine" --headless --import
    touch .godot/.cup-imported
    break
  fi
done
print "Starting Godot in $PWD"
exec "$engine" "$@"
