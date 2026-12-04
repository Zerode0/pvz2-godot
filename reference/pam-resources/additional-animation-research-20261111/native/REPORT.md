# Additional animation research: public repositories

Survey date: 2026-11-11. Scope was public repositories and their linked public XFL collection, excluding the existing PAM baseline and the parallel PVZGE/Gardendless DragonBones direction.

## Acquired

- **Sunflower native PAM variant:** one new PAM from PopAnimLib, decoded with the project's WASM tooling. It contains 28 image references, 30 sprites, 230 main frames at 30 fps, six labels, and two commands. The 28 image IDs mapped to local source images and loaded with zero missing.
- **Cosmic Pea plant XFL:** one complete editable project, 56 files (29 XML, 26 PNG, one `anim.xfl` marker). All XML parsed. Main timeline labels include `idle` and `conjure`.
- **Pirate Bombthrower zombie XFL:** included in a public ZIP with 101 valid XML files and its PNG parts. Main timeline labels are `idle`, `walk`, `eat`, `die`, `die_special`, `toss`, and `particles`.
- **Pirate Bombthrower projectile XFL:** bundled beside the zombie in the same ZIP; main labels include `projectile` and `explosion`.
- The two ZIP projects contain 195 extracted files total; the original 2.29 MB ZIP is preserved. The plant and both ZIP-contained projects are indexed in `index.json` with local paths, Drive item IDs, source locations, and SHA-256 values.

These are Newspaper Zombie community-created PVZ2-inspired assets, not verified original PopCap animations. The collection's Read Me asks users to credit NZ. It does not give a separate asset license; the MIT license on the linked converter applies to that repository's code, not automatically to these assets.

The new file increases the surveyed distinct native PAM set from 13 to 14; the main animation-library index has not been merged in this research direction.

## Collection breadth

The public Drive collection's `Custom Plants` page lists 23 named plant folders plus an audio folder. `Custom Zombies` lists 79 named zombie folders. This is a folder inventory, not confirmation that every item contains a complete XFL timeline. The acquired examples confirm that at least one plant folder contains a full uncompressed XFL project and at least one zombie folder contains a ZIP with two full XFL projects.

The linked `stuff26/Newspaper-Zombie-XFL-Converter` repository (commit `3739393410e7032e7c83ac23abccd825c93c7e6a`) contains converter scripts but no animation projects in its source tree. Its README links to the Drive collection and notes that these XFLs need preparation to become PAM-compatible.

The new PAM is `Sample/SUNFLOWER.PAM` at `vghuy17ck1/PopAnimLib` commit `1630c8b8bee4a58b873778e1a0f5bfedd725d8fa`. Its SHA-256 differs from the baseline Sunflower PAM. `CHOMPER.PAM` and the Peashooter sample duplicate baseline files. The four PAM samples checked in `LambdaEd1th/pam-viewer` duplicate the pam-codec samples by SHA-256.

## Other public repository checks

- `969981/PVZ2_Resources` has a large public asset inventory and PNG collection. The inspected tree did not contain original `.PAM` binaries or complete decoded `.pam.json` animation documents. Its `.PAM.parsed.json` records preserve only small opaque metadata/prefix samples and explicitly identify themselves as evidence records, so they were not counted as acquired animations. Its atlas-group CSV remains a lead for locating animation/texture groups if another effort obtains the corresponding original media.
- `wwwww12qw12qw/pvz2-core` did not expose PAM, XFL, or Adobe Animate project files in the inspected repository tree.
- `Endlin-Boeingstein/Adobe-Animate-Plugins-for-PvZ2-XFL-Project` and `stuff26/Newspaper-Zombie-XFL-Converter` are tooling repositories; no complete character XFL project was stored in their Git trees.
- SHA-256 comparisons prevent counting the repeated ReadPam, PopAnimLib, pam-codec, and pam-viewer samples more than once. PopAnimLib's Sunflower sample is a distinct additional native PAM variant.

## Follow-up leads and limits

- Browse the `Custom Plants` and `Custom Zombies` children in the cited public Drive collection for additional fan-made XFL ZIPs or project folders. Stable Drive revision history was not available from the unauthenticated folder view; this report records the retrieval date and item IDs.
- The public asset-index repository's PAM references are not animation files by themselves. Obtaining its original game media would require a separate resource-package investigation and format decoding.
- The saved XFL XML was checked for XML well-formedness and action labels only. No Adobe Animate conversion or Godot playback was run in this survey.
- GitHub's unauthenticated repository-search API hit its rate limit during the broader query pass, so the survey cannot establish that no other public repositories or XFL collections exist.
