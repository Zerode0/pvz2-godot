# Native PAM library

The project already holds these sources in `reference/pam-resources/`. Source URLs,
fixed revisions and upstream attribution remain in each source directory's
`SOURCE.md`. `res://data/pam_library.json` records every source path and SHA-256,
its playable animation resource, and unavailable texture references.

`Tools/prepare_pam_actor_catalog.py` calls the existing unmodified pam-viewer
v0.1.1 WASM converter. Its binary decoder and timeline compiler produce the PAM
JSON and compiled display lists. Every newly prepared source passed
`--require-images`; no missing part is substituted or painted over.

The 12 image-complete source files map to 11 unique playable animation assets:

- Existing resources: sunflower, peashooter, wallnut and snowpea zombie.
- Added plants: aloe, chomper, nightshade and spore-shroom.
- Added enemy: ice-age weasel.
- Auxiliary animations: Crazy Dave and the brown vase; these are not plant cards.

The misleading `SPORESHROOM_PROJECTILE.PAM` contains the complete spore-shroom,
including idle, attack, plantfood and grow actions. `ALOE_HEAL_EFFECT.PAM` also
contains a complete aloe. Its decoded JSON and compiled timeline are byte-for-byte
identical to `aloe.pam`, so both source hashes point to one aloe asset. The source
named `ZOMBIE_ICEAGE_WEASELHOARDER.PAM` displays the small weasel, not its carrier.

The remaining `SUNSHROOM.PAM` has 64 missing image references out of 70. It is
recorded in `unavailable` and is not presented as a working PAM asset.

`res://scripts/development/bake_pam_library_icons.gd` loads the production
`PamPlayer`, renders transparent 256-pixel whole-character icons, and measures the
visible default-pose bounds to set origins and display sizes. Costume layers use
the shared asset's hiding rules. The weasel is fitted to 32 pixels high; added
plants are fitted to 85 pixels high. The script loads all 12 sources and exercises
every clip start before printing `PAM_LIBRARY_OK 12`.

Reproduce from the repository root:

```powershell
python -X utf8 Tools/prepare_pam_actor_catalog.py
Tools/project.ps1 Check
& Tools/Godot/4.7.2/Godot_v4.7.2-stable_win64_console.exe --path GodotPamDemo --script res://scripts/development/bake_pam_library_icons.gd
Tools/project.ps1 Check
```

The icon bake requires a rendering backend. It creates source assets only; it does
not build or export the game. The sandbox imports `pam_library.json` through the
shared content catalog; existing gameplay definitions remain in `actors.json`.
