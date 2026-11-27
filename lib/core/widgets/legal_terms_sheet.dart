import 'package:material_ui/material_ui.dart';
import '../constants/app_colors.dart';

class LegalTermsSheet extends StatelessWidget {
  const LegalTermsSheet({super.key});

  static Future<void> show(BuildContext context) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => const DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.78,
        maxChildSize: 0.92,
        minChildSize: 0.5,
        builder: _buildSheet,
      ),
    );
  }

  static Widget _buildSheet(
    BuildContext context,
    ScrollController scrollController,
  ) {
    return const LegalTermsSheet();
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
      child: ListView(
        children: [
          Center(
            child: Container(
              width: 42,
              height: 5,
              decoration: BoxDecoration(
                color: AppColors.border,
                borderRadius: BorderRadius.circular(999),
              ),
            ),
          ),
          const SizedBox(height: 16),
          const Text(
            'KVKK Aydınlatma Metni & Kullanım Koşulları',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900),
          ),
          const SizedBox(height: 6),
          const Text(
            '6698 sayılı Kişisel Verilerin Korunması Kanunu (KVKK) kapsamında veri işleme, ortak masraf paylaşımı ve topluluk kuralları özeti:',
            style: TextStyle(fontSize: 13, color: AppColors.textSecondary),
          ),
          const SizedBox(height: 16),
          const _RuleBlock(
            title: '1. Ödeme Aracılığı Yoktur (Ortak Masraf Paylaşımı)',
            body:
                'Toplan & Oyna ödeme kuruluşu, elektronik para şirketi veya emanet (escrow) aracısı değildir. Etkinliklerde belirtilen tutarlar ticari bilet satışı olmayıp saha/kort/masa kiralama giderinin katılımcılar arasında eşit paylaşımı bilgilendirmesidir.',
          ),
          const _RuleBlock(
            title: '2. IBAN ve Dekont Gizliliği (KVKK)',
            body:
                'Organizatörün tam IBAN ve ad-soyad bilgisi yalnızca kadroya kabul edilen (CONFIRMED) katılımcılara açılır. Yüklenen dekont görsellerini yalnızca yükleyen katılımcı ve etkinlik kaptanı görüntüleyebilir; etkinlikten 7 gün sonra otomatik temizlenir.',
          ),
          const _RuleBlock(
            title: '3. Online ve E-Spor Odaları Ücretsizdir',
            body:
                'App Store ve Google Play dijital içerik kuralları gereği online / E-Spor etkinliklerinde ücret veya IBAN talep edilemez.',
          ),
          const _RuleBlock(
            title: '4. Topluluk Güvenliği, Engelleme ve Şikayet',
            body:
                'Rahatsız edici davranışta bulunan veya şüpheli ödeme talep eden kullanıcıları etkinlik ekranından anında bildirebilir veya engelleyebilirsiniz.',
          ),
          const _RuleBlock(
            title: '5. Hesap ve Kişisel Veri Silme Hakkı',
            body:
                'Profil > Hesabımı ve Verilerimi Kalıcı Sil adımıyla hesabınızı, katılımlarınızı ve tüm kişisel verilerinizi dilediğiniz an geri döndürülemez biçimde silebilirsiniz.',
          ),
          const SizedBox(height: 12),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Okudum, Kapat'),
          ),
        ],
      ),
    );
  }
}

class _RuleBlock extends StatelessWidget {
  const _RuleBlock({required this.title, required this.body});

  final String title;
  final String body;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.surfaceVariant,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13.5),
          ),
          const SizedBox(height: 4),
          Text(
            body,
            style: const TextStyle(
              fontSize: 12.5,
              color: AppColors.textSecondary,
              height: 1.4,
            ),
          ),
        ],
      ),
    );
  }
}
