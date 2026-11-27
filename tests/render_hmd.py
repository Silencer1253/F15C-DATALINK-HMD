"""Render the helmet page (hmd_elements.json) with one set of parameters, as
seen on a monitor: 1600x1000 view, 80 degree horizontal field of view, mrad on
the gnomonic plane (x = 1000 tan). Grey dots: where the aircraft really are
(truth file from sim_hmd.lua), to show that the symbols sit on them.

usage: python3 -I render_hmd.py hmd_elements.json params.json truth.json out.png "title"
"""
import json, math, sys
from PIL import Image, ImageDraw, ImageFont

FONT = "/usr/share/fonts/truetype/liberation/LiberationSans-Regular.ttf"
EM_V, EM_H = 0.94, 3.24  # DCS font_arial_17 text model, see render.py
SS = 2
W, H = 1600, 1000
FOV = float(__import__('os').environ.get('HMD_FOV', '80'))  # horizontal field of view, degrees
SCALE = 0.001  # GetScale() for MILLYRADIANS in the stub


def main(elements_path, params_path, truth_path, out_path, title=""):
    elements = json.load(open(elements_path))
    params = json.load(open(params_path))
    truth = json.load(open(truth_path)) if truth_path != "-" else []
    children = {}
    for e in elements:
        children.setdefault(e.get("parent_element"), []).append(e)
    w, h = W * SS, H * SS
    f_px = (w / 2) / math.tan(math.radians(FOV / 2))
    img = Image.new("RGB", (w, h))
    px = img.load()
    top, bottom = (28, 52, 92), (120, 150, 185)
    draw = ImageDraw.Draw(img, "RGBA")
    for y in range(h):
        t = y / (h - 1)
        draw.line([(0, y), (w, y)], fill=tuple(int(top[i] + (bottom[i] - top[i]) * t) for i in range(3)))
    cx, cy = w / 2, h / 2

    def to_px(x, y):  # mrad -> pixels
        return (cx + x / 1000.0 * f_px, cy - y / 1000.0 * f_px)

    fonts = {}

    def font(size):
        size = max(6, int(round(size)))
        if size not in fonts:
            fonts[size] = ImageFont.truetype(FONT, size)
        return fonts[size]

    for t in truth:
        x, y = to_px(t["x"], t["y"])
        r = 3 * SS
        draw.ellipse([x - r, y - r, x + r, y + r], fill=(235, 235, 235, 230))
        draw.text((x + 6 * SS, y + 4 * SS), "%s %d" % (t["name"], t["id"]), font=font(11 * SS), fill=(230, 230, 230, 170))

    def pval(e, i):
        v = params.get(e["element_params"][i], 0)
        return v if isinstance(v, (int, float)) else 0

    drawn = 0

    def visit(e, M):
        nonlocal drawn
        tx = ty = rot = 0.0
        ip = e.get("init_pos")
        if ip:
            tx, ty = ip[0], ip[1]
        text_value = e.get("value")
        for c in e.get("controllers", []):
            kind = c[0]
            if kind == "parameter_in_range":
                if not (c[2] <= pval(e, c[1]) <= c[3]):
                    return
            elif kind == "move_left_right_using_parameter":
                tx += pval(e, c[1]) * c[2] / SCALE
            elif kind == "move_up_down_using_parameter":
                ty += pval(e, c[1]) * c[2] / SCALE
            elif kind == "rotate_using_parameter":
                rot += pval(e, c[1]) * c[2]
            elif kind == "text_using_parameter":
                text_value = e["formats"][c[2]] % pval(e, c[1])
        a, b, c2, d, mx, my = M
        cr, sr = math.cos(rot), math.sin(rot)
        N = (a * cr + b * sr, -a * sr + b * cr, c2 * cr + d * sr, -c2 * sr + d * cr,
             a * tx + b * ty + mx, c2 * tx + d * ty + my)

        def apply(x, y):
            return (N[0] * x + N[1] * y + N[4], N[2] * x + N[3] * y + N[5])

        col = e.get("color")
        if e["kind"] == "ceMeshPoly":
            verts = [to_px(*apply(v[0], v[1])) for v in e["vertices"]]
            idx = e["indices"]
            for i in range(0, len(idx), 3):
                draw.polygon([verts[idx[i]], verts[idx[i + 1]], verts[idx[i + 2]]], fill=tuple(col))
            drawn += 1
        elif e["kind"] == "ceStringPoly" and text_value:
            hmrad = e["stringdefs"][0] / SCALE
            f = font(EM_V * hmrad / 1000.0 * f_px)
            xscale = (EM_H * e["stringdefs"][1]) / (EM_V * e["stringdefs"][0])
            x, y = to_px(*apply(0, 0))
            l, t_, r, btm = f.getbbox(text_value)
            tw = (r - l) * xscale
            align = e.get("alignment", "LeftCenter")
            ox = x if align.startswith("Left") else (x - tw / 2 if align.startswith("Center") else x - tw)
            cap = f.getbbox("H")
            oy = y - (cap[1] + cap[3]) / 2
            tmp = Image.new("RGBA", (int(r + 4), int(btm + 4)), (0, 0, 0, 0))
            ImageDraw.Draw(tmp).text((0, 0), text_value, font=f, fill=tuple(col))
            tmp = tmp.resize((max(1, int(tmp.width * xscale)), tmp.height), Image.LANCZOS)
            img.paste(tmp, (int(ox - l * xscale), int(oy)), tmp)
            drawn += 1
        for ch in children.get(e["name"], []):
            visit(ch, N)

    for root in children.get(None, []):
        visit(root, (1, 0, 0, 1, 0, 0))
    if title:
        draw.rectangle([0, 0, w, 40 * SS], fill=(0, 0, 0, 120))
        draw.text((16 * SS, 9 * SS), title, font=font(20 * SS), fill=(240, 240, 240, 255))
    img = img.resize((W, H), Image.LANCZOS)
    img.save(out_path)
    print(f"{out_path}: {drawn} drawn elements")


if __name__ == "__main__":
    main(*sys.argv[1:6])
