#!/usr/bin/env python3
"""Render the Lucid boot animation frames in the current Lucid colours.

    render.py OUT_DIR [--gif PREVIEW.gif]

Colours come from ~/.cache/lucid/colours.json (ring and dot: primary,
sparkle: on_surface); without it the logo keeps Lucid's own cyan.
The logo geometry is Lucid's assets/logo-mark.svg (MIT, Sn3akyy1).
"""
import argparse
import json
import math
import os
import sys

import cairo
from PIL import Image, ImageFilter

FPS = 50            # Plymouth's script redraws at 50 Hz: one frame per redraw
# intro, played once: the logo assembles, then holds briefly
INTRO_DRAW = 45     # 0.9 s
INTRO_HOLD = 8      # 0.16 s, so the assembly flows straight into the first spin
INTRO = INTRO_DRAW + INTRO_HOLD
# loop, repeated until boot ends: a counter-clockwise spin, then a short rest
# at the resting "C"; it starts and ends there, so cycles join without a jump
SPIN = 60           # 1.2 s
REST = 15           # 0.3 s
LOOP = SPIN + REST
STAR_EASE = 8       # 0.16 s: the star dims into a spin and brightens out of it
STAR_DIM = 0.6      # star opacity while spinning (1.0 while parked)
SIZE = 240          # frame size in px
LOGO = 150          # logo size in px (the 24-unit viewBox)
UNIT = LOGO / 24.0

# from logo-mark.svg: the ring is r 7.4 around (12,12), open on the right,
# drawn from -58 deg the long way round to +20 deg; the dot sits in the gap
RING_R = 7.4
RING_W = 3.0
RING_START = math.atan2(5.72 - 12, 15.92 - 12)          # about -58 deg
RING_SPAN = 2 * math.pi - (math.atan2(14.53 - 12, 18.95 - 12) - RING_START)
DOT_X, DOT_Y, DOT_R = 21.0, 9.4, 1.0


def hex_rgb(h):
    h = h.lstrip("#")
    return tuple(int(h[i:i + 2], 16) / 255 for i in (0, 2, 4))


def palette():
    path = os.path.expanduser("~/.cache/lucid/colours.json")
    try:
        c = json.load(open(path))["colors"]
        pick = lambda k: hex_rgb(c[k]["dark"]["color"])
        return pick("primary"), pick("on_surface")
    except (OSError, KeyError, ValueError):
        print("render: no Lucid palette, using Lucid's cyan", file=sys.stderr)
        return hex_rgb("#00F0FF"), hex_rgb("#F4F4F4")


def ease_out(t):
    t = min(max(t, 0.0), 1.0)
    return 1 - (1 - t) ** 3


def ease_in_out(t):
    t = min(max(t, 0.0), 1.0)
    return 4 * t ** 3 if t < 0.5 else 1 - (-2 * t + 2) ** 3 / 2


def back_out(t):
    # overshoots a little, then settles
    t = min(max(t, 0.0), 1.0)
    c = 1.70158
    return 1 + (c + 1) * (t - 1) ** 3 + c * (t - 1) ** 2


def sparkle_path(cr):
    # the four-pointed star, centred on (0,0), in logo units
    cr.move_to(0, -4.6)
    cr.curve_to(0.598, -1.38, 1.38, -0.598, 4.6, 0)
    cr.curve_to(1.38, 0.598, 0.598, 1.38, 0, 4.6)
    cr.curve_to(-0.598, 1.38, -1.38, 0.598, -4.6, 0)
    cr.curve_to(-1.38, -0.598, -0.598, -1.38, 0, -4.6)
    cr.close_path()


def draw(accent, star, sweep, turn, star_scale, star_spin, star_alpha, dot_scale):
    """One frame: sweep = drawn part of the ring (0..1), turn = rotation of
    ring and dot (radians), the rest shape the sparkle and the dot."""
    surf = cairo.ImageSurface(cairo.FORMAT_ARGB32, SIZE, SIZE)
    cr = cairo.Context(surf)
    cr.translate(SIZE / 2, SIZE / 2)
    cr.scale(UNIT, UNIT)

    cr.save()
    cr.rotate(turn)
    if sweep > 0.001:
        cr.set_source_rgb(*accent)
        cr.set_line_width(RING_W)
        cr.set_line_cap(cairo.LINE_CAP_ROUND)
        cr.arc_negative(0, 0, RING_R, RING_START, RING_START - RING_SPAN * sweep)
        cr.stroke()
    if dot_scale > 0.001:
        cr.set_source_rgb(*accent)
        cr.arc(DOT_X - 12, DOT_Y - 12, DOT_R * dot_scale, 0, 2 * math.pi)
        cr.fill()
    cr.restore()

    if star_scale > 0.001 and star_alpha > 0.001:
        cr.save()
        cr.rotate(star_spin)
        cr.scale(star_scale, star_scale)
        sparkle_path(cr)
        cr.set_source_rgba(*star, star_alpha)
        cr.fill()
        cr.restore()

    surf.flush()
    img = Image.frombuffer("RGBA", (SIZE, SIZE), bytes(surf.get_data()), "raw", "BGRa", 0, 1)
    # a soft glow in the accent colour under the logo
    glow = img.filter(ImageFilter.GaussianBlur(9))
    alpha = glow.getchannel("A").point(lambda a: int(a * 0.55))
    glow = Image.new("RGBA", img.size, tuple(int(v * 255) for v in accent) + (0,))
    glow.putalpha(alpha)
    return Image.alpha_composite(glow, img)


def intro_frame(i, accent, star):
    t = min(i / (INTRO_DRAW - 1), 1.0)              # holds at the end
    sweep = ease_out(t / 0.7)                       # ring draws in 0..70%
    st = (t - 0.25) / 0.55                          # sparkle 25..80%
    ds = (t - 0.6) / 0.4                            # dot 60..100%
    return draw(accent, star,
                sweep=sweep,
                turn=-0.6 * (1 - ease_out(t / 0.7)),  # settles as it draws
                star_scale=max(0.0, back_out(st)) if st > 0 else 0.0,
                star_spin=(1 - ease_out(st)) * math.pi / 2,
                star_alpha=ease_out(st),
                dot_scale=back_out(ds) if ds > 0 else 0.0)


def smoothstep(t):
    t = min(max(t, 0.0), 1.0)
    return t * t * (3 - 2 * t)


def loop_frame(i, accent, star):
    if i < SPIN:
        turn = -2 * math.pi * ease_in_out(i / SPIN)   # counter-clockwise
        # 0 when parked, 1 in mid-spin, eased over STAR_EASE frames each way
        motion = min(smoothstep(i / STAR_EASE), smoothstep((SPIN - i) / STAR_EASE))
    else:
        turn, motion = 0.0, 0.0                       # resting "C"
    return draw(accent, star,
                sweep=1.0,
                turn=turn,
                star_scale=1.0 - 0.06 * motion,
                star_spin=0.0,
                star_alpha=1.0 - (1.0 - STAR_DIM) * motion,
                dot_scale=1.0)


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("out")
    ap.add_argument("--gif")
    a = ap.parse_args()
    accent, star = palette()
    os.makedirs(a.out, exist_ok=True)

    intro = [intro_frame(i, accent, star) for i in range(INTRO)]
    loop = [loop_frame(i, accent, star) for i in range(LOOP)]
    for i, f in enumerate(intro):
        f.save(os.path.join(a.out, f"intro-{i}.png"), optimize=True)
    for i, f in enumerate(loop):
        f.save(os.path.join(a.out, f"loop-{i}.png"), optimize=True)

    if a.gif:
        # the screen as it boots: black, the logo in the middle, a few turns
        W, H = 480, 300
        frames = []
        for f in [None] * 12 + intro + loop * 3:
            bg = Image.new("RGBA", (W, H), (0, 0, 0, 255))
            if f is not None:
                bg.alpha_composite(f, ((W - SIZE) // 2, (H - SIZE) // 2))
            frames.append(bg.convert("RGB"))
        frames[0].save(a.gif, save_all=True, append_images=frames[1:],
                       duration=1000 // FPS, loop=0, optimize=False)
    print(f"render: {INTRO}+{LOOP} frames, accent #{''.join(f'{int(v*255):02x}' for v in accent)}")


if __name__ == "__main__":
    main()
