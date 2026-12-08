"""bms_v2 'nasıl yapıldı' açıklayıcı videosunun karelerini çizer (Pillow).
Çıktı: frames/fNNNNN.jpg + frames/list.txt (dosya, tekrar sayısı); MATLAB VideoWriter birleştirir.
"""
import hashlib
import math
import os
import sys
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont

W, H, FPS = 1920, 1080, 24
OUT = Path(sys.argv[1])
FIG = Path(r"C:\bitirme\simulink_ogren\figures")
OUT.mkdir(parents=True, exist_ok=True)

WF = Path(r"C:\Windows\Fonts")
LM = Path(os.environ["LOCALAPPDATA"]) / "Microsoft" / "Windows" / "Fonts" / "lmroman10-regular.otf"


def F(name, size):
    return ImageFont.truetype(str(WF / name), size)


SANS, SANSB, SANSL = "segoeui.ttf", "segoeuib.ttf", "segoeuisl.ttf"
MONO = "consola.ttf"

BG = (246, 248, 251)
FG = (23, 32, 43)
MUT = (91, 104, 120)
LINE = (213, 221, 231)
ACC = (29, 95, 209)
ACC_T = (227, 236, 251)
PANEL = (255, 255, 255)
CODE_BG = (238, 242, 247)
HL = (255, 243, 196)
BLUE_T = (226, 240, 254)
GREEN = (28, 138, 58)
GREEN_T = (225, 245, 229)
ROLE = {"o": (240, 138, 36), "b": (95, 183, 247), "g": (138, 143, 150), "n": (47, 184, 74)}


def ease(t):
    t = min(max(t, 0.0), 1.0)
    return t * t * (3 - 2 * t)


def mix(c1, c2, a):
    return tuple(int(c1[i] + (c2[i] - c1[i]) * a) for i in range(3))


def base(section, title):
    im = Image.new("RGB", (W, H), BG)
    d = ImageDraw.Draw(im)
    if section:
        d.text((90, 60), section.upper(), font=F(SANSB, 26), fill=MUT)
    if title:
        d.text((90, 96), title, font=F(SANSB, 54), fill=FG)
    return im, d


def caption(d, text, a=1.0):
    if not text:
        return
    f = F(SANS, 34)
    w = d.textlength(text, font=f)
    x, y = (W - w) / 2, H - 100
    d.rounded_rectangle((x - 28, y - 14, x + w + 28, y + 52), 14, fill=mix(BG, FG, 0.92 * a))
    d.text((x, y - 2), text, font=f, fill=mix(BG, (255, 255, 255), a))


def arrow(d, pts, col, w=4):
    d.line(pts, fill=col, width=w, joint="curve")
    (x1, y1), (x2, y2) = pts[-2], pts[-1]
    ang = math.atan2(y2 - y1, x2 - x1)
    L = 16
    p = [(x2, y2), (x2 - L * math.cos(ang - 0.42), y2 - L * math.sin(ang - 0.42)),
         (x2 - L * math.cos(ang + 0.42), y2 - L * math.sin(ang + 0.42))]
    d.polygon(p, fill=col)


# ------------------------------------------------------------------ sahne 1: başlık
def s_title(t, T):
    im, d = base("", "")
    a = ease(t / 1.0)
    d.text((140, 360), "bms_v2", font=F(SANSB, 120), fill=mix(BG, ACC, a))
    d.text((140, 510), "Fareyle değil, betikle kurulan Simulink modeli", font=F(SANSB, 60), fill=mix(BG, FG, a))
    b = ease((t - 0.8) / 1.0)
    d.text((140, 610), "Kurma  ·  Doğrulama  ·  Tez şekilleri", font=F(SANS, 40), fill=mix(BG, MUT, b))
    x = 140
    for k, c in enumerate("obgn"):
        cc = ease((t - 1.2 - 0.2 * k) / 0.6)
        d.rounded_rectangle((x, 700, x + 120, 740), 8, fill=mix(BG, ROLE[c], cc))
        x += 140
    labels = ["sürücü", "batarya", "ölçüm", "BMS"]
    x = 140
    for k, lab in enumerate(labels):
        cc = ease((t - 1.2 - 0.2 * k) / 0.6)
        d.text((x, 752), lab, font=F(SANS, 28), fill=mix(BG, MUT, cc))
        x += 140
    return im


# ------------------------------------------------------------------ sahne 2: betikle kurma
STEPS = [
    ("new_system('rc_demo')", "Boş model açılır", []),
    ("add_block('.../In1', 'rc_demo/i_cell')", "Blok koy: giriş portu", ["in"]),
    ("add_block('.../Gain', 'rc_demo/b')", "Blok koy: kazanç b", ["b"]),
    ("add_block('.../Sum', 'rc_demo/Sum')", "Blok koy: toplayıcı", ["sum"]),
    ("add_block('.../Out1', 'rc_demo/v')", "Blok koy: çıkış portu", ["out"]),
    ("add_block('.../Unit Delay', 'rc_demo/v[k-1]')", "Unit Delay: önceki adımın değeri", ["ud"]),
    ("add_block('.../Gain', 'rc_demo/a')", "Blok koy: kazanç a ≈ 0,99", ["a"]),
    ("add_line('rc_demo', 'i_cell/1', 'b/1')", "Hat çek: akım → b", ["l1"]),
    ("add_line('rc_demo', 'b/1', 'Sum/1')", "Hat çek: b·i → toplayıcı", ["l2"]),
    ("add_line('rc_demo', 'Sum/1', 'v/1')", "Hat çek: yeni v → çıkış", ["l3"]),
    ("add_line('rc_demo', 'Sum/1', 'v[k-1]/1')", "Dal: v geri döner", ["l4"]),
    ("add_line('rc_demo', 'v[k-1]/1', 'a/1')", "Hat çek: eski v → a", ["l5"]),
    ("add_line('rc_demo', 'a/1', 'Sum/2')", "Döngü kapandı: v[k] = a·v[k−1] + b·i[k]", ["l6"]),
    ("set_param(..., 'BackgroundColor', 'lightBlue')", "Renk: mavi = batarya", ["area"]),
    ("save_system('rc_demo')", "Kaydet: aynı betik → hep aynı model", ["saved"]),
]
STEP_T = 1.35
CV = (900, 230, 1830, 900)   # tuval kutusu


def cvp(x, y):
    """Sayfadaki 620x290 RC çizimini tuvale ölçekle."""
    s = 1.45
    return CV[0] + 20 + x * s, CV[1] + 40 + y * s


def draw_rc(d, shown, newest, a_new):
    def col(key):
        if key == newest:
            return mix(PANEL, ACC, a_new)
        return FG

    def vis(key):
        return key in shown

    if vis("area"):
        x1, y1 = cvp(12, 40)
        x2, y2 = cvp(608, 276)
        fill = mix(PANEL, BLUE_T, a_new if newest == "area" else 1)
        d.rounded_rectangle((x1, y1, x2, y2), 8, fill=fill, outline=LINE, width=2)
        d.text((x1 + 14, y1 + 8), "RC branch", font=F(SANS, 26), fill=MUT)
    fb, fs = F(SANS, 28), F(SANS, 22)
    lw = 3
    if vis("in"):
        x1, y1 = cvp(24, 111); x2, y2 = cvp(68, 133)
        d.rounded_rectangle((x1, y1, x2, y2), 16, outline=col("in"), width=lw, fill=PANEL)
        d.text(((x1 + x2) / 2, (y1 + y2) / 2), "1", font=fb, fill=FG, anchor="mm")
        d.text(((x1 + x2) / 2, y2 + 22), "i_cell", font=fs, fill=MUT, anchor="mm")
    if vis("b"):
        d.polygon([cvp(116, 100), cvp(184, 122), cvp(116, 144)], outline=col("b"), fill=PANEL, width=lw)
        d.text(cvp(140, 122), "b", font=fb, fill=FG, anchor="mm")
    if vis("sum"):
        cx, cy = cvp(276, 122); r = 17 * 1.45
        d.ellipse((cx - r, cy - r, cx + r, cy + r), outline=col("sum"), fill=PANEL, width=lw)
        d.text((cx, cy), "Σ", font=fb, fill=FG, anchor="mm")
    if vis("out"):
        x1, y1 = cvp(530, 111); x2, y2 = cvp(574, 133)
        d.rounded_rectangle((x1, y1, x2, y2), 16, outline=col("out"), width=lw, fill=PANEL)
        d.text(((x1 + x2) / 2, (y1 + y2) / 2), "1", font=fb, fill=FG, anchor="mm")
        d.text(((x1 + x2) / 2, y2 + 22), "v", font=fs, fill=MUT, anchor="mm")
    if vis("ud"):
        x1, y1 = cvp(400, 200); x2, y2 = cvp(454, 240)
        d.rectangle((x1, y1, x2, y2), outline=col("ud"), fill=PANEL, width=lw)
        d.text(((x1 + x2) / 2, (y1 + y2) / 2), "1/z", font=fb, fill=FG, anchor="mm")
        d.text(((x1 + x2) / 2, y2 + 22), "v[k-1]", font=fs, fill=MUT, anchor="mm")
    if vis("a"):
        d.polygon([cvp(364, 200), cvp(302, 220), cvp(364, 240)], outline=col("a"), fill=PANEL, width=lw)
        d.text(cvp(342, 220), "a", font=fb, fill=FG, anchor="mm")
    wires = {"l1": [(68, 122), (114, 122)], "l2": [(184, 122), (257, 122)], "l3": [(293, 122), (528, 122)],
             "l4": [(490, 122), (490, 220), (456, 220)], "l5": [(400, 220), (366, 220)],
             "l6": [(302, 220), (276, 220), (276, 141)]}
    for k, pts in wires.items():
        if vis(k):
            arrow(d, [cvp(*p) for p in pts], col(k), 4)
            if k == "l4":
                cx, cy = cvp(490, 122)
                d.ellipse((cx - 6, cy - 6, cx + 6, cy + 6), fill=col(k))
            if k == "l3":
                d.text(cvp(400, 110), "v", font=fs, fill=MUT, anchor="mm")
    if vis("saved"):
        x1, y1 = cvp(470, 6); x2, y2 = cvp(608, 30)
        d.rounded_rectangle((x1, y1, x2, y2), 16, fill=mix(PANEL, GREEN_T, a_new if newest == "saved" else 1))
        d.text(((x1 + x2) / 2, (y1 + y2) / 2), "kaydedildi ✓", font=F(SANSB, 24), fill=GREEN, anchor="mm")


def s_build(t, T):
    im, d = base("1 · Kurma", "Her fare işinin bir komutu var")
    t0 = 1.0
    k = int((t - t0) // STEP_T) if t >= t0 else -1
    k = min(k, len(STEPS) - 1)
    tl = (t - t0) - k * STEP_T if k >= 0 else 0
    # kod paneli
    d.rounded_rectangle((90, 230, 860, 900), 14, fill=PANEL, outline=LINE, width=2)
    d.rounded_rectangle((110, 250, 840, 880), 10, fill=CODE_BG)
    fm = F(MONO, 22)
    y = 268
    for i, (code, _, _) in enumerate(STEPS):
        if i < k:
            d.text((128, y), code, font=fm, fill=FG)
        elif i == k:
            d.rectangle((112, y - 4, 838, y + 30), fill=HL)
            d.rectangle((112, y - 4, 118, y + 30), fill=ACC)
            n = int(len(code) * ease(tl / 0.6))
            d.text((128, y), code[:n], font=fm, fill=FG)
        else:
            d.text((128, y), code, font=fm, fill=mix(CODE_BG, MUT, 0.35))
        y += 40
    # tuval
    d.rounded_rectangle(CV, 14, fill=PANEL, outline=LINE, width=2)
    for gx in range(CV[0] + 30, CV[2], 30):
        d.line((gx, CV[1] + 2, gx, CV[3] - 2), fill=(240, 243, 247))
    for gy in range(CV[1] + 30, CV[3], 30):
        d.line((CV[0] + 2, gy, CV[2] - 2, gy), fill=(240, 243, 247))
    shown, newest = set(), None
    for i in range(k + 1):
        shown.update(STEPS[i][2])
    if k >= 0 and STEPS[k][2]:
        newest = STEPS[k][2][0]
    a_new = 1 - ease((tl - 0.6) / 0.6) if k >= 0 else 0
    if k < 0:
        d.text(((CV[0] + CV[2]) / 2, (CV[1] + CV[3]) / 2), "boş tuval", font=F(SANS, 30), fill=MUT, anchor="mm")
    else:
        d.text((CV[0] + 24, CV[1] + 14), "rc_demo.slx", font=F(SANS, 24), fill=MUT)
    draw_rc(d, shown, newest, max(a_new, 0.0) if newest else 0)
    if k >= 0:
        caption(d, STEPS[k][1])
    else:
        caption(d, "add_block = blok koy   ·   add_line = hat çek   ·   set_param = ayar değiştir")
    return im


# ------------------------------------------------------------------ sahne 3: gerçek model
_figs = {}


def fig(name):
    if name not in _figs:
        _figs[name] = Image.open(FIG / f"{name}.png").convert("RGB")
    return _figs[name]


REAL = [("0_top_level", "Üst seviye: dört alt sistem, kapalı çevrim (CAN 0x201)"),
        ("2_battery_pack", "Battery Pack: fizik gerçek bloklarla"),
        ("4_bms", "BMS: ECU kodunu çağıran bloklar, 6 numaralı adım"),
        ("4a_operating_mode_stateflow", "Stateflow: NORMAL / DERATE / LIMP / SAFE geçişleri")]
REAL_T = 4.5


def s_real(t, T):
    im, d = base("Gerçek model", "Aynı yöntem, büyük ölçek")
    d.text((W - 90, 120), "434 blok · 480 hat · 22 alt sistem", font=F(SANS, 34), fill=MUT, anchor="ra")
    i = min(int(t // REAL_T), len(REAL) - 1)
    tl = t - i * REAL_T
    box = (90, 200, W - 90, H - 140)
    bw, bh = box[2] - box[0], box[3] - box[1]
    src = fig(REAL[i][0])
    z = 1.0 + 0.05 * (tl / REAL_T)
    s = min(bw / src.width, bh / src.height) * z
    rw, rh = int(src.width * s), int(src.height * s)
    img = src.resize((rw, rh), Image.LANCZOS)
    cx, cy = (box[0] + box[2]) / 2, (box[1] + box[3]) / 2
    x0, y0 = int(cx - rw / 2), int(cy - rh / 2)
    crop = img.crop((max(0, box[0] - x0), max(0, box[1] - y0),
                     min(rw, box[2] - x0), min(rh, box[3] - y0)))
    px, py = max(box[0], x0), max(box[1], y0)
    a = ease(tl / 0.5) * (1 - ease((tl - (REAL_T - 0.4)) / 0.4) if i < len(REAL) - 1 else 1)
    region = im.crop((px, py, px + crop.width, py + crop.height))
    im.paste(Image.blend(region, crop, a), (px, py))
    d = ImageDraw.Draw(im)
    caption(d, REAL[i][1])
    return im


# ------------------------------------------------------------------ sahne 4: doğrulama
TESTS = [("check_bms_v2", "Blok batarya = eski ikiz ve Python ikizi", "24 940 adım · fark 3·10⁻¹¹ mV"),
         ("test_chart_vectors", "Stateflow = karar mantığı", "34 830 vektör · 0 fark"),
         ("compare_old_new", "Yeni model = eski düz model", "7 senaryo · 12 sinyal birebir")]


def s_tests(t, T):
    im, d = base("2 · Doğrulama", "Güzel görünmesi yetmez: aynı sonucu vermeli")
    y = 270
    for i, (nm, what, num) in enumerate(TESTS):
        a = ease((t - 0.6 - 1.4 * i) / 0.5)
        if a <= 0:
            y += 190
            continue
        d.rounded_rectangle((90, y, W - 90, y + 160), 14, fill=mix(BG, PANEL, a), outline=mix(BG, LINE, a), width=2)
        d.text((130, y + 26), nm, font=F(MONO, 40), fill=mix(BG, FG, a))
        d.text((130, y + 86), what + "   ·   " + num, font=F(SANS, 32), fill=mix(BG, MUT, a))
        p = ease((t - 1.2 - 1.4 * i) / 0.4)
        bx = W - 330
        d.rounded_rectangle((bx, y + 48, bx + 200, y + 112), 32, fill=mix(BG, GREEN_T, p))
        d.text((bx + 100, y + 80), "PASS", font=F(SANSB, 34), fill=mix(GREEN_T, GREEN, p), anchor="mm")
        y += 190
    caption(d, "Her kurulumdan sonra üç test: eski modele dayanan tez sonuçları geçerli kalır",
            ease((t - 5.0) / 0.6))
    return im


# ------------------------------------------------------------------ sahne 5: şekil hattı
PIPE = [("Temizle", "simgeler, çift etiketler"), ("SVG", "Simulink vektör çizer"),
        ("Yazı tipi", "Python: LM Roman 10"), ("PDF + PNG", "Edge kaydeder")]


def s_pipe(t, T):
    im, d = base("3 · Tez şekilleri", "Simulink çizer, Python yazı tipini değiştirir")
    bw, gap, x = 380, 50, 90
    y = 250
    act = min(int(t // 1.2), 3) if t < 4.8 else 3
    for i, (a_, b_) in enumerate(PIPE):
        on = i <= act
        fill = ACC_T if i == act else PANEL
        d.rounded_rectangle((x, y, x + bw, y + 150), 14, fill=fill, outline=ACC if on else LINE, width=3 if on else 2)
        d.text((x + 28, y + 30), a_, font=F(SANSB, 40), fill=FG if on else MUT)
        d.text((x + 28, y + 92), b_, font=F(SANS, 28), fill=MUT)
        if i < 3:
            arrow(d, [(x + bw + 6, y + 75), (x + bw + gap - 6, y + 75)], ACC if i < act else LINE, 5)
        x += bw + gap
    # önce / sonra yazı örneği
    b = ease((t - 5.2) / 0.6)
    if b > 0:
        word = "Thermal observer"
        f1 = ImageFont.truetype(str(WF / "tahoma.ttf"), 64)
        y2 = 510
        d.text((90, y2), "Simulink'in yedek yazı tipi", font=F(SANS, 30), fill=mix(BG, MUT, b))
        w1 = d.textlength(word, font=f1)
        d.rectangle((90, y2 + 50, 90 + w1, y2 + 140), fill=mix(BG, ACC_T, b))
        d.text((90, y2 + 60), word, font=f1, fill=mix(BG, FG, b))
        c = ease((t - 6.6) / 0.8)
        f2b = ImageFont.truetype(str(LM), 64)
        nat = d.textlength(word, font=f2b)
        k = min(1.25, max(0.85, w1 / nat))
        size = int(64 * (1 + (k - 1) * c))
        f2 = ImageFont.truetype(str(LM), size)
        x2 = 1010
        d.text((x2, y2), f"LM Roman 10, punto ×{1 + (k - 1) * c:.2f}", font=F(SANS, 30), fill=mix(BG, MUT, b))
        d.rectangle((x2, y2 + 50, x2 + w1, y2 + 140), fill=mix(BG, ACC_T, b))
        d.text((x2, y2 + 60), word, font=f2, fill=mix(BG, FG, b))
        d.text((90, y2 + 190), "Python her yazıyı ölçer, puntoyu Simulink'in ayırdığı kutuya uydurur (k = 0,85 … 1,25).",
               font=F(SANS, 30), fill=mix(BG, MUT, b))
    caption(d, "Çıktı: vektör PDF (font gömülü) · 300 dpi PNG · SVG", ease((t - 8.5) / 0.6))
    return im


# ------------------------------------------------------------------ sahne 6: özet
SUM = ["Model bir MATLAB betiğiyle kuruldu: tekrar üretilebilir.",
       "Renkler rolleri gösterir: turuncu sürücü, mavi batarya, gri ölçüm, yeşil BMS.",
       "Fizik gerçek bloklarla; BMS, karta taşınan .m kodunun kendisi.",
       "Durum geçişleri Stateflow'da; 34 830 vektörle doğrulandı.",
       "Yeni model 7 senaryoda eski modelle birebir aynı."]


def s_sum(t, T):
    im, d = base("Sunumda", "Bir dakikada anlatım")
    y = 260
    for i, s in enumerate(SUM):
        a = ease((t - 0.4 - 0.9 * i) / 0.5)
        d.ellipse((96, y + 12, 124, y + 40), fill=mix(BG, ACC, a))
        d.text((110, y + 26), str(i + 1), font=F(SANSB, 20), fill=mix(BG, (255, 255, 255), a), anchor="mm")
        d.text((150, y), s, font=F(SANS, 40), fill=mix(BG, FG, a))
        y += 110
    return im


SCENES = [(s_title, 4.0), (s_build, 1.0 + STEP_T * len(STEPS) + 1.5), (s_real, REAL_T * len(REAL) + 0.5),
          (s_tests, 6.5), (s_pipe, 10.5), (s_sum, 7.0)]


def main():
    listing = []
    prev_h, n_uniq = None, 0
    total = 0
    for fn, dur in SCENES:
        nf = int(round(dur * FPS))
        for j in range(nf):
            t = j / FPS
            im = fn(t, dur)
            # sahne geçişi: ilk 8 karede arka plandan belir
            if j < 8:
                im = Image.blend(Image.new("RGB", (W, H), BG), im, (j + 1) / 8)
            h = hashlib.md5(im.tobytes()).hexdigest()
            if h == prev_h:
                listing[-1][1] += 1
            else:
                name = f"f{n_uniq:05d}.jpg"
                im.save(OUT / name, quality=92)
                listing.append([name, 1])
                prev_h, n_uniq = h, n_uniq + 1
            total += 1
    with open(OUT / "list.txt", "w") as f:
        for name, r in listing:
            f.write(f"{name} {r}\n")
    print(f"frames: {total} ({total / FPS:.1f} s), unique: {n_uniq}")


if __name__ == "__main__":
    main()
