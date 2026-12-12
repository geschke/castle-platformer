"""Draws the school door sprites (own drawings in code, no photos used, no AI model, no lettering).

Usage: python draw_school_doors.py OUT_DIR [--merge-json PATH_TO_doors.json]
Same format as draw_doors.py: door_<id>.png / _2x / _open / _open_2x, 48x80 (96x160), origin bottom centre.
school_osb_taped = sealed with site tape (needs a tool, see CLAUDE.md idea), school_osb = the same door after the tape was cut.
Types are inspired by door photos of the author (flush classroom door, steel fire door, glazed entrance door,
old green panel door, perforated cellar gate, plywood site door, ...), nothing traced.
Requires: numpy, opencv-python and draw_doors.py next to it.
"""
import json
import os
import sys

import cv2
import numpy as np

import draw_doors as D
from draw_doors import Canvas, mat, frame_and_leaf, rivets, open_version, W, H

STEEL = mat((184, 188, 194)); STEEL_D = mat((120, 124, 130)); BLACK = mat((34, 34, 38))
GLASS = (34, 44, 54)


def lever(c, x, y, m=STEEL, flip=False):
    """Lever handle: rose plate + lever pointing to the hinge side (x is the rose, lever goes left)."""
    c.add(c.rect(x - 1.6, y - 2.0, 3.2, 8.0), m, outline=0.4, bevel=0.5)
    c.add(c.strip([(x, y + 0.2), (x - 6.0, y + 0.2)], 1.6, True), m, outline=0.4, bevel=0.4)
    c.paint(c.circle((x, y + 4.4), 0.55), (12, 12, 14))


def hinges(c, x, ys, m=STEEL_D):
    for y in ys:
        c.add(c.rect(x - 0.8, y, 1.6, 5.0), m, outline=0.3, bevel=0.3)


def glass_fill(c, m, seed=0):
    """Dark glass with a soft diagonal reflection."""
    c.paint(m, GLASS[::-1] if False else GLASS)
    refl = np.clip(1 - np.abs((c.X + c.Y * 0.55) % 22 - 6) / 3.0, 0, 1) * 0.16
    c.blend(m, np.array([210, 190, 160], np.float32), 1.0) if False else None
    a = (m.astype(np.float32) / 255.0 * refl)[..., None]
    c.img[..., :3] = c.img[..., :3] * (1 - a) + np.array([220, 200, 170], np.float32) * a


def d_school_white(c):
    outer, leaf = frame_and_leaf(c, frame=mat((196, 194, 186)))
    base = mat((236, 234, 226))
    n = c.streaks(0, length=60, scale=2.5, seed=5)
    tex = np.clip(np.array(base["base"], np.float32) * (0.97 + 0.06 * n[..., None]), 0, 255)
    c.add(leaf, base, outline=0.6, bevel=0.9, tex=tex)
    # narrow vision slit
    win = c.rect(17, 9, 14, 32)
    c.add(win, mat((60, 64, 70)), outline=0.7, bevel=0)
    glass_fill(c, win)
    lever(c, 40.5, 44)
    c.add(c.circle((40.5, 52.0), 1.1), STEEL, outline=0.3, bevel=0.3)
    hinges(c, 3.2, (9, 62))
    c.paint(c.rect(4, 76.5, 40, 1.2), (150, 148, 140), 0.5)  # scuffed kick strip


def d_school_veneer(c):
    outer, leaf = frame_and_leaf(c, frame=mat((226, 224, 216)))
    wood = (150, 70, 38)
    tex = c.planks(wood, leaf, [], seed=21, var=0.03, grain=0.30)
    c.add(leaf, mat(wood), outline=0.6, bevel=0.9, tex=tex)
    c.add(c.rect(5, 6, 38, 66), mat((140, 62, 34)), outline=0.0, bevel=0.0) if False else None
    lever(c, 40.5, 40)
    c.add(c.circle((40.5, 49.0), 1.2), STEEL, outline=0.3, bevel=0.3)
    hinges(c, 3.4, (10, 60))
    c.add(c.rect(3, 77, 42, 1.8), mat((90, 40, 24)), outline=0.2, bevel=0.2)


def d_school_firesteel(c):
    outer, leaf = frame_and_leaf(c, frame=mat((70, 98, 130)), inset=2.4)
    base = mat((150, 162, 158))
    n = c.streaks(0, length=50, scale=3, seed=7)
    tex = np.clip(np.array(base["base"], np.float32) * (0.95 + 0.1 * n[..., None]), 0, 255)
    c.add(leaf, base, outline=0.6, bevel=1.0, tex=tex)
    # door closer: box on the leaf, arm up to the frame
    c.add(c.rect(26, 5, 17, 4.6), STEEL, outline=0.5, bevel=0.6)
    c.add(c.strip([(40, 5), (46, 2.2)], 1.1, True), STEEL_D, outline=0.3, bevel=0.3)
    lever(c, 11.5, 44, BLACK)
    c.add(c.rect(10.2, 53, 2.6, 4.2), BLACK, outline=0.3, bevel=0.3)
    c.add(c.rect(44.2, 12, 1.8, 6), STEEL_D, outline=0.3, bevel=0.3); c.add(c.rect(44.2, 58, 1.8, 6), STEEL_D, outline=0.3, bevel=0.3)
    c.paint(c.rect(3, 74, 42, 2.0), (110, 120, 118), 0.5)


def d_school_tech(c):
    outer, leaf = frame_and_leaf(c, frame=mat((214, 212, 204)))
    base = mat((88, 60, 46))
    n = c.streaks(0, length=40, scale=2, seed=9)
    tex = np.clip(np.array(base["base"], np.float32) * (0.9 + 0.2 * n[..., None]), 0, 255)
    c.add(leaf, base, outline=0.6, bevel=1.0, tex=tex)
    box = c.rect(9, 52, 30, 18)
    c.add(box, mat((58, 38, 30)), outline=0.6, bevel=0)
    for y in np.arange(53.2, 69, 2.4):
        c.add(c.strip([(9.8, y), (38.2, y)], 1.3, False), mat((74, 50, 40)), outline=0.25, bevel=0.3)
    lever(c, 40.5, 34, BLACK)
    c.add(c.rect(39.0, 44, 3.0, 2.4), STEEL_D, outline=0.3, bevel=0.3)
    c.add(c.rect(44.2, 10, 1.8, 6), STEEL_D, outline=0.3, bevel=0.3); c.add(c.rect(44.2, 46, 1.8, 6), STEEL_D, outline=0.3, bevel=0.3)


def d_school_glass(c):
    alu = mat((176, 174, 168))
    outer, _ = frame_and_leaf(c, frame=mat((120, 120, 118)))
    leaf = c.rect(2, 2, W - 4, H - 2)
    c.add(leaf, alu, outline=0.5, bevel=1.0)
    gl = c.rect(6, 6, 36, 62)
    c.add(gl, mat((50, 54, 58)), outline=0.6, bevel=0)
    glass_fill(c, gl)
    sky = c.poly([(6, 40), (28, 6), (42, 6), (42, 14), (14, 68), (6, 68)])
    c.paint(sky, (120, 150, 176), 0.18, clip=gl)
    c.add(c.rect(2, 69, 44, 8), alu, outline=0.4, bevel=0.6)  # bottom rail
    # black push handle bar on the lock side
    c.add(c.rect(37.6, 28, 2.6, 26), BLACK, outline=0.4, bevel=0.5)
    c.add(c.rect(36.0, 30, 6, 2.2), STEEL_D, outline=0.3, bevel=0.3)
    c.add(c.rect(36.0, 50, 6, 2.2), STEEL_D, outline=0.3, bevel=0.3)


def d_school_glazedwood(c):
    outer, leaf = frame_and_leaf(c, arched=True, frame=mat((200, 196, 184)), inset=2.2)
    wood = (150, 92, 52)
    tex = c.planks(wood, leaf, [], seed=31, var=0.05, grain=0.35)
    c.add(leaf, mat(wood), outline=0.6, bevel=1.0, tex=tex)
    paneclip = leaf
    for x0 in (6.5, 25.5):
        for (y0, y1) in ((4, 17), (19, 31), (33, 45), (47, 59)):
            pane = c.rect(x0, y0, 16, y1 - y0)
            pane = cv2.bitwise_and(pane, paneclip)
            c.add(pane, mat((170, 190, 196)), outline=0.4, bevel=0)
            c.paint(pane, (210, 224, 226), 0.55)
            refl = np.clip(1 - np.abs((c.X + c.Y) % 18 - 5) / 2.6, 0, 1) * 0.35
            a = (pane.astype(np.float32) / 255.0 * refl)[..., None]
            c.img[..., :3] = c.img[..., :3] * (1 - a) + np.array([245, 245, 240], np.float32) * a
    c.add(c.rect(6.5, 62, 35, 12), mat((140, 84, 46)), outline=0.4, bevel=0.7)
    c.add(c.strip([(24, 4), (24, 74)], 1.2, False), mat((120, 70, 40)), outline=0.3, bevel=0.4)
    c.add(c.rect(20.4, 40, 2.4, 8), mat((50, 44, 42)), outline=0.3, bevel=0.4)
    c.add(c.strip([(21.6, 43.5), (17.6, 45)], 1.3, True), mat((50, 44, 42)), outline=0.3, bevel=0.3)


def d_school_greenpanel(c):
    green = (40, 88, 62)
    outer, leaf = frame_and_leaf(c, frame=mat((52, 80, 62)))
    n = c.streaks(0, length=26, scale=1.4, seed=41)
    tex = np.clip(np.array(mat(green)["base"], np.float32) * (0.82 + 0.34 * n[..., None]), 0, 255)
    c.add(leaf, mat(green), outline=0.6, bevel=0.9, tex=tex)
    for (x0, y0, w, h) in ((7, 7, 34, 17), (7, 29, 34, 27), (7, 61, 34, 13)):
        p = c.rect(x0, y0, w, h)
        c.add(p, mat((34, 76, 54)), outline=0.5, bevel=0.9)
    # worn paint: lighter chips at the edges
    w = c.streaks(0, length=10, scale=0.5, seed=44)
    chips = np.clip((w - 0.7) * 4, 0, 1)
    a = (leaf.astype(np.float32) / 255.0 * chips * 0.5)[..., None]
    c.img[..., :3] = c.img[..., :3] * (1 - a) + np.array([140, 150, 130], np.float32) * a
    # hasp with padlock
    c.add(c.rect(24.4, 42.6, 21, 2.6), IRONG, outline=0.4, bevel=0.5)
    c.add(c.rect(30.4, 45, 3.8, 5), STEEL, outline=0.4, bevel=0.5)
    c.add(c.ring((32.3, 46), 1.5, 0.8), STEEL_D, outline=0.3, bevel=0.2)
    c.add(c.strip([(4, 14), (13, 14)], 2.0, False), IRONG, outline=0.3, bevel=0.3)
    c.add(c.strip([(4, 66), (13, 66)], 2.0, False), IRONG, outline=0.3, bevel=0.3)
    c.add(c.rect(3.6, 76.6, 41, 2.6), mat((32, 66, 46)), outline=0.2, bevel=0.3)


IRONG = mat((54, 54, 58))


def d_school_perforated(c):
    outer, leaf = frame_and_leaf(c, frame=mat((190, 192, 196)), inset=3.0)
    base = mat((92, 94, 98))
    c.add(leaf, base, outline=0.6, bevel=1.0)
    for x0, w in ((7, 7), (17, 14), (34, 7)):
        p = c.rect(x0, 6, w, 62)
        c.add(p, mat((78, 80, 84)), outline=0.4, bevel=0.5)
        for yy in np.arange(8, 67, 2.4):
            for xx in np.arange(x0 + 1.4, x0 + w - 0.5, 2.4):
                c.paint(c.circle((xx, yy), 0.5), (30, 30, 34), 0.95, clip=p)
    c.add(c.rect(6, 70, 36, 5), mat((84, 86, 90)), outline=0.4, bevel=0.6)
    c.add(c.rect(41.0, 36, 3.4, 6), mat((130, 100, 66)), outline=0.4, bevel=0.5)
    c.add(c.circle((42.7, 46), 1.5), STEEL_D, outline=0.3, bevel=0.3)
    c.add(c.rect(0.2, 3, 2.4, 70), mat((190, 190, 196)), outline=0.2, bevel=0.4)
    c.add(c.rect(45.4, 3, 2.4, 70), mat((190, 190, 196)), outline=0.2, bevel=0.4)


def d_school_osb(c, taped=True):
    lumber = mat((206, 176, 120))
    outer, leaf = frame_and_leaf(c, frame=lumber, inset=3.0)
    rng = np.random.default_rng(55)
    tex = np.zeros((c.H, c.W, 3), np.float32) + np.array([112, 148, 176], np.float32)   # BGR of an OSB tan
    for _ in range(520):
        x, y = rng.uniform(0, W), rng.uniform(0, H)
        w, h = rng.uniform(1.4, 4.6), rng.uniform(0.5, 1.2)
        k = rng.uniform(0.78, 1.18)
        x0, y0 = int(x * D.SS), int(y * D.SS)
        x1, y1 = int((x + w) * D.SS), int((y + h) * D.SS)
        tex[max(y0, 0):y1, max(x0, 0):x1] = np.array([112, 148, 176], np.float32) * k
    tex = cv2.GaussianBlur(tex, (0, 0), 0.5 * D.SS / 2)
    c.add(leaf, mat((176, 148, 112)), outline=0.6, bevel=0.8, tex=tex)
    c.add(c.rect(2.6, 36.6, 42.8, 0.6), mat((120, 90, 60)), outline=0, bevel=0)
    # red-white site tape, crossed
    for pts in ((((4, 8), (44, 52)), ((44, 14), (6, 58))) if taped else (((4, 8), (12, 17)), ((44, 14), (37, 22)))):
        band = c.strip(list(pts), 4.2, False)
        c.paint(band, (240, 240, 236), 1.0, clip=leaf)
        t = ((c.X - pts[0][0]) * (pts[1][0] - pts[0][0]) + (c.Y - pts[0][1]) * (pts[1][1] - pts[0][1])) / (np.hypot(pts[1][0] - pts[0][0], pts[1][1] - pts[0][1]))
        stripes = ((t // 3.6).astype(np.int32) % 2 == 0).astype(np.uint8) * 255
        c.paint(cv2.bitwise_and(band, stripes), (214, 36, 36), 1.0, clip=leaf)
    # hasp with padlock
    c.add(c.rect(34, 40, 9, 2.4), STEEL_D, outline=0.4, bevel=0.4)
    c.add(c.rect(38, 42.4, 3.6, 4.6), mat((200, 160, 60)), outline=0.4, bevel=0.5)
    for (x, y) in ((6, 6), (42, 6), (6, 72), (42, 72)):
        c.paint(c.circle((x, y), 0.6), (70, 70, 74))


def d_school_pullbars(c):
    outer, _ = frame_and_leaf(c, frame=mat((150, 152, 156)))
    leaf = c.rect(2, 2, W - 4, H - 2)
    c.add(leaf, mat((200, 202, 204)), outline=0.5, bevel=1.0)
    gl = c.rect(6, 6, 36, 56)
    c.add(gl, mat((60, 62, 66)), outline=0.6, bevel=0)
    glass_fill(c, gl)
    c.paint(c.poly([(6, 36), (24, 6), (36, 6), (6, 56)]), (150, 120, 110), 0.22, clip=gl)
    c.add(c.rect(2, 63, 44, 14), mat((196, 198, 200)), outline=0.4, bevel=0.6)
    c.paint(c.poly([(6, 62), (6, 52), (14, 62)]), (196, 198, 200), 1.0)
    # three vertical pull bars with ball ends, different lengths
    for x, y1, ball in ((30.5, 60, (226, 226, 222)), (35.0, 64, (232, 232, 230)), (39.5, 58, (176, 150, 130))):
        c.add(c.strip([(x, 38), (x, y1)], 1.6, False), mat((210, 212, 214)), outline=0.4, bevel=0.5)
        c.add(c.circle((x, 37.2), 1.9), mat(ball), outline=0.4, bevel=0.6)
    c.add(c.rect(43.2, 43, 1.8, 3.0), STEEL_D, outline=0.2, bevel=0.2)


def d_school_greenglass(c):
    gm = mat((54, 112, 62))
    outer, _ = frame_and_leaf(c, frame=gm)
    leaf = c.rect(2.5, 2.5, W - 5, H - 2.5)
    c.add(leaf, gm, outline=0.5, bevel=1.0)
    for (y0, y1) in ((6.5, 38), (43.5, 72)):
        gl = c.rect(6.5, y0, 35, y1 - y0)
        c.add(gl, mat((40, 46, 44)), outline=0.5, bevel=0)
        glass_fill(c, gl)
        c.paint(c.poly([(6.5, y1), (6.5, y1 - 14), (6.5 + 22, y0), (6.5 + 33, y0)]), (150, 180, 150), 0.16, clip=gl)
    c.add(c.rect(2.5, 73, 43, 5), gm, outline=0.3, bevel=0.5)
    c.add(c.rect(40.2, 36, 2.2, 14), BLACK, outline=0.3, bevel=0.5)
    c.add(c.rect(38.4, 38, 3.8, 1.6), BLACK, outline=0.2, bevel=0.2); c.add(c.rect(38.4, 47, 3.8, 1.6), BLACK, outline=0.2, bevel=0.2)
    c.add(c.rect(44.0, 12, 1.8, 6), STEEL_D, outline=0.3, bevel=0.3); c.add(c.rect(44.0, 58, 1.8, 6), STEEL_D, outline=0.3, bevel=0.3)


def d_school_bluewood(c):
    blue = (106, 126, 150)
    outer, leaf = frame_and_leaf(c, frame=mat((92, 110, 134)), inset=2.4)
    tex = c.planks(blue, leaf, [], seed=81, var=0.03, grain=0.30)
    w = c.streaks(0, length=24, scale=0.8, seed=82)
    wash = np.clip((w - 0.6) * 3.4, 0, 1)[..., None]
    tex = tex * (1 - 0.5 * wash) + np.array([176, 176, 168], np.float32) * 0.5 * wash   # peeling paint, lighter wood
    c.add(leaf, mat(blue), outline=0.6, bevel=1.0, tex=tex)
    top = c.rect(7, 7, 34, 41)
    c.add(top, mat((236, 236, 230)), outline=0.0, bevel=0)           # white glazing frame
    gl = c.rect(8.4, 8.4, 31.2, 38.2)
    c.add(gl, mat((70, 74, 80)), outline=0.4, bevel=0)
    glass_fill(c, gl)
    c.add(c.rect(5.5, 33, 37, 5.2), mat((110, 130, 154)), outline=0.5, bevel=0.8)   # push board across the glass
    for y in np.arange(54, 76, 4.4):                                   # horizontal boards below
        c.paint(c.strip([(3, y), (45, y)], 0.45, False), (50, 62, 78), 0.8, clip=leaf)
    c.add(c.rect(39.0, 50, 2.4, 4.4), STEEL_D, outline=0.3, bevel=0.3)


def d_school_frenchwindow(c):
    brown = (96, 58, 34)
    outer, leaf = frame_and_leaf(c, frame=mat((84, 50, 30)), inset=2.0)
    tex = c.planks(brown, leaf, [], seed=91, var=0.04, grain=0.32)
    c.add(leaf, mat(brown), outline=0.6, bevel=1.0, tex=tex)
    for (y0, y1) in ((6, 21), (23, 38), (40, 55)):
        for x0 in (6.5, 25.5):
            p = c.rect(x0, y0, 16, y1 - y0)
            c.add(p, mat((150, 176, 196)), outline=0.4, bevel=0)
            c.paint(p, (170, 200, 220), 0.55)
            sky = np.clip(1 - (c.Y - y0) / max(y1 - y0, 1), 0, 1) * 0.0
            refl = np.clip(1 - np.abs((c.X + c.Y * 1.1) % 20 - 5) / 2.2, 0, 1) * 0.32
            a = (p.astype(np.float32) / 255.0 * refl)[..., None]
            c.img[..., :3] = c.img[..., :3] * (1 - a) + np.array([245, 245, 240], np.float32) * a
    c.paint(c.rect(6.5, 50, 16, 5), (96, 140, 70), 0.55, clip=c.rect(6.5, 40, 16, 15))   # a bit of green outside
    c.paint(c.rect(25.5, 50, 16, 5), (120, 120, 126), 0.5, clip=c.rect(25.5, 40, 16, 15))
    c.add(c.rect(6.5, 58, 35, 15), mat((90, 54, 32)), outline=0.4, bevel=0.8)
    c.add(c.rect(40.6, 44, 2.0, 8), STEEL, outline=0.3, bevel=0.4)
    c.add(c.strip([(41.6, 47), (36, 47)], 1.4, True), STEEL, outline=0.3, bevel=0.3)


def d_school_posthorn(c):
    outer, leaf = frame_and_leaf(c, frame=mat((142, 52, 40)), inset=2.6)
    n = c.streaks(0, length=70, scale=0.35, seed=95)
    tex = np.clip(np.array(mat((214, 168, 108))["base"], np.float32) * (0.86 + 0.28 * n[..., None]), 0, 255)
    c.add(leaf, mat((214, 168, 108)), outline=0.6, bevel=0.9, tex=tex)
    c.paint(c.rect(23.7, 3, 0.7, 76), (120, 82, 50), 0.7, clip=leaf)          # gap between the two leaves
    gold = mat((214, 172, 70))
    c.add(c.ring((23, 32), 8.6, 2.6), gold, outline=0.5, bevel=0.6)
    c.add(c.poly([(28, 26), (38, 17), (39.5, 22), (35.5, 36), (30, 34)]), gold, outline=0.5, bevel=0.6)   # flared bell
    c.add(c.strip([(16.5, 36), (8, 33.5)], 1.7, True), gold, outline=0.4, bevel=0.4)                        # mouthpiece
    c.add(c.circle((7.4, 33.3), 1.3), gold, outline=0.4, bevel=0.4)
    red = mat((146, 66, 58))
    c.add(c.rect(17, 40, 13, 3.2), red, outline=0.4, bevel=0.5)
    c.add(c.strip([(23.6, 43), (23.6, 54)], 1.4, False), red, outline=0.3, bevel=0.3)
    c.add(c.circle((23.6, 56.5), 2.2), red, outline=0.4, bevel=0.5)
    c.add(c.rect(40.2, 46, 2.2, 8), mat((200, 164, 70)), outline=0.3, bevel=0.4)
    c.add(c.circle((41.3, 56), 1.2), mat((200, 164, 70)), outline=0.3, bevel=0.3)


DOORS_S = {"school_white": (d_school_white, False), "school_veneer": (d_school_veneer, False),
           "school_firesteel": (d_school_firesteel, False), "school_tech": (d_school_tech, False),
           "school_glass": (d_school_glass, False), "school_glazedwood": (d_school_glazedwood, True),
           "school_greenpanel": (d_school_greenpanel, False), "school_perforated": (d_school_perforated, False),
           "school_pullbars": (d_school_pullbars, False), "school_greenglass": (d_school_greenglass, False), "school_bluewood": (d_school_bluewood, False), "school_frenchwindow": (d_school_frenchwindow, False), "school_posthorn": (d_school_posthorn, False),
           "school_osb_taped": (d_school_osb, False), "school_osb": (lambda c: d_school_osb(c, False), False)}
LOCKS_S = {"school_white": (40.5, 46.0), "school_veneer": (40.5, 42.0), "school_firesteel": (11.5, 46.0),
           "school_tech": (40.5, 36.0), "school_glass": (38.9, 41.0), "school_glazedwood": (21.6, 44.0),
           "school_greenpanel": (32.3, 47.0), "school_perforated": (42.7, 46.0), "school_pullbars": (39.5, 50.0), "school_greenglass": (41.3, 43.0), "school_bluewood": (40.2, 52.0), "school_frenchwindow": (41.6, 47.0), "school_posthorn": (41.3, 50.0),
           "school_osb_taped": (39.8, 44.0), "school_osb": (39.8, 44.0)}


def main(out_dir, merge=None):
    os.makedirs(out_dir, exist_ok=True)
    info = {}
    for name, (fn, arched) in DOORS_S.items():
        c = Canvas(48, 80, seed=3)
        fn(c)
        for scale, suffix in ((1, ""), (2, "_2x")):
            img = c.to_png(48 * scale, 80 * scale)
            cv2.imwrite(os.path.join(out_dir, f"door_{name}{suffix}.png"), img)
            cv2.imwrite(os.path.join(out_dir, f"door_{name}_open{suffix}.png"), open_version(img, arched, scale))
        info[name] = {"size": [48, 80], "origin": "bottom_center", "arched": arched, "lock": list(LOCKS_S[name])}
    if merge:
        with open(merge, encoding="utf-8") as f:
            data = json.load(f)
        data.update(info)
        with open(os.path.join(out_dir, "doors.json"), "w", encoding="utf-8") as f:
            json.dump(data, f, indent=2)
    print(len(DOORS_S), "school doors")


if __name__ == "__main__":
    args = sys.argv[1:]
    merge = args[args.index("--merge-json") + 1] if "--merge-json" in args else None
    main(args[0], merge)
