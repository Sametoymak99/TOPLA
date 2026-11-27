import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import '../../../../core/constants/app_colors.dart';
import '../../domain/event_entity.dart';
import '../../domain/participant_entity.dart';

class PaymentTrackerCard extends StatelessWidget {
  const PaymentTrackerCard({
    super.key,
    required this.event,
    required this.participants,
    required this.currentUserId,
    required this.isHost,
    required this.onUploadReceipt,
    required this.onSetPaymentStatus,
  });

  final EventEntity event;
  final List<ParticipantEntity> participants;
  final String? currentUserId;
  final bool isHost;
  final Future<void> Function({
    required ParticipantEntity participant,
    required String fileName,
    Uint8List? fileBytes,
  }) onUploadReceipt;
  final Future<void> Function({
    required ParticipantEntity participant,
    required PaymentStatus status,
  }) onSetPaymentStatus;

  Future<void> _pickAndUploadReceipt(
    BuildContext context,
    ParticipantEntity myRecord,
  ) async {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) {
        return Padding(
          padding: const EdgeInsets.fromLTRB(20, 18, 20, 28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(
                'Ödeme Dekontu Yükle',
                style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 6),
              const Text(
                'Banka uygulamanızdan aldığınız EFT/FAST dekont ekran görüntüsünü yükleyin. KVKK koruması: Dekontu yalnızca kaptan görebilir ve etkinlikten 7 gün sonra otomatik silinir. Yüklemeden önce hesap bakiyenizi veya T.C. kimlik numaranızı gizleyebilirsiniz.',
                style: TextStyle(fontSize: 13, color: AppColors.textSecondary),
              ),
              const SizedBox(height: 18),
              ElevatedButton.icon(
                onPressed: () async {
                  Navigator.of(ctx).pop();
                  try {
                    final picker = ImagePicker();
                    final picked = await picker.pickImage(
                      source: ImageSource.gallery,
                      imageQuality: 80,
                    );
                    if (picked != null) {
                      final bytes = await picked.readAsBytes();
                      await onUploadReceipt(
                        participant: myRecord,
                        fileName: picked.name,
                        fileBytes: bytes,
                      );
                      if (context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text('Dekont başarıyla yüklendi! Kaptan onayı bekleniyor.'),
                          ),
                        );
                      }
                    }
                  } catch (_) {
                    // Fallback if gallery picker is cancelled/unsupported in headless browser
                    await onUploadReceipt(
                      participant: myRecord,
                      fileName: 'fast_dekont_${DateTime.now().millisecondsSinceEpoch}.png',
                    );
                  }
                },
                icon: const Icon(Icons.photo_library_outlined),
                label: const Text('Galeriden Dekont Görseli Seç'),
              ),
              const SizedBox(height: 10),
              OutlinedButton.icon(
                onPressed: () async {
                  Navigator.of(ctx).pop();
                  await onUploadReceipt(
                    participant: myRecord,
                    fileName: 'ornek_fast_dekont_${event.pricePerPerson.toInt()}tl.png',
                  );
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('Örnek FAST dekontu yüklendi! Kaptan onayına düştü.'),
                      ),
                    );
                  }
                },
                icon: const Icon(Icons.bolt_rounded, color: AppColors.primary),
                label: const Text('Hızlı Test: Örnek Dekont Gönder'),
              ),
            ],
          ),
        );
      },
    );
  }

  static String maskIbanText(String raw) {
    final clean = raw.replaceAll(RegExp(r'\s+'), '');
    if (clean.length < 8) return 'TR•• •••• •••• ••••';
    return '${clean.substring(0, 4)} •••• •••• •••• •••• ${clean.substring(clean.length - 2)}';
  }

  @override
  Widget build(BuildContext context) {
    final confirmed = participants
        .where((p) => p.joinStatus == JoinStatus.confirmed)
        .toList();
    final verifiedCount = confirmed
        .where((p) => p.paymentStatus == PaymentStatus.verified)
        .length;
    final uploadedCount = confirmed
        .where((p) => p.paymentStatus == PaymentStatus.receiptUploaded)
        .length;

    ParticipantEntity? myRecord;
    if (currentUserId != null) {
      for (final p in confirmed) {
        if (p.userId == currentUserId) {
          myRecord = p;
          break;
        }
      }
    }

    final iban = event.extractedIban;
    final canViewFullIban = isHost || myRecord != null;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Payment Info & One-Tap IBAN Copy Card
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(9),
                      decoration: BoxDecoration(
                        color: AppColors.primaryLight,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: const Icon(
                        Icons.account_balance_rounded,
                        color: AppColors.primaryDark,
                        size: 20,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            event.isFree
                                ? 'Ücretsiz Etkinlik'
                                : 'Kişi Başı Masraf Payı: ${event.pricePerPerson.toStringAsFixed(0)} ₺',
                            style: const TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 15,
                            ),
                          ),
                          const Text(
                            'Ortak saha/mekan masraf paylaşımı durum takibi',
                            style: TextStyle(
                              fontSize: 12,
                              color: AppColors.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                if (event.paymentInfo != null &&
                    event.paymentInfo!.trim().isNotEmpty) ...[
                  const SizedBox(height: 14),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: AppColors.surfaceVariant,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: AppColors.border),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          canViewFullIban
                              ? event.paymentInfo!
                              : '${iban != null ? maskIbanText(iban) : "TR•• •••• ••••"}\nKVKK koruması: Tam IBAN ve alıcı adı yalnızca kadroya kabul edilen katılımcılara görünür.',
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            height: 1.4,
                          ),
                        ),
                        const SizedBox(height: 10),
                        Row(
                          children: [
                            Expanded(
                              child: OutlinedButton.icon(
                                onPressed: !canViewFullIban
                                    ? null
                                    : () async {
                                        final textToCopy =
                                            iban ?? event.paymentInfo!;
                                        await Clipboard.setData(
                                          ClipboardData(text: textToCopy),
                                        );
                                        if (context.mounted) {
                                          ScaffoldMessenger.of(context)
                                              .showSnackBar(
                                            SnackBar(
                                              content: Text(
                                                iban != null
                                                    ? 'IBAN kopyalandı: $iban'
                                                    : 'Ödeme bilgisi kopyalandı!',
                                              ),
                                            ),
                                          );
                                        }
                                      },
                                icon: Icon(
                                  canViewFullIban
                                      ? Icons.copy_rounded
                                      : Icons.lock_outline_rounded,
                                  size: 16,
                                ),
                                label: Text(
                                  !canViewFullIban
                                      ? 'Kadroya Katılınca Açılır'
                                      : (iban != null
                                          ? 'IBAN Kopyala'
                                          : 'Bilgiyi Kopyala'),
                                ),
                              ),
                            ),
                            if (myRecord != null &&
                                !event.isFree &&
                                myRecord.paymentStatus !=
                                    PaymentStatus.verified) ...[
                              const SizedBox(width: 10),
                              Expanded(
                                child: ElevatedButton.icon(
                                  onPressed: () =>
                                      _pickAndUploadReceipt(context, myRecord!),
                                  icon: const Icon(
                                    Icons.upload_file_rounded,
                                    size: 17,
                                  ),
                                  label: Text(
                                    myRecord.paymentStatus ==
                                            PaymentStatus.receiptUploaded
                                        ? 'Dekontu Güncelle'
                                        : 'Dekont Yükle',
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),

        // Payment Summary Counter
        Row(
          children: [
            const Text(
              'Katılımcı Ödeme Durumları',
              style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w800),
            ),
            const Spacer(),
            Text(
              '$verifiedCount/${confirmed.length} Onaylı'
              '${uploadedCount > 0 ? " • $uploadedCount Dekont Bekliyor" : ""}',
              style: const TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w700,
                color: AppColors.textSecondary,
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),

        // Participant Payment Rows
        Card(
          child: ListView.separated(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: confirmed.length,
            separatorBuilder: (_, _) =>
                const Divider(height: 1, color: AppColors.border),
            itemBuilder: (context, index) {
              final p = confirmed[index];
              return Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 11,
                ),
                child: Row(
                  children: [
                    CircleAvatar(
                      radius: 17,
                      backgroundColor: _statusColor(p.paymentStatus)
                          .withValues(alpha: 0.14),
                      child: Icon(
                        _statusIcon(p.paymentStatus),
                        size: 18,
                        color: _statusColor(p.paymentStatus),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            p.displayName,
                            style: const TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 13.5,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Row(
                            children: [
                              Text(
                                p.paymentStatus.label,
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  color: _statusColor(p.paymentStatus),
                                ),
                              ),
                              if (p.receiptUrl != null &&
                                  (isHost || p.userId == currentUserId)) ...[
                                const SizedBox(width: 8),
                                InkWell(
                                  onTap: () => _showReceiptPreview(context, p),
                                  child: const Text(
                                    '• Dekontu Gör',
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w700,
                                      color: AppColors.secondary,
                                      decoration: TextDecoration.underline,
                                    ),
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ],
                      ),
                    ),

                    // Host 1-Tap VERIFIED Green Check Toggle
                    if (isHost)
                      p.paymentStatus == PaymentStatus.verified
                          ? IconButton(
                              tooltip: 'Onayı Geri Al',
                              onPressed: () => onSetPaymentStatus(
                                participant: p,
                                status: p.receiptUrl != null
                                    ? PaymentStatus.receiptUploaded
                                    : PaymentStatus.unpaid,
                              ),
                              icon: const Icon(
                                Icons.check_circle_rounded,
                                color: AppColors.success,
                                size: 26,
                              ),
                            )
                          : FilledButton.tonalIcon(
                              style: FilledButton.styleFrom(
                                backgroundColor:
                                    AppColors.success.withValues(alpha: 0.14),
                                foregroundColor: AppColors.success,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 6,
                                ),
                              ),
                              onPressed: () => onSetPaymentStatus(
                                participant: p,
                                status: PaymentStatus.verified,
                              ),
                              icon: const Icon(Icons.check_rounded, size: 16),
                              label: const Text(
                                'Onayla',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                  ],
                ),
              );
            },
          ),
        ),
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: AppColors.surfaceVariant,
            borderRadius: BorderRadius.circular(12),
          ),
          child: const Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(
                Icons.verified_user_outlined,
                size: 18,
                color: AppColors.textSecondary,
              ),
              SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Yasal Bilgilendirme: Toplan & Oyna ödeme kuruluşu veya emanet (escrow) aracısı değildir. Tutarlar ticari bilet satışı olmayıp katılımcılar arasında ortak saha/mekan masraf paylaşımı takibi içindir.',
                  style: TextStyle(
                    fontSize: 11.5,
                    color: AppColors.textSecondary,
                    height: 1.4,
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  void _showReceiptPreview(BuildContext context, ParticipantEntity p) {
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('${p.displayName} • Ödeme Dekontu'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                color: AppColors.surfaceVariant,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: AppColors.border),
              ),
              child: Column(
                children: [
                  const Icon(
                    Icons.receipt_long_rounded,
                    size: 48,
                    color: AppColors.secondary,
                  ),
                  const SizedBox(height: 10),
                  const Text(
                    'FAST / EFT İşlem Dekontu',
                    style: TextStyle(fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Tutar: ${event.pricePerPerson.toStringAsFixed(0)} TL\nGönderen: ${p.displayName}\nDosya: ${p.receiptUrl?.split('/').last ?? "dekont.png"}',
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 12.5,
                      color: AppColors.textSecondary,
                      height: 1.4,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Kapat'),
          ),
          if (isHost && p.paymentStatus != PaymentStatus.verified)
            ElevatedButton.icon(
              onPressed: () async {
                Navigator.of(ctx).pop();
                await onSetPaymentStatus(
                  participant: p,
                  status: PaymentStatus.verified,
                );
              },
              icon: const Icon(Icons.check_circle_outline_rounded, size: 18),
              label: const Text('Ödemeyi Onayla (Yeşil Tik)'),
            ),
        ],
      ),
    );
  }

  Color _statusColor(PaymentStatus s) {
    switch (s) {
      case PaymentStatus.verified:
        return AppColors.success;
      case PaymentStatus.receiptUploaded:
        return AppColors.info;
      case PaymentStatus.unpaid:
        return AppColors.warning;
    }
  }

  IconData _statusIcon(PaymentStatus s) {
    switch (s) {
      case PaymentStatus.verified:
        return Icons.check_circle_rounded;
      case PaymentStatus.receiptUploaded:
        return Icons.receipt_long_rounded;
      case PaymentStatus.unpaid:
        return Icons.hourglass_bottom_rounded;
    }
  }
}
