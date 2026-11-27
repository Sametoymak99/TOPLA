# PROJE BİLGİLENDİRME VE TEKNİK MİMARİ DOKÜMANI (MVP)

## 1. Proje Özeti ve Amaç
**Proje Adı:** Toplan & Oyna (Sosyal & Rekabetçi Etkinlik Organizasyon Platformu)  
**Amaç:** Kullanıcıların çevrelerindeki spor müsabakaları (halı saha, basketbol, tenis vb.), kutu oyunu buluşmaları, e-spor turnuvaları ve sosyal aktiviteleri tek platformdan organize etmesini, eksik oyuncu/katılımcı bulmasını ve katılım/ödeme takibini (IBAN/elden) kaos yaşamadan yönetmesini sağlayan mobil uygulama.  
**MVP Stratejisi:** İlk sürümde (Faz 1) uygulama içi ödeme/escrow altyapısı OLMAYACAKTIR. Ödemeler organizatörün belirttiği IBAN veya elden ödeme yöntemiyle dışarıda yapılacak; uygulama içinde "Ödedi / Bekliyor" durum takibi, dekont yükleme ve "Güven Skoru (Reliability Score)" mekanizması çalışacaktır.

---

## 2. Teknoloji Yığını (Tech Stack)
- **Frontend (Mobil & Web Önizleme):** Flutter (Dart) - iOS & Android çapraz platform
- **State Management:** Riverpod (`flutter_riverpod`)
- **Navigation:** `go_router`
- **Backend & Database:** Supabase (PostgreSQL + PostGIS konum sorguları + Supabase Auth + Supabase Realtime + Supabase Storage)
- **Harita & Konum:** `geolocator`, `flutter_map` + `latlong2`
- **Push Bildirim:** Firebase Cloud Messaging (FCM) + Supabase Edge Functions

---

## 3. Veritabanı Şeması (Supabase / PostgreSQL)

SQL migration dosyaları [`supabase/migrations/`](../supabase/migrations/) dizininde yer almaktadır:
- `20261127000001_initial_schema.sql`: PostGIS eklentisi, `profiles`, `events`, `event_participants`, `event_messages` tabloları ve indeksler.
- `20261127000002_functions_triggers_rls.sql`: Otomatik profil oluşturma, kontenjan sayacı, PostGIS yakın etkinlik sorgusu (`nearby_events`), etkinlik sonu yoklama ve 15 puanlık güven puanı düşürme (`submit_event_attendance`), RLS politikaları, Storage bucket'ları ve Realtime yayını.

---

## 4. Çekirdek Özellikler ve İş Kuralları (MVP Scope)
1. **Kimlik Doğrulama & Onboarding:** E-posta/Şifre veya Google/Apple hızlı giriş, ilk girişte şehir/ilçe ve favori etkinlik kategorileri seçimi.
2. **Keşfet (Ana Akış - Liste & Harita):** Kategoriye, ilçeye ve tarihe göre filtreleme; kalan kontenjan ("Son 2 Kişi!"), aranan mevki etiketi, kişi başı ücret ve organizatör güven puanı gösterimi.
3. **Dinamik Etkinlik Oluşturma:** Seçilen kategoriye göre dinamik form alanları ve oluşturma sonrası tek tıkla WhatsApp paylaşım metni + davet linki üretimi.
4. **Etkinlik Detay & Kadro Yönetimi:** Katıl/Ayrıl (otomatik veya kaptan onaylı), Futbol/Basketbol için görsel **2D Saha Diziliş Tahtası** (A ve B takımı yerleşimi) ve "Misafir Oyuncu" ekleme.
5. **IBAN & Dekont Takip Modülü:** Tek tıkla IBAN kopyalama, dekont görseli yükleme ve kaptanın tek dokunuşla `VERIFIED` (Yeşil Tik) onayı vermesi.
6. **Etkinlik İçi Sohbet (Realtime):** Sadece etkinliğe kayıtlı katılımcıların erişebildiği anlık mesajlaşma ekranı.
7. **Etkinlik Sonu Güven Puanı (Reliability System):** Etkinlik sonrası kaptan yoklaması ("Geldi / Gelmedi"); gelmeyen (`No-Show`) kullanıcının `reliability_score` değerinin 15 puan düşürülmesi.
