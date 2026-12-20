#!/bin/zsh
set -e
cd "${0:A:h:h}"
export PATH="/opt/homebrew/bin:/usr/local/bin:$PATH"
mode=--highlights
if [[ "$1" == --saved ]]; then mode=--saved; fi
mkdir -p Highlights
touch Highlights/.gdignore
name="$PWD/Highlights/Cup-${mode#--}-$(date +%Y%m%d-%H%M%S)-$$"
temp=$(mktemp -d "${TMPDIR:-/tmp}/MountainCup.XXXXXXXX")
echo "Recording the in-game cameras. Intermediate video in $temp"
./Play.command --write-movie "$temp/reel.avi" --fixed-fps 30 --disable-vsync -- --record "$mode"
if command -v ffmpeg >/dev/null; then
  ffmpeg -v error -n -i "$temp/reel.avi" -c:v libx264 -crf 18 -pix_fmt yuv420p -c:a aac -b:a 192k -movflags +faststart "$name.mp4"
  echo "Saved $name.mp4"
  unlink "$temp/reel.avi"
else
  mv -n "$temp/reel.avi" "$name.avi"
  echo "Saved $name.avi"
fi
