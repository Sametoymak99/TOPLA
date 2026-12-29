# TOPLAN & OYNA — Sosyal ve Rekabetçi Etkinlik Organizasyon Platformu
## Teknik Proje Raporu

| Alan | Bilgi |
| :--- | :--- |
| **Proje Adı** | Toplan & Oyna — Sosyal ve Rekabetçi Etkinlik Organizasyon Platformu |
| **Hazırlayan** | `[Ad Soyad — Öğrenci Numarası]` |
| **Bölüm / Fakülte** | `[Bölüm / Fakülte Adı]` |
| **Ders / Dönem** | `[Ders Kodu ve Adı — 2026–2027 Güz Dönemi]` |
| **Danışman / Öğretim Üyesi** | `[Unvan Ad Soyad]` |
| **Canlı Uygulama (PWA)** | https://sametoymak99.github.io/TOPLA/ |
| **Kaynak Kod Deposu (GitHub)** | https://github.com/Sametoymak99/TOPLA |
| **Teslim Tarihi** | 29 Aralık 2026 |

---

## 1. Özet

**Toplan & Oyna**, bireylerin bulundukları şehir ve çevrede düzenlenen spor müsabakaları (halı saha futbol, basketbol, tenis), kutu oyunu buluşmaları, e-spor turnuvaları ve sosyal etkinlikleri tek bir dijital platform üzerinden keşfetmesini, organize etmesini ve kadro eksiklerini gerçek zamanlı olarak tamamlamasını sağlayan çapraz platformlu bir yazılım sistemidir.

Geleneksel mesajlaşma gruplarında yaşanan son dakika iptalleri (*no-show*), dengesiz takım dağılımları, takip edilemeyen saha ücretleri ve dağınık iletişim problemlerini çözmek amacıyla geliştirilen sistem; **Flutter (Dart / Riverpod / GoRouter)** tabanlı çoklu platform mimarisi ile kurulum gerektirmeden tarayıcı ve mobil cihazlarda çalışan **Progressive Web App (PWA)** istemcisini, **Supabase (PostgreSQL, PostGIS, Auth, Realtime, Storage, Edge Functions)** bulut arka uç altyapısıyla birleştirmektedir. Platformda konuma dayalı etkinlik arama, görsel 2D saha dizilişi ve otomatik takım dengeleme, IBAN/dekont doğrulama akışı, anlık grup sohbeti ve anket, canlı meteoroloji uyarıları, **QR kodlu saha yoklaması**, **Güven Puanı (Reliability Score)** ve **Elo derecelendirme ligi** bütünleşik olarak sunulmaktadır.

---

## 2. Problem Tanımı ve Projenin Amacı

### 2.1. Mevcut Durumdaki Problemler
Amatör spor ve sosyal aktivite organizasyonları çoğunlukla anlık mesajlaşma uygulamalarındaki kapalı gruplar üzerinden yürütülmektedir. Bu süreçte dört temel operasyonel sorun ortaya çıkmaktadır:

1. **Son Dakika İptalleri ve Eksik Kadro:** Maç saatine kısa süre kala iptal eden oyuncular nedeniyle etkinliklerin iptal olması ve kapalı gruplar dışından güvenilir yedek oyuncu bulunamaması.
2. **Güvenilirlik ve Caydırıcılık Eksikliği:** Katılacağını beyan edip gelmeyen (*no-show*) katılımcılar için ölçülebilir bir itibar kaydının bulunmaması.
3. **Ödeme ve Masraf Takibi Karmaşası:** Saha kirasının kişi başına bölüştürülmesi, kimin ödeme yaptığının ve dekont gönderdiğinin mesaj geçmişinde kaybolması.
4. **Saha İçi Organizasyon ve Rekabet Eksikliği:** Takımların rastgele kurulması sonucu dengesiz maçların ortaya çıkması, maç geçmişinin ve bireysel performansın kayıt altına alınamaması.

### 2.2. Projenin Amacı ve Çözüm Yaklaşımı
Projenin amacı, yukarıdaki sorunları uçtan uca çözen, düşük sürtünmeli ve yüksek güvenilirlikli bir organizasyon platformu geliştirmektir:

- **Acil Oyuncu Çağrısı (SOS) ve Konum Tabanlı Keşif:** PostGIS coğrafi sorguları ve OpenStreetMap harita arayüzüyle yakındaki açık kontenjanların mesafeye göre listelenmesi.
- **Algoritmik Güven Puanı:** Etkinlik sonrası kaptan yoklaması ve sahada QR doğrulama ile katılan oyuncuların ödüllendirilmesi (`+2` puan), mazeretsiz gelmeyenlerin sistem tarafından otomatik cezalandırılması (`-15` puan).
- **Şeffaf Masraf Yönetimi:** Uygulama içi komisyon zorunluluğu olmadan kişi başı ücret hesaplama, yetkisiz kişilere kapalı (maskelenmiş) IBAN paylaşımı, dekont yükleme ve kaptan onay mekanizması.
- **Veri Odaklı Rekabet:** Güven ve Elo puanına dayalı otomatik A/B takım dengeleme, maç skoru tescili, Maçın Adamı (MVP) seçimi ve dinamik Elo lig tablosu.

---

## 3. Sistem Gereksinimleri

### 3.1. Fonksiyonel Gereksinimler
- **FG-01 (Kimlik Doğrulama):** Kullanıcılar e-posta/şifre veya Google OAuth 2.0 ile kayıt olabilmeli, giriş yapmadan misafir modunda etkinlikleri inceleyebilmelidir.
- **FG-02 (Etkinlik Yönetimi):** Organizatörler 6 farklı kategoride (Futbol, Basketbol, Tenis, Kutu Oyunu, E-Spor, Sosyal) tarih, saat, koordinat, kontenjan, aranan mevki ve kişi başı ücret belirterek etkinlik açabilmeli; haftalık tekrarlayan maçları tek işlemle `+7` gün sonrasına kopyalayabilmelidir.
- **FG-03 (Konum ve Harita):** Kullanıcılar etkinlikleri kategori, ilçe ve tarihe göre filtreleyebilmeli; interaktif sokak haritası üzerinde GPS konumlarına olan mesafeye göre sıralayabilmelidir.
- **FG-04 (Kadro ve 2D Saha Dizilişi):** Futbol ve basketbol etkinliklerinde katılımcılar 2D saha üzerinde A ve B takımlarına yerleştirilebilmeli, tek tuşla puanlarına göre dengeli dağıtılabilmeli ve dışarıdan misafir oyuncu eklenebilmelidir.
- **FG-05 (Ödeme ve Dekont Takibi):** Ücretli fiziksel etkinliklerde onaylı katılımcılar organizatör IBAN'ını kopyalayabilmeli, ödeme dekontunu yükleyebilmeli ve organizatör ödemeyi onaylayabilmelidir.
- **FG-06 (Gerçek Zamanlı İletişim, Anket ve ETA):** Kadrodaki onaylı katılımcılar anlık mesajlaşabilmeli, sohbet içi anket açıp oy kullanabilmeli ve maç öncesi *"Yoldayım / 10 dk / Sahadayım"* durum bildirimi paylaşabilmelidir.
- **FG-07 (Canlı Hava Durumu):** Açık hava etkinliklerinde etkinlik koordinatı ve saatine göre canlı sıcaklık ve yağış uyarısı gösterilmelidir.
- **FG-08 (QR Yoklama, Güven Puanı ve Elo Ligi):** Sahada QR kod ile check-in yapılabilmeli, maç sonu yoklaması ve skor girişiyle kullanıcıların Güven Puanı ve Elo derecesi güncellenmelidir.
- **FG-09 (Paylaşım ve Görsel Üretimi):** Etkinlik detayından `1080×1920` çözünürlüklü PNG hikâye/durum afişi ve davet bağlantısı (`?e=KOD`) üretilebilmelidir.
- **FG-10 (Moderasyon ve KVKK):** Kullanıcılar şüpheli etkinlikleri raporlayabilmeli, diğer kullanıcıları engelleyebilmeli ve hesaplarını tüm verileriyle kalıcı olarak silebilmelidir.

### 3.2. Fonksiyonel Olmayan Gereksinimler
- **FOG-01 (Güvenlik ve Gizlilik):** Tüm veritabanı tabloları PostgreSQL **Row-Level Security (RLS)** politikalarıyla korunmalı; IBAN bilgisi kadro dışına maskelenmeli (`TR44 •••• 10`), dekont görsellerine yalnızca yükleyen kullanıcı ve etkinlik kaptanı erişebilmelidir.
- **FOG-02 (Erişilebilirlik ve Çapraz Platform):** Web PWA istemcisi masaüstünde mobil çerçeve içinde, mobil ekranlarda (`<= 520px`) tam ekran uygulama olarak çalışmalı; `prefers-reduced-motion` hareket azaltma tercihine uyum sağlamalıdır.
- **FOG-03 (Performans ve Gerçek Zamanlılık):** Coğrafi sorgular `GIST` indeksleriyle optimize edilmeli, sohbet mesajları WebSocket (Supabase Realtime) üzerinden sayfa yenilemeden iletilmelidir.
- **FOG-04 (Sürdürülebilirlik ve Otomasyon):** Her kod değişikliği GitHub Actions üzerinde statik analiz, birim/widget testi ve otomatik yayın hattından geçmelidir.

---

## 4. Sistem Mimarisi ve Teknoloji Yığını

Sistem, istemci katmanı (Canlı Web PWA ve Flutter uygulaması), bulut arka uç servisleri (Supabase BaaS) ve harici açık servislerden (OpenStreetMap, Open-Meteo) oluşan üç katmanlı modern bir mimariye sahiptir.

```mermaid
flowchart LR
    subgraph Client["İstemci Katmanı"]
        PWA["Canlı Web PWA (HTML5 / CSS3 / JS)"]
        FLT["Flutter Uygulaması (Riverpod + GoRouter)"]
    end

    subgraph External["Harici Açık Servisler"]
        OSM["OpenStreetMap + Leaflet Harita"]
        METEO["Open-Meteo Hava Durumu API"]
    end

    subgraph Backend["Supabase Bulut Arka Uç Katmanı"]
        AUTH["Supabase Auth (E-posta & Google OAuth)"]
        PG["PostgreSQL + PostGIS Veritabanı"]
        RLS["Row-Level Security & RPC Fonksiyonları"]
        RT["Supabase Realtime (WebSocket Sohbet)"]
        ST["Supabase Storage (Avatar & Özel Dekontlar)"]
        EF["Edge Function (FCM Push Bildirim)"]
    end

    PWA --> AUTH
    PWA --> RLS
    PWA --> RT
    PWA --> ST
    PWA --> OSM
    PWA --> METEO

    FLT --> AUTH
    FLT --> RLS
    FLT --> RT
    FLT --> ST
    FLT --> OSM

    RLS --> PG
    PG --> EF
```

### Kullanılan Teknolojiler

| Katman | Teknoloji / Kütüphane | Kullanım Amacı |
| :--- | :--- | :--- |
| **Canlı Web İstemcisi** | HTML5, CSS3, Vanilla ES2022, Service Worker, Canvas API | Kurulumsuz mobil görünümlü PWA ([index.html](../pwa/index.html), [manifest.json](../pwa/manifest.json), [sw.js](../pwa/sw.js)) ve `1080×1920` PNG afiş üretimi |
| **Çapraz Platform İstemci** | Flutter (Dart `^3.14`), `flutter_riverpod`, `go_router` | Modüler özellik tabanlı (*feature-first*) mobil/web uygulama mimarisi ([main.dart](../lib/main.dart), [app_router.dart](../lib/core/router/app_router.dart)) |
| **Veritabanı & Coğrafi Sorgu** | PostgreSQL 15 + **PostGIS** (`GEOGRAPHY(POINT, 4326)`) | İlişkisel veri modeli, `GIST` konumsal indeksleme ve yarıçap bazlı mesafe hesabı ([TEK_SEFERDE_KURULUM.sql](../supabase/TEK_SEFERDE_KURULUM.sql)) |
| **Kimlik Doğrulama** | Supabase Auth (`@supabase/supabase-js@2`, `supabase_flutter`) | JWT tabanlı oturum yönetimi, E-posta doğrulama ve Google OAuth 2.0 girişi |
| **Gerçek Zamanlı İletişim** | Supabase Realtime (PostgreSQL CDC / WebSocket) | Etkinlik odası anlık mesajlaşma, anket oylaması ve katılımcı durumu senkronizasyonu |
| **Dosya Depolama** | Supabase Storage | Genel `avatars` ve yetkilendirilmiş özel `receipts` (ödeme dekontu) saklama alanları |
| **Harita & Meteoroloji** | Leaflet.js, `flutter_map`, OpenStreetMap, Open-Meteo API | Gerçek sokak haritası üzerinde kontenjan pinleri, GPS konumlama ve saatlik yağış/sıcaklık tahmini |
| **Sunucusuz Bildirim** | Supabase Edge Functions (Deno / TypeScript) + FCM | Yeni katılım, dekont yükleme ve maç hatırlatma anlık bildirim servisi ([index.ts](../supabase/functions/push-notification/index.ts)) |
| **CI/CD & Barındırma** | GitHub Actions + GitHub Pages | Otomatik statik analiz, test koşumu ([ci.yml](../.github/workflows/ci.yml)) ve kesintisiz canlı PWA yayını ([deploy-web.yml](../.github/workflows/deploy-web.yml)) |

---

## 5. Veritabanı Tasarımı ve Güvenlik Mimarisi

Veritabanı şeması 5 aşamalı SQL migration yapısıyla tasarlanmış ve tek adımda kurulabilir şekilde [TEK_SEFERDE_KURULUM.sql](../supabase/TEK_SEFERDE_KURULUM.sql) dosyasında birleştirilmiştir.

### 5.1. Varlık-İlişki (ER) Diyagramı

```mermaid
erDiagram
    PROFILES ||--o{ EVENTS : "organizes"
    PROFILES ||--o{ EVENT_PARTICIPANTS : "joins"
    PROFILES ||--o{ EVENT_MESSAGES : "sends"
    PROFILES ||--o{ CLUBS : "owns"
    PROFILES ||--o{ CLUB_MEMBERS : "membership"
    PROFILES ||--o{ PLAYER_ENDORSEMENTS : "endorses"
    PROFILES ||--o{ EVENT_REPORTS : "reports"
    PROFILES ||--o{ BLOCKED_USERS : "blocks"
    CLUBS ||--o{ CLUB_MEMBERS : "includes"
    CLUBS ||--o{ EVENTS : "hosts"
    EVENTS ||--o{ EVENT_PARTICIPANTS : "roster"
    EVENTS ||--o{ EVENT_MESSAGES : "chat"
    EVENTS ||--o{ PLAYER_ENDORSEMENTS : "context"
    EVENTS ||--o{ EVENT_REPORTS : "subject"

    PROFILES {
        uuid id PK
        text full_name
        text city
        text district
        int reliability_score
        int elo_rating
        int matches_played
        int mvp_count
    }

    EVENTS {
        uuid id PK
        uuid host_id FK
        uuid club_id FK
        text category
        text title
        timestamptz start_time
        geography location
        int quota_total
        int quota_filled
        numeric fee_per_person
        text invite_code
        text checkin_qr_token
    }

    EVENT_PARTICIPANTS {
        uuid id PK
        uuid event_id FK
        uuid user_id FK
        text team_side
        text join_status
        text payment_status
        text receipt_url
        boolean attended
        boolean checked_in
    }

    EVENT_MESSAGES {
        uuid id PK
        uuid event_id FK
        uuid sender_id FK
        text content
        timestamptz created_at
    }

    CLUBS {
        uuid id PK
        uuid owner_id FK
        text name
        text category
        boolean is_private
    }

    CLUB_MEMBERS {
        uuid id PK
        uuid club_id FK
        uuid user_id FK
        text role
    }

    PLAYER_ENDORSEMENTS {
        uuid id PK
        uuid event_id FK
        uuid from_user_id FK
        uuid to_user_id FK
        text badge
    }

    EVENT_REPORTS {
        uuid id PK
        uuid event_id FK
        uuid reporter_id FK
        text reason
        text status
    }

    BLOCKED_USERS {
        uuid id PK
        uuid blocker_id FK
        uuid blocked_id FK
    }
```

### 5.2. Sunucu Tarafı Tetikleyiciler (Triggers) ve RPC Fonksiyonları
İş kurallarının istemci manipülasyonuna karşı korunması amacıyla kritik hesaplamalar doğrudan PostgreSQL içinde `SECURITY DEFINER` RPC fonksiyonları ve tetikleyicilerle yürütülmektedir:

- **`on_auth_user_created` (`handle_new_user`):** Yeni kayıt olan kullanıcı için başlangıç `reliability_score = 100` ve `elo_rating = 1200` değerleriyle otomatik profil satırı üretir.
- **`trg_sync_event_location`:** Enlem/boylam koordinatlarından otomatik `PostGIS` `ST_MakePoint(lng, lat)` coğrafi nokta verisi oluşturur.
- **`trg_enforce_paid_event_host_trust`:** Güven puanı `85` altında olan kullanıcıların ücretli etkinlik açmasını veritabanı seviyesinde engeller ve çevrimiçi (E-Spor) odaları otomatik ücretsiz (`0 TL`) olarak kilitler.
- **`trg_recount_event_participants`:** Katılım ekleme/çıkarma işlemlerinde `quota_filled` sayacını atomik olarak günceller ve kontenjan dolduğunda etkinliği `full` durumuna geçirir.
- **`nearby_events`:** Kullanıcının GPS konumuna göre belirli kilometre yarıçapındaki açık etkinlikleri `ST_DWithin` ve `ST_Distance` ile mesafeye göre sıralı döndürür.
- **`submit_event_attendance`:** Kaptanın maç sonu yoklamasını işler; gelen oyunculara `+2` (maksimum `100`), mazeretsiz gelmeyenlere `-15` güven puanı uygular ve etkinliği `completed` olarak kapatır.
- **`record_event_score` & `checkin_with_qr` & `spawn_next_weekly_event`:** Maç skoru üzerinden A/B takımlarının Elo puanlarını (`+16 / -12`) ve MVP sayacını günceller, QR token doğrulamasıyla sahada check-in yapar ve haftalık maçı `+7` gün ileriye kopyalar.
- **`get_event_payment_info` & `purge_expired_receipts` & `delete_my_account`:** Onaylı katılımcı doğrulaması yaparak IBAN bilgisini güvenli döndürür, tamamlanan etkinliklerin 7 günü geçmiş dekontlarını temizler ve KVKK kapsamında kullanıcı hesabını kalıcı olarak siler.

> [!IMPORTANT]
> Tüm tablolarda PostgreSQL **Row-Level Security (RLS)** aktiftir. Örneğin `event_messages` tablosundaki okuma ve yazma politikaları, yalnızca ilgili etkinliğin `event_participants` tablosunda onaylı kaydı bulunan kullanıcıların mesajlara erişmesine izin verir.

---

## 6. Uygulama Modülleri ve İş Akışları

### 6.1. Etkinlik Yaşam Döngüsü ve Güven Puanı Akışı

```mermaid
sequenceDiagram
    participant K as "Kaptan (Organizatör)"
    participant S as "Supabase (PostgreSQL + Realtime)"
    participant O as "Oyuncu (Katılımcı)"

    K->>S: Etkinlik oluştur (Konum, Kontenjan, Ücret, IBAN)
    S-->>K: Otomatik davet kodu ve QR token üret
    O->>S: Harita veya Keşfet üzerinden etkinliğe katıl
    S-->>O: Kontenjan güncelle ve sohbet yetkisi aç
    O->>S: Dekont yükle ve "Yoldayım (10 dk)" durumu bildir
    K->>S: Dekontu onayla (VERIFIED) ve 2D takımları dengele
    O->>S: Sahada QR kodu okutarak check-in yap
    K->>S: Maç sonu yoklaması, skor ve MVP kaydı gönder
    S-->>O: Geldi (+2 Güven), Gelmedi (-15 Güven) ve Elo güncelle
```

### 6.2. Gerçekleştirilen Temel Modüller
1. **Keşfet ve SOS Acil Çağrı Akışı:** Gerçekçi kategori görselleri, kontenjan doluluk çubuğu, kalan son kontenjan uyarıları, kategori/ilçe/arama filtreleri ve tek dokunuşla katılım ([discover_screen.dart](../lib/features/events/presentation/discover_screen.dart), [index.html](../pwa/index.html)).
2. **Bul (Harita, Oyuncu Havuzu, Ekibim, Kulüpler ve Lig):**
   - **Harita:** OpenStreetMap + Leaflet üzerinde açık kontenjan pinleri ve *"Konumuma git"* GPS mesafe hesaplaması.
   - **Oyuncular & Ekibim:** Mevki ve güven puanına göre oyuncu arama, favori kadroya (*Ekibim*) ekleme ve maça doğrudan davet gönderme.
   - **Kulüpler & Elo Ligi:** Sabit haftalık arkadaş grupları için kulüp odaları ve maç sonuçlarına göre güncellenen Elo sıralama tablosu ([find_screen.dart](../lib/features/events/presentation/find_screen.dart)).
3. **2D Saha Dizilişi ve Otomatik Takım Dengeleme:** Futbol çim sahası ve basketbol parkesi üzerinde A/B takım kadro yerleşimi, dışarıdan misafir oyuncu ekleme ve oyuncuların puan ortalamasını eşitleyen **Takımları Dengele** algoritması ([event_detail_screen.dart](../lib/features/events/presentation/event_detail_screen.dart)).
4. **Canlı Meteoroloji, "Yoldayım" Durumu ve Anketli Grup Sohbeti:** Open-Meteo API üzerinden maç saatine özel sıcaklık ve yağış uyarısı, maç günü tek tıkla tahmini varış durumu (*Yoldayım / 10 dk / Sahadayım*) ve gerçek zamanlı sohbet içinde oy kullanılabilen mini anket sistemi ([event_chat_screen.dart](../lib/features/chat/presentation/event_chat_screen.dart)).
5. **Story / Durum Afişi Üretici (`1080×1920` PNG):** HTML5 Canvas API ile etkinlik başlığı, tarih/saat, tesis, kalan kontenjan ve davet bağlantısını içeren yüksek çözünürlüklü sosyal medya paylaşım görseli oluşturma.

---

## 7. Kullanıcı Arayüzü ve Deneyimi (UI/UX) Tasarım Sistemi

Uygulama arayüzü, okunabilirliği ve hiyerarşiyi ön plana çıkaran sistematik bir tasarım diliyle yapılandırılmıştır ([app_colors.dart](../lib/core/constants/app_colors.dart), [app_theme.dart](../lib/core/constants/app_theme.dart), [index.html](../pwa/index.html)):

- **Mobil Çerçeveli PWA Deneyimi ve Açılış Animasyonu:** Masaüstü tarayıcılarda `404px` genişliğinde gerçekçi telefon çerçevesi içinde çalışan arayüz, mobil cihazlarda otomatik olarak tam ekrana genişler. Uygulama açılışında veri senkronizasyonu arka planda sürerken logolu ve ilerleme çubuklu `1.5` saniyelik yumuşak bir karşılama ekranı (*splash*) sunulur.
- **4px Boşluk Izgarası ve Yuvarlatma Matematiği:** Tüm iç/dış boşluklar ve kontrol yükseklikleri (`32px`, `40px`, `44px`, `56px`) `4px` katlarına hizalanmış; iç içe bileşenlerde `20px` (alt panel) → `16px` (kart) → `10px` (buton/girdi) → `6px` (etiket) azalan köşe yarıçapı uygulanmıştır.
- **Renk Paleti:** Göz yormayan sıcak nötr zemin katmanları (`#F7F4EE` sayfa, `#FDFBF7` kart, `#EFE9DF` yükseltilmiş yüzey, `#191715` birincil mürekkep) üzerinde yalnızca birincil eylemleri vurgulayan tekil **Turf Lime (`#C6F432`)** aksan rengi kullanılmıştır.
- **Tipografi ve Sayısal Hizalama:** Arayüz metinlerinde `Instrument Sans` (`400–600`), saat, kontenjan (`12/14`), ücret (`150 ₺`), Elo puanı, skor ve IBAN alanlarında ise dikey hizalamayı koruyan `JetBrains Mono` (`tabular-nums`) tercih edilmiştir.

---

## 8. Test, Kalite Güvencesi ve CI/CD Süreci

Projenin kod kalitesi ve kararlılığı hem yerel geliştirme ortamında hem de GitHub Actions üzerinde otomatik olarak doğrulanmaktadır:

1. **Statik Kod Analizi (`flutter analyze`):** `flutter_lints` kurallarıyla tip güvenliği ve kod standartları sıfır hata ile denetlenmektedir.
2. **Otomatik Birim ve Widget Testleri ([widget_test.dart](../test/widget_test.dart)):**
   - **Keşfet Başlangıç Testi:** Uygulamanın ana sekmeleriyle hatasız ayağa kalktığını ve örnek etkinlik akışını çizdiğini doğrular.
   - **Yoklama ve Güven Puanı Ceza Testi:** Maça katılmayan (*No-Show*) oyuncunun `reliability_score` değerinin tam `15` puan düştüğünü doğrular.
   - **Rekabet, Güvenlik ve KVKK İş Kuralları Testi:** Takım dengeleme algoritmasının A/B kadro farkını en fazla `1` oyuncuda tuttuğunu, QR check-in akışını, skor kaydı sonrası Elo artışını (`+16`), haftalık etkinlik kopyalamayı, IBAN maskelemeyi (`TR44 •••• •••• •••• •••• 10`), şüpheli etkinlik raporlamayı, kullanıcı engellemeyi ve kalıcı hesap silme akışını doğrular.
3. **Sürekli Entegrasyon ve Dağıtım (CI/CD):**
   - [ci.yml](../.github/workflows/ci.yml): Her `push` ve `pull_request` işleminde Ubuntu üzerinde bağımlılıkları kurar, `flutter analyze`, `flutter test` ve `flutter build web --release` adımlarını çalıştırır.
   - [deploy-web.yml](../.github/workflows/deploy-web.yml): `main` dalına yapılan güncellemelerde `pwa/` dizinini paketleyerek yaklaşık 20 saniye içinde GitHub Pages (`https://sametoymak99.github.io/TOPLA/`) üzerinde canlıya alır.

---

## 9. Sonuç ve Gelecek Çalışmalar

Bu proje kapsamında; konum tabanlı etkinlik keşfi, sosyal kulüp yapısı, gerçek zamanlı grup iletişimi, şeffaf masraf takibi ve algoritmik güven/rekabet mekanizmalarını tek çatı altında birleştiren, canlı bulut veritabanına bağlı ve üretim ortamında erişilebilir bir organizasyon platformu hayata geçirilmiştir.

### Gelecek Geliştirme Planları
1. **Lisanslı Ödeme ve Emanet (Escrow) Entegrasyonu:** iyzico / PayTR altyapısıyla maç ücretlerinin kartla tahsil edilmesi ve maç tamamlandığında tesis/organizatör hesabına aktarılması.
2. **Halı Saha ve Tesis Yönetim Paneli (B2B):** Tesis sahiplerinin boş saha saatlerini takvime açabildiği ve otomatik rezervasyon onayı verebildiği işletme arayüzü.
3. **Mobil Mağaza Yayını ve Giyilebilir Cihaz Desteği:** Mevcut Flutter kod tabanının Google Play Store ve Apple App Store üzerinde yayınlanması, akıllı saat bildirimleriyle hızlı yoklama onayı.
