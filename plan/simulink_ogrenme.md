# Simulink öğrenme planı (2026-12-04)

Hedef: Simulink'i sıfırdan öğrenmek, sonra projedeki modeli (`simulink/bms_twin_ekf.slx`, `build_bms_model.m` betikle kuruyor) elle, derli toplu ve göze hoş bir sürüm olarak yeniden kurmak.
Kaynak: EE454 "Introduction to Simulink for MBD" ders malzemesi (`Downloads/Simulink.zip`: 103 slaytlık sunum, intro `.slx` modelleri, Excel / `.mat` test verisi, APA ders modelleri).
Parametreler: `simulink/bms_param_struct.m` (ECU'daki `bms_config.h` ve Python ikiziyle aynı). Mevcut model cevap anahtarı olarak kenarda durur.

## Yol haritası

| Seviye | Ne kurulacak | Ders bölümü | Süre |
|---|---|---|---|
| 1 | Akımdan SOC hesabı (Coulomb sayımı) | 1 Başlangıç, 4 Değişkenler, 7 Scope | 1-2 sa |
| 2 | OCV tablosu (1-D Lookup Table) + iç direnç R0 → uç gerilimi | 2 Blok kütüphanesi | 1-2 sa |
| 3 | İki RC dalı → 2-RC hücre | 2 Discrete | 2-3 sa |
| 4 | Hücre Subsystem, 19S12P paket | 6 Subsystem | 2 sa |
| 5 | İki düğümlü termal model (çekirdek-yüzey) | 6 Subsystem | 2 sa |
| 6 | Sürüş çevrimi dosyadan (From File) | 9 Test verisi | 1 sa |
| 7 | NORMAL/DERATE/LIMP/SAFE kararı Stateflow ile | 8 Stateflow | 3-4 sa |
| 8 | EKF ile SOC kestirimi (MATLAB Function) | 2 User-Defined Functions | 4-6 sa |

Öğrenme toplamı ~16-22 saat (günde 2 saatle 1,5-2 hafta). Temiz sürüm bunun üstüne ~10-15 saat.

## Seviye 1: SOC hesabı (anlatıldı, kullanıcı kuracak)
1. MATLAB'da `simulink` → Blank Model.
2. Modeling → Model Settings → Solver: Type Fixed-step, Solver discrete, Fixed-step size `0.1`. Stop time `3600`.
3. Model Explorer → Model Workspace: `Q = 4.85; Ts = 0.1; I = 4.85; SOC0 = 1;`
4. Constant (`I`) → Gain (`-1/(3600*Q)`) → Discrete-Time Integrator (Sample time `Ts`, Initial condition `SOC0`) → Scope.
5. Beklenen: 1C'de SOC 1 saatte 1 → 0 düz iner; `I = 2.425` (0,5C) ile 1 saatte 0,5'e.
6. Alıştırma: Integrator'da "Limit output" ile SOC'yi 0-1 aralığında tut.

Formüller: dSOC/dt = -I / (3600·Q); ayrık SOC[k+1] = SOC[k] - I·Ts / (3600·Q); C-oranı = I / Q; adım sayısı = süre / adım boyu.

Sıradaki: kullanıcı Seviye 1'i kurup Scope sonucunu gönderir → 2. adım (diyagram), sonra seviye 2.

## Temiz sürümün hedef yapısı
Üst seviyede birkaç kutu: Driver & Scenario → Battery Pack (plant) → Sensors & CAN → BMS (Estimation, Diagnostics, Decision/Stateflow) → I_allow geri besleme (Current limit); Logging / Dashboard.
- Her kutu Subsystem; rol renkleri (plant mavi, sensör gri, BMS yeşil, senaryo turuncu), Area etiketleri.
- Ölçümler tek Bus ("Measurements").
- Battery Pack'e Mask (Ns, Np, Q, R0 ...); parametreler tek yerde (`bms_param_struct.m` ya da Data Dictionary).
- Dashboard blokları (Lamp: durum, Gauge: SOC) modelin içinde.
- Karar mantığı Stateflow durum makinesi.

## Güvence kuralı
Eski model, yenisi aynı testleri geçene kadar yerinde kalır (tez sonuçları ona dayanıyor):
- Python ikiziyle karşılaştırma (`run_and_compare`, `twin_reference.csv`; V_pack farkı mV altı),
- karar mantığı 6250 vektör (`test_decision`, `decision_vectors.csv`),
- CAN izleyicisi 3119 olay (`test_can_monitor`, `can_monitor_vectors.csv`).
Geçince tezde model şekli yenisiyle değiştirilir.
