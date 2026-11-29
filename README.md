<div align="center">
  <img src="assets/images/logo.png" alt="Toplan & Oyna Logo" width="96" height="96" style="border-radius: 22px;" />
  <h1>Toplan &amp; Oyna ⚽🏀🎲🎮</h1>
  <p><strong>Sosyal &amp; Rekabetçi Etkinlik Organizasyon Platformu</strong></p>
  <p>
    <a href="https://sametoymak99.github.io/TOPLAN-OYNA/">
      <strong>🌐 Canlı Web Uygulamasını Aç (PWA)</strong>
    </a>
  </p>
</div>

---

**Toplan & Oyna**, kullanıcıların çevrelerindeki spor müsabakaları (halı saha, basketbol, tenis), kutu oyunu buluşmaları, e-spor turnuvaları ve sosyal aktiviteleri tek platformdan organize etmesini; eksik oyuncuları bulmasını ve kadro/ödeme/yoklama takibini kaos yaşamadan yönetmesini sağlayan canlı web uygulaması (PWA) ve Flutter projesidir.

- **Canlı Web (PWA):** https://sametoymak99.github.io/TOPLAN-OYNA/
- **Teknoloji Yığını:** Mobil Odaklı Web PWA (`pwa/`) + Flutter / Riverpod / GoRouter (`lib/`) + Supabase (Auth, PostgreSQL, PostGIS, Realtime, Storage) + Leaflet / OpenStreetMap

---

## ✨ Öne Çıkan Özellikler

1. **Tek Tıkla Giriş & Üyelik:** E-posta/Şifre ve **Google ile Devam Et** (OAuth) desteği; giriş yapmadan **Misafir Keşfet** modu.
2. **Keşfet & Eksik Oyuncu Çağrısı:** Kategoriye (Futbol, Basketbol, Tenis, Kutu Oyunu, E-Spor, Sosyal), ilçeye, tarihe ve arama metnine göre anlık filtreleme; **SOS Acil Oyuncu Çağrısı** ve *"Son 2 Kişi!"* rozetleri.
3. **Gerçek Sokak Haritası (OpenStreetMap + GPS):** **Bul → Harita** sekmesinde gerçek harita üzerinde boş kontenjan pinleri, **"Konumuma git"** ile GPS mesafe sıralaması.
4. **Oyuncu Bul, Ekibim, Kulüpler & Elo Ligi:**
   - Mevki ve güven puanına göre oyuncu arama, **Ekibim (★)** listesine ekleme ve tek tıkla davet.
   - Sabit haftalık gruplar için **Kulüpler** modülü.
   - Maç skoru kaydına bağlı **Elo Sıralaması (Lig)** ve sportmenlik oyları (*Dakik, Sportmen, İyi İletişim*).
5. **Görsel 2D Saha Dizilişi & 1-Tık Takım Dengeleme:** Futbol ve Basketbol için interaktif A/B takım dizilişi, misafir oyuncu ekleme ve güven puanına göre otomatik **Takımları Dengele** aracı.
6. **IBAN, Masraf Bölüştürücü & Dekont Takibi:** Tek tıkla IBAN kopyalama, dekont görseli yükleme, kaptan onayı (Yeşil Tik), süre bazlı ödeme kontenjanı ve kişi başı masraf hesaplayıcı.
7. **Story / Durum Kartı (PNG) & WhatsApp Paylaşımı:** Etkinlik detayından **1080×1920** Instagram Story / WhatsApp Durum afişi üretme, kısa davet linki (`?e=KOD`) ve WhatsApp mesaj şablonu.
8. **QR Yoklama, Haftalık Seri & Güven Puanı:** Sahada **QR Check-in**, maç sonu yoklama (*Geldi +2 / Gelmedi −15*), **Maçın Adamı (MVP)** oylaması ve tek tıkla **+7 gün sonraki hafta maçını açma**.
9. **Canlı Grup Sohbeti (Realtime):** Sadece kadrodaki onaylı katılımcılara açık anlık etkinlik sohbeti.
10. **KVKK & Mağaza Güvenlik Standartları:** Kadro dışına **IBAN maskeleme**, dekont gizliliği (yalnızca yükleyen ve kaptan görür), Online/E-Spor odalarının ücretsiz kilitlenmesi, **Şikayet Et**, **Kullanıcı Engelleme** ve **Hesabımı Kalıcı Sil** akışı.

---

## 🏗 Proje Yapısı

```text
├── pwa/                                              # Canlı GitHub Pages Mobil Arayüzlü Web PWA
│   ├── index.html                                    # Tek dosya mobil çerçeveli PWA + Supabase canlı motoru
│   ├── manifest.json & sw.js                         # Ana Ekrana Ekle & PWA servis çalışanı
│   └── icons/                                        # Uygulama ikon setleri
├── .github/workflows/
│   ├── deploy-web.yml                                # Otomatik GitHub Pages PWA yayını
│   └── ci.yml                                        # Otomatik Flutter Analyze & Test CI
├── supabase/
│   ├── TEK_SEFERDE_KURULUM.sql                       # Tüm şema, RPC, RLS, Storage, Realtime & GRANT kurulumu
│   ├── migrations/                                   # Adım adım SQL migration dosyaları
│   └── functions/push-notification/index.ts          # FCM Push Bildirim Edge Function
├── lib/                                              # Flutter Mobil/Web Uygulama Kaynak Kodları
│   ├── core/                                         # Tema, GoRouter, Supabase servisi, KVKK bileşenleri
│   └── features/                                     # auth, events, chat, profile modülleri
└── test/                                             # Flutter widget & iş kuralı testleri
```

---

## 🚀 Kurulum & Çalıştırma

### 1. Supabase Veritabanını Kurma
1. Supabase projenizde **SQL Editor → + New query** ekranını açın.
2. [supabase/TEK_SEFERDE_KURULUM.sql](supabase/TEK_SEFERDE_KURULUM.sql) dosyasının tamamını yapıştırıp **Run** butonuna basın.
3. **Authentication → URL Configuration** altından **Site URL** alanını canlı adresinize (`https://sametoymak99.github.io/TOPLAN-OYNA/`) ayarlayın.
4. *(İsteğe bağlı)* Anında giriş için **Authentication → Providers → Email → Confirm email** seçeneğini kapatabilir veya **Google** OAuth sağlayıcısını aktif edebilirsiniz.

### 2. Flutter Uygulamasını Yerelde Çalıştırma
```bash
flutter pub get
flutter test
flutter run \
  --dart-define=SUPABASE_URL=https://YOUR_PROJECT.supabase.co \
  --dart-define=SUPABASE_ANON_KEY=YOUR_SUPABASE_PUBLISHABLE_KEY
```
