import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import 'package:aheeapp/core/theme/app_colors.dart';
import 'package:aheeapp/core/widgets/brand_logo_picker.dart';
import 'package:aheeapp/core/widgets/rx_qr_widget.dart';
import 'package:aheeapp/features/merchant/domain/entities/merchant_models.dart';
import 'package:aheeapp/features/merchant/presentation/providers/merchant_settings_provider.dart';
import 'package:aheeapp/features/wathaiqi/data/wathaiqi_pdf_exporter.dart';

String _fmtPdfMoney(double value, String symbol) {
  final clean = value == value.roundToDouble()
      ? value.toStringAsFixed(0)
      : value.toStringAsFixed(2);
  return '$clean $symbol';
}

Future<void> exportAndShareMerchantInvoicePdf({
  required BuildContext context,
  required MerchantInvoice invoice,
  required MerchantSettings settings,
}) async {
  final dateStr =
      '${invoice.createdAt.year}-${invoice.createdAt.month.toString().padLeft(2, '0')}-${invoice.createdAt.day.toString().padLeft(2, '0')}';
  final sym = settings.currencySymbol;
  final shortRef =
      invoice.id.length > 8 ? invoice.id.substring(0, 8).toUpperCase() : invoice.id;
  final qrPayload =
      'MUNAZZAM-INV|$shortRef|${settings.storeName}|$dateStr|${invoice.totalAmount.toStringAsFixed(2)}|${invoice.paidAmount.toStringAsFixed(2)}';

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
              width: 580,
              color: Colors.white,
              padding: const EdgeInsets.all(26),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: merchantAccent.withValues(alpha: 0.08),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: merchantAccent.withValues(alpha: 0.35),
                      ),
                    ),
                    child: Row(
                      children: [
                        BrandLogoAvatar(
                          logoBase64: settings.storeLogoBase64,
                          fallbackIcon: Icons.storefront_rounded,
                          accentColor: merchantAccent,
                          size: 54,
                          borderRadius: 12,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                settings.storeName,
                                style: const TextStyle(
                                  fontSize: 18,
                                  fontWeight: FontWeight.bold,
                                  color: Colors.black87,
                                ),
                              ),
                              if (settings.contactPhone.isNotEmpty)
                                Text(
                                  'هاتف: ${settings.contactPhone}',
                                  style: const TextStyle(
                                    fontSize: 12,
                                    color: Colors.black54,
                                  ),
                                ),
                              Text(
                                '${invoice.invoiceType.label} · مرجع #$shortRef',
                                style: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.bold,
                                  color: merchantAccent,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Text(
                              dateStr,
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.bold,
                                color: Colors.black87,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 3,
                              ),
                              decoration: BoxDecoration(
                                color: invoice.paymentType == MerchantPaymentType.cash
                                    ? AppColors.statusActive.withValues(alpha: 0.14)
                                    : AppColors.statusWarning.withValues(alpha: 0.16),
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: Text(
                                invoice.paymentType.label,
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.bold,
                                  color: invoice.paymentType == MerchantPaymentType.cash
                                      ? AppColors.statusActive
                                      : AppColors.statusWarning,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF9FAFB),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: const Color(0xFFE5E7EB)),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            'الطرف: ${invoice.partyName.isEmpty ? "عميل نقدي" : invoice.partyName}',
                            style: const TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.bold,
                              color: Colors.black87,
                            ),
                          ),
                        ),
                        Text(
                          'عدد الأصناف: ${invoice.items.length}',
                          style: const TextStyle(
                            fontSize: 12,
                            color: Colors.black54,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                    decoration: const BoxDecoration(
                      color: merchantAccent,
                      borderRadius: BorderRadius.vertical(
                        top: Radius.circular(8),
                      ),
                    ),
                    child: const Row(
                      children: [
                        Expanded(
                          flex: 4,
                          child: Text(
                            'الصنف',
                            style: TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.bold,
                              fontSize: 12,
                            ),
                          ),
                        ),
                        Expanded(
                          flex: 2,
                          child: Text(
                            'الكمية',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.bold,
                              fontSize: 12,
                            ),
                          ),
                        ),
                        Expanded(
                          flex: 2,
                          child: Text(
                            'السعر',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.bold,
                              fontSize: 12,
                            ),
                          ),
                        ),
                        Expanded(
                          flex: 3,
                          child: Text(
                            'الإجمالي',
                            textAlign: TextAlign.left,
                            style: TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.bold,
                              fontSize: 12,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  Container(
                    decoration: BoxDecoration(
                      border: Border.all(color: const Color(0xFFE5E7EB)),
                      borderRadius: const BorderRadius.vertical(
                        bottom: Radius.circular(8),
                      ),
                    ),
                    child: Column(
                      children: List.generate(invoice.items.length, (i) {
                        final line = invoice.items[i];
                        return Container(
                          color: i.isEven ? Colors.white : const Color(0xFFF9FAFB),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 8,
                          ),
                          child: Row(
                            children: [
                              Expanded(
                                flex: 4,
                                child: Text(
                                  line.productName,
                                  style: const TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                    color: Colors.black87,
                                  ),
                                ),
                              ),
                              Expanded(
                                flex: 2,
                                child: Text(
                                  '${line.qty}',
                                  textAlign: TextAlign.center,
                                  style: const TextStyle(
                                    fontSize: 12,
                                    color: Colors.black87,
                                  ),
                                ),
                              ),
                              Expanded(
                                flex: 2,
                                child: Text(
                                  _fmtPdfMoney(line.unitPrice, sym),
                                  textAlign: TextAlign.center,
                                  style: const TextStyle(
                                    fontSize: 11.5,
                                    color: Colors.black54,
                                  ),
                                ),
                              ),
                              Expanded(
                                flex: 3,
                                child: Text(
                                  _fmtPdfMoney(line.subtotal, sym),
                                  textAlign: TextAlign.left,
                                  style: const TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.bold,
                                    color: Colors.black87,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        );
                      }),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF8FAFC),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: const Color(0xFFE5E7EB)),
                        ),
                        child: Column(
                          children: [
                            RxQrCodeView(data: qrPayload, size: 96),
                            const SizedBox(height: 4),
                            const Text(
                              'رمز التحقق',
                              style: TextStyle(
                                fontSize: 9.5,
                                color: Colors.black54,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Container(
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: const Color(0xFFFFFBEB),
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(
                              color: merchantAccent.withValues(alpha: 0.35),
                            ),
                          ),
                          child: Column(
                            children: [
                              _SummaryLine(
                                label: 'الإجمالي الكلي',
                                value: _fmtPdfMoney(invoice.totalAmount, sym),
                                bold: true,
                                color: Colors.black87,
                              ),
                              const SizedBox(height: 6),
                              _SummaryLine(
                                label: 'المدفوع',
                                value: _fmtPdfMoney(invoice.paidAmount, sym),
                                color: AppColors.statusActive,
                              ),
                              const SizedBox(height: 6),
                              _SummaryLine(
                                label: 'المتبقي',
                                value: _fmtPdfMoney(invoice.remainingAmount, sym),
                                bold: invoice.remainingAmount > 0,
                                color: invoice.remainingAmount > 0
                                    ? AppColors.statusExpired
                                    : Colors.black54,
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Column(
                        children: [
                          DigitalStampBadge(
                            stampBase64: settings.storeStampBase64,
                            entityName: settings.storeName,
                            accentColor: merchantAccent,
                            size: 82,
                          ),
                          const SizedBox(height: 4),
                          const Text(
                            'الختم الرقمي',
                            style: TextStyle(
                              fontSize: 9.5,
                              color: Colors.black54,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                  if (invoice.notes.trim().isNotEmpty) ...[
                    const SizedBox(height: 10),
                    Text(
                      'ملاحظات: ${invoice.notes}',
                      style: const TextStyle(
                        fontSize: 11.5,
                        color: Colors.black54,
                      ),
                    ),
                  ],
                  const SizedBox(height: 14),
                  const Text(
                    'صُدّر من تطبيق مُنظّم — نظام التاجر الذكي',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 10.5, color: Colors.black45),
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
      '${tempDir.path}/munazzam_inv_${invoice.createdAt.millisecondsSinceEpoch}.pdf',
    );
    await file.writeAsBytes(pdfBytes, flush: true);

    await SharePlus.instance.share(
      ShareParams(
        files: [
          XFile(
            file.path,
            mimeType: 'application/pdf',
            name: 'munazzam_invoice_$dateStr.pdf',
          ),
        ],
        subject: '${invoice.invoiceType.label} — ${settings.storeName}',
        text:
            '${invoice.invoiceType.label} من ${settings.storeName} بقيمة ${_fmtPdfMoney(invoice.totalAmount, sym)}',
      ),
    );
  } finally {
    entry.remove();
  }
}

class _SummaryLine extends StatelessWidget {
  final String label;
  final String value;
  final Color color;
  final bool bold;

  const _SummaryLine({
    required this.label,
    required this.value,
    required this.color,
    this.bold = false,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          label,
          style: TextStyle(
            fontSize: bold ? 13 : 12,
            fontWeight: bold ? FontWeight.bold : FontWeight.w600,
            color: Colors.black87,
          ),
        ),
        Text(
          value,
          style: TextStyle(
            fontSize: bold ? 14 : 12.5,
            fontWeight: FontWeight.bold,
            color: color,
          ),
        ),
      ],
    );
  }
}
