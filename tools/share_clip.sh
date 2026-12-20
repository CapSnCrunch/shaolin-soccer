#!/bin/bash
set -eu
src="$1"
dest="$2"
seconds=$(ffprobe -v error -show_entries format=duration -of csv=p=0 "$src")
rate=$(awk -v d="$seconds" 'BEGIN {print int(9400*8/d-128)}')
tmp=$(mktemp -d)
for pass in 1 2; do
  opts=(-an -f null /dev/null)
  if [[ $pass == 2 ]]; then opts=(-c:a aac -b:a 112k -movflags +faststart "$dest"); fi
  ffmpeg -nostdin -v error -y -i "$src" -c:v libx264 -preset fast -threads 3 -b:v "${rate}k" -pix_fmt yuv420p -pass "$pass" -passlogfile "$tmp/log" "${opts[@]}"
done
ffprobe -v error -show_entries format=duration,size:stream=codec_name,width,height -of compact "$dest"
test "$(wc -c < "$dest")" -lt 10000000
