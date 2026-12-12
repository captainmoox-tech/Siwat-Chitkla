"""Draws the game icon (512x512) and thumbnail (1920x1080) for Steal a Blobby."""
import math
import sys
from PIL import Image, ImageDraw, ImageFilter, ImageFont

BOLD = "/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf"


def font(size):
    return ImageFont.truetype(BOLD, size)


def gradient(w, h, top, bottom):
    img = Image.new("RGB", (w, h))
    d = ImageDraw.Draw(img)
    for y in range(h):
        t = y / (h - 1)
        c = tuple(int(top[i] + (bottom[i] - top[i]) * t) for i in range(3))
        d.line([(0, y), (w, y)], fill=c)
    return img


def blobby(img, cx, cy, r, color, crown=False, angry=False):
    layer = Image.new("RGBA", img.size, (0, 0, 0, 0))
    d = ImageDraw.Draw(layer)
    # shadow
    d.ellipse([cx - r * 0.9, cy + r * 0.8, cx + r * 0.9, cy + r * 1.05], fill=(0, 0, 0, 90))
    # body (slightly squished jelly)
    d.ellipse([cx - r, cy - r * 0.92, cx + r, cy + r * 0.92], fill=color + (255,), outline=(20, 20, 30, 255), width=max(3, r // 18))
    # shine
    d.ellipse([cx - r * 0.6, cy - r * 0.72, cx - r * 0.15, cy - r * 0.38], fill=(255, 255, 255, 120))
    # eyes
    for s in (-1, 1):
        ex, ey, er = cx + s * r * 0.33, cy - r * 0.05, r * 0.24
        d.ellipse([ex - er, ey - er, ex + er, ey + er], fill=(255, 255, 255, 255), outline=(20, 20, 30, 255), width=max(2, r // 30))
        pr = er * 0.5
        px = ex + s * er * 0.15
        d.ellipse([px - pr, ey - pr + er * 0.1, px + pr, ey + pr + er * 0.1], fill=(15, 15, 20, 255))
        if angry:
            d.line([ex - er * 1.1, ey - er * (1.5 if s < 0 else 1.0), ex + er * 1.1, ey - er * (1.0 if s < 0 else 1.5)], fill=(20, 20, 30, 255), width=max(3, r // 14))
    # mouth
    mw = r * 0.32
    d.arc([cx - mw, cy + r * 0.12, cx + mw, cy + r * 0.5], 10, 170, fill=(20, 20, 30, 255), width=max(3, r // 18))
    if crown:
        top = cy - r * 0.92
        pts = [(cx - r * 0.45, top + r * 0.1), (cx - r * 0.45, top - r * 0.35), (cx - r * 0.22, top - r * 0.12),
               (cx, top - r * 0.45), (cx + r * 0.22, top - r * 0.12), (cx + r * 0.45, top - r * 0.35), (cx + r * 0.45, top + r * 0.1)]
        d.polygon(pts, fill=(255, 210, 40, 255), outline=(20, 20, 30, 255))
    img.alpha_composite(layer)


def outlined_text(d, xy, text, size, fill, stroke=8, anchor="mm"):
    d.text(xy, text, font=font(size), fill=fill, stroke_width=stroke, stroke_fill=(20, 20, 30), anchor=anchor)


def sparkles(img, pts):
    d = ImageDraw.Draw(img)
    for x, y, s in pts:
        d.polygon([(x, y - s), (x + s * 0.3, y - s * 0.3), (x + s, y), (x + s * 0.3, y + s * 0.3),
                   (x, y + s), (x - s * 0.3, y + s * 0.3), (x - s, y), (x - s * 0.3, y - s * 0.3)], fill=(255, 255, 255))


def icon(path):
    img = gradient(512, 512, (120, 60, 255), (255, 90, 190)).convert("RGBA")
    d = ImageDraw.Draw(img)
    # rays
    for i in range(16):
        a = i * math.pi / 8
        d.polygon([(256, 300), (256 + 600 * math.cos(a - 0.08), 300 + 600 * math.sin(a - 0.08)),
                   (256 + 600 * math.cos(a + 0.08), 300 + 600 * math.sin(a + 0.08))], fill=(255, 255, 255, 28))
    blobby(img, 256, 300, 150, (255, 200, 40), crown=True)
    # thief hand grabbing (simple glove)
    d = ImageDraw.Draw(img)
    sparkles(img, [(90, 120, 22), (430, 110, 18), (70, 420, 16)])
    d = ImageDraw.Draw(img)
    outlined_text(d, (256, 70), "STEAL A", 64, (255, 255, 255), 7)
    outlined_text(d, (256, 455), "BLOBBY!", 86, (120, 255, 140), 9)
    img.convert("RGB").save(path)


def thumbnail(path):
    W, H = 1920, 1080
    img = gradient(W, H, (90, 200, 255), (110, 210, 100)).convert("RGBA")
    d = ImageDraw.Draw(img)
    # conveyor
    d.rectangle([0, 760, W, 860], fill=(45, 45, 60), outline=(255, 200, 40), width=10)
    for x in range(0, W, 120):
        d.line([(x, 770), (x + 60, 850)], fill=(70, 70, 90), width=8)
    blobby(img, 330, 650, 130, (90, 210, 100))
    blobby(img, 700, 690, 90, (70, 140, 255))
    blobby(img, 1600, 640, 150, (255, 60, 120), angry=True)
    # the giant stolen one, carried overhead
    blobby(img, 1050, 440, 190, (255, 200, 40), crown=True)
    d = ImageDraw.Draw(img)
    # thief silhouette
    d.rounded_rectangle([1000, 640, 1100, 860], 30, fill=(40, 40, 55))
    d.ellipse([1005, 560, 1095, 650], fill=(40, 40, 55))
    d.line([(1010, 660), (900, 560)], fill=(40, 40, 55), width=34)
    d.line([(1090, 660), (1200, 560)], fill=(40, 40, 55), width=34)
    # speed lines
    for y in (560, 620, 680):
        d.line([(1290, y), (1420, y)], fill=(255, 255, 255), width=10)
    sparkles(img, [(200, 200, 34), (1750, 180, 30), (600, 260, 24)])
    d = ImageDraw.Draw(img)
    outlined_text(d, (W // 2, 110), "STEAL A BLOBBY!", 150, (255, 255, 255), 12)
    outlined_text(d, (W // 2, 960), "GROW  •  FUSE  •  STEAL", 92, (255, 230, 80), 10)
    outlined_text(d, (1380, 300), "LV 10!", 80, (255, 90, 90), 8)
    img.convert("RGB").save(path)


if __name__ == "__main__":
    out = sys.argv[1]
    icon(out + "/icon.png")
    thumbnail(out + "/thumbnail.png")
