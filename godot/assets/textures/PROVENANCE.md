# Texture provenance

## world/ (Central Hub, procedural rooms, boulders)
`cobble`, `flags`, `wall`, `roof`, `grass`, `wood`, `rock` (each `<name>_albedo.png` + `<name>_normal.png`, 512x512, tileable, ~6 MB total).

Generated entirely by `tools/textures/gen_world_textures.py` (numpy FFT noise, toroidal voronoi, running-bond masonry, Pillow).
No third-party images are used, so there is no external licence: original work for this repo (treat as CC0).
Regenerate with `python3 tools/textures/gen_world_textures.py`; then re-import in Godot (the `.import` files mark the `*_normal.png` as normal maps).

## ground037_* / rock023_* (older, unused by the world pass)
Pre-existing tracked files; origin not recorded in the repo. Not referenced by any scene or script.
