"""bms_v2 SVG'lerini tez yazı tipine (LM Roman 10) çevirir; vektör PDF ve 300 dpi PNG üretir.

Kullanım: python -I make_lm_figures.py <figures klasörü>
Girdi : <figures>/svg_raw/*.svg   (export_bms_v2_figures.m üretir)
Çıktı : <figures>/<ad>.svg, <ad>.pdf, <ad>.png

Simulink metni yedek fontla ölçüp her <text> için textLength yazıyor. Burada her metnin
LM Roman 10 genişliği fontTools ile ölçülür, punto o genişliğe uyacak kadar büyütülür/küçültülür
(sınırlı), kalan fark harf aralığıyla kapatılır (lengthAdjust=spacing). Çizimi Edge yapar:
kullanıcı fontu olarak kurulu OTF'yi görür, PDF'e fontu gömer.
"""
import html
import os
import re
import subprocess
import sys
from pathlib import Path

from fontTools.ttLib import TTFont

FAMILY = "LM Roman 10"
FONT_DIR = Path(os.environ["LOCALAPPDATA"]) / "Microsoft" / "Windows" / "Fonts"
FILES = {(False, False): "lmroman10-regular.otf", (True, False): "lmroman10-bold.otf",
         (False, True): "lmroman10-italic.otf", (True, True): "lmroman10-bolditalic.otf"}
EDGE = r"C:\Program Files (x86)\Microsoft\Edge\Application\msedge.exe"
DPI = 300
SCALE_MIN, SCALE_MAX = 0.85, 1.25      # punto düzeltme sınırları

_fonts = {}


def font(bold, italic):
    key = (bold, italic)
    if key not in _fonts:
        f = TTFont(FONT_DIR / FILES[key])
        _fonts[key] = (f.getBestCmap(), f["hmtx"].metrics, f["head"].unitsPerEm)
    return _fonts[key]


def width(text, size, bold, italic):
    cmap, hmtx, upm = font(bold, italic)
    w = 0
    for ch in text:
        g = cmap.get(ord(ch)) or cmap.get(ord("?"))
        w += hmtx[g][0] if g in hmtx else upm / 2
    return w / upm * size


def fix_text(m):
    tag, body = m.group(1), m.group(2)
    attrs = dict(re.findall(r'([\w:-]+)="([^"]*)"', tag))
    size = float(attrs.get("font-size", "12"))
    bold = attrs.get("font-weight", "400") in ("700", "bold", "600")
    italic = attrs.get("font-style", "normal") in ("italic", "oblique")
    txt = html.unescape(body)
    new = tag
    new = re.sub(r'font-family="[^"]*"', f'font-family="\'{FAMILY}\', serif"', new)
    tl = attrs.get("textLength")
    if tl and txt.strip():
        w = width(txt, size, bold, italic)
        k = min(max(float(tl) / w, SCALE_MIN), SCALE_MAX) if w > 0 else 1.0
        new = re.sub(r'font-size="[^"]*"', f'font-size="{size * k:.3f}"', new)
        if "lengthAdjust" not in new:
            new = new.replace("<text", '<text lengthAdjust="spacing"', 1)
    return new + body


def convert(src, dst):
    s = src.read_text(encoding="utf-8")
    s = re.sub(r'(<text\b[^>]*>)([^<]*)', fix_text, s)
    # metin dışı yerlerde kalan font-family'ler (tspan vb.)
    s = re.sub(r'font-family="(?!\'LM)[^"]*"', f'font-family="\'{FAMILY}\', serif"', s)
    dst.write_text(s, encoding="utf-8")
    vb = re.search(r'viewBox="([\d.\-]+) ([\d.\-]+) ([\d.]+) ([\d.]+)"', s)
    return float(vb.group(3)), float(vb.group(4))


_faces = None


def font_faces():
    """Edge kullanıcı fontunu görmüyor: dört OTF'yi base64 @font-face olarak sayfaya göm."""
    global _faces
    if _faces is None:
        import base64
        css = []
        for (bold, italic), fn in FILES.items():
            b64 = base64.b64encode((FONT_DIR / fn).read_bytes()).decode()
            css.append(f"@font-face{{font-family:'{FAMILY}';src:url(data:font/otf;base64,{b64}) format('opentype');"
                       f"font-weight:{700 if bold else 400};font-style:{'italic' if italic else 'normal'}}}")
        _faces = "".join(css)
    return _faces


def render(svg, w, h, out_dir, profile):
    name = svg.stem
    body = svg.read_text(encoding="utf-8")
    body = re.sub(r'<\?xml[^>]*\?>', "", body)
    body = re.sub(r'(<svg\b[^>]*?)\swidth="[^"]*"', rf'\1 width="{w}px"', body, count=1)
    body = re.sub(r'(<svg\b[^>]*?)\sheight="[^"]*"', rf'\1 height="{h}px"', body, count=1)
    page = (f'<!doctype html><html><head><meta charset="utf-8"><style>{font_faces()}'
            f'@page{{size:{w}px {h}px;margin:0}}html,body{{margin:0;padding:0;background:#fff}}'
            f'svg{{display:block}}</style></head><body>{body}</body></html>')
    page_file = out_dir / "svg_raw" / f"{name}.html"
    page_file.write_text(page, encoding="utf-8")
    url = page_file.resolve().as_uri()
    common = [EDGE, "--headless=new", "--disable-gpu", "--hide-scrollbars",
              f"--user-data-dir={profile}", "--no-first-run", "--disable-extensions"]
    subprocess.run(common + [f"--print-to-pdf={out_dir / (name + '.pdf')}",
                             "--no-pdf-header-footer", url],
                   check=True, capture_output=True, timeout=120)
    subprocess.run(common + [f"--screenshot={out_dir / (name + '.png')}",
                             f"--window-size={int(round(w))},{int(round(h))}",
                             f"--force-device-scale-factor={DPI / 96:.4f}", url],
                   check=True, capture_output=True, timeout=120)
    page_file.unlink()   # gömülü fontlu ara sayfa büyük, tutma


def main():
    out = Path(sys.argv[1])
    raw = out / "svg_raw"
    import tempfile
    profile = Path(tempfile.gettempdir()) / "bms_v2_edge_profile"   # Edge geçici profili, repo dışı
    for src in sorted(raw.glob("*.svg")):
        dst = out / src.name
        w, h = convert(src, dst)
        render(dst, w, h, out, profile)
        fams = set(re.findall(r'font-family="([^"]*)"', dst.read_text(encoding="utf-8")))
        print(f"{src.stem:32s} {w:6.0f} x {h:5.0f} px  fonts: {', '.join(sorted(fams))}")


if __name__ == "__main__":
    main()
