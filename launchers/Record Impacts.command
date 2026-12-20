#!/bin/zsh
set -e
cd "${0:A:h:h}"
mkdir -p Highlights
tmp=$(mktemp -d "${TMPDIR:-/tmp}/CupImpacts.XXXXXXXX")
file="$PWD/Highlights/AI-Impacts-$(date +%Y%m%d-%H%M%S).mp4"
extra=()
mode=()
if [[ "$1" == --goals ]]; then
  mode=(--goals)
  file="${file/AI-Impacts/AI-Goals}"
elif [[ "$1" == --abilities ]]; then
  mode=(--abilities)
  file="${file/AI-Impacts/AI-Abilities}"
elif [[ "$1" == --fixture ]]; then
  extra=(--quit-after 960)
  mode=(--fixture)
fi
./Play.command "${extra[@]}" --write-movie "$tmp/game.avi" --fixed-fps 30 --disable-vsync -- --impacts --record "${mode[@]}"
/opt/homebrew/bin/ffmpeg -v error -n -i "$tmp/game.avi" -c:v libx264 -crf 17 -pix_fmt yuv420p -c:a aac -b:a 192k -movflags +faststart "$file"
echo "Saved $file"
unlink "$tmp/game.avi"
