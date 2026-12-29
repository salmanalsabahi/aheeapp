import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import 'package:aheeapp/core/theme/app_colors.dart';
import 'package:aheeapp/core/widgets/brand_logo_picker.dart';
import 'package:aheeapp/core/widgets/rx_qr_widget.dart';
import 'package:aheeapp/features/wathaiqi/data/rx_share_codec.dart';
import 'package:aheeapp/features/wathaiqi/data/wathaiqi_pdf_exporter.dart';

Future<void> exportAndShareRxPdf({
  required BuildContext context,
  required String patientName,
  required String drugTitle,
  required String dosage,
  required int durationDays,
  String reminderTime = '09:00',
  String sourceLabel = 'العيادة',
  String sourcePhone = '',
  String logoBase64 = '',
  String stampBase64 = '',
}) async {
  final rxToken = RxShareCodec.encode(
    title: drugTitle,
    dosage: dosage,
    durationDays: durationDays,
    reminderTime: reminderTime,
    sourceLabel: sourceLabel,
    sourcePhone: sourcePhone,
  );

  final now = DateTime.now();
  final dateStr =
      '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';

  final boundaryKey = GlobalKey();
  final overlay = Overlay.of(context);
  final entry = OverlayEntry(
    builder: (_) => Positioned(
      left: -4000,
      top: 0,
      child: Material(
        color: Colors.white,
        child: Directionality(
          textDirection: TextDirection.rtl,
          child: RepaintBoundary(
            key: boundaryKey,
            child: Container(
              width: 560,
              color: Colors.white,
              padding: const EdgeInsets.all(28),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: AppColors.primary.withValues(alpha: 0.08),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: AppColors.primary.withValues(alpha: 0.25),
                      ),
                    ),
                    child: Row(
                      children: [
                        if (logoBase64.trim().isNotEmpty)
                          BrandLogoAvatar(
                            logoBase64: logoBase64,
                            fallbackIcon: Icons.medication_rounded,
                            accentColor: AppColors.primary,
                            size: 48,
                            borderRadius: 10,
                          )
                        else
                          Container(
                            width: 44,
                            height: 44,
                            decoration: BoxDecoration(
                              color: AppColors.primary,
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: const Icon(
                              Icons.medication_rounded,
                              color: Colors.white,
                              size: 26,
                            ),
                          ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'وصفة دوائية وتنبيه ذكي — تطبيق مُنظّم',
                                style: TextStyle(
                                  fontSize: 17,
                                  fontWeight: FontWeight.bold,
                                  color: Colors.black87,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                'المصدر: $sourceLabel · التاريخ: $dateStr',
                                style: const TextStyle(
                                  fontSize: 12,
                                  color: Colors.black54,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 18),
                  _PdfInfoRow(label: 'اسم المريض', value: patientName),
                  _PdfInfoRow(label: 'الدواء / العلاج', value: drugTitle),
                  _PdfInfoRow(
                    label: 'تعليمات الجرعة',
                    value: dosage.isEmpty ? 'حسب إرشاد الطبيب' : dosage,
                  ),
                  _PdfInfoRow(
                    label: 'مدة الاستخدام',
                    value: '$durationDays أيام (تنبيه مقترح: $reminderTime)',
                  ),
                  const SizedBox(height: 18),
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF8FAFC),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: Colors.grey.withValues(alpha: 0.3),
                      ),
                    ),
                    child: Column(
                      children: [
                        RxQrCodeView(
                          data: rxToken,
                          size: 164,
                        ),
                        const SizedBox(height: 10),
                        const Text(
                          'للمريض: افتح تطبيق «مُنظّم» ← وثائقي ← «استيراد وصفة»',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.bold,
                            color: AppColors.primary,
                          ),
                        ),
                        const SizedBox(height: 4),
                        const Text(
                          'يمكنك مسح صورة هذه الروشتة بالذكاء الاصطناعي أو لصق الكود التالي لتفعيل منبّه الجرعات يومياً:',
                          textAlign: TextAlign.center,
                          style: TextStyle(fontSize: 11, color: Colors.black54),
                        ),
                        const SizedBox(height: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 6,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(
                              color: Colors.grey.withValues(alpha: 0.3),
                            ),
                          ),
                          child: Text(
                            rxToken,
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              fontSize: 9.5,
                              color: Colors.black87,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      const Expanded(
                        child: Text(
                          'صُدّر من تطبيق مُنظّم · يدعم التذكير التلقائي بإعادة الشراء',
                          style: TextStyle(fontSize: 10.5, color: Colors.black54),
                        ),
                      ),
                      const SizedBox(width: 12),
                      DigitalStampBadge(
                        stampBase64: stampBase64,
                        entityName: sourceLabel,
                        accentColor: AppColors.primary,
                        size: 76,
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    ),
  );

  overlay.insert(entry);
  try {
    await Future<void>.delayed(const Duration(milliseconds: 120));
    final Uint8List pdfBytes = await captureBoundaryToPdfBytes(boundaryKey);
    final tempDir = await getTemporaryDirectory();
    final file = File(
      '${tempDir.path}/munazzam_rx_${now.millisecondsSinceEpoch}.pdf',
    );
    await file.writeAsBytes(pdfBytes, flush: true);

    await SharePlus.instance.share(
      ShareParams(
        files: [
          XFile(
            file.path,
            mimeType: 'application/pdf',
            name: 'munazzam_rx_$dateStr.pdf',
          ),
        ],
        subject: 'روشتة طبية مع رمز QR — $drugTitle',
        text: RxShareCodec.buildShareMessage(
          patientName: patientName,
          drugTitle: drugTitle,
          dosage: dosage,
          durationDays: durationDays,
          reminderTime: reminderTime,
          sourceLabel: sourceLabel,
          sourcePhone: sourcePhone,
        ),
      ),
    );
  } finally {
    entry.remove();
  }
}

class _PdfInfoRow extends StatelessWidget {
  final String label;
  final String value;

  const _PdfInfoRow({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: Colors.grey.withValues(alpha: 0.25)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 115,
            child: Text(
              label,
              style: const TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.bold,
                color: Colors.black54,
              ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: const TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.bold,
                color: Colors.black87,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
