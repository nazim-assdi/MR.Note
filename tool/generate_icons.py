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
    """Load the approved square brand artwork and prepare a hi-res app icon."""
    source = ROOT / "assets" / "mr_note_source.webp"
    if not source.exists():
        raise SystemExit(f"Missing source app icon: {source}")
    image = Image.open(source).convert("RGBA")
    if image.width != image.height:
        side = min(image.size)
        left = (image.width - side) // 2
        top = (image.height - side) // 2
        image = image.crop((left, top, left + side, top + side))
    return image.resize((SIZE, SIZE), Image.Resampling.LANCZOS)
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
