#!/usr/bin/env python3
"""Draws the Chess Teacher icon (a king from Noto Sans Symbols 2, OFL) in the app's colours.
Outputs: data/icon.png (256 px, Linux desktop entry), data/icon.bmp (64 px window icon),
res/chessteacher.ico (Windows executable, 16-256 px)."""
from PIL import Image, ImageDraw, ImageFont

BG = (122, 82, 48, 255)      # brown accent of the light theme
FG = (250, 243, 228, 255)    # cream


def draw(size, rounded=True):
    img = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    r = size // 6 if rounded else 0
    d.rounded_rectangle([0, 0, size - 1, size - 1], radius=r, fill=BG)
    font = ImageFont.truetype("fonts/NotoSansSymbols2-Regular.ttf", int(size * 0.78))
    box = d.textbbox((0, 0), "♚", font=font)
    w, h = box[2] - box[0], box[3] - box[1]
    d.text(((size - w) / 2 - box[0], (size - h) / 2 - box[1]), "♚", font=font, fill=FG)
    return img


draw(256).save("data/icon.png")
# window icon: a plain square (SDL_LoadBMP reads it without an alpha channel)
draw(64, rounded=False).convert("RGB").save("data/icon.bmp")
big = draw(256)
big.save("res/chessteacher.ico", sizes=[(16, 16), (24, 24), (32, 32), (48, 48), (64, 64), (128, 128), (256, 256)])
print("icons written")
