"""Sunum/tez şekli: çalışma modu durum makinesi (NORMAL / DERATE / LIMP / SAFE).

Kullanım: python -I -X utf8 make_fsm_figure.py
Çıktı  : figures/5_operating_mode_fsm.svg, .pdf (vektör, LM Roman 10 gömülü), .png (300 dpi)
Kurallar bms_v2'deki Stateflow chart'ı (Operating mode) ile aynı; çizim make_lm_figures.render
ile (Edge başsız). Metin İngilizce (tez dili); durum renkleri thesis_style ile aynı.
"""
import sys
import tempfile
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import make_lm_figures as lm  # noqa: E402

# thesis_style.py durum renkleri ve mürekkep
GOOD, WARNING, SERIOUS, CRITICAL = "#0ca30c", "#fab219", "#ec835a", "#d03b3b"
INK, INK2, MUTED, GRID = "#0b0b0b", "#52514e", "#898781", "#e1e0d9"
ARROW = "#2a78d6"
W, H = 860, 560
SERIF = "'LM Roman 10', serif"


def tint(hex_, a=0.18):
    r, g, b = (int(hex_[i:i + 2], 16) for i in (1, 3, 5))
    return "#%02x%02x%02x" % tuple(int(255 + (c - 255) * a) for c in (r, g, b))


def text(x, y, s, size=18, fill=INK, anchor="start", weight=400, style="normal"):
    s = s.replace("&", "&amp;").replace("<", "&lt;").replace(">", "&gt;")
    return (f'<text x="{x}" y="{y}" font-family="{SERIF}" font-size="{size}" fill="{fill}" '
            f'text-anchor="{anchor}" font-weight="{weight}" font-style="{style}">{s}</text>')


def state(x, y, name, col, sub, w=170, h=72):
    return (f'<rect x="{x}" y="{y}" width="{w}" height="{h}" rx="16" fill="{tint(col)}" '
            f'stroke="{col}" stroke-width="2.6"/>'
            + text(x + w / 2, y + 33, name, 23, INK, anchor="middle", weight=700)
            + text(x + w / 2, y + 56, sub, 15, INK2, anchor="middle"))


def arrow(d, label=None, lx=0, ly=0, prio=None, px=0, py=0):
    s = f'<path d="{d}" fill="none" stroke="{ARROW}" stroke-width="2.2" marker-end="url(#ah)"/>'
    if label:
        s += text(lx, ly, label, 17, ARROW, anchor="middle")
    if prio:
        s += (f'<circle cx="{px}" cy="{py}" r="11" fill="#ffffff" stroke="{ARROW}" stroke-width="1.5"/>'
              + text(px, py + 5, str(prio), 14, ARROW, anchor="middle"))
    return s


def build():
    p = [f'<svg xmlns="http://www.w3.org/2000/svg" width="{W}" height="{H}" viewBox="0 0 {W} {H}">',
         f'<defs><marker id="ah" viewBox="0 0 10 10" refX="9" refY="5" markerWidth="8" markerHeight="8" '
         f'orient="auto"><path d="M0,0 L10,5 L0,10 z" fill="{ARROW}"/></marker></defs>',
         f'<rect width="{W}" height="{H}" fill="#ffffff"/>']
    # durumlar: soldan sağa giderek kısıtlayıcı, SAFE altta
    p.append(state(50, 140, "NORMAL", GOOD, "full current"))
    p.append(state(345, 140, "DERATE", WARNING, "reduced current"))
    p.append(state(640, 140, "LIMP", SERIOUS, "limp-home, 25 %"))
    p.append(state(345, 400, "SAFE", CRITICAL, "current = 0"))
    # başlangıç
    p.append(f'<circle cx="28" cy="176" r="7" fill="{ARROW}"/>')
    p.append(arrow("M35,176 H48"))
    p.append(text(28, 208, "start", 14, MUTED, anchor="middle"))
    # sıkılaşma (üst): anında
    p.append(arrow("M220,158 C260,120 305,120 343,158", "[want = 2]", 282, 112, 3, 228, 140))
    p.append(arrow("M515,158 C555,120 600,120 638,158", "[want = 3]", 577, 112, 2, 523, 140))
    p.append(arrow("M135,138 C170,40 690,40 725,136", "[want = 3]", 430, 52, 2, 147, 112))
    # gevşeme (alt): 10 s bekler
    p.append(arrow("M343,196 C305,236 260,236 222,196", "[want < 2 for 10 s]", 282, 262, 3, 335, 222))
    p.append(arrow("M638,196 C600,236 555,236 517,196", "[want = 2 for 10 s]", 577, 262, 3, 630, 222))
    p.append(arrow("M700,212 C700,395 110,395 92,214", "[want = 1 for 10 s]", 575, 372, 2, 700, 238))
    # SAFE: sert sınır, kilitli
    p.append(arrow("M150,212 C150,360 230,436 343,436", "[hard]", 205, 455, 1, 150, 250))
    p.append(arrow("M430,212 V398", "[hard]", 462, 368, 1, 430, 250))
    p.append(arrow("M740,212 C740,360 640,436 517,436", "[hard]", 700, 395, 1, 740, 250))
    # açıklama
    p.append(f'<line x1="30" y1="500" x2="{W - 30}" y2="500" stroke="{GRID}" stroke-width="1.5"/>')
    p.append(text(30, 526, "Upper arrows: stricter mode, taken at once.   Lower arrows: looser mode, "
                  "only after the condition holds for 10 s.", 15, INK2))
    p.append(text(30, 548, "[hard]: T_core > 60 °C, cell voltage out of range for 1 s, or CAN lost; "
                  "SAFE is latched.   Circled number = priority (1 first).", 15, INK2))
    p.append("</svg>")
    return "\n".join(p)


def main():
    out = HERE / "figures"
    (out / "svg_raw").mkdir(parents=True, exist_ok=True)
    svg = out / "5_operating_mode_fsm.svg"
    svg.write_text(build(), encoding="utf-8")
    profile = Path(tempfile.gettempdir()) / "bms_v2_edge_profile"
    lm.render(svg, W, H, out, profile)
    print("written:", svg.with_suffix(".pdf"), svg.with_suffix(".png"))


if __name__ == "__main__":
    main()
