# Otomatik kod üretimi: kendin yap rehberi

Ders (Lecture 7a, slayt 17-20): model → Embedded Coder → C kodu → derle → karta yükle → SIL ile doğrula.
Senin projende C kodu elle yazıldı (`bms/common/bms_algo.c`). Bu rehberle aynı işi bir kez de
otomatik yapıp iki yolu karşılaştıracaksın.

```
 Stateflow chart  ──(Embedded Coder)──►  operating_mode.c / .h
 (bms_v2, model)                              │
        │                                     ▼
        └──── aynı 34 830 test vektörü ───►  SIL: üretilen C, modelle aynı durumu mu seçiyor?
                                              │
                                              ▼
                                  elle yazılan decision_step (bms_algo.c) ile kıyas
```

## 0. Kurulum (bir kez, senin yapman gerekiyor)

Lisans testi bu araçların lisansının olduğunu gösteriyor, ama bilgisayarda kurulu değiller.
Deneme sonucu: `Simulink Coder is required for code generation, however it has not been installed.`

1. MATLAB'ı aç. **Home** sekmesi → **Add-Ons** → **Get Add-Ons**.
2. Arama kutusuna sırayla yaz ve her birinde **Install**'a bas:
   - **MATLAB Coder** (diğer ikisinin ön koşulu)
   - **Simulink Coder**
   - **Embedded Coder**
   - İsteğe bağlı, dersin 7b kısmı için: **Simulink Test** ve **Simulink Coverage** (modelde MC/DC raporu)
3. Kurulum bitince MATLAB'ı kapatıp aç.
4. Kontrol: komut penceresine `ver` yaz. Listede **Embedded Coder** ve **Simulink Coder** görünmeli.

Not: Add-On Explorer kurulumda MathWorks hesabına giriş isteyebilir. O girişi sen yaparsın.

## 1. İlk deneme: tek bir Gain (5 dakika)

Amaç: araç zincirinin çalıştığını görmek. Derste slayt 18'deki örneğin aynısı.

1. Yeni boş model: `new_system('ilk_kod'); open_system('ilk_kod')`.
2. In1 → Gain (değer 2) → Out1 bağla.
3. **Modeling** → **Model Settings** (Ctrl+E):
   - **Solver**: Type = Fixed-step, Solver = discrete, Fixed-step size = 0.1
   - **Code Generation**: System target file = `ert.tlc` (Embedded Coder)
   - **Code Generation**: "Generate code only" kutusunu işaretle (derlemeyi biz yapmayacağız)
4. **Apps** sekmesi → **Embedded Coder** → **Build** (Ctrl+B).
5. Sağda **Code** paneli açılır. `ilk_kod.c` içinde `ilk_kod_step()` fonksiyonunu bul:
   `ilk_kod_Y.Out1 = 2.0 * ilk_kod_U.In1;` gibi bir satır görmelisin.

Gördüğün yapı her üretilen kodda aynı:
- `*_initialize()`: başlangıç değerleri (bizim `bms_init` gibi)
- `*_step()`: her 0,1 s bir kez çağrılır (bizim `bms_step` gibi)
- `*_U` girişler, `*_Y` çıkışlar, `*_DW` durum değişkenleri (bizim `struct` gibi)

Bu, `bms/common`'daki "durum struct + init + step" deseninin aynısı. Elle yazarken de bu deseni bilerek kullanmıştık.

## 2. Asıl deneme: Stateflow durum makinesinden C

1. `bms_v2.slx`'e dokunmadan kopyasını al:
   `copyfile('bms_v2.slx','bms_v2_kod.slx'); open_system('bms_v2_kod')`
2. **BMS** alt sistemine gir, **Operating mode** chart'ına sağ tıkla:
   **Block Parameters (Subsystem)** → **Treat as atomic unit** işaretle →
   **Code Generation** sekmesi → Function packaging = **Reusable function**, File name options = **Use function name**,
   Function name = `operating_mode`.
3. Model Settings'te 1. adımdaki gibi `ert.tlc` seç.
4. Chart'a sağ tıkla → **C/C++ Code** → **Build This Subsystem**.
5. Üretilen `operating_mode.c` dosyasını aç. Bul:
   - `switch` ya da `if` zinciriyle yazılmış dört durum (NORMAL, DERATE, LIMP, SAFE),
   - `n_ok` sayacı,
   - `[hard]` geçişinin en önce denendiği yer (öncelik 1).
6. Bunu `bms_algo.c` içindeki `decision_step`'in "durum + histerezis" bölümüyle yan yana koy.
   Aynı mantık, iki farklı yazım: biri senin elinden, biri araçtan.

## 3. SIL: üretilen kod doğru mu?

Dersteki SIL tanımı: "modelden C üret, aynı test senaryolarını C kodunda koştur".

1. `test_chart_vectors.m` zaten 34 830 vektörü chart'a veren bir düzenek kuruyor (`chart_harness`).
2. Düzenekte chart bloğunu seç → sağ tık → **Block Parameters** → **Simulation mode** = **Software-in-the-loop (SIL)**.
   (Bu seçenek chart bir "model reference" ise görünür; görünmezse chart'ı **Convert to Model Reference** ile ayrı modele çevir.)
3. Testi yeniden koştur. Simulink artık chart'ın kendisini değil, üretilen C kodunu çalıştırır.
4. Beklenen: yine 0 fark. Fark çıkarsa model ile kod ayrışmış demektir; bu, SIL'in yakalamak için var olduğu durum.

## 4. Sunumda nasıl anlatılır

- "BMS kodunu elle yazdım ve modelle eşdeğerliğini testlerle gösterdim (MIL ↔ SIL)."
- "Karar durum makinesinden Embedded Coder ile C de ürettim; üretilen kod aynı 34 830 vektörü geçti."
  (Bunu 3. adımı yaptıktan sonra söyle.)
- Elle yazmanın nedeni: STM32'de HAL kullanmadan, float32 ve sabit bellekle tam kontrol.
  Otomatik üretimin avantajı: model değişince kod da kendiliğinden değişir, iki kopya ayrışamaz.

## Takılırsan

| Sorun | Çözüm |
|---|---|
| `Simulink Coder is required...` | 0. adımdaki kurulum eksik. `ver` ile kontrol et. |
| `ert.tlc` listede yok | Embedded Coder kurulu değil. |
| Chart'ta "Build This Subsystem" yok | Önce **Treat as atomic unit** işaretle. |
| Kod `double` kullanıyor | Normal; model double. Hedefe göre `single` istersen sinyal tiplerini single yap. |
| SIL seçeneği görünmüyor | Chart'ı model reference'a çevir (2. madde, 3. adım). |
