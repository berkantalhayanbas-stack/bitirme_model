# bms_v2: model rehberi (sunum için)

Bu model, eski düz modelin (`C:\bitirme\simulink\bms_twin_ekf.slx`) düzenli ve açıklamalı sürümüdür. Eski model ~70 bloğu tek bir seviyede tutuyordu; bu modelde aynı hesap dört renkli alt sisteme ayrıldı. Her seviyede beyaz bir not kutusu "burada ne oluyor" sorusunu (İngilizce, tez dili) cevaplıyor.

Resimler `figures/` klasöründe; slayta doğrudan konabilir.

## 1. Büyük resim (figures/0_top_level.png)

```
Driver - Scenario  ->  Battery Pack  ->  Sensors - CAN  ->  BMS
   (turuncu)            (mavi)             (gri)            (yeşil)
        ^                                                     |
        +------------- CAN 0x201 (1 adım gecikme) <-----------+
```

| Renk | Rol | Sunumda söylenecek |
|---|---|---|
| Turuncu | Sürücü + inverter | Sürücü akım ister, inverter BMS'in izin verdiği sınırla kırpar. |
| Mavi | Gerçek batarya (truth) | "Gerçek dünya". BMS bunu doğrudan göremez. |
| Gri | Ölçüm + CAN | EMU kartının ölçtüğü ve CAN'dan gönderdiği: gürültü, ofset, çözünürlük, arıza. |
| Yeşil | BMS (ECU yazılımı) | STM32'ye C olarak taşınan algoritmaların aynısı. |

**Kapalı çevrim (closed loop):** BMS izin verilen akımı (I_allow) hesaplar. Bu değer bir adım (0,1 s) sonra sürücüye ulaşır, çünkü gerçekte CAN mesajı 0x201 ile gider. Unit Delay bloğu bu gecikmeyi modelliyor.

**İzleme alanı (Monitoring):** İki Scope, gerçek SOC ile EKF tahminini ve gerçek çekirdek sıcaklığı ile gözlemci tahminini yan yana çizer. Sunumda "BMS görmediği şeyi ne kadar iyi tahmin ediyor" sorusunun cevabı buradan gösterilir.

**BMS state** göstergesi: 1 NORMAL, 2 DERATE, 3 LIMP, 4 SAFE.

## 2. Driver - Scenario (figures/1_driver.png)

- **Drive cycle:** Kayıtlı sürüş çevriminin akım profili (`drive_ts`, 10 Hz). + deşarj, − şarj (rejeneratif fren).
- **Current limiter:** `current_limiter.m`. İstenen akımı BMS'in deşarj/şarj sınırına kırpar.
- **Environment:** Ortam sıcaklığı `T_amb` ve soğutma arıza çarpanı `Ru_factor` (1 = normal, 4 = fan arızası).

## 3. Battery Pack: gerçek bloklarla fizik (figures/2_*.png)

Öğrenmenin özü bu kısım. MATLAB Function yok; her denklem blokla kurulu.

### Hücre (Average cell / Weak group), figures/2a_cell.png
2-RC Thevenin eşdeğer devresi:

    v_cell = OCV(SOC) − R0·i − v1 − v2

- **Coulomb counting:** SOC[k+1] = SOC[k] − i·Ts / (3600·Q). Bunu Discrete-Time Integrator (Forward Euler) yapar.
- **OCV(SOC):** 1-D Lookup Table (23 noktalı tablo, `P.ocv_tab`).
- **R0(SOC,T):** Sıcaklıkla (Arrhenius) ve düşük SOC'de artan iç direnç (Fcn bloğu).
- **RC dalları:** Difüzyon/polarizasyon gerilimleri. RC1 hızlı (τ ≈ 10 s), RC2 yavaş (τ ≈ 180 s).

Aynı hücre alt sistemi iki kez kullanılıyor. Fark, maskedeki ölçeklerden geliyor:
- **Average cell:** 19 grubun tipik hücresi.
- **Weak group:** Zayıf bir seri grup. Direnci ×1,2, kapasitesi ×0,9. RC zaman sabitleri aynı kalıyor (`kT`).

### RC dalı, figures/2b_rc_branch.png
Kesin (ZOH) ayrıklaştırma:

    v[k] = a·v[k−1] + b·i[k],   a = exp(−Ts/(R·C)),   b = R·(1 − a)

- **Unit Delay**, "bir önceki adımın değeri" demektir. Döngüyü bu blok mümkün kılıyor.
- a ve b sıcaklıkla değişiyor, çünkü R(T) sıcaklığa bağlı. Bu yüzden hazır bir transfer fonksiyonu bloğu değil, açık bir döngü kullanıldı.

### Termal model, figures/2c_thermal.png
Model iki düğümlü: çekirdek (core) ve yüzey (surface).

    ısı q = i·(OCV − v)   (Bernardi, tersinmez kısım)
    çekirdek  <-R_c->  yüzey  <-R_u·Ru_factor->  ortam

- Sıcaklık hücreye geri besleniyor: ısınan hücrenin direnci düşer.
- `T_core_k` adım başındaki değerdir ve hücreye gider. Dışarı raporlanan T_core ve T_surf ise güncellenmiş değerlerdir. Python ikiziyle aynı sıra izleniyor.

### Seri dizi, figures/2d_series_string.png
- Paket 19S12P'dir: 19 seri grup, her grupta 12 paralel hücre.
- **Weak_on = 0:** V_pack = 19·v_cell.
- **Weak_on = 1:** V_pack = 18·v_cell + v_weak. V_min/V_max zayıf grubu gösterir. BMS'in hücre koruması bu sinyallere bakar.

## 4. Sensors - CAN (figures/3_sensors_can.png)

Her ölçüm için zincir şöyle:

    gerçek değer + Gauss gürültü (+ akım ofseti) -> arıza enjeksiyonu -> CAN çözünürlüğüne yuvarlama

- **0x101:** V_pack, I_pack, T_surf (0,1 V / 0,1 A / 0,1 °C). **0x102:** V_min, V_max (1 mV).
- **Fault_mode:** 1 gerilim sıçraması, 2 donmuş akım, 3 kopuk NTC, 4 donmuş sıcaklık, 5 akım ofseti.
- Çıkış tek bir **Bus** olarak gider: `can`. BMS yalnız bunu görür.

## 5. BMS: ECU yazılımı (figures/4_bms.png)

Numaralı 6 adım, her 0,1 s'de bu sırayla çalışır. Adımlar arası sinyaller Goto/From etiketleriyle (`[meas]`, `[SOC_est]` ...) taşınır, bu yüzden çizgi karmaşası yok.

| # | Blok | .m dosyası (STM32'de C karşılığı) | Ne yapar |
|---|---|---|---|
| 1 | CAN Rx | `can_rx.m` (bms_can.c) | CRC, alive counter, zaman aşımı. Kayıpta son geçerli değeri tutar. 500 ms kesinti olursa CAN_ok = 0. |
| 2 | Sensor diag | `sensor_diag.m` | Akım ve sıcaklık makullük kontrolü: T_valid, I_valid. |
| 3 | EKF | `ekf_soc.m` | 5 durumlu genişletilmiş Kalman filtresi: SOC, v1, v2, akım ofseti, R0 ölçeği k_R. |
| 4 | Thermal observer | `thermal_observer.m` | Ölçülemeyen çekirdek sıcaklığını tahmin eder, soğutma direncini kestirir, açıklanamayan ısıyı (termal anomali) yakalar. |
| 5 | R_int + SOH | `rint_estimator.m`, `soh_tree.m` | Çevrimiçi iç direnç kestirimi ve ML karar ağacıyla SOH. |
| 6 | Decision + Operating mode | `decision_logic.m` + **Stateflow** | Stres indeksi Ψ, izin verilen akım ve çalışma modu. |

### Stateflow: çalışma modu (figures/4a_operating_mode_stateflow.png)

Karar iki parçaya ayrıldı:
- **MATLAB Function (Decision):** Stres indeksini, akım sınırlarını ve istenen modu hesaplar. İstenen mod `want` (1-3), sert sınır `hard` olarak çıkar.
- **Stateflow chart (Operating mode):** Durum geçişlerinin sahibi.
  - **Sert sınır → SAFE**, kilitli. Sert sınırlar: T_core > 60 °C, hücre gerilimi 1 s boyunca sınır dışı, CAN kaybı.
  - **Sıkılaşma** (want > durum): anında. Üstteki oklar.
  - **Gevşeme** (want < durum): ancak art arda 10 s boyunca sürerse. Alttaki oklar; `n_ok` sayacı adımları sayar.

Simülasyon koşarken chart'ı açarsan aktif durum vurgulanır. Bu, sunumda canlı göstermek için iyi bir an.

## 6. Doğrulama (sunumda "nasıl emin oldun" sorusunun cevabı)

| Test | Betik | Sonuç |
|---|---|---|
| Blok batarya modeli = eski ikiz (battery_twin.m) ve Python ikizi | `check_bms_v2` | V_pack farkı 3·10⁻¹¹ mV, Python'a göre 0,000 mV (24 940 adım) |
| Stateflow durum makinesi = karar mantığı | `test_chart_vectors` | 34 830 birim test vektörü, 32 parça, 0 fark |
| Yeni model = eski model, 7 senaryo | `compare_old_new` | Açık çevrim, kapalı çevrim, sıcak gün + soğutma arızası, NTC kopması, CAN kaybı (SAFE), zayıf grup, yaşlı paket: 12 sinyalin hepsi birebir aynı |

Eski modele dayanan tez sonuçları bu yüzden yeni modelle de geçerli.

## 7. Kullanım

MATLAB'da:

    cd C:\bitirme\simulink_ogren
    build_bms_v2        % modeli sıfırdan kurar (bms_v2.slx)
    open_system('bms_v2')
    check_bms_v2        % ikiz doğrulaması
    test_chart_vectors  % Stateflow doğrulaması
    compare_old_new     % eski modelle 7 senaryo (~5 dk)
    export_bms_v2_figures  % tez şekilleri: figures/*.svg, *.pdf (vektör), *.png (300 dpi), LM Roman 10

Senaryo değiştirmek için iki yol var:
- **Elle:** Model Explorer → bms_v2 → Model Workspace kodunda `bms_init;` satırının altına `Dec_on = 1; T_amb = 35; Ru_factor = 4;` gibi satırlar ekle, sonra Reinitialize from Source.
- **Komutla:**

      in = Simulink.SimulationInput('bms_v2');
      in = in.setVariable('Dec_on', 1, 'Workspace', 'bms_v2');
      in = in.setVariable('Ru_factor', 4, 'Workspace', 'bms_v2');
      out = sim(in);   % sonuçlar out.logsout içinde (Simulation Data Inspector ile de açılır)

## 8. Olası sorular

- **Neden batarya bloklarla, BMS MATLAB Function ile?** Batarya fiziği blok diyagramında okunur ve öğreticidir. BMS algoritmaları ise STM32'ye taşınan .m dosyalarının kendisidir. Aynı kodu çağırmak, simülasyonla gömülü yazılımın ayrışmamasını garanti ediyor.
- **Neden Unit Delay?** Ayrık zamanda "önceki değer" demektir. Kapalı çevrimde (BMS → sürücü) ve RC dallarında cebirsel döngüyü (algebraic loop) önler.
- **Neden bus ve Goto/From?** 40 To Workspace bloğu yerine sinyal loglama, 70 çizgi yerine etiketler kullanıldı. Model okunur kaldı.
- **`decision_core.m` nedir?** `build_bms_v2`, `decision_logic.m`'den otomatik üretir. Kod aynıdır; yalnız Stateflow'a giden iki iç sinyali (`want`, `hard`) dışarı verir. Elle düzenlenmez.
- **Stateflow durumları neden renkli değil?** R2025b API'si durum başına renk vermiyor. Durum renkleri (yeşil/sarı/turuncu/kırmızı) gerekirse chart'ta elle boyanabilir (sağ tık → Format → Fill color). Betik yeniden koşunca bu boyama kaybolur.
