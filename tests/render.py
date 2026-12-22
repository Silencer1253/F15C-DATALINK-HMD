"""Render a simulated indicator page to a PNG.

usage: python3 -I render.py elements.json params.json out.png [title]
       F15_TILES=a.zip[:b.zip...]  chart tile archives for the TSD map (optional)
       F15_SET=NAME=value,...       parameter overrides
       F15_PACS_GLASS=w,h           PACS glass size in DU (default: the page)

Draws the elements in the order they were added (as DCS does), each with the
gates, moves, turns and text of its parent chain, and keeps a stencil buffer
for the clip relations (REWRITE_LEVEL, INCREASE_IF_LEVEL, DECREASE_IF_LEVEL,
COMPARE). Textured polygons (ceTexPoly) are drawn from DDS tiles read out of
the given archives (or from a file path). Root: F15DL_PLANE (PACS SIT / TSD / ARMT), F15IW_ROOT
(IEWS display), F15VSD (VSD cover) or F15VDL_ROOT (VSD datalink layer, in
metres on FC3's radar viewport); an illustrative bezel with the button
positions goes on top of the PACS and IEWS pages.
       F15_BG=image.png:x0,y0,x1,y1  (datalink layer) a picture of FC3's radar
                                    display under it; the box is FC3's viewport
                                    (+-0.0458 m) in that image
"""
import io, json, math, os, sys, zipfile
import numpy as np
from PIL import Image, ImageDraw, ImageFont

FONT = "/usr/share/fonts/truetype/liberation/LiberationSans-Regular.ttf"
# Text as DCS 2.9 draws font_arial_17 (ceStringPoly, stringdefs {s1, s2}):
# em 0.94*s1 high and 3.24*s2 wide (measured on the 0.9.7 HMD in DCS).
EM_V, EM_H = 0.94, 3.24
SS = 2  # supersampling
# Clip relations / blend mode as in tests/stubs/common/elements_defs.lua.
NULL, COMPARE, REWRITE, INC_IF, DEC_IF = 0, 1, 2, 5, 6
NO_WRITECOLOR = 1
# PACS buttons (display units, 1 = half the smaller glass side), from the FC3
# cockpit model; IEWS buttons (1 = 55 mm) from the F-15J IEWS model.
PACS_BUTTONS = ([(-1.308, y) for y in (0.684, 0.359, 0.037, -0.279, -0.598)] +
                [(x, -1.124) for x in (-0.732, -0.410, -0.094, 0.230, 0.550)] +
                [(1.113, y) for y in (-0.598, -0.279, 0.037, 0.359, 0.684)] +
                [(x, 1.195) for x in (0.550, 0.230, -0.094, -0.410, -0.732)])
IEWS_BUTTONS = ([(1.212, y) for y in (0.572, 0.286, 0.0, -0.286, -0.572)] +
                [(x, -1.214) for x in (0.573, 0.287, 0.001, -0.285, -0.571)] +
                [(-1.212, y) for y in (-0.572, -0.286, 0.0, 0.286, 0.572)] +
                [(x, 1.21) for x in (-0.571, -0.285, 0.001, 0.287, 0.573)])


def load(path):
    with open(path, encoding="utf-8") as f:
        return json.load(f)


class Tiles:
    """Chart tiles by texture name ("64mAA00_x4_z5.tif" -> 64maa00_x4_z5.tif.dds)."""

    def __init__(self, spec):
        self.zips = [zipfile.ZipFile(p) for p in spec.split(":") if p and os.path.exists(p)] if spec else []
        self.index = {}
        for z in self.zips:
            for n in z.namelist():
                self.index[n.lower()] = z
        self.cache = {}

    def get(self, name):
        # A texture given by its file path (the VSD cover): read it directly.
        if name and os.path.isfile(name):
            if name not in self.cache:
                img = Image.open(name)
                img.load()
                self.cache[name] = img.convert("RGBA")
            return self.cache[name]
        key = (name or "").lower() + ".dds"
        if key in self.cache:
            return self.cache[key]
        img = None
        z = self.index.get(key)
        if z:
            img = Image.open(io.BytesIO(z.read(key)))
            img.load()
            img = img.convert("RGBA")
        self.cache[key] = img
        return img


def main(elements_path, params_path, out_path, title=""):
    elements = load(elements_path)
    params = load(params_path)
    # F15_SET="NAME=value,...": override parameters (e.g. a flashing symbol's phase)
    for item in filter(None, os.environ.get("F15_SET", "").split(",")):
        k, v = item.split("=")
        params[k] = float(v)
    by_name = {e["name"]: e for e in elements}
    iews = "F15IW_ROOT" in by_name
    vsd = "F15VSD_COVER" in by_name
    vdl = "F15VDL_ROOT" in by_name
    tiles = Tiles(os.environ.get("F15_TILES", ""))
    if vsd:
        # VSD: the whole cover, centred a little above the screen square
        geo_lua = open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "src", "SavedGames", "Mods", "tech",
                       "F15C_DL", "Cockpit", "Scripts", "Indicator", "vsd_geometry.lua")).read()
        half_du = float(__import__("re").search(r"width=([\d.]+)", geo_lua).group(1)) / 2
        w = h = 2 * 2.05 * half_du
        buttons = []
        root = "F15VSD"
    elif vdl:
        # VSD datalink layer: FC3's window (+-46.5 mm), FC3's picture under it
        w = h = 2 * 0.0465
        half_du = 0.0408 / 0.875
        buttons = []
        root = "F15VDL_ROOT"
    elif iews:
        bg = by_name["F15IW_BG"]
        xs = [v[0] for v in bg["vertices"]]
        w = h = max(xs) - min(xs)
        half_du = w / 2
        buttons = IEWS_BUTTONS
        root = "F15IW_ROOT"
    else:
        # The glass is the page (CAL frame centre line, stroke 0.6 mm).
        frame = by_name["F15DL_CAL_FRAME"]
        xs = [v[0] for v in frame["vertices"]]
        ys = [v[1] for v in frame["vertices"]]
        w, h = max(xs) - min(xs) - 0.0006, max(ys) - min(ys) - 0.0006
        half_du = min(w, h) / 2
        # F15_PACS_GLASS="w,h" (DU): the glass seen in a cockpit instead of the page
        g = os.environ.get("F15_PACS_GLASS", "")
        if g:
            w, h = (float(v) * half_du for v in g.split(","))
        buttons = PACS_BUTTONS
        root = "F15DL_PLANE"
    glass = 860 * SS
    ppm = glass / max(w, h)
    margin = 170 * SS
    size = glass + 2 * margin
    img = Image.new("RGBA", (size, size), (38, 40, 38, 255))
    draw = ImageDraw.Draw(img, "RGBA")
    stencil = np.zeros((size, size), np.int16)
    cx0, cy0 = size / 2, size / 2

    yoff = 0.30 * half_du if vsd else 0.0   # VSD: frame the cover, not the screen square
    if vdl:
        gx0, gy0 = cx0 - 0.0465 * ppm, cy0 - 0.0465 * ppm
        draw.rounded_rectangle([gx0, gy0 - 0.003 * ppm, gx0 + 0.093 * ppm, gy0 + 0.093 * ppm], 0.007 * ppm, fill=(6, 9, 10, 255))
        bgspec = os.environ.get("F15_BG", "")
        if bgspec:
            path, box = bgspec.rsplit(":", 1)
            bx0, by0, bx1, by1 = (int(v) for v in box.split(","))
            pic = Image.open(path).convert("RGBA").crop((bx0, by0, bx1, by1))
            side = int(round(2 * 0.0458 * ppm))
            pic = pic.resize((side, side), Image.LANCZOS)
            img.alpha_composite(pic, (int(round(cx0 - side / 2)), int(round(cy0 - side / 2))))

    def to_px(x, y):
        return (cx0 + x * ppm, cy0 - (y - yoff) * ppm)

    fonts = {}

    def font(px):
        px = max(4, int(round(px)))
        if px not in fonts:
            fonts[px] = ImageFont.truetype(FONT, px)
        return fonts[px]

    # Element transforms and visibility along the parent chain (memoised).
    memo = {}

    def pval(e, i):
        return params.get(e["element_params"][i], 0)

    def local(e):
        """(visible, affine of this element relative to its parent, text)"""
        tx = ty = rot = 0.0
        ip = e.get("init_pos")
        if ip:
            tx, ty = ip[0], ip[1]
        ir = e.get("init_rot")
        if ir:
            rot += math.radians(ir[0])
        text_value = e.get("value")
        for c in e.get("controllers", []):
            kind = c[0]
            if kind == "parameter_in_range":
                v = pval(e, c[1])
                if not isinstance(v, (int, float)) or not (c[2] <= v <= c[3]):
                    return False, None, None
            elif kind == "move_left_right_using_parameter":
                tx += pval(e, c[1]) * c[2]
            elif kind == "move_up_down_using_parameter":
                ty += pval(e, c[1]) * c[2]
            elif kind == "rotate_using_parameter":
                rot += pval(e, c[1]) * c[2]
            elif kind == "text_using_parameter":
                v = pval(e, c[1])
                fmt = e["formats"][c[2]]
                try:
                    text_value = fmt % v
                except TypeError:
                    text_value = fmt % (str(v),) if "%s" in fmt else str(v)
        cr, sr = math.cos(rot), math.sin(rot)
        return True, (cr, -sr, sr, cr, tx, ty), text_value

    def world(name):
        """(visible, 2x3 affine local -> plane metres, text) or (False, ...)"""
        if name in memo:
            return memo[name]
        e = by_name[name]
        vis, M, text = local(e)
        if not vis:
            memo[name] = (False, None, None)
            return memo[name]
        parent = e.get("parent_element")
        if parent and parent in by_name and name != root:
            pv, P, _ = world(parent)
            if not pv:
                memo[name] = (False, None, None)
                return memo[name]
            a, b, c, d, px, py = P
            la, lb, lc, ld, ltx, lty = M
            M = (a * la + b * lc, a * lb + b * ld, c * la + d * lc, c * lb + d * ld,
                 a * ltx + b * lty + px, c * ltx + d * lty + py)
        memo[name] = (True, M, text)
        return memo[name]

    def in_root(name):
        while name:
            if name == root:
                return True
            name = by_name.get(name, {}).get("parent_element")
        return False

    def mask_of(polys):
        m = Image.new("L", (size, size), 0)
        md = ImageDraw.Draw(m)
        for p in polys:
            md.polygon(p, fill=255)
        return np.asarray(m) > 127

    def paint(mask, rgba):
        """Alpha-composite a flat colour where mask is set."""
        if not mask.any():
            return
        arr = np.asarray(img).copy()
        a = rgba[3] / 255.0
        for k in range(3):
            ch = arr[..., k]
            ch[mask] = np.clip(ch[mask] * (1 - a) + rgba[k] * a, 0, 255)
        img.paste(Image.fromarray(arr))

    stats = {"drawn": 0, "tiles": 0, "missing": set()}
    for e in elements:
        name = e["name"]
        if not in_root(name):
            continue
        vis, M, text_value = world(name)
        if not vis:
            continue
        kind = e["kind"]
        rel = e.get("h_clip_relation", NULL) or NULL
        level = e.get("level", 0)

        def apply(x, y):
            return (M[0] * x + M[1] * y + M[4], M[2] * x + M[3] * y + M[5])

        if kind in ("ceMeshPoly", "ceTexPoly"):
            verts = [to_px(*apply(v[0], v[1])) for v in e["vertices"]]
            idx = e["indices"]
            tris = [[verts[idx[i]], verts[idx[i + 1]], verts[idx[i + 2]]] for i in range(0, len(idx), 3)]
            xs_ = [p[0] for p in verts]
            ys_ = [p[1] for p in verts]
            if max(xs_) < 0 or min(xs_) > size or max(ys_) < 0 or min(ys_) > size:
                continue
            nowrite = e.get("blend_mode") == NO_WRITECOLOR
            if rel in (REWRITE, INC_IF, DEC_IF):
                m = mask_of(tris)
                if rel == REWRITE:
                    stencil[m] = level
                elif rel == INC_IF:
                    stencil[m & (stencil == level)] += 1
                else:
                    stencil[m & (stencil == level)] -= 1
                if nowrite:
                    continue
            if kind == "ceTexPoly":
                tex = tiles.get(e.get("texture"))
                if tex is None:
                    stats["missing"].add(e.get("texture"))
                    continue
                # affine screen -> texture from three corners (tex coords 0..1)
                tc = e["tex_coords"]
                W_, H_ = tex.size
                src = np.array([[tc[i][0] * W_, tc[i][1] * H_] for i in range(3)])
                dst = np.array([[verts[i][0], verts[i][1], 1.0] for i in range(3)])
                coef = np.linalg.solve(dst, src)  # [u v 1] @ coef = [s t]
                x0, y0 = max(0, int(min(xs_))), max(0, int(min(ys_)))
                x1, y1 = min(size, int(max(xs_)) + 1), min(size, int(max(ys_)) + 1)
                if x1 <= x0 or y1 <= y0:
                    continue
                # output pixel (u,v) in the crop -> source: s = a*u + b*v + c
                a_, d_ = coef[0, 0], coef[0, 1]
                b_, e_ = coef[1, 0], coef[1, 1]
                c_, f_ = coef[2, 0] + a_ * x0 + b_ * y0, coef[2, 1] + d_ * x0 + e_ * y0
                warped = tex.transform((x1 - x0, y1 - y0), Image.AFFINE, (a_, b_, c_, d_, e_, f_), resample=Image.BILINEAR)
                m = mask_of(tris)[y0:y1, x0:x1]
                if rel == COMPARE:
                    m &= stencil[y0:y1, x0:x1] == level
                col = e.get("color") or [255, 255, 255, 255]
                warr = np.asarray(warped).astype(np.float32)
                warr[..., :3] *= np.array(col[:3]) / 255.0
                base = np.asarray(img).copy()
                region = base[y0:y1, x0:x1].astype(np.float32)
                alpha = (warr[..., 3:4] / 255.0) * m[..., None]
                region[..., :3] = region[..., :3] * (1 - alpha) + warr[..., :3] * alpha
                base[y0:y1, x0:x1] = region.astype(np.uint8)
                img.paste(Image.fromarray(base))
                stats["tiles"] += 1
                continue
            col = e["color"]
            rgba = (col[0], col[1], col[2], col[3])
            if name in ("F15DL_BACKGROUND", "F15DL_BACKGROUND_CAL"):
                draw.polygon(verts, fill=rgba)
            elif rel == COMPARE:
                paint(mask_of(tris) & (stencil == level), rgba)
            else:
                for t in tris:
                    draw.polygon(t, fill=rgba)
            stats["drawn"] += 1
        elif kind == "ceStringPoly" and text_value:
            col = e["color"]
            hpx = EM_V * e["stringdefs"][0] * ppm
            f = font(hpx)
            x, y = to_px(*apply(0, 0))
            l, t, r, btm = f.getbbox(text_value)
            xscale = (EM_H * e["stringdefs"][1]) / (EM_V * e["stringdefs"][0])
            tw = (r - l) * xscale
            align = e.get("alignment", "LeftCenter")
            ox = x if align.startswith("Left") else (x - tw / 2 if align.startswith("Center") else x - tw)
            cap = f.getbbox("H")
            oy = y - (cap[1] + cap[3]) / 2
            tmp = Image.new("RGBA", (int(r + 4), int(btm + 4)), (0, 0, 0, 0))
            ImageDraw.Draw(tmp).text((0, 0), text_value, font=f, fill=(col[0], col[1], col[2], col[3]))
            if abs(xscale - 1) >= 0.01:
                tmp = tmp.resize((max(1, int(tmp.width * xscale)), tmp.height), Image.LANCZOS)
            px, py = int(ox - l * xscale), int(oy)
            if px >= img.width or py >= img.height or px + tmp.width <= 0 or py + tmp.height <= 0:
                continue
            if rel == COMPARE:
                a = np.asarray(tmp).copy()
                ys0, xs0 = max(0, py), max(0, px)
                sub = stencil[ys0:py + tmp.height, xs0:px + tmp.width] == level
                cut = a[ys0 - py:ys0 - py + sub.shape[0], xs0 - px:xs0 - px + sub.shape[1]]
                hh, ww = min(cut.shape[0], sub.shape[0]), min(cut.shape[1], sub.shape[1])
                cut[:hh, :ww, 3] = cut[:hh, :ww, 3] * sub[:hh, :ww]
                cut[hh:, :, 3] = 0
                cut[:, ww:, 3] = 0
                tmp = Image.fromarray(a)
            img.alpha_composite(tmp, (max(0, px), max(0, py)), (max(0, -px), max(0, -py)))
            stats["drawn"] += 1

    # Bezel in front of the glass: frame and buttons (illustrative; not on the VSD).
    gw_px, gh_px = w * ppm, h * ppm
    if not vsd and not vdl:
        x0, y0 = size / 2 - gw_px / 2, size / 2 - gh_px / 2
        x1, y1 = size / 2 + gw_px / 2, size / 2 + gh_px / 2
        o = 18 * SS
        for box in ((0, 0, size, y0 - o), (0, y1 + o, size, size), (0, 0, x0 - o, size), (x1 + o, 0, size, size)):
            draw.rectangle(box, fill=(38, 40, 38, 255))
        for box in ((x0 - o, y0 - o, x1 + o, y0), (x0 - o, y1, x1 + o, y1 + o), (x0 - o, y0, x0, y1), (x1, y0, x1 + o, y1)):
            draw.rectangle(box, fill=(24, 25, 24, 255))
        bw, bh = 30 * SS, 20 * SS
        for bx, by in buttons:
            cx, cy = to_px(bx * half_du, by * half_du)
            horiz = abs(by) > abs(bx)
            hw_, hh_ = (bw, bh) if horiz else (bh, bw)
            draw.rounded_rectangle([cx - hw_, cy - hh_, cx + hw_, cy + hh_], 6 * SS, fill=(70, 72, 70, 255), outline=(110, 112, 110, 255))
    if title:
        tf = font(24 * SS)
        draw.text((24 * SS, 16 * SS), title, font=tf, fill=(220, 220, 220, 255))
    out = img.convert("RGB").resize((size // SS, size // SS), Image.LANCZOS)
    out.save(out_path)
    extra = f", {stats['tiles']} chart tiles" if stats["tiles"] else ""
    if stats["missing"]:
        extra += f", {len(stats['missing'])} tile textures not at hand"
    print(f"{out_path}: {stats['drawn']} drawn elements{extra}, glass {w*1000:.0f}x{h*1000:.0f} mm")


if __name__ == "__main__":
    main(*sys.argv[1:5])
