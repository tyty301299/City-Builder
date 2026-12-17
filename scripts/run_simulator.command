#!/bin/zsh
set -eu
city_simulator_root="${0:A:h:h}"
cd "$city_simulator_root"
exec python3 scripts/build.py run-simulator "$@"
