"""Cuttermesser (Item `cutter`): gelbes Abbrechklingen-Messer, eigene Zeichnung in Code (Vorbild: Ralfs Foto, ohne Aufschrift).

Aufruf: python draw_cutter.py OUT_DIR   ->  cutter_64.png und cutter_32.png (draw_items.py muss im selben Ordner liegen)
"""
import os
import sys

import cv2
import numpy as np

from draw_items import Art, STEEL, mat

ANG = np.radians(36)           # Klinge zeigt nach links oben
C, S = np.cos(ANG), np.sin(ANG)


def T(u, v):
    """Lokale Koordinaten (u entlang des Messers von der Klingenspitze, v quer) -> Bildpunkt 64x64."""
    u, v = u - 30.0, v - 0.5
    return (32 + u * C - v * S, 33 + u * S + v * C)


def P(pts):
    return [T(*p) for p in pts]


def cutter(a):
    yellow = mat((236, 186, 18))
    black = mat((46, 48, 54))
    blade = mat((70, 74, 84))
    gold = mat((190, 150, 70))
    grey = mat((226, 224, 214))
    # Klinge (Abbrechsegmente)
    a.add(a.poly(P([(-5, -1.7), (30, -1.7), (30, 1.5), (-5, 1.5)])), mat((64, 68, 78)))
    a.paint(a.strip(P([(-5, -1.2), (30, -1.2)]), 0.7, False), (118, 122, 134), 0.9)
    for u in (0, 4.5, 9, 13.5, 18):
        a.paint(a.strip(P([(u, -1.6), (u + 2.2, 1.4)]), 0.55, False), (28, 30, 36), 0.95)
    # untere Schale mit Haengeloch
    low = [(13, 0.9), (50, 0.9), (57, 1.2), (60.5, 5.5), (58, 8.6), (50, 8.2), (14, 8.2)]
    a.add(a.poly(P(low)), yellow)
    a.paint(a.circle(T(55.5, 5.2), 1.5), (40, 36, 30), 1.0)
    for u in range(18, 48, 4):          # Rillen im Griff
        a.paint(a.strip(P([(u, 3.0), (u, 7.0)]), 0.9, False), mat((196, 148, 8))["base"][::-1], 0.8)
    # obere Schale
    up = [(13, -1.7), (44, -1.7), (47, -4.2), (45, -7.4), (14, -5.6)]
    a.add(a.poly(P(up)), yellow)
    # Metallspitze (Fuehrung)
    a.add(a.poly(P([(7, -3.4), (15, -3.4), (15, 6.0), (7, 6.0)])), STEEL)
    a.paint(a.strip(P([(7.5, -0.1), (15, -0.1)]), 1.5, False), (46, 48, 56), 0.9)
    # Schieber (grau) und Stellrad (schwarz, gezackt, goldene Mitte)
    a.add(a.rrect(0, 0, 0, 0), black, outline=False, bevel=False) if False else None
    a.add(a.poly(P([(43, -4.4), (51, -4.4), (51, -1.0), (43, -1.0)])), mat((220, 218, 206)))
    a.add(a.circle(T(41.5, -3.6), 4.4), black)
    a.paint(a.circle(T(41.5, -3.6), 2.2), gold)
    a.paint(a.circle(T(41.5, -3.6), 1.0), mat((120, 90, 40)))


if __name__ == '__main__':
    if len(sys.argv) < 2:
        sys.exit(__doc__)
    out = sys.argv[1]
    os.makedirs(out, exist_ok=True)
    a = Art()
    cutter(a)
    img = a.result()
    for size in (64, 32):
        small = cv2.resize(img, (size, size), interpolation=cv2.INTER_AREA)
        cv2.imwrite(os.path.join(out, f'cutter_{size}.png'), np.clip(small, 0, 255).astype(np.uint8))
