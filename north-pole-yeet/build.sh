#!/usr/bin/env sh
# Builds the whole game into a single place file: NorthPoleYeet.rbxl
set -e
cd "$(dirname "$0")"
rojo build default.project.json -o NorthPoleYeet.rbxl
echo "Built $(pwd)/NorthPoleYeet.rbxl"
