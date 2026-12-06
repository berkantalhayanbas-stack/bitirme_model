# Yaşlanma / stres modeli: literatürle karşılaştırma (7 Aralık 2026)

Bizim model: `ml/07_stress_model.py` → `stress_model.{c,py,m}`; çevrim kaybı `A·(Σ S·ΔEFC)^z` (A = 2,855e-3, z = 0,503),
S(T, m, dod) = Millner tipi fizik × exp(r(T)) (Kirkaldy 2024 LG M50T, 12 koşul, LOCO %3,52); takvim kaybı
Schmalstieg 2014 (aynen); çevrimdışı `simulink/aging_model.m` rainflow, çevrimiçi (`bms_algo.c` Ψ_A) yarım çevrim kuralı.

Makaleler `makaleler/`: _1 Millner 2010, _5 Pelletier 2017 (taranmış görüntü, metni yok), _6 Kiefer 2026,
_7 Xu 2018, _8 Schmalstieg 2014. _2 Ananthraj, _3 Das & Kumar, _4 Xiong yaşlanma stres modeli içermiyor
(BMS genel bakışı, ML SOH incelemesi, gerçek BMS verisiyle SOH prognozu); karşılaştırmaya girmedi.

## 1. Model yapıları

| | Hücre | Çevrim birikimi | Takvim | T etkisi | SOC etkisi | DoD etkisi | C-rate | Çevrim sayımı |
|---|---|---|---|---|---|---|---|---|
| Millner 2010 | A123 LFP | L toplamı, (1−L) çarpanı (durum değişkeni) | 0,2·t/t_life, doğrusal | 10 °C'de ×2 (üstel) | exp(Ksoc(SOCavg−0,5)/0,25), monoton | exp((SOCdev−1)/Kex) | yok | yolculuk başına SOCdev (RMS) |
| Xu 2018 | LMO | 1 − α_sei·e^(−k_sei f_d) − (1−α_sei)e^(−f_d) (SEI iki evreli) | k_t·t (doğrusal) + SEI | Arrhenius, yalnız > 15 °C | exp(1,04(σ−0,5)), monoton | (k1·δ^k2 + k3)^−1 (LMO'ya özgü) | ihmal | rainflow |
| Schmalstieg 2014 | Sanyo UR18650E NMC, 2,05 Ah | β·√Q (Ah) | α·t^0,75, α = (7,543V − 23,75)·1e6·e^(−6976/T) | takvimde Arrhenius; **çevrim testleri yalnız 35 °C** | β'da (V̄ − 3,667)² → U şekli | β'da doğrusal ΔDOD | 1C sabit | ΔDOD + Q |
| Kiefer 2026 | NMC523/grafit, 20 hücre | taban × f(T)·f(SOC)·f(DOD)·f(C) (çarpımsal) | kuvvet yasası, Arrhenius LUT | LUT; **çevrimde en iyi 20 °C** | LUT; ~%85'e kadar artar, üstünde azalır | en etkili, en çok ×6 | çok küçük | rainflow benzeri makro/mikro (%2) |
| Pelletier 2017 (inceleme) | çoğu LFP | Wang 2011: Ah^0,55; Sarasketa: Ah^0,87 / Ah^0,65 | Sarasketa: exp(β1/T)·exp(β2·SOC)·t^0,5 | Arrhenius (Wang'da C-rate'le) | | DoD polinom / üstel | Wang'da var | koşul değişince Wenzl "yatay kaydırma" |
| **Bizim** | **LG M50T NMC811/Si-grafit** | **A·(Σ S·ΔEFC)^0,503** | **Schmalstieg (aynen)** | **fizik + kalıntı r(T)** | **düşük SOC'de Si terimi, yüksekte düz** | **exp((dod−1)/0,429)** | **yok** | **rainflow (çevrimdışı) / yarım çevrim (ECU)** |

## 2. Literatürle uyuşanlar
- **Takvim + çevrim süperpozisyonu:** Schmalstieg, Xu, Kiefer, Sarasketa ile aynı yapı.
- **Birikimin üssü:** bizim z = 0,503; Schmalstieg √Q (0,5) ile neredeyse aynı, Wang 0,55. Xu'nun SEI terimi de aynı
  amaca hizmet ediyor (başta hızlı kayıp). Sarasketa 0,65-0,87 daha doğrusal (LFP).
- **Değişen koşullar:** üssü stres ağırlıklı toplamın (Σ S·ΔEFC) dışına koymak, Pelletier'nin anlattığı Wenzl
  "yatay kaydırma" yöntemine eşdeğer: yeni koşulda eğri, o ana kadar birikmiş eşdeğer yükten devam ediyor.
  Millner'in "durum değişkeni" ilkesiyle de aynı (bkz. Markov notu: hasar artışı yalnız mevcut duruma ve anlık strese bağlı).
- **C-rate yok:** Xu ihmal ediyor, Kiefer "çok küçük" buluyor, Millner ve Schmalstieg'de yok. Bizim S'de de yok; Ψ_A'da
  akım yalnız hasarın birikme hızını belirliyor.
- **DoD:** aynı EFC'de dod 0,15 / 1,0 kayıp oranı bizde √(0,138) = 0,37; Schmalstieg β_cap (V̄ = 3,667 V) 0,28;
  Kiefer'de DOD en etkili etken (×6). Yön ve büyüklük tutarlı.
- **Çarpımsal stres etkenleri:** Kiefer ve Xu gibi.
- **Rainflow:** çevrimdışı modelde Xu ile aynı; ECU'daki yarım çevrim kuralı Kiefer'in mikro/makro ayrımına yakın.

## 3. Ayrışanlar (tezde açıkça yazılmalı)

### 3.1 Sıcakta çevrim stresi düşüyor (en önemli fark)
Bizim S (m 0,5, dod 1, 25 °C'ye göre): 30 °C 1,09; 35 °C 0,61; **40 °C 0,34**; 45 °C 0,35. Kayıp √S ile ölçeklendiği için
aynı EFC'de 40 °C çevrimi 25 °C'ninkinin **0,58 katı** kayıp veriyor. Literatürün tamamı ters yönde: Xu (15 °C üstünde
Arrhenius), Kiefer (çevrimde en iyi 20 °C, sıcakla artar), Millner (10 °C'de ×2), Kirkaldy (40 °C ≈ 25 °C veya biraz kötü).

Neden: kalibrasyon önce Schmalstieg takvim kaybını çıkarıyor, kalanı çevrime veriyor. Takvim terimi 40 °C'de 25 °C'nin
e^(6976·(1/298,15 − 1/313,15)) = **3,07 katı**. Bu yüzden 40 °C'de kalan "çevrim" payı küçülüyor
(`ml/stress_model_conditions.csv` S_obs: 85-100 % 40 °C'de 0,022, 25 °C'de 1,31; 70-85 % 0,096 / 0,362).
Fizik teriminin sıcak katsayısı alt sınıra (0) dayanmış (kh = 8e-21): veri negatif istiyor. Toplam kayıp veriye uyuyor
(LOCO %3,52), ama **takvim/çevrim ayrımı Kirkaldy verisinden tek başına belirlenemiyor**; ayrım başka bir hücreden
(Sanyo NMC) alınmış takvim katsayısına dayanıyor.

Etkisi: Ψ_A'nın çevrim payı sıcak pakette yaşlanma hızını düşük gösterir. Sıcağın zararı Ψ_T ve takvim payında görünür,
karar mekanizmasında bu yüzden açık kalmıyor; ama "çevrim stresi sıcakta azalır" fiziksel bir iddia olarak yazılmamalı.
Olası düzeltme (yeniden kalibrasyon, kullanıcı kararı): r(T)'yi 25 °C üstünde azalmayacak şekilde kısıtlamak ya da
takvim katsayısını Kirkaldy'nin dinlenme/RPT sürelerinden birlikte uydurmak.

### 3.2 Soğuk tarafta dışkestirim
Kirkaldy'nin "10 °C" koşullarında hücre gerçekte 15-18 °C'de (öz ısınma; `stress_model_conditions.csv` T sütunu).
Model 15 °C altını görmedi: 10 °C'de S 3,86 (kayıp ×1,96), 0 °C'de 16,6 (kayıp ×4,1) dışkestirim. Kiefer eksi
dereceleri LUT'la ölçüyor; bizde bu bölge "doğrulanmamış" diye işaretlenmeli.

### 3.3 Yüksek SOC'de çevrim
Schmalstieg (en iyi V̄ = 3,667 V, iki yana kare), Kiefer (~%85'e kadar artar) ve Xu (üstel) yüksek SOC'de çevrim
yaşlanmasını artırıyor. Bizde m 0,85 → S 0,79 (kayıp ×0,89): yüksek SOC etkisinin tamamı takvim payına (gerilimle
doğrusal) gitmiş, sebep 3.1 ile aynı ayrım. Toplam davranış Kirkaldy ile uyumlu (70-85 en iyi).

### 3.4 Düşük SOC
Bizde m 0,15 → S 9,8 (kayıp ×3,1), Si anot terimi; Kirkaldy'de 0-30 % en kötü koşul. Bu M50T'ye (SiOx) özgü ve
literatürden güçlü: LFP/LMO/Si'siz NMC modellerinde (Millner, Xu, Schmalstieg) yok. Kiefer de taban hız küçülünce
%20 SOC çevresinin önemlendiğini yazıyor. Doğru, hücreye özgü bir katkı.

### 3.5 Takvim katsayısı başka hücreden
Schmalstieg katsayıları Sanyo UR18650E (NMC, 2,05 Ah) için; M50T'ye aktarım varsayım. Kiefer 90 % SOC'de saklanan
hücrenin 70 %'tekinden kötü olmadığını buluyor; bizim gerilimle doğrusal takvim terimi 90 %'ı daha kötü sayıyor.
Sınırlama olarak yazılmalı.

### 3.6 Direnç artışı
Schmalstieg direnç artışını Q ile doğrusal buluyor (kapasite √Q). Bizde direnç kapasiteye bağlı:
1 + 1,31·(1 − SOH) (Kirkaldy 40 hücre, `veri/age_resistance.py`). Farklı ama veriye dayalı.

## 4. Sonuç
Yapı (takvim + çevrim, √ birikim, çarpımsal stres, C-rate yok, rainflow) literatürle tutarlı; düşük SOC Si terimi
hücreye özgü bir katkı. Asıl zayıflık takvim/çevrim ayrımı: sıcak ve yüksek SOC'nin zararı çevrimden takvime kaymış,
çevrim payının sıcaklık eğrisi literatüre ters. Tezde "toplam kayıp doğrulandı, payların ayrımı varsayıma dayalı" diye
belirtilmeli; düzeltmek yeniden kalibrasyon ve SIL/MC'nin yeniden koşulması demek (özellik dondurmasında karar kullanıcının).
