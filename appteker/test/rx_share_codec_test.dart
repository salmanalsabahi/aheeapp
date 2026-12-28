import 'package:flutter_test/flutter_test.dart';
import 'package:aheeapp/features/wathaiqi/data/rx_share_codec.dart';

void main() {
  group('RxShareCodec', () {
    test('encodes and extracts portable prescription payload from WhatsApp text', () {
      final shareText = RxShareCodec.buildShareMessage(
        patientName: 'سالم',
        drugTitle: 'أموكسيسيلين 500',
        dosage: 'كبسولة كل 8 ساعات بعد الأكل',
        durationDays: 7,
        reminderTime: '08:30',
        sourceLabel: 'الصيدلي',
      );

      expect(shareText, contains('WATHAIQI_RX_V1:'));
      expect(shareText, contains('أموكسيسيلين 500'));

      final parsed = RxShareCodec.tryParseFromText(shareText);
      expect(parsed, isNotNull);
      expect(parsed!.title, 'أموكسيسيلين 500');
      expect(parsed.dosage, 'كبسولة كل 8 ساعات بعد الأكل');
      expect(parsed.durationDays, 7);
      expect(parsed.reminderTime, '08:30');
      expect(parsed.sourceLabel, 'الصيدلي');
    });

    test('returns null on invalid or unrelated text', () {
      expect(RxShareCodec.tryParseFromText('مرحبا'), isNull);
      expect(RxShareCodec.tryParseFromText('WATHAIQI_RX_V1:!!!invalid!!!'), isNull);
    });
  });
}
