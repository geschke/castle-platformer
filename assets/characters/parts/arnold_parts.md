# Arnold: cut-out parts (side view, facing right)

All parts are full-canvas PNGs (621 x 1226 px, transparent), so every part has the SAME
origin and stacks 1:1 without offsets. Scale in Godot to the wanted height
(96 px tall = scale 0.0783, 64 px tall = scale 0.0522).

Draw order (back to front): leg_far, leg_near, body, arm.

Pivots (in source pixels, from the top-left of the canvas):

| Part | Pivot | Notes |
|---|---|---|
| body | - | hat, head, jacket, backpack; bob up/down |
| arm | (225, 640) | shoulder; swing about -16..+16 degrees |
| leg_near | (290, 925) | hip; swing about -24..+24 degrees |
| leg_far | (380, 925) | hip; swing opposite to leg_near |

Feet rest at y = 1215 in the source canvas (ground contact line).

Preview walk cycle used: 12 frames, legs +-24 deg (opposite phase), arm +-16 deg
(opposite to the near leg), body bob 18 px (source scale) on |sin|, slight lean +-2.5 deg.
Positive angle in the preview = leg/arm forward (clockwise on screen, character faces right).

Known gaps: the far arm is missing (not visible in the source image); the area behind the
arm on the torso is filled with plain jacket yellow; climbing / rope poses are not made yet.
