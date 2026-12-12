from __future__ import annotations

from pathlib import Path
from PIL import Image, ImageDraw, ImageFilter

ROOT = Path(__file__).resolve().parents[1]
SIZE = 1024


def vertical_gradient(top: tuple[int, int, int], bottom: tuple[int, int, int]) -> Image.Image:
    image = Image.new("RGB", (SIZE, SIZE))
    draw = ImageDraw.Draw(image)
    for y in range(SIZE):
        t = y / (SIZE - 1)
        color = tuple(round(top[i] * (1 - t) + bottom[i] * t) for i in range(3))
        draw.line((0, y, SIZE, y), fill=color)
    return image


def make_icon() -> Image.Image:
    # Full-resolution, reusable brand mark: note page + pencil on a cobalt field.
    base = vertical_gradient((10, 126, 255), (4, 42, 185)).convert("RGBA")

    # Soft luminous curves in the background.
    glow = Image.new("RGBA", (SIZE, SIZE), (0, 0, 0, 0))
    gd = ImageDraw.Draw(glow)
    gd.ellipse((500, -280, 1300, 510), fill=(95, 185, 255, 82))
    gd.ellipse((-450, 620, 470, 1450), fill=(0, 30, 125, 70))
    glow = glow.filter(ImageFilter.GaussianBlur(65))
    base = Image.alpha_composite(base, glow)

    # Page shadow, then the clean white page.
    shadow = Image.new("RGBA", (SIZE, SIZE), (0, 0, 0, 0))
    sd = ImageDraw.Draw(shadow)
    sd.rounded_rectangle((172, 152, 770, 870), radius=105, fill=(0, 10, 76, 125))
    shadow = shadow.filter(ImageFilter.GaussianBlur(42))
    base = Image.alpha_composite(base, shadow)

    page = Image.new("RGBA", (SIZE, SIZE), (0, 0, 0, 0))
    pd = ImageDraw.Draw(page)
    pd.rounded_rectangle((182, 135, 748, 855), radius=100, fill=(250, 252, 255, 255))
    # Folded corner.
    pd.polygon([(575, 135), (748, 308), (624, 308), (575, 260)], fill=(218, 231, 255, 255))
    # Two quiet blue writing lines.
    pd.rounded_rectangle((270, 338, 590, 394), radius=28, fill=(111, 151, 231, 235))
    pd.rounded_rectangle((270, 448, 634, 504), radius=28, fill=(111, 151, 231, 220))
    base = Image.alpha_composite(base, page)

    # Pencil shadow.
    pencil_shadow = Image.new("RGBA", (SIZE, SIZE), (0, 0, 0, 0))
    ps = ImageDraw.Draw(pencil_shadow)
    ps.polygon([(370, 755), (434, 820), (833, 420), (768, 355)], fill=(0, 15, 70, 150))
    pencil_shadow = pencil_shadow.filter(ImageFilter.GaussianBlur(24))
    base = Image.alpha_composite(base, pencil_shadow)

    # Pencil barrel, dark ferrule, eraser and sharpened graphite tip.
    pencil = Image.new("RGBA", (SIZE, SIZE), (0, 0, 0, 0))
    p = ImageDraw.Draw(pencil)
    p.polygon([(350, 735), (415, 800), (815, 400), (750, 335)], fill=(0, 190, 139, 255))
    p.polygon([(394, 690), (460, 755), (812, 403), (746, 338)], fill=(57, 245, 171, 255))
    p.polygon([(750, 335), (815, 400), (870, 345), (804, 280)], fill=(0, 94, 93, 255))
    p.polygon([(804, 280), (870, 345), (900, 315), (835, 250)], fill=(239, 247, 255, 255))
    p.polygon([(350, 735), (415, 800), (310, 840)], fill=(239, 197, 143, 255))
    p.polygon([(310, 840), (350, 735), (378, 763)], fill=(39, 48, 68, 255))
    p.polygon([(310, 840), (330, 813), (350, 835)], fill=(19, 25, 43, 255))
    base = Image.alpha_composite(base, pencil)

    # Smooth rounded-square alpha for desktop icon and launchers.
    mask = Image.new("L", (SIZE * 3, SIZE * 3), 0)
    md = ImageDraw.Draw(mask)
    md.rounded_rectangle((0, 0, SIZE * 3 - 1, SIZE * 3 - 1), radius=430, fill=255)
    mask = mask.resize((SIZE, SIZE), Image.Resampling.LANCZOS)
    base.putalpha(mask)
    return base


def main() -> None:
    assets = ROOT / "assets"
    assets.mkdir(parents=True, exist_ok=True)
    icon = make_icon()
    png_path = assets / "mr_note.png"
    ico_path = assets / "mr_note.ico"
    icon.save(png_path, optimize=True)
    icon.save(ico_path, format="ICO", sizes=[(16, 16), (24, 24), (32, 32), (48, 48), (64, 64), (128, 128), (256, 256)])

    # Flutter creates native runner templates during CI; stamp the same icon into
    # the Windows executable before building. Inno Setup consumes this ICO too.
    windows_runner = ROOT / "windows" / "runner"
    if windows_runner.exists():
        runner_resources = windows_runner / "resources"
        runner_resources.mkdir(parents=True, exist_ok=True)
        icon.save(runner_resources / "app_icon.ico", format="ICO", sizes=[(16, 16), (24, 24), (32, 32), (48, 48), (64, 64), (128, 128), (256, 256)])
        rc = windows_runner / "Runner.rc"
        if rc.exists():
            rc_lines = rc.read_text(encoding="utf-8").splitlines()
            icon_line = 'IDI_APP_ICON ICON "resources/app_icon.ico"'
            replaced = False
            for index, line in enumerate(rc_lines):
                if "IDI_APP_ICON" in line and " ICON " in line:
                    rc_lines[index] = icon_line
                    replaced = True
                    break
            if not replaced:
                rc_lines.append(icon_line)
            rc.write_text("\n".join(rc_lines) + "\n", encoding="utf-8")

    print(f"Generated shared MR. Note icons: {png_path} and {ico_path}")


if __name__ == "__main__":
    main()
