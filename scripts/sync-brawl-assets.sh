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

# Resource icons from Supercell's official Brawl Stars support article.
# The article embeds the current currency artwork. Extract by accessible alt text
# so the workflow does not depend on expiring signed Fan Kit URLs.
python3 - <<'PY'
from html.parser import HTMLParser
from urllib.request import Request, urlopen
from urllib.parse import urljoin
from pathlib import Path
import re

page = "https://sc-brawlstars.zendesk.com/api/v2/help_center/en-us/articles/49526629212955.json"
request = Request(page, headers={"User-Agent": "Mozilla/5.0 BrawlScops asset sync", "Accept": "application/json"})
payload = urlopen(request, timeout=30).read().decode("utf-8", "replace")
import json
article = json.loads(payload)["article"]
html = article["body"]

class Images(HTMLParser):
    def __init__(self):
        super().__init__()
        self.matches = {}
    def handle_starttag(self, tag, attrs):
        if tag.lower() != "img":
            return
        a = dict(attrs)
        alt = (a.get("alt") or a.get("title") or "").strip().lower()
        src = a.get("src") or a.get("data-src") or ""
        if not src and a.get("srcset"):
            src = a["srcset"].split(",")[0].strip().split(" ")[0]
        if not src:
            return
        mapping = {
            "coins": ("coins",),
            "gems": ("gems",),
            "credits": ("credits",),
            "power_points": ("power points", "power point"),
            "bling": ("bling",),
            "xp_doubler": ("xp doubler",),
            "tickets": ("club ticket",),
        }
        for filename, labels in mapping.items():
            if any(label in alt for label in labels):
                self.matches[filename] = urljoin(page, src)

parser = Images()
parser.feed(html)
required = ("coins", "gems", "credits", "power_points")
missing = [name for name in required if name not in parser.matches]
if missing:
    raise SystemExit("Official support article did not expose required images: " + ", ".join(missing))

dest = Path("images/resources")
dest.mkdir(parents=True, exist_ok=True)
for name, url in parser.matches.items():
    req = Request(url, headers={"User-Agent": "Mozilla/5.0 BrawlScops asset sync"})
    data = urlopen(req, timeout=30).read()
    if data.startswith((b"\x89PNG", b"\xff\xd8", b"RIFF", b"GIF8")) or data.lstrip().startswith(b"<svg"):
        pass
    else:
        raise SystemExit(f"Downloaded resource is not a recognized image: {name}")
    if data.startswith(b"\x89PNG"):
        ext = ".png"
    elif data.startswith(b"\xff\xd8"):
        ext = ".jpg"
    elif data.startswith(b"RIFF") and b"WEBP" in data[:16]:
        ext = ".webp"
    elif data.startswith(b"GIF8"):
        ext = ".gif"
    else:
        ext = ".svg"
    path = dest / (name + ext)
    path.write_bytes(data)
    if ext != ".png":
        (dest / (name + ".png")).unlink(missing_ok=True)
    print(f"Downloaded official resource icon: {path} ({len(data)} bytes)")
PY

echo "Brawlify asset catalogue sync completed."
