"""Generate launcher / notification / QS-tile icons for Silent Caller.

Mark: a bell with a mute slash cut through it.
Everything is drawn at 4x and downsampled, which is the cheapest antialiasing
we get without a real vector renderer.
"""

import os

from PIL import Image, ImageDraw

RES = r"D:\FlutterProjects\silent_caller\android\app\src\main\res"

SS = 4          # supersample factor
BASE = 1000     # logical drawing canvas


def handset_layer(canvas, white=(255, 255, 255, 255), slash=True):
    """Draw a bell-with-mute-slash on a transparent square canvas of `canvas` px."""
    size = canvas * SS
    scale = size / BASE
    img = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)

    def s(*vals):
        return [v * scale for v in vals]

    # Bell: knob, domed top, straight body, flared lip, clapper.
    d.ellipse(s(452, 105, 548, 201), fill=white)
    d.pieslice(s(288, 186, 712, 610), start=180, end=360, fill=white)
    d.rectangle(s(288, 396, 712, 690), fill=white)
    d.rounded_rectangle(s(212, 688, 788, 774), radius=43 * scale, fill=white)
    d.ellipse(s(443, 800, 557, 914), fill=white)

    if slash:
        # Punch a gap so the slash reads as a separate stroke, then stroke it.
        gap = Image.new("L", (size, size), 255)
        gd = ImageDraw.Draw(gap)
        gd.line(s(178, 150, 838, 810), fill=0, width=int(178 * scale))
        img.putalpha(Image.composite(img.getchannel("A"),
                                     Image.new("L", (size, size), 0), gap))
        d = ImageDraw.Draw(img)
        d.line(s(178, 150, 838, 810), fill=white, width=int(104 * scale))

    return img.resize((canvas, canvas), Image.LANCZOS)


def gradient(size, top=(79, 70, 229), bottom=(124, 58, 237)):
    img = Image.new("RGB", (size, size))
    d = ImageDraw.Draw(img)
    for y in range(size):
        t = y / max(1, size - 1)
        d.line(
            [(0, y), (size, y)],
            fill=tuple(int(top[i] + (bottom[i] - top[i]) * t) for i in range(3)),
        )
    return img.convert("RGBA")


def rounded_mask(size, radius_ratio=0.22):
    m = Image.new("L", (size * SS, size * SS), 0)
    ImageDraw.Draw(m).rounded_rectangle(
        [0, 0, size * SS - 1, size * SS - 1],
        radius=size * SS * radius_ratio,
        fill=255,
    )
    return m.resize((size, size), Image.LANCZOS)


def circle_mask(size):
    m = Image.new("L", (size * SS, size * SS), 0)
    ImageDraw.Draw(m).ellipse([0, 0, size * SS - 1, size * SS - 1], fill=255)
    return m.resize((size, size), Image.LANCZOS)


def write(path, img):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    img.save(path)
    print("  ", os.path.relpath(path, RES))


# ---------------------------------------------------------------- adaptive
# Foreground is 108dp with only the central 72dp guaranteed visible, so the
# mark is drawn at 56% of the canvas and centred.
print("adaptive foreground:")
for folder, px in [("mipmap-mdpi", 108), ("mipmap-hdpi", 162),
                   ("mipmap-xhdpi", 216), ("mipmap-xxhdpi", 324),
                   ("mipmap-xxxhdpi", 432)]:
    fg = Image.new("RGBA", (px, px), (0, 0, 0, 0))
    mark = handset_layer(int(px * 0.58))
    fg.paste(mark, ((px - mark.width) // 2, (px - mark.height) // 2), mark)
    write(os.path.join(RES, folder, "ic_launcher_foreground.png"), fg)
    # Themed-icon variant (Android 13+): same shape, system tints it.
    write(os.path.join(RES, folder, "ic_launcher_monochrome.png"), fg)

# ------------------------------------------------------------------ legacy
print("legacy launcher:")
for folder, px in [("mipmap-mdpi", 48), ("mipmap-hdpi", 72),
                   ("mipmap-xhdpi", 96), ("mipmap-xxhdpi", 144),
                   ("mipmap-xxxhdpi", 192)]:
    for name, mask in [("ic_launcher.png", rounded_mask(px)),
                       ("ic_launcher_round.png", circle_mask(px))]:
        bg = gradient(px)
        mark = handset_layer(int(px * 0.64))
        bg.paste(mark, ((px - mark.width) // 2, (px - mark.height) // 2), mark)
        out = Image.new("RGBA", (px, px), (0, 0, 0, 0))
        out.paste(bg, (0, 0), mask)
        write(os.path.join(RES, folder, name), out)

# ------------------------------------------- notification / quick settings
# Must be pure white on transparent; the system tints them.
print("status bar + tile:")
for folder, px in [("drawable-mdpi", 24), ("drawable-hdpi", 36),
                   ("drawable-xhdpi", 48), ("drawable-xxhdpi", 72),
                   ("drawable-xxxhdpi", 96)]:
    mark = handset_layer(px)
    write(os.path.join(RES, folder, "ic_status_silenced.png"), mark)

print("done")
