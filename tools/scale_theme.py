#!/usr/bin/env python3
"""Scale the sizes in a GRUB theme.txt by a factor.

Usage:
    scale_theme.py SRC DST SCALE

Writes DST as a copy of SRC in which:
  * the sizes at the end of the font names (for example "Space Grotesk Regular 26")
    are multiplied by SCALE, rounded, and never go below 8;
  * the boot menu item sizes (item_height, item_spacing, item_padding) are
    multiplied by SCALE and rounded.

Only the names of the fonts that tools/lib.sh generates are changed.
"""

import re
import sys

FONT_NAME = re.compile(
    r'"((?:Space Grotesk (?:Regular|Bold))|(?:Chakra Petch SemiBold Regular)) (\d+)"'
)
ITEM_SIZE = re.compile(
    r"^(\s*(?:item_height|item_spacing|item_padding)\s*=\s*)(\d+)",
    re.MULTILINE,
)


def scale_font_size(base: int, scale: float) -> int:
    return max(8, int(base * scale + 0.5))


def scale_item_size(base: int, scale: float) -> int:
    return int(base * scale + 0.5)


def scale_theme(text: str, scale: float) -> str:
    text = FONT_NAME.sub(
        lambda m: f'"{m.group(1)} {scale_font_size(int(m.group(2)), scale)}"',
        text,
    )
    text = ITEM_SIZE.sub(
        lambda m: f"{m.group(1)}{scale_item_size(int(m.group(2)), scale)}",
        text,
    )
    return text


def main(argv: list[str]) -> int:
    if len(argv) != 4:
        print(__doc__.strip(), file=sys.stderr)
        return 2
    src, dst, scale_arg = argv[1], argv[2], argv[3]
    scale = float(scale_arg)
    with open(src, encoding="utf-8") as f:
        text = f.read()
    with open(dst, "w", encoding="utf-8") as f:
        f.write(scale_theme(text, scale))
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
