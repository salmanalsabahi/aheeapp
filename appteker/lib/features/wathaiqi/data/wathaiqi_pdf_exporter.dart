import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import 'package:aheeapp/core/theme/app_colors.dart';
import 'package:aheeapp/features/wathaiqi/data/hijri_converter.dart';
import 'package:aheeapp/features/wathaiqi/data/wathaiqi_presets.dart';
import 'package:aheeapp/features/wathaiqi/domain/entities/wathaiqi_document.dart';
import 'package:aheeapp/features/wathaiqi/presentation/screens/wathaiqi_main_layout_screen.dart';

/// Builds a valid PDF 1.4 binary file from a painted [RenderRepaintBoundary].
/// Uses Flutter's native text shaping so Arabic RTL typography & tables
/// render crisply in every PDF viewer without external font issues.
Future<Uint8List> captureBoundaryToPdfBytes(GlobalKey boundaryKey) async {
  final boundary =
      boundaryKey.currentContext?.findRenderObject() as RenderRepaintBoundary?;
  if (boundary == null) {
    throw StateError('RepaintBoundary is not ready yet.');
  }

  final ui.Image image = await boundary.toImage(pixelRatio: 2.2);
  final ByteData? rgbaData =
      await image.toByteData(format: ui.ImageByteFormat.rawRgba);
  if (rgbaData == null) {
    throw StateError('Failed to extract image bytes for PDF.');
  }

  final int imgW = image.width;
  final int imgH = image.height;
  final Uint8List rgba = rgbaData.buffer.asUint8List();

  // Convert RGBA to 24-bit RGB blended over a white background (#FFFFFF)
  final Uint8List rgb = Uint8List(imgW * imgH * 3);
  int srcIdx = 0;
  int dstIdx = 0;
  final int totalPixels = imgW * imgH;
  for (int i = 0; i < totalPixels; i++) {
    final int r = rgba[srcIdx];
    final int g = rgba[srcIdx + 1];
    final int b = rgba[srcIdx + 2];
    final int a = rgba[srcIdx + 3];
    if (a == 255) {
      rgb[dstIdx] = r;
      rgb[dstIdx + 1] = g;
      rgb[dstIdx + 2] = b;
    } else if (a == 0) {
      rgb[dstIdx] = 255;
      rgb[dstIdx + 1] = 255;
      rgb[dstIdx + 2] = 255;
    } else {
      rgb[dstIdx] = ((r * a) + (255 * (255 - a))) ~/ 255;
      rgb[dstIdx + 1] = ((g * a) + (255 * (255 - a))) ~/ 255;
      rgb[dstIdx + 2] = ((b * a) + (255 * (255 - a))) ~/ 255;
    }
    srcIdx += 4;
    dstIdx += 3;
  }

  final List<int> compressedRgb = zlib.encode(rgb);

  const double pageW = 595.0; // Standard A4 width in PDF points
  final double pageH = ((pageW * imgH) / imgW).ceilToDouble();

  final BytesBuilder pdf = BytesBuilder();
  void writeAscii(String text) {
    pdf.add(ascii.encode(text));
  }

  writeAscii('%PDF-1.4\n%\xE2\xE3\xCF\xD3\n');

  final List<int> offsets = [];

  // Object 1: Catalog
  offsets.add(pdf.length);
  writeAscii('1 0 obj\n<< /Type /Catalog /Pages 2 0 R >>\nendobj\n');

  // Object 2: Pages
  offsets.add(pdf.length);
  writeAscii('2 0 obj\n<< /Type /Pages /Kids [3 0 R] /Count 1 >>\nendobj\n');

  // Object 3: Page
  offsets.add(pdf.length);
  writeAscii(
    '3 0 obj\n'
    '<< /Type /Page /Parent 2 0 R /MediaBox [0 0 ${pageW.toStringAsFixed(2)} ${pageH.toStringAsFixed(2)}] '
    '/Resources << /XObject << /Im0 4 0 R >> >> /Contents 5 0 R >>\n'
    'endobj\n',
  );

  // Object 4: Image XObject
  offsets.add(pdf.length);
  writeAscii(
    '4 0 obj\n'
    '<< /Type /XObject /Subtype /Image /Width $imgW /Height $imgH '
    '/ColorSpace /DeviceRGB /BitsPerComponent 8 /Filter /FlateDecode '
    '/Length ${compressedRgb.length} >>\n'
    'stream\n',
  );
  pdf.add(compressedRgb);
  writeAscii('\nendstream\nendobj\n');

  // Object 5: Page Content Stream
  final String contentCmd =
      'q ${pageW.toStringAsFixed(2)} 0 0 ${pageH.toStringAsFixed(2)} 0 0 cm /Im0 Do Q\n';
  final List<int> contentBytes = ascii.encode(contentCmd);
  offsets.add(pdf.length);
  writeAscii('5 0 obj\n<< /Length ${contentBytes.length} >>\nstream\n');
  pdf.add(contentBytes);
  writeAscii('endstream\nendobj\n');

  // Cross-reference table
  final int xrefOffset = pdf.length;
  writeAscii('xref\n0 6\n0000000000 65535 f \n');
  for (final int offset in offsets) {
    final String padded = offset.toString().padLeft(10, '0');
    writeAscii('$padded 00000 n \n');
  }

  writeAscii(
    'trailer\n<< /Size 6 /Root 1 0 R >>\n'
    'startxref\n$xrefOffset\n%%EOF\n',
  );

  return pdf.toBytes();
}

/// Opens the printable PDF preview sheet for the Sinking Fund (صندوق التجديدات)
/// and allows 1-tap PDF export / print / share.
Future<void> showWathaiqiFinancialPdfPreview({
  required BuildContext context,
  required List<MonthlyForecastBucket> forecast,
  required double annualBase,
  required double annualBuffered,
  required double monthlyContribution,
  required double seedCushion,
  required double bufferRate,
  required String currency,
}) async {
  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Theme.of(context).scaffoldBackgroundColor,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (ctx) => _FinancialPdfPreviewSheet(
      forecast: forecast,
      annualBase: annualBase,
      annualBuffered: annualBuffered,
      monthlyContribution: monthlyContribution,
      seedCushion: seedCushion,
      bufferRate: bufferRate,
      currency: currency,
    ),
  );
}

class _FinancialPdfPreviewSheet extends StatefulWidget {
  final List<MonthlyForecastBucket> forecast;
  final double annualBase;
  final double annualBuffered;
  final double monthlyContribution;
  final double seedCushion;
  final double bufferRate;
  final String currency;

  const _FinancialPdfPreviewSheet({
    required this.forecast,
    required this.annualBase,
    required this.annualBuffered,
    required this.monthlyContribution,
    required this.seedCushion,
    required this.bufferRate,
    required this.currency,
  });

  @override
  State<_FinancialPdfPreviewSheet> createState() =>
      _FinancialPdfPreviewSheetState();
}

class _FinancialPdfPreviewSheetState extends State<_FinancialPdfPreviewSheet> {
  final GlobalKey _boundaryKey = GlobalKey();
  bool _exporting = false;

  String _buildPlainTextSummary() {
    final sb = StringBuffer();
    sb.writeln('تقرير خطة صندوق التجديدات (12 شهراً) — تطبيق وثائقي');
    sb.writeln(
      'تاريخ التقرير: ${WathaiqiDocument.formatIsoDate(DateTime.now())}',
    );
    sb.writeln('----------------------------------------');
    sb.writeln(
      '• الادخار الشهري المقترح: ${formatWathaiqiCurrency(widget.monthlyContribution, widget.currency)}',
    );
    sb.writeln(
      '• رصيد البداية المقترح: ${formatWathaiqiCurrency(widget.seedCushion, widget.currency)}',
    );
    sb.writeln(
      '• إجمالي التزامات 12 شهراً: ${formatWathaiqiCurrency(widget.annualBase, widget.currency)} (مع هامش الأمان ${(widget.bufferRate * 100).round()}%: ${formatWathaiqiCurrency(widget.annualBuffered, widget.currency)})',
    );
    sb.writeln('----------------------------------------');
    double cumulative = widget.seedCushion;
    for (final b in widget.forecast) {
      cumulative = cumulative + widget.monthlyContribution - b.totalCost;
      sb.writeln(
        '• ${b.fullLabel} (${b.count} التزام): ادخار +${widget.monthlyContribution.round()} | استحقاق -${b.totalCost.round()} | الرصيد: ${formatWathaiqiCurrency(cumulative, widget.currency)}',
      );
    }
    return sb.toString();
  }

  Future<void> _exportAndSharePdf() async {
    if (_exporting) return;
    setState(() => _exporting = true);
    try {
      await Future<void>.delayed(const Duration(milliseconds: 60));
      final Uint8List pdfBytes = await captureBoundaryToPdfBytes(_boundaryKey);
      final Directory tempDir = await getTemporaryDirectory();
      final String dateStamp = WathaiqiDocument.formatIsoDate(DateTime.now());
      final File pdfFile = File(
        '${tempDir.path}/wathaiqi_financial_plan_$dateStamp.pdf',
      );
      await pdfFile.writeAsBytes(pdfBytes, flush: true);

      await SharePlus.instance.share(
        ShareParams(
          files: [
            XFile(
              pdfFile.path,
              mimeType: 'application/pdf',
              name: 'wathaiqi_financial_plan_$dateStamp.pdf',
            ),
          ],
          subject: 'خطة صندوق التجديدات (12 شهراً) — وثائقي',
          text: 'مرفق ملف PDF لخطة صندوق التجديدات من تطبيق وثائقي.',
        ),
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('تعذر تصدير ملف PDF: $e')),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _exporting = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final hijriNow = gregorianToHijri(now).formatArabic();

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Column(
        children: [
          // Top toolbar
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
            child: Row(
              children: [
                const Icon(
                  Icons.picture_as_pdf,
                  color: wathaiqiPrimaryColor,
                ),
                const SizedBox(width: 8),
                const Expanded(
                  child: Text(
                    'معاينة وطباعة تقرير صندوق التجديدات (PDF)',
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 15,
                    ),
                  ),
                ),
                IconButton(
                  tooltip: 'نسخ التقرير كنص',
                  onPressed: () async {
                    await Clipboard.setData(
                      ClipboardData(text: _buildPlainTextSummary()),
                    );
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text('تم نسخ التقرير المالي إلى الحافظة.'),
                        ),
                      );
                    }
                  },
                  icon: const Icon(Icons.copy_outlined, size: 20),
                ),
                IconButton(
                  tooltip: 'إغلاق',
                  onPressed: () => Navigator.of(context).pop(),
                  icon: const Icon(Icons.close),
                ),
              ],
            ),
          ),
          const Divider(height: 1),

          // Printable A4 Document Preview inside RepaintBoundary
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(14),
              child: RepaintBoundary(
                key: _boundaryKey,
                child: Container(
                  color: Colors.white,
                  padding: const EdgeInsets.all(20),
                  child: DefaultTextStyle(
                    style: const TextStyle(
                      color: Color(0xFF1A1916),
                      fontFamily: 'Cairo',
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // Header banner
                        Container(
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(
                            color: const Color(0xFFF3F8F5),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: wathaiqiPrimaryColor.withValues(alpha: 0.3),
                            ),
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              const Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'وثائقي — خطة صندوق التجديدات (12 شهراً)',
                                      style: TextStyle(
                                        fontSize: 16,
                                        fontWeight: FontWeight.bold,
                                        color: wathaiqiPrimaryColor,
                                      ),
                                    ),
                                    SizedBox(height: 4),
                                    Text(
                                      'جدول الادخار الشهري واستحقاقات تجديد الوثائق والالتزامات',
                                      style: TextStyle(
                                        fontSize: 11,
                                        color: Color(0xFF52504A),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.end,
                                children: [
                                  Text(
                                    WathaiqiDocument.formatIsoDate(now),
                                    style: const TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.bold,
                                      color: Color(0xFF1A1916),
                                    ),
                                  ),
                                  Text(
                                    hijriNow,
                                    style: const TextStyle(
                                      fontSize: 10,
                                      color: Color(0xFF52504A),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 14),

                        // KPI Summary Row
                        Row(
                          children: [
                            Expanded(
                              child: _PdfSummaryBox(
                                label: 'الادخار الشهري المطلوب',
                                value: formatWathaiqiCurrency(
                                  widget.monthlyContribution,
                                  widget.currency,
                                ),
                                highlight: true,
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: _PdfSummaryBox(
                                label: 'رصيد بداية مقترح',
                                value: formatWathaiqiCurrency(
                                  widget.seedCushion,
                                  widget.currency,
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: _PdfSummaryBox(
                                label:
                                    'إجمالي السنة (+${(widget.bufferRate * 100).round()}%)',
                                value: formatWathaiqiCurrency(
                                  widget.annualBuffered,
                                  widget.currency,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 16),

                        const Text(
                          'الجدول الزمني للتدفقات النقدية (12 شهراً)',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.bold,
                            color: Color(0xFF1A1916),
                          ),
                        ),
                        const SizedBox(height: 8),

                        // Table Header
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 8,
                          ),
                          decoration: const BoxDecoration(
                            color: wathaiqiPrimaryColor,
                            borderRadius: BorderRadius.vertical(
                              top: Radius.circular(8),
                            ),
                          ),
                          child: const Row(
                            children: [
                              Expanded(
                                flex: 3,
                                child: Text(
                                  'الشهر',
                                  style: TextStyle(
                                    color: Colors.white,
                                    fontWeight: FontWeight.bold,
                                    fontSize: 11,
                                  ),
                                ),
                              ),
                              Expanded(
                                flex: 2,
                                child: Text(
                                  'الادخار',
                                  style: TextStyle(
                                    color: Colors.white,
                                    fontWeight: FontWeight.bold,
                                    fontSize: 11,
                                  ),
                                ),
                              ),
                              Expanded(
                                flex: 2,
                                child: Text(
                                  'الاستحقاق',
                                  style: TextStyle(
                                    color: Colors.white,
                                    fontWeight: FontWeight.bold,
                                    fontSize: 11,
                                  ),
                                ),
                              ),
                              Expanded(
                                flex: 2,
                                child: Text(
                                  'رصيد الصندوق',
                                  textAlign: TextAlign.left,
                                  style: TextStyle(
                                    color: Colors.white,
                                    fontWeight: FontWeight.bold,
                                    fontSize: 11,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),

                        // Table Rows
                        Container(
                          decoration: BoxDecoration(
                            border: Border.all(color: const Color(0xFFE0DDD5)),
                            borderRadius: const BorderRadius.vertical(
                              bottom: Radius.circular(8),
                            ),
                          ),
                          child: Column(
                            children: () {
                              double cumulative = widget.seedCushion;
                              return List.generate(widget.forecast.length, (i) {
                                final b = widget.forecast[i];
                                cumulative = cumulative +
                                    widget.monthlyContribution -
                                    b.totalCost;
                                final isEven = i.isEven;
                                final itemNames = b.items
                                    .map((e) => e.title)
                                    .join('، ');
                                return Container(
                                  color: isEven
                                      ? Colors.white
                                      : const Color(0xFFF9F8F5),
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 7,
                                  ),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        children: [
                                          Expanded(
                                            flex: 3,
                                            child: Text(
                                              '${b.fullLabel} (${b.count})',
                                              style: const TextStyle(
                                                fontWeight: FontWeight.bold,
                                                fontSize: 11,
                                                color: Color(0xFF1A1916),
                                              ),
                                            ),
                                          ),
                                          Expanded(
                                            flex: 2,
                                            child: Text(
                                              '+${widget.monthlyContribution.round()}',
                                              style: const TextStyle(
                                                fontSize: 11,
                                                color: wathaiqiPrimaryColor,
                                                fontWeight: FontWeight.w600,
                                              ),
                                            ),
                                          ),
                                          Expanded(
                                            flex: 2,
                                            child: Text(
                                              b.totalCost > 0
                                                  ? '-${b.totalCost.round()}'
                                                  : '0',
                                              style: TextStyle(
                                                fontSize: 11,
                                                color: b.totalCost > 0
                                                    ? const Color(0xFFB83227)
                                                    : const Color(0xFF85827A),
                                                fontWeight: b.totalCost > 0
                                                    ? FontWeight.bold
                                                    : FontWeight.normal,
                                              ),
                                            ),
                                          ),
                                          Expanded(
                                            flex: 2,
                                            child: Text(
                                              formatWathaiqiCurrency(
                                                cumulative,
                                                widget.currency,
                                              ),
                                              textAlign: TextAlign.left,
                                              style: const TextStyle(
                                                fontWeight: FontWeight.bold,
                                                fontSize: 11,
                                                color: Color(0xFF1A1916),
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                      if (itemNames.isNotEmpty)
                                        Padding(
                                          padding:
                                              const EdgeInsets.only(top: 2),
                                          child: Text(
                                            'الوثائق: $itemNames',
                                            style: const TextStyle(
                                              fontSize: 10,
                                              color: Color(0xFF52504A),
                                            ),
                                          ),
                                        ),
                                    ],
                                  ),
                                );
                              });
                            }(),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),

          // Bottom Action Bar
          Container(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 16),
            decoration: BoxDecoration(
              color: Theme.of(context).cardColor,
              border: Border(
                top: BorderSide(color: Colors.grey.withValues(alpha: 0.2)),
              ),
            ),
            child: SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: _exporting ? null : _exportAndSharePdf,
                style: FilledButton.styleFrom(
                  backgroundColor: wathaiqiPrimaryColor,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                icon: _exporting
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const Icon(Icons.picture_as_pdf),
                label: Text(
                  _exporting
                      ? 'جاري تجهيز ملف PDF...'
                      : 'تصدير ومشاركة / طباعة ملف PDF',
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 14,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Opens the printable PDF preview sheet for the Emergency Reference Card
/// (بطاقة الطوارئ المرجعية).
Future<void> showWathaiqiEmergencyPdfPreview({
  required BuildContext context,
  required List<WathaiqiDocument> documents,
  required bool maskNumbers,
}) async {
  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Theme.of(context).scaffoldBackgroundColor,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (ctx) => _EmergencyPdfPreviewSheet(
      documents: documents,
      initialMasked: maskNumbers,
    ),
  );
}

class _EmergencyPdfPreviewSheet extends StatefulWidget {
  final List<WathaiqiDocument> documents;
  final bool initialMasked;

  const _EmergencyPdfPreviewSheet({
    required this.documents,
    required this.initialMasked,
  });

  @override
  State<_EmergencyPdfPreviewSheet> createState() =>
      _EmergencyPdfPreviewSheetState();
}

class _EmergencyPdfPreviewSheetState extends State<_EmergencyPdfPreviewSheet> {
  final GlobalKey _boundaryKey = GlobalKey();
  late bool _masked;
  bool _exporting = false;

  @override
  void initState() {
    super.initState();
    _masked = widget.initialMasked;
  }

  Future<void> _exportAndSharePdf() async {
    if (_exporting) return;
    setState(() => _exporting = true);
    try {
      await Future<void>.delayed(const Duration(milliseconds: 60));
      final Uint8List pdfBytes = await captureBoundaryToPdfBytes(_boundaryKey);
      final Directory tempDir = await getTemporaryDirectory();
      final String dateStamp = WathaiqiDocument.formatIsoDate(DateTime.now());
      final File pdfFile = File(
        '${tempDir.path}/wathaiqi_emergency_card_$dateStamp.pdf',
      );
      await pdfFile.writeAsBytes(pdfBytes, flush: true);

      await SharePlus.instance.share(
        ShareParams(
          files: [
            XFile(
              pdfFile.path,
              mimeType: 'application/pdf',
              name: 'wathaiqi_emergency_card_$dateStamp.pdf',
            ),
          ],
          subject: 'بطاقة الطوارئ المرجعية — وثائقي',
          text: 'مرفق ملف PDF لبطاقة الطوارئ المرجعية من تطبيق وثائقي.',
        ),
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('تعذر تصدير ملف PDF: $e')),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _exporting = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
            child: Row(
              children: [
                const Icon(
                  Icons.picture_as_pdf,
                  color: wathaiqiPrimaryColor,
                ),
                const SizedBox(width: 8),
                const Expanded(
                  child: Text(
                    'معاينة وطباعة بطاقة الطوارئ (PDF)',
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 15,
                    ),
                  ),
                ),
                TextButton.icon(
                  onPressed: () => setState(() => _masked = !_masked),
                  icon: Icon(
                    _masked
                        ? Icons.visibility_outlined
                        : Icons.visibility_off_outlined,
                    size: 18,
                  ),
                  label: Text(
                    _masked ? 'إظهار الأرقام' : 'إخفاء الأرقام',
                    style: const TextStyle(fontSize: 12),
                  ),
                ),
                IconButton(
                  onPressed: () => Navigator.of(context).pop(),
                  icon: const Icon(Icons.close),
                ),
              ],
            ),
          ),
          const Divider(height: 1),
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(14),
              child: RepaintBoundary(
                key: _boundaryKey,
                child: Container(
                  color: Colors.white,
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF3F8F5),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: wathaiqiPrimaryColor.withValues(alpha: 0.3),
                          ),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'وثائقي — بطاقة الطوارئ المرجعية',
                                    style: TextStyle(
                                      fontSize: 16,
                                      fontWeight: FontWeight.bold,
                                      color: wathaiqiPrimaryColor,
                                    ),
                                  ),
                                  SizedBox(height: 4),
                                  Text(
                                    'سجل مرجعي سريع للوثائق والبيانات الصحية والطوارئ',
                                    style: TextStyle(
                                      fontSize: 11,
                                      color: Color(0xFF52504A),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            Text(
                              WathaiqiDocument.formatIsoDate(now),
                              style: const TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.bold,
                                color: Color(0xFF1A1916),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 14),
                      if (widget.documents.isEmpty)
                        const Padding(
                          padding: EdgeInsets.all(16),
                          child: Text(
                            'لا توجد وثائق مسجلة في بطاقة الطوارئ.',
                            style: TextStyle(color: AppColors.textSecondary),
                          ),
                        )
                      else
                        Container(
                          decoration: BoxDecoration(
                            border: Border.all(color: const Color(0xFFE0DDD5)),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Column(
                            children: List.generate(
                              widget.documents.length,
                              (index) {
                                final d = widget.documents[index];
                                return Container(
                                  color: index.isEven
                                      ? Colors.white
                                      : const Color(0xFFF9F8F5),
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 12,
                                    vertical: 10,
                                  ),
                                  child: Row(
                                    children: [
                                      Expanded(
                                        flex: 3,
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              d.title,
                                              style: const TextStyle(
                                                fontWeight: FontWeight.bold,
                                                fontSize: 12,
                                                color: Color(0xFF1A1916),
                                              ),
                                            ),
                                            Text(
                                              '${d.holder} · ${d.issuer ?? d.category.arabicLabel}',
                                              style: const TextStyle(
                                                fontSize: 10,
                                                color: Color(0xFF52504A),
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                      Expanded(
                                        flex: 2,
                                        child: Text(
                                          d.maskedNumber(masked: _masked),
                                          style: const TextStyle(
                                            fontWeight: FontWeight.bold,
                                            fontSize: 11,
                                            color: wathaiqiPrimaryColor,
                                          ),
                                        ),
                                      ),
                                      Expanded(
                                        flex: 2,
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.end,
                                          children: [
                                            Text(
                                              WathaiqiDocument.formatIsoDate(
                                                d.expiryDate,
                                              ),
                                              style: const TextStyle(
                                                fontWeight: FontWeight.bold,
                                                fontSize: 11,
                                                color: Color(0xFF1A1916),
                                              ),
                                            ),
                                            Text(
                                              gregorianToHijri(d.expiryDate)
                                                  .formatArabic(),
                                              style: const TextStyle(
                                                fontSize: 9,
                                                color: Color(0xFF52504A),
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ],
                                  ),
                                );
                              },
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          Container(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 16),
            decoration: BoxDecoration(
              color: Theme.of(context).cardColor,
              border: Border(
                top: BorderSide(color: Colors.grey.withValues(alpha: 0.2)),
              ),
            ),
            child: SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: _exporting ? null : _exportAndSharePdf,
                style: FilledButton.styleFrom(
                  backgroundColor: wathaiqiPrimaryColor,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                icon: _exporting
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const Icon(Icons.picture_as_pdf),
                label: Text(
                  _exporting
                      ? 'جاري تجهيز ملف PDF...'
                      : 'تصدير ومشاركة / طباعة ملف PDF',
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 14,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _PdfSummaryBox extends StatelessWidget {
  final String label;
  final String value;
  final bool highlight;

  const _PdfSummaryBox({
    required this.label,
    required this.value,
    this.highlight = false,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: highlight ? const Color(0xFFE5F2EC) : const Color(0xFFF9F8F5),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: highlight
              ? wathaiqiPrimaryColor.withValues(alpha: 0.4)
              : const Color(0xFFE0DDD5),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: const TextStyle(
              fontSize: 10,
              color: Color(0xFF52504A),
            ),
          ),
          const SizedBox(height: 4),
          Text(
            value,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.bold,
              color: highlight ? wathaiqiPrimaryColor : const Color(0xFF1A1916),
            ),
          ),
        ],
      ),
    );
  }
}
