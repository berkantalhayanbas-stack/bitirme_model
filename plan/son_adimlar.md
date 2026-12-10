# Son adımlar: tezgâhta senin yapacakların (2026-12-10)

Teslim: 31 Aralık 2026. Bu üç iş donanım istiyor, bu yüzden bulutta yapılamadı. Sıra önemli: 1 → 2 → 3.
Her adımın sonunda ne görmen gerektiği yazıyor; görmezsen sonucu (konsol çıktısı, fotoğraf) at, birlikte bakalım.

## Hazırlık (bir kez)
- [ ] Arduino IDE'deki Serial Monitor kapalı (COM10'u tutar). CubeIDE'de debug oturumu kapalı (ST-LINK'i tutar).
- [ ] Kablolama `bitirme/docs/bench_wiring.md` ile aynı. MCP2515 SI **D9**'da, D11 boş.
- [ ] CANH–CANL arası güç kapalıyken ~60 Ω.
- [ ] `git pull` ile iki depoyu da güncelle (bu PR'lar birleştikten sonra).

## 1. Dolu batarya butonu düzeltmesini tezgâhta dene (~20 dk)
8 Aralık düzeltmesi: A2 kısa basış artık yeni SOC'yi 0x301 cmd 0x02 ile ECU'ya bildiriyor. SIL'de k_R 1,52 → 1,01 oldu; kartta hiç denenmedi.

- [ ] Uno'ya `arduino/twin_emu/twin_emu.ino` yükle (Dosya > Aç, `sw_spi_cfg.h` içinde `TW_SW_SPI 1`).
- [ ] ECU'ya gösterim derlemesini yükle:
      `python tools/fw_build.py --app 4 --define BMS_SAFETY=1 --define BMS_OUTPUTS=1 --crc-ref --flash`
- [ ] Önce EMU, sonra ECU: `python tools/web/gateway.py COM9 --emu COM10` (panel açık olsun).
- [ ] Eski sağlık kaydını temizle (önceki denemelerde k_R 1,86'ya çıkmıştı). twin_emu seri: `c 5 0xA5A5` (NEW_PACK; akım < 1 A iken, yani park modunda: önce `m 3`).
- [ ] ECU'yu yeniden başlat (D3 NORMAL butonu ya da ST-LINK reset), 2-3 dk normal sürüş, panelde k_R ≈ 1,0 ve SOH %100 olduğunu not et.
- [ ] **A2 (sarı) butona kısa bas.** Beklenen:
  - LCD "DOLU+SARJ>DERATE", ECU ~1 s içinde DERATE.
  - Panelde SOC birkaç saniye içinde ~%88'e geçer (sıçramayı EKF değil SET_SOC komutu yapar).
  - **k_R 1,1'in altında kalır** (eskiden 1,5-1,9'a fırlıyordu), "Battery health" kartı %95'e düşmez.
- [ ] A2'ye tekrar bas (şarj biter), sonra D3 ile NORMAL'e dön.
- [ ] Sonucu `plan/yapilacaklar.md`'deki "Dolu batarya butonu" maddesine yaz (geçti / k_R değeri).
- [ ] Gösterimden sonra yine `c 5 0xA5A5` ile kaydı temizle.

## 2. can_replay testini güncel kodla koş (~30 dk)
Kayıtlı ölçümleri gerçek CAN hattından ECU'ya verip SIL referansıyla örnek örnek karşılaştırır (C14).
PC referansları güncel kodla uyumlu: `sil_ref.py --check` 10 Aralık'ta farksız geçti.
Köprü sketch'i artık twin_emu gibi yazılımla SPI kullanıyor (MOSI D9), yani **kablo değiştirmeden** bu Uno'da çalışır.

- [ ] Uno'ya `arduino/mcp2515_bridge/mcp2515_bridge.ino` yükle (twin_emu'nun yerine; test bitince twin_emu'yu geri yükle).
- [ ] ECU'ya düz derlemeyi yükle (BMS_SAFETY'siz; reset döngüsünde CRC'ye takılmasın): `python tools/fw_build.py --app 4 --flash`
- [ ] Kısa deneme: `python tools/pil_test/can_replay.py --port COM10 --n 3000`
- [ ] Tam koşu: `python tools/pil_test/can_replay.py --port COM10`
- [ ] Beklenen: her senaryo için durum ve neden farkı 0, SOC farkı ≤ 0,06 puan, sonunda PASS. Çıktının son 20 satırını sakla (tezde C14 için tek cümle yeter).
- [ ] Bitince: Uno'ya `twin_emu` geri, ECU'ya gösterim derlemesi geri (1. adımdaki komut).

## 3. Demo videosu (~1 saat)
Savunmada tezgâh çökerse yedek; ayrıca sunumda 30-60 sn'lik kesit gösterilebilir.

Çekim düzeni
- [ ] Karanlık ya da loş oda (LED çubuğu ve far parlaklığı görünsün), telefon sehpada, **pozlama ve odak kilitli** (ekrana uzun bas → AE/AF kilidi).
- [ ] Kadrajda: Nucleo, Uno + LCD, LED çubuğu, butonlar. Yanında ikinci kayıt olarak panelin ekran kaydı (Windows: Win+Alt+R).
- [ ] Sıcaklık: oda 20 °C'nin altındaysa paket soğuk başlar ve ECU DERATE'te kalır; önce D3 servis (paketi 25-35 °C'ye getirir).
- [ ] Soğutma arızası sahnesi için ECU'yu **önce yeniden başlat** (açılıştan 120 s sonra kestirim başlar).

Sahne sırası (her biri 20-60 sn; her basıştan sonra panel durumu değişene kadar bekle)
1. [ ] Açılış: ECU kontaktörü 1 s açık tutar (ofset kontrolü), sonra NORMAL, far tam parlak.
2. [ ] A2 kısa: dolu bataryaya hızlı şarj → DERATE (far kısılır).
3. [ ] A3: sıcaklık sensörü kopuk → LIMP (far düşük, LCD "SENSOR KOP>LIMP").
4. [ ] D4 kısa: ölçüm hattı kopuk → SAFE (kontaktör açılır, far söner). Tekrar bas, sonra D3 ile NORMAL.
5. [ ] D5: watchdog → ECU sıfırlanır, SAFE'te açılır. D3 ile NORMAL.
6. [ ] A2 uzun (≥ 1 s): soğutma arızası → ~1-2 dk içinde DERATE (bu sahneyi hızlandırarak kes).
7. [ ] D4 uzun: aşırı ısınma → anomali LIMP, 60 °C'de SAFE. Tekrar uzun basış soğutur.
8. [ ] Panelin "Technical details" görünümü: hangi kriterin gücü kıstığı.
- Seri komutla otomatik yapmak istersen: `python tools/demo_run.py tools/demo/modlar.txt` (kartı ve Uno'yu kendisi sürer; senaryolar `v 43` ile şiddeti sabitler).
- [ ] Kurgu: her sahneye 1 satır İngilizce altyazı ("Cooling fault → DERATE after 105 s"). Toplam 3-4 dk.
- [ ] Videoyu `results/` dışında sakla (büyük dosya git'e girmesin), sunum bilgisayarına ve USB'ye kopyala.

## Ek: teslimden önce
- [ ] Tezi Overleaf'te baştan sona oku (`tez/make_overleaf_zip.py`), danışman adının başına unvanını ekle (Prof. Dr. / Doç. Dr. / Dr. Öğr. Üyesi).
- [ ] Sunumu en az iki kez sesli prova et (hedef 15-18 dk), notlardaki muhtemel sorulara cevap hazırla.
