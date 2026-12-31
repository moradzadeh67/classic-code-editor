#!/usr/bin/env python3
"""Generate the three README diagrams for Classic Code Editor.

Standard library only. Run from anywhere:

    python3 tool/diagrams/generate.py

Next release: change VERSION (and the test totals if they changed), then re-run
the script. Layout, wrapping, heights and the rule checks are automatic.
"""

from __future__ import annotations

import html
import math
import re
import sys
from dataclasses import dataclass, field
from pathlib import Path

VERSION = "2.0.0+15"
TESTS_PASSED = 1093
TESTS_SKIPPED = 35

WIDTH = 1520
MARGIN = 24          # rule 3: 24 px from the canvas edge
EDGE_GAP = 16        # rule 3: 16 px between neighbouring cards/groups
PAD = 24             # card inner padding
TEXT_PAD = 12        # rule 2: minimum text padding inside a card
CHIP_PAD = 14
MIN_FONT = 20        # readability floor at README width
MAX_HEIGHT = 1300    # hard height cap for every diagram

ROOT = Path(__file__).resolve().parents[2]
OUT_DIR = ROOT / "assets" / "diagrams"

BG = "#f6f7fc"
FRAME = "#9aa3c4"
FRAME_INNER = "#d9dceb"
INK = "#141726"
SLATE = "#64748b"
SLATE_DARK = "#334155"
ORDERED = "#1f2937"
PURPLE = "#7c3aed"
BLUE = "#2563eb"
AMBER = "#b45309"
AMBER_BRIGHT = "#d97706"
GREEN = "#059669"
PINK = "#db2777"
SLATE94 = "#94a3b8"
CARD_LINE = "#e2e5f0"

PURPLE_FILL = "#f4e7ff"
BLUE_FILL = "#e8efff"
AMBER_FILL = "#fff5e0"
GREEN_FILL = "#e3f6ec"
SLATE_FILL = "#eef1f6"
PINK_FILL = "#fdeaf3"

MONO = "Menlo, 'Courier New', monospace"
SANS = "Arial, 'Helvetica Neue', sans-serif"

ASC = 0.9
DESC = 0.3


class LayoutError(Exception):
    pass


# --------------------------------------------------------------------------
# Facts read from the repository
# --------------------------------------------------------------------------

def dart_stems(folder: Path) -> list[str]:
    return sorted(p.stem for p in folder.glob("*.dart"))


def read_facts() -> dict:
    lib = ROOT / "lib"
    ui = lib / "ui"
    models = dart_stems(lib / "models")
    services = dart_stems(lib / "services")
    utils = dart_stems(lib / "utils")
    root_files = sorted(p.name for p in lib.glob("*.dart"))
    ui_folders = {p.name: len(list(p.glob("*.dart"))) for p in ui.iterdir() if p.is_dir()}
    lib_count = len(list(lib.rglob("*.dart")))
    test_count = len(list((ROOT / "test").rglob("*_test.dart")))

    theme_src = (lib / "services" / "theme_service.dart").read_text()
    block = re.search(r"enum ThemeType \{(.*?)\n\}", theme_src, re.S).group(1)
    theme_ids = re.findall(r"^\s*(\w+)\('([^']+)',\s*'([^']+)',\s*'([^']+)'\)", block, re.M)
    themes = [(tid, label) for tid, _id, label, _short in theme_ids]

    font_src = (lib / "services" / "editor_settings_service.dart").read_text()
    fblock = re.search(r"enum EditorFontFamily \{(.*?)\n\}", font_src, re.S).group(1)
    fonts = re.findall(r"^\s*\w+\(\s*'[^']+',\s*'([^']+)'", fblock, re.M)

    lang_src = (lib / "models" / "language_config.dart").read_text()
    lblock = re.search(r"supportedLanguages = \[(.*?)\n  \];", lang_src, re.S).group(1)
    languages = re.findall(r"displayName: '([^']+)'", lblock)

    return dict(
        lib_count=lib_count,
        models=models,
        services=services,
        utils=utils,
        root_files=root_files,
        ui_folders=ui_folders,
        ui_count=sum(ui_folders.values()),
        test_count=test_count,
        themes=themes,
        fonts=fonts,
        languages=languages,
    )


# --------------------------------------------------------------------------
# Geometry, text estimation, SVG model
# --------------------------------------------------------------------------

@dataclass
class Rect:
    x: float
    y: float
    w: float
    h: float

    @property
    def right(self) -> float:
        return self.x + self.w

    @property
    def bottom(self) -> float:
        return self.y + self.h

    def overlaps(self, other: "Rect", eps: float = 0.5) -> bool:
        return (min(self.right, other.right) - max(self.x, other.x) > eps and
                min(self.bottom, other.bottom) - max(self.y, other.y) > eps)

    def inset(self, d: float) -> "Rect":
        return Rect(self.x + d, self.y + d, self.w - 2 * d, self.h - 2 * d)

    def expand(self, d: float) -> "Rect":
        return Rect(self.x - d, self.y - d, self.w + 2 * d, self.h + 2 * d)


def est_width(text: str, size: float, bold: bool = False) -> float:
    return len(text) * size * (0.68 if bold else 0.62)


def span_width(spans: list[tuple[str, str, bool]], size: float) -> float:
    return sum(est_width(t, size, b) for t, _c, b in spans)


@dataclass
class Shape:
    rect: Rect
    kind: str                 # "card" | "chip"
    fill: str
    stroke: str
    rx: float
    stroke_w: float
    shadow: bool
    parent: "Shape | None" = None
    name: str = ""


@dataclass
class TextItem:
    rect: Rect
    x: float
    y: float
    size: float
    text: str
    color: str
    bold: bool
    font: str
    anchor: str
    owner: Shape | None
    allowed: list[Shape]
    spans: list[tuple[str, str, bool]] | None
    letter_spacing: float
    desc: str = ""


@dataclass
class ArrowItem:
    points: list[tuple[float, float]]
    color: str
    width: float
    dash: str | None
    desc: str = ""


@dataclass
class LineItem:
    x1: float
    y: float
    x2: float
    color: str
    width: float
    desc: str = ""

    def rect(self) -> Rect:
        return Rect(self.x1, self.y - 1, self.x2 - self.x1, 2)


def bevel(x: float, y: float, w: float, h: float) -> list[str]:
    """A raised 3D frame: drop shadow, thick band, lit top/left, dark bottom/right."""
    box = f'fill="none" rx="12"'
    return [
        f'<rect x="{x + 5:g}" y="{y + 5:g}" width="{w:g}" height="{h:g}" {box} '
        f'stroke="#000000" stroke-opacity="0.18" stroke-width="8"/>',
        f'<rect x="{x:g}" y="{y:g}" width="{w:g}" height="{h:g}" {box} stroke="{FRAME}" stroke-width="12"/>',
        f'<path d="M {x - 3:g},{y + h - 4:g} V {y + 6:g} Q {x - 3:g},{y - 3:g} {x + 6:g},{y - 3:g} H {x + w - 4:g}" '
        f'fill="none" stroke="#e3e7f7" stroke-width="4"/>',
        f'<path d="M {x + w + 3:g},{y + 4:g} V {y + h - 6:g} Q {x + w + 3:g},{y + h + 3:g} {x + w - 6:g},{y + h + 3:g} H {x + 4:g}" '
        f'fill="none" stroke="#5b6490" stroke-width="4"/>',
        f'<rect x="{x + 12:g}" y="{y + 12:g}" width="{w - 24:g}" height="{h - 24:g}" {box} '
        f'stroke="{FRAME_INNER}" stroke-width="1.5"/>',
    ]


class Diagram:
    def __init__(self, name: str, subtitle: str):
        self.name = name
        self.subtitle = subtitle
        self.shapes: list[Shape] = []
        self.texts: list[TextItem] = []
        self.arrows: list[ArrowItem] = []
        self.lines: list[LineItem] = []
        self.branches: list[tuple] = []  # (path, segments, color)
        self.dots: list[tuple] = []  # (x, y, color)
        self.forms: dict[int, str] = {}  # id(shape) -> hex / circle / cylinder
        self.height = 0.0

    # -- primitives ---------------------------------------------------------
    def add_card(self, x, y, w, h, fill, stroke, *, rx=16, stroke_w=2,
                 shadow=True, name="card") -> Shape:
        s = Shape(Rect(x, y, w, h), "card", fill, stroke, rx, stroke_w, shadow, None, name)
        self.shapes.append(s)
        return s

    def add_chip(self, parent: Shape, x, y, w, h, fill, stroke, *, rx=20,
                 stroke_w=1.5, name="chip") -> Shape:
        s = Shape(Rect(x, y, w, h), "chip", fill, stroke, rx, stroke_w, False, parent, name)
        self.shapes.append(s)
        return s

    def add_divider(self, card: Shape, y, color=CARD_LINE, width=2) -> None:
        self.lines.append(LineItem(card.rect.x + PAD, y, card.rect.right - PAD, color, width,
                                   f"divider:{card.name}"))

    def add_header_line(self, x1, y, x2) -> None:
        self.lines.append(LineItem(x1, y, x2, "#c7ccdd", 2, "header-line"))

    def add_text(self, x, y, text, size, color, *, bold=False, owner=None,
                 anchor="start", font=MONO, spans=None, letter_spacing=0.0,
                 desc="") -> TextItem:
        if size < MIN_FONT:
            raise LayoutError(f"font size {size} < {MIN_FONT}: {text!r}")
        if spans is None:
            width = est_width(text, size, bold)
            if letter_spacing:
                width += max(0, len(text) - 1) * letter_spacing
            label = text
        else:
            width = span_width(spans, size)
            label = "".join(t for t, _c, _b in spans)
        if anchor == "middle":
            left = x - width / 2
        elif anchor == "end":
            left = x - width
        else:
            left = x
        rect = Rect(left, y - ASC * size, width, (ASC + DESC) * size)
        allowed: list[Shape] = []
        if owner is not None:
            allowed.append(owner)
            if owner.kind == "chip" and owner.parent is not None:
                allowed.append(owner.parent)
        item = TextItem(rect, x, y, size, label, color, bold, font, anchor, owner,
                        allowed, spans, letter_spacing, desc or label[:40])
        self.texts.append(item)
        return item

    def add_arrow(self, points, color, width=3, dash=None, desc="") -> ArrowItem:
        a = ArrowItem([(float(x), float(y)) for x, y in points], color, width, dash, desc)
        self.arrows.append(a)
        return a

    def compute_height(self) -> float:
        bottoms = []
        for s in self.shapes:
            if s.kind == "card":
                bottoms.append(s.rect.bottom)
        for t in self.texts:
            bottoms.append(t.rect.bottom)
        for a in self.arrows:
            bottoms.extend(p[1] for p in a.points)
        for ln in self.lines:
            bottoms.append(ln.y + ln.width)
        self.height = float(math.ceil((max(bottoms) if bottoms else 400) + 48))
        return self.height

    # -- validation ---------------------------------------------------------
    def validate(self) -> list[str]:
        errs: list[str] = []
        W, H = float(WIDTH), self.height
        if self.height > MAX_HEIGHT:
            errs.append(f"rule 6: height {self.height:.0f} exceeds {MAX_HEIGHT}px limit")
        cards = [s for s in self.shapes if s.kind == "card"]
        chips = [s for s in self.shapes if s.kind == "chip"]

        def check_bounds(r: Rect, what: str):
            if r.x < MARGIN - 0.01 or r.y < MARGIN - 0.01 or r.right > W - MARGIN + 0.01 or r.bottom > H - MARGIN + 0.01:
                errs.append(f"rule 5/edge: {what} outside {MARGIN}px margin: "
                            f"({r.x:.1f},{r.y:.1f})-({r.right:.1f},{r.bottom:.1f}) canvas {W}x{H}")

        for s in self.shapes:
            check_bounds(s.rect, f"{s.kind} {s.name!r}")
        for t in self.texts:
            check_bounds(t.rect, f"text {t.text[:30]!r}")
            if t.size < MIN_FONT:
                errs.append(f"rule 6: text {t.text[:30]!r} size {t.size} < {MIN_FONT}")
        for a in self.arrows:
            for i, (px, py) in enumerate(a.points):
                r = Rect(px, py, 0, 0)
                if px < MARGIN or px > W - MARGIN or py < MARGIN or py > H - MARGIN:
                    errs.append(f"rule 5: arrow {a.desc!r} point {i} outside margin: {px},{py}")
        for ln in self.lines:
            if ln.x1 < MARGIN or ln.x2 > W - MARGIN or ln.y < MARGIN or ln.y > H - MARGIN:
                errs.append(f"rule 5: line {ln.desc!r} outside margin")

        # Rule 1a: no text over another text.
        for i, a in enumerate(self.texts):
            for b in self.texts[i + 1:]:
                if a.rect.overlaps(b.rect, 0.5):
                    errs.append(f"rule 1: text overlap {a.text[:30]!r} <> {b.text[:30]!r}")

        # Rule 1b + rule 2: no text over another shape; text inside owner with 12 px pad.
        for t in self.texts:
            for s in self.shapes:
                if s in t.allowed:
                    continue
                if t.rect.overlaps(s.rect, 0.5):
                    errs.append(f"rule 1: text {t.text[:30]!r} overlaps shape {s.kind} {s.name!r}")
            for ln in self.lines:
                if t.rect.overlaps(ln.rect(), 0.1):
                    errs.append(f"rule 1: text {t.text[:30]!r} touches line {ln.desc!r}")
            if t.owner is not None:
                o = t.owner.rect
                pads = (t.rect.x - o.x, t.rect.y - o.y, o.right - t.rect.right, o.bottom - t.rect.bottom)
                if min(pads) < TEXT_PAD - 0.05:
                    errs.append(f"rule 2: text {t.text[:30]!r} padding {tuple(round(p,1) for p in pads)} "
                                f"< {TEXT_PAD} inside {t.owner.kind} {t.owner.name!r}")

        # Rule 1d: no text over a tree branch or its node dot.
        for t in self.texts:
            for _path, segments, _color in self.branches:
                if any(seg_intersects_rect(p1, p2, t.rect) for p1, p2 in segments):
                    errs.append(f"rule 1: text {t.text[:30]!r} touches a tree branch")
                    break
            for x, y, _color in self.dots:
                if t.rect.overlaps(Rect(x - 4, y - 4, 8, 8), 0.1):
                    errs.append(f"rule 1: text {t.text[:30]!r} touches a node dot")

        # Rule 1c: no text over an arrow.
        for t in self.texts:
            tr = t.rect.expand(2)
            for a in self.arrows:
                for p1, p2 in zip(a.points, a.points[1:]):
                    if seg_intersects_rect(p1, p2, tr):
                        errs.append(f"rule 1: text {t.text[:30]!r} overlaps arrow {a.desc!r}")
                        break

        # Rule 3: cards separated by >= 16 px, never overlapping.
        for i, a in enumerate(cards):
            for b in cards[i + 1:]:
                if a.rect.overlaps(b.rect, 0.5):
                    errs.append(f"rule 3: cards overlap: {a.name!r} <> {b.name!r}")
                    continue
                hgap = max(a.rect.x - b.rect.right, b.rect.x - a.rect.right)
                vgap = max(a.rect.y - b.rect.bottom, b.rect.y - a.rect.bottom)
                if max(hgap, vgap) < EDGE_GAP - 0.01:
                    errs.append(f"rule 3: cards too close ({hgap:.1f},{vgap:.1f}): "
                                f"{a.name!r} <> {b.name!r}")

        # Chips: no overlaps, stay inside their parent.
        for i, a in enumerate(chips):
            if a.parent is None or not (a.rect.x >= a.parent.rect.x and a.rect.y >= a.parent.rect.y and
                                        a.rect.right <= a.parent.rect.right and
                                        a.rect.bottom <= a.parent.rect.bottom):
                errs.append(f"rule 1: chip {a.name!r} escapes its card")
            for b in chips[i + 1:]:
                if a.rect.overlaps(b.rect, 0.5):
                    errs.append(f"rule 1: chips overlap {a.name!r} <> {b.name!r}")
            for b in cards:
                if b is a.parent:
                    continue
                if a.rect.overlaps(b.rect, 0.5):
                    errs.append(f"rule 1: chip {a.name!r} overlaps card {b.name!r}")

        # Rule 4: arrows through empty space; attach to card borders.
        for a in self.arrows:
            for end in (a.points[0], a.points[-1]):
                if not any(point_on_border(end, c.rect) for c in cards):
                    errs.append(f"rule 4: arrow {a.desc!r} endpoint {end} not on a card border")
            for p1, p2 in zip(a.points, a.points[1:]):
                for c in cards:
                    inner = c.rect.inset(2.0)
                    if inner.w > 0 and inner.h > 0 and seg_intersects_rect(p1, p2, inner):
                        errs.append(f"rule 4: arrow {a.desc!r} crosses card {c.name!r}")
                for ch in chips:
                    if seg_intersects_rect(p1, p2, ch.rect.inset(2.0)):
                        errs.append(f"rule 4: arrow {a.desc!r} crosses chip {ch.name!r}")
                for t in self.texts:
                    if seg_intersects_rect(p1, p2, t.rect.expand(2.0)):
                        errs.append(f"rule 4: arrow {a.desc!r} crosses text {t.text[:30]!r}")
        return errs

    # -- rendering ----------------------------------------------------------
    def render(self) -> str:
        H = self.compute_height()
        arrow_colors = sorted({a.color.lstrip('#') for a in self.arrows})
        defs = [
            '<defs>',
            '<filter id="soft" x="-30%" y="-30%" width="160%" height="160%">'
            '<feDropShadow dx="0" dy="5" stdDeviation="6" flood-color="#000000" flood-opacity="0.20"/></filter>',
        ]
        for c in arrow_colors:
            defs.append(
                f'<marker id="arrow-{c}" markerWidth="12" markerHeight="12" refX="9" refY="5" '
                f'orient="auto" markerUnits="userSpaceOnUse"><path d="M0,0 L10,5 L0,10 Z" fill="#{c}"/></marker>')
        # Windows 9x title-bar gradient, used by the footer only.
        defs.append('<linearGradient id="titlebar" x1="0" y1="0" x2="1" y2="0">'
                    '<stop offset="0" stop-color="#000080"/>'
                    '<stop offset="1" stop-color="#1066b0"/></linearGradient>')
        defs.append('</defs>')

        out = ['<?xml version="1.0" encoding="UTF-8"?>',
               f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 {WIDTH} {H:g}" '
               f'width="{WIDTH}" height="{H:g}">',
               *defs,
               f'<rect x="0" y="0" width="{WIDTH}" height="{H:g}" fill="{BG}"/>',
               *bevel(MARGIN, MARGIN, WIDTH - 2 * MARGIN, H - 2 * MARGIN)]

        for s in self.shapes:
            r = s.rect
            attrs = [f'x="{r.x:g}" y="{r.y:g}" width="{r.w:g}" height="{r.h:g}" rx="{s.rx:g}"',
                     f'fill="{s.fill}" stroke="{s.stroke}" stroke-width="{s.stroke_w:g}"']
            if s.shadow:
                attrs.append('filter="url(#soft)"')
            form = self.forms.get(id(s))
            paint = " ".join(attrs[1:])
            if form is None:
                out.append(f'<rect {" ".join(attrs)}/>')
            elif form == "circle":
                out.append(f'<circle cx="{r.x + r.w / 2:g}" cy="{r.y + r.h / 2:g}" r="{r.w / 2:g}" {paint}/>')
            elif form == "hex":
                mid, k = r.y + r.h / 2, 32
                out.append(f'<path d="M {r.x:g},{mid:g} L {r.x + k:g},{r.y:g} H {r.right - k:g} '
                           f'L {r.right:g},{mid:g} L {r.right - k:g},{r.bottom:g} H {r.x + k:g} Z" {paint}/>')
            else:  # cylinder: body, then the lid
                e, rx = 16, r.w / 2
                out.append(f'<path d="M {r.x:g},{r.y + e:g} A {rx:g},{e} 0 0 1 {r.right:g},{r.y + e:g} '
                           f'V {r.bottom - e:g} A {rx:g},{e} 0 0 1 {r.x:g},{r.bottom - e:g} Z" {paint}/>')
                out.append(f'<path d="M {r.x:g},{r.y + e:g} A {rx:g},{e} 0 0 0 {r.right:g},{r.y + e:g}" '
                           f'fill="none" stroke="{s.stroke}" stroke-width="{s.stroke_w:g}"/>')

        for ln in self.lines:
            out.append(f'<line x1="{ln.x1:g}" y1="{ln.y:g}" x2="{ln.x2:g}" y2="{ln.y:g}" '
                       f'stroke="{ln.color}" stroke-width="{ln.width:g}"/>')

        for path, _segments, color in self.branches:
            out.append(f'<path d="{path}" fill="none" stroke="{color}" stroke-width="2.6" '
                       f'stroke-linecap="round"/>')
        for x, y, color in self.dots:
            out.append(f'<circle cx="{x:g}" cy="{y:g}" r="4" fill="{color}"/>')

        for a in self.arrows:
            d = "M " + " L ".join(f"{x:g},{y:g}" for x, y in a.points)
            dash = f' stroke-dasharray="{a.dash}"' if a.dash else ''
            out.append(f'<path d="{d}" fill="none" stroke="{a.color}" stroke-width="{a.width:g}" '
                       f'stroke-linecap="round"{dash} marker-end="url(#arrow-{a.color.lstrip("#")})"/>')

        if self.name == "data-flow":
            for a in self.arrows:
                for (x1, y1), (x2, y2) in zip(a.points, a.points[1:]):
                    length = math.hypot(x2 - x1, y2 - y1)
                    if length < 60:
                        continue
                    angle = math.degrees(math.atan2(y2 - y1, x2 - x1))
                    px, py = x1 + (x2 - x1) * 0.64, y1 + (y2 - y1) * 0.64
                    out.append(f'<path d="M -8,-9 L 9,0 L -8,9 Z" fill="{a.color}" '
                               f'transform="translate({px:g} {py:g}) rotate({angle:g})"/>')

        for t in self.texts:
            esc = html.escape(t.text, quote=False)
            parts = [f'<text x="{t.x:g}" y="{t.y:g}" xml:space="preserve" font-family="{t.font}" '
                     f'font-size="{t.size:g}" fill="{t.color}"']
            if t.bold:
                parts.append(' font-weight="bold"')
            if t.anchor != "start":
                parts.append(f' text-anchor="{t.anchor}"')
            if t.letter_spacing:
                parts.append(f' letter-spacing="{t.letter_spacing:g}"')
            if t.spans is None:
                parts.append(f'>{esc}</text>')
            else:
                parts.append('>')
                for txt, color, bold in t.spans:
                    weight = ' font-weight="bold"' if bold else ''
                    parts.append(f'<tspan fill="{color}"{weight}>{html.escape(txt, quote=False)}</tspan>')
                parts.append('</text>')
            out.append("".join(parts))
        out.append('</svg>')
        return "\n".join(out) + "\n"


def seg_intersects_rect(p1, p2, r: Rect) -> bool:
    """Liang-Barsky: does segment p1-p2 touch the closed rect r?"""
    x1, y1 = p1
    x2, y2 = p2
    dx, dy = x2 - x1, y2 - y1
    t0, t1 = 0.0, 1.0
    for p, q in ((-dx, x1 - r.x), (dx, r.right - x1), (-dy, y1 - r.y), (dy, r.bottom - y1)):
        if abs(p) < 1e-12:
            if q < 0:
                return False
        else:
            t = q / p
            if p < 0:
                if t > t1:
                    return False
                t0 = max(t0, t)
            else:
                if t < t0:
                    return False
                t1 = min(t1, t)
    return t0 <= t1


def point_on_border(pt, r: Rect, eps: float = 1.5) -> bool:
    x, y = pt
    on_x = (abs(x - r.x) <= eps or abs(x - r.right) <= eps) and (r.y - eps <= y <= r.bottom + eps)
    on_y = (abs(y - r.y) <= eps or abs(y - r.bottom) <= eps) and (r.x - eps <= x <= r.right + eps)
    return on_x or on_y


# --------------------------------------------------------------------------
# Layout helpers
# --------------------------------------------------------------------------

def wrap_text(text: str, max_width: float, size: float, bold: bool = False) -> list[str]:
    words = text.split(" ")
    lines: list[str] = []
    cur = ""
    for word in words:
        cand = word if not cur else cur + " " + word
        if cur and est_width(cand, size, bold) > max_width:
            lines.append(cur)
            cur = word
        else:
            cur = cand
    if cur:
        lines.append(cur)
    if not lines:
        lines = [""]
    for line in lines:
        if est_width(line, size, bold) > max_width + 0.01:
            raise LayoutError(f"word too wide for {max_width:.0f}px at {size}px: {line!r}")
    return lines


WESTERN = "Rockwell, 'American Typewriter', 'Courier New', serif"


def add_header(d: Diagram) -> float:
    d.add_text(80, 74, "Classic Code Editor", 44, INK, bold=True, desc="title")
    d.add_text(84, 116, d.subtitle, 26, BLUE, bold=True, letter_spacing=2.0, font=WESTERN,
               desc="subtitle")
    d.add_text(1440, 78, "v" + VERSION, 20, SLATE, anchor="end", desc="version")
    d.add_header_line(84, 138, 660)
    return 172.0


def start_card(d: Diagram, x, y, w, title, color, fill, *, right_note=None,
               title_size=24, title_font=SANS, stroke_w=3, rx=18,
               shadow=True, title_color=None) -> Shape:
    card = d.add_card(x, y, w, 120, fill, color, rx=rx, stroke_w=stroke_w,
                      shadow=shadow, name=title)
    d.add_text(x + PAD, y + 44, title, title_size, title_color or color, bold=True,
               owner=card, font=title_font, desc="card title: " + title)
    if right_note:
        d.add_text(x + w - PAD, y + 44, right_note, 20, title_color or color,
                   owner=card, anchor="end", desc="card note: " + right_note)
    d.add_divider(card, y + 60)
    return card


def finish_card(card: Shape, last_baseline: float, size: float = 20.0) -> float:
    card.rect.h = round(last_baseline + DESC * size + PAD - card.rect.y, 1)
    return card.rect.bottom


def add_lines(d: Diagram, card: Shape, x, baseline, lines, size, color, *, step=None,
              bold=False) -> float:
    step = step or round(size * 1.5, 1)
    for i, line in enumerate(lines):
        d.add_text(x, baseline + i * step, line, size, color, bold=bold, owner=card)
    return baseline + (len(lines) - 1) * step


def add_notes(d: Diagram, card: Shape, x, baseline, max_width, notes, size,
              color, *, step=28.0, gap=2.0) -> float:
    cur = baseline
    for idx, note in enumerate(notes):
        lines = wrap_text(note, max_width, size)
        for line in lines:
            d.add_text(x, cur, line, size, color, owner=card)
            cur += step
        if idx != len(notes) - 1:
            cur += gap
    return cur - step


def add_bullets(d: Diagram, card: Shape, x, baseline, max_width, items,
                size, color, *, step=28.0, gap=4.0, bullet="· ") -> float:
    indent = est_width(bullet, size)
    cur = baseline
    for idx, item in enumerate(items):
        lines = wrap_text(item, max_width - indent - 2, size)
        for j, line in enumerate(lines):
            if j == 0:
                d.add_text(x, cur, bullet + line, size, color, owner=card)
            else:
                d.add_text(x + indent, cur, line, size, color, owner=card)
            cur += step
        if idx != len(items) - 1:
            cur += gap
    return cur - step


def bullets_last_offset(items, max_width, size=20.0, step=28.0, gap=4.0, bullet="· "):
    indent = est_width(bullet, size)
    cur = 0.0
    for idx, item in enumerate(items):
        lines = wrap_text(item, max_width - indent - 2, size)
        cur += len(lines) * step
        if idx != len(items) - 1:
            cur += gap
    return cur - step


def add_footer(d: Diagram, y, name: str) -> Shape:
    # Square navy title bar, so it does not read as one more content card.
    card = d.add_card(60, y, 1400, 54, "url(#titlebar)", "#0b0f3b", rx=0, stroke_w=3,
                      name="footer")
    baseline = y + 32
    d.add_text(84, baseline, f"Classic Code Editor · v{VERSION} · ARCHITECTURE.md",
               20, "#ffffff", bold=True, owner=card)
    d.add_text(1436, baseline, f"assets/diagrams/{name}.svg", 20, "#ffe27a",
               owner=card, anchor="end")
    return card


# --------------------------------------------------------------------------
# Diagram 1 — project structure
# --------------------------------------------------------------------------

THEME_DISPLAY = {
    "vc6": "VC++ 6.0",
    "delphi": "Borland Delphi",
    "vb6": "Visual Basic 6.0",
    "turboPascal": "Turbo Pascal 7.0",
    "sketchbook": "Sketchbook",
    "handDrawn": "Hand Drawn",
    "neonConcrete": "Neon Concrete",
    "chalkboard": "Chalkboard",
    "quest": "Quest",
}


TEAL = "#0891b2"
TREE_STEP = 28.0
TREE_INDENT = 34.0


def draw_tree(d: Diagram, card: Shape, x0: float, top: float, rows) -> float:
    """Draws rows of (depth, label, color, note) with curved branches.

    Returns the last baseline.
    """
    placed = []
    for i, (depth, label, color, note) in enumerate(rows):
        x, baseline = x0 + depth * TREE_INDENT, top + i * TREE_STEP
        spans = [(label, color, True)]
        if note:
            spans.append(("  " + note, SLATE, False))
        d.add_text(x, baseline, "", 20, color, owner=card, spans=spans)
        placed.append((depth, x, baseline, color))

    for i, (depth, x, baseline, color) in enumerate(placed):
        children = []
        for child in placed[i + 1:]:
            if child[0] <= depth:
                break
            if child[0] == depth + 1:
                children.append(child)
        if not children:
            continue
        trunk, start = x + 8, baseline + 10
        branch = {BLUE: "#93b4f5", PINK: "#f0a6cb"}.get(color, "#c3c9da")
        last_y = children[-1][2] - 7
        d.branches.append((f"M {trunk:g},{start:g} V {last_y - 10:g}",
                           [((trunk, start), (trunk, last_y - 10))], branch))
        for _depth, cx, cb, ccolor in children:
            y, stop = cb - 7, cx - 10
            d.branches.append((
                f"M {trunk:g},{y - 10:g} Q {trunk:g},{y:g} {trunk + 10:g},{y:g} H {stop:g}",
                [((trunk, y - 10), (trunk + 4, y)), ((trunk + 4, y), (stop, y))],
                branch))
            d.dots.append((stop, y, ccolor))
    return top + (len(rows) - 1) * TREE_STEP


def build_project_structure(f: dict) -> Diagram:
    d = Diagram("project-structure", "PROJECT STRUCTURE  ·  DIRECTORY TREE")
    top = add_header(d)

    def dart(folder: str, name: str, depth: int = 3):
        # A renamed or removed file must fail the build, not stay in the picture.
        if not (ROOT / "lib" / folder / name).is_file():
            raise LayoutError(f"lib/{folder}/{name} does not exist")
        return (depth, name, GREEN, "")

    folders = f["ui_folders"]
    left = [
        (0, "classic_code_editor/", BLUE, ""),
        (1, "lib/", BLUE, f"{f['lib_count']} Dart files"),
        (2, "main.dart", PURPLE, "runApp()"),
        (2, "app.dart", PURPLE, ""),
        (2, "models/", BLUE, f"{len(f['models'])}"),
        dart("models", "chip_profile.dart"),
        dart("models", "language_config.dart"),
        dart("models", "debugger_models.dart"),
        (2, "services/", BLUE, f"{len(f['services'])}"),
        dart("services", "music_service.dart"),
        dart("services", "chip_memory_service.dart"),
        dart("services", "tux_status_service.dart"),
        dart("services", "shortcut_service.dart"),
        dart("services", "window_pin_service.dart"),
        (2, "utils/", BLUE, f"{len(f['utils'])}"),
        dart("utils", "multi_language_highlighter.dart"),
        dart("utils", "number_format.dart"),
        dart("utils", "line_edit.dart"),
        (2, "ui/", BLUE, f"{f['ui_count']}  (next column)"),
        (1, "test/", BLUE, f"{f['test_count']} files"),
        (1, "assets/", BLUE, "fonts · icons · diagrams"),
        (1, "scripts/ · tool/ · macos/", BLUE, ""),
        (1, "docs/ · samples/", BLUE, ""),
        (1, "pubspec.yaml", AMBER, ""),
        (1, "analysis_options.yaml", AMBER, ""),
        (1, "README.md · ARCHITECTURE.md", TEAL, ""),
        (1, "ROADMAP.md · TASKS.md", TEAL, ""),
    ]

    def folder(name: str):
        return (1, f"{name}/", PINK, f"{folders[name]}")

    right = [
        (0, "lib/ui/", BLUE, f"{len(folders)} folders"),
        folder("shell"),
        dart("ui/shell", "ide_shell.dart", 2),
        dart("ui/shell", "retro_menu_bar.dart", 2),
        folder("editor"),
        dart("ui/editor", "code_editor_panel.dart", 2),
        dart("ui/editor", "autocomplete_popup.dart", 2),
        folder("debugger"),
        dart("ui/debugger", "watch_panel.dart", 2),
        dart("ui/debugger", "bytes_panel.dart", 2),
        folder("player"),
        dart("ui/player", "mini_player_bar.dart", 2),
        dart("ui/player", "visualizer_box.dart", 2),
        folder("fx"),
        dart("ui/fx", "panel_fx.dart", 2),
        dart("ui/fx", "genie_effect.dart", 2),
        folder("retro"),
        folder("memory"),
        folder("explorer"),
        folder("git"),
        folder("tux"),
        folder("console"),
        folder("analyzer"),
        folder("terminal"),
    ]
    listed = {row[1][:-1] for row in right[1:] if row[1].endswith("/")}
    if listed != set(folders):
        raise LayoutError(f"ui folders differ from the tree: {listed ^ set(folders)}")

    card = d.add_card(60, top, 1060, 100, "#fffbf0", AMBER, rx=18, stroke_w=3,
                      name="DIRECTORY TREE")
    first = top + 48
    last = max(draw_tree(d, card, 60 + PAD, first, left),
               draw_tree(d, card, 610, first, right))

    d.add_divider(card, last + 24)
    legend_y, x = last + 62, 60 + PAD
    for color, label in ((BLUE, "folder"), (PINK, "UI folder"), (GREEN, "Dart source"), (PURPLE, "entry point"),
                         (AMBER, "config"), (TEAL, "docs")):
        d.dots.append((x + 6, legend_y - 7, color))
        d.add_text(x + 20, legend_y, label, 20, ORDERED, owner=card)
        x += 20 + est_width(label, 20) + 40
    finish_card(card, legend_y, 20)

    side = d.add_card(1144, top, 316, card.rect.h, "#eef4ff", BLUE, rx=18,
                      stroke_w=3, name="AT A GLANCE")
    sx = 1144 + PAD
    d.add_text(sx, top + 48, "AT A GLANCE", 24, AMBER, bold=True, owner=side)
    d.add_divider(side, top + 64)
    facts = [
        (f"{len(f['themes'])} themes",
         ["VC++ · Delphi · VB6", "Turbo Pascal · Quest", "Sketchbook · Neon",
          "Hand Drawn · Chalk"]),
        ("5 languages", ["Dart · Python · C", "C++ · ARM64"]),
        ("4 debuggers", ["VM · settrace · lldb"]),
        (f"{len(f['fonts'])} editor fonts", ["Fira Code default"]),
        (f"{TESTS_PASSED} tests", [f"{TESTS_SKIPPED} opt-in skipped"]),
        (f"{f['lib_count']} Dart files",
         [f"ui {f['ui_count']} · utils {len(f['utils'])}",
          f"services {len(f['services'])}", f"models {len(f['models'])}"]),
    ]
    y = top + 108
    accents = (PURPLE, BLUE, PINK, AMBER, GREEN, TEAL)
    for accent, (title, details) in zip(accents, facts):
        d.add_text(sx, y, title, 24, accent, bold=True, owner=side)
        y += 30
        for line in details:
            d.add_text(sx, y, line, 20, SLATE, owner=side)
            y += 27
        y += 22

    add_footer(d, card.rect.bottom + 24, d.name)
    return d


# --------------------------------------------------------------------------
# Diagram 2 — architecture layers
# --------------------------------------------------------------------------

def build_architecture(f: dict) -> Diagram:
    d = Diagram("architecture-layers", "ARCHITECTURE  ·  LAYERS")
    top = add_header(d)
    x, w = 60, 1400
    y = top

    def layer(title, note, color, fill, lines, text_color, *, gap_after=True):
        nonlocal y
        card = start_card(d, x, y, w, title, color, fill, right_note=note)
        last = y + 96
        for i, line in enumerate(lines):
            d.add_text(x + PAD, y + 96 + i * 30, line, 20, text_color, owner=card)
            last = y + 96 + i * 30
        finish_card(card, last, 20)
        if gap_after:
            gap = 26
            d.add_arrow([(x + w / 2, card.rect.bottom),
                         (x + w / 2, card.rect.bottom + gap)],
                        color, width=4, desc=f"layer arrow {title}")
            y = card.rect.bottom + gap
        return card

    layer("Entry — main.dart · app.dart", "2 files", PURPLE, PURPLE_FILL,
          ["runApp() → MaterialApp + ThemeService → IDEShell"], "#5b21b6")

    layer(f"UI Layer — lib/ui/ · {f['ui_count']} files · {len(f['ui_folders'])} folders",
          "widgets only — no Process / SDK calls", BLUE, BLUE_FILL,
          ["Key: shell · editor · debugger · player · fx"], "#1d4ed8")

    layer(f"Services Layer — lib/services/ · {len(f['services'])} files",
          "4 debugger engines · LSP · Git · music", AMBER, AMBER_FILL,
          ["Key: music · chip memory · Tux status & sound · shortcuts · window pin"],
          "#78350f")

    layer(f"Models Layer — lib/models/ · {len(f['models'])} files", "pure Dart",
          GREEN, GREEN_FILL,
          ["Key: chip_profile · language_config · debugger_models · playlist · tux_state"],
          "#065f46")

    layer(f"Utils Layer — lib/utils/ · {len(f['utils'])} files", "pure helpers",
          SLATE, SLATE_FILL,
          ["Key: multi_language_highlighter · completion_filter · number_format · "
           "line_edit · byte_view"], SLATE_DARK)

    last_card = layer("Native Layer — macOS Runner (Xcode)", "app-sandbox = false",
          PINK, PINK_FILL,
          ["Tools: dart · python3 · clang / clang++ · lldb · clangd · pyright / pylsp · "
           "git · afplay",
           "Channels: classic_code_editor/music (AVAudioEngine) · "
           "classic_code_editor/window (window pin)"],
          "#9d174d", gap_after=False)

    add_footer(d, last_card.rect.bottom + 24, d.name)
    return d


# --------------------------------------------------------------------------
# Diagram 3 — data flow
# --------------------------------------------------------------------------

def build_data_flow(f: dict) -> Diagram:
    d = Diagram("data-flow", "DATA FLOW DIAGRAM  ·  LEVEL 1")
    add_header(d)

    def node(form, x, y, w, h, fill, stroke, ink, title, sub, *, title_y=None):
        shape = d.add_card(x, y, w, h, fill, stroke, stroke_w=3, name=title)
        d.forms[id(shape)] = form
        ty = title_y if title_y is not None else y + h / 2 - 4
        d.add_text(x + w / 2, ty, title, 24, ink, bold=True, owner=shape, anchor="middle")
        d.add_text(x + w / 2, ty + 32, sub, 20, stroke, owner=shape, anchor="middle")

    def label(x, y, text, color):
        """A pill beside an arrow; (x, y) is its top left corner."""
        w = est_width(text, 20) + 28
        pill = Shape(Rect(x, y, w, 48), "pill", "#ffffff", color, 24, 2, False, None, text)
        d.shapes.append(pill)
        d.add_text(x + w / 2, y + 30, text, 20, color, owner=pill, anchor="middle")

    def flow(points, color, *, both=False):
        d.add_arrow(points, color, 4, desc=str(points[0]))
        if both:
            d.add_arrow(points[::-1], color, 4, desc=str(points[-1]))

    node("circle", 682, 172, 156, 156, PURPLE_FILL, PURPLE, PURPLE, "User", "actor")
    node("hex", 570, 420, 380, 120, BLUE_FILL, BLUE, INK, "1.0 IDE Shell", "ui/")
    node("hex", 60, 420, 320, 120, BLUE_FILL, BLUE, INK, "2.0 Code Hints", "services/ · LSP")
    node("hex", 1140, 420, 320, 120, BLUE_FILL, BLUE, INK, "3.0 Run & Debug", "services/")
    node("hex", 570, 700, 380, 120, BLUE_FILL, BLUE, INK, "4.0 Files & Music", "services/")
    node("box", 60, 700, 340, 120, AMBER_FILL, AMBER_BRIGHT, AMBER, "Language servers",
         "clangd · pyright · dart")
    node("box", 1120, 700, 340, 120, AMBER_FILL, AMBER_BRIGHT, AMBER, "Native tools",
         "dart · clang · lldb · git")
    d.forms = {k: v for k, v in d.forms.items() if v != "box"}
    for x, title, sub in ((230, "Source files", "your project"),
                          (610, "Settings", "JSON · session"),
                          (990, "Playlists", "MP3 files")):
        node("cylinder", x, 960, 300, 130, GREEN_FILL, GREEN, GREEN, title, sub, title_y=1028)

    # User and the shell.
    flow([(760, 328), (760, 420)], PURPLE)
    label(478, 350, "type · click · open", PURPLE)
    flow([(900, 420), (900, 250), (838, 250)], BLUE)
    label(918, 290, "screen", BLUE)
    # Shell and the two service hubs.
    flow([(570, 480), (380, 480)], BLUE, both=True)
    label(388, 418, "code ⇄ hints", BLUE)
    flow([(950, 480), (1140, 480)], BLUE, both=True)
    label(956, 418, "run ⇄ output", BLUE)
    flow([(760, 540), (760, 700)], PINK)
    label(778, 596, "save · play", PINK)
    # Services and outside programs.
    flow([(220, 540), (220, 700)], AMBER_BRIGHT, both=True)
    label(238, 596, "stdio JSON-RPC", AMBER_BRIGHT)
    flow([(1300, 540), (1300, 700)], AMBER_BRIGHT, both=True)
    label(1086, 596, "spawn ⇄ stdout", AMBER_BRIGHT)
    # Data stores.
    flow([(650, 820), (650, 890), (380, 890), (380, 960)], GREEN, both=True)
    label(420, 832, "open · save", GREEN)
    flow([(760, 820), (760, 960)], GREEN, both=True)
    label(778, 902, "settings · tabs", GREEN)
    flow([(870, 820), (870, 890), (1140, 890), (1140, 960)], GREEN, both=True)
    label(948, 832, "playlists", GREEN)

    legend = d.add_card(60, 1114, 1400, 56, "#eef4ff", BLUE, rx=16, name="LEGEND")
    x = 60 + PAD
    for color, name in ((PURPLE, "user / actor"), (BLUE, "process"), (GREEN, "data store"),
                        (AMBER_BRIGHT, "external program")):
        d.dots.append((x + 6, 1142, color))
        d.add_text(x + 22, 1149, name, 20, ORDERED, owner=legend)
        x += 22 + est_width(name, 20) + 60
    add_footer(d, 1194, d.name)
    return d


# --------------------------------------------------------------------------

def main() -> int:
    facts = read_facts()
    builders = [build_project_structure, build_architecture, build_data_flow]
    diagrams = [b(facts) for b in builders]

    failed = False
    rendered = []
    for d in diagrams:
        svg = d.render()
        errs = d.validate()
        forbidden = ["foreignObject", "<image", "href=", "@import", "url(http"]
        for bad in forbidden:
            if bad in svg:
                errs.append(f"rule 7: forbidden construct {bad!r}")
        cards = sum(1 for s in d.shapes if s.kind == "card")
        if errs:
            failed = True
            print(f"FAIL {d.name}.svg ({WIDTH}x{d.height:g}) — {len(errs)} violation(s):",
                  file=sys.stderr)
            for e in errs:
                print("  -", e, file=sys.stderr)
        else:
            print(f"OK {d.name}.svg — {WIDTH}x{d.height:g}, {cards} cards, "
                  f"{len(d.texts)} texts, {len(d.arrows)} arrows — rules 1-7 clean")
            rendered.append((d.name, svg))
    if failed:
        return 1
    OUT_DIR.mkdir(parents=True, exist_ok=True)
    for name, svg in rendered:
        (OUT_DIR / f"{name}.svg").write_text(svg, encoding="utf-8")
        print(f"wrote {OUT_DIR / (name + '.svg')}")
    return 0


if __name__ == "__main__":
    try:
        sys.exit(main())
    except LayoutError as exc:
        print(f"LAYOUT ERROR: {exc}", file=sys.stderr)
        sys.exit(2)
