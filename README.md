# AgileHub Mobil

AgileHub çevik (Scrum / Kanban) proje takip portalının Flutter ile yazılmış mobil istemcisi. Kullanıcı üyesi olduğu projeleri, sprintleri ve görevleri telefondan takip eder: görev panosunda durum değiştirir, görev ekler ve düzenler, yorum yazar, sprint özetini ve burndown grafiğini görür.

BLM4587 dönem projesidir (2026–2027 Güz). Backend web projesiyle ortaktır: [`burcusoyugur/AgileHub`](https://github.com/burcusoyugur/AgileHub) (ASP.NET Core). Mobil uygulama oradaki `/api/...` uçlarına JWT ile bağlanır; web ve mobil aynı veritabanını kullandığı için birinde yapılan değişiklik diğerinde de görünür.

| Projelerim | Görev panosu | Görev detayı |
| --- | --- | --- |
| <img width="220" alt="Projelerim" src="https://github.com/user-attachments/assets/f1de2cce-3148-4940-bff1-0c30220112a3" /> | <img width="220" alt="Görev panosu" src="https://github.com/user-attachments/assets/27ed7a46-f363-4f45-9302-bc269c79a534" /> | <img width="220" alt="Görev detayı" src="https://github.com/user-attachments/assets/a6113617-1732-4978-be4b-69bbcb76048a" /> |
| **Görev formu** | **Görevlerim** | **Sprint özeti** |
| <img width="220" alt="Görev formu" src="https://github.com/user-attachments/assets/3ca2e46b-d0e3-4e85-88ec-401109556fde" /> | <img width="220" alt="Görevlerim" src="https://github.com/user-attachments/assets/0a2cf9e6-44dc-4805-8c5f-19077fdaa3f9" /> | <img width="220" alt="Sprint özeti" src="https://github.com/user-attachments/assets/6e0801ef-0785-4019-a78c-545ade40331c" /> |

Ekran görüntüleri Android emülatöründe (Pixel 7) alındı.

## Ekranlar

| # | Ekran | Ne yapılır | Kullandığı API ucu |
| --- | --- | --- | --- |
| 1 | Giriş / Kayıt | E-posta ve şifreyle giriş, yeni hesap açma. Oturum cihazda saklanır, süresi dolunca otomatik çıkış yapılır. | `POST /api/auth/login`, `POST /api/auth/register` |
| 2 | Projelerim | Üyesi olunan projeler; arama, aşağı çekip yenileme. App bar'da Görevlerim ve Çıkış. | `GET /api/projeler` |
| 3 | Proje detayı | Proje bilgileri, görev sayaçları, aktif sprint kartı, "Tüm görevler" ve sprint özetine geçiş. | `GET /api/projeler/{id}`, `GET /api/projeler/{projeId}/sprintler` |
| 4 | Sprintler | Projenin sprintleri; duruma göre filtre çipleri. | `GET /api/projeler/{projeId}/sprintler` |
| 5 | Görev panosu | Yapılacak – Yapılıyor – Test – Bitti sekmeleri; sekmede görev sayısı ve story point toplamı, app bar'da sprint seçici, görev kartından durum değiştirme. | `GET /api/sprintler/{id}/gorevler`, `PATCH /api/gorevler/{id}/durum` |
| 6 | Görev detayı ve yorumlar | Görevin bütün bilgileri, durum değiştirme, silme; yorum yazma ve kendi yorumunu silme. | `GET` / `DELETE /api/gorevler/{id}`, `GET` / `POST /api/gorevler/{gorevId}/yorumlar`, `DELETE /api/yorumlar/{id}` |
| 7 | Görev ekle / düzenle | Başlık, açıklama, öncelik, story point, durum, sprint ve atanan kişi (proje üyelerinden); doğrulamalar ve kaydedilmemiş değişiklik uyarısı. | `POST /api/projeler/{projeId}/gorevler`, `PUT /api/gorevler/{id}`, `PUT /api/gorevler/{id}/sprint`, `GET /api/projeler/{id}/uyeler` |
| 8 | Görevlerim | Bana atanan görevler, projeye göre gruplu; açık / duruma göre / hepsi, projeye göre daraltma. | `GET /api/gorevlerim` |
| 9 | Sprint özeti | İlerleme, story point ve görev kartları, kalan gün, duruma ve kişiye göre dağılım, burndown grafiği, sprint seçici. | `GET /api/sprintler/{id}/ozet`, `GET /api/sprintler/{id}/burndown` |
| + | Proje görevleri | Projenin bütün görevleri (backlog dahil); arama, durum, öncelik, atanan kişi ve backlog filtreleri. Süzme sunucuda yapılır. | `GET /api/projeler/{projeId}/gorevler?...` |

Bütün ekranlarda yükleniyor, boş ve hata durumları ortak bileşenlerle gösterilir. Hata mesajları Türkçedir; sunucuya ulaşılamazsa, zaman aşımında, `403` ve `404`'te ne yapılacağını söyleyen bir mesaj ve **Tekrar dene** düğmesi çıkar. Android'de sistem geri tuşu her ekranda üst bardaki ← ile aynı yere döner.

## Ekip

| Ad Soyad | GitHub |
| --- | --- |
| Gözde Sarı | [@gozdesari](https://github.com/gozdesari) |
| Şahyan Burcu Soyuğur | [@burcusoyugur](https://github.com/burcusoyugur) |
| Esra Meriç Topaktaş | [@esrameric](https://github.com/esrameric) |
| Erkim Berk Ünsal | [@erkimberk](https://github.com/erkimberk) |

### Kim hangi hafta ne yaptı

| Hafta | Tarih | Lider | İş ve yapan |
| --- | --- | --- | --- |
| 1 | 21–25 Eki | Gözde | Proje iskeleti, tema, yönlendirme, model sınıfları (Gözde) |
| 2 | 26 Eki – 1 Kas | Gözde | Giriş ekranı (Burcu), kayıt ekranı (Esra), JWT ile gerçek giriş ve API ayarı (Erkim), oturum yönetimi ve otomatik çıkış (Gözde) |
| 3 | 2–8 Kas | Esra | Projelerim (Esra), proje detayı (Erkim), sprint listesi (Gözde), API servis katmanı (Burcu) |
| 4 | 16–22 Kas | Esra | Projeler/Sprintler API uçları (Erkim, web deposunda), ekranların gerçek API'ye bağlanması (Gözde), hata ve yükleniyor durumları (Burcu), demo verisi (Esra); 1. gösterim |
| 5 | 23–29 Kas | Burcu | Durum sekmeleri (Gözde), görev kartları (Esra), durum güncelleme (Burcu), aktif sprint seçimi (Erkim) |
| 6 | 30 Kas – 6 Ara | Burcu | Görev detayı (Burcu), yorumlar API ucu ve ekranı (Erkim), görev ekleme/düzenleme formu (Esra), form doğrulama (Gözde) |
| 7 | 7–13 Ara | Erkim | Görevlerim (Esra), burndown grafiği (Burcu), sprint özeti (Gözde), görev filtreleme (Erkim) |
| 8 | 14–20 Ara | Erkim | Android görünüm testleri ve düzeltmeleri (Burcu), hata mesajları (Esra), küçük düzeltmeler: uygulama adı, ikon, `API_HOST` (Gözde), README (Erkim) |
| 9 | 21–23 Ara | Erkim | 2. gösterim (23 Aralık), son düzeltmeler (hep birlikte) |

9–15 Kasım vize haftası plana dahil değildir. Web tarafındaki iş dağılımı web deposunun README'sinde.

## Kullanılan teknolojiler

- Flutter 3.x (3.47 ile denendi), Dart 3, Material 3, yalnızca koyu tema (web'le aynı renkler)
- `go_router` (yönlendirme), `provider` (durum ve bağımlılıklar)
- `http` (API istekleri), `flutter_secure_storage` (oturum bilgisi)
- `fl_chart` (burndown grafiği)

## Platformlar

Uygulama Flutter ile **iOS ve Android** için yazıldı. Ekipte macOS bulunmadığından görünüm testleri **Android emülatöründe** (farklı ekran boyutları, en büyük yazı boyutu), otomatik testler ise Windows'ta yapıldı. iOS ayarları (`ios/Runner/Info.plist`, uygulama adı, ikon) güncel tutuldu ama **iOS'ta denenmedi**.

macOS'ta iOS simülatöründe çalıştırmak için (denenmemiş adımlar):

```
flutter pub get
cd ios && pod install && cd ..
open -a Simulator
flutter run -d <iPhone simülatörünün adı>
```

Simülatörün adı `flutter devices` ile görülür. iOS simülatörü bilgisayarın `localhost`'una doğrudan bağlanır, ek ayar gerekmez.

## Kurulum ve çalıştırma

**Gereksinimler:** Flutter SDK (3.x, Dart 3.13+), Android Studio ve bir Android emülatörü (ör. Pixel 7, API 34+). Gerçek API ile çalıştırmak için ayrıca web projesinin gereksinimleri (.NET SDK, SQL Server LocalDB).

**1. Depoyu klonlayın ve paketleri indirin**

```
git clone https://github.com/burcusoyugur/AgileHub-Mobil.git
cd AgileHub-Mobil
flutter pub get
```

**2. Uygulamayı çalıştırın**

```
flutter emulators --launch Pixel_7
flutter run
```

Varsayılan olarak uygulama **sahte modda** açılır: giriş ve ekranlardaki veriler örnek veridir, sunucu gerekmez.

**Demo hesap (sahte mod):** `admin@agilehub.local`, şifre olarak en az 6 karakterlik herhangi bir değer (ör. `demo123`). Diğer hesaplar için bkz. [Demo hesapları](#demo-hesapları).

## Sahte ve gerçek mod

Mod, `--dart-define` ile seçilir. Ekranlar veriyi her zaman servis arayüzlerinden (`ProjectService`, `SprintService`, `TaskService`, `CommentService`) alır; hangi servisin kullanılacağı `lib/main.dart`'ta belirlenir.

| Ayar | Varsayılan | Açıklama |
| --- | --- | --- |
| `USE_MOCK_AUTH` | `true` | `false` olunca giriş ve kayıt gerçek API'ye gider (`/api/auth/...`) |
| `USE_MOCK_DATA` | `true` | `false` olunca projeler, sprintler, görevler ve yorumlar gerçek API'den gelir |
| `API_HOST` | – | Sunucunun adresi (ör. bilgisayarın IP'si). Verilmezse Android emülatöründe `10.0.2.2`, diğerlerinde `localhost` |
| `API_PORT` | `5203` | Web API'nin çalıştığı port |

### Örnek veri (sahte mod)

Sahte modda veriler `lib/data/sample_data.dart`'tan gelir ve web'deki demo verisiyle aynıdır:

| Proje | Sprintler | Görevler |
| --- | --- | --- |
| AgileHub Mobil | Sprint 1–2 tamamlandı, **Sprint 3 aktif**, Sprint 4 planlanıyor | Aktif sprintte karışık durumlar, 2 backlog görevi |
| AgileHub Web | Sprint 1 tamamlandı, **Sprint 2 aktif**, "Raporlama denemesi" iptal edildi | Aktif sprintte karışık durumlar, 2 backlog görevi |
| Kütüphane Otomasyonu | Sprint yok (boş durumlar için) | Yalnızca backlog |

- Tarihler uygulamanın açıldığı güne göre hesaplanır: aktif sprintler her gün devam ediyor görünür (bugünden 5 gün önce başlar, 9 gün sonra biter).
- Sprintlerdeki story point toplamları görevlerden hesaplananla aynıdır; `test/sample_data_test.dart` bunu denetler.
- Örnek veriyi değiştirirken web'deki demo verisini de aynı şekilde güncelleyin.

### Gerçek API ile çalıştırma (emülatör)

1. Web projesini kendi README'sindeki adımlarla ayağa kaldırın. Geliştirme ortamında demo verisi ilk açılışta otomatik eklenir:
   ```
   dotnet run --launch-profile http
   ```
   Adres: `http://localhost:5203`.
2. Mobili iki ayarı da kapatarak çalıştırın:
   ```
   flutter run --dart-define=USE_MOCK_AUTH=false --dart-define=USE_MOCK_DATA=false
   ```

Burndown grafiğinin düzgün görünmesi için web veritabanını sıfırlamak gerekir (demo verisi ve görevlerin tamamlanma tarihleri yalnızca boş veritabanında eklenir); adımlar web README'sinde.

### Gerçek telefondan bağlanma

Telefon ve bilgisayar **aynı Wi-Fi ağında** olmalıdır.

1. Bilgisayarın IP adresini öğrenin (Windows'ta `ipconfig` → "IPv4 Address", ör. `192.168.1.20`).
2. Web'i bütün ağ arayüzlerinden erişilebilir çalıştırın:
   ```
   dotnet run --urls http://0.0.0.0:5203
   ```
   Windows Güvenlik Duvarı izin isterse "Özel ağlar" için izin verin.
3. Telefonu USB ile bağlayıp (Geliştirici seçenekleri → USB hata ayıklama açık) mobili IP adresiyle başlatın:
   ```
   flutter run --dart-define=USE_MOCK_AUTH=false --dart-define=USE_MOCK_DATA=false --dart-define=API_HOST=192.168.1.20
   ```

### Bağlantı adresleri

| Cihaz | Adres | Not |
| --- | --- | --- |
| Android emülatörü | `http://10.0.2.2:5203` | Emülatörde bilgisayarın `localhost`'u `10.0.2.2`'dir; uygulama bunu kendisi seçer. |
| iOS simülatörü | `http://localhost:5203` | Ek ayar gerekmez. |
| Gerçek cihaz | `http://<API_HOST>:5203` | `--dart-define=API_HOST=<bilgisayarın IP'si>`; web `--urls http://0.0.0.0:5203` ile çalışmalı. |

- Web API farklı bir portta çalışıyorsa `--dart-define=API_PORT=<port>` ekleyin.
- Oturum cihazda saklanır. Sahte ve gerçek mod arasında geçmeden önce uygulamada çıkış yapın; yoksa önceki moddaki oturumla açılır.

### Demo hesapları

| Mod | Hesap | Şifre | Ne görür |
| --- | --- | --- | --- |
| Sahte | `admin@agilehub.local` | En az 6 karakterlik herhangi bir değer (ör. `demo123`) | 3 proje |
| Gerçek | `admin@agilehub.local` | Web'deki `SeedAdmin:Password` (ekipten isteyin) | 3 proje |
| Gerçek | `gozde@`, `burcu@`, `esra@`, `erkim@agilehub.local` | Yönetici şifresiyle aynı | AgileHub Mobil ve AgileHub Web |
| Gerçek | `test@agilehub.local` | Yönetici şifresiyle aynı | Yalnızca Kütüphane Otomasyonu (diğer projelerde 403 senaryosu) |

Gerçek modda uygulamadaki "Hesap Oluştur" ekranından yeni hesap da açılabilir; yeni hesap hiçbir projenin üyesi olmadığı için Projelerim boş görünür.

## Test ve kod denetimi

```
dart analyze
flutter test
```

Şu an `dart analyze` "No issues found" veriyor, `flutter test` ile **420 test** geçiyor. Testler emülatör ya da sunucu gerektirmez: servis testleri `MockClient` ile, ekran testleri sahte servislerle çalışır. Ekran testlerinin çoğunda "360 dp genişlikte taşma olmaz" ve en büyük yazı boyutu (`TextScaler.linear(2.0)`) testleri vardır; hata mesajları için sunucu kapalı, `401`, `403`, `404` ve `400` senaryoları test edilir.

Commit'ten önce ikisi de temiz olmalıdır. Proje yolunda Türkçe karakter varsa (ör. `Masaüstü`) `flutter analyze` çökebilir; `dart analyze` aynı denetimi yapar.

`dart format` yalnızca kendi değiştirdiğiniz dosyalarda çalıştırılmalıdır.

## Proje yapısı

| Klasör | İçerik |
| --- | --- |
| `lib/models/` | `Project`, `Sprint`, `Task`, `Comment`, `User`, `Burndown`, `SprintSummary`, `TaskFilter`; JSON alan adları web'deki DTO'larla aynı |
| `lib/services/` | Servis arayüzleri (`ProjectService`, `SprintService`, `TaskService`, `CommentService`), sahte (`Mock...`) ve API (`Api...`) servisleri, `ApiClient` (10 sn zaman aşımı, 401'de otomatik çıkış), `ApiConfig` (adres ayarları), `ApiException` ve ortak hata mesajları, oturum (`AuthService`, `TokenStorage`) |
| `lib/data/` | Sahte servislerin kullandığı örnek veri: projeler, sprintler ve görevler (ekranlar doğrudan kullanmaz) |
| `lib/providers/` | `AuthProvider` (oturum durumu) |
| `lib/screens/` | Ekranlar: splash, giriş, kayıt, Projelerim, proje detayı, sprintler, proje görevleri, görev panosu, görev detayı, görev formu, Görevlerim, sprint özeti |
| `lib/widgets/` | Ortak bileşenler: yükleniyor / hata / boş durum (`state_views.dart`), `TaskCard`, durum seçme penceresi, `SprintPicker`, `SprintCard`, rozetler, `CommentSection`, `BurndownChart`, `AppBackButton` (Android geri tuşu), `UnsavedChangesGuard` |
| `lib/routes/` | `go_router` yönlendirmesi ve oturum kontrolü |
| `lib/theme/`, `lib/utils/` | Tema, doğrulamalar, tarih ve story point biçimlendirme |
| `android/`, `ios/` | Platform ayarları; uygulama adı "AgileHub" ve AgileHub ikonu |
| `test/` | Model, servis ve ekran testleri |

## Commit kuralları

Web projesindeki kurallarla aynıdır (bkz. web README):

```
<tür>(haftaN/<kapsam>): <emir kipinde kısa Türkçe açıklama>
```

Türler: `feat`, `fix`, `refactor`, `docs`, `test`, `chore`. Örnek: `feat(hafta3/projelerim): projeleri servisten yükle`. Her commit tek bir iş yapar ve proje o haliyle derlenir.

## Haftalık ilerleme

- **Hafta 1:** Proje iskeleti, tema, yönlendirme ve model sınıfları.
- **Hafta 2:** Giriş ve kayıt ekranları, JWT ile gerçek giriş, oturumun saklanması ve süre dolunca otomatik çıkış.
- **Hafta 3:** Proje ekranları örnek veriyle: Projelerim (arama, yenileme), proje detayı (aktif sprint kartı), sprint listesi (durum filtresi) ve 4. hafta için API servis katmanı. Ekranlar servis arayüzleri üzerinden çalışır; yükleniyor, hata ve boş durumları ortak bileşenlerle gösterilir.
- **Hafta 4:** Ekranların gerçek API'ye bağlanması. Örnek veri web'deki demo verisiyle eşitlendi (görevler eklendi, tarihler bugüne göre hesaplanıyor); README'ye gerçek API ile çalıştırma ve demo hesapları eklendi.
- **Hafta 5:** Görev panosu: web'le aynı koyu tema, app bar'da sprint seçici (varsayılan olarak aktif sprint), `TaskCard` bileşeni, sekme başlıklarında görev sayısı ve story point toplamı, durum seçme penceresiyle iyimser durum güncelleme (`PATCH /api/gorevler/{id}/durum`).
- **Hafta 6:** Görev detayı (bilgiler, durum değiştirme, silme), görev ekleme ve düzenleme formu (doğrulamalar, kaydedilmemiş değişiklik uyarısı, proje üyelerinden atanan kişi seçimi) ve görev yorumları (`CommentService`, sahte ve API servisleri).
- **Hafta 7:** Görevlerim ve raporlama: proje görevleri ekranı (arama; durum, öncelik, atanan kişi ve backlog filtreleri, süzme sunucuda), projeye göre gruplu Görevlerim ekranı (`GET /api/gorevlerim`), burndown grafiği (`fl_chart`, `GET /api/sprintler/{id}/burndown`) ve sprint özeti ekranı (özet kartları, duruma ve kişiye göre dağılım, sprint seçici, `GET /api/sprintler/{id}/ozet`).
- **Hafta 8:** İyileştirme. Android emülatöründe farklı ekran boyutlarında ve en büyük yazıda görünüm testleri; taşmalar giderildi, dokunma alanları 48 dp yapıldı, sistem geri tuşu artık uygulamayı kapatmıyor (`AppBackButton`). Hata mesajları Türkçeleştirildi ve tek yerde toplandı (sunucu kapalı, zaman aşımı, 403, 404, 400; sunucunun İngilizce/teknik metinleri gösterilmiyor). Uygulama adı "AgileHub" oldu, AgileHub ikonu eklendi, `API_HOST` ile gerçek telefondan bağlanılabiliyor; planlanan sprintte kalan gün düzeltildi. README ekranlar, platform notu ve kurulum adımlarıyla güncellendi. Test sayısı 361'den 420'ye çıktı.
