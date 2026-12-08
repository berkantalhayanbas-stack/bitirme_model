# Simulink: modeli elle, temiz kurma (usta-çırak) — 2026-12-05

Hedef: Projedeki modeli (`simulink/bms_twin_ekf.slx`, `build_bms_model.m` betikle düz kuruyor, ~70 blok) kullanıcı **kendi eliyle**, derli toplu ve göze hoş bir sürüm olarak yeniden kurar. Simulink'i bunu yaparken öğrenir.
Usta (Claude) her seferinde bir iş verir, yeni aleti o işin içinde anlatır, hazır model vermez; çırak kurar, ekran görüntüsü / hata atar, birlikte düzeltilir.
Föy: EE454 "Introduction to Simulink for MBD" (`Downloads/Simulink.zip`, 103 slayt + `EE454_Simulink_Intro_F26_R2024a.slx`). Başvuru kaynağı; işe gereken slayt gösterilir, föyün sırasına bağlı kalınmaz.

## Kararlar
- Yeni model: `C:\bitirme\simulink_ogren\bms_v2.slx` (eski model ve testler `C:\bitirme\simulink` içinde dokunulmadan durur).
- Parametreler tek kaynaktan: Model Workspace (MATLAB Code) içinde `addpath('C:\bitirme\simulink'); P = bms_param_struct();` → bloklarda `P.Q_Ah`, `P.r0` ...
- Solver: Fixed-step, discrete, adım `P.Ts` = 0.1 s (ECU 10 Hz). Föy 0.01 kullanır; slayt 12'ye göre adım uygulamaya göre seçilir.
- Yukarıdan aşağı kurulum: önce üst seviye iskelet (4 boş, renkli Subsystem), sonra içleri doldurulur.
- Battery pack **gerçek bloklarla** kurulur (öğrenmenin özü); referans için eski `battery_twin.m` bir MATLAB Function bloğunda yanına konur, fark Scope'ta izlenir (mV altı olmalı).
- Büyük BMS algoritmaları (EKF, termal gözlemci, CAN alımı) ilk sürümde mevcut `.m` dosyalarını çağıran MATLAB Function blokları; karar mantığının durum geçişleri Stateflow (Ψ hesabı MATLAB Function'da kalabilir; 6250 vektörü geçmesi şart).
- Loglama: 40 To Workspace bloğu yerine sinyal loglama (signal logging); ölçümler tek Bus.

## İş listesi
| İş | Ne kurulacak | Öğrenilen alet (föy slaytı) |
|---|---|---|
| 1 | Boş model, solver, Model Workspace'te `P`, üst seviye 4 boş Subsystem, renkler, adlar | Başlarken (4-13), Değişkenler (47-52), Subsystem (59-64) |
| 2 | Battery pack içi: Coulomb sayımı SOC | Constant, Gain, Discrete-Time Integrator, Scope (31, 20, 68-74) |
| 3 | OCV tablosu + R0 → hücre gerilimi | 1-D Lookup Table, Sum/Product (41) |
| 4 | İki RC dalı (ZOH kesin ayrıklaştırma) | Unit Delay geri besleme (20, 74) |
| 5 | Sıcaklığa bağlı dirençler + 2 düğüm termal | Fcn / Math Function, alt Subsystem (66) |
| 6 | Paket: Ns, Np, zayıf grup; referansla karşılaştırma | MATLAB Function (27), fark Scope'u |
| 7 | Driver & scenario: sürüş çevrimi, T_amb, akım sınırlayıcı | From Workspace / From File (97-100), Saturation |
| 8 | Sensors & CAN: gürültü, bias, kuantalama, arıza enjeksiyonu | Random Number, Quantizer, Bus |
| 9 | BMS: CAN alımı, teşhis, EKF, termal gözlemci | MATLAB Function, Bus Selector |
| 10 | Karar: NORMAL/DERATE/LIMP/SAFE | Stateflow (75-91), Unit Delay ile kapalı çevrim |
| 11 | Dashboard (Gauge SOC, Lamp durum), Area, mask | Dashboard (19, 34-39), Mask |
| 12 | Güvence testleri (aşağıda) | `sim`, test betikleri |

## Güvence kuralı
Eski model, yenisi aynı testleri geçene kadar yerinde kalır (tez sonuçları ona dayanıyor):
- Python ikiziyle karşılaştırma (`run_and_compare`, `twin_reference.csv`; V_pack farkı mV altı),
- karar mantığı 6250 vektör (`test_decision`, `decision_vectors.csv`),
- CAN izleyicisi 3119 olay (`test_can_monitor`, `can_monitor_vectors.csv`).
Geçince tezde model şekli yenisiyle değiştirilir.

## İlerleme
- 2026-12-05: Plan usta-çırak düzenine çevrildi (önceki "8 ayrı öğrenme modeli" planı bırakıldı; doğrudan yeni modeli kurarak öğrenme). İş 1 verildi, çırak kuruyor.
- 2026-12-05: **İş 1 bitti.** `bms_v2.slx` kuruldu: solver P.Ts, Model Workspace'te `P`, 4 Subsystem (adlar "Driver - Scenario", "Battery Pack", "Sensors - CAN", "BMS"). Adım hesabı doğru (6000). "contains no blocks or all blocks are virtual" hatası beklenen (içler yalnız In→Out). Renkler rol düzenine (turuncu/mavi/gri/yeşil) çevrilecek. İş 2 verildi.
- 2026-12-05: **İş 2 bitti.** Driver içinde Constant 58.2 → I_dem; Battery Pack içinde Gain 1/P.Np (hat adı i_cell) → Gain -1/(3600*P.Q_Ah) → DT Integrator (Forward Euler, P.soc0, limit 0-1) → SOC. Sonuç 600 s'de 0,633 (doğru). Takıldığı yer: Ctrl+sürükle blok üstünde kopya üretti (dal yerine); Scope girişinden hatta sürükleyerek çözüldü. İş 3 (OCV tablosu + R0 → V_pack) verildi.
- 2026-12-05: **İş 3 kuruldu** (OCV 1-D Lookup Table, Gain P.r0, Sum +-, Gain P.Ns → V_pack). V_pack ~73,9 → ~70,8 V görüldü. Takıldığı yerler: Scope'a dal çekme (Viewer ile çözdü, geçerli), bağlantı koptu/port adı eksikti (düzeltti). Kullanıcı tercihi: her iş önce şemayla anlatılsın. Kalan: Scope Layout 2 satır + I=0 denemesi (76,3 V düz), sonra İş 4 (2-RC).
- 2026-12-05: **İş 3 bitti** (V_pack 73,8 → 70,8 V, 540 s'de OCV tablo köşesi görüldü; ayrı viewer'larla çözdü). **İş 4 verildi:** 2-RC, her dal Unit Delay döngüsü (Gain b = r(1-a), a = exp(-Ts/(r c)); Sum çıkışı = yeni v, v_cell bunu kullanır, battery_twin.m ile aynı sıra), v_cell Sum'ı `+---`, Driver'da Step 58.2 → 0 @300 s. Sıcaklık çarpanları f_1/f_2 İş 5'e kaldı (25 °C'de 1).
- Usta notu (İş 6 için): `battery_twin.m` OCV'yi güncelleme ÖNCESİ SOC'yle hesaplar, SOC çıkışını güncelleme SONRASI verir. Forward Euler integratör çıkışı = güncelleme öncesi; karşılaştırmada SOC çıkışı 1 adım kayık görünür, V_pack birebir olmalı.
- 2026-12-05: **Yön değişti.** İş 4 (2-RC döngüsü) kafa karıştırdı; kullanıcı öğrenmeyi EE454 föyünün kendi sırasıyla yapmak istiyor (Bölüm 1 → 9). `bms_v2.slx`'in temiz tasarımını Claude yapacak (İş 1-3'ü kullanıcı elle kurmuştu, o model korunur). Sıradaki: föy Bölüm 1 (slayt 4-13).
- 2026-12-05: **Claude tasarımı, aşama 1 bitti.** `simulink_ogren/build_bms_v2.m` modeli kurar, `check_bms_v2.m` doğrular. Driver - Scenario (From Workspace drive_ts, T_amb, Ru_factor) + Battery Pack gerçek bloklarla: maskeli "cell" alt sistemi (Coulomb, OCV tablosu, R0(SOC,T) Fcn, 2 maskeli RC dalı a(T)/b(T) + Unit Delay), aynı alt sistem zayıf grup için (kR, kQ), 2 düğümlü termal, paket seçimi (Weak_on switch). Alanlar rol renginin açık tonu, içerik önizlemesi kapalı, sinyal loglama (logsout). Sonuç: battery_twin.m'ye göre V_pack 3e-11 mV, Python ikizine göre 0,000 mV (24940 adım) → PASS. Kullanıcının elle kurduğu model `bms_v2_elle.slx` olarak saklandı. Sıradaki: aşama 2 Sensors - CAN, aşama 3 BMS + Stateflow karar + 6250/3119 testleri; Battery Pack'in "Pack" alanı kalabalık, ayrı alt sisteme alınabilir.
- 2026-12-05: **bms_v2 tamamlandı (Claude kurdu, kullanıcı föyden ayrı öğreniyor).** `build_bms_v2.m` tüm modeli kurar: Driver - Scenario (sürüş çevrimi + inverter akım sınırlayıcı), Battery Pack (gerçek bloklar; hücre alt sistemi maskeli kR/kQ/kT, RC dalları, 2 düğümlü termal, seri dizi), Sensors - CAN (gürültü, ofset, arıza enjeksiyonu, CAN çözünürlüğü, bus), BMS (6 numaralı adım: CAN Rx, teşhis, EKF, termal gözlemci, R_int + SOH, karar; Goto/From), kapalı çevrim Unit Delay (CAN 0x201), izleme Scope'ları. Karar: MATLAB Function (`decision_core.m`, decision_logic.m'den otomatik üretilir, + want/hard) + **Stateflow "Operating mode"** (durum geçişleri). Her seviyede İngilizce açıklama notu. Doğrulama: `check_bms_v2` (ikiz birebir), `test_chart_vectors` (34 830 vektör, 0 fark), `compare_old_new` (7 senaryoda eski modelle 12 sinyal birebir). Sunum rehberi `simulink_ogren/MODEL_REHBERI.md`, resimler `simulink_ogren/figures/`. Not: ilk kontrolde Stateflow lisansı yanlış okunmuştu, lisans var.
- 2026-12-08: **Şekiller tez yazı tipinde (LM Roman 10).** `build_bms_v2` model varsayılan fontlarını + Stateflow chart fontunu LM Roman 10 yapar (bloklar/çizgiler/notlar 'auto' ile bunu izler). Simulink ve Edge, Windows'a kullanıcı fontu olarak kurulan OTF'yi doğrudan çizemiyor; `export_bms_v2_figures.m` SVG verir, `make_lm_figures.py` fontu değiştirir (punto fontTools ile Simulink'in ayırdığı genişliğe uydurulur), fontu base64 @font-face olarak gömüp Edge başsız modla vektör PDF (LMRoman10-Regular gömülü, Type 3) ve 300 dpi PNG üretir. Çıktı `simulink_ogren/figures/*.svg|pdf|png` (10 şekil). Doğrulamalar yeniden geçti.
- 2026-12-08: **Şekil kusurları düzeltildi.** Battery Pack, hücre ve termal alt sistemlerde geri beslemeler Goto/From'a çevrildi (alan başlıklarının üstünden hat geçmiyor). Üst seviyede T_amb Goto/From ile taşınıyor. Sensors'ta toplayıcılar dikdörtgen yapıldı. BMS'te Ts_prev/T_anom çakışması giderildi. `export_bms_v2_figures` yalnız baskı kopyasında (model kaydedilmez) loglama simgelerini kapatır, maskeleri kaldırır (ok simgesi) ve port adıyla aynı 127 hat etiketini gizler. Üç doğrulama yeniden geçti.
