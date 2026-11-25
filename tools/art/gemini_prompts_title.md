# Gemini prompts: title picture and game over picture

Both pictures: 16:9, delivered as 1280x720 PNG (`assets/ui/title.png`, `assets/ui/game_over.png`), **no text, no letters, no signs** in the image
(the game draws the title and "GAME OVER" on top). Real castles must not be recognisable: the photos are only a source for stone, roofs and mood.
Attach: 2 or 3 of Ralf's own castle photos, `assets/characters/arnold_side_full.png` (Arnold reference) and one in-game screenshot (style reference).
Gemini-made assets get the Arnold note in `assets/LICENSE-ASSETS.md`.

## Title picture
Attach: castle photos + Arnold + in-game screenshot.

> Create a 16:9 hand-painted game title illustration in the same soft painted style as the attached game screenshot.
> Use the attached castle photos only as inspiration for stone texture, roof shapes and atmosphere. Do NOT copy any of the real castles:
> invent a new, fictional castle by mixing elements of the photos and changing the number and shape of the towers, the roofs, the
> walls and the surroundings, so that none of the real buildings can be recognised.
> Show the castle in the middle distance on a hill, in warm late-afternoon light with a calm sky, mountains far behind.
> In the lower left foreground, small in the picture, the character from the attached reference image (Arnold: beard, hat, yellow
> rain jacket, small daypack), seen from the side, walking calmly toward the castle, looking slightly bored and unimpressed. Keep his design exactly as in the reference.
> Leave the upper third of the picture calm and uncluttered (sky only), because a title will be placed there. Leave the bottom
> centre fairly quiet as well.
> No text, no letters, no logos, no signs, no banners with writing, no modern buildings, no cars, no other people.
> Format 16:9, 1280x720.

## Game over picture
Attach: Arnold reference + in-game screenshot + one castle photo (courtyard or wall).

> Create a 16:9 hand-painted illustration in the same soft painted style as the attached game screenshot.
> A quiet moment in a fictional castle courtyard at dusk: the character from the reference image (Arnold: beard, hat, yellow rain
> jacket, small daypack) is sitting on the ground, leaning against a stone wall, legs stretched out, with his hat pushed back,
> looking tired but still a bit unimpressed, not sad and not injured. A few small stars float above his head, a very light comic touch.
> Use the attached photo only as inspiration for the stone and the mood, do not copy a real building.
> Cool blue-violet dusk light, a few warm lit windows far away, subtle vignette towards the edges.
> Keep the lower quarter of the picture dark and calm (text will be placed there) and leave the top of the picture free of important details.
> No text, no letters, no signs, no modern objects, no other people, no blood.
> Format 16:9, 1280x720.

## After generation
- Ask Gemini for a 16:9 export; if it is not 1280x720, scale and crop to 1280x720 (nothing else changes).
- Check: no letters hidden in the picture, no recognisable real castle, Arnold's design matches.
- Put the files in `assets/ui/` and add rows to `assets/LICENSE-ASSETS.md`.
