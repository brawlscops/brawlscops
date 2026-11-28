#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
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

# The Brawlify CDN repository does not include currency icons. The former
# Supercell Fan Kit signed URLs have expired (they return HTML), so do not
# commit invalid HTML files as images. Currency icons remain a separate task
# until stable official asset URLs are available.

# Power Points icon from the public Overwolf Brawl Stars asset repository.
# The other currency icons are not present in the Brawlify CDN or this source.
mkdir -p "$DEST/resources"
curl --fail --location --silent --show-error --retry 3 \
  'https://raw.githubusercontent.com/overwolfmobile/brawl-stars-assets/master/assets/game-icons/power_points.png' \
  -o "$DEST/resources/power_points.png"
if ! file --brief --mime-type "$DEST/resources/power_points.png" | grep -q '^image/'; then
  echo "Power Points download is not an image" >&2
  exit 1
fi

echo "Brawlify asset catalogue sync completed."
