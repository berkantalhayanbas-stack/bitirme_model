# BMS durumlarını renkli göstermek: adım adım rehber

Hedef: NORMAL = yeşil, DERATE = sarı, LIMP = turuncu, SAFE = kırmızı.
Bu dört renk projede yalnız BMS durumları için ayrılmış (tez figürleriyle aynı kural).

## Önce bilmen gereken

**Stateflow tek bir durumun kutusunu ayrı renge boyamaya izin vermiyor** (R2025b dahil).
- Editörde **Format → Style** penceresi var. Ama orada seçtiğin renk, chart'taki **bütün** durumlara birlikte uygulanır.
- API'de de yalnız chart düzeyinde `StateColor` var. Durum nesnesinin renk özelliği yok (kontrol ettim).

Bu yüzden iki şey yapacağız:

| Yol | Ne verir | Sunumdaki etkisi |
|---|---|---|
| **A. Dashboard Lamp** (önerilen) | Simülasyon koşarken durumu yeşil/sarı/turuncu/kırmızı bir lambayla gösterir | En güçlü görsel: renk anında değişir |
| **B. Stateflow Style** | Tüm durum kutularına tek, sade bir renk | Chart'ı modelin geri kalanıyla uyumlu yapar |

Ek olarak, simülasyon koşarken Stateflow **aktif durumu kendisi vurgular** (mavi çerçeve). Lamba rengi söyler, chart da hangi kutuda olunduğunu gösterir. İkisi yan yana çok iyi durur.

## A. Dashboard Lamp ile durum lambası

Kuracağın düzen:

```
   BMS (yeşil blok)
   ┌──────────┐ state
   │          ├────────┬──────────►  [ BMS state ]  (mevcut Display, sayı gösterir)
   │          │        │
   └──────────┘        └ ─ ─ ─ ─ ►  ( ● )  Lamp     (yeni; kablo YOK, "bağlanır")
                                   1 yeşil  2 sarı  3 turuncu  4 kırmızı
```

> Dashboard blokları kabloyla bağlanmaz. Bir sinyal çizgisine "bağlanırlar" (connect). Bu yüzden şekilde kesikli çizdim.

### A1. Lambayı ekle
1. `bms_v2` modelini aç: MATLAB'da `open_system('C:\bitirme\simulink_ogren\bms_v2.slx')`.
2. En üst seviyede kal (Driver / Battery / Sensors / BMS bloklarının göründüğü yer).
3. Boş bir yere, **BMS state** göstergesinin altına çift tıkla. Hızlı ekleme kutusu açılır.
4. `Lamp` yaz ve listeden **Lamp (Simulink / Dashboard)** öğesini seç.
   - Alternatif: Library Browser → **Simulink → Dashboard → Lamp**, sürükle bırak.
5. Lambayı **BMS state** göstergesinin altına yerleştir.

### A2. Lambayı `state` sinyaline bağla
1. Lamba bloğuna **bir kez** tıkla, seçili olsun.
2. Bloğun üstünde **Connect** (zincir simgeli) düğmesi belirir. Ona tıkla.
   - Görmüyorsan: seçiliyken üst menüde **Lamp** sekmesi açılır, oradan **Connect**.
3. Model bağlanma moduna geçer. Diğer her şey soluklaşır.
4. **BMS bloğundan çıkan `state` çizgisine** tıkla. Bu, BMS state göstergesine giden çizgi.
5. Lambanın yanında küçük bir liste çıkar. Orada **state** sinyalinin kutusunu işaretle.
6. Sağ üstteki **X**'e (Done Connecting) tıklayarak bağlanma modundan çık.
   - Doğru bağlandıysa, lambayı seçtiğinde `state` çizgisi vurgulanır.

### A3. Renkleri ayarla
1. Lambaya **çift tıkla**. Block Parameters penceresi açılır.
2. **States** tablosunu bul. Her satır bir "değer → renk" eşlemesi.
3. Satır eklemek için **+** düğmesini kullan. Dört satır olacak:

   | Value | Color | Anlamı |
   |---|---|---|
   | 1 | yeşil | NORMAL |
   | 2 | sarı | DERATE |
   | 3 | turuncu | LIMP |
   | 4 | kırmızı | SAFE |

   - Rengi değiştirmek için satırdaki renk kutusuna tıkla ve paletten seç.
   - Tam aynı tonu istersen özel renkte RGB (0-255) gir. Tez figürlerine yakın tonlar:
     - yeşil (76, 175, 80)
     - sarı (250, 204, 46)
     - turuncu (245, 140, 38)
     - kırmızı (219, 61, 51)
4. **Default Color** değerini gri yap. Simülasyon başlamadan önce ve tanımsız bir değerde lamba gri görünür.
5. **OK** de.

### A4. Etiket ekle (isteğe bağlı ama sunumda faydalı)
1. Lambanın yanına boş yere çift tıkla ve hızlı ekleme kutusuna yazmadan doğrudan metin yaz. Bu bir **annotation** (not) olur.
2. Şunu yaz: `green NORMAL · yellow DERATE · orange LIMP · red SAFE`.

### A5. Renk değişimini canlı görmek: simülasyonu yavaşlat
Model 2494 saniyelik sürüşü birkaç saniyede bitiriyor. Lambanın rengini gözle takip edemezsin. Bunun için:
1. Üst menüde **Simulation** sekmesi → **Run** düğmesinin yanındaki ok → **Simulation Pacing**.
2. **Enable pacing to slow down simulation** kutusunu işaretle.
3. Kaydırıcıyı ayarla. Örneğin **50** yaparsan 1 gerçek saniyede 50 simülasyon saniyesi geçer; tüm sürüş ~50 s sürer.
4. **Run**.

Normal senaryoda lamba hep yeşil kalır, çünkü varsayılan senaryoda karar mekanizması kapalı (`Dec_on = 0`). Renk değişimini görmek için A6'ya geç.

### A6. Renklerin değiştiği bir senaryo seç
Model Explorer'da senaryo değişkenini değiştir:
1. **Modeling** sekmesi → **Model Explorer** (Ctrl+H).
2. Soldan **bms_v2 → Model Workspace** seç.
3. Sağdaki kod kutusunda `bms_init;` satırının **altına** şu satırlardan birini ekle:

   | Görmek istediğin | Ekle |
   |---|---|
   | yeşil → sarı (DERATE) | `Dec_on = 1; T_amb = 35; Ru_factor = 4;` |
   | yeşil → turuncu (LIMP) | `Dec_on = 1; Fault_mode = 3;` (1200. saniyede NTC kopar) |
   | yeşil → kırmızı (SAFE) | `Dec_on = 1; Can_mode = 1; Can_msg = 1; Can_t = 600; Can_dur = 1;` |

4. **Reinitialize from Source** düğmesine bas ve modeli çalıştır.
5. Bitince eklediğin satırı sil. Varsayılan senaryoya dönülür.

İpucu: Aynı anda **BMS → Operating mode** chart'ını da aç (BMS'e çift tıkla, sonra chart'a çift tıkla). Koşarken aktif durum mavi çerçeveyle vurgulanır. Lamba rengiyle chart'taki kutu birlikte değişir; sunumda en etkili görüntü bu.

## B. Stateflow chart'ının genel rengini değiştirmek (Style)

Tüm durum kutularını tek bir renge çevirir; örneğin BMS rolüne uyan açık yeşil.

1. BMS bloğuna çift tıkla, sonra **Operating mode** chart'ına çift tıkla.
2. Üst menüde **Format** sekmesi → **Style**. "Colors and Fonts" penceresi açılır.
3. Pencerede örnek bir chart çizimi var: durum, geçiş, etiket, arka plan.
4. **Örnek durum kutusuna** tıkla. Renk seçici açılır, rengi seç. Örneğin açık yeşil (229, 245, 229).
5. İstersen **arka plana** tıklayıp chart zemin rengini değiştir.
6. **Geçiş etiketlerine** tıklayıp yazı rengini koyu mavi bırak; okunurluk iyi kalır.
7. **OK**. Bütün durumlar seçtiğin renge döner.

Not: Durum kutularındaki hafif gradyan (geçişli gölge) kapatılamıyor; bu Stateflow'un kendi çizimi.

## Önemli: elle yaptığın değişikliği kaybetme

- Değişiklikleri **Ctrl+S** ile kaydet.
- Model `build_bms_v2` betiğiyle **sıfırdan kuruluyor**. Betiği yeniden çalıştırırsan elle eklediğin Lamp ve Style ayarları **silinir**.
- Kalıcı olsun istersen bana söyle: lambayı ve renkleri betiğe eklerim, her kurulumda kendiliğinden gelir.
- Elle denemeden önce yedek almak için: `copyfile('bms_v2.slx', 'bms_v2_yedek.slx')`.

## Sorun giderme

| Sorun | Çözüm |
|---|---|
| Connect düğmesi görünmüyor | Lambaya bir kez tıkla (çift değil). Hâlâ yoksa üst menüde Lamp sekmesine bak. |
| Çizgiye tıklayınca liste çıkmıyor | Çizginin tam üstüne tıkla; blok portuna değil. `state` çizgisi BMS'in 2. çıkışından çıkar. |
| Lamba hep gri | Bağlantı yok ya da Value'lar 1-4 değil. Lambayı seç: `state` çizgisi vurgulanmıyorsa A2'yi tekrarla. |
| Lamba hep yeşil | Normal; varsayılan senaryoda durum hep NORMAL. A6'daki bir senaryoyu seç. |
| Renk değişimi çok hızlı | A5'teki Simulation Pacing değerini düşür (örneğin 10). |
| Model Workspace değişikliği etkisiz | Kodu değiştirdikten sonra **Reinitialize from Source** düğmesine basmayı unutma. |
