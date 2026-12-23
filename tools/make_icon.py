"""Draw the Matric Mock app icon, adaptive foreground and splash logo."""
from PIL import Image, ImageDraw, ImageFilter

BG = (11, 15, 20)          # 0B0F14
BLUE = (91, 168, 255)      # 5BA8FF
TEAL = (61, 220, 151)      # 3DDC97
GOLD = (255, 176, 32)      # FFB020
WHITE = (233, 238, 246)    # E9EEF6

S = 4  # supersample


def gradient(size, start, end, horizontal=False):
    img = Image.new("RGB", size)
    d = ImageDraw.Draw(img)
    n = size[0] if horizontal else size[1]
    for i in range(n):
        t = i / max(n - 1, 1)
        c = tuple(round(a + (b - a) * t) for a, b in zip(start, end))
        if horizontal:
            d.line([(i, 0), (i, size[1])], fill=c)
        else:
            d.line([(0, i), (size[0], i)], fill=c)
    return img


def draw_cap(base_size, scale=1.0, background=None):
    """Return RGBA image of a graduation cap centred on a transparent canvas."""
    w = base_size
    cap = Image.new("RGBA", (w, w), (0, 0, 0, 0))
    big = w * S
    layer = Image.new("RGBA", (big, big), (0, 0, 0, 0))
    d = ImageDraw.Draw(layer)
    cx, cy = big / 2, big / 2
    u = big * scale / 1024.0  # design units

    # head band (the cap body) under the board
    band = [cx - 250 * u, cy + 30 * u, cx + 250 * u, cy + 240 * u]
    d.rounded_rectangle(band, radius=70 * u, fill=WHITE + (240,))

    # mortarboard diamond with a blue -> teal gradient
    pad = int(80 * u)
    x0, y0 = int(cx - 400 * u) - pad, int(cy - 220 * u) - pad
    x1, y1 = int(cx + 400 * u) + pad, int(cy + 220 * u) + pad
    mask = Image.new("L", (big, big), 0)
    md = ImageDraw.Draw(mask)
    md.polygon(
        [
            (cx, cy - 250 * u),
            (cx + 400 * u, cy),
            (cx, cy + 250 * u),
            (cx - 400 * u, cy),
        ],
        fill=255,
    )
    board = gradient((x1 - x0, y1 - y0), BLUE, TEAL, horizontal=True).convert("RGBA")
    layer.paste(board, (x0, y0), mask.crop((x0, y0, x1, y1)))

    # tassel: cord from the right corner, then the knot
    d.line(
        [(cx + 400 * u, cy + 10 * u), (cx + 400 * u, cy + 250 * u)],
        fill=GOLD + (255,),
        width=int(28 * u),
    )
    r = 38 * u
    d.ellipse([cx + 400 * u - r, cy + 250 * u - r, cx + 400 * u + r, cy + 250 * u + r], fill=GOLD + (255,))

    layer = layer.resize((w, w), Image.LANCZOS)
    cap.alpha_composite(layer)

    if background is not None:
        out = Image.new("RGBA", (w, w), background + (255,))
        out.alpha_composite(cap)
        return out
    return cap


def rounded_mask(size, radius):
    m = Image.new("L", size, 0)
    ImageDraw.Draw(m).rounded_rectangle([0, 0, size[0] - 1, size[1] - 1], radius=radius, fill=255)
    return m


def main():
    n = 1024
    # full icon: dark gradient + soft glow + cap
    bg = gradient((n, n), (19, 32, 46), BG).convert("RGBA")
    glow = Image.new("RGBA", (n, n), (0, 0, 0, 0))
    ImageDraw.Draw(glow).ellipse([-n // 4, -n // 3, n + n // 4, n + n // 3], fill=BLUE + (46,))
    glow = glow.filter(ImageFilter.GaussianBlur(140))
    bg.alpha_composite(glow)

    icon = draw_cap(n, scale=0.78, background=None)
    bg.alpha_composite(icon)
    bg.putalpha(rounded_mask((n, n), int(n * 0.22)))
    bg.save("assets/icon/app_icon.png")

    # adaptive foreground: 108dp canvas, art inside the 66dp safe circle
    fg = draw_cap(n, scale=0.62)
    fg.save("assets/icon/app_icon_foreground.png")

    # splash logo on transparent background
    splash = draw_cap(768, scale=0.9)
    splash.save("assets/icon/splash_logo.png")

    print("icons written")


if __name__ == "__main__":
    main()
