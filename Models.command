#!/bin/zsh
cd "${0:A:h}"
exec ./Play.command studio.tscn "$@"
