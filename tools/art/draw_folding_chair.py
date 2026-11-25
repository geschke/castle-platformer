"""Draws the unfolded camping chair prop (own drawing in code, no photos, no AI model).

Usage: python draw_folding_chair.py OUT_DIR   ->  folding_chair_open.png (48x72) and folding_chair_open_2x.png (96x144)
Feet = bottom centre. Seat height 40 px in the game (80 px in the _2x file). Needs draw_items.py next to it.
"""
import os
import sys

import cv2
import numpy as np

import draw_items as di

di.U = 144
di.N = di.U * di.SS
SS = di.SS
mat = di.mat


class Art(di.Art):
    """Same drawing helpers on a 144-unit canvas, with a thicker outline for the big picture."""
    def add(self, m, material, outline=True, bevel=True):
        o = int(1.7 * SS)
        if outline:
            big = cv2.dilate(m, cv2.getStructuringElement(cv2.MORPH_ELLIPSE, (2 * o + 1, 2 * o + 1)))
            self._blend(big, material["out"])
        self._blend(m, material["base"])
        if bevel:
            d = int(2.2 * SS)
            sh = np.roll(np.roll(m, -d, 0), -d, 1)
            self._blend(cv2.bitwise_and(m, cv2.bitwise_not(sh)), material["dark"], 0.9)
            hi = np.roll(np.roll(m, d, 0), d, 1)
            band = cv2.bitwise_and(m, cv2.bitwise_not(hi))
            band = cv2.erode(band, np.ones((3, 3), np.uint8), iterations=int(0.3 * SS))
            self._blend(band, material["light"], 0.85)


def draw():
    """Front view of a folding camping chair: two back posts with canvas, canvas seat, splayed legs with an X brace."""
    a = Art()
    ox = 24                      # picture is 96 wide inside the 144 canvas
    wood = mat((176, 120, 66))
    wood2 = mat((150, 100, 56))
    canvas = mat((96, 140, 92))
    cream = (232, 224, 190)

    def P(x, y):
        return (x + ox, y)
    ground = 142
    seat_y = 66                  # seat top about 76 px above the ground = about 40 px in the game
    # legs: X brace first (behind), then splayed legs
    a.add(a.strip([P(28, seat_y + 12), P(66, ground - 4)], 5.5), wood2)
    a.add(a.strip([P(68, seat_y + 12), P(30, ground - 4)], 5.5), wood2)
    a.add(a.strip([P(22, seat_y + 6), P(14, ground)], 7), wood)
    a.add(a.strip([P(74, seat_y + 6), P(82, ground)], 7), wood)
    a.add(a.circle(P(48, 108), 3.2), mat((230, 200, 110)))                      # pivot bolt in the middle of the X
    # back canvas between two posts
    back = a.rrect(26 + ox, 16, 44, 40, 1.5)
    a.add(back, canvas)
    for y0 in (24, 34, 44):
        a.paint(a.rrect(26 + ox, y0, 44, 3.4, 0), cream, 0.9, clip=back)
    a.add(a.strip([P(22, 6), P(22, seat_y + 4)], 7), wood)                      # back posts
    a.add(a.strip([P(74, 6), P(74, seat_y + 4)], 7), wood)
    a.add(a.rrect(15 + ox, 6, 66, 8, 3), wood)                                  # top rail
    # seat: light top face, striped front face
    top = a.poly([P(20, seat_y - 8), P(76, seat_y - 8), P(80, seat_y + 1), P(16, seat_y + 1)])
    a.add(top, mat((128, 170, 118)))
    front = a.rrect(16 + ox, seat_y + 1, 64, 11, 2)
    a.add(front, canvas)
    for x0 in range(22, 78, 12):
        a.paint(a.rrect(x0 + ox, seat_y + 1, 4, 11, 0), cream, 0.9, clip=front)
    a.add(a.rrect(13 + ox, seat_y + 10, 70, 6, 2), wood)                        # seat rail
    for p in ((22, 10), (74, 10), (22, seat_y + 13), (74, seat_y + 13)):         # rivets
        a.paint(a.circle(P(*p), 2.2), mat((236, 206, 120)))
    return a.result()


def main(out_dir):
    os.makedirs(out_dir, exist_ok=True)
    img = draw()
    big = cv2.resize(img, (di.U, di.U), interpolation=cv2.INTER_AREA)[:, 24:120]      # 96 x 144
    big = np.clip(big, 0, 255).astype(np.uint8)
    # trim the transparent top so the top of the chair is the top of the picture
    cv2.imwrite(os.path.join(out_dir, 'folding_chair_open_2x.png'), big)
    small = cv2.resize(big, (48, 72), interpolation=cv2.INTER_AREA)
    cv2.imwrite(os.path.join(out_dir, 'folding_chair_open.png'), small)


if __name__ == '__main__':
    if len(sys.argv) < 2:
        sys.exit(__doc__)
    main(sys.argv[1])
