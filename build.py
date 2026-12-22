"""Assemble F15C_DL_v{VERSION}_Release (+ zip) in build/ from src/, pkg/ and
third_party/. Line endings / BOMs follow the MiG-29S SA package.
usage: python3 build.py   (needs the "markdown" package: pip install markdown)"""
import hashlib, json, os, shutil, sys, zipfile
import markdown

VERSION = "2.0.0"
NAME = f"F15C_DL_v{VERSION}_Release"
HERE = os.path.dirname(os.path.abspath(__file__))
SRC = f"{HERE}/src"
PKG = f"{HERE}/pkg"
THIRD = f"{HERE}/third_party/quaggles"
OUT = f"{HERE}/build/{NAME}"
ZIP = f"{HERE}/build/{NAME}.zip"


def crlf(text):
    return text.replace("\r\n", "\n").replace("\n", "\r\n")


def put(rel, data):
    path = os.path.join(OUT, rel)
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with open(path, "wb") as f:
        f.write(data)


def text_file(rel, text, bom=False, eol="crlf", ascii_only=False):
    if eol == "crlf":
        text = crlf(text)
    data = text.encode("ascii" if ascii_only else "utf-8")
    if bom:
        data = b"\xef\xbb\xbf" + data
    put(rel, data)


shutil.rmtree(f"{HERE}/build", ignore_errors=True)
os.makedirs(OUT)

# Runtime Lua and input tables: ASCII + CRLF.
for root, _, files in os.walk(f"{SRC}/SavedGames"):
    for name in sorted(files):
        src = os.path.join(root, name)
        rel = os.path.relpath(src, SRC)
        with open(src, encoding="ascii") as f:
            text_file(rel, f.read(), ascii_only=True)

# F-15J IEWS panel (Misuta-T, with permission): the panel model with the 20
# PACS button boxes added (tools/edm_patch.py), the connector-only PACS model,
# and the panel textures (IEWS_MFD.dds stored losslessly as PNG), byte for byte.
IEWS = f"{HERE}/third_party/f15j_iews"
for sub in ("Shapes", "Textures"):
    for name in sorted(os.listdir(f"{IEWS}/{sub}")):
        with open(f"{IEWS}/{sub}/{name}", "rb") as f:
            put(f"SavedGames/Mods/tech/F15C_DL/{sub}/{name}", f.read())
# Own textures (2.0): the VSD housing, drawn by tools/make_vsd_bezel.py.
for name in sorted(os.listdir(f"{HERE}/assets/Textures")):
    with open(f"{HERE}/assets/Textures/{name}", "rb") as f:
        put(f"SavedGames/Mods/tech/F15C_DL/Textures/{name}", f.read())
for name in sorted(os.listdir(f"{PKG}/THIRD_PARTY")):
    if name.endswith(".txt"):
        with open(f"{PKG}/THIRD_PARTY/{name}", encoding="utf-8-sig") as f:
            text_file(f"THIRD_PARTY/{name}", f.read(), bom=True)

# Third-party dependency, unmodified (byte-identical to the copy in the MiG-29S SA package).
for rel, name in (("DCSWorld/Scripts/Hooks/QuagglesInputCommandInjector.lua", "QuagglesInputCommandInjector.lua"),
                  ("THIRD_PARTY/Quaggles-LICENSE.txt", "LICENSE")):
    with open(f"{THIRD}/{name}", "rb") as f:
        put(rel, f.read())
with open(f"{PKG}/THIRD_PARTY/说明.md", encoding="utf-8-sig") as f:
    text_file("THIRD_PARTY/说明.md", f.read())

# Installers.
for name in ("Install.cmd", "Uninstall.cmd"):
    with open(f"{PKG}/{name}", encoding="ascii") as f:
        text_file(name, f.read(), ascii_only=True)
for name in ("Install.ps1", "Uninstall.ps1", "PackageTools.ps1"):
    with open(f"{PKG}/{name}", encoding="utf-8-sig") as f:
        text_file(name, f.read(), bom=True)
with open(f"{PKG}/Export-loader.txt", "rb") as f:
    put("Export-loader.txt", f.read())

# Docs.
with open(f"{PKG}/README_FIRST.txt", encoding="utf-8-sig") as f:
    text_file("README_FIRST.txt", f.read(), bom=True)
with open(f"{PKG}/VERSION.txt", encoding="ascii") as f:
    text_file("VERSION.txt", f.read(), ascii_only=True)
# pkg/PACKAGE_CHECKS.txt (the offline test record) stays in the repository
# and is not shipped in the release package.
STYLE = ('body{max-width:980px;margin:36px auto;padding:0 24px;font:16px/1.75 FONT;color:#17252c}'
         'h1,h2{line-height:1.4}h2{margin-top:36px;border-bottom:1px solid #ccd8df}table{width:100%;border-collapse:collapse}'
         'td,th{border:1px solid #ccd8df;padding:8px;vertical-align:top;text-align:left}th{background:#edf4f6}'
         'code,pre{background:#f1f4f6;border-radius:4px}code{padding:2px 4px}pre{padding:16px;overflow:auto}a{color:#086a9b}'
         '@media print{body{font-size:11pt;margin:0}h2{break-after:avoid}pre,table{break-inside:avoid}}')
# A list right after a text line needs a blank line for Markdown (HTML only).
def lists(text):
    out, fence = [], False
    for line in text.split("\n"):
        if line.startswith("```"):
            fence = not fence
        item = __import__("re").match(r"^(- |\d+\. )", line)
        prev = out[-1] if out else ""
        if not fence and item and prev.strip() and not __import__("re").match(r"^(- |\d+\. |\s)", prev):
            out.append("")
        out.append(line)
    return "\n".join(out)
# Player guides: the same Markdown shipped as .md, .txt (BOM, for Notepad) and .html.
for stem, lang, title, font in (("安装使用说明", "zh-CN", "F-15C DL 安装使用说明", '"Microsoft YaHei",sans-serif'),
                                ("User_Guide", "en", "F-15C DL User Guide", '"Segoe UI",Arial,sans-serif')):
    with open(f"{PKG}/{stem}.md", encoding="utf-8-sig") as f:
        md = f.read()
    text_file(f"{stem}.md", md)
    text_file(f"{stem}.txt", md, bom=True)
    # sane_lists keeps a numbered list's first number (steps 3-4 after a table stay 3-4).
    body = markdown.markdown(lists(md), extensions=["tables", "fenced_code", "sane_lists"])
    html = (f'<!doctype html><html lang="{lang}"><meta charset="utf-8"><title>{title}</title>'
            f'<style>{STYLE.replace("FONT", font)}</style><body>{body}</body></html>\n')
    text_file(f"{stem}.html", html, eol="lf")

# Manifest.
entries = []
for root, _, files in os.walk(OUT):
    for name in files:
        path = os.path.join(root, name)
        rel = os.path.relpath(path, OUT).replace(os.sep, "/")
        with open(path, "rb") as f:
            data = f.read()
        entries.append({"path": rel, "sha256": hashlib.sha256(data).hexdigest(), "bytes": len(data)})
entries.sort(key=lambda e: e["path"].encode("utf-8"))
runtime = sum(1 for e in entries if e["path"].startswith(("SavedGames/Mods/", "SavedGames/Scripts/")) and e["path"].endswith(".lua"))
inputs = sum(1 for e in entries if e["path"].startswith("SavedGames/InputCommands/"))
manifest = {"name": "F-15C DL", "version": VERSION, "date": "2026-12-22", "runtime_lua_files": runtime,
            "input_files": inputs, "files": entries, "installer_revision": 1}
put("package-manifest.json", json.dumps(manifest, ensure_ascii=False, indent=2).encode("utf-8"))

# Zip (UTF-8 names, folder at the top level like the MiG package).
with zipfile.ZipFile(ZIP, "w", zipfile.ZIP_DEFLATED, compresslevel=9) as z:
    for root, dirs, files in os.walk(OUT):
        dirs.sort()
        for name in sorted(files):
            path = os.path.join(root, name)
            arc = os.path.join(NAME, os.path.relpath(path, OUT)).replace(os.sep, "/")
            z.write(path, arc)
print(f"{len(entries)} files, {runtime} runtime Lua, {inputs} input tables -> {ZIP} ({os.path.getsize(ZIP)} bytes)")
