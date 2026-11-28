#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
SOURCE_DIR="${RUNNER_TEMP:-/tmp}/brawlify-cdn-source"
BUFFIE_SOURCE_DIR="${RUNNER_TEMP:-/tmp}/bsinfo-cdn-source"
DEST="${ROOT}/images"

rm -rf "$SOURCE_DIR" "$BUFFIE_SOURCE_DIR"
git clone --depth 1 https://github.com/DEV-DIBSTER/Brawlify-CDN.git "$SOURCE_DIR"
git clone --depth 1 https://github.com/lot-xq/BSInfo-CDN.git "$BUFFIE_SOURCE_DIR"

mkdir -p "$DEST/brawlers" "$DEST/equipment" "$DEST/resources" "$DEST/ui/equipment" "$DEST/buffies"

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

# Buffie artwork mirrored locally from the community-maintained BSInfo CDN.
# The UI uses a neutral local SVG for the Buffie category, not one character-specific asset.
mkdir -p "$DEST/buffies/emoji" "$DEST/buffies/skins"
rsync -a --delete "$BUFFIE_SOURCE_DIR/buffies/emoji/" "$DEST/buffies/emoji/"
rsync -a --delete "$BUFFIE_SOURCE_DIR/buffies/skins/" "$DEST/buffies/skins/"
cat > "$DEST/buffies/README.md" <<'EOF'
Buffie emoji and skin assets mirrored from https://github.com/lot-xq/BSInfo-CDN.
This is a community-maintained third-party asset mirror, not an official Supercell API.
BrawlScops is an independent fan project and is not affiliated with Supercell.
EOF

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
from collections import deque
from io import BytesIO
from PIL import Image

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
    if not (data.startswith((b"\\x89PNG", b"\\xff\\xd8", b"RIFF", b"GIF8")) or data.lstrip().startswith(b"<svg")):
        raise SystemExit(f"Downloaded resource is not a recognized image: {name}")

    # Normalize Power Points to a transparent PNG. Remove only near-white
    # pixels connected to the image edge, preserving enclosed white artwork.
    if name == "power_points":
        image = Image.open(BytesIO(data)).convert("RGBA")
        pixels = image.load()
        width, height = image.size
        queue = deque()
        seen = set()
        def is_background(x, y):
            r, g, b, a = pixels[x, y]
            return a > 0 and r >= 242 and g >= 242 and b >= 242
        for x in range(width):
            for y in (0, height - 1):
                if is_background(x, y): queue.append((x, y))
        for y in range(height):
            for x in (0, width - 1):
                if is_background(x, y): queue.append((x, y))
        while queue:
            x, y = queue.popleft()
            if (x, y) in seen or not is_background(x, y): continue
            seen.add((x, y))
            pixels[x, y] = (255, 255, 255, 0)
            if x: queue.append((x - 1, y))
            if x + 1 < width: queue.append((x + 1, y))
            if y: queue.append((x, y - 1))
            if y + 1 < height: queue.append((x, y + 1))
        path = dest / "power_points.png"
        image.save(path, format="PNG", optimize=True)
        print(f"Downloaded and background-cleaned official resource icon: {path} ({path.stat().st_size} bytes)")
        continue

    if data.startswith(b"\\x89PNG"):
        ext = ".png"
    elif data.startswith(b"\\xff\\xd8"):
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
