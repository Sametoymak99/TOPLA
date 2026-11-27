# Toplan & Oyna (MVP) ⚽🏀🎲🎮

**Sosyal & Rekabetçi Etkinlik Organizasyon Platformu**

Kullanıcıların çevrelerindeki spor müsabakaları (halı saha, basketbol, tenis vb.), kutu oyunu buluşmaları, e-spor turnuvaları ve sosyal aktiviteleri tek platformdan organize etmesini, eksik oyuncu/katılımcı bulmasını ve katılım/ödeme takibini (IBAN/elden + dekont + yeşil tik) kaos yaşamadan yönetmesini sağlayan **Flutter + Supabase** uygulaması.

---

## ✨ MVP Özellikleri

1. **Kimlik Doğrulama & Onboarding:** E-posta/Şifre, Google/Apple OAuth girişi; ilk girişte şehir/ilçe, favori branşlar ve tercih edilen mevki seçimi.
2. **Keşfet (Liste & İnteraktif Harita):** Kategoriye, ilçeye, tarihe ve son kontenjanlara göre filtreleme; kalan kontenjan (*"Son 2 Kişi!"*), aranan mevki etiketi, kişi başı ücret ve organizatör güven skoru gösterimi.
3. **Dinamik Etkinlik Oluşturma:** Seçilen kategoriye göre değişen form alanları (Futbol/Basketbol format & mevki, Kutu Oyunu adı, E-Spor rank aralığı & Discord) ve oluşturma sonrası tek tıkla **WhatsApp paylaşım metni + davet linki** üretimi.
4. **Kadro Yönetimi & Görsel 2D Saha Diziliş Tahtası:** Futbol ve Basketbol için interaktif A/B takımı 2D saha dizilişi, mevki düzenleme ve **Misafir Oyuncu** ekleme desteği.
5. **IBAN & Dekont Takip Modülü:** Tek tıkla IBAN kopyalama, katılımcı dekont görseli yükleme ve kaptanın tek dokunuşla `VERIFIED` (Yeşil Tik) onay mekanizması.
6. **Etkinlik İçi Anlık Sohbet (Realtime):** Sadece etkinliğe onaylı katılımcıların görebildiği gerçek zamanlı grup sohbeti.
7. **Etkinlik Sonu Güven Puanı (Reliability System):** Kaptan yoklama ekranı (*Geldi / Gelmedi*); maça habersiz gelmeyen (`No-Show`) oyuncunun `reliability_score` değerinin **15 puan düşürülmesi**.
8. **Saha & Rekabet Modülleri:** 1 tıkla **Otomatik Takım Dengeleme**, **SOS Son Dakika Oyuncu Çağrısı**, **Haftalık Tekrarlayan Seri (+7 gün)**, **Sahada QR Yoklama**, **Masraf Bölüştürücü & Süreli Ödeme Kontenjanı**, **Maç Skoru + Elo Ligi**, **Kulüpler** ve **Sportmenlik Oyları**.
9. **App Store, Google Play & KVKK Uyumluluğu:** Kadro dışına **IBAN maskeleme**, dekontları yalnızca kaptan/sahibine açma ve 7 günde temizleme, E-Spor/Online odaları ücretsiz kilitleme, **Girişsiz Keşfet (Guest Browse)**, **KVKK Aydınlatma & Sözleşme onayı**, **Şikayet Et & Kullanıcı Engelleme** ve **Hesabımı Kalıcı Sil** akışı.

---

## 🏗 Klasör Yapısı (Feature-First Clean Architecture)

```text
├── .github/workflows/ci.yml                          # Otomatik Flutter Analyze, Test & Web Build CI
├── docs/
│   └── ARCHITECTURE_MVP.md
├── supabase/
│   ├── migrations/
│   │   ├── 20261127000001_initial_schema.sql              # PostgreSQL + PostGIS tablolar & indeksler
│   │   ├── 20261127000002_functions_triggers_rls.sql      # Trigger, RPC, RLS, Storage & Realtime
│   │   ├── 20261127000003_competitive_social_features.sql # Kulüpler, Elo, Haftalık Seri, QR, SOS
│   │   ├── 20261127000004_compliance_privacy_safeguards.sql # KVKK IBAN/Dekont koruması & Şikayet
│   │   └── 20261127000005_store_review_pack.sql           # Kullanıcı engelleme & Hesap silme RPC
│   └── functions/
│       └── push-notification/index.ts                # FCM Push Bildirim Edge Function
└── lib/
    ├── core/
    │   ├── constants/        # Renkler, tema, kategori & konum sabitleri
    │   ├── router/           # GoRouter (5 sekmeli alt menü + Misafir Keşfet)
    │   ├── services/         # Supabase client, Geolocator, FCM bildirim servisi
    │   └── widgets/          # Güven rozeti, KVKK sözleşme ekranı, mobil çerçeve
    ├── features/
    │   ├── auth/             # Giriş, KVKK onaylı kayıt, onboarding, hesap silme & engelleme
    │   ├── events/           # Keşfet, Bul (Harita/Oyuncu/Kulüpler/Lig), Ekle, Maçlarım, Detay
    │   ├── chat/             # Etkinlik içi gerçek zamanlı sohbet (engelli filtresiyle)
    │   └── profile/          # Profil, Elo, sportmenlik oyları, KVKK & hesap silme
    └── main.dart
```

---

## 🚀 Çalıştırma

### 1. İnteraktif Demo Modunda Çalıştırma (Supabase Kurulumu Gerektirmez)
Herhangi bir parametre vermeden çalıştırdığınızda uygulama otomatik olarak örnek verilerle **Demo Modunda** başlar (üst bardan tek tıkla *Kaptan* ve *Oyuncu* hesapları arasında geçiş yapabilirsiniz):

```bash
flutter pub get
flutter run
```

### 2. Gerçek Supabase Projesine Bağlama
1. Supabase SQL Editor veya Supabase CLI ile `supabase/migrations/` altındaki SQL dosyalarını sırasıyla çalıştırın.
2. Uygulamayı proje bilgilerinizle başlatın:

```bash
flutter run \
  --dart-define=SUPABASE_URL=https://YOUR_PROJECT.supabase.co \
  --dart-define=SUPABASE_ANON_KEY=YOUR_SUPABASE_ANON_KEY
```
