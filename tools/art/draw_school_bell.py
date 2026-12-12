"""Schulglocke (Ziel der Schule, Prop `school_bell`): alte Messing-Handglocke mit Holzgriff und einem Rest Absperrband.

Aufruf: python draw_school_bell.py OUT_DIR   ->  school_bell.png (64x64) und school_bell_2x.png (128x128), Ursprung = Mitte
(draw_items.py muss im selben Ordner liegen). Eigene Zeichnung in Code, kein Foto, kein KI-Modell.
"""
import os
import sys

import cv2
import numpy as np

from draw_items import Art, mat


def profile(y):
    """Halbe Breite der Glocke (Rippe einer Kirchenglocke: runde Schulter, schlanke Taille, ausladender Schlagring)."""
    ys = [15, 17, 20, 25, 32, 38, 43, 47, 50, 52.5]
    rs = [9.5, 11.2, 12.2, 13.2, 15.2, 18.0, 21.5, 25.2, 27.2, 28.0]
    return np.interp(y, ys, rs)


def bell(a):
    bronze = mat((218, 168, 60))            # Messing
    lip_c = mat((200, 150, 48))
    dark = mat((40, 52, 46))
    ys = np.linspace(15, 52.5, 60)
    left = [(32 - profile(y), y) for y in ys]
    right = [(32 + profile(y), y) for y in ys[::-1]]
    body = a.poly(left + right)
    # Krone (Kanonen): Querbalken mit zwei Buegeln
    a.add(a.rrect(23, 8.2, 18, 4.2, 1.6), mat((196, 148, 52)))
    a.add(a.rrect(24, 11, 4.2, 6, 1.2), mat((196, 148, 52)))
    a.add(a.rrect(35.8, 11, 4.2, 6, 1.2), mat((196, 148, 52)))
    a.add(body, bronze)
    # Schattenseite rechts, Lichtstreifen links der Rippe nach
    shade = cv2.bitwise_and(body, a.poly([(38, 14), (70, 14), (70, 60), (38, 60)]))
    a.paint(shade, mat((140, 96, 30)), 0.5)
    lt = a.strip([(32 - profile(y) * 0.62, y) for y in np.linspace(19, 46, 12)], 3.0, False)
    a.paint(cv2.bitwise_and(body, lt), (252, 232, 160), 0.65)
    # Zierringe: oben an der Schulter und dreifach ueber dem Schlagring
    for y, w in ((18.6, 0.9), (22.2, 0.9), (44.0, 1.0), (45.8, 1.0), (47.6, 1.0)):
        h = profile(y)
        a.paint(cv2.bitwise_and(body, a.strip([(32 - h - 1, y), (32 + h + 1, y)], w, False)), (110, 76, 24), 0.85)
    # Medaillon (ovales Relief, ohne Figur und ohne Schrift)
    a.add(a.ellipse((32, 32.5), (4.6, 6.4)), mat((236, 190, 84)), bevel=False)
    a.paint(a.ellipse((32, 32.5), (3.0, 4.6)), mat((168, 122, 40)), 0.9)
    # Schlagring und dunkle Oeffnung
    a.add(a.ellipse((32, 53), (28.6, 4.4)), lip_c, bevel=False)
    a.paint(a.ellipse((32, 53.8), (24.5, 2.7)), (46, 32, 22), 1.0)
    # Kloeppel
    a.add(a.circle((32, 57.4), 3.0), mat((120, 112, 100)))
    # Absperrband um die Krone gewickelt, ein Ende haengt herab
    a.paint(a.strip([(23, 10.2), (41, 10.2)], 2.6, False), (214, 40, 40), 1.0)
    a.paint(a.strip([(23, 10.2), (41, 10.2)], 1.0, False), (246, 246, 246), 1.0)
    tail = [(38, 11.5), (41.5, 17), (39.5, 23), (42.5, 28)]
    a.add(a.strip(tail, 3.4, False), mat((220, 44, 44)), bevel=False)
    for (x, y) in ((40.0, 14.4), (40.8, 19.8), (41.2, 24.6)):
        a.paint(a.strip([(x - 1.8, y - 1.0), (x + 1.8, y + 1.0)], 1.4, False), (248, 248, 248), 1.0)


if __name__ == '__main__':
    if len(sys.argv) < 2:
        sys.exit(__doc__)
    out = sys.argv[1]
    os.makedirs(out, exist_ok=True)
    a = Art()
    bell(a)
    img = a.result()
    for size, name in ((64, 'school_bell.png'), (128, 'school_bell_2x.png')):
        small = cv2.resize(img, (size, size), interpolation=cv2.INTER_AREA)
        cv2.imwrite(os.path.join(out, name), np.clip(small, 0, 255).astype(np.uint8))
