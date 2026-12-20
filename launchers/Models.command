#!/bin/zsh
cd "${0:A:h:h}"
exec ./Play.command game/studio/studio.tscn "$@"
