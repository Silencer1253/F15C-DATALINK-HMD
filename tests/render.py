"""Render the F15DL_PLANE subtree of the simulated indicator to a PNG.

usage: python3 -I render.py elements.json params.json out.png [title]
Evaluates parameter_in_range / move / rotate / text controllers the way the
overlay uses them; draws an illustrative MPCD bezel around the glass.
"""
import json, math, os, sys
from PIL import Image, ImageDraw, ImageFont

FONT = "/usr/share/fonts/truetype/liberation/LiberationSans-Regular.ttf"
# Text as DCS 2.9 draws font_arial_17 (ceStringPoly, stringdefs {s1, s2}):
# measured on the 0.9.7 HMD heading box (2.02 px/mrad): digits 8.4 mrad high
# and 12.6 mrad apart with s1 12.5 / s2 7.0 mrad -> em 0.94*s1 high, 3.24*s2
# wide (Liberation Sans has Arial's metrics).
EM_V, EM_H = 0.94, 3.24
SS = 2  # supersampling


def load(path):
    with open(path, encoding="utf-8") as f:
        return json.load(f)


def main(elements_path, params_path, out_path, title=""):
    elements = load(elements_path)
    params = load(params_path)
    by_name = {e["name"]: e for e in elements}
    children = {}
    for e in elements:
        children.setdefault(e.get("parent_element"), []).append(e)
    plane = by_name["F15DL_PLANE"]
    # The glass is the page (CAL frame centre line, stroke 0.6 mm); the black
    # background reaches 8 mm further, behind the bezel.
    frame = by_name["F15DL_CAL_FRAME"]
    xs = [v[0] for v in frame["vertices"]]
    ys = [v[1] for v in frame["vertices"]]
    w, h = max(xs) - min(xs) - 0.0006, max(ys) - min(ys) - 0.0006
    glass = 860 * SS
    ppm = glass / max(w, h)
    margin = 150 * SS
    size = glass + 2 * margin
    img = Image.new("RGB", (size, size), (38, 40, 38))
    draw = ImageDraw.Draw(img, "RGBA")
    gw_px, gh_px = w * ppm, h * ppm  # glass opening, pixels

    def bezel():
        # Illustrative bezel in front of the glass (drawn last, like the cockpit
        # model hides what the page draws beyond the glass): frame + 5 buttons per side.
        x0, y0 = size / 2 - gw_px / 2, size / 2 - gh_px / 2
        x1, y1 = size / 2 + gw_px / 2, size / 2 + gh_px / 2
        o = 40 * SS
        for box in ((0, 0, size, y0 - o), (0, y1 + o, size, size), (0, 0, x0 - o, size), (x1 + o, 0, size, size)):
            draw.rectangle(box, fill=(38, 40, 38))
        for box in ((x0 - o, y0 - o, x1 + o, y0), (x0 - o, y1, x1 + o, y1 + o), (x0 - o, y0, x0, y1), (x1, y0, x1 + o, y1)):
            draw.rectangle(box, fill=(24, 25, 24))
        for k in range(5):
            c = margin + glass * (0.1 + 0.2 * k)
            bw, bh = 34 * SS, 22 * SS
            for (cx, cy, horiz) in ((c, margin - 80 * SS, True), (c, size - margin + 80 * SS, True),
                                    (margin - 80 * SS, c, False), (size - margin + 80 * SS, c, False)):
                if horiz:
                    draw.rounded_rectangle([cx - bw, cy - bh, cx + bw, cy + bh], 6 * SS, fill=(70, 72, 70), outline=(110, 112, 110))
                else:
                    draw.rounded_rectangle([cx - bh, cy - bw, cx + bh, cy + bw], 6 * SS, fill=(70, 72, 70), outline=(110, 112, 110))
    cx0, cy0 = size / 2, size / 2

    def to_px(x, y):
        return (cx0 + x * ppm, cy0 - y * ppm)

    def pval(e, i):
        return params.get(e["element_params"][i], 0)

    fonts = {}

    def font(px):
        px = max(4, int(round(px)))
        if px not in fonts:
            fonts[px] = ImageFont.truetype(FONT, px)
        return fonts[px]

    stats = {"drawn": 0}
    drawn_names = []

    def visit(e, M):
        # M: 2x3 affine [a,b,c,d,tx,ty] mapping local -> plane metres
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
                if not (c[2] <= v <= c[3]):
                    return
            elif kind == "move_left_right_using_parameter":
                tx += pval(e, c[1]) * c[2]
            elif kind == "move_up_down_using_parameter":
                ty += pval(e, c[1]) * c[2]
            elif kind == "rotate_using_parameter":
                rot += pval(e, c[1]) * c[2]
            elif kind == "text_using_parameter":
                fmt = e["formats"][c[2]]
                text_value = fmt % pval(e, c[1])
        a, b, cc, d, mx, my = M
        # local = T(tx,ty) R(rot)
        cr, sr = math.cos(rot), math.sin(rot)
        la, lb, lc, ld = cr, -sr, sr, cr
        N = (a * la + b * lc, a * lb + b * ld, cc * la + d * lc, cc * lb + d * ld,
             a * tx + b * ty + mx, cc * tx + d * ty + my)

        def apply(x, y):
            return (N[0] * x + N[1] * y + N[4], N[2] * x + N[3] * y + N[5])

        kind = e["kind"]
        if kind == "ceMeshPoly" and e["name"] not in ("F15DL_BACKGROUND", "F15DL_BACKGROUND_CAL"):
            col = e["color"]
            rgba = (col[0], col[1], col[2], col[3])
            verts = [to_px(*apply(v[0], v[1])) for v in e["vertices"]]
            idx = e["indices"]
            for i in range(0, len(idx), 3):
                draw.polygon([verts[idx[i]], verts[idx[i + 1]], verts[idx[i + 2]]], fill=rgba)
            stats["drawn"] += 1
            drawn_names.append(e["name"])
        elif kind == "ceMeshPoly":
            col = e["color"]
            verts = [to_px(*apply(v[0], v[1])) for v in e["vertices"]]
            draw.polygon(verts, fill=(col[0], col[1], col[2], col[3]))
        elif kind == "ceStringPoly" and text_value:
            col = e["color"]
            # DCS draws font_arial_17 with an em EM_V * stringdefs[1] high and
            # EM_H * stringdefs[2] wide (measured on the 0.9.7 HMD in DCS).
            hpx = EM_V * e["stringdefs"][0] * ppm
            f = font(hpx)
            x, y = to_px(*apply(0, 0))
            l, t, r, btm = f.getbbox(text_value)
            xscale = (EM_H * e["stringdefs"][1]) / (EM_V * e["stringdefs"][0])
            tw = (r - l) * xscale
            align = e.get("alignment", "LeftCenter")
            ox = x if align.startswith("Left") else (x - tw / 2 if align.startswith("Center") else x - tw)
            # vertical centre on cap height
            cap = f.getbbox("H")
            oy = y - (cap[1] + cap[3]) / 2
            if abs(xscale - 1) < 0.01:
                draw.text((ox - l, oy), text_value, font=f, fill=(col[0], col[1], col[2], col[3]))
            else:
                tmp = Image.new("RGBA", (int(r + 4), int(btm + 4)), (0, 0, 0, 0))
                ImageDraw.Draw(tmp).text((0, 0), text_value, font=f, fill=(col[0], col[1], col[2], col[3]))
                tmp = tmp.resize((max(1, int(tmp.width * xscale)), tmp.height), Image.LANCZOS)
                img.paste(tmp, (int(ox - l * xscale), int(oy)), tmp)
            stats["drawn"] += 1
            drawn_names.append(e["name"])
        for ch in children.get(e["name"], []):
            visit(ch, N)

    # backgrounds are children of the plane; draw them via visit as well
    visit(plane, (1, 0, 0, 1, 0, 0))
    bezel()
    if title:
        tf = font(26 * SS)
        draw.text((margin - 40 * SS, 20 * SS), title, font=tf, fill=(220, 220, 220, 255))
    img = img.resize((size // SS, size // SS), Image.LANCZOS)
    img.save(out_path)
    print(f"{out_path}: {stats['drawn']} drawn elements, glass {w*1000:.0f}x{h*1000:.0f} mm")
    if os.environ.get("F15_DRAWLIST"):
        with open(os.environ["F15_DRAWLIST"], "w") as f:
            f.write("\n".join(drawn_names))


if __name__ == "__main__":
    main(*sys.argv[1:5])
