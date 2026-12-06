# Gemini prompt: Lindwurm statue (decoration, not an enemy)

Own design, **not** the Klagenfurt Lindwurm (that monument is protected): no wide open roaring mouth, no big spread wings, no big
coiled tail loops, no plinth, no iron fence, no fountain. Ours is a small, slightly smug stone dragon-worm for the game.
Attach: `tools/art/lindwurm_ref/lindwurm_draft.png` (shape and pose reference, the three draft poses), `tools/art/lindwurm_ref/props_style_ref.png`
(style reference: well, armour stand, boulder, iron mask), and Arnold (`assets/characters/arnold_side_full.png`) only if a size comparison helps.
Gemini-made assets get the Arnold note in `assets/LICENSE-ASSETS.md`.

> Create a game sprite sheet in the same flat cartoon style as the attached prop reference (clean dark outline, simple cel shading with
> a light top edge and a dark bottom edge, subtle mottled stone texture with a little moss). Draw an ORIGINAL stone statue of a small
> dragon-worm ("Lindwurm"): long low snake-like body, short stubby legs, only tiny folded wing stubs, a row of small back spikes, a small
> blade-shaped tail tip, a rounded head with a heavy brow, a closed smug mouth with two small fangs. Colour: warm light sandstone grey
> with a little green moss. Use the attached draft only for pose and proportions, but make it better looking and more carefully drawn.
> Draw three poses, each as its own sprite, all in strict side view, all facing RIGHT:
> 1. lying low with the head raised and the tail curled up behind,
> 2. coiled up like a stack of three loops with the head looking over the top,
> 3. rearing up on its haunches with tiny front arms.
> Flat solid pure magenta background (#FF00FF), no ground, no shadow on the ground, no text, no letters, no signs, no other objects.
> Do not copy any real statue or monument. Each sprite about 330x200 px (pose 1), 250x210 px (pose 2), 250x290 px (pose 3).

## After generation
- Cut each pose out, remove the magenta (check the outline for a pink fringe), scale to the sizes above (these are `_2x`; the 1x file is half).
- Mirror for left-facing (the light comes from above, so mirroring is fine).
- Check: no letters hidden anywhere, nothing that reads as the Klagenfurt monument.
- Files go to `assets/outdoor/props/lindwurm_<lying|coiled|rearing>(.png|_2x.png)`; add a row to `assets/LICENSE-ASSETS.md`.
