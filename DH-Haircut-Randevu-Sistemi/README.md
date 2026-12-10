# D&H HAİRCUT

## Yerel uygulamayı başlatma

ZIP'i bir klasöre çıkartın. Çıkartılan klasörde `app.py` ve `index.html` doğrudan görünür. Python 3.10 veya üzeri kuruluysa terminali bu klasörde açıp:

```powershell
python app.py
```

çalıştırın. Terminalde yazan adresi (ör. `http://127.0.0.1:8000`) tarayıcıya yapıştırın. Sunucu terminalde açık kalır; durdurmak için `Ctrl+C` kullanın. Python Windows başlatıcısı varsa `py -3 app.py` komutu da kullanılabilir.

`Baslat.bat` Python'ı, bulamazsa Node.js 22.5 veya üzerini kullanır. Node.js ile elle başlatmak için:

```powershell
node --experimental-sqlite server.js
```

Randevular `dnhaircut.db` SQLite veritabanına kaydedilir. Sunucu yalnızca bu bilgisayarda (`127.0.0.1`) dinler; internete açmayın. 8000 portu doluysa bir sonraki boş portu seçer ve gerçek adresi terminale yazar. Yönetici paneline giriş, müşteri randevu ekranından ayrıdır.

## Yönetici girişi

- Kullanıcı adı: `yonetici@dhhaircut.local`
- Şifre: `DHhaircut2026!`

İlk çalıştırmada bu yönetici hesabı oluşturulur ve parola SQLite içinde PBKDF2 özetiyle saklanır. Parolayı ilk başlatmadan önce `DH_ADMIN_USER` ve `DH_ADMIN_PASSWORD` ortam değişkenleriyle belirleyebilirsiniz. Daha önce oluşturulmuş `dnhaircut.db` varsa varsayılan hesap yeniden yazılmaz.

Bu parola localhost demosu içindir. Uygulamayı gerçek işletmede internete açmadan önce yönetici parolasını, TLS'i, kullanıcı oturumlarını, yedeklemeyi ve güvenlik ayarlarını canlı dağıtıma uygun hale getirin.

## Randevu akışı

1. Hizmet seçimi
Ek hizmet olarak Yıkama ve Fön, Kaş Düzenleme ve Cilt Bakımı seçimi
2. Çalışan seçimi veya “Fark etmez”
3. Tarih ve müsait saat
4. Ad, soyad, telefon ve isteğe bağlı not

İsim alanları 2-40 karakter olmalı; harf, boşluk, kesme işareti ve kısa çizgi dışında karakter kabul edilmez. Telefon 05 ile başlayan tam 11 rakam olarak doğrulanır. Sunucu aynı çalışan için süre çakışmasını tekrar kontrol eder. Müşteri randevularını telefonuyla görüntüleyebilir ve iptal edebilir; yönetici talebi onaylar, reddeder veya tamamlandı olarak işaretler.

Yıkama ve Fön, Kaş Düzenleme ve Cilt Bakımı tıraş hizmetinin yanına ayrı eklenebilir; ek seçimler toplam ücret ve süreye dahil edilir. Çalışan seçiminde isimler gösterilir.

Hizmet ücretlerinin saç kesimi, sakal ve çocuk tıraşı örnekleri Malatya/Battalgazi'de yayımlanan 2026 fiyat haberindeki 300 TL, 200 TL ve 300 TL değerleriyle uyumludur. Diğer hizmetler demo fiyatıdır; işletmenin kendi tarifesini değiştirmek için `app.py` ve `server.js` içindeki `SERVICES` ve `ADDONS` listelerini güncelleyin. Haber: [Malatya'da saç-sakal tıraşı fiyatları](https://malatyasonsoz.com.tr/haber/28883658/malatyada-sac-sakal-tirasi-ne-kadar-oldu-iste-guncel-fiyatlar).

## Fotoğrafla yapay zekâ saç/sakal önerisi

Yönetici parolası veya OpenAI API anahtarı ZIP'e gömülmez. Görsel analizi ve fotoğraf düzenlemesini etkinleştirmek için OpenAI API anahtarını sunucu başlatılmadan önce ayarlayın:

```powershell
$env:OPENAI_API_KEY="kendi-api-anahtariniz"
python app.py
```

Node yedeğinde de aynı `OPENAI_API_KEY` değişkeni kullanılır. Anahtar sunucu tarafında kalır. Kullanıcı, fotoğraf yüklemeden önce gönderim için onay verir; fotoğraf sunucuda diske yazılmaz. Görsel API çağrısı ücretlendirilir ve hesapta GPT Image erişimi/kuruluş doğrulaması gerekebilir. Görseli model düzenleme aracıyla gönderen Responses API akışı ve GPT Image modeli [OpenAI görsel üretim kılavuzunda](https://developers.openai.com/api/docs/guides/tools-image-generation) açıklanır; fotoğrafı görsel girdi olarak kabul etme biçimi [görsel ve görme kılavuzundadır](https://developers.openai.com/api/docs/guides/images-vision?api-mode=responses).

Varsayılan modeller `gpt-5.5` ve `gpt-image-2.5-sunburst` olarak ayarlanmıştır. Değiştirmek isterseniz `OPENAI_VISION_MODEL` veya `OPENAI_IMAGE_MODEL` ortam değişkenini kullanın. AI ekranı anahtar yoksa bunu açıkça söyler.

## Kaynak yapısı

- `app.py`: Python standart kütüphanesiyle localhost HTTP sunucusu, SQLite, yönetici oturumu, rezervasyon doğrulama ve AI API bağlantısı
- `index.html`: mobil uyumlu müşteri randevu akışı, müşteri randevu arama, yönetici girişi/paneli ve AI fotoğraf ekranı
- `server.js`: Python bulunmayan Windows kurulumu için Node.js/SQLite yedeği
- `flutter_source/`: raporun Flutter/Firebase mobil kaynak projesi; ayrıca Flutter/Firebase ayarı gerekir

### Flutter kaynak projesi

Flutter ile çalışmak için terminali `flutter_source` klasöründe açın. Firebase proje ayarları ve kimlik bilgileri bu ZIP'e ekli değildir. Bu klasördeki README içinde Flutter/Firebase kurulum notları bulunur.





