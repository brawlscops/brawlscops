#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
SOURCE_DIR="${RUNNER_TEMP:-/tmp}/brawlify-cdn-source"
DEST="${ROOT}/images"

rm -rf "$SOURCE_DIR"
git clone --depth 1 https://github.com/DEV-DIBSTER/Brawlify-CDN.git "$SOURCE_DIR"

mkdir -p "$DEST/brawlers" "$DEST/equipment" "$DEST/resources" "$DEST/ui"

sync_dir() {
  local source="$1"
  local target="$2"
  if [[ -d "$SOURCE_DIR/$source" ]]; then
    mkdir -p "$DEST/$target"
    rsync -a --delete "$SOURCE_DIR/$source/" "$DEST/$target/"
    echo "Synced $source -> images/$target"
  else
    echo "Source folder missing, skipped: $source"
  fi
}

# Complete local catalogue from the maintained Brawlify CDN repository.
sync_dir "brawlers" "brawlers"
sync_dir "gadgets" "equipment/gadgets"
sync_dir "star-powers" "equipment/star-powers"
sync_dir "gears" "equipment/gears"
sync_dir "boxes" "ui/boxes"
sync_dir "club-badges" "ui/club-badges"
sync_dir "game-modes" "ui/game-modes"
sync_dir "maps" "ui/maps"
sync_dir "profile-icons" "ui/profile-icons"
sync_dir "ranked" "ui/ranked"
sync_dir "records" "ui/records"
sync_dir "tiers" "ui/tiers"
sync_dir "prestiges" "ui/prestiges"

# Copy the upstream licence alongside the mirrored artwork.
if [[ -f "$SOURCE_DIR/LICENSE" ]]; then
  cp "$SOURCE_DIR/LICENSE" "$DEST/BRAWLIFY-CDN-LICENSE.txt"
fi

# Supercell Fan Kit resource/UI icons already used by BrawlScops.
# These are stored locally so the website does not hot-link the Fan Kit.
download_asset() {
  local url="$1"
  local path="$2"
  mkdir -p "$(dirname "$DEST/$path")"
  curl --fail --location --silent --show-error --retry 3 --retry-delay 2 "$url" -o "$DEST/$path"
  local mime
  mime="$(file --brief --mime-type "$DEST/$path")"
  case "$mime" in
    image/*) ;;
    *) echo "Downloaded asset is not an image ($mime): $path" >&2; exit 1 ;;
  esac
  echo "Downloaded $path ($mime)"
}

download_asset 'https://fankit.supercell.com/d/YvtsWV4pUQVm/game-assets/show/eyJpZCI6MTAwMTUxLCJzY29wZSI6ImFzc2V0OnZpZXciLCJ0aW1lc3RhbXAiOiIxNzc2NDE2NTI3In0:supercell:u7LHl-oUdfOS6pFG0MaPrHfjQ1E-QUwnYVXunEae6_w' 'resources/coins.png'
download_asset 'https://fankit.supercell.com/d/YvtsWV4pUQVm/game-assets/show/eyJpZCI6MTAwMTU0LCJzY29wZSI6ImFzc2V0OnZpZXciLCJ0aW1lc3RhbXAiOiIxNzc2NDE2MjQxIn0:supercell:8-ZWRxMziAJqycxYnJDeqPu7XHKhDegW_nxMdAfXjUA' 'resources/power-points.png'
download_asset 'https://fankit.supercell.com/d/YvtsWV4pUQVm/game-assets/show/eyJpZCI6NDc5MDksInNjb3BlIjoiYXNzZXQ6dmlldyIsInRpbWVzdGFtcCI6IjE3NzY0MTY0MjMifQ:supercell:mVCPJiBWs01xIO3JOkUb2YCEHln9wvtzgioDjfcokeg' 'resources/gems.png'
download_asset 'https://fankit.supercell.com/d/YvtsWV4pUQVm/game-assets/show/eyJpZCI6NDg4MjksInNjb3BlIjoiYXNzZXQ6dmlldyIsInRpbWVzdGFtcCI6IjE3NzY0MTY0NTMifQ:supercell:kNSB11vnuQMxq4Kvf5t7vPUx1-d33bMNhGzfRt00IvY' 'resources/credits.png'
download_asset 'https://fankit.supercell.com/d/YvtsWV4pUQVm/game-assets/show/eyJpZCI6NDgxOTIsInNjb3BlIjoiYXNzZXQ6dmlldyIsInRpbWVzdGFtcCI6IjE3NzY0MTYzNjIifQ:supercell:pEW2dRV1nUGWYV0EdMMljCPNMZrVcUp3wYOqM8LLCtk' 'ui/star-power.png'
download_asset 'https://fankit.supercell.com/d/YvtsWV4pUQVm/game-assets/show/eyJpZCI6NDgzMDEsInNjb3BlIjoiYXNzZXQ6dmlldyIsInRpbWVzdGFtcCI6IjE3NzY0MTYzOTQifQ:supercell:LFZ11fAblv13-OU7LIhMn4cEIeMmz0PkvU3BHVwJkJo' 'ui/gadget.png'
download_asset 'https://fankit.supercell.com/d/YvtsWV4pUQVm/game-assets/show/eyJpZCI6NjI5NzQsInNjb3BlIjoiYXNzZXQ6dmlldyIsInRpbWVzdGFtcCI6IjE3NzY0MTY0OTkifQ:supercell:n6WKPRbwwD1RyYe-bISNmrLrwXprMgMeS2sC3j8F3ZI' 'ui/hypercharge.png'

echo "Asset sync completed."
