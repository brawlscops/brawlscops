# BrawlScops image library

This folder contains local copies of the Brawl Stars visual assets used by BrawlScops and the broader asset catalogue.

## Structure

- `brawlers/`: Brawler portraits and model artwork.
- `equipment/gadgets/`: gadget icons.
- `equipment/star-powers/`: Star Power icons.
- `equipment/gears/`: gear icons.
- `resources/`: currency and progression-resource icons used in the inventory UI.
- `ui/`: game modes, maps, profile icons, ranked badges, records, boxes, club badges, tiers, prestige assets and shared UI icons.

## Synchronization

The catalogue is mirrored from [Brawlify/CDN](https://github.com/Brawlify/CDN) by `.github/workflows/sync-brawl-assets.yml`. Supercell Fan Kit icons already used by the interface are downloaded into `resources/` and `ui/` by the same workflow.

The workflow runs after its first merge, can be started manually, and refreshes weekly. Website code should reference these files with relative paths under `images/`; do not hot-link the upstream image URLs.

## Rights and attribution

Brawlify/CDN states that its assets are extracted from Brawl Stars game files or sourced from the official Supercell Fan Kit. Its repository is distributed under its included licence. Supercell artwork remains subject to the [Supercell Fan Content Policy](https://supercell.com/en/fan-content-policy/).

BrawlScops is an independent fan project and is not affiliated with, endorsed, sponsored or specifically approved by Supercell.
