#!/usr/bin/env sh
# Renders the game's procedural models and launch areas outside Roblox.
# Needs Lune (https://lune-org.github.io) and Python 3. Open the printed URLs in a browser.
set -e
here="$(cd "$(dirname "$0")" && pwd)"
src="$here/../../src"
out="$here/out"
mkdir -p "$out"
lune run "$here/models.luau" "$src/shared/ModelFactory.luau" "$out/models.json"
lune run "$here/world.luau" "$src" "$out"
port="${PORT:-8765}"
echo
echo "Model gallery:      http://localhost:$port/index.html"
echo "Village (orbit):    http://localhost:$port/index.html?f=out/world_villagewide.json&orbit=1&fov=60&cam=0,40,-40&look=0,10,200"
echo "Workshop (orbit):   http://localhost:$port/index.html?f=out/world_workshopwide.json&orbit=1&fov=65&cam=4000,30,-40&look=4000,40,300"
echo "Glacier (orbit):    http://localhost:$port/index.html?f=out/world_glacierwide.json&orbit=1&fov=65&cam=8000,150,-50&look=8000,60,400"
echo "Ctrl+C to stop."
cd "$here" && python3 -m http.server "$port"
