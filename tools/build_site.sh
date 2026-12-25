#!/usr/bin/env bash
# Build the folder that is uploaded to Freebuff Sites from the Godot web export.
# Sites files must be <= 25 MiB, but Godot's index.wasm is ~32 MB, so it is
# stored gzipped and the site worker (site/worker.mjs) streams it back
# decompressed as application/wasm.
#
# Usage: bash tools/build_site.sh   (after: godot --headless --path . --export-release "Web" build/web/index.html)
set -euo pipefail
cd "$(dirname "$0")/.."

src=build/web
dst=build/site
rm -rf "$dst"
mkdir -p "$dst"
for f in index.html index.js index.pck index.png index.icon.png index.apple-touch-icon.png \
         index.audio.worklet.js index.audio.position.worklet.js; do
  [ -f "$src/$f" ] && cp "$src/$f" "$dst/$f"
done
gzip -9 -c "$src/index.wasm" > "$dst/index.wasm.gz"
ls -la "$dst"
