# Source

- Collection: Newspaper Zombie Assets, public Google Drive folder: https://drive.google.com/drive/folders/10KsUxHu_9LJaSKAAaAeLCq2rSOmQCNHv
- Retrieval date: 2026-11-11. Google Drive items have stable item IDs but no immutable revision was exposed in the public folder view; each item ID and the observation date are recorded in `../index.json`.
- The collection's Read Me asks users to credit Newspaper Zombie (NZ): https://docs.google.com/document/d/1tgV49KY9CDcDQxVfDFSOB8-IVxugJJ-iJLpcRBkjiq4/edit
- The linked converter repository is [stuff26/Newspaper-Zombie-XFL-Converter](https://github.com/stuff26/Newspaper-Zombie-XFL-Converter), inspected at commit `3739393410e7032e7c83ac23abccd825c93c7e6a`. Its repository code is MIT-licensed; that license does not state a license for the animation files in the Drive collection.
- These are community-created custom PVZ2-inspired assets, not confirmed original PopCap game animations. The converter README describes the source XFLs as not game-compatible and says additional preparation/conversion is needed.

## Cosmic Pea

- Drive parent item: `Custom Plants/Cosmic Pea`, folder ID `1wUMIQWdXqWZd_ydbfOG5c0S30nV__k6S`.
- XFL project folder: `cosmic_pea`, folder ID `1Yr-GLkeQKPzCW2lbZh6F2RHJ1UTIiSEe`, https://drive.google.com/drive/folders/1Yr-GLkeQKPzCW2lbZh6F2RHJ1UTIiSEe
- Local project: `cosmic_pea.xfl/` (56 files: `DOMDocument.xml`, `anim.xfl`, 28 library XML files, and 26 PNG parts).
- `DOMDocument.xml` SHA-256: `2d53907966af5ff775e1c7a6e59f7907ef9e86749e036dba4ec9e2ecc93f93e5`.
- The 29 XML files parsed successfully. Main timeline labels include `idle` and `conjure`.

## Pirate Bombthrower Zombie and Projectile

- Drive parent item: `Custom Zombies/2. PS Bombthrower Zombie`, folder ID `1r9-Pzno2Ltj3ONWu8ClqtZwI2eaVNOSp`.
- Original archive: `zombie_pirate_bombthrower.zip`, Drive file ID `1r_7LwiBJbvTqzlBR9c3k3FxkPgSeU60u`, https://drive.google.com/file/d/1r_7LwiBJbvTqzlBR9c3k3FxkPgSeU60u/view
- Local archive SHA-256: `f33a4d924d16b57336a3941e408db05b94f411c6befef259aa7190178848852c`.
- Extracted local projects: `zombie_pirate_bombthrower-source/zombie_pirate_bombthrower/` and `zombie_pirate_bombthrower-source/pirate_bombthrower_projectile/`. The source archive contains 199 entries (195 files), including both XFL projects, XML library symbols, PNG parts, and a root preview PNG.
- All 101 extracted XML files parsed successfully. The zombie main timeline has labels `idle`, `walk`, `eat`, `die`, `die_special`, `toss`, and `particles`; the projectile has `projectile` and `explosion`.
- Per-project file paths and hashes are recorded in `../index.json`.
