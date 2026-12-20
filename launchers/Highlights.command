#!/bin/zsh
cd "${0:A:h:h}" || exit 1
print 'Mountain Cup • Starting AI highlights'
print 'Press R to replay, or Space to pause.'
if [[ "$1" == --check ]]; then
  exec ./Play.command --headless --fixed-fps 30 --quit-after 1100 -- --highlights --record
fi
./Play.command -- --highlights
result=$?
if (( result != 0 )); then
  print -u2 "Highlights could not start or stopped unexpectedly (exit $result)."
  if [[ -t 0 ]]; then read -r '?Press Return to close.'; fi
fi
exit $result
