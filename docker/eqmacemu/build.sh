#!/bin/bash

# ./build.sh q
#    To build checksum disabled variant
# ./build.sh
#    To build regular image
#
# Build context is the repo root (server/, quests/, docker/config/ are copied in).
# Maps come from a separate checkout of https://github.com/EQMacEmu/Maps,
# default ../Maps next to this repo; override with MAPS_DIR=/path/to/Maps

cd "$(dirname "$0")/../.." || exit 1
MAPS_DIR="${MAPS_DIR:-../Maps}"
[ -d "$MAPS_DIR" ] || { echo "Maps checkout not found at $MAPS_DIR (set MAPS_DIR)"; exit 1; }

if [ "$1" == "q" ]; then
  docker build --progress=plain --build-arg DISABLE_CHECKSUM=true -f docker/eqmacemu/Dockerfile --build-context maps="$MAPS_DIR" -t eqmacemu/eqmacemu:q-latest .
else
  docker build --progress=plain -f docker/eqmacemu/Dockerfile --build-context maps="$MAPS_DIR" -t eqmacemu/eqmacemu:latest .
fi
